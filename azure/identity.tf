# =============================================================================
# Entra (Azure AD) korisnici i grupe iz CSV-a + RBAC model.
#   - programer: custom rola koja dopusta samo paljenje/gasenje VLASTITIH VM-ova,
#     dodijeljena na njegovu resource grupu (pristup samo svojim resursima)
#   - voditelj (grupa leads): ugradena rola Virtual Machine Contributor na svim
#     resource grupama (kontrola nad svim VM-ovima), pristup kroz jump host
# Napomena: kreiranje Entra korisnika i dodjela rola zahtijevaju povisene ovlasti
# na tenantu (Entra) i ulogu User Access Administrator na pretplati; sam model
# pristupa opisan je u dokumentaciji.
# =============================================================================

resource "random_password" "user" {
  for_each = local.users
  length   = 20
  special  = true
}

resource "azuread_user" "this" {
  for_each            = local.users
  user_principal_name = "${each.value.username}@${var.entra_domain}"
  display_name        = "${each.value.ime} ${each.value.prezime}"
  mail_nickname       = replace(each.value.username, "-", "")
  password            = random_password.user[each.key].result
}

resource "azuread_group" "developers" {
  display_name     = "${local.name_prefix}-developers"
  security_enabled = true
}

resource "azuread_group" "leads" {
  display_name     = "${local.name_prefix}-leads"
  security_enabled = true
}

resource "azuread_group_member" "developer" {
  for_each         = local.developers
  group_object_id  = azuread_group.developers.object_id
  member_object_id = azuread_user.this[each.key].object_id
}

resource "azuread_group_member" "lead" {
  for_each         = local.leads
  group_object_id  = azuread_group.leads.object_id
  member_object_id = azuread_user.this[each.key].object_id
}

# Custom rola: programer smije upravljati stanjem samo svojih VM-ova
resource "azurerm_role_definition" "vm_operator" {
  name        = "${local.name_prefix}-vm-operator"
  scope       = data.azurerm_subscription.current.id
  description = "Programer moze citati i paliti/gasiti/restartati svoje VM-ove, bez izmjene infrastrukture"

  permissions {
    actions = [
      "Microsoft.Compute/virtualMachines/read",
      "Microsoft.Compute/virtualMachines/start/action",
      "Microsoft.Compute/virtualMachines/restart/action",
      "Microsoft.Compute/virtualMachines/deallocate/action",
      "Microsoft.Compute/virtualMachines/powerOff/action",
      "Microsoft.Resources/subscriptions/resourceGroups/read",
    ]
    not_actions = []
  }

  assignable_scopes = [data.azurerm_subscription.current.id]
}

# Programer: custom rola na vlastitoj resource grupi
resource "azurerm_role_assignment" "dev_own" {
  for_each           = local.developers
  scope              = module.developer_env[each.key].rg_id
  role_definition_id = azurerm_role_definition.vm_operator.role_definition_resource_id
  principal_id       = azuread_user.this[each.key].object_id
}

# Voditelj (grupa): Virtual Machine Contributor na svim resource grupama
locals {
  all_rg_ids = merge(
    { for k, m in module.developer_env : k => m.rg_id },
    { hub = azurerm_resource_group.hub.id }
  )
}

resource "azurerm_role_assignment" "lead_all" {
  for_each             = local.all_rg_ids
  scope                = each.value
  role_definition_name = "Virtual Machine Contributor"
  principal_id         = azuread_group.leads.object_id
}
