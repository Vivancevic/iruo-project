# =============================================================================
# Hub (zajednicki dio): resource grupa, hub VNet, jump host (jedini javni IP),
# peering prema svakoj spoke mrezi programera. Jump host je ujedno upravljacka
# masina DevOps voditelja, dostupna kroz nju se dolazi do svih instanci.
# Spoke mreze su peerane samo na hub, ne medusobno (izolacija programera).
# =============================================================================

resource "azurerm_resource_group" "hub" {
  name     = "${local.name_prefix}-hub-rg"
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_virtual_network" "hub" {
  name                = "${local.name_prefix}-hub-vnet"
  resource_group_name = azurerm_resource_group.hub.name
  location            = azurerm_resource_group.hub.location
  address_space       = [var.hub_cidr]
  tags                = local.common_tags
}

resource "azurerm_subnet" "jump" {
  name                 = "${local.name_prefix}-hub-jump-snet"
  resource_group_name  = azurerm_resource_group.hub.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [cidrsubnet(var.hub_cidr, 4, 0)]
}

# NSG jump hosta: jedini javni SSH ulaz
resource "azurerm_network_security_group" "jump" {
  name                = "${local.name_prefix}-hub-jump-nsg"
  resource_group_name = azurerm_resource_group.hub.name
  location            = azurerm_resource_group.hub.location
  tags                = local.common_tags

  security_rule {
    name                       = "allow-ssh-in"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "jump" {
  subnet_id                 = azurerm_subnet.jump.id
  network_security_group_id = azurerm_network_security_group.jump.id
}

resource "azurerm_public_ip" "jump" {
  name                = "${local.name_prefix}-hub-jump-pip"
  resource_group_name = azurerm_resource_group.hub.name
  location            = azurerm_resource_group.hub.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.common_tags
}

resource "azurerm_network_interface" "jump" {
  name                = "${local.name_prefix}-hub-jump-nic"
  resource_group_name = azurerm_resource_group.hub.name
  location            = azurerm_resource_group.hub.location
  tags                = local.common_tags

  ip_configuration {
    name                          = "ipconfig"
    subnet_id                     = azurerm_subnet.jump.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.jump.id
  }
}

resource "azurerm_linux_virtual_machine" "jump" {
  name                  = "${local.name_prefix}-hub-jump"
  resource_group_name   = azurerm_resource_group.hub.name
  location              = azurerm_resource_group.hub.location
  size                  = var.jump_vm_size
  admin_username        = var.admin_username
  network_interface_ids = [azurerm_network_interface.jump.id]
  custom_data           = base64encode(file("${path.module}/jump.cloud-init.yaml"))
  tags                  = merge(local.common_tags, { owner = "shared", role = "devops_lead" })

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

# Hub -> spoke peering (jedan po programeru)
resource "azurerm_virtual_network_peering" "hub_to_spoke" {
  for_each                     = module.developer_env
  name                         = "hub-to-${each.key}"
  resource_group_name          = azurerm_resource_group.hub.name
  virtual_network_name         = azurerm_virtual_network.hub.name
  remote_virtual_network_id    = each.value.vnet_id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = false
}
