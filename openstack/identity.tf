# =============================================================================
# Keystone IAM: projekti (tenanti), korisnici, grupe, role
# Model pristupa:
#   - svaki programer dobiva svoj projekt (izolacija tenanta)
#   - programer ima rolu member samo na svom projektu -> vidi i upravlja samo
#     svojim resursima (ukljucujuci start/stop svojih instanci)
#   - voditelj (devops_lead) ima rolu admin na svim projektima programera ->
#     pristup i kontrola nad svim VM-ovima
# Napomena: resursi (mreze, instance, pohrana) nose naziv i tagove po programeru,
# a ovaj IAM sloj definira model izolacije i pristupa koji se vezuje uz pojedini
# projekt programera.
# =============================================================================

# Projekt po programeru
resource "openstack_identity_project_v3" "dev" {
  for_each    = local.developers
  name        = "${local.name_prefix}-${each.key}-project"
  description = "Izolirani projekt za programera ${each.value.ime} ${each.value.prezime}"
  tags = [
    "project:${var.project_tag}",
    "environment:${var.environment_tag}",
  ]
}

# Grupe po roli
resource "openstack_identity_group_v3" "developers" {
  name        = "${local.name_prefix}-developers"
  description = "Grupa programera (rola developer)"
}

resource "openstack_identity_group_v3" "leads" {
  name        = "${local.name_prefix}-leads"
  description = "Grupa voditelja (rola devops_lead)"
}

# Inicijalne lozinke korisnika (svaka razlicita)
resource "random_password" "user" {
  for_each = local.users
  length   = 20
  special  = true
}

# Korisnici iz CSV-a
resource "openstack_identity_user_v3" "this" {
  for_each           = local.users
  name               = each.value.username
  password           = random_password.user[each.key].result
  description        = "${each.value.ime} ${each.value.prezime} (${each.value.rola})"
  default_project_id = each.value.is_lead ? null : openstack_identity_project_v3.dev[each.key].id
}

# Clanstvo u grupama
resource "openstack_identity_user_membership_v3" "developer" {
  for_each = local.developers
  user_id  = openstack_identity_user_v3.this[each.key].id
  group_id = openstack_identity_group_v3.developers.id
}

resource "openstack_identity_user_membership_v3" "lead" {
  for_each = local.leads
  user_id  = openstack_identity_user_v3.this[each.key].id
  group_id = openstack_identity_group_v3.leads.id
}

# Programer: rola member na vlastitom projektu
resource "openstack_identity_role_assignment_v3" "developer_own" {
  for_each   = local.developers
  user_id    = openstack_identity_user_v3.this[each.key].id
  project_id = openstack_identity_project_v3.dev[each.key].id
  role_id    = data.openstack_identity_role_v3.member.id
}

# Voditelj: rola admin na SVIM projektima programera (kartezijev produkt leads x developers)
locals {
  lead_assignments = merge([
    for lk in keys(local.leads) : {
      for dk in keys(local.developers) :
      "${lk}--${dk}" => { lead_key = lk, dev_key = dk }
    }
  ]...)
}

resource "openstack_identity_role_assignment_v3" "lead_all" {
  for_each   = local.lead_assignments
  user_id    = openstack_identity_user_v3.this[each.value.lead_key].id
  project_id = openstack_identity_project_v3.dev[each.value.dev_key].id
  role_id    = data.openstack_identity_role_v3.admin.id
}
