# Procjena mjesecnih troskova (Azure)

Procjena za testnu okolinu iz projekta: 2 programera + 1 voditelj (hub).
Pretpostavke: regija West Europe, pay-as-you-go, Linux, 730 sati mjesecno,
lagana testna upotreba (malo podataka i prometa). Cijene su priblizne, preuzete
iz Azure Pricing Calculatora i zaokruzene; stvarni iznos varira s upotrebom i
tecajem. Iznosi su u eurima mjesecno.

## Jedinicne cijene

| Resurs | Specifikacija | Cijena / mj |
|---|---|---|
| Virtualna masina B2s | 2 vCPU / 4 GB, Linux | ~30 EUR |
| Virtualna masina B1s | 1 vCPU / 1 GB, Linux (jump) | ~7 EUR |
| Managed disk (Standard HDD) | ~32 GB (S4) | ~1,4 EUR |
| Standard Load Balancer | do 5 pravila | ~18 EUR |
| Public IP | Standard, staticki | ~3,6 EUR |
| Storage Account | Standard LRS, lagana upotreba (Blob + Files) | ~3 EUR |
| VNet / Subnet / NSG / ASG / Managed Identity | - | 0 EUR |
| VNet peering | lagani promet | ~0,5 EUR |

## Trosak po programeru (spoke okolina)

| Stavka | Kolicina | Iznos / mj |
|---|---|---|
| VM B2s (Moodle) | 2 | ~60 EUR |
| Managed disk (OS + data po VM-u) | 4 | ~5,6 EUR |
| Standard Load Balancer | 1 | ~18 EUR |
| Storage Account (Blob + Files) | 1 | ~3 EUR |
| VNet peering | 1 | ~0,5 EUR |
| Managed Identity, VNet, NSG, ASG | - | 0 EUR |
| **Ukupno po programeru** | | **~87 EUR** |

## Trosak zajednickog dijela (hub)

| Stavka | Kolicina | Iznos / mj |
|---|---|---|
| Jump VM B1s | 1 | ~7 EUR |
| Managed disk (OS jump VM-a) | 1 | ~1,4 EUR |
| Public IP (Standard) | 1 | ~3,6 EUR |
| Hub VNet / NSG | - | 0 EUR |
| **Ukupno hub** | | **~12 EUR** |

## Ukupno za testnu okolinu (2 programera + hub)

| Dio | Iznos / mj |
|---|---|
| 2 programera (2 x 87) | ~174 EUR |
| Hub | ~12 EUR |
| **Ukupno** | **~186 EUR / mj** |

Trosak raste linearno: svaki dodatni programer dodaje oko **87 EUR mjesecno**.

## Napomene i optimizacije

- Najveci trosak su virtualne masine (oko dvije trecine ukupnog). Posto programeri
  imaju pravo Start/Deallocate nad svojim VM-ovima, gasenjem (deallocate) izvan
  radnog vremena placa se samo disk i Public IP, a ne i racunalno vrijeme, sto
  znatno smanjuje racun.
- Odabran je Standard Load Balancer jer je Basic u povlacenju; LB je interni
  (bez javnog IP-a) pa nema dodatnog troska javnog IP-a po programeru.
- Za pristup je odabran jump VM (B1s) umjesto Azure Bastiona. Azure Bastion kosta
  oko 0,19 EUR/sat (~140 EUR mjesecno) i trazi vlastiti javni IP, pa bi bio i
  skuplji i u suprotnosti sa zahtjevom "javni IP samo na jump hostu".
- Diskovi su Standard HDD (Standard_LRS) jer je rijec o testnoj okolini; za
  produkciju bi se uzeo Premium SSD uz visi trosak.
- Studentski Azure racun s kreditima moze ovaj iznos pokriti iz kredita, pa je
  stvarni placeni iznos moguce 0 EUR; gornja procjena je puna pay-as-you-go cijena.
