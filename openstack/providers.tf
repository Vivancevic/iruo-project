terraform {
  required_version = ">= 1.3"

  required_providers {
    openstack = {
      source  = "terraform-provider-openstack/openstack"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

# Autentikacija se cita iz varijabli (terraform.tfvars) ili iz okolinskih OS_*
# varijabli ako se ucita openrc. Za validate ove vrijednosti mogu ostati prazne;
# popunjavaju se tek za plan ili apply nad stvarnim oblakom.
provider "openstack" {
  auth_url            = var.os_auth_url
  user_name           = var.os_user_name
  password            = var.os_password
  tenant_name         = var.os_project_name
  user_domain_name    = var.os_user_domain_name
  project_domain_name = var.os_project_domain_name
  region              = var.os_region
}
