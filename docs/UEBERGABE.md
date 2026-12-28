# Kingdawn – Übergabe (Stand 27.12.2026, Version 3.87)

Für jeden, der am Projekt weiterarbeitet (Mensch oder Claude Code mit eigenem Account). Erst ganz lesen.

**27.12. Leistungsanzeige (3.92, viertes Update):** eine kleine Zeile unten links (`main.perf_lbl`) statt großem Kasten mitten im Bild; die Steuerungshilfe hängt nicht mehr daran. Enthält auch Charakter-Baukasten Teil 1.

**27.12. Handy-Menüs (3.91, drittes Update):** „Neues Spiel“ bei drei belegten Plätzen öffnete ein leeres Fenster (umbrechender Text ohne feste Breite → 1631 px hoch, Knöpfe außerhalb). `title._panel` gibt solchen Texten jetzt eine Breite und verkleinert jedes Fenster auf Schirmhöhe; beim Überschreiben wählt man den Platz, „Zurück“ stellt den alten Platz wieder her (`_slot_vor`). Ego-Hand im Menü ganz aus (`player.vm_zeigen`), Axt/Spitzhacke/Hammer/Hacke/Kriegshammer/Streitaxt zeigen in der Ego-Sicht nach vorn (`VM_VORN`, bewusst anders als HTML). Test: `--bugtest=titel` (alle Titelfenster in iPhone- und iPad-Größe). Neue Menüs mit `_panel` bauen und dort eintragen.

**28.12. Echte Fenster, Kamele, Bewohner Teil 2 (noch in keiner App):**
- **Fenster sind durchsichtig** (`vox_house.gd`): nah getönte Scheiben (`House.scheibe()`, Alpha), man sieht hinaus und hinein, die Sonne scheint ins Zimmer. Ab 20 m kommt die dichte Scheibe „GlasFern“ (leuchtet nachts), weil die Einrichtung dort ausgeblendet ist. Bilder: `KD_FENSTER=1 KD_HAUS=4x6 --hausschau=<pfad>`.
- **Kamele** (Regeln aus HTML `RIDE`/`tameHorse`): wild nur in der Wüste, zähmen mit Karotte (30), Weizen (22) oder Beeren (12) bis 100 % Vertrauen, dann mit Sattel und H reiten. Kein Kauf beim Händler. Karawanen, die in der Wüste starten, ziehen Kamele. Modell `assets/animals/Camel.scn`, erzeugt mit `tools/voxel/kamel_bauen.gd` (eigene Arbeit), ansehen mit `kamelbogen.gd`. `ride.art` = `pferd`/`kamel` (Spielstand-Feld `art`, Standard `pferd`). Test `--kameltest[=<bild>]`.
- **Kamera im Sattel** sitzt jetzt auf Kopfhöhe des Reiters (`player._auge`), auch beim Pferd.
- **Bewohner:** Drehen und Wegpunkte hängen an der Zeit statt an der Bildrate, Wege halten Körperbreite Abstand zu Ecken, bei verbautem Ziel bleibt man davor stehen, Gegenverkehr weicht zur Seite aus. `--dorftest` in vier Welten (7, 99, 1234, 4711): 20 von 5238 Laufproben ohne Fortschritt (kurzes Ausweichen), niemand steht länger als 4 s.
- **Kleinkram an Gärten/Feldern:** wird am Ende des Weltaufbaus auf ebenen Boden gerückt (`_settle_mm`), `--kramtest` 0 Fehler in den Welten 7, 99, 1234.

**27.12. Bewohner, Häuser, Kleinkram (Rückmeldung vom iPhone, noch in keiner App):**
- **Wegsuche** `scripts/wege.gd` (`main.wege`): je Dorf ein Raster (96×96 zu 0,75 m, in Häppchen gebaut, ab 110 m Entfernung vorbereitet). `settler._steer_to` folgt dem Weg, `_raus()` befreit aus Hindernissen, unerreichbare Ziele werden aufgegeben. Laufproben ohne Fortschritt: vorher 64–70 %, jetzt 1,4–2,1 %, niemand steckt mehr in einem Hindernis. Neue feste Gegenstände in Orten immer mit `world.add_obstacle` melden.
- **Möbelbaukasten** `scripts/vox_moebel.gd` (`Moebel`, Quader im 1/16-m-Raster): `house._prop` und `Pieces.fit` fragen zuerst dort nach. `_wohnen_v2` (3 Bewohnertypen), `_werkraum` (mehrstöckig, Taverne, Schmiede, Lager, Werkstatt, Weberei, Gerberei, Schneiderei), Obergeschoss als Schlafkammer. Innenlicht liegt auf Ebene 512 (`INNEN_EBENE`) und scheint nicht mehr durch Wände.
- **Fassaden** `vox_house.gd`: Netz „Fein“ (0,125 m, bis 80 m, ohne Schatten) mit Rahmen, Sprossen, Läden, Blumenkästen, vorstehendem Fachwerk, Balkenköpfen, Laterne, Efeu; dazu „Innenwand“ und „Scheiben“ bis 26 m.
- **Kleinkram** steht nur noch auf ebenem Fleck (`main.flacher_fleck`, `settle_aussen`), sonst fällt er weg. Vorher waren 291 von 857 Teilen halb versunken oder wirkten schwebend, jetzt 0 von 234 (Seed 7). Gilt auch für selbst gebaute Häuser und das Eigenheim.
- **Neue Prüfer:** `--dorftest` (Festhängen, `KD_FEST=1` Einzelheiten), `--kramtest` (nur mit Grafik), `--hausschau=<pfad>` (`KD_ART`, `KD_HAUS="4x6,6x6b+1"`, meldet auch Möbel ineinander), `--dorfbild=<pfad>`, `KD_NUR=1 --waffenbild`.
- **Leistung, für den Chat „Kingdawn“:** iPhone vor dieser Änderung, Grafik Mittel, 100 %: 37 FPS/6,09 Mio. Dreiecke/1362 Aufrufe, 44/5,39/1043, 51/4,91/987, 52/4,24/656, 53/3,42/337. Ziel sind 60. Die Inneneinrichtung zählt nur bis 26 m (Wohnhaus ~12.000 Dreiecke, vorher ~22.000; mehrstöckig 41.000–50.000). Die neue Fassade ist auf dem iPhone noch nicht gemessen.

**27.12. Osmanen, zweites Volk (Geländeversion `terr` 5, nur neue Welten, noch in keiner App):** Datensatz `osm` in `scripts/volk.gd`. Reich = die Hauptstadt, die der Wüste am nächsten liegt (`realm._setup_big`, nicht das römische). Bauten: Häuser mit Flachdach, Brüstung und Kuppel (`flachdach`), Holzerker ab Obergeschoss und Sonnentuch (`vordach`), Brunnenhaus (`brunnenhaus`), Basarstände (`stand`), Kuppelpalast (`_palast`). Kämpfer: Janitschar, Aga, Sipahi mit Krummsäbel (`saebel`) und Rundschild (`kalkan`), zwei Reiter je Heer (`reiter`). Laufbahn: Bürger → Janitschar → Onbaşı → Yüzbaşı → Aga → Pascha → Sultan. Feldzug-Texte sagen jetzt „Heer“ statt „Legion“ und gelten für jedes Volk.
Nebenbei behoben: Bei allen Schilden zeigte die Rückseite nach außen (`weapons.strap`). Tests je Volk: `KD_VOLK=osm` vor `--volktest`, `--volkfeldtest`, `--volkbild` (dazu `KD_NUR=haus` nur für Haus und Schild). Für den Chat „Kingdawn“ (Charakter-Baukasten): neu in `vox_char.gd` sind Helme `boerk`, `spitzhelm`, Hüte `turban`, `turban_gross`, `kappe` und `schnauz` (Schnurrbart). Offen: Karawanserei, Kamele, Musketen und Kanonen, eigene Waren und Aufträge.

**27.12. Feldzüge im Volk-Modus (3.89, erstes Update):** `scripts/feldzug.gd` (`laufbahn.feldzug`, Zustand `zug`, Spielstand `lauf.fz`). Ab Legionär ruft das Reich alle 5–8 Min. am Tag: Sammelplatz am nächsten eigenen Ort → 9 Mann marschieren über die Straße (Platz in der ersten Reihe bleibt für den Spieler frei) → `realm._battle_start` → am geschlossenen Tor enger Schildblock (`dicht()`, −60 % Schaden) → Verdienst +10, bei Sieg +25 und Beute. Wer nicht antritt oder zurückbleibt: das Heer zieht als normales `realm.camps`-Heer weiter, kein Verlust. Ab Legat Zielwahl auf der Reich-Seite. Angriffe auf Orte des eigenen Reichs rufen zur Verteidigung (+20). Wegweiser, Auftragszeile und Karte zeigen den Feldzug.
Dabei behoben: Dorfwachen und eigene Heere kämpften im Volk-Modus nicht gegeneinander; ein Treffer auf einen Feind machte Kameraden in der Nähe zu Feinden (`creatures.alarm`); Orte, die das eigene Reich gewinnt oder verliert, wechseln das Bündnis mit (`laufbahn.ort_wechsel`); Burgwachen liefen durch das geschlossene Tor (`creature._hinter_tor`, gilt für jede Belagerung); Schnee auf neu gebauten Häusern (`house._winter`, Shader-Werte sind außerhalb des Editors nicht lesbar). Test: `--seed=N --size=M --volkfeldtest[=<bild>]` (20× OK). Offen: Schilde werden im Block nicht über den Kopf gehoben, größere Heere erst nach FPS-Messung auf dem iPhone, Proviant wie in HTML fehlt.

**27.12. Völker und Volk-Modus (3.87, `terr` 4, nur neue Welten):** `scripts/volk.gd` (Klasse `Volk`) ist der Baukasten: Daten in `V` (Namen, Farbe, Ränge) und die Zweige `haus/vordach/mauer/hauptbau/tracht/kampf`. Erstes Volk: Römer (`rom`), je Welt ein Reich, das mit der grünsten Hauptstadt. Das Volk steht als Meta `volk` am Orts-Knoten und als `spec["volk"]` an Kämpfern. `scripts/laufbahn.gd`: Titel → „Als Volk starten“, Start als Bürger in einem Dorf, Verdienst für Aufträge/Feinde/Festungen, 7 Ränge (Legionär 40, Optio 110, Zenturio 220, Tribun 380, Legat 600, Kaiser 900 und nur am Thron), Sold und Trupp je Rang; Spielstand-Feld `lauf`. Eigene Soldaten sind friedlich (`eigen()`), eroberte Festungen gehen ans Reich. Tests: `--volktest`, `--volktest=speichern` dann `laden`, `--volktest=echt`, Bilder `--volkbild=<pfad>` (`…menue` = nur Menüs). Nächste Völker: Osmanen, Spartaner, Nordmänner.

**27.12. Große Welt, Schritt 3 (3.86):** Baumstämme zum Dagegenlaufen nur noch um den Spieler (`_stamm_koerper`, `_baum_fest(tr, an)` statt `tr["body"].disabled`). Bodenkacheln entstehen im Hintergrund-Faden (`_tstart/_tfertig`), Stufe 2 nur bis 340 m, dahinter Stufe 3 (4-m-Blöcke). `merge.gd` hält Kleinteil-Daten gepackt und löscht leere namenlose Hüllen, `VoxMesh.aufraeumen()` nach dem Laden, `Nah` prüft weit entfernte Netze seltener. Speicher direkt nach dem Aufbau: 768 m 0,68 GB, 1024 m 1,25 → 0,86 GB, 1536 m 1,9 → 1,2 GB (Server, headless). Für die ganze Welt bleiben nur leichte Daten: Baum-/Sammelliste, Orts-Knoten mit Kollision (111 MB bei 1024 m), Bewohner.

**27.12. Biome und mehr Orte (3.85, Geländeversion `terr` 3, nur neue Welten):** `scripts/biome.gd` (Klasse `Biome`) wie HTML `BIO/bioK`: grünes Startland, darum je ein großes Viertel Grasland, Schneeland, Wüste, Dschungel. `Biome.k(x,z)`/`bei(p)`; Schneetannen, Palmen, Urwaldbäume, Sandstein- und Schneefelsen; Klima wie HTML (Wüste Durst ×2,4, Strohhut hilft; Schneeland immer kalt), Polarfuchs, Polarwolf, Kitfuchs (umgefärbte Modelle, noch keine Würfeltiere). **An den Chat „Kingdawn“:** `vox_ground.gdshader` ist unverändert, die Bodenfarben hängt `Biome.boden()` beim Start ein (`shaders/biome.gdshaderinc`). Dafür müssen `void vertex(){`, `float snow = season_snow *` und die Namen `cell, bj, pj, n, n2, road, sand, steep, info, base, top` bleiben, sonst meldet `--biomtest` FEHLER. Offen bei dir: glatter grüner Streifen unter den Horizont-Bergen (von oben sichtbar).
Orte wachsen mit der Welt (`realm._setup_big`): 768 m 7 Burgen/12 Dörfer, 1024 m 10/17, 1536 m 17/29, dazu Arbeitsstädte, bis 4 Reiche, Namen einmalig. Weltgrößen im Menü jetzt 768 / 1024 / 1536 m (Server: 27 s / 1,0 GB, 36 s / 1,3 GB, 71 s / 1,9 GB). Test: `--seed=N --size=M --biomtest[=<bild>]`.

**27.12. Große Welt, Schritt 2 (3.84):** Figuren, Dorfplätze und Kleinteile laden ebenfalls über `nah.gd`. `merge.gd` kopiert Würfelteile (Netz-Meta `vox`) nicht mehr, sondern zeichnet sie mehrfach (MultiMesh, Meta `gleich`) bzw. fasst nur Kleinkram unter 10.000 Eckpunkten zusammen. Boden-Kollision nur 5×5 Kacheln um den Spieler (`main._koll_stream`), Gelände-Raster und Fernkacheln auf allen Kernen (`_auf_kernen`), A*-Raster einmal für alle Straßen. Mit dem Zusammenfassen der Flächen (Chat „Kingdawn“): 512 m 62 → 16 s und 2,2 → 0,8 GB, 1024 m 95 → 30 s und 2,2 → 0,9 GB, 1536 m 48 s (Server, headless; iPhone ungemessen).

**27.12. Große Welt, Schritt 1 (Orte):** `scripts/nah.gd` baut die Würfel-Netze von Burgen, Mauern und Häusern erst in der Nähe (Hintergrund-Faden) und gibt sie weit weg wieder frei. Knoten, Kollision und Bewohner sind weiter immer da. Neue schwere Netze: `Nah.add([Knoten], Callable → [Netze], Umkreis)`, der Callable darf nur feste Daten lesen. Gemessen (512 m, headless): Aufbau 54 → 37 s, Speicher 1.296 → 996 MB. Test: `--seed=7 --ortbild=<bild>`. **Baumstämme** hängen je 32-m-Feld an einem eigenen Körper statt alle an einem (1024 m: 47 s → 0,1 s). Ganze Welt jetzt: 512 m 39 s / 1,0 GB, 1024 m 96 s / 1,4 GB, 1536 m 153 s / 1,9 GB (Server, headless). Offen: Figuren-Netze, Pflanzen und Kollision je Chunk, Grenze von 16 Orten in `realm.gd`.

**26.12. Würfelstil, Schritt 1 (Gelände):** Boden ist jetzt aus 0,5-m-Blöcken (`main.gd`: `vox`, `VX`, `vq()`, `_vox_tile()`, Shader `shaders/vox_ground.gdshader`). `h()` = weich verbundene Blockhöhen (Platzierung/Kollision passen zu den Blöcken), alte Höhenfunktion heißt `h_smooth()`. Kollision im 0,5-m-Raster. Weiche Grashalme sind im Würfelmodus aus. Offen: Bäume, Felsen, Häuser, Figuren, Berge am Horizont noch im alten Stil (Schritte 2–4); Leistung auf dem iPhone ungeprüft. Nahbild: `--seed=7 --gelaendebild=<pfad>` → `_nah.png`.
**26.12. Würfelstil, Schritt 2a (Natur):** Bäume (Laub, Nadel, krumm, tot), Büsche, Felsen, Kiesel, Wegplatten, Blumen, Gras, Farne, Klee, Pilze kommen aus `scripts/vox.gd` (per Skript, beliebig viele Varianten), eingehängt in `Models.parts` (`Models.vox`), Shader `shaders/vox_obj.gdshader` (Wind, Herbst, Frühlingsblüte jeder ~3. Laubbaum, Winter kahl, Schnee oben). Fällen/Ressourcen/Impostoren unverändert. Übersicht: `godot --path . -s tools/voxel/naturbogen.gd -- <png>`. Noch alt: Horizont-Berge/-Wald, direkt geladene Felsen in `worktowns.gd`/`caves.gd` (P.fit/instantiate).
**26.12. Würfelstil, Schritt 2b (Figuren):** `scripts/vox_char.gd` baut Spieler, Bewohner und Gegner aus 0,055-m-Würfeln, jeder Würfel fest an einem Knochen des Hunter-PK-Skeletts (alle Figuren nutzen im Würfelmodus dieses Skelett → alle Animationen/Werkzeug-Knochen bleiben). Aussehen nach PK-Modell/Rolle (Bauer, Bäuerin, Schmied, Wache, Ritter, König, Bandit, Nordmann, Zauberer, Nekromant, Elfe, Zwerg) + Zufall (Haut, Haare, Frisur, Bart, Augen) + Ausrüstung aus `Wear.apply` (Leder/Kette/Platte, Wappenrock in Reichsfarben, Strohhut, Stiefel, Schild am Rücken). Übersicht: `godot --path . -s tools/voxel/figurenbogen.gd -- <png> [Animation]`. Offen: Ego-Hände (Ansicht aus erster Person) noch alt.
**26.12. Würfelstil, Schritt 3 (Häuser, Burgen):** Häuser-Außenhülle aus `scripts/vox_house.gd` (0,25 m: Sockel, Fachwerk mit Andreaskreuz oder Bruchstein, Fenster mit Läden/Blumenkasten, Giebel, gestuftes Dach Stroh/Schindel/Schiefer/Ziegel, Schornstein, offene Tür), Farben fest je Standort (in `house._vary`). Einrichtung, Treppen, Kollision unverändert. Türstufen (`add_ramp`) als Würfel. Burgen/Mauern/Türme/Torhäuser/Bergfried/Palisaden werden mit `scripts/voxelize.gd` aus ihren Grundformen ins Weltraster gerastert (schräge Mauern = Treppenkanten). Dorfplatz (`realm._plaza_vox`) als Pflaster auf den Geländeblöcken, Brunnen (`pieces._well_vox`) aus Würfeln. Übersicht: `-s tools/voxel/hausbogen.gd -- <png>`. Noch alt: Kleinkram an den Häusern (Bank, Fass, Tisch, Karren), Marktstände, Felder, Horizont-Berge. Prüfung jetzt auch mit Ladetest aller Skripte (Parse-Check fing Laufzeit-geladene Skripte nicht).
**27.12. Würfel-Look:** Ecken-AO in allen Würfelnetzen (`Vox.mesh_from`) und in den Kehlen am Fuß von Geländestufen (`_vox_tile`, Vertexfarbe → `vox_ground.gdshader`), eigener Licht-/Farbabgleich im Würfelmodus (`_build_env`/`_apply_tod`: ACES 0,9, goldene Sonne 2,0, kühlere Schatten, warmer Dunst). Keine Blockumrandung, 1-Block-Stufen ganz grün. Requisiten (Bank, Fass, Kisten, Karren, Möbel, Zäune, Bretter/Pfosten aus Grundformen ≤ 3 m) werden von `scripts/vox_mesh.gd` beim Einfügen (node_added in main, vor `merge.gd`) zu 0,0625-m-Würfeln; Ergebnis auf Platte in `user://voxcache` (1. Start ~7 s Umwandeln, danach ~0,4 s). Burgteile tragen `novox` (die rastert `voxelize.gd` grob). Horizont im Würfelmodus: Blocksäulen-Berge (Gras/Fels/Schnee), keine Waldkante mehr. Abschalten zum Messen: `KD_NOVOXMESH=1`. Offen: Speicher (Render-Sandbox ~5,4 GB Spitze, auch ohne vox_mesh) und FPS auf dem iPhone ungeprüft; Ego-Hände, Tiere (Skin) noch alt.
**27.12. Leistung/Rest-Look:** Echte Messung mit `KD_MEM=1 … --gelaendebild` (druckt Programm-/Grafikspeicher, Dreiecke, größte Netze). Stand Seed 7: Programm ~425 MB, Grafik ~0,96 GB (vorher 1,8), ~2,4 Mio. Dreiecke im Bild inkl. Schatten. Die 5,4 GB der Render-Sandbox sind Arbeitsspeicher des Software-Grafiktreibers (kein GPU hier), kein Speicherplatz. Würfelnetze fassen gleiche Flächen zusammen, Laubfarben in Stufen, echte Würfelbäume nur bis 50–110 m (dahinter Bildtafeln), Requisiten-Würfelgröße nach Teilgröße. Tiere (Skin-Modelle) werden von `vox_mesh._build_skin` zu Würfeln an ihren Knochen (Animation bleibt), Übersicht `-s tools/voxel/tierbogen.gd`. Ego-Arm eckig, Atem/Fall-Laub als Würfel/Quadrate, Nacht-Grundlicht heller (blaues Mondlicht), Herbstboden olivbraun, ferner Dunst dichter + Berge wachsen aus dem Nebel. Testbilder warten jetzt auf die Baum-Bildtafeln. Offen: Pferd/Wolf/Hirsch-Größe im Spiel prüfen, Speicher/FPS auf dem iPhone.

## Projekt
- **Kingdawn** ist ein Survival- und Königreich-Spiel in **Godot 4.5.1**: Mittelalter bis Elektronik-Zeitalter, Siedler, Handel, Krieg, Schleichen.
- Ziel: **iPhone-App** (seit 25.12. nur noch App, Web abgeschaltet) und Windows-.exe. Der Besitzer installiert die IPA mit Sideloadly (kostenlose Apple-ID, 7 Tage gültig, automatische Erneuerung in Sideloadly).
- Der Ordner `godot/` ist das Spiel. `public/index.html` ist die alte Web-Fassung (HTML/three.js) und bleibt die **Vorlage für Inhalte**.
- Branch **`grafik-v2`**.

## Regeln vom Besitzer (verbindlich)
- Antworten auf Deutsch, locker („Bro“ ist okay). Ehrlich sein, eigene Meinung sagen.
- **Nur kostenlose Assets und Werkzeuge**, kein Geld ausgeben, kein Apple-Entwicklerkonto.
- **Alles aus der HTML-Fassung muss in Godot sein.** Bei jedem Thema zuerst in `public/index.html` nachsehen, nichts dazuerfinden. Siehe `docs/html-abgleich.md`.
- **Spielstände nie kaputt machen:** neue Felder immer mit Standardwert bzw. Migration.
- **Animationen müssen perfekt sein.** Grafik muss zur Vorlage passen, Platzhalter nie als fertig verkaufen.
- Beim Berichten „geprüft“ und „nicht geprüft“ trennen. Bilder ganz ansehen. Fragen statt annehmen. „Alles“ heißt alles.
- Tokens/Zeit sparen: gezielt testen, keine unnötigen Komplett-Durchläufe.

## Arbeiten am Code
Godot 4.5.1 („Godot_v4.5.1-stable“), Projektpfad `godot/`.

| Zweck | Befehl (im Ordner `godot/`) |
|---|---|
| Syntax/Parse-Check | Projekt im Editor öffnen oder `godot --headless --path . --quit` und auf `SCRIPT ERROR` achten |
| Regressionstest | Spielstände löschen (`%APPDATA%/Godot/app_userdata/Kingdawn/kingdawn_save*.json`), dann `godot --headless --path . -- --pakettest=<ordner>` → **17× „OK“** |
| Feature-Tests | `-- --schleichtest`, `--pruefetest`, `--bewohnertest`, `--soldtest`, `--restetest` (Spielstände vorher löschen) |
| Bilder | `-- --schleichbild=<png>`, `--drehbild=<png>` |
| Animations-Vorschau | `tools/anim_preview.gd` (Aufruf steht im Kopf der Datei) |

**Wichtige Code-Fakten**
- Ohne Editor-Import sind neue `class_name` nicht registriert, dann `load("res://…")` benutzen.
- Figuren sind `PkChar` (Web-Chibi-Modelle, rigify-artiges Skelett). Eigene Clips werden zur Laufzeit erzeugt (`scripts/pk_anim.gd`).
- Blickrichtung von Gegnern und Siedlern: vorwärts = (sin yaw, 0, cos yaw).
- Der Spieler setzt die Kamera in `_process` jedes Bild neu. Bei Kamerafahrten (cine) muss `_process` früh zurückkehren.
- Kreaturen sind `Node3D`, keine Physik-Körper (kein `get_rid`).

## Veröffentlichen (Ablauf je Version)
1. Version in `scripts/title.gd`, `data/i18n.json` und `export_presets.cfg` erhöhen.
2. Windows exportieren: `godot --headless --path . --export-release "Windows Desktop" <out>/Kingdawn.exe`.
3. Commit und Push auf `grafik-v2`.
4. iOS-App bauen: `git push -f origin HEAD:ios-build` startet `.github/workflows/ios.yml` (macOS-Runner, unsigniert). Die IPA landet im Release `ios-latest`; herunterladen per `gh api -H "Accept: application/octet-stream" repos/neyshsauna/KINGDAWN/releases/assets/<id>` und dem Besitzer schicken. Das Repo ist öffentlich (sonst keine kostenlosen Actions-Minuten).
5. Kein Web-Export mehr (Entscheid 25.12.).

## Stand
- **3.60–3.63:** Wachen, Bewohner eigener Orte, Karawanen, Abwerben mit Sichtlinie, Kürbis/Truthahn erst nach Forschung „Neue Welt“.
- **3.63:** Schleichen & Entdecken (`scripts/stealth.gd`): Sichtkegel, Hören, Verdacht, leises Ausschalten mit Messer.
- **3.64:** Animationen für Schleichen und Ausschalten (`scripts/pk_anim.gd`) mit Kamerafahrt.
- **3.66 (Leistung):** Animations-LOD (`scripts/anim_lod.gd`: unsichtbare Figuren pausiert, ab 40 m jedes 2., ab 90 m jedes 4. Bild), Feldpflanzen als MultiMesh, HLOD für Dorfhäuser ab 45 m (`merge.gd hlod()`, 1 Zeichenaufruf je Haus), Sichtweiten-Bug behoben (`realm.view_range` respektiert Meta `vr`: Einrichtung 24 m, Kleinteile 50 m). Dorf-Ansicht Web: 881 → 541 Zeichenaufrufe, Dorf aus 75 m: 730 → 430. Messen: `--perftest=<pfad> [--perfdorf|--perffeld|--perfhaus]`.
- **3.68–3.73 (iPhone-Leistung, gemessen mit dem Leistungstest im Pausenmenü):** Besitzer will **immer 100 % Auflösung** (keine dynamische Absenkung). Handy-Browser rechnet mit max. 2× Pixeldichte (Shim in `tools/webparts.sh`). iPhone 18 Pro im Browser ist **prozessor-begrenzt**, nicht Grafik: Gras/Schatten/Auflösung ändern kaum etwas. Hebel waren: CPU-Partikel nur bis 60 m (`main._pfx_tick`), Tier-/Siedler-KI ab 35 m jedes 2. Bild, Abstandsraster in `creatures.separate`, Feindliste pro Bild. Ergebnis Startpunkt Niedrig: 36 → 26 ms (fest 30 FPS). Cloud-Spielstände über Artifact-db (`tools/webcloud.html`, privat je Konto) + Autospeichern alle 2 Min. Tests: `--perftest=<p> --perfbench|--perfcpu|--perfpause`.
- **3.67 (Arbeitsstädte, Idee des Besitzers, nicht aus HTML):** `scripts/worktowns.gd`. Je Reich 1 Minenstadt, 1 Holzfällerlager, 1 Gutshof; Fischerdörfer nur an flachem Seeufer (Karte hat 1 See → meist 2). Technisch Dorf mit Schlüssel `work`. 6 Soldaten + Ritter; alle tot → beim Vorarbeiter Erobern / Plündern (Münzen + Lager, 30 Min gesperrt) / Niederbrennen (Ruine). Eigene Stadt: 2,5× Dorf-Produktion ins Ortslager, Palisade 160 Holz/40 Stein/120 Münzen, Bauzeit ~7–15 Min, +2,5 Verteidigung im Reichskrieg. Feind-Städte schicken ab 24 Waren einen Lieferkarren (Pferd + Wagen, 2 Begleitwachen) zur Hauptstadt; überfallen = Ware als Beute. Speicherfeld `wt` (fehlt in alten Ständen → Standard). Test: `--seed=7 --arbeitstest=<pfad>`.
- **3.74–3.77 (Leistung/App):** Ferne Bäume als Billboards (`scripts/impostor.gd`, Atlas je Art und Jahreszeit, zur Laufzeit gebacken). Partikel-LOD, KI-Raster. iOS-App über GitHub Actions; in der App 8,3 ms auf „Niedrig“ (120 Hz). App: Baum-Sichtweite 120–200 m. Ego-Arm wackelt weniger, Frühlingsblüten rosa.
- **3.78:** Wachen spawnen nicht mehr in Mauern (`realm._free_spot`). Dörfer mit 3 Anlagen (Straßendorf, Angerdorf, Haufendorf) statt Halbkreis; Mauer-Versatz behoben (`castle.gd` global_position).
- **3.80–3.81 (Dorf-Stil „erdig-stilisiert“):** Dächer Stroh/Schindeln/alte Ziegel (Poly Haven CC0, `assets/village/ph/`), gedeckte Putz-/Holz-/Steinfarben (`house._vary` vor dem Zusammenfassen), Turmhelme dunkel. Dorfplatz gepflastert mit Brunnensockel (`realm._plaza`), Markt mit 2 Ständen (`_market`), Steinstufen statt Rampen, Holzstapel, Hofzäune, Blumen (über `Models.parts` mit Blätter-Shader), Bäume im Dorf (`_village_trees`), Trampelpfade zu jeder Haustür (`pl["lanes"]`). **Wichtiger Fix:** Wegekarte nutzte 320 m statt echter Weltgröße → alle Wege in der großen Welt lagen verschoben. Bilder: `-- --seed=7 --dorfshots=<pfad>`.
- **3.82 (Fehlersuche, zusammen mit Dorfleben, Lagern/Burgen, Aufträgen und „Stimmige Welt“):** Heer-Menü war leer (falscher Parameter bei `icon_button`), Lücke neben allen Burgtoren zu, Spielstand wird sicher geschrieben (`.tmp` → Tausch, `.bak`, `.defekt`; `survival.read_save/write_save/remove_save` statt direktem Dateizugriff benutzen), Speichern beim Wechsel in den Hintergrund, Tod mit 0 Leben, Truhen zählen beim Bauen, Nebel-Absturz im Wetter, Gelände im Haus (`House.ground_top`), Türgriff-Striche (`tools/fix_uv.py`), Dorfplatz in der Ferne, Zinnen/Bergfriedtür/Brettertextur (`T_Plank_*`). Notlösung der Dorfplanung sucht gründlicher (Häuser standen ineinander, seit Marktstände Platz reservieren). Prüfungen: `-- --seed=7 --bugtest=place|spalt|tang|menues`. Der alte `--feldzugtest` stellt das Heer in der kleinen Welt außerhalb der Karte ab und schlägt deshalb fehl. In großen Welten klappt der Feldzug.
- **3.83 (Gelände, Aufträge, Begegnungen):**
  - Neue Zufallswelten sind flacher (rund 40 % statt 5 % ebene Fläche, `main._plains`, Geländeversion `world.terr`, fehlt sie im Stand = altes Gelände). Dörfer und Burgen suchen ebenere Plätze. Vergleich: `--gelaende=1`.
  - Boden: weniger und hellere Erdstellen (`shaders/ground.gdshaderinc`, gemeinsam für Gelände und Rasen), kein Kachelmuster, Wege erdfarben. Bäume im Frühling grün statt weiß-beige (Schwelle `BLOOM` in `impostor.gd` = Wert in `leaves.gdshader`), Stämme braun.
  - Aufträge (`quests.gd`): zwei zur Wahl, abbrechen kostenlos, Beziehung zum Dorf steigt, Handwerkswaren nur mit passender Werkstatt.
  - Begegnungen (`begegnung.gd`, aus HTML): fahrender Händler (22 %) oder verletzter Reisender (15 %) am Morgen, höchstens eine je Tag.
  - Lerninhalte entfernt, Herbsternte +25 %, Belagerungen seltener (Normal alle 2 Tage, Hart täglich).
  - Fehler behoben: Handelsfenster wurde nach einem Kauf nicht aktualisiert, Münzen konnten ins Minus gehen.
  - Tests: `--seed=7 --auftragtest` 34× OK, `--seed=7 --stimmigtest` 17× OK. **Vor jedem Test Spielstände löschen**, sonst schlagen sie zufällig fehl.
- **26.12. Goblin-Lager (`scripts/goblins.gd`, aus HTML `GCS`), noch ohne Versionsnummer:** 3 Lager (riesige Welt 5) mit Häuptling, 4–7 Goblins und Truhe zum Öffnen. Ausheben: 40 Münzen. Nächtliche Überfälle kommen nur noch aus Richtung eines besetzten Lagers, alle leer = Ruhe, nach 10 Tagen neue Bande. Neuer Auftrag „Hebe das Goblin-Lager aus“. Spielstand-Feld `gob`. Test: `--seed=7 --auftragtest` 49× OK.
  - **Goblin- und Banditenlager sind im Würfelstil** (`scripts/vox_camp.gd`, auch der Gefangenen-Käfig; Übersicht: `-s tools/voxel/lagerbogen.gd -- <png>`). Der Platz wird eingeebnet (`creatures.level_camp`, Pad mit 6 Werten = nicht gespeichert), alle Teile stehen im Blockraster in 90°-Schritten auf acht festen Plätzen. Zelte sind begehbar (`vox_camp.walls`, 4,5 m breit), darin Schlafplätze und Beute: `scripts/lagerbeute.gd` (Truhe, Kiste, Sack, je einmal; Spielstand-Feld `lb`; neue Goblin-Bande füllt nach). Rund 45.000–50.000 Dreiecke je Lager. Prüfung: `--seed=7 --lagerbild=<pfad>` zählt schwebende Teile und macht Bilder. Goblins, Skelette, Lich und Golems haben eigene Würfelkörper (`vox_char._monster`, Übersicht: `figurenbogen.gd -- <png> Idle gegner`). Noch alt: Nordmänner-Insel.
- **26.12. Laden repariert:** Nach dem Laden bekam jeder für Dörfer/Wege weggeräumte Baum einen Stumpf und wuchs nach, und nach jedem Hausbau oder Ebnen wurde der ganze Wald neu gewürfelt. Jetzt entsteht die Welt beim Laden ohne die geebneten Stellen, danach kommen sie dazu (`main._apply_late_pads`). Weggeräumte Bäume stehen getrennt unter `clr`. Prüfung: `--seed=7 --lagerbild=speichern`, dann `--lagerbild=laden` → gleiche Prüfsummen. **Weltaufbau darf nie von Spieler-Pads abhängen.**
- **3.65:** iPhone quer zeigt das Titelmenü. Web-Look ist nicht mehr milchig (Nebel und Belichtung für `gl_compatibility`).
- **Charaktersystem** (`charaktersystem/`, eigene README):
  - Fertig: modulare Figuren aus Blender-Export und Godot-Assembler/Generator (19 Archetypen, Fraktionsfarben, Seeds, 1 Draw-Call pro Figur).
  - **Die Demo-Figuren sind nur Klotz-Platzhalter und entsprechen NICHT der Stilvorlage.**
  - Noch nicht ins Spiel eingebaut.

## Nächste Aufgaben (in dieser Reihenfolge)
**22.12.: Figuren auf Eis – Priorität Spielinhalt, Grafik-Optimierung, Leistung (siehe CLAUDE.md).**

1. **Echte Figuren:** Zwei kostenlose CC0-Packs von quaternius.com über „Just give me the Download“ (0 €) laden:
   - **Universal Base Characters**
   - **Modular Character Outfits – Fantasy**

   Sie haben dasselbe Humanoid-Rig wie die schon genutzte Quaternius-Animationsbibliothek (UAL).
   - An `charaktersystem/` anbinden: Slots, Ausblendregeln, Generator, Fraktionsfarben.
   - Aufstellung wie im Konzeptbild rendern: Bauer, Schmied, Wache, Ritter, Bogenschütze, Bandit, Priester.
   - Fehler des KI-Konzeptbilds nicht übernehmen (Bogen, Spitzhacke beim Blocken; Waffen kommen später).
2. Danach die neuen Figuren im Spiel einsetzen (statt PkChar) und dabei Animationen, Schleichen und Ausschalten prüfen.
3. Offen / nicht geprüft:
   - Leistung auf dem echten iPhone
   - Ausschalten bei Rittern, Skeletten und Kobolden (nicht-pk-Skelette nutzen einen Ersatz)
   - Burgmauern und Blütenbäume im Web noch heller als am PC

## Weitere Unterlagen
- `docs/html-abgleich.md`: was aus der HTML-Fassung übernommen wurde.
- `docs/offene-punkte.md`: die Sammelliste.
- `docs/baukasten-plan.md`: eigener Figuren-Baukasten per KI + Blender (Alternative bzw. Ergänzung zu Quaternius).

Die übrigen Projekt-Docs auf claude.ai (Pläne für Grafik, Krieg, Mehrspieler, Chunks usw.) stammen größtenteils aus der HTML-Zeit. Der Besitzer kann sie bei Bedarf als Datei weitergeben.

## 27.12. – Nichts schwebt mehr
- Würfelgelände ist gestuft, darum standen Dinge oft über tieferen Blöcken in der Luft. Jetzt: Streuobjekte (`settle`), Ortsteile (`node_ground`), Gehege/Bauteile je Teil (`settle_parts`), ganze Gruppen und zusammengefasste MultiMeshes (`settle_whole`, `_settle_mm`) nach dem Weltaufbau (`settle_world`). Pfosten, auf denen etwas aufliegt, werden nach unten verlängert statt verschoben.
- Haus-Außenteile (Bank, Fass, Holzstapel) tragen Meta `aussen`, bleiben im Würfelstil einzeln zusammengefasst und werden auf den Boden gesetzt (`settle_aussen`).
- Torflügel (Burg, Palisade) reichen in den Boden; Felder liegen als Würfel-Erde auf den Blöcken (`_field_drape`).
- Prüfer: `KD_SCHWEBE=1` (+ `KD_SCHWEBE_ALLE=1`, `KD_SCHWEBE_BILD=8`) bei `--gelaendebild`. Seed 7: 3771 → 157 Treffer; der Rest sind große Felsen über Stufen, Boote/Stege am Wasser, Holzstapel-Reihen und Plätze – auf den Bildern stehen sie auf.
- Offen: Lager/Zelte (vox_camp, anderer Chat) nicht einzeln angesehen; später gebaute Teile laufen über build.gd (settle_parts), nah.gd-Netze im Hintergrund über ihren Ursprung.

## 27.12. – Nichts steckt mehr in Blöcken (Gehege, Zäune, Bauen)
- Würfelstil: Bauflächen werden genau auf eine Blockoberkante geebnet (`_level_site` rundet auf `VX`, `level_here()` für Weltaufbau-Gehege/Felder in worktowns/realm). Im Kern einer Fläche gilt nur die älteste Fläche (`_pad_h`), dadurch bleibt Bebautes eben, wenn daneben gebaut wird.
- Palisaden, Tore, Burgmauern/-türme/-treppen werden im Würfelstil je Stück geebnet (am Hang Stufe je Stück statt Luft oder Block im Zaun).
- Große Tiere halten im Gehege Abstand zum Zaun (`farm._section`).
- Test: `--bauhang=/tmp/bh/b` baut Gehege, Palisaden, Tor, Hütte wie ein Spieler am Hang und meldet Schweben/unebenen Grund. `--farmtest` ebnet jetzt wie echtes Bauen.

## 27.12. – Updates ohne Neuinstallation
- Hauptszene ist jetzt `boot.tscn` (`boot.gd`): nur auf iOS (oder mit `KD_UPDATE_URL`) holt sie `kd_update.json` aus dem Release `update-latest`, lädt `kd_patch.pck` (sha256 geprüft) nach `user://update/` und lädt ihn mit `load_resource_pack`, dann `main.tscn`. Offline: der letzte Patch bleibt. Absturzschutz: `start.lock` (main.gd löscht es nach 20 s) zählt mit, nach zwei abgebrochenen Starts hintereinander fliegt der Patch raus und diese Version wird übersprungen. Neue IPA (andere `build_id.txt`) verwirft alte Patches.
- `ios.yml` schreibt `build_id.txt` und legt `base.pck` + `base_id.txt` ins Release `ios-latest`. `update.yml` (Push auf `update`): `--export-patch "iOS" --patches base.pck`, Release `update-latest`.
- Update ausliefern: `git push origin grafik-v2:update`. Lokal getestet (Mini-Projekt): Download, neue `class_name`, offline, Absturzschutz, falsche Prüfsumme. Mit dem ganzen Spiel lokal durchgespielt (Patch laden, offline, zwei Abbrüche). IPA mit Updater: 3.88. Erstes Update: 3.89 (Feldzüge). Bei einem Update nur `title.gd` und `i18n.json` hochzählen, `export_presets.cfg` erst mit der nächsten IPA.

**27.12. Härtetest (3.90, Update):** Behoben: Teile mit `top_level` (Acker-Erde) wurden von `merge.gd` als Ortsteile verrechnet und schwebten an jedem Ort bis zu mehrere hundert Meter entfernt in der Luft; alte Feldkiste wurde mit eingebacken (schwarze Platte über Feldern); `settle_world` zog ferne Häuser einen Block in den Boden (Sockel war noch nicht geladen); Schnee lag auf Würfeldächern nur auf den waagerechten Stufen. Prüfungen: `--bugtest=place` meldet jetzt auch „NETZ WEIT WEG“, neu `dauer`, `fuellen` + `neu`. **Achtung beim Testen:** Ohne Grafik (`--headless`) stürzt Godot beim Aufbau großer Welten etwa bei jedem 8. Lauf ab (Netze auf mehreren Threads im Dummy-Treiber). Mit Vulkan 0 von 6 im Stresstest, ist also kein Spielfehler.

## 27.12. – Würfelstil-Feinschliff (Chat Kingdawn)
- Hand-Gegenstände: `scripts/vox_items.gd` rastert Grundformen fein (2 cm) in ihrem eigenen Raster, ein Netz, Cache; Prüfbilder `tools/voxel/waffenbogen.gd`, `--waffenbild` (Ego aller 18 Dinge, Hieb in 8 Bildern, Schuss).
- Gleiche Technik mit gröberen Würfeln und Material-/Texturfarben für Steg, Langhäuser, Langschiffe, Türme, Runenstein, Gestelle, Wracks, Fundstellen.
- Burgmauern: schräge Mauern im eigenen gedrehten Raster, Quadermauerwerk (`voxelize.gd _quader`).
- Ladefilm neu im Würfelstil (`tools`: `/tmp/clip.sh`-Ablauf: `KAMOV=1 KA=<szene> --keyart`, ffmpeg theora).
- Bildtafeln je Jahreszeit (`impostor.gd atlases`, `blend`): die nächste Jahreszeit wird im Hintergrund mit eigenen Material-Kopien vorgebacken und überblendet im Gleichschritt mit den Bäumen.
- Schwebe-Prüfer: `KD_BLICK=x,y,z;…` oder `KD_BLICK=fund` zeigt bestimmte Stellen aus drei Richtungen.
- **Würfel-Charakter-Baukasten (Teil 1):** „Charakter erstellen“ zeigt jetzt Geschlecht, Körperbau, Hautton, Augen, 9 Frisuren, Haarfarbe, 6 Bärte, Kleidungsfarbe, Fraktionsfarbe (wie HTML) und „Zufälliges Aussehen“ (`title.gd`, Schlüssel `k_*` im Look; alte Looks mit `pk` laufen weiter). `pk_char.from_look` → `VoxChar` Figur „Spieler“. Prüfbilder: `tools/voxel/baukastenbogen.gd`, `--erstellbild`. Nächster Teil: Kleidung/Rüstung je Stufe und Rang sichtbar (Gestrandeter → König, Volk-Ränge).
