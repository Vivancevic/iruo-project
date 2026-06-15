# Sažetak

Projekt rješava potrebu IT agencije TechSprint za automatiziranim i izoliranim
testnim okolinama za sustav za e-učenje Moodle. Cilj je da svaki programer
jednim pokretanjem dobije vlastitu okolinu, neovisno o tome koliko programera tim
trenutno ima. Rješenje je u cijelosti opisano kodom, principom infrastrukture kao
koda, pomoću alata Terraform, i to za dva oblaka: OpenStack kao privatni oblak
(okruženje Red Hat Academy CL110) i Microsoft Azure kao javni oblak. Time je
omogućena i usporedba istog rješenja na dvije platforme. Broj i uloge korisnika
čitaju se iz jedne CSV datoteke u formatu ime;prezime;rola, pa se ista
konfiguracija primjenjuje na proizvoljan broj programera bez izmjene koda. Svaka
okolina sadrži dvije Moodle instance iza internog balansera opterećenja, dva
diska po instanci, objektnu i datotečnu pohranu te mrežnu izolaciju s jednom
javnom pristupnom točkom. Identitetom i pravima upravlja se kroz Keystone na
OpenStacku, odnosno Entra ID i RBAC na Azureu, uz načelo najmanje privilegije.
Cjelokupni kod uspješno prolazi provjeru naredbom terraform validate.

# Uvod

Agencija TechSprint razvija prilagodbe i proširenja sustava Moodle za više
klijenata istovremeno. Svaki programer treba vlastitu testnu okolinu u kojoj može
neovisno raditi, bez utjecaja na rad ostalih članova tima. Ručno postavljanje
takvih okolina je sporo, sklono pogreškama i teško se ponavlja na jednak način,
a problem raste sa svakim novim programerom. Zadatak je osmisliti rješenje koje
automatizirano stvara izolirane i međusobno odvojene okoline, pri čemu se broj
okolina određuje brojem zapisa u ulaznoj datoteci, a ne ručnom intervencijom.

Ovakvi se problemi u praksi rješavaju pristupom infrastrukture kao koda, gdje se
cijela okolina opisuje deklarativnim datotekama koje alat zatim pretvara u
stvarne resurse. Najčešći alati su Terraform i njegova istovjetna inačica
OpenTofu, koji rade s velikim brojem pružatelja usluga oblaka, te alati vezani uz
pojedinu platformu, primjerice Heat na OpenStacku ili Bicep i ARM predlošci na
Azureu. Prednost Terraforma je što istim jezikom i istim načinom rada opisuje
resurse na različitim oblacima, što je za ovaj projekt bitno jer se rješenje radi
i za OpenStack i za Azure.

Za rješavanje problema odabran je Terraform, a ulazni podaci o korisnicima
smješteni su u CSV datoteku koju kod čita i pretvara u mapu korisnika. Nad tom se
mapom funkcijom for_each stvara po jedna izolirana okolina za svakog programera s
ulogom developer, dok korisnik s ulogom devops_lead dobiva nadzor nad svim
okolinama. Cijela logika izolacije, mreže, pohrane, balansiranja opterećenja i
upravljanja identitetom napisana je dvaput, jednom za OpenStack i jednom za
Azure, kako bi se platforme mogle usporediti.

Rezultat je skup Terraform skripti koje za oba oblaka uspješno prolaze provjeru
ispravnosti (terraform validate), četiri arhitektonska dijagrama te procjena
mjesečnih troškova za Azure. Skripte se predaju bez
stvarnog pokretanja (deploya), budući da raspoloživa kvota na CL110 i prava na
Azure pretplati nisu dovoljni za potpuni deploy. Skripte su pisane tako da u
potpunosti opisuju traženu infrastrukturu i model pristupa. Sljedeći korak,
izvan opsega ovog projekta, bio bi stvarni deploy u okruženju s dovoljnom kvotom
i pravima te dovršetak automatske instalacije Moodlea kroz cloud-init.

Izvorni kod cijelog rješenja javno je dostupan u repozitoriju na adresi
https://github.com/Vivancevic/iruo-project.

# Razrada

## Odabir elemenata i otvoreni kod

Za opis infrastrukture odabran je Terraform jer istim alatom i istim načinom rada
pokriva oba ciljana oblaka, ima zrele i službeno održavane pružatelje za
OpenStack i Azure te velik broj primjera i dokumentacije [3]. Terraform je
slobodan softver dostupan pod licencom koja dopušta korištenje u nastavi i
projektima. Za potpuno otvorenu alternativu postoji i OpenTofu, istovjetna
zamjena nastala odvajanjem od Terraforma; kod napisan u ovom projektu radi i s
OpenTofuom bez izmjena, pa odabir između to dvoje ne mijenja rješenje.

Operativni sustav instanci je Rocky Linux 9, besplatna distribucija
kompatibilna s Red Hat Enterprise Linuxom, što odgovara okruženju CL110 i dolazi
kao gotova slika i na Azure tržnici. Aplikacija koja se na njima poslužuje je
Moodle, sustav za e-učenje otvorenog koda [4].

Za pojedine elemente okoline odabrane su sljedeće komponente i tipovi resursa:

| Element | OpenStack | Azure | Obrazloženje |
|---|---|---|---|
| Računalne instance | flavor m1.medium (2 vCPU / 4 GB) | Standard_B2s (2 vCPU / 4 GB) | dovoljno za testni Moodle, tražena veličina iz zadatka |
| Jump host | flavor m1.small | Standard_B1s | mala instanca, služi samo kao pristupna točka |
| Balanser opterećenja | Octavia (interni) | Azure Load Balancer Standard (interni) | raspoređuje promet na dvije Moodle instance |
| Objektna pohrana | Swift kontejner | Storage Account, Blob spremnik | za datoteke aplikacije |
| Datotečna pohrana | Manila, NFS dijeljenje | Storage Account, File share | za sigurnosne kopije |
| Drugi disk po instanci | Cinder volumen 20 GB | Managed Disk 20 GB | odvajanje podataka od sustavskog diska |
| Upravljanje identitetom | Keystone | Entra ID + Azure RBAC | korisnici, grupe, role iz CSV-a |

Tablica 1. Odabrani elementi okoline po oblaku

Balanser opterećenja stavljen je ispred dvije Moodle instance kako bi se
simulirala visoka dostupnost i ravnomjerno raspoređivanje prometa. Na OpenStacku
je to interni Octavia balanser, a na Azureu interni Load Balancer razine
Standard. Na Azureu je uz balanser opterećenja postojala i mogućnost odabira
usluge Application Gateway, koja radi na aplikacijskoj razini i nudi naprednije
usmjeravanje prometa po sadržaju zahtjeva te ugrađeni vatrozid za web aplikacije.
Za potrebe testne okoline koja samo dijeli promet na dvije jednake instance
odabran je obični balanser opterećenja jer je jednostavniji i jeftiniji, dok bi
Application Gateway imao smisla tek u produkciji s više različitih usluga iza
jedne ulazne točke.

Diskovi instanci su odvojeni na sustavski disk, koji nastaje iz slike operativnog
sustava, i zaseban podatkovni disk veličine 20 GB na koji se u testnoj okolini
spremaju podaci aplikacije. Time se podaci odvajaju od operativnog sustava, što
olakšava održavanje i zamjenu instance bez gubitka podataka. Za testnu okolinu
odabran je standardni tip diska (na Azureu Standard_LRS) jer je jeftiniji, dok bi
se za produkciju uzeo brži SSD disk.

## Konvencija imenovanja i tagiranje resursa

Svi resursi imenuju se po jedinstvenom obrascu koji spaja prefiks, oznaku okoline,
vlasnika i tip resursa, uz redni broj na kraju kada postoji više resursa istog
tipa. Predznak `ts` označava agenciju TechSprint, oznaka okoline je `test`, vlasnik
je ime i prezime programera ili oznaka `hub` odnosno `shared` za zajedničke resurse,
a posljednji dio je kratka oznaka vrste resursa. Primjerice, mreža programera Luke Lukića
zove se `ts-test-luka-lukic-net`, a njegova resource grupa na Azureu
`ts-test-luka-lukic-rg`. Ovakvo imenovanje odmah pokazuje kome resurs pripada i
čemu služi, što je važno kada u jednom oblaku istovremeno postoji više okolina.

Iznimka je naziv Azure Storage Accounta, koji po Azure pravilima mora biti
globalno jedinstven, dug između 3 i 24 znaka te smije sadržavati samo mala slova
i brojke, bez crtica. Zbog toga se za njega koristi poseban oblik `ts` + skraćeno
ime vlasnika + slučajni niz od šest znakova, čime se izbjegava sudar imena.

Resursi se dodatno označavaju (tagiraju) parovima ključ-vrijednost. Obavezni
tagovi su `project:techsprint` i `environment:testing`, a dodaju se i operativni
tagovi `managed_by:terraform`, `owner` s imenom programera i `role` s ulogom. Na
Azureu se tagovi postavljaju izravno na resurse i resource grupe, dok se na
OpenStacku koriste tagovi i metapodaci na resursima koji to podržavaju. Tagovi
služe za grupiranje, pretraživanje, praćenje troškova i razlikovanje okolina.

## Usporedba ponude OpenStack i Azure te procjena troškova

OpenStack je sustav za izgradnju privatnog oblaka, gdje organizacija sama
upravlja vlastitom infrastrukturom, dok je Azure javni oblak gdje se resursi
unajmljuju od pružatelja i plaćaju po potrošnji. Iako se koncepti poklapaju,
nazivi i način rada se razlikuju. Tablica 2 prikazuje usporedne usluge koje su
korištene u ovom projektu.

| Funkcija | OpenStack | Azure |
|---|---|---|
| Računalne instance | Nova | Virtual Machines |
| Mreža | Neutron (mreža, podmreža, usmjerivač) | Virtual Network i podmreže |
| Povezivanje i izolacija | zaseban projekt i mreža po programeru | zaseban VNet i resource grupa, peering samo na hub |
| Objektna pohrana | Swift | Storage Account (Blob) |
| Datotečna pohrana | Manila (NFS) | Storage Account (Files) |
| Blok pohrana (diskovi) | Cinder | Managed Disks |
| Balanser opterećenja | Octavia | Load Balancer / Application Gateway |
| Javni pristup | floating IP | Public IP |
| Upravljanje identitetom | Keystone (projekti, korisnici, grupe, role) | Entra ID i Azure RBAC |
| Opis infrastrukture | Terraform (pružatelj openstack) | Terraform (pružatelji azurerm i azuread) |

Tablica 2. Usporedba korištenih usluga OpenStacka i Azurea

Glavna razlika u modelu izolacije je u tome što OpenStack izolaciju gradi kroz
zasebne projekte (tenante) i zasebne mreže s usmjerivačima, dok Azure koristi
zasebne resource grupe i virtualne mreže koje se povezuju mehanizmom peeringa.
Kod upravljanja identitetom OpenStack ima ugrađen Keystone s projektima i rolama
member i admin, dok Azure razdvaja identitet (Entra ID) od dodjele prava (RBAC),
gdje se uz ugrađene role mogu definirati i vlastite (custom) role.

Za Azure je izrađena procjena mjesečnih troškova za regiju West Europe po modelu
plaćanja po potrošnji. Cijene su približne, preuzete iz Azure kalkulatora i
zaokružene, a detaljna razrada nalazi se u pratećem dokumentu procjene troškova.
Tablica 3 prikazuje glavne stavke za jednu testnu okolinu s dva programera i
zajedničkim hubom.

| Dio | Glavne stavke | Iznos / mjesec |
|---|---|---|
| Po programeru | 2 VM-a B2s, 4 diska, balanser, Storage Account | ~87 EUR |
| Hub (zajednički) | jump VM B1s, disk, javni IP | ~12 EUR |
| Ukupno (2 programera + hub) | | ~186 EUR |

Tablica 3. Procjena mjesečnih troškova za Azure (West Europe, po potrošnji)

Trošak raste približno linearno, oko 87 EUR mjesečno po svakom dodatnom
programeru. Najveći dio troška su virtualne instance, pa se gašenjem
(deallocate) izvan radnog vremena plaća samo disk i javni IP, čime se račun
znatno smanjuje. Za pristup je odabran jump host umjesto usluge Azure Bastion,
koja bi koštala oko 140 EUR mjesečno i tražila vlastiti javni IP, što bi bilo i
skuplje i u suprotnosti sa zahtjevom da javni IP ima samo jump host. Na
OpenStacku, kao privatnom oblaku u sklopu akademskog okruženja, nema izravnog
mjesečnog troška po resursu, već se troši dodijeljena kvota projekta.

## OpenStack arhitektura: mreže, pohrana i sigurnost

Svaki programer dobiva potpuno odvojenu mrežnu okolinu. Iz baznog raspona
10.10.0.0/16 svakom se programeru dodjeljuje vlastita podmreža veličine /24, pri
čemu prvi raspon 10.10.0.0/24 zauzima zajednička upravljačka mreža, a programeri
redom dobivaju 10.10.1.0/24, 10.10.2.0/24 i tako dalje. Mreža svakog programera
ima vlastiti usmjerivač s izlazom na vanjsku mrežu, čime instance imaju izlaz na
internet (kroz SNAT) bez izravne dostupnosti izvana. Programeri se međusobno ne
vide jer su im mreže odvojene, a jedina zajednička točka je upravljačka mreža
kroz koju prolazi jump host.

Jump host je jedini resurs s javnim (floating) IP-om i ujedno služi kao
upravljačka točka voditelja tima. On je višedomni (multi-homed), to jest ima
mrežnu karticu na upravljačkoj mreži, na koju je vezan javni IP, te po jednu
karticu na mreži svakog programera, kako bi se s njega moglo doći do svih
instanci. Pritom je u jump hostu isključeno prosljeđivanje paketa (IP forwarding)
preko cloud-inita, pa on ne usmjerava promet između mreža programera. Time
programeri ostaju međusobno izolirani iako jump host ima nogu u svakoj njihovoj
mreži.

Pristup je ograničen sigurnosnim grupama. Sigurnosna grupa jump hosta dopušta
dolazni SSH (port 22) s interneta, jer je on ulazna točka u sustav. Sigurnosna
grupa Moodle instanci dopušta SSH samo iz raspona vlastite podmreže programera,
budući da jump host do instance dolazi preko svoje kartice koja se nalazi u toj
istoj podmreži, te HTTP i HTTPS (portovi 80 i 443) također samo unutar podmreže,
odakle dolazi promet s balansera opterećenja. Instance tako nisu izravno
dostupne izvana, već samo kroz jump host i balanser.

Svaki programer ima dvije Moodle instance veličine 2 vCPU i 4 GB radne memorije,
postavljene radi simulacije visoke dostupnosti. Svaka instanca ima dva diska:
sustavski disk iz slike operativnog sustava i zaseban podatkovni disk od 20 GB
koji se priključuje kao drugi uređaj. Ispred instanci je interni Octavia
balanser opterećenja s osluškivačem na portu 80, bazenom poslužitelja po metodi
kružnog raspoređivanja (round robin), dvama članovima (po jedan za svaku
instancu) i nadzornikom zdravlja koji provjerava dostupnost putem HTTP zahtjeva.

Za pohranu se koriste dvije vrste usluga. Objektna pohrana je Swift spremnik u
koji se spremaju datoteke aplikacije, a pristup mu je po načelu najmanje
privilegije ograničen samo na projekt tog programera. Datotečna pohrana je Manila
NFS dijeljenje veličine 20 GB, namijenjeno sigurnosnim kopijama, vezano na mrežu
programera, s dopuštenim pristupom samo iz raspona njegove podmreže. Priključivanje
podatkovnog diska i pohrane na instance opisano je u cloud-init datoteci koja se
izvršava pri prvom pokretanju instance. Ilustracija 1 prikazuje opisani ustroj
mreže, instanci, balansera i pohrane za jednog programera, uz zajednički jump
host.

![Ilustracija 1. OpenStack arhitektura jedne izolirane okoline s jump hostom](diagrams/01-openstack-arhitektura.png)

## OpenStack upravljanje identitetom (IAM)

Upravljanje identitetom izvedeno je kroz Keystone. Svaki programer dobiva vlastiti
projekt (tenant), čime se na razini identiteta ostvaruje odvajanje resursa.
Korisnici se stvaraju iz CSV datoteke, svaki sa zasebnom slučajno generiranom
lozinkom duljine 20 znakova. Postoje dvije grupe, jedna za programere i jedna za
voditelje, a korisnici se prema svojoj ulozi iz CSV-a dodjeljuju odgovarajućoj
grupi.

Model prava slijedi načelo najmanje privilegije. Programer dobiva rolu member
samo na vlastitom projektu, pa vidi i upravlja isključivo svojim resursima,
uključujući paljenje i gašenje vlastitih instanci. Voditelj tima (uloga
devops_lead) dobiva rolu admin na svim projektima programera, čime ima nadzor i
kontrolu nad svim instancama. Dodjela prava voditelju izvedena je kao kombinacija
svih voditelja sa svim projektima programera, pa rješenje ispravno radi i ako se
kasnije doda još voditelja ili programera. Ilustracija 2 prikazuje vezu od CSV-a
preko korisnika i grupa do projekata i dodijeljenih rola.

![Ilustracija 2. OpenStack upravljanje identitetom: korisnici, grupe, projekti i role](diagrams/02-openstack-iam.png)

Infrastrukturni resursi nose naziv i tagove po programeru, dok ovaj sloj
identiteta opisuje model izolacije i pristupa koji svakog programera vezuje uz
vlastiti projekt.

## Azure arhitektura: mreže i pohrana

Na Azureu je primijenjena topologija glavčine i žbica (hub i spoke). Zajednički
hub sadrži resource grupu, virtualnu mrežu i jump host, dok svaki programer dobiva
vlastitu žbicu, to jest zasebnu resource grupu i virtualnu mrežu. Žbice su
mehanizmom peeringa povezane samo s hubom, a ne i međusobno, čime se postiže
izolacija programera. Iz baznog raspona 10.20.0.0/16 hub zauzima 10.20.0.0/24, a
svaki programer dobiva svoj /24 raspon.

Jump host u hubu jedini ima javni IP (razine Standard, statički) i predstavlja
jedinu ulaznu točku u sustav. Njegova sigurnosna grupa (NSG) dopušta dolazni SSH
s interneta. Mrežne postavke žbice kombiniraju sigurnosnu grupu (NSG) i
aplikacijsku sigurnosnu grupu (ASG). Aplikacijska sigurnosna grupa okuplja mrežne
kartice Moodle instanci, pa se pravila pišu prema toj grupi umjesto prema
pojedinačnim adresama. Postavljena su tri pravila: SSH (port 22) dopušten samo iz
raspona huba, jer programer i voditelj do instanci dolaze kroz jump host; HTTP i
HTTPS (portovi 80 i 443) dopušteni unutar virtualne mreže, odakle dolazi promet
balansera; te zasebno pravilo koje dopušta provjeru zdravlja s servisne oznake
AzureLoadBalancer na portu 80, bez kojeg interni balanser ne bi mogao provjeravati
dostupnost instanci.

Svaki programer ima dvije Moodle instance veličine Standard_B2s (2 vCPU i 4 GB), s
po dva diska, sustavskim i zasebnim podatkovnim diskom od 20 GB. Ispred njih je
interni Azure Load Balancer razine Standard, s privatnom ulaznom adresom, bazenom
poslužitelja, TCP provjerom zdravlja na portu 80 i pravilom koje promet s porta 80
prosljeđuje instancama. Mrežne kartice obiju instanci pridružene su bazenu
balansera i aplikacijskoj sigurnosnoj grupi.

Za pohranu se koristi Storage Account s dvije usluge: Blob spremnik za datoteke
aplikacije i File share od 20 GB za sigurnosne kopije. Pristup spremniku Blob nije
otvoren, već ide preko korisnički dodijeljenog upravljanog identiteta (managed
identity) koji je pridružen instancama. Tom je identitetu po načelu najmanje
privilegije dodijeljena samo rola Storage Blob Data Contributor i to samo na tom
Storage Accountu, pa instance mogu pristupati svojim podacima bez pohranjivanja
lozinki ili ključeva u konfiguraciji. Ilustracija 3 prikazuje topologiju huba i
žbica s mrežama, instancama, balanserom i pohranom.

![Ilustracija 3. Azure arhitektura po modelu glavčine i žbica (hub i spoke)](diagrams/03-azure-arhitektura.png)

## Azure upravljanje pravima (RBAC)

Na Azureu je identitet odvojen od dodjele prava. Korisnici se iz CSV datoteke
stvaraju u Entra ID-u, svaki sa svojim glavnim korisničkim imenom (UPN) oblika
ime-prezime na domeni te zasebnom slučajnom lozinkom. Kao i na OpenStacku, postoje
grupa programera i grupa voditelja, a korisnici se prema ulozi raspoređuju u
odgovarajuću grupu.

Resursi su posloženi u hijerarhiju resource grupa, po jedna za svakog programera i
jedna za hub. Prava se dodjeljuju mehanizmom RBAC. Za programere je definirana
vlastita (custom) rola pod nazivom ts-test-vm-operator, koja dopušta čitanje te
paljenje, ponovno pokretanje, zaustavljanje i gašenje virtualnih instanci, ali ne
i izmjenu infrastrukture. Ta se rola programeru dodjeljuje samo na njegovoj
resource grupi, pa programer može upravljati stanjem isključivo svojih instanci.
Voditelju, odnosno grupi voditelja, dodjeljuje se ugrađena rola Virtual Machine
Contributor na svim resource grupama, uključujući hub, čime ima kontrolu nad svim
instancama, a do njih pristupa kroz jump host. Ilustracija 4 prikazuje vezu od
CSV-a preko korisnika i grupa do resource grupa i dodijeljenih rola.

![Ilustracija 4. Azure RBAC: korisnici, grupe, role i resource grupe](diagrams/04-azure-rbac.png)

Stvaranje korisnika u Entra ID-u i dodjela rola u stvarnosti zahtijevaju prava
administratora Entra ID-a i administratora pristupa korisnika, kojih na
raspoloživoj pretplati nema. Zbog toga je ovaj dio, kao i ostatak projekta,
napisan i provjeren bez pokretanja, a dokumentacija opisuje model pristupa.

## Automatizacija i kod

Ulazni podaci o korisnicima nalaze se u datoteci data/users.csv u formatu
ime;prezime;rola. Terraform ima ugrađenu funkciju csvdecode, ali ona očekuje
zarez kao razdjelnik, dok je u zadatku razdjelnik točka-zarez. Zbog toga se prije
čitanja u sadržaju datoteke točka-zarez zamijeni zarezom, a zatim se funkcijom
csvdecode dobije popis zapisa. Iz tog se popisa gradi mapa korisnika s ključem
oblika ime-prezime, iz koje se izdvajaju programeri (uloga developer) i voditelji
(uloga devops_lead).

Nad mapom programera funkcijom for_each poziva se modul developer-env, koji za
svakog programera stvara cijelu njegovu okolinu. Time je broj okolina određen
isključivo brojem programera u CSV-u, pa se dodavanjem retka u datoteku dobiva
nova okolina bez ikakve izmjene koda. Trenutni CSV sadrži dva programera i jednog
voditelja.

Repozitorij je podijeljen na dvije glavne mape, openstack i azure, koje dijele
isti način čitanja CSV-a i istu logiku, a razlikuju se u resursima pojedine
platforme. Svaka mapa sadrži datoteke s definicijama pružatelja, varijabli,
lokalnih vrijednosti, identiteta, zajedničkih resursa te modul developer-env s
opisom jedne okoline. Pokretanje je objedinjeno u skripti deploy.sh, koja prima
putanju do CSV-a, izbor oblaka (openstack, azure ili oba) i radnju. Zadana radnja
je validate, kojom se bez spajanja na oblak provjerava ispravnost koda. Naredbom
`./scripts/deploy.sh data/users.csv both validate` provjeravaju se obje okoline, i
obje uspješno prolaze.

Terraform skripte predaju se bez stvarnog
pokretanja (deploya), jer raspoloživa kvota na CL110 i prava na Azure pretplati
nisu dovoljni za potpuni deploy. Provjera ispravnosti (terraform validate)
potvrđuje da je kod sintaksno i logički ispravan i da bi se u okruženju s
dovoljnom kvotom i pravima mogao i pokrenuti. Osjetljivi podaci, poput lozinki i
privatnih ključeva, ne nalaze se u kodu nego u datotekama izvan repozitorija, što
je osigurano popisom zanemarenih datoteka.

# Zaključak

U sklopu projekta osmišljeno je i kodom opisano rješenje za automatizirano
stvaranje izoliranih testnih okolina za Moodle, za potrebe agencije TechSprint.
Rješenje je izvedeno principom infrastrukture kao koda pomoću Terraforma, i to za
dva oblaka, privatni OpenStack i javni Azure, čime je omogućena izravna usporedba.
Broj okolina određuje se iz CSV datoteke, pa se ista konfiguracija primjenjuje na
proizvoljan broj programera bez izmjene koda. Svaka okolina sadrži dvije Moodle
instance iza internog balansera opterećenja, dva diska po instanci, objektnu i
datotečnu pohranu te mrežnu izolaciju s jednom javnom pristupnom točkom, dok je
upravljanje identitetom i pravima izvedeno uz načelo najmanje privilegije.

Usporedba dvaju oblaka pokazala je da se isti koncepti, izolacija, pohrana,
balansiranje i upravljanje pravima, na obje platforme mogu ostvariti, ali kroz
različite usluge i nazive. OpenStack izolaciju temelji na zasebnim projektima i
mrežama, a Azure na zasebnim resource grupama i virtualnim mrežama povezanim
peeringom; OpenStack ima objedinjen identitet i prava kroz Keystone, dok Azure
razdvaja Entra ID i RBAC uz mogućnost vlastitih rola. Cijeli kod za oba oblaka
uspješno prolazi provjeru ispravnosti. Predan je bez stvarnog pokretanja jer raspoloživa kvota i prava nisu dovoljni za
potpuni deploy,
a sljedeći bi korak bio upravo taj deploy te dovršetak automatske instalacije
Moodlea.

# Literatura

[1] OpenStack, "OpenStack Documentation", https://docs.openstack.org/ (pristupljeno 2026.)

[2] Microsoft, "Azure documentation", https://learn.microsoft.com/azure/ (pristupljeno 2026.)

[3] HashiCorp, "Terraform Documentation", https://developer.hashicorp.com/terraform/docs (pristupljeno 2026.)

[4] Moodle, "Moodle Documentation", https://docs.moodle.org/ (pristupljeno 2026.)

[5] OpenStack, "Octavia (Load Balancing) Documentation", https://docs.openstack.org/octavia/ (pristupljeno 2026.)

[6] Microsoft, "Azure Role-Based Access Control documentation", https://learn.microsoft.com/azure/role-based-access-control/ (pristupljeno 2026.)
