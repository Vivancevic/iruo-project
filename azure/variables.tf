# --- Ulazni podaci ---
variable "csv_path" {
  description = "Putanja do CSV-a (ime;prezime;rola). Ako je prazno, koristi se data/users.csv."
  type        = string
  default     = ""
}

# --- Tagovi (trazi projektni zadatak) ---
variable "project_tag" {
  type    = string
  default = "techsprint"
}

variable "environment_tag" {
  type    = string
  default = "testing"
}

# --- Azure pretplata i regija ---
variable "subscription_id" {
  description = "Azure subscription ID"
  type        = string
  default     = "3273aaff-2959-4ace-8fef-5fabbee89390"
}

variable "location" {
  description = "Azure regija"
  type        = string
  default     = "westeurope"
}

variable "entra_domain" {
  # Domena tenanta za UPN korisnika. Koristi se stvarna domena algebra.hr (njome se
  # i logira u Azure). Za kreiranje cloud-only korisnika Azure inace trazi verificiranu
  # domenu; ako je algebra.hr federirana, koristila bi se tenantova .onmicrosoft.com
  # domena. algebra.hr je ovdje uzeta kao konkretna, prepoznatljiva zadana vrijednost
  # koja se po potrebi mijenja varijablom.
  description = "Entra domena za UPN korisnika"
  type        = string
  default     = "algebra.hr"
}

# --- Velicine i mreza ---
variable "vm_size" {
  description = "Velicina aplikacijskih VM-ova (B2s = 2 vCPU / 4 GB)"
  type        = string
  default     = "Standard_B2s"
}

variable "jump_vm_size" {
  description = "Velicina jump VM-a"
  type        = string
  default     = "Standard_B1s"
}

variable "network_cidr_base" {
  description = "Bazni CIDR; hub je .0.0/24, svaki programer dobiva svoj /24"
  type        = string
  default     = "10.20.0.0/16"
}

variable "hub_cidr" {
  description = "CIDR hub VNet-a (jump host)"
  type        = string
  default     = "10.20.0.0/24"
}

variable "data_disk_size_gb" {
  description = "Velicina data managed diska po instanci"
  type        = number
  default     = 20
}

variable "moodle_instance_count" {
  description = "Broj Moodle instanci po programeru"
  type        = number
  default     = 2
}

variable "admin_username" {
  description = "Admin korisnik na VM-ovima"
  type        = string
  default     = "azureuser"
}

variable "ssh_public_key" {
  description = "Javni SSH kljuc za VM-ove"
  type        = string
  default     = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJzz7MLJjHmotKvX+B3LxpK7Lb36aXIVu5dZYB4D0m9K iruo-techsprint"
}

# --- Image (Rocky Linux / CentOS Stream s marketplacea) ---
variable "image_publisher" {
  type    = string
  default = "resf"
}

variable "image_offer" {
  type    = string
  default = "rockylinux-x86_64"
}

variable "image_sku" {
  type    = string
  default = "9-base"
}

variable "image_version" {
  type    = string
  default = "latest"
}
