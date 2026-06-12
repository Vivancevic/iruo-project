# IRUO projekt: TechSprint multi-cloud test okoline

Automatizirano kreiranje izoliranih test-okolina za programere agencije TechSprint,
za testiranje aplikacije Moodle. Ista arhitektura realizirana je na dva pružatelja,
OpenStacku (Red Hat OpenStack Platform, CL110) i Microsoft Azureu, kako bi se mogli
usporediti. Cijela infrastruktura opisana je kodom (IaC) u Terraformu i vođena je
CSV datotekom s popisom korisnika.

## Struktura repozitorija

```
iruo-project/
  openstack/   Terraform za OpenStack (mreže, instance, pohrana, Keystone IAM)
    developer-env/   modul koji opisuje jednu izoliranu okolinu programera
  azure/       Terraform za Azure (VNet, VM-ovi, pohrana, Entra ID i RBAC)
    developer-env/   isti model okoline u Azure izvedbi
  data/        users.csv s popisom korisnika i rola (ime;prezime;rola)
  scripts/     deploy.sh za pokretanje nad jednim ili oba oblaka
  docs/        dokumentacija, dijagrami, konvencija imenovanja i procjena troškova
```

Korijen svake okoline sadrži definicije pružatelja, varijable, lokalne vrijednosti,
data izvore, upravljanje identitetom i zajedničke resurse (jump host), dok modul
`developer-env` opisuje sve što dobiva pojedini programer.

## Pokretanje

Sve se pokreće jednom naredbom, s putanjom do CSV-a:

```
./scripts/deploy.sh data/users.csv
```

Zadana radnja je `terraform validate`, a skripta podržava i `plan` te `apply`, uz
izbor oblaka (`openstack`, `azure` ili oba). CSV se čita funkcijom `csvdecode()`, pa
svaki korisnik kroz `for_each` dobiva vlastitu izoliranu okolinu. Broj okolina ovisi
isključivo o broju redaka u CSV-u, bez izmjene koda.

## Alat

Korišten je Terraform (HCL), koji projektni zadatak izrijekom navodi kao dozvoljeni
IaC alat. Od verzije 1.6 Terraform je pod BSL licencom (source-available), dok je
OpenTofu potpuno otvorenokodna i drop-in kompatibilna alternativa (MPL licenca);
isti HCL kod radi na oba.

## Status

Kod za oba oblaka (OpenStack i Azure) prolazi `terraform validate`. Dokumentacija,
dijagrami arhitekture, procjena troškova i konvencija imenovanja nalaze se u mapi
`docs/`. Zadana razina pokretanja je `validate`; `plan` i `apply` zahtijevaju pristup
oblaku s dovoljnom kvotom i ovlastima.
