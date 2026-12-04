<p align="center">
  <img src="lt/assets/largeIcon.png" width="104" height="104" alt="">
</p>

<h1 align="center">YT be reklamų</h1>

<p align="center">
  <strong>„YouTube“ LG televizoriui: jūsų paskyra, 4K ir HDR – tik be reklamų.</strong><br>
  Diegiama šalia oficialios „YouTube“ programos ir jos neliečia.
</p>

<p align="center">
  <a href="https://github.com/liudasbo/youtube-tv-be-reklamu/releases/latest"><img alt="Naujausia versija" src="https://img.shields.io/github/v/release/liudasbo/youtube-tv-be-reklamu?label=versija&color=14b8a6"></a>
  <img alt="Tinka LG webOS televizoriams" src="https://img.shields.io/badge/LG-webOS-a50034">
  <img alt="Licencijos: GPL-3.0 ir BSD-3-Clause" src="https://img.shields.io/badge/licencijos-GPL--3.0%20%C2%B7%20BSD--3--Clause-64748b">
</p>

<p align="center">
  <a href="https://github.com/liudasbo/youtube-tv-be-reklamu/releases/latest"><strong>Atsisiųsti</strong></a> ·
  <a href="#diegimas"><strong>Diegimas</strong></a> ·
  <a href="#kokiems-televizoriams-tinka">Kokiems televizoriams tinka</a> ·
  <a href="#atnaujinimai">Atnaujinimai</a> ·
  <a href="#dažni-klausimai">Dažni klausimai</a> ·
  <a href="#in-english">English</a>
</p>

---

## Kas tai

„YT be reklamų“ – atviro kodo „YouTube“ programa LG išmaniesiems televizoriams. Ji naudoja tą patį „Cobalt“ variklį kaip oficiali programa ir atidaro tikrąją „YouTube“ televizorių sąsają, todėl viskas atrodo ir veikia įprastai: jūsų paskyra, prenumeratos, istorija ir rekomendacijos lieka savo vietose. Pridėtas tik reklamų filtras ir keli patogumai.

| Savybė | Ką tai reiškia |
|---|---|
| **Be reklamų** | Reklamos pašalinamos iš vaizdo įrašų, o pradžios ekrane nelieka remiamų („Sponsored“) plytelių. |
| **4K ir HDR** | Iki 2160p ir 60 kadrų per sekundę, HDR10 ir HLG – tas pats vaizdo srautas kaip oficialioje programoje. |
| **Jūsų paskyra** | Prisijungiate savo „Google“ paskyra. Prisijungimas išlieka ir įdiegus naują versiją. |
| **Oficiali programa lieka** | Abi programos veikia greta – patys renkatės, kurią atidaryti. |
| **Be įsilaužimo** | Naudojamas oficialus LG „Developer Mode“. Televizoriaus programinė įranga nekeičiama. |
| **Papildomai** | „SponsorBlock“ (praleidžia rėmėjų intarpus), „nepatinka“ skaičius, greičio keitimas pulteliu, „Shorts“ slėpimas, aukščiausios kokybės prisegimas. |

> [!NOTE]
> Tai neoficiali programa. Ji nesusijusi su „YouTube“, „Google“ ar LG ir nėra jų remiama. Plačiau – skyriuje [Atsakomybė](#atsakomybė).

## Kas išbandyta

Matuota 2026-12-04 su LG OLED G6 (2026 m., webOS 26), ne „iš akies“: kokybę rodo pačios „YouTube“ statistika ir programos variklio žurnalas.

| Kas tikrinta | Rezultatas |
|---|---|
| Diegimas šalia oficialios programos | Veikia, oficiali programa lieka nepaliesta |
| Prisijungimas „Google“ paskyra | Veikia; išlieka uždarius programą ir įdiegus naują versiją |
| 4K, 60 kadrų per sekundę, HDR10 | Veikia: AV1, 10 bitų, 3840×2160, nė vieno praleisto kadro iš 3088 |
| HLG HDR | Veikia |
| Reklamos prieš vaizdo įrašą | Nerodomos; tas pats įrašas oficialioje programoje prasidėjo reklama |
| Remiamos plytelės pradžios ekrane | Nerodomos; oficialioje programoje – rodomos |
| Vaizdas ir garsas, palyginti su oficialia programa | Tas pats srautas (AV1 2160p60 HDR ir „Opus“), tas pats nustatymų meniu |

## Kokiems televizoriams tinka

Tik LG televizoriams su „webOS“.

| Televizorius | Būklė |
|---|---|
| LG OLED G6 (2026 m., webOS 26) | **Išbandyta** šio projekto autorių |
| LG 2020–2025 m. modeliai (webOS 5 – webOS 26), pvz., CX, C1, C2, C3, G4, G5, NANO | Turėtų veikti: tas pats variklis šiuose modeliuose veikia [originaliame projekte](https://github.com/RF1705/youtube-webos-cobalt-adfree/issues) |
| LG 2018–2019 m. modeliai (webOS 4) | Gali veikti, bet patikrinta mažai |
| LG 2017 m. ir senesni (webOS 3 ir senesnės) | Neveikia |
| „Samsung“, „Sony“, „Philips“, „Android TV“, „Google TV“ | Netinka |

Greitas patikrinimas: jei televizoriaus programų parduotuvėje („Apps“) randate programėlę **Developer Mode**, galite bandyti. Nepavykus programa pašalinama keliais paspaudimais ir televizoriui nepakenkia.

Jei išbandėte kitame modelyje – [parašykite](https://github.com/liudasbo/youtube-tv-be-reklamu/issues), papildysime lentelę.

## Diegimas

Programuoti nereikia. Užtruksite apie 20 minučių.

**Ko reikės:** LG televizoriaus, kompiuterio („Windows“ arba „Mac“) tame pačiame namų tinkle ir el. pašto adreso.

### 1 žingsnis. Susikurkite LG paskyrą (kompiuteryje)

1. Atidarykite [webostv.developer.lge.com](https://webostv.developer.lge.com) ir viršuje dešinėje spauskite **Sign In**.
2. Prisijungimo puslapio viršuje dešinėje spauskite šalies mygtuką (iš pradžių jame parašyta **U.S.A, English**) ir pasirinkite savo šalį, pvz., **EUROPE → Lithuania, Lietuvių**.
3. Spauskite **Užsiregistruoti** (angliškame puslapyje – **Sign Up**), sutikite su sąlygomis, įrašykite savo el. paštą ir sugalvokite slaptažodį.
4. Patvirtinkite paskyrą pagal LG atsiųstą el. laišką.

> [!IMPORTANT]
> Registruokitės **el. paštu ir slaptažodžiu**, ne mygtukais „Google“ ar „Apple“ – televizoriuje reikės įvesti būtent el. paštą ir slaptažodį.
> Jei LG paskyrą jau turite, bet ji sukurta per „Google“, susikurkite atskirą su kitu el. pašto adresu.

### 2 žingsnis. Įjunkite kūrėjo režimą (televizoriuje)

1. Atidarykite **Apps** (programų parduotuvę), suraskite **Developer Mode** ir įdiekite.
2. Paleiskite ją, įveskite LG paskyros el. paštą bei slaptažodį ir spauskite **LOGIN**.
3. Įjunkite **Dev Mode Status**. Televizorius paprašys persikrauti – spauskite **Restart**.
4. Televizoriui įsijungus vėl atidarykite **Developer Mode** ir įjunkite **Key Server**.
5. Palikite šį langą atidarytą. Jame parašyti **IP Address** ir **Passphrase** – jų prireiks kitame žingsnyje.

### 3 žingsnis. Įdiekite programą (kompiuteryje)

1. Atsisiųskite programos failą: atidarykite [naujausią versiją](https://github.com/liudasbo/youtube-tv-be-reklamu/releases/latest) ir skiltyje **Assets** spauskite failą, kurio pavadinimas baigiasi **`.ipk`**. Atidaryti jo nereikia – užtenka atsisiųsti.
2. Atsisiųskite nemokamą diegimo programą [**webOS Dev Manager**](https://github.com/webosbrew/dev-manager-desktop/releases/latest): skiltyje **Assets** „Windows“ kompiuteriui tinka failas, kuris baigiasi `x64_en-US.msi`, „Mac“ – `universal.dmg`.
3. Įdiekite ją. Tai atviro kodo programa be mokamo „Microsoft“ ar „Apple“ parašo, todėl kompiuteris vieną kartą perspės:
   - **„Windows“:** atidarykite atsisiųstą failą. Pasirodžius mėlynam langui **Windows protected your PC**, spauskite **More info**, tada **Run anyway** (lietuviškoje „Windows“ – **Daugiau informacijos** ir **Vis tiek vykdyti**).
   - **„Mac“:** atidarykite atsisiųstą failą, licencijos lange spauskite **Agree** ir nutempkite programą į **Applications**. Pirmą kartą paleidus „Mac“ parašys, kad programos patikrinti negali: spauskite **Done**, atidarykite **System Settings → Privacy & Security**, slinkite žemyn ir spauskite **Open Anyway**.
4. Paleiskite „webOS Dev Manager“. Atsidarys televizoriaus pridėjimo langas:
   - **Connection Mode** – palikite **Use Developer Mode** ir spauskite **Next**.
   - **Setup Developer Mode** – tai jau padarėte, spauskite **Skip**.
   - **Setup Device** – laukelyje **Address** įrašykite televizoriaus rodomą **IP Address**. Eilutėje **Authentication** palikite **Dev Mode**, o šalia esančiame tuščiame laukelyje (pilkas užrašas **Dev Mode passphrase**) įrašykite **Passphrase**. Kitų laukelių nekeiskite. Spauskite **Finish**.
5. Atsidarys televizoriaus programų sąrašas. Viršuje dešinėje spauskite **Install** ir nurodykite atsisiųstą `.ipk` failą. Kai eigos langelis užsidarys, o sąraše **Installed** atsiras **YT be reklamų**, diegimas baigtas.

> [!TIP]
> **Passphrase** skiria didžiąsias ir mažąsias raides – rašykite tiksliai taip, kaip rodo televizorius.

### 4 žingsnis. Paleiskite ir prisijunkite (televizoriuje)

1. Programų sąraše atsiras **YT be reklamų** – paleiskite ją.
2. Pasirinkite **Sign in** (lietuviškame televizoriuje – „Prisijungti“) ir prisijunkite savo „Google“ paskyra: telefonu nuskenuokite ekrane rodomą QR kodą ir patvirtinkite.

> [!IMPORTANT]
> Prisijungti būtina. Neprisijungus vaizdo įrašai nepasileidžia ir rodoma klaida „This video format is not supported“.

Viskas. Oficiali „YouTube“ programa lieka tokia pati kaip buvusi.

## Kad programa neišnyktų

LG kūrėjo režimas galioja ribotą laiką – apie 1000 valandų (maždaug šešias savaites). Laikui pasibaigus televizorius pašalina taip įdiegtas programas. Todėl kartą per mėnesį sesiją reikia pratęsti. Tai nemokama ir trunka kelias sekundes:

- **Televizoriuje:** atidarykite **Developer Mode** ir spauskite **Extend Session Time** (senesniuose televizoriuose – **EXTEND**).
- **Arba kompiuteryje:** „webOS Dev Manager“ kairėje spauskite piktogramą **i** („Info“), tada **Renew session**.

Patarimas: telefone susikurkite kas mėnesį pasikartojantį priminimą.
Turintys „Mac“ gali įjungti automatinį kasdienį pratęsimą – žr. [kūrėjų vadovą](lt/README.md#automatinis-sesijos-pratęsimas).

Jei sesija vis dėlto baigėsi ir programa dingo:

1. Televizoriuje pakartokite 2 žingsnio 2–5 punktus.
2. „webOS Dev Manager“ apačioje kairėje spauskite krumpliaratį → **Devices** → **Add new device...** ir pridėkite televizorių iš naujo (3 žingsnio 4 punktas).
3. Įdiekite programą ir prisijunkite (3 žingsnio 5 punktas ir 4 žingsnis).

## Atnaujinimai

Pati programa neatsinaujina – per kūrėjo režimą įdiegtoms programoms LG to neleidžia. Atnaujinti paprasta:

1. Atsisiųskite naują `.ipk` failą iš [naujausios versijos puslapio](https://github.com/liudasbo/youtube-tv-be-reklamu/releases/latest).
2. Įjunkite televizorių, paleiskite „webOS Dev Manager“ ir programų sąrašo viršuje dešinėje spauskite **Install** → nurodykite failą.

Senos versijos šalinti nereikia: prisijungimas ir nustatymai išlieka.

Kad apie naują versiją sužinotumėte iš karto, šio puslapio viršuje spauskite **Watch → Custom → Releases → Apply** (reikia nemokamos „GitHub“ paskyros) – gausite el. laišką.

## Naudojimas

- **Žalias pultelio mygtukas** atveria papildomą meniu: reklamų filtras, „SponsorBlock“, vaizdo kokybė, „Shorts“ slėpimas.
- **Jei pultelis neturi spalvotų ar skaičių mygtukų** (naujesni „Magic Remote“), spauskite pultelio mygtuką **More Actions** (trys taškai) – šie mygtukai atsiras ekrane (pagal LG naudotojo vadovą).
- **Vaizdo kokybė → Aukščiausia galima** – kiekvienas įrašas iš karto paleidžiamas aukščiausia siūloma kokybe. Pasirinkus „Automatinė“, kokybę parenka „YouTube“ ir 4K pasiekiama per pirmąsias kelias dešimtis sekundžių.
- Žiūrint vaizdo įrašą mygtukai **1** ir **3** lėtina ir greitina atkūrimą, **0** įjungia arba išjungia subtitrus.

Meniu rodomas televizoriaus kalba: lietuviškai, jei televizorius nustatytas lietuvių kalba.

## Kuo skiriasi nuo oficialios programos

| | Oficiali „YouTube“ | YT be reklamų |
|---|---|---|
| Sąsaja | „YouTube“ televizorių sąsaja | Ta pati |
| Reklamos | Yra | Nėra |
| 4K ir HDR | Yra | Yra, tas pats srautas |
| Siuntimas iš telefono („Cast“) | Veikia | Atidaro oficialią programą |
| Pultelio „YouTube“ mygtukas | Atidaro oficialią programą | Atidaro oficialią programą |
| Paieška balsu | Veikia | Nepatikrinta |
| Atnaujinimai | Automatiniai | Rankiniai, žr. [Atnaujinimai](#atnaujinimai) |
| Galiojimas | Neribotas | Kol pratęsiamas kūrėjo režimas |
| „SponsorBlock“, „nepatinka“ skaičius, greičio mygtukai | Nėra | Yra |

Siuntimas iš telefono ir pultelio mygtukas palikti oficialiai programai tyčia, kad abi programos netrukdytų viena kitai.

## Žinomi trūkumai

- **Ekrano užsklanda.** Originalaus projekto naudotojai praneša ([#161](https://github.com/RF1705/youtube-webos-cobalt-adfree/issues/161)), kad išjungus automatinį kito įrašo paleidimą televizoriaus ekrano užsklanda vaizdo įrašui pasibaigus neįsijungia. OLED televizoriuje nepalikite pasibaigusio įrašo ekrano ilgam arba laikykite automatinį paleidimą įjungtą.
- **Paieška balsu** per pultelio mikrofoną nepatikrinta.
- **Be paskyros** vaizdo įrašai nepasileidžia – reikia prisijungti.

## Dažni klausimai

<details>
<summary><strong>Rodo „This video format is not supported“</strong></summary>

Prisijunkite prie „Google“ paskyros – be jos vaizdo įrašai šioje programoje nepasileidžia. Jei esate prisijungę, uždarykite programą ir paleiskite iš naujo; kartais ši klaida būna laikina ir kyla iš „YouTube“ pusės.
</details>

<details>
<summary><strong>LG svetainė rašo „This account is registered to another country“</strong></summary>

Prisijungimo puslapio viršuje dešinėje pasirinkite šalį, kurioje kūrėte paskyrą, ir junkitės iš naujo.
</details>

<details>
<summary><strong>„Developer Mode“ programėlė nepriima mano prisijungimo</strong></summary>

Greičiausiai LG paskyra sukurta per „Google“ arba „Apple“ mygtuką ir neturi slaptažodžio. Susikurkite atskirą paskyrą el. paštu ir slaptažodžiu (1 žingsnis).
</details>

<details>
<summary><strong>„webOS Dev Manager“ neprisijungia prie televizoriaus</strong></summary>

- Televizorius ir kompiuteris turi būti tame pačiame namų tinkle.
- Televizoriaus „Developer Mode“ programėlėje turi būti įjungti **Dev Mode Status** ir **Key Server**.
- **Passphrase** įrašykite tiksliai, skirdami didžiąsias ir mažąsias raides.
- Rašo **Failed to fetch private key** – televizoriuje vėl įjunkite **Key Server** ir spauskite **Retry**.
- Rašo **Failed to verify private key** – neteisingai įrašytas **Passphrase**.
</details>

<details>
<summary><strong>Diegimas ilgai nesibaigia</strong></summary>

Failas užima apie 15 MB, tad per „Wi-Fi“ diegimas gali užtrukti kelias minutes. Jei nesibaigia ilgiau nei 10 minučių, uždarykite „webOS Dev Manager“, patikrinkite, ar programa neatsirado televizoriuje, ir, jei ne, pakartokite diegimą.
</details>

<details>
<summary><strong>Programa dingo iš televizoriaus</strong></summary>

Baigėsi kūrėjo režimo sesija – žr. [Kad programa neišnyktų](#kad-programa-neišnyktų).
</details>

<details>
<summary><strong>Kaip pašalinti programą?</strong></summary>

Televizoriaus programų sąraše pažymėkite **YT be reklamų**, palaikykite nuspaudę pultelio **OK** mygtuką ir pasirinkite šalinimą. Jei nebenorite ir kūrėjo režimo, „Developer Mode“ programėlėje išjunkite **Dev Mode Status**.
</details>

<details>
<summary><strong>Ar saugu jungtis savo „Google“ paskyra?</strong></summary>

- Slaptažodžio į programą nerašote: prisijungiate telefone, „Google“ puslapyje, nuskenavę QR kodą – taip pat, kaip oficialioje programoje.
- Programos kodas viešas, o kiekvienos versijos failo kontrolinė suma (SHA-256) skelbiama prie tos versijos.
- Programa jungiasi prie „YouTube“ kaip ir oficiali. Reklamų filtras papildomai kreipiasi tik į du serverius: „SponsorBlock“ (kad žinotų, kuriuos intarpus praleisti) ir „Return YouTube Dislike“ („nepatinka“ skaičiui). Jie gauna žiūrimo įrašo numerį (ID). Abi funkcijas galima išjungti žalio mygtuko meniu.
- Vis dėlto programa neoficiali, o reklamų blokavimas gali prieštarauti „YouTube“ taisyklėms. Jei tai kelia nerimą, prisijunkite atskira „Google“ paskyra.
</details>

<details>
<summary><strong>Ar tai veiks visada?</strong></summary>

Garantijos nėra: „YouTube“ gali bet kada pakeisti savo sistemą, ir filtrą teks atnaujinti. Vienintelis oficialus būdas žiūrėti be reklamų yra „YouTube Premium“.
</details>

## Kūrėjams

Kaip programą surinkti iš pirminio kodo, kaip ji sudaryta ir kaip ją išbandyti televizoriuje, aprašyta [kūrėjų vadove](lt/README.md).

Trumpai: variklis – „Cobalt“ 23.lts.6, surenkamas iš pirminio kodo; reklamų filtras – aplanke `webapp/`; viskas, kas būdinga šiam projektui (pavadinimas, piktogramos, surinkimo ir televizoriaus įrankiai), – aplanke `lt/`.

Aplankai `docs/`, `.github/workflows/` ir failas `repo.json` paveldėti iš originalaus projekto ir aprašo jo paketą, kuris oficialią programą pakeičia. Šiame projekte jie nenaudojami.

## Padėkos

- [RF1705/youtube-webos-cobalt-adfree](https://github.com/RF1705/youtube-webos-cobalt-adfree) – originalus projektas: „Cobalt“ pritaikymas „webOS“ ir reklamų filtras. „YT be reklamų“ yra jo atšaka su savu pavadinimu, lietuvišku meniu ir diegimu šalia oficialios programos.
- [Cobalt](https://github.com/youtube/cobalt) – „YouTube“ televizorių variklis.
- [SponsorBlock](https://sponsor.ajay.app) ir [Return YouTube Dislike](https://returnyoutubedislike.com) – bendruomenių duomenys apie rėmėjų intarpus ir „nepatinka“ skaičių.
- [webOS Dev Manager](https://github.com/webosbrew/dev-manager-desktop) – diegimo programa.

## Licencijos

Projektas turi kelias licencijas. Reklamų filtras ir visa `webapp/` dalis – GPL-3.0-only; variklio pritaikymas „webOS“ ir šio projekto įrankiai aplanke `lt/` – BSD-3-Clause; „Cobalt“ ir kitos įtrauktos dalys – savo licencijos. Santrauka – [LICENSE.md](LICENSE.md), tikslus aprašas – [LICENSES/README.md](LICENSES/README.md). Į kiekvieną `.ipk` failą įdėti visi licencijų tekstai.

## Atsakomybė

Programa platinama „tokia, kokia yra“, be jokių garantijų. Ji nesusijusi su „YouTube“, „Google“ ar LG; jų pavadinimai ir prekių ženklai priklauso jų savininkams. Reklamų blokavimas gali prieštarauti „YouTube“ paslaugų teikimo sąlygoms – naudojate savo atsakomybe.

## In English

**YT be reklamų** (“YT without ads”) is an ad-free YouTube app for LG webOS TVs, with a Lithuanian guide and settings menu. It is a fork of [RF1705/youtube-webos-cobalt-adfree](https://github.com/RF1705/youtube-webos-cobalt-adfree) that installs under its own app id through LG's Developer Mode, **next to** the official YouTube app instead of replacing it, and keeps the YouTube sign-in on a TV that is not rooted. 4K HDR was measured on an LG OLED G6 (webOS 26).

To install: enable Developer Mode on the TV, then install the `.ipk` from the [latest release](https://github.com/liudasbo/youtube-tv-be-reklamu/releases/latest) with [webOS Dev Manager](https://github.com/webosbrew/dev-manager-desktop). Sign in to YouTube in the app; videos do not play for guests. For everything else, the upstream project's documentation applies.
