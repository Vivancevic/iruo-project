output "network_id" {
  description = "ID mreze programera (jump host dobiva NIC na njoj)"
  value       = openstack_networking_network_v2.this.id
}

output "subnet_id" {
  value = openstack_networking_subnet_v2.this.id
}

output "lb_vip" {
  description = "Interni VIP load balancera"
  value       = openstack_lb_loadbalancer_v2.this.vip_address
}

output "moodle_ips" {
  description = "Privatne IP adrese Moodle instanci"
  value       = { for k, v in openstack_compute_instance_v2.moodle : k => v.network[0].fixed_ip_v4 }
}

output "object_container" {
  value = openstack_objectstorage_container_v1.objects.name
}

output "file_share" {
  value = openstack_sharedfilesystem_share_v2.backup.name
}
