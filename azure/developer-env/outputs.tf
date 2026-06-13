output "rg_id" {
  value = azurerm_resource_group.this.id
}

output "rg_name" {
  value = azurerm_resource_group.this.name
}

output "vnet_id" {
  description = "ID spoke VNet-a (hub radi peering na njega)"
  value       = azurerm_virtual_network.this.id
}

output "lb_private_ip" {
  description = "Privatni IP internog load balancera"
  value       = azurerm_lb.this.frontend_ip_configuration[0].private_ip_address
}

output "storage_account" {
  value = azurerm_storage_account.this.name
}
