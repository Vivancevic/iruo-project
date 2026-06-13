locals {
  csv_file = var.csv_path != "" ? var.csv_path : "${path.module}/../data/users.csv"

  # CSV je odvojen tockom-zarezom; csvdecode cita zarez pa prvo zamijenimo.
  csv_raw = csvdecode(replace(trimspace(file(local.csv_file)), ";", ","))

  users = { for u in local.csv_raw :
    "${lower(u.ime)}-${lower(u.prezime)}" => {
      ime      = u.ime
      prezime  = u.prezime
      username = "${lower(u.ime)}-${lower(u.prezime)}"
      rola     = u.rola
      is_lead  = u.rola == "devops_lead"
    }
  }

  developers = { for k, v in local.users : k => v if v.rola == "developer" }
  leads      = { for k, v in local.users : k => v if v.rola == "devops_lead" }

  common_tags = {
    project     = var.project_tag
    environment = var.environment_tag
    managed_by  = "terraform"
  }

  name_prefix = "ts-${var.environment_tag == "testing" ? "test" : var.environment_tag}"

  # Stabilan indeks za dodjelu CIDR-a po programeru.
  developer_keys  = sort(keys(local.developers))
  developer_index = { for i, k in local.developer_keys : k => i }
  developer_cidr = {
    for k, i in local.developer_index :
    k => cidrsubnet(var.network_cidr_base, 8, i + 1)
  }
}
