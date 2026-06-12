# =============================================================================
# Izolirana okolina jednog programera:
#   - vlastita mreza + podmreza + router (izlaz na internet, SNAT)
#   - security grupa: SSH samo s jump mreze, HTTP/HTTPS samo unutar podmreze
#   - dvije Moodle instance (visoka dostupnost) s po dva diska (OS + data)
#   - interni Octavia load balancer ispred Moodle instanci
#   - Swift objektna pohrana + Manila datotecna pohrana, least-privilege pristup
# =============================================================================

locals {
  tag_list      = [for k, v in var.common_tags : "${k}:${v}"]
  owner_meta    = merge(var.common_tags, { owner = var.name, role = "developer" })
  instance_keys = toset([for i in range(var.instance_count) : format("%02d", i + 1)])
}

# --- Mreza ---
resource "openstack_networking_network_v2" "this" {
  name = "${var.name_prefix}-${var.name}-net"
  tags = local.tag_list
}

resource "openstack_networking_subnet_v2" "this" {
  name            = "${var.name_prefix}-${var.name}-snet"
  network_id      = openstack_networking_network_v2.this.id
  cidr            = var.subnet_cidr
  ip_version      = 4
  dns_nameservers = var.dns_nameservers
  tags            = local.tag_list
}

resource "openstack_networking_router_v2" "this" {
  name                = "${var.name_prefix}-${var.name}-rtr"
  external_network_id = var.external_network_id
  tags                = local.tag_list
}

resource "openstack_networking_router_interface_v2" "this" {
  router_id = openstack_networking_router_v2.this.id
  subnet_id = openstack_networking_subnet_v2.this.id
}

# --- Security grupa instanci ---
resource "openstack_networking_secgroup_v2" "app" {
  name        = "${var.name_prefix}-${var.name}-sg-app"
  description = "Moodle instance programera ${var.name}"
  tags        = local.tag_list
}

resource "openstack_networking_secgroup_rule_v2" "app_ssh" {
  security_group_id = openstack_networking_secgroup_v2.app.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 22
  port_range_max    = 22
  remote_ip_prefix  = var.subnet_cidr
  description       = "SSH s jump hosta; jump ima NIC u ovoj podmrezi pa je izvor unutar subnet_cidr"
}

resource "openstack_networking_secgroup_rule_v2" "app_http" {
  security_group_id = openstack_networking_secgroup_v2.app.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 80
  port_range_max    = 80
  remote_ip_prefix  = var.subnet_cidr
  description       = "HTTP od load balancera unutar podmreze"
}

resource "openstack_networking_secgroup_rule_v2" "app_https" {
  security_group_id = openstack_networking_secgroup_v2.app.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 443
  port_range_max    = 443
  remote_ip_prefix  = var.subnet_cidr
  description       = "HTTPS od load balancera unutar podmreze"
}

# --- Objektna pohrana (Swift) ---
resource "openstack_objectstorage_container_v1" "objects" {
  name         = "${var.name_prefix}-${var.name}-obj"
  content_type = "application/json"
  metadata = {
    project     = var.project_tag
    environment = var.environment_tag
    owner       = var.name
  }
  # Least-privilege: citanje i pisanje ograniceno na projekt programera
  container_read  = "${var.dev_project_id}:*"
  container_write = "${var.dev_project_id}:*"
}

# --- Datotecna pohrana (Manila NFS) ---
resource "openstack_sharedfilesystem_sharenetwork_v2" "this" {
  name              = "${var.name_prefix}-${var.name}-sharenet"
  neutron_net_id    = openstack_networking_network_v2.this.id
  neutron_subnet_id = openstack_networking_subnet_v2.this.id
}

resource "openstack_sharedfilesystem_share_v2" "backup" {
  name             = "${var.name_prefix}-${var.name}-files"
  description      = "Datotecna pohrana (backup) za ${var.name}"
  share_proto      = "NFS"
  size             = var.data_volume_size
  share_network_id = openstack_sharedfilesystem_sharenetwork_v2.this.id
  metadata = {
    project     = var.project_tag
    environment = var.environment_tag
    owner       = var.name
  }
}

# Least-privilege: NFS pristup samo s podmreze programera
resource "openstack_sharedfilesystem_share_access_v2" "backup" {
  share_id     = openstack_sharedfilesystem_share_v2.backup.id
  access_type  = "ip"
  access_to    = var.subnet_cidr
  access_level = "rw"
}

# --- Moodle instance (2 diska svaka: OS disk iz image-a + data disk) ---
resource "openstack_compute_instance_v2" "moodle" {
  for_each        = local.instance_keys
  name            = "${var.name_prefix}-${var.name}-app-${each.key}"
  flavor_name     = var.flavor_name
  image_name      = var.image_name
  key_pair        = var.keypair_name
  security_groups = [openstack_networking_secgroup_v2.app.name]
  power_state     = "active"
  metadata        = merge(local.owner_meta, { node = each.key })

  user_data = templatefile("${path.module}/moodle.cloud-init.yaml.tftpl", {
    hostname         = "${var.name}-moodle-${each.key}"
    data_device      = "/dev/vdb"
    share_export     = try(openstack_sharedfilesystem_share_v2.backup.export_locations[0].path, "")
    object_container = openstack_objectstorage_container_v1.objects.name
  })

  network {
    uuid = openstack_networking_network_v2.this.id
  }

  depends_on = [openstack_networking_router_interface_v2.this]
}

# Data disk po instanci (drugi disk)
resource "openstack_blockstorage_volume_v3" "data" {
  for_each    = local.instance_keys
  name        = "${var.name_prefix}-${var.name}-disk-${each.key}"
  description = "Data disk za ${var.name} moodle-${each.key}"
  size        = var.data_volume_size
  metadata = {
    project     = var.project_tag
    environment = var.environment_tag
    owner       = var.name
  }
}

resource "openstack_compute_volume_attach_v2" "data" {
  for_each    = local.instance_keys
  instance_id = openstack_compute_instance_v2.moodle[each.key].id
  volume_id   = openstack_blockstorage_volume_v3.data[each.key].id
}

# --- Interni load balancer (Octavia) ispred Moodle instanci ---
resource "openstack_lb_loadbalancer_v2" "this" {
  name          = "${var.name_prefix}-${var.name}-lb"
  vip_subnet_id = openstack_networking_subnet_v2.this.id
  description   = "Interni LB ispred Moodle instanci programera ${var.name}"
  tags          = local.tag_list
}

resource "openstack_lb_listener_v2" "http" {
  name            = "${var.name_prefix}-${var.name}-lb-http"
  protocol        = "HTTP"
  protocol_port   = 80
  loadbalancer_id = openstack_lb_loadbalancer_v2.this.id
}

resource "openstack_lb_pool_v2" "http" {
  name        = "${var.name_prefix}-${var.name}-lb-pool"
  protocol    = "HTTP"
  lb_method   = "ROUND_ROBIN"
  listener_id = openstack_lb_listener_v2.http.id
}

resource "openstack_lb_member_v2" "moodle" {
  for_each      = openstack_compute_instance_v2.moodle
  name          = "${var.name_prefix}-${var.name}-member-${each.key}"
  pool_id       = openstack_lb_pool_v2.http.id
  address       = each.value.network[0].fixed_ip_v4
  protocol_port = 80
  subnet_id     = openstack_networking_subnet_v2.this.id
}

resource "openstack_lb_monitor_v2" "http" {
  name        = "${var.name_prefix}-${var.name}-lb-hm"
  pool_id     = openstack_lb_pool_v2.http.id
  type        = "HTTP"
  delay       = 10
  timeout     = 5
  max_retries = 3
  url_path    = "/"
}
