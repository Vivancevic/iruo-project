# =============================================================================
# Zajednicki jump host (bastion) = ujedno upravljacka masina DevOps voditelja.
# Jedini resurs s javnim (floating) IP-om. Multi-homed: primarni NIC na
# upravljackoj mrezi (na njega ide floating IP), plus po jedan NIC na svaku
# mrezu programera kako bi voditelj mogao SSH-ati na sve instance. IP forwarding
# je iskljucen (cloud-init) pa jump host NE prosljeduje promet izmedu mreza
# programera, cime programeri ostaju medusobno izolirani.
# =============================================================================

resource "openstack_compute_keypair_v2" "shared" {
  name       = "${local.name_prefix}-shared-key"
  public_key = var.ssh_public_key
}

# Upravljacka mreza
resource "openstack_networking_network_v2" "mgmt" {
  name = "${local.name_prefix}-shared-net"
  tags = [for k, v in local.common_tags : "${k}:${v}"]
}

resource "openstack_networking_subnet_v2" "mgmt" {
  name            = "${local.name_prefix}-shared-snet"
  network_id      = openstack_networking_network_v2.mgmt.id
  cidr            = var.mgmt_cidr
  ip_version      = 4
  dns_nameservers = var.dns_nameservers
}

resource "openstack_networking_router_v2" "mgmt" {
  name                = "${local.name_prefix}-shared-rtr"
  external_network_id = data.openstack_networking_network_v2.external.id
  tags                = [for k, v in local.common_tags : "${k}:${v}"]
}

resource "openstack_networking_router_interface_v2" "mgmt" {
  router_id = openstack_networking_router_v2.mgmt.id
  subnet_id = openstack_networking_subnet_v2.mgmt.id
}

# Security grupa jump hosta (lead rola): jedini javni SSH ulaz
resource "openstack_networking_secgroup_v2" "jump" {
  name        = "${local.name_prefix}-lead-sg"
  description = "Jump host / lead bastion: jedini javni SSH ulaz"
  tags        = [for k, v in local.common_tags : "${k}:${v}"]
}

resource "openstack_networking_secgroup_rule_v2" "jump_ssh_in" {
  security_group_id = openstack_networking_secgroup_v2.jump.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 22
  port_range_max    = 22
  remote_ip_prefix  = "0.0.0.0/0"
  description       = "SSH na jump host s interneta"
}

# Port jump hosta na upravljackoj mrezi (nosi floating IP i jump security grupu)
resource "openstack_networking_port_v2" "jump_mgmt" {
  name               = "${local.name_prefix}-shared-jump-port"
  network_id         = openstack_networking_network_v2.mgmt.id
  admin_state_up     = true
  security_group_ids = [openstack_networking_secgroup_v2.jump.id]

  fixed_ip {
    subnet_id = openstack_networking_subnet_v2.mgmt.id
  }
}

resource "openstack_compute_instance_v2" "jump" {
  name        = "${local.name_prefix}-shared-jump"
  flavor_name = var.jump_flavor_name
  image_name  = var.image_name
  key_pair    = openstack_compute_keypair_v2.shared.name
  user_data   = file("${path.module}/jump.cloud-init.yaml")
  metadata    = merge(local.common_tags, { owner = "shared", role = "devops_lead" })

  # Primarni NIC na upravljackoj mrezi
  network {
    port = openstack_networking_port_v2.jump_mgmt.id
  }

  # Po jedan NIC na svaku mrezu programera
  dynamic "network" {
    for_each = module.developer_env
    content {
      uuid = network.value.network_id
    }
  }

  depends_on = [openstack_networking_router_interface_v2.mgmt]
}

# Javni IP jump hosta
resource "openstack_networking_floatingip_v2" "jump" {
  pool        = var.external_network_name
  description = "Javni IP jump hosta"
  tags        = [for k, v in local.common_tags : "${k}:${v}"]
}

resource "openstack_networking_floatingip_associate_v2" "jump" {
  floating_ip = openstack_networking_floatingip_v2.jump.address
  port_id     = openstack_networking_port_v2.jump_mgmt.id
}
