variable "name" {
  description = "Kljuc programera (npr. luka-lukic)"
  type        = string
}

variable "person" {
  type = object({
    ime      = string
    prezime  = string
    username = string
    rola     = string
    is_lead  = bool
  })
}

variable "name_prefix" {
  type = string
}

variable "project_tag" {
  type = string
}

variable "environment_tag" {
  type = string
}

variable "common_tags" {
  type = map(string)
}

variable "location" {
  type = string
}

variable "subnet_cidr" {
  description = "CIDR spoke mreze programera"
  type        = string
}

variable "hub_cidr" {
  description = "CIDR hub mreze (izvor SSH-a na instance)"
  type        = string
}

variable "hub_vnet_id" {
  description = "ID hub VNet-a za peering"
  type        = string
}

variable "vm_size" {
  type = string
}

variable "admin_username" {
  type = string
}

variable "ssh_public_key" {
  type = string
}

variable "image_publisher" {
  type = string
}

variable "image_offer" {
  type = string
}

variable "image_sku" {
  type = string
}

variable "image_version" {
  type = string
}

variable "data_disk_size_gb" {
  type = number
}

variable "instance_count" {
  type = number
}
