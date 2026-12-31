# SchoonTube

Een eigen YouTube-venster voor macOS (Apple Silicon, macOS 13+), met een
ingebouwde adblocker en SponsorBlock-achtig overslaan van gesponsorde
stukken in video's.

## Wat het doet

- Alleen YouTube in een eigen venster; links naar buiten openen in je
  standaardbrowser.
- Zoeken op YouTube of een YouTube-link plakken in de balk bovenaan.
- **Adblock**: bekende advertentieservers worden geblokkeerd, reclame-
  elementen in de pagina worden verborgen en video-reclames worden
  overgeslagen (zichtbare overslaan-knop, of dempen + versnellen + naar
  het einde — ook tijdens het aftellen aan het begin van een video,
  wanneer de knop nog niet klikbaar is).
- **SponsorBlock**: gesponsorde stukken, zelfpromotie, intro's en
  outro's worden overgeslagen met de openbare SponsorBlock-database
  (sponsor.ajay.app).
- **Detectiepopup**: meldt YouTube dat adblockers niet zijn
  toegestaan, dan haalt de app die melding weg en speelt de video
  door. De herkenning (selectoren en teksten) zit in
  `adblock-regels.json`, dus een regels-update kan een
  YouTube-wijziging opvangen zonder nieuwe appversie. Geen garantie:
  YouTube kan dit altijd veranderen.
- Tellers onderaan laten zien hoeveel reclames en sponsor-stukken er
  zijn overgeslagen en hoeveel detectiepopups er zijn weggehaald,
  plus het aantal adblock-regels en hun versie.
- **Updates** (tandwiel rechtsboven of ⌘,): knop om adblock-regels nu
  bij te werken uit `adblock-regels.json` in deze repo, met status,
  aantal regels en laatste update; knop om SponsorBlock te verversen
  (segmenten komen live per video uit de openbare database, er is geen
  lokale lijst); automatisch bijwerken bij starten aan/uit, standaard
  aan, hooguit één keer per dag. Zonder internet blijven de oude
  regels gewoon werken.
- Beeld-in-beeld-knop, terug/vooruit/herladen, sneltoetsen ⌘L, ⌘R,
  ⌘[ en ⌘].
- Inloggen kan gewoon in het venster; de sessie blijft bewaard in de
  eigen websitedata van de app. Er staan geen accounts of wachtwoorden
  in de app zelf.

## Eerlijk over Pi-hole en reclames

Pi-hole blokkeert op DNS-niveau en haalt YouTube-reclames er juist niet
uit, omdat die reclames van dezelfde servers komen als de video zelf.
Daarom zit de adblocker hier in de pagina zelf, zoals uBlock Origin dat
doet. Dat werkt veel beter, maar het is geen garantie dat elke reclame
altijd weg is: YouTube verandert regelmatig dingen en kan adblockers
detecteren. Als dat gebeurt, is een update van de regels nodig.

## Bouwen

Alleen de Command Line Tools nodig:

```bash
bash build.sh
```

Dat draait eerst de logica-tests, bouwt daarna `SchoonTube.app`
(arm64, macOS 13+) en maakt een DMG. De versie komt uit `Info.plist`.

## Installeren

Open de DMG, sleep SchoonTube naar Programma's en start de eerste keer
met rechtermuisknop → Openen (of Systeeminstellingen → Privacy en
beveiliging → Open toch), omdat de app ad-hoc ondertekend is.
