# Kingdawn – Übergabe (Stand 22.12.2026, Version 3.73)

Für jeden, der am Projekt weiterarbeitet (Mensch oder Claude Code mit eigenem Account). Erst ganz lesen.

## Projekt
- **Kingdawn** ist ein Survival- und Königreich-Spiel in **Godot 4.5.1**: Mittelalter bis Elektronik-Zeitalter, Siedler, Handel, Krieg, Schleichen, Lernwissen.
- Ziele: Windows-.exe und ein Web-Export fürs iPhone/iPad. Der Besitzer testet auf dem iPhone in der Claude-App.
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
3. Web exportieren: Mobil- und Desktop-Variante, dann `tools/webparts.sh <mobil> <desktop> <out>`.
4. Die Web-Test-Artifacts auf claude.ai kann nur der Besitzer-Account aktualisieren. Ein anderer Account liefert die .exe bzw. den Web-Export als Datei.
5. Commit und Push auf `grafik-v2`.

## Stand
- **3.60–3.63:** Wachen, Bewohner eigener Orte, Karawanen, Abwerben mit Sichtlinie, Kürbis/Truthahn erst nach Forschung „Neue Welt“.
- **3.63:** Schleichen & Entdecken (`scripts/stealth.gd`): Sichtkegel, Hören, Verdacht, leises Ausschalten mit Messer.
- **3.64:** Animationen für Schleichen und Ausschalten (`scripts/pk_anim.gd`) mit Kamerafahrt.
- **3.66 (Leistung):** Animations-LOD (`scripts/anim_lod.gd`: unsichtbare Figuren pausiert, ab 40 m jedes 2., ab 90 m jedes 4. Bild), Feldpflanzen als MultiMesh, HLOD für Dorfhäuser ab 45 m (`merge.gd hlod()`, 1 Zeichenaufruf je Haus), Sichtweiten-Bug behoben (`realm.view_range` respektiert Meta `vr`: Einrichtung 24 m, Kleinteile 50 m). Dorf-Ansicht Web: 881 → 541 Zeichenaufrufe, Dorf aus 75 m: 730 → 430. Messen: `--perftest=<pfad> [--perfdorf|--perffeld|--perfhaus]`.
- **3.68–3.73 (iPhone-Leistung, gemessen mit dem Leistungstest im Pausenmenü):** Besitzer will **immer 100 % Auflösung** (keine dynamische Absenkung). Handy-Browser rechnet mit max. 2× Pixeldichte (Shim in `tools/webparts.sh`). iPhone 18 Pro im Browser ist **prozessor-begrenzt**, nicht Grafik: Gras/Schatten/Auflösung ändern kaum etwas. Hebel waren: CPU-Partikel nur bis 60 m (`main._pfx_tick`), Tier-/Siedler-KI ab 35 m jedes 2. Bild, Abstandsraster in `creatures.separate`, Feindliste pro Bild. Ergebnis Startpunkt Niedrig: 36 → 26 ms (fest 30 FPS). Cloud-Spielstände über Artifact-db (`tools/webcloud.html`, privat je Konto) + Autospeichern alle 2 Min. Tests: `--perftest=<p> --perfbench|--perfcpu|--perfpause`.
- **3.67 (Arbeitsstädte, Idee des Besitzers, nicht aus HTML):** `scripts/worktowns.gd`. Je Reich 1 Minenstadt, 1 Holzfällerlager, 1 Gutshof; Fischerdörfer nur an flachem Seeufer (Karte hat 1 See → meist 2). Technisch Dorf mit Schlüssel `work`. 6 Soldaten + Ritter; alle tot → beim Vorarbeiter Erobern / Plündern (Münzen + Lager, 30 Min gesperrt) / Niederbrennen (Ruine). Eigene Stadt: 2,5× Dorf-Produktion ins Ortslager, Palisade 160 Holz/40 Stein/120 Münzen, Bauzeit ~7–15 Min, +2,5 Verteidigung im Reichskrieg. Feind-Städte schicken ab 24 Waren einen Lieferkarren (Pferd + Wagen, 2 Begleitwachen) zur Hauptstadt; überfallen = Ware als Beute. Speicherfeld `wt` (fehlt in alten Ständen → Standard). Test: `--seed=7 --arbeitstest=<pfad>`.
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
