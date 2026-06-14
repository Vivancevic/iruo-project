# Konvencija imenovanja i tagiranja

Vrijedi za obje okoline (OpenStack i Azure). Cilj je da iz imena resursa odmah
vidimo cijemu programeru pripada, koje je okruzenje i koji je tip resursa, te da
se svi resursi mogu filtrirati po tagovima.

## Pravilo imenovanja

Osnovni obrazac spaja, odvojeno crticom, prefiks, okruzenje, vlasnika i tip
resursa, uz opcionalni redni broj na kraju. Primjer:

```
ts-test-luka-lukic-app-01
```

- prefiks je uvijek `ts` (projekt TechSprint)
- okruzenje je `test` (testna okolina)
- vlasnik je korisnicko ime iz CSV-a u obliku `ime-prezime` (npr. `luka-lukic`),
  `lead` za voditelja tima, ili `shared` za zajednicke resurse (npr. ulazni jump host)
- tip je kratica vrste resursa iz tablice ispod
- redni broj je dvoznamenkast i dodaje se samo kad istog resursa ima vise (`app-01`, `app-02`)

Sve je malim slovima, rijeci se odvajaju crticom. Korisnicko ime se sanitizira
(razmaci i tocke u crtice, makni dijakritiku).

### Kratice tipova resursa

| Resurs | Kratica |
|---|---|
| Virtualna mreza / VNet | net |
| Podmreza / subnet | snet |
| Router | rtr |
| Jump host / bastion | jump |
| Aplikacijska (Moodle) instanca | app |
| Instanca voditelja tima | leadvm |
| Load balancer | lb |
| Disk / volume | disk |
| Security group / NSG | sg |
| Application security group (Azure) | asg |
| Objektna pohrana (container / blob) | obj |
| Datotecna pohrana (share / files) | files |
| Resource group (Azure) | rg |
| Managed identity (Azure) | mi |
| Javni IP | pip |
| Azure Bastion | bas |

### Primjeri

- OpenStack mreza programera Luke: `ts-test-luka-lukic-net`
- OpenStack zajednicki jump host: `ts-test-shared-jump`
- OpenStack prvi Moodle VM Marka: `ts-test-marko-maric-app-01`
- Azure resource group Marka: `ts-test-marko-maric-rg`
- Azure NSG Ane (lead): `ts-test-lead-sg`

### Iznimka: Azure Storage Account

Azure storage account ime mora biti 3 do 24 znaka, samo mala slova i brojke, bez
crtica, i globalno jedinstveno. Zato za njega ne vrijedi obrazac s crticama nego se
bez razmaka spajaju `ts`, okruzenje, skraceno ime vlasnika, tip resursa i nasumicni
sufiks. Primjer za objektnu pohranu programera Luke:

```
tstestlukaobj7f3a
```

Zadnja cetiri znaka (`7f3a`) kratki su nasumicni sufiks koji generira `random_string`
resurs radi jedinstvenosti.

## Tagiranje

Svi resursi koji podrzavaju tagove dobivaju barem ova dva taga, kako trazi
projektni zadatak:

| Tag | Vrijednost |
|---|---|
| project | techsprint |
| environment | testing |

Uz to dodajemo i operativno korisne tagove:

| Tag | Vrijednost |
|---|---|
| owner | korisnicko ime iz CSV-a (ili `shared`) |
| role | developer ili devops_lead |
| managed_by | terraform |

### Kako se primjenjuje po cloudu

Azure: definiramo `local.common_tags` s gornjim parovima i u svaki resurs ide
`tags = merge(local.common_tags, { owner = ..., role = ... })`. AzureRM provider
nema tagove na razini providera, pa se mapa eksplicitno mergea svuda.

OpenStack: nema jedinstveni sustav tagova kao Azure. Zato:
- Nova instance koriste `metadata` mapu za iste parove
- Neutron resursi (network, subnet, router, security group) podrzavaju `tags` listu
- Cinder volumeni i Swift kontejneri koriste metadata

Ta razlika je sama po sebi tocka za usporedbu OpenStack vs Azure u dokumentaciji:
Azure ima ujednaceno tagiranje kroz sve servise, dok je kod OpenStacka tagiranje
nejednako i ovisi o pojedinom servisu.
