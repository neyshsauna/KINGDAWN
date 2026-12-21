class_name CharacterCatalog
extends RefCounted
## Liest <Rig>.glb + <Rig>.catalog.json (vom Blender-Exporter) einmal ein und hält:
##  - die Teile-Liste je Slot (mit Körpertyp, Ausblendregeln, Tags, Stufe)
##  - die Mesh-Daten jedes Teils (Arrays + Skin) zum Zusammenfügen
## Alles wird je Rig nur einmal geladen und von allen Figuren geteilt.

const RIGS_DIR := "res://characters/rigs"
const SCHEMA := 1

static var _rigs := {}   # Rig-Name → CharacterCatalog

var rig_name: String
var scene: PackedScene
var items: Array = []          # Einträge aus der JSON-Datei
var by_slot := {}              # Slot → Array der Einträge
var parts := {}                # Knotenname → {"arrays": Array, "skin": Skin}
var sockets: PackedStringArray = []
var ok := false

## Katalog eines Rigs holen (lädt beim ersten Aufruf)
static func get_rig(rig: String) -> CharacterCatalog:
	if _rigs.has(rig): return _rigs[rig]
	var c := CharacterCatalog.new()
	c._load(rig)
	_rigs[rig] = c
	return c

## Für den Editor/Tests: Kataloge neu einlesen (nach einem neuen Export)
static func clear_cache() -> void:
	_rigs.clear()

func _load(rig: String) -> void:
	rig_name = rig
	var jp := "%s/%s.catalog.json" % [RIGS_DIR, rig]
	if not FileAccess.file_exists(jp):
		push_error("CharacterCatalog: %s fehlt (Blender-Export laufen lassen)" % jp); return
	var d = JSON.parse_string(FileAccess.get_file_as_string(jp))
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema", 0)) != SCHEMA:
		push_error("CharacterCatalog: %s hat ein falsches Format (Schema %s statt %d)" % [jp, d.get("schema") if d is Dictionary else "?", SCHEMA]); return
	scene = load("%s/%s" % [RIGS_DIR, d["glb"]])
	if scene == null:
		push_error("CharacterCatalog: %s/%s nicht importiert" % [RIGS_DIR, d["glb"]]); return
	items = d["items"]
	sockets = PackedStringArray(d.get("sockets", []))
	for e in items:
		if not by_slot.has(e["slot"]): by_slot[e["slot"]] = []
		by_slot[e["slot"]].append(e)
	# Mesh-Daten aus einer Vorlage lesen (einmal), danach Vorlage wieder frei
	var inst := scene.instantiate()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or m.mesh.get_surface_count() == 0: continue
		var arrs: Array = []
		for s in m.mesh.get_surface_count(): arrs.append(m.mesh.surface_get_arrays(s))
		parts[String(m.name)] = {"arrays": arrs, "skin": m.skin}
	inst.free()
	var missing := items.filter(func(e): return not parts.has(e["node"]))
	if not missing.is_empty():
		push_warning("CharacterCatalog: %d Teile aus der JSON fehlen in der .glb (z. B. %s) – neu exportieren?" % [missing.size(), missing[0]["node"]])
	ok = true

## Eintrag zu Slot/Teil/Körper finden: erst passend zum Körpertyp, dann neutral
func find(slot: String, item: String, body: String) -> Dictionary:
	var hit := {}
	for e in by_slot.get(slot, []):
		if e["item"] != item: continue
		if e["body"] == body: return e
		if e["body"] == "": hit = e
	return hit

func has(slot: String, item: String, body: String) -> bool:
	return not find(slot, item, body).is_empty()

## Alle Teile eines Slots, die zum Körpertyp passen (für Charakter-Editor und Generator)
func options(slot: String, body: String, tag := "") -> PackedStringArray:
	var out := PackedStringArray()
	for e in by_slot.get(slot, []):
		if (e["body"] == "" or e["body"] == body) and not out.has(e["item"]) and not String(e["item"]).ends_with("_cap"):
			if tag == "" or tag in e["tags"]: out.append(e["item"])
	return out
