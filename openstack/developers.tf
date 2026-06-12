# Po jedna izolirana okolina za svakog programera iz CSV-a.
module "developer_env" {
  source   = "./developer-env"
  for_each = local.developers

  name            = each.key
  person          = each.value
  name_prefix     = local.name_prefix
  project_tag     = var.project_tag
  environment_tag = var.environment_tag
  common_tags     = local.common_tags
  dev_project_id  = openstack_identity_project_v3.dev[each.key].id

  image_name          = var.image_name
  flavor_name         = var.flavor_name
  keypair_name        = openstack_compute_keypair_v2.shared.name
  external_network_id = data.openstack_networking_network_v2.external.id
  subnet_cidr         = local.developer_cidr[each.key]
  mgmt_cidr           = var.mgmt_cidr
  dns_nameservers     = var.dns_nameservers
  data_volume_size    = var.data_volume_size
  instance_count      = var.moodle_instance_count
}
