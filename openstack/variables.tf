# --- Ulazni podaci ---
variable "csv_path" {
  description = "Putanja do CSV-a s korisnicima u formatu ime;prezime;rola. Ako je prazno, koristi se data/users.csv iz repozitorija."
  type        = string
  default     = ""
}

# --- Tagovi projekta (trazi projektni zadatak) ---
variable "project_tag" {
  description = "Vrijednost taga project"
  type        = string
  default     = "techsprint"
}

variable "environment_tag" {
  description = "Vrijednost taga environment"
  type        = string
  default     = "testing"
}

# --- OpenStack autentikacija ---
variable "os_auth_url" {
  description = "Keystone auth URL (npr. https://.../v3)"
  type        = string
  default     = ""
}

variable "os_user_name" {
  description = "OpenStack korisnicko ime"
  type        = string
  default     = ""
}

variable "os_password" {
  description = "OpenStack lozinka"
  type        = string
  default     = ""
  sensitive   = true
}

variable "os_project_name" {
  description = "OpenStack projekt (tenant) za pokretanje deploymenta"
  type        = string
  default     = ""
}

variable "os_user_domain_name" {
  description = "Domena korisnika"
  type        = string
  default     = "Default"
}

variable "os_project_domain_name" {
  description = "Domena projekta"
  type        = string
  default     = "Default"
}

variable "os_region" {
  description = "OpenStack regija"
  type        = string
  default     = "RegionOne"
}

# --- Parametri instanci i mreze (CL110 pretpostavke, mijenja se po okruzenju) ---
variable "flavor_name" {
  description = "Naziv flavora za aplikacijske instance (cilj 2 vCPU / 4 GB)"
  type        = string
  default     = "m1.medium"
}

variable "jump_flavor_name" {
  description = "Naziv flavora za jump host (moze biti manji)"
  type        = string
  default     = "m1.small"
}

variable "image_name" {
  description = "Naziv image-a (Rocky Linux ili CentOS Stream)"
  type        = string
  default     = "Rocky-9"
}

variable "external_network_name" {
  description = "Naziv vanjske (provider) mreze za floating IP i router gateway"
  type        = string
  default     = "provider-datacentre"
}

variable "dns_nameservers" {
  description = "DNS serveri za podmreze programera"
  type        = list(string)
  default     = ["1.1.1.1", "8.8.8.8"]
}

variable "ssh_public_key" {
  description = "Javni SSH kljuc koji se ubacuje u instance"
  type        = string
  default     = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJzz7MLJjHmotKvX+B3LxpK7Lb36aXIVu5dZYB4D0m9K iruo-techsprint"
}

# --- Mreza i instance ---
variable "network_cidr_base" {
  description = "Bazni CIDR iz kojeg se reze podmreze po programeru (/24 svaki)"
  type        = string
  default     = "10.10.0.0/16"
}

variable "mgmt_cidr" {
  description = "CIDR upravljacke (jump host) mreze; iz njega je dozvoljen SSH na instance"
  type        = string
  default     = "10.10.0.0/24"
}

variable "data_volume_size" {
  description = "Velicina data diska po instanci u GB"
  type        = number
  default     = 20
}

variable "moodle_instance_count" {
  description = "Broj Moodle instanci po programeru (2 za simulaciju visoke dostupnosti)"
  type        = number
  default     = 2
}
