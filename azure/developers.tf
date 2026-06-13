# Po jedna izolirana spoke okolina za svakog programera iz CSV-a.
module "developer_env" {
  source   = "./developer-env"
  for_each = local.developers

  name            = each.key
  person          = each.value
  name_prefix     = local.name_prefix
  project_tag     = var.project_tag
  environment_tag = var.environment_tag
  common_tags     = local.common_tags
  location        = var.location

  subnet_cidr = local.developer_cidr[each.key]
  hub_cidr    = var.hub_cidr
  hub_vnet_id = azurerm_virtual_network.hub.id

  vm_size           = var.vm_size
  admin_username    = var.admin_username
  ssh_public_key    = var.ssh_public_key
  image_publisher   = var.image_publisher
  image_offer       = var.image_offer
  image_sku         = var.image_sku
  image_version     = var.image_version
  data_disk_size_gb = var.data_disk_size_gb
  instance_count    = var.moodle_instance_count
}
