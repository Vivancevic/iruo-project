# Pomocni ispisi za provjeru da je CSV ispravno procitan.
output "developers" {
  description = "Programeri procitani iz CSV-a (svaki dobiva svoju izoliranu okolinu)"
  value       = keys(local.developers)
}

output "leads" {
  description = "Voditelj(i) tima iz CSV-a"
  value       = keys(local.leads)
}

output "common_tags" {
  description = "Tagovi koji se primjenjuju na resurse"
  value       = local.common_tags
}

output "developer_cidrs" {
  description = "Dodijeljeni CIDR po programeru"
  value       = local.developer_cidr
}

output "jump_floating_ip" {
  description = "Javni IP jump hosta (jedina javna tocka pristupa)"
  value       = openstack_networking_floatingip_v2.jump.address
}

output "developer_lb_vips" {
  description = "VIP load balancera po programeru (interni, dostupan kroz jump host)"
  value       = { for k, m in module.developer_env : k => m.lb_vip }
}

output "developer_projects" {
  description = "Keystone projekt ID po programeru"
  value       = { for k, p in openstack_identity_project_v3.dev : k => p.id }
}
