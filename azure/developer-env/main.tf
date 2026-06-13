# =============================================================================
# Izolirana Azure okolina jednog programera (spoke):
#   - vlastita resource grupa i spoke VNet, peeran samo na hub (izolacija)
#   - NSG + ASG: SSH samo s hub mreze, HTTP/HTTPS unutar VNet-a
#   - dvije Moodle VM (B2s) s po dva managed diska (OS + data)
#   - interni Load Balancer ispred Moodle VM-ova
#   - Storage Account (Blob za objekte + File share za backup), pristup blobu
#     preko user-assigned Managed Identity uz najmanju potrebnu rolu
# =============================================================================

locals {
  tag_list      = merge(var.common_tags, { owner = var.name, role = "developer" })
  instance_keys = toset([for i in range(var.instance_count) : format("%02d", i + 1)])
  sa_base       = substr(replace(lower(var.name), "/[^a-z0-9]/", ""), 0, 10)
}

resource "azurerm_resource_group" "this" {
  name     = "${var.name_prefix}-${var.name}-rg"
  location = var.location
  tags     = local.tag_list
}

# --- Mreza (spoke) ---
resource "azurerm_virtual_network" "this" {
  name                = "${var.name_prefix}-${var.name}-vnet"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  address_space       = [var.subnet_cidr]
  tags                = local.tag_list
}

resource "azurerm_subnet" "app" {
  name                 = "${var.name_prefix}-${var.name}-app-snet"
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = [cidrsubnet(var.subnet_cidr, 4, 0)]
}

resource "azurerm_virtual_network_peering" "to_hub" {
  name                         = "${var.name}-to-hub"
  resource_group_name          = azurerm_resource_group.this.name
  virtual_network_name         = azurerm_virtual_network.this.name
  remote_virtual_network_id    = var.hub_vnet_id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = false
}

# --- ASG + NSG ---
resource "azurerm_application_security_group" "moodle" {
  name                = "${var.name_prefix}-${var.name}-asg-moodle"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tag_list
}

resource "azurerm_network_security_group" "app" {
  name                = "${var.name_prefix}-${var.name}-nsg"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tag_list
}

resource "azurerm_network_security_rule" "ssh_from_hub" {
  name                                       = "allow-ssh-from-hub"
  resource_group_name                        = azurerm_resource_group.this.name
  network_security_group_name                = azurerm_network_security_group.app.name
  priority                                   = 100
  direction                                  = "Inbound"
  access                                     = "Allow"
  protocol                                   = "Tcp"
  source_port_range                          = "*"
  destination_port_range                     = "22"
  source_address_prefix                      = var.hub_cidr
  destination_application_security_group_ids = [azurerm_application_security_group.moodle.id]
}

resource "azurerm_network_security_rule" "http_in_vnet" {
  name                                       = "allow-http-vnet"
  resource_group_name                        = azurerm_resource_group.this.name
  network_security_group_name                = azurerm_network_security_group.app.name
  priority                                   = 110
  direction                                  = "Inbound"
  access                                     = "Allow"
  protocol                                   = "Tcp"
  source_port_range                          = "*"
  destination_port_ranges                    = ["80", "443"]
  source_address_prefix                      = "VirtualNetwork"
  destination_application_security_group_ids = [azurerm_application_security_group.moodle.id]
}

# Health probe internog load balancera dolazi sa servisne oznake AzureLoadBalancer
resource "azurerm_network_security_rule" "lb_probe" {
  name                                       = "allow-lb-probe"
  resource_group_name                        = azurerm_resource_group.this.name
  network_security_group_name                = azurerm_network_security_group.app.name
  priority                                   = 105
  direction                                  = "Inbound"
  access                                     = "Allow"
  protocol                                   = "Tcp"
  source_port_range                          = "*"
  destination_port_range                     = "80"
  source_address_prefix                      = "AzureLoadBalancer"
  destination_application_security_group_ids = [azurerm_application_security_group.moodle.id]
}

resource "azurerm_subnet_network_security_group_association" "app" {
  subnet_id                 = azurerm_subnet.app.id
  network_security_group_id = azurerm_network_security_group.app.id
}

# --- Storage Account (Blob + Files) + Managed Identity ---
resource "random_string" "sa" {
  length  = 6
  special = false
  upper   = false
  numeric = true
}

resource "azurerm_storage_account" "this" {
  name                     = "ts${local.sa_base}${random_string.sa.result}"
  resource_group_name      = azurerm_resource_group.this.name
  location                 = azurerm_resource_group.this.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  tags                     = local.tag_list
}

resource "azurerm_storage_container" "objects" {
  name                  = "moodle-objects"
  storage_account_name  = azurerm_storage_account.this.name
  container_access_type = "private"
}

resource "azurerm_storage_share" "backups" {
  name                 = "backups"
  storage_account_name = azurerm_storage_account.this.name
  quota                = var.data_disk_size_gb
}

resource "azurerm_user_assigned_identity" "vm" {
  name                = "${var.name_prefix}-${var.name}-mi"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tag_list
}

# Least-privilege: identitet smije citati/pisati samo blob na ovom storage accountu
resource "azurerm_role_assignment" "blob" {
  scope                = azurerm_storage_account.this.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.vm.principal_id
}

# --- Mrezne kartice + Moodle VM-ovi ---
resource "azurerm_network_interface" "moodle" {
  for_each            = local.instance_keys
  name                = "${var.name_prefix}-${var.name}-nic-${each.key}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tag_list

  ip_configuration {
    name                          = "ipconfig"
    subnet_id                     = azurerm_subnet.app.id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_network_interface_application_security_group_association" "moodle" {
  for_each                      = azurerm_network_interface.moodle
  network_interface_id          = each.value.id
  application_security_group_id = azurerm_application_security_group.moodle.id
}

resource "azurerm_linux_virtual_machine" "moodle" {
  for_each              = local.instance_keys
  name                  = "${var.name_prefix}-${var.name}-app-${each.key}"
  resource_group_name   = azurerm_resource_group.this.name
  location              = azurerm_resource_group.this.location
  size                  = var.vm_size
  admin_username        = var.admin_username
  network_interface_ids = [azurerm_network_interface.moodle[each.key].id]
  tags                  = merge(local.tag_list, { node = each.key })

  custom_data = base64encode(templatefile("${path.module}/moodle.cloud-init.yaml.tftpl", {
    hostname         = "${var.name}-moodle-${each.key}"
    storage_account  = azurerm_storage_account.this.name
    file_share       = azurerm_storage_share.backups.name
    object_container = azurerm_storage_container.objects.name
    data_lun         = 0
  }))

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.vm.id]
  }

  admin_ssh_key {
    username   = var.admin_username
    public_key = var.ssh_public_key
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = var.image_publisher
    offer     = var.image_offer
    sku       = var.image_sku
    version   = var.image_version
  }
}

# --- Drugi disk (data managed disk) po VM-u ---
resource "azurerm_managed_disk" "data" {
  for_each             = local.instance_keys
  name                 = "${var.name_prefix}-${var.name}-disk-${each.key}"
  resource_group_name  = azurerm_resource_group.this.name
  location             = azurerm_resource_group.this.location
  storage_account_type = "Standard_LRS"
  create_option        = "Empty"
  disk_size_gb         = var.data_disk_size_gb
  tags                 = local.tag_list
}

resource "azurerm_virtual_machine_data_disk_attachment" "data" {
  for_each           = local.instance_keys
  managed_disk_id    = azurerm_managed_disk.data[each.key].id
  virtual_machine_id = azurerm_linux_virtual_machine.moodle[each.key].id
  lun                = 0
  caching            = "ReadWrite"
}

# --- Interni Load Balancer ispred Moodle VM-ova ---
resource "azurerm_lb" "this" {
  name                = "${var.name_prefix}-${var.name}-lb"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "Standard"
  tags                = local.tag_list

  frontend_ip_configuration {
    name                          = "frontend"
    subnet_id                     = azurerm_subnet.app.id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_lb_backend_address_pool" "this" {
  name            = "moodle-pool"
  loadbalancer_id = azurerm_lb.this.id
}

resource "azurerm_lb_probe" "http" {
  name            = "http-probe"
  loadbalancer_id = azurerm_lb.this.id
  protocol        = "Tcp"
  port            = 80
}

resource "azurerm_lb_rule" "http" {
  name                           = "http-rule"
  loadbalancer_id                = azurerm_lb.this.id
  protocol                       = "Tcp"
  frontend_port                  = 80
  backend_port                   = 80
  frontend_ip_configuration_name = "frontend"
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.this.id]
  probe_id                       = azurerm_lb_probe.http.id
}

resource "azurerm_network_interface_backend_address_pool_association" "moodle" {
  for_each                = azurerm_network_interface.moodle
  network_interface_id    = each.value.id
  ip_configuration_name   = "ipconfig"
  backend_address_pool_id = azurerm_lb_backend_address_pool.this.id
}
