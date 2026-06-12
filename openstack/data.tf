# Vanjska (provider) mreza vec postoji u oblaku; dohvacamo joj ID za router
# gateway. Data izvori se citaju tek pri plan/apply, ne pri validate.
data "openstack_networking_network_v2" "external" {
  name = var.external_network_name
}

# Ugradene Keystone role koje dodjeljujemo korisnicima.
data "openstack_identity_role_v3" "member" {
  name = "member"
}

data "openstack_identity_role_v3" "admin" {
  name = "admin"
}
