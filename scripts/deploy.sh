#!/usr/bin/env bash
# =============================================================================
# Jedinstvena ulazna skripta za TechSprint okolinu.
# Prima putanju do CSV-a (ime;prezime;rola) i kreira infrastrukturu za
# varijabilan broj korisnika. Pokrece se jednom.
#
# Koristenje:
#   ./scripts/deploy.sh <csv> [openstack|azure|both] [validate|plan|apply]
# Primjer:
#   ./scripts/deploy.sh data/users.csv openstack validate
#
# Zadana akcija je "validate"; plan i apply zahtijevaju pristup oblaku i dovoljnu kvotu.
# =============================================================================
set -euo pipefail

CSV="${1:?Navedi putanju do CSV-a, npr. data/users.csv}"
CLOUD="${2:-both}"
ACTION="${3:-validate}"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CSV_ABS="$(cd "$(dirname "$CSV")" && pwd)/$(basename "$CSV")"

if [ ! -f "$CSV_ABS" ]; then
  echo "CSV ne postoji: $CSV_ABS" >&2
  exit 1
fi

run_cloud() {
  local dir="$1"
  if [ ! -d "$ROOT/$dir" ]; then
    echo "==> preskacem $dir (direktorij ne postoji)"
    return 0
  fi
  echo "==> $dir : init"
  terraform -chdir="$ROOT/$dir" init -input=false >/dev/null
  echo "==> $dir : $ACTION"
  case "$ACTION" in
    validate) terraform -chdir="$ROOT/$dir" validate ;;
    plan)     terraform -chdir="$ROOT/$dir" plan  -input=false -var="csv_path=$CSV_ABS" ;;
    apply)    terraform -chdir="$ROOT/$dir" apply -input=false -auto-approve -var="csv_path=$CSV_ABS" ;;
    *)        echo "Nepoznata akcija: $ACTION" >&2; exit 1 ;;
  esac
}

echo "CSV: $CSV_ABS | cloud: $CLOUD | akcija: $ACTION"
case "$CLOUD" in
  openstack) run_cloud openstack ;;
  azure)     run_cloud azure ;;
  both)      run_cloud openstack; run_cloud azure ;;
  *)         echo "Nepoznat cloud: $CLOUD (openstack|azure|both)" >&2; exit 1 ;;
esac

echo "Gotovo."
