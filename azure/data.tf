# Trenutna pretplata (za scope custom role i role assignmenata).
data "azurerm_subscription" "current" {}

# Trenutni Entra tenant.
data "azuread_client_config" "current" {}
