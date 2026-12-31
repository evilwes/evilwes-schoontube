# SchoonTube — stappen voor Wesley

Je eigen YouTube-app voor je MacBook: alleen YouTube in een eigen
venster, ingebouwde adblocker en SponsorBlock voor gesponsorde stukken.

Eerlijk vooraf: Pi-hole haalt YouTube-reclames er niet uit, omdat ze
van dezelfde servers komen als de video. Daarom blokkeert en slaat
deze app reclames in de pagina zelf over, zoals uBlock Origin. Geen
garantie dat elke reclame altijd weg is; YouTube verandert regelmatig
dingen en kan adblockers detecteren.

## Wat jij moet doen (3 stappen, eenmalig)

1. **Repo aanmaken** op GitHub: naam `schoontube`, **Public** mag
   (er staat niets persoonlijks in de code), vink "Add a README file"
   aan.
2. **Toegang geven**: ga naar
   https://github.com/apps/meta-muse-ai/installations/new en vink daar
   de nieuwe repo `schoontube` aan. Dat is één keer per nieuwe repo.
   Daarna kan er bij het pushen nog een goedkeuringskaart komen; dat
   is normaal.
3. **Workflow plakken** — dit kan pas nadat ik de code heb gepusht.
   Je krijgt dan van mij één directe link en één schoon blok om te
   plakken. De workflow leest de versie zelf uit de app, dus dit
   hoeft maar één keer.

Zeg **"klaar"** als stap 1 en 2 gedaan zijn, dan push ik de code en
geef ik je stap 3.

## Daarna installeren

DMG openen, SchoonTube naar Programma's slepen, eerste start met
rechtermuisknop → Openen (of Systeeminstellingen → Privacy en
beveiliging → Open toch). Werkt op je MacBook Air M4 en ook op je
Mac mini M4, macOS 13 of nieuwer.

Inloggen op YouTube kan in het venster zelf; dat blijft bewaard.

## Updates in de app (vanaf 1.1.0)

Klik op het tandwiel rechtsboven (of ⌘,) voor de instellingen:

- **Werk adblock-regels nu bij**: haalt nieuwe regels op, met status,
  aantal regels en laatste update. Zonder internet blijven de oude
  regels werken.
- **Ververs SponsorBlock**: SponsorBlock heeft geen lijst in de app;
  segmenten komen live per video uit de openbare database. Verversen
  controleert de verbinding en haalt de segmenten voor de huidige
  video opnieuw op.
- **Automatisch bijwerken bij starten**: standaard aan, hooguit één
  keer per dag. Uitzetten kan in dezelfde instellingen.

## Reclame aan het begin (vanaf 1.3.0)

Kwam er een reclame aan het begin van een video doorheen, dan was dat
waarschijnlijk de aftelperiode: de overslaan-knop staat dan al in de
pagina maar is nog niet klikbaar. Vanaf 1.3.0 telt alleen een echt
zichtbare knop, en wordt de reclame tijdens het aftellen meteen
gedempt, versneld en naar het einde gesprongen. De controle loopt ook
tien keer per seconde in plaats van ruim twee keer, en begint zodra de
pagina begint te laden. Eerlijk: een fractie van een seconde reclame
kan nog zichtbaar zijn, en YouTube kan dit altijd veranderen.

## Detectiepopup (vanaf 1.2.0)

Meldt YouTube dat adblockers niet zijn toegestaan, dan haalt de app
die melding weg en speelt de video door. Onderaan zie je de teller
"Detectiepopups weggehaald". De herkenning zit in dezelfde
adblock-regels, dus bijwerken via het tandwiel kan een
YouTube-wijziging opvangen zonder nieuwe appversie. Eerlijk: geen
garantie, YouTube kan dit altijd veranderen.
