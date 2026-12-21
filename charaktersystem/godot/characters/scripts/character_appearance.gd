@tool
class_name CharacterAppearance
extends Resource
## Aussehen einer Figur: welches Rig, welcher Körper, welches Teil in welchem Slot, welche Farben.
## Speicherbar als .tres (feste NPCs, Spieler-Vorlagen) oder als Dictionary im Spielstand (to_dict / from_dict).

const PALETTE: PackedStringArray = ["SKIN", "HAIR", "EYES", "CLOTH_A", "CLOTH_B", "LEATHER", "METAL", "METAL_DARK",
	"TRIM", "HERALD_A", "HERALD_B", "WOOD", "BONE", "ACCENT", "GLOW", "DARK"]

@export var rig: StringName = &"KD_Human"
## Körpertyp für Teile mit __m / __f im Namen (Monster: leer lassen)
@export var body: String = "m"   # "m", "f" oder "" (Monster)
## Slot → Teil, z. B. {"HAIR": "long_01", "TORSO": "chain_01"}. Fehlende BODY_*-Slots nimmt der Assembler als „base“.
@export var items: Dictionary = {}
## Paletten-Name → Farbe, z. B. {"SKIN": Color(...)}. Fehlende Plätze bekommen Standardfarben.
@export var colors: Dictionary = {}
@export_range(0.0, 1.0) var wear: float = 0.0
@export_range(0.8, 1.25) var height: float = 1.0
@export_range(0.8, 1.3) var build: float = 1.0
## Herkunft (nur Info/Debug): Archetyp und Seed des Generators
@export var archetype: StringName = &""
@export var gen_seed: int = 0

const DEFAULT_COLORS := {
	"SKIN": Color(0.85, 0.62, 0.48), "HAIR": Color(0.28, 0.17, 0.09), "EYES": Color(0.12, 0.1, 0.08),
	"CLOTH_A": Color(0.6, 0.5, 0.36), "CLOTH_B": Color(0.32, 0.36, 0.28), "LEATHER": Color(0.38, 0.23, 0.12),
	"METAL": Color(0.62, 0.64, 0.68), "METAL_DARK": Color(0.32, 0.33, 0.36), "TRIM": Color(0.78, 0.62, 0.22),
	"HERALD_A": Color(0.16, 0.26, 0.62), "HERALD_B": Color(0.9, 0.85, 0.65), "WOOD": Color(0.45, 0.3, 0.16),
	"BONE": Color(0.86, 0.83, 0.72), "ACCENT": Color(0.62, 0.12, 0.1), "GLOW": Color(0.45, 1.0, 0.55), "DARK": Color(0.07, 0.06, 0.06)}

## 16 Farben in Shader-Reihenfolge
func palette_array() -> PackedColorArray:
	var out := PackedColorArray()
	for k in PALETTE:
		out.append(colors.get(k, DEFAULT_COLORS[k]))
	return out

## Schlüssel für den Mesh-Cache: gleiche Teile = gleiches Mesh (Farben spielen keine Rolle)
func mesh_key() -> String:
	var ks := items.keys(); ks.sort()
	var parts := PackedStringArray([String(rig), body])
	for k in ks: parts.append("%s=%s" % [k, items[k]])
	return "|".join(parts)

## Schlüssel für den Material-Cache: gleiche Farben + Abnutzung = gleiches Material (spart Materialwechsel)
func material_key() -> String:
	var s := PackedStringArray()
	for c in palette_array(): s.append(c.to_html(false))
	return ",".join(s) + "|w%.2f" % wear

func set_item(slot: String, item: String) -> void:
	if item == "": items.erase(slot)
	else: items[slot] = item
	emit_changed()

func set_color(key: String, c: Color) -> void:
	colors[key] = c
	emit_changed()

func to_dict() -> Dictionary:
	var cs := {}
	for k in colors: cs[k] = (colors[k] as Color).to_html(false)
	return {"rig": String(rig), "body": body, "items": items.duplicate(), "colors": cs, "wear": wear,
		"height": height, "build": build, "archetype": String(archetype), "seed": gen_seed}

static func from_dict(d: Dictionary) -> CharacterAppearance:
	var a := CharacterAppearance.new()
	a.rig = StringName(d.get("rig", "KD_Human")); a.body = String(d.get("body", "m"))
	a.items = (d.get("items", {}) as Dictionary).duplicate()
	for k in d.get("colors", {}): a.colors[k] = Color.html(String(d["colors"][k]))
	a.wear = float(d.get("wear", 0.0)); a.height = float(d.get("height", 1.0)); a.build = float(d.get("build", 1.0))
	a.archetype = StringName(d.get("archetype", "")); a.gen_seed = int(d.get("seed", 0))
	return a
