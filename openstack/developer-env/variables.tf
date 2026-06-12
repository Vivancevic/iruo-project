variable "name" {
  description = "Kljuc programera (npr. luka-lukic)"
  type        = string
}

variable "person" {
  description = "Podaci o programeru iz CSV-a"
  type = object({
    ime      = string
    prezime  = string
    username = string
    rola     = string
    is_lead  = bool
  })
}

variable "name_prefix" {
  description = "Prefiks imenovanja (npr. ts-test)"
  type        = string
}

variable "project_tag" {
  type = string
}

variable "environment_tag" {
  type = string
}

variable "common_tags" {
  description = "Zajednicki tagovi/metadata"
  type        = map(string)
}

variable "dev_project_id" {
  description = "Keystone projekt programera (za least-privilege ACL objektne pohrane)"
  type        = string
}

variable "image_name" {
  type = string
}

variable "flavor_name" {
  type = string
}

variable "keypair_name" {
  type = string
}

variable "external_network_id" {
  type = string
}

variable "subnet_cidr" {
  type = string
}

variable "mgmt_cidr" {
  description = "CIDR upravljacke mreze, jedini izvor SSH-a na instance"
  type        = string
}

variable "dns_nameservers" {
  type = list(string)
}

variable "data_volume_size" {
  type = number
}

variable "instance_count" {
  type = number
}
