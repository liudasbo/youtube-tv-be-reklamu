# Kūrėjų vadovas

Čia aprašyta, kaip „YT be reklamų“ surinkti iš pirminio kodo, įdiegti į televizorių komandine eilute ir išleisti naują versiją. Jei norite programą tik įsidiegti, grįžkite į [pradinį puslapį](../README.md#diegimas) – ten programuoti nereikia.

## Kaip projektas sudarytas

„YT be reklamų“ yra [RF1705/youtube-webos-cobalt-adfree](https://github.com/RF1705/youtube-webos-cobalt-adfree) atšaka. Originalaus projekto failai keičiami kuo mažiau, kad jo pataisymus būtų lengva perimti; viskas, kas būdinga šiam projektui, sudėta į aplanką `lt/`.

| Vieta | Kas tai |
|---|---|
| `lt/identity.json`, `lt/assets/` | Programos pavadinimas, ID (`lt.ytbereklamu.tv`), versija ir piktogramos |
| `lt/build-engine.sh`, `lt/package.sh` | Surinkimas „Mac“ kompiuteryje per „Docker“ |
| `lt/verify-ipk.py` | Paketo patikra: ar tai tikrai mūsų programa ir ar ji nekliudo oficialios |
| `lt/tv.sh`, `lt/remote.sh` | Televizoriaus įrankiai: diegimas, paleidimas, žurnalas, pultelis, ekrano nuotraukos |
| `lt/devmode-renew.sh`, `lt/install-autorenew.sh` | Kūrėjo režimo sesijos pratęsimas |
| `lt/playback_report.py` | Ataskaita, ką televizorius iš tikrųjų rodė (kodekas, raiška, HDR) |
| `lt/tests/` | Šių įrankių testai |
| `webapp/src/` | Reklamų filtras ir papildomos funkcijos (originalus projektas); lietuviškas meniu – `webapp/src/languages/lt.js` |
| `cobalt-platform/` | „Cobalt“ variklio pritaikymas „webOS“ (originalus projektas) |
| `output/` | Surinkimo rezultatai; į saugyklą nekeliami |
| `docs/`, `.github/workflows/`, `repo.json`, `screenshots/` | Originalaus projekto užrašai, leidimų automatika ir „Homebrew Channel“ aprašas. Čia nenaudojami („GitHub Actions“ išjungta, leidimai kuriami rankomis), bet palikti nepakeisti, kad originalaus projekto pataisymus būtų paprasta perimti |

### Kas pakeista, palyginti su originaliu projektu

- **Savas programos ID.** Originalus paketas diegiamas ID `youtube.leanback.v4` ir pakeičia oficialią programą. Šis diegiamas kaip `lt.ytbereklamu.tv`, o iš aprašo išimti raktai, kuriais „webOS“ nukreipia siuntimą iš telefono ir paiešką (`dialAppName`, `supportQueryRouting`, `inAppSearchParams`, `inAppVoiceIntent`). `lt/verify-ipk.py` atmeta paketą, jei kuris nors iš jų atsiranda.
- **Prisijungimo išsaugojimas kūrėjo režime** – originalaus projekto [PR #178](https://github.com/RF1705/youtube-webos-cobalt-adfree/pull/178), kol kas neįtrauktas į pagrindinę šaką.
- **Variklio žurnalas, pasiekiamas be „root“.** Per kūrėjo režimą įdiegta programa žurnalą rašo į savo aplanką `storage/cobalt.log`, nes `/tmp` kūrėjo režimo apvalkalui neprieinamas (`cobalt-platform/webos/arm/main.cc`).
- **Lietuviškas nustatymų meniu.**

## Ko reikia

- „Mac“ su [Docker Desktop](https://www.docker.com/products/docker-desktop/) (surinkimas vyksta `linux/amd64` konteineriuose).
- `node` ir `npm`, `jq`, `python3`.
- Apie 12 GB laisvos vietos „Docker“ tomams ir vaizdams.

Vieną kartą paleiskite `npm install` – tai įdiegia LG „webOS“ komandinės eilutės įrankius, kuriuos naudoja `lt/tv.sh`.

## Surinkimas

| Komanda | Ką daro | Kiek trunka |
|---|---|---|
| `lt/build-engine.sh gold` | Surenka „Cobalt“ variklį iš pirminio kodo | pirmą kartą 1–2 val., vėliau tik pakeitimai |
| `lt/build-engine.sh devel` | Tas pats variklis su išsamiu žurnalu gedimams tirti | tiek pat |
| `lt/package.sh gold` | Paleidžia testus, surenka filtrą, supakuoja `.ipk` ir jį patikrina | kelios minutės |

Rezultatas – `output/lt.ytbereklamu.tv_<versija>_arm.ipk`.

Variklį perrinkti reikia tik pasikeitus `cobalt-platform/` ar `cobalt-patches/`. Pakeitus filtrą (`webapp/`), pavadinimą ar piktogramas užtenka `lt/package.sh gold`.

Surinkimo medis laikomas „Docker“ tomuose `ytlt-work` ir `ytlt-webos-sdk` bei vaizduose `cobalt-*` ir `ytlt-builder`. Juos ištrynus kitas surinkimas vėl truks 1–2 valandas.

## Televizorius

Televizoriuje turi būti įjungtas kūrėjo režimas – žr. pradinio puslapio [1 ir 2 žingsnius](../README.md#diegimas).

| Komanda | Ką daro |
|---|---|
| `lt/tv.sh setup <IP> <PASSPHRASE>` | Užregistruoja televizorių ir paima jo raktą. Abi reikšmes rodo „Developer Mode“ programėlė; **Key Server** turi būti įjungtas |
| `lt/tv.sh install [failas.ipk]` | Patikrina ir įdiegia paketą (numatytasis – naujausias iš `output/`) |
| `lt/tv.sh launch` / `close` | Paleidžia / uždaro programą |
| `lt/tv.sh play <ID>` | Paleidžia programą tiesiai ant vaizdo įrašo (ID – 11 simbolių po `v=` nuorodoje) |
| `lt/tv.sh playback [--require-4k-hdr]` | Parodo, ką televizorius iš tikrųjų rodė |
| `lt/tv.sh log [eilutės]` | Variklio žurnalo pabaiga |
| `lt/tv.sh info` / `list` / `remove` | Televizoriaus duomenys / įdiegtos programos / programos šalinimas |
| `lt/remote.sh <žingsniai>` | Pultelio mygtukai ir ekrano nuotraukos bandymams; žr. `lt/remote.sh help` |

Visos komandos – `lt/tv.sh help`.

Televizoriaus adresas, raktai ir sesijos žetonas laikomi aplanke `~/.config/youtube-tv-be-reklamu`, ne saugykloje. `lt/remote.sh` reikia vieną kartą suporuoti: `lt/remote.sh pair` ir televizoriuje paspausti **Allow**.

## 4K ir HDR matavimas

„Veikia 4K HDR“ čia yra matavimas, ne įspūdis. Variklis į žurnalą įrašo, ką tiksliai padavė televizoriaus vaizdo grandinei, o `lt/tv.sh playback` tai perskaito:

```
#2: AV1+Opus 3840x2160, 10-bit, HDR10 (PQ); loaded, picture shown, TV accepted HDR metadata  <- 4K HDR
Highest picture: 3840x2160 HDR10 (PQ) (AV1)
4K HDR: YES
```

Bandymas: `lt/tv.sh close`, `lt/tv.sh play <ID>` (įrašas, kurį oficiali programa siūlo kaip „2160p HDR“), po minutės `lt/tv.sh playback --require-4k-hdr`. Komanda baigiasi klaida, jei 4K HDR vaizdas ekrano nepasiekė.

Ką verta žinoti:

- Bandyti reikia prisijungus prie paskyros; neprisijungus vaizdo įrašai nepasileidžia.
- Variklis priima VP9 ir AV1 iki 3840×2160 ir 60 kadrų per sekundę, HDR10 ir HLG; H.264 – iki 1080p.
- Žurnale matomos ir miniatiūrų peržiūros pradžios ekrane – tai ne reklamos.
- „Dolby Vision“ srauto „YouTube“ neteikia, tad jo nėra nei čia, nei oficialioje programoje.

## Automatinis sesijos pratęsimas

`lt/install-autorenew.sh` „Mac“ kompiuteryje įdiegia kasdienę užduotį, kuri pratęsia televizoriaus kūrėjo režimo sesiją – tą patį daro mygtukas **Extend Session Time** televizoriuje. Paleiskite vieną kartą po `lt/tv.sh setup`, kol televizorius įjungtas; pakartokite, jei kūrėjo režimas buvo išjungtas ir vėl įjungtas (tada pasikeičia sesijos žetonas).

- Žetonas nuskaitomas iš televizoriaus ir laikomas privačiame faile, todėl pratęsimas veikia ir televizoriui esant išjungtam.
- Jei pratęsti nepavyksta ilgiau nei savaitę, „Mac“ parodo pranešimą.
- Žurnalas – `~/Library/Logs/youtube-tv-be-reklamu-devmode.log`. Išjungti: `lt/install-autorenew.sh --remove`.

## Testai

```sh
bash lt/tests/test_tv_tools.sh            # lt/tv.sh ir sesijos pratęsimas (be televizoriaus)
python3 lt/tests/test_verify_ipk.py       # paketo patikra
python3 lt/tests/test_playback_report.py  # atkūrimo ataskaita
cd webapp && npm install && npm test      # reklamų filtras ir meniu
```

`lt/package.sh` filtro testus paleidžia pats ir paketo nesukuria, jei jie nepraeina.

## Naujos versijos išleidimas

1. Pakeiskite versiją faile `lt/identity.json`.
2. `lt/build-engine.sh gold` (jei keitėsi variklis) ir `lt/package.sh gold`.
3. `lt/tv.sh install`, tada patikrinkite televizoriuje: programa pasileidžia, prisijungimas išliko, reklamų nėra, `lt/tv.sh playback --require-4k-hdr` praeina.
4. Sukurkite žymą `vX.Y.Z` ir „GitHub“ leidimą, prie jo pridėkite `.ipk` failą ir jo SHA-256 sumą.

Išleidžiamas tik tas failas, kuris buvo išbandytas televizoriuje.

## Originalaus projekto pataisymų perėmimas

```sh
git remote add upstream https://github.com/RF1705/youtube-webos-cobalt-adfree.git   # vieną kartą
git fetch upstream
git merge upstream/main
```

Pradinis `README.md` čia yra kitoks nei originalaus projekto, todėl jame gali kilti konfliktas – palikite šio projekto variantą (`git checkout --ours README.md`). Po to perrinkite, įdiekite ir išbandykite, kaip aprašyta aukščiau.

## Kai kas nors sugenda

- **Vėl rodo reklamas arba kas nors neveikia po „YouTube“ pakeitimų.** Pirmiausia perimkite originalaus projekto pataisymus. Filtras yra `webapp/src/`; jį pataisius užtenka `lt/package.sh gold` ir `lt/tv.sh install`.
- **Programa nepasileidžia arba stringa.** Įdiekite `devel` variantą (`lt/build-engine.sh devel`, `lt/package.sh devel`, `lt/tv.sh install output/..._arm-devel.ipk`) ir žiūrėkite `lt/tv.sh log`.
- **Programa dingo iš televizoriaus.** Baigėsi kūrėjo režimo sesija. Įjunkite **Dev Mode Status** iš naujo, tada `lt/tv.sh setup`, `lt/tv.sh install` ir `lt/install-autorenew.sh`.

## Licencija

Šio aplanko įrankiai platinami pagal BSD-3-Clause licenciją (`lt/LICENSE`). Kitų projekto dalių licencijos aprašytos [LICENSES/README.md](../LICENSES/README.md).
