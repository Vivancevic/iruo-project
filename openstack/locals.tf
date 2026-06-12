locals {
  # Ako csv_path nije zadan, koristi se users.csv iz repozitorija.
  csv_file = var.csv_path != "" ? var.csv_path : "${path.module}/../data/users.csv"

  # CSV je odvojen tockom-zarezom, a csvdecode cita zarez, pa prvo zamijenimo.
  # trimspace makne zavrsni novi red da ne nastane prazan zapis.
  csv_raw = csvdecode(replace(trimspace(file(local.csv_file)), ";", ","))

  # Normalizirani korisnici, kljuc je "ime-prezime" (malim slovima).
  users = { for u in local.csv_raw :
    "${lower(u.ime)}-${lower(u.prezime)}" => {
      ime      = u.ime
      prezime  = u.prezime
      username = "${lower(u.ime)}-${lower(u.prezime)}"
      rola     = u.rola
      is_lead  = u.rola == "devops_lead"
    }
  }

  # Programeri dobivaju svaki svoju izoliranu okolinu (for_each po ovome).
  developers = { for k, v in local.users : k => v if v.rola == "developer" }

  # Voditelj tima (ocekuje se tocno jedan).
  leads = { for k, v in local.users : k => v if v.rola == "devops_lead" }

  # Zajednicki tagovi koje trazi projektni zadatak, plus operativni.
  common_tags = {
    project     = var.project_tag
    environment = var.environment_tag
    managed_by  = "terraform"
  }

  # Prefiks imenovanja: ts-test-...
  name_prefix = "ts-${var.environment_tag == "testing" ? "test" : var.environment_tag}"

  # Stabilan indeks po programeru (po abecedi kljuceva) za dodjelu CIDR-a.
  developer_keys  = sort(keys(local.developers))
  developer_index = { for i, k in local.developer_keys : k => i }

  # Svaki programer dobiva svoj /24 unutar baznog CIDR-a, pocevsi od .1.0/24
  # (mgmt/jump mreza zauzima .0.0/24).
  developer_cidr = {
    for k, i in local.developer_index :
    k => cidrsubnet(var.network_cidr_base, 8, i + 1)
  }
}
