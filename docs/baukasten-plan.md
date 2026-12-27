> **Ersetzt (27.12.):** Seit dem Würfelstil (26.12.) entstehen Figuren per Skript in `scripts/vox_char.gd`. Den Würfel-Charakter-Baukasten macht der Chat „Kingdawn“ (siehe CLAUDE.md). Dieser KI-/Blender-Plan gilt nicht mehr.

# Eigener Figuren-Baukasten (kostenlos, KI + Blender) – Auftrag für Claude Code am PC

Ziel: ein eigener modularer Baukasten im Stil des Konzeptbilds. Ein Grundkörper (m/w), dazu tauschbare Teile (Haare, Helme, Oberteile, Rüstung, Hosen, Stiefel, Umhänge, Schultern, Handschuhe), alle auf **einem** Skelett. Das System dafür existiert schon in `charaktersystem/` (Slots, Ausblendregeln, Paletten, Export, Godot-Generator). Dieser Plan liefert die echten Modelle dazu.

Werkzeuge (alle kostenlos):
- **TRELLIS** (Microsoft, MIT-Lizenz) oder **Hunyuan3D 2.1** (Tencent Community License, in der Türkei erlaubt, kein Einsatz in EU/UK/Südkorea). Beide laufen lokal auf der Grafikkarte.
- **Blender**.
- **Mixamo** (kostenlos, Adobe-Konto, darf in Spielen genutzt werden) oder **AccuRIG** fürs Grundskelett.

Lizenz jeder Quelle in den Credits festhalten. Nichts Kostenpflichtiges verwenden. Tripo-Gratis-Modelle sind nicht kommerziell nutzbar, also nicht verwenden.

## Schritt 1 – Bilder vorbereiten (der Besitzer liefert, Claude prüft)
- **Grundkörper m und w:** frontal, A-Pose (Arme 45°), ganzer Körper, schlichte enge Unterkleidung, neutraler Hintergrund, keine Waffe, keine Haare über den Schultern. Wenn möglich zusätzlich eine Seitenansicht.
- **Jedes Ausrüstungsteil einzeln:** freigestellt auf neutralem Hintergrund, etwa „Topfhelm, Vorderansicht“, „Wappenrock mit Kreuz, flach“, „Lederstiefel, Paar“, „Schulterplatte“.
- Stil wie im Konzeptbild: Low-Poly, matte Farben, klare Flächen.
- Die Fehler des Konzeptbilds (Bogenhaltung, Spitzhacke beim Blocken) nicht übernehmen.

## Schritt 2 – Bild → 3D
- Erst TRELLIS bzw. Hunyuan3D lokal einrichten und die Grafikkarte samt VRAM prüfen. Bei zu wenig VRAM die Mini-Variante oder die kostenlose Hugging-Face-Demo nehmen.
- Pro Bild 2–4 Durchläufe und das beste Ergebnis wählen. Das Render-Vergleichsbild ansehen und dem Besitzer zeigen.

## Schritt 3 – Grundkörper fertig machen (Blender-Skript)
- Auf 4 000–6 000 Dreiecke reduzieren (Decimate, symmetrisch), Größe 1,8 m, Füße auf z = 0, Blick −Y, Transformationen anwenden.
- Riggen: Mixamo oder AccuRIG. Danach die Knochen auf die Namen aus `charaktersystem/README.md` umbenennen (Godot `SkeletonProfileHumanoid`) und die A-Pose prüfen.
- Körperzonen trennen: BODY_HEAD/TORSO/ARMS/HANDS/LEGS/FEET, damit Kleidung Teile ausblenden kann.

## Schritt 4 – Teile anziehen (Blender-Skript, das Herzstück)
1. Teil auf 300–1 500 Dreiecke reduzieren und am Körper ausrichten: Position und Größe anhand der Knochen, z. B. Helm am Kopfknochen, Stiefel an den Füßen.
2. **Anpassen:** Shrinkwrap mit 5–15 mm Abstand nach außen auf den Körper (bzw. aufs darunterliegende Teil). Danach Smooth Corrective, damit nichts durchsticht.
3. **Gewichte übernehmen:** Modifier „Data Transfer“ (Vertex Groups, Nearest Face Interpolated) vom Grundkörper übernehmen, normalisieren, max. 4 Einflüsse.
4. Farben auf die 16 Paletten-Materialien `PAL_*` abbilden: Texturfarben clustern und der nächsten Palettenfarbe zuordnen. Das hält den Stil einheitlich und Fraktionsfarben tauschbar. Wo nötig, Wappen als kleine Zusatztextur.
5. Nach Namensregel benennen (`SLOT__teil_nr[__m|__f]`) und an das Rig hängen.

## Schritt 5 – Prüfen und exportieren
- `charaktersystem/blender/kd_char_export.py --fix` und danach ohne `--fix`: 0 Fehler.
- In Godot das Lineup rendern (`charaktersystem/godot/characters/test/character_lineup.tscn`, `--shot`, `--pose`):
  - Nichts sticht durch, Teile folgen der Pose.
  - Vergleich mit dem Konzeptbild: Bauer, Schmied, Wache, Ritter, Bogenschütze, Bandit, Priester.
- Das Bild dem Besitzer zeigen, **bevor** etwas als fertig gilt.

## Reihenfolge
1. Grundkörper m
2. Ein komplettes Set (Wache) als Durchstich: Helm, Wappenrock, Kettenhemd, Hose, Stiefel, Handschuhe
3. Lineup prüfen und mit dem Besitzer abstimmen
4. Restliche Teile laut Konzeptbild-Tabelle („Rüstung & Ausrüstung“)
5. Grundkörper w (Teile mit `__f`-Varianten, wo nötig)
6. Skelett und Kobold als eigene Rigs

## Ehrliche Grenzen
- KI-Teile passen nie auf Anhieb. Schritt 4 braucht Iteration. Bei manchen Teilen ist es schneller, wenn Claude sie per Blender-Skript selbst modelliert (Helme, Schulterplatten, Gürtel, Stiefel sind einfache Formen).
- Gesichter und Hände von KI-Körpern sind oft schwach. Notfalls den Kopf der Quaternius-Basisfigur (CC0) nehmen.
- Wenn der Durchstich (Wache) nicht überzeugt: auf den Quaternius-Baukasten zurückfallen und nur Sonderfiguren per KI machen.
