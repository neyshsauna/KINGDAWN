# Kingdawn – Modulares Low-Poly-Charaktersystem (Blender 4.x/5.x → Godot 4.5)

Ein Rig pro Körperbau, viele austauschbare Teile, ein Material, eine Farbpalette.
Jede Figur wird zur Laufzeit zu **einem Mesh mit einem Material** zusammengefügt, also 1 Draw-Call pro Figur (plus Schatten).

```
kd_chars/
├─ blender/
│  ├─ kd_char_export.py      Prüfen + Reparieren + .glb/.catalog.json exportieren (bpy, läuft auch ohne Oberfläche)
│  ├─ kd_char_demo.py        Baut 3 Demo-Rigs (Mensch, Skelett, Kobold) mit 88 Blockout-Teilen
│  └─ kd_demo.blend          Ergebnis des Demo-Skripts
└─ godot/characters/         → genau so nach res://characters/ kopieren
   ├─ rigs/                  KD_<Rig>.glb + KD_<Rig>.catalog.json (vom Exporter)
   ├─ shaders/kd_char.gdshader
   ├─ scripts/
   │  ├─ character_appearance.gd   Resource: Rig, Körper, Teile, Farben, Abnutzung, Größe, Archetyp, Seed
   │  ├─ character_catalog.gd      Lädt glb + Katalog, Teile-Suche, Optionen für den Editor
   │  ├─ character_assembler.gd    Node3D: baut die Figur, Merge, Cache, Sockets, Treffer-Blitz
   │  └─ character_generator.gd    19 Archetypen + Spieler, Fraktionen, Paletten, Seed
   └─ test/character_lineup.tscn   Alle Archetypen × 4 Seeds, Pose- und Selbsttest
```

---

## 1. Ordner- und Namensregeln

### Blender
| Was | Regel | Beispiel |
|---|---|---|
| Rig (Armature) | `KD_<Name>`, steht im Ursprung, Blick nach −Y | `KD_Human`, `KD_Skeleton`, `KD_Goblin` |
| Teil (Mesh) | `SLOT__teil_nr[__m\|__f]`, Kind des Rigs | `TORSO__chain_01`, `BODY_TORSO__base_01__f` |
| Material | nur `PAL_<FARBE>` (16 Stück, siehe Palette) | `PAL_METAL`, `PAL_HERALD_A` |
| Sockel (Waffen später) | Knochen `Socket_HandR/HandL/Back/Hip`, nicht verformend | – |
| Optionale Eigenschaften | `kd_hides`, `kd_tags`, `kd_tier` (Objekt → Benutzerdefinierte Eigenschaften) | `kd_hides = "HAIR,BEARD"` |

`.001`-Endungen sind egal, der Exporter entfernt sie. Teil ohne `__m/__f` passt auf beide Körper; mit Endung wird der passende bevorzugt.

### Slots
`BODY_HEAD, BODY_TORSO, BODY_ARMS, BODY_HANDS, BODY_LEGS, BODY_FEET` = nackter Grundkörper, wird automatisch gesetzt.
`FACE, HAIR, BEARD, HEADGEAR, MASK, TORSO, TABARD, ROBE, CAPE, BELT, SHOULDER_L, SHOULDER_R, ARMS, HANDS, LEGS, FEET` = austauschbar.

### Godot
`res://characters/rigs/` (glb + json), `scripts/`, `shaders/`, `test/`. Die glb **nicht** von Hand ändern. Import-Einstellungen bleiben Standard. Für Fremd-Animationen: im Import-Dialog *Skeleton → Retarget → BoneMap* mit `SkeletonProfileHumanoid` setzen.

---

## 2. Rig- und Slot-Konzept

**A-Pose:** Arme 45° nach unten, Handflächen nach unten, Beine hüftbreit und gerade, Füße bei z = 0, Blick −Y (in Godot +Z nach vorn nach Import). Die A-Pose verzerrt Schultern beim Skinnen weniger als die T-Pose.

**Knochennamen = Godot `SkeletonProfileHumanoid`** (der Exporter prüft das):
`Root, Hips, Spine, Chest, UpperChest, Neck, Head, LeftShoulder, LeftUpperArm, LeftLowerArm, LeftHand, LeftUpperLeg, LeftLowerLeg, LeftFoot, LeftToes` und dasselbe mit `Right…`.
Damit laufen Mixamo- und UAL-Animationen über Retargeting auf allen drei Rigs, auch Skelett und Kobold.

**Gewichte:** höchstens 4 Knochen pro Vertex, normalisiert, keine ungewichteten Vertices. Low-Poly-Teile sind meist starr an einen Knochen gebunden, das sieht sauber aus und ist billig.

**Clipping-Regeln** (das Ausblenden passiert automatisch, `kd_hides` überschreibt es):
1. Kleidung liegt 5–15 mm über dem Teil darunter. Schichten von innen nach außen: Körper → TORSO → TABARD → SHOULDER → CAPE.
2. Teil bedeckt eine Körperzone komplett → Körperzone wird ausgeblendet (Hemd → `BODY_TORSO`, Kettenhemd/Platte/Gambeson → auch `BODY_ARMS`, Stiefel → `BODY_FEET`). So kann nichts durchstechen, und es spart Dreiecke.
3. Geschlossener Helm / Topfhelm → `HAIR, BEARD, FACE, BODY_HEAD`. Kapuze/Kettenhaube → `HAIR`. Hut/Kappe → Haar wird gegen die `_cap`-Variante (kurz geschnitten) getauscht.
4. Robe/Kleid → Rumpf, Arme, Beine und `LEGS`, `TORSO`.
5. Maske/Schal → `BEARD`.
6. Monster: nur ausblenden, was wirklich verdeckt ist (Lumpen beim Skelett: `kd_hides = ""`, sonst fehlen die Knochenbeine).

**Dreiecks-Richtwerte:** Figur voll ausgerüstet ≈ 3 500 (Handy). Pro Slot stehen sie in `TRI_BUDGET` im Exporter; Überschreitung ist eine Warnung, kein Fehler.

### Palette (ein Material, 16 Farben)
`SKIN, HAIR, EYES, CLOTH_A, CLOTH_B, LEATHER, METAL, METAL_DARK, TRIM, HERALD_A, HERALD_B, WOOD, BONE, ACCENT, GLOW, DARK`
Der Exporter schreibt die Farbnummer in ein Vertex-Attribut. Der Shader holt die echte Farbe aus `pal[16]`. Deshalb braucht man keine Texturen, ein Wappenwechsel kostet nichts, und alle Teile teilen sich ein Material. `METAL*` glänzt metallisch, `GLOW` leuchtet (Skelett-Augen), `wear` legt Schmutz/Rost darüber.

---

## 3. Blender: Export

```bash
# In Blender (Scripting-Tab) oder ohne Oberfläche:
blender kd_demo.blend --background --python kd_char_export.py -- --out /pfad/zu/godot/characters/rigs
#   --rig KD_Human   nur ein Rig
#   --fix            Transformationen anwenden, Gewichte normalisieren/auf 4 kürzen, Ursprung setzen
blender --background --python kd_char_demo.py -- --save kd_demo.blend   # Demo-Rigs neu bauen
```
Der Exporter prüft und **bricht bei Fehlern ab**, bevor er etwas schreibt (Exit-Code 1). Getestet:
- nicht angewendete Skalierung → „Transform nicht angewendet“
- fremdes Material → „kein Paletten-Material“
- falscher Name → „Name passt nicht zu SLOT__teil“
- außerdem: fehlende Knochen, Armature-Modifier, negative Skalierung, ungewichtete Vertices, > 4 Einflüsse, Füße nicht auf dem Boden

Er arbeitet nur auf Kopien, die Szene bleibt unverändert.

## 4. Godot: Benutzung

```gdscript
# NPC aus Archetyp + Seed (nur diese zwei Werte speichern):
var ch := CharacterAssembler.new()
add_child(ch)
ch.appearance = CharacterGenerator.generate("ritter", 1234, "nordbund")   # Fraktion optional
ch.build()
ch.anim.play("Idle")            # Animationen aus dem Rig bzw. per Retargeting
ch.flash()                      # Treffer-Blitz
var hand := ch.socket("Socket_HandR")   # später Waffe hier anhängen

# Spieler-Editor:
var a := CharacterGenerator.player_default("f")
for opt in CharacterGenerator.options("KD_Human", "HAIR", a.body): print(opt)
a.set_item("HAIR", "bun_01"); a.set_color("HAIR", Color(0.55, 0.22, 0.1))
ch.appearance = a               # baut automatisch neu (deferred)
save_data["char"] = a.to_dict() # laden: CharacterAppearance.from_dict(d)
```

**Archetypen:**
- Bewohner: `bauer, buergerin, haendler, aeltester, schmied`
- Militär: `stadtwache, soldat, ritter, elite_ritter, bogenschuetze, waldlaeufer, armbrustschuetze`
- Gesetzlose: `bandit, rebell`
- Monster: `skelett_krieger, skelett_waechter, kobold_spaeher, kobold_krieger, kobold_schamane`
- dazu `player_default("m"|"f")`

**Rüstungsstufen beim Militär:**
- Wache (Gambeson, Eisenhut)
- Soldat (Kette, Schultern paarweise)
- Ritter (Platte, geschlossener Helm)
- Elite (Topfhelm, Umhang in Wappenfarbe, ohne Abnutzung)

**Fraktionen:** `krone, nordbund, waldmark, suedwacht, rebellen`, als Wappenfarben `HERALD_A/B` plus `TRIM`.

**Banditen:**
- meist nur eine Schulterplatte
- rostiges Metall, Abnutzung 0,45–0,8
- manchmal ein erbeuteter Wappenrock in verblichenen fremden Farben

**Neuen Archetyp anlegen:** einen Eintrag in `ARCHETYPES` hinzufügen. Teile, die es im Rig noch nicht gibt, werden übersprungen, die Teile-Sets dürfen also nachwachsen.

**Performance:**
- Pro Figur: 1 Mesh, 1 Material.
- Gleiche Teil-Kombinationen teilen sich das gemergte Mesh (Cache 96).
- Gleiche Farben teilen sich das Material.
- Lineup mit 76 Figuren inkl. Schatten: 261–415 Draw-Calls (Software-Renderer im Test).

## Spielqualität: `blender/kd_char_human.py` (ab 21.12.)
Ersetzt die Klotz-Demo für `KD_Human` durch geformte Low-Poly-Figuren im Stil des Konzeptbilds:
- facettierte Achteck-Ringe entlang der Knochen
- Kopf mit Nase, Ohren, Kinn
- Kleidung als Hülle über dem Körper mit **derselben Gewichtsfunktion**, dadurch sticht beim Bewegen nichts durch

Bisher fertig: Grundkörper (m), 3 Gesichter, Kurzhaar (+ Helm-Variante), Vollbart, Ziegenbart, Hemd, Weste, Kettenhemd, Wappenrock mit Lilie, Gürtel, Hose, Plattenbeine, Stiefel, Schulterplatten, Armschienen, Panzerhandschuhe, Lederhandschuhe, offener Helm. Also **Bauer + Stadtwache komplett**.

```bash
blender -b --factory-startup --python blender/kd_char_human.py -- --save kd_human.blend
blender -b kd_human.blend --python blender/kd_char_export.py -- --out godot/characters/rigs --rig KD_Human
blender -b kd_human.blend --python blender/kd_char_preview.py -- --out vorschau.png --pose [--back]
```
- Neue Teile kommen als Funktion in `kd_char_human.py` dazu (Beispiele: `tabard`, `helm`, `arm_armor`). Werkzeuge dafür: `loft` (Ringe), `grow` (Hülle über dem Körper), `arc_band` (gebogene Platte), `slab` (Wappen/Schnallen), `box`, `tetra`.
- Noch offen: Körper w, restliche Teile laut Konzeptbild (Kapuze, Krone, Hut, Lederrüstung, Brustpanzer, schwere Rüstung, Umhang, Robe, Schürze), Skelett und Kobold im neuen Stil.
- Bis dahin bekommen andere Archetypen nur die vorhandenen Teile (der Generator überspringt fehlende).

---

## 5. Test- und Debug-Checkliste

**Blender (vor jedem Export)**
- [ ] Exporter läuft ohne `FEHLER` und mit 0 Warnungen durch (oder die Warnungen sind bewusst).
- [ ] Neues Teil: Name `SLOT__teil_nr`, Kind des Rigs, nur `PAL_*`-Materialien, Strg+A angewendet.
- [ ] In Pose-Mode Arme heben, Knie beugen, Kopf drehen: nichts bleibt hängen, nichts sticht durch.
- [ ] Teil über ein anderes ziehen (Helm über Haar, Platte über Hemd): Ausblendregel stimmt? Sonst `kd_hides` setzen.

**Godot**
- [ ] `test/character_lineup.tscn` starten (F6): alle 19 Archetypen sichtbar, keine rosa Materialien, keine fehlenden Gliedmaßen.
- [ ] `R` = neue Seeds, `D` = sichtbare Teile + Cache-Größe in die Ausgabe.
- [ ] Selbsttest: `godot --path . res://characters/test/character_lineup.tscn -- --selbsttest` → `SELBSTTEST OK`
  - gleicher Seed = gleiche Figur
  - Speichern/Laden ist verlustfrei
  - ≥ 15 von 20 Seeds unterscheiden sich
- [ ] Skinning: `-- --pose`. Alle Teile (Schultern, Handschuhe, Helme) müssen der Pose folgen.
- [ ] Bild speichern: `-- --shot=/tmp/a.png [--cam=x,y,z,zx,zy,zz]`
- [ ] Handy: Draw-Calls im Debugger → Monitor (`TOTAL_DRAW_CALLS_IN_FRAME`). Pro sichtbarer Figur ≈ 1 + Schatten.
- [ ] Nach neuem Export: Editor einmal fokussieren (Reimport), dann `CharacterCatalog.clear_cache()`, falls das Spiel läuft.

**Typische Fehler → Ursache**
| Symptom | Ursache |
|---|---|
| Teil schwebt in A-Pose, während die Figur sich bewegt | Teil hat kein Armature-Modifier oder keine Gewichte (der Exporter meldet das) |
| Gliedmaßen fehlen | Ausblendregel zu großzügig → `kd_hides` am Teil setzen |
| Haare stechen durch die Kappe | keine `HAIR__*_cap`-Variante modelliert |
| Alles grau | Katalog nicht gefunden (Pfad `res://characters/rigs/`) oder kein `PAL_`-Material |
| Figur zu groß/klein | Rig nicht im Ursprung oder Skalierung nicht angewendet |

---

## 6. Hinweise zum Konzeptbild

Das KI-Konzeptbild dient nur als Stil-Referenz. Soweit erkennbar enthält es diese Fehler, die **nicht** übernommen werden:
- **Bogen:**
  - Griff und Sehne sitzen falsch, die Sehne ist auf der falschen Seite.
  - Der Pfeil liegt nicht an der Sehne bzw. auf der falschen Bogenseite.
  - Richtig: Die Bogenhand hält den Griff in der Mitte, der Pfeil liegt auf der Seite der Bogenhand an, die Zughand zieht die Sehne bis zum Kinn.
- **„Blocken“:** Schild zusammen mit einer Spitzhacke ergibt keinen Sinn. Geblockt wird mit Schild + Einhandwaffe.
- **Schmied mit Hammer** und **gekreuzte Schwerter:** Waffen und Werkzeuge kommen erst später über die Sockel `Socket_HandR/HandL/Back/Hip`. Die Schwerter im Bild sind zudem uneinheitlich gezeichnet.

Weitere KI-Fehler (Hände, Riemen, die ins Nichts führen) bitte beim Modellieren gegen echte Referenzen prüfen.

---

## Stand der Prüfung
**Geprüft** (echtes Blender 5.3 bpy + Godot 4.5.1):
- Demo bauen und Export: 57 + 14 + 17 Teile, 0 Fehler.
- Die drei Fehlerfälle werden erkannt, und es wird nichts geschrieben.
- Godot-Import funktioniert, das Lineup mit 76 Figuren wird gerendert.
- Selbsttest OK, Pose-Test OK.

**Nicht geprüft:**
- echte Animationen per Retargeting (die Demo-Rigs haben keine Clips)
- Handy-Performance
- Blender 4.x (getestet wurde nur 5.3; der Vertex-Farben-Parameter ist versionsabhängig abgefangen)

Die Demo-Teile sind Blockouts (Platzhalter-Geometrie), die echten Modelle ersetzen sie unter gleichem Namen.
