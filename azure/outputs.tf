output "developers" {
  value = keys(local.developers)
}

output "leads" {
  value = keys(local.leads)
}

output "common_tags" {
  value = local.common_tags
}

output "jump_public_ip" {
  description = "Javni IP jump hosta (jedina javna tocka pristupa)"
  value       = azurerm_public_ip.jump.ip_address
}

output "developer_resource_groups" {
  value = { for k, m in module.developer_env : k => m.rg_name }
}

output "developer_lb_private_ips" {
  description = "Privatni IP internog LB-a po programeru"
  value       = { for k, m in module.developer_env : k => m.lb_private_ip }
}

output "developer_storage_accounts" {
  value = { for k, m in module.developer_env : k => m.storage_account }
}

output "vm_operator_role" {
  value = azurerm_role_definition.vm_operator.name
}
