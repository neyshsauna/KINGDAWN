class_name Character
extends Node3D
## Figuren-Baukasten: Outfit (Körper) + Kopf vom Grundkörper + Frisur + Augenbrauen auf EINEM Skelett,
## dazu die Animationen der Universal Animation Library (gleiches 65-Knochen-Skelett).
##   var c := Character.make({"male": true, "outfit": "Peasant", "hair": "SimpleParted", "skin": "Light"})

const DIR := "res://assets/characters/"
const HEAD_W := 0.5   # Mindestanteil Kopf/Hals-Gewicht, damit ein Dreieck des Grundkörpers zum Kopf zählt
## Haarfarben (die Haartextur ist grau und wird eingefärbt)
const HAIR_COL := {"schwarz": Color(0.09, 0.07, 0.06), "braun": Color(0.32, 0.19, 0.10), "dunkelbraun": Color(0.18, 0.11, 0.07),
	"blond": Color(0.85, 0.66, 0.38), "rot": Color(0.62, 0.22, 0.09), "grau": Color(0.62, 0.62, 0.6)}

var skel: Skeleton3D
var anim: AnimationPlayer
var cur := ""

static var _lib_cache: Array = []
const LOOP := ["Sword_Block", "Zombie_Idle", "Walk", "Walk_Formal", "Walk_Carry", "Sprint", "Jump", "Dance", "Driving", "TreeChopping", "Farm_Harvest",
	"Farm_Watering", "Fixing_Kneeling", "Zombie_Scratch", "Sitting_Talking", "Spell_Simple_Idle"]
static var _head_cache := {}

static var use_pk := true   # Comic-Figuren aus dem Web-Spiel (pk_char.gd); false = alter Baukasten
static func make(o: Dictionary) -> Character:
	var c: Character = PkChar.new() if use_pk else Character.new(); c.build(o); return c

const Gear := preload("res://scripts/gear.gd")
## Alte Rüstungs-Namen (armor.gd) → Ausrüstungs-IDs
const LEGACY_ARMOR := {"helm_kettle": "eisenhut", "helm_nasal": "nasalhelm", "helm_great": "topfhelm", "crown": "krone",
	"breastplate": "brustpanzer", "pauldrons": "schulterplatten", "tabard": "wappenrock", "apron": "schuerze",
	"belt": "guertel", "scarf": "gesichtstuch", "cape": "umhang_einfach"}
const SHORT_HAIR := ["Buzzed", "BuzzedFemale"]

var opts: Dictionary
var male := true
var gname := "Male"
var equipment := {}            # Slot → Ausrüstungs-ID (genau ein Teil pro Slot)
var _gear_nodes: Array = []    # alles, was refresh() neu aufbaut
var _layered: Array = []       # [MeshInstance3D, Schicht, Original-Mesh, Skin] → für das Verdecken
var _hair_nodes: Array = []    # [MeshInstance3D, Frisur-Name]

func build(o: Dictionary) -> void:
	opts = o
	male = o.get("male", true)
	gname = "Male" if male else "Female"
	hair_col = HAIR_COL.get(o.get("hair_color", "braun"), HAIR_COL["braun"])
	# 1) Skelett aus einer Outfit-Szene; deren Meshes werden entfernt – Kleidung kommt aus dem Ausrüstungssystem
	var body: Node3D = (load(DIR + "%s_Peasant.gltf" % gname) as PackedScene).instantiate()
	add_child(body)
	skel = body.find_child("Skeleton3D", true, false)
	for mi in skel.find_children("*", "MeshInstance3D", true, false): mi.free()
	_add_cape_bone()
	# 2) Kopf, Augen, Augenbrauen vom Grundkörper (Schicht 0, kann von Helmen verdeckt werden)
	var base: Node3D = (load(DIR + "Superhero_%s_FullBody.gltf" % gname) as PackedScene).instantiate()
	var skin_tex: Texture2D = load(DIR + ("T_Superhero_Male_Ligh.png" if male else "T_Superhero_Female_Light_BaseColor.png")) if o.get("skin", "Light") == "Light" else null
	for mi in base.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var mesh: Mesh = m.mesh
		if m.name.to_lower().begins_with("superhero"):
			mesh = _head_mesh(m.mesh, m.skin, gname)
			if skin_tex:
				var mat := (m.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
				mat.albedo_texture = skin_tex; mesh.surface_set_material(0, mat)
		var n := _attach(m, mesh)
		_head_layer.append([n, 0, mesh, m.skin])
	base.queue_free()
	# 3) Frisur + Bart
	var hair: String = o.get("hair", "SimpleParted")
	if hair != "":
		for n in _attach_file("Hair_" + hair): _hair_nodes.append([n, hair])
	if o.get("beard", false):
		for n in _attach_file("Hair_Beard"): _hair_nodes.append([n, "Beard"])
	# 4) Ausrüstung: neue Form "gear": [...]; ältere Aufrufe ("outfit", "armor", "mix") werden übersetzt
	var list: Array = []
	if o.has("gear"): list = o["gear"].duplicate()
	else:
		list = Gear.OUTFIT_SETS.get(o.get("outfit", "Peasant"), Gear.OUTFIT_SETS["Peasant"]).duplicate()
		for slot in o.get("mix", {}):
			list.append(Gear.OUTFIT_SETS[o["mix"][slot]].filter(func(id): return Gear.ITEMS[id]["file"] is String and (Gear.ITEMS[id]["file"] as String).ends_with(slot)).front())
		for h in o.get("hide", []):
			list = list.filter(func(id): return not (Gear.ITEMS[id].get("file", "") is String and (Gear.ITEMS[id].get("file", "") as String).contains(h)) and not (h == "Acc" and Gear.ITEMS[id]["slot"] == "shoulders"))
		for k in o.get("armor", []): list.append(LEGACY_ARMOR.get(k, k))
	for id in list:
		if Gear.ITEMS.has(id): equipment[Gear.ITEMS[id]["slot"]] = id
	refresh()
	# 5) Animationen
	anim = AnimationPlayer.new(); body.add_child(anim)
	anim.root_node = anim.get_path_to(body)
	for lib in _libs(): anim.add_animation_library(lib[0], lib[1])
	play("Idle")

var _head_layer: Array = []

## Teil anlegen: ersetzt, was im selben Slot liegt
func equip(id: String) -> void:
	if not Gear.ITEMS.has(id): return
	equipment[Gear.ITEMS[id]["slot"]] = id
	refresh()

func unequip(slot: String) -> void:
	equipment.erase(slot)
	refresh()

## Ausrüstung neu aufbauen: Teile nach Schicht anlegen, dann verdeckte Flächen tieferer Schichten ausblenden
func refresh() -> void:
	for n in _gear_nodes:   # sofort entfernen (nicht verzögert), sonst liegen alte und neue Teile kurz übereinander
		if is_instance_valid(n):
			n.get_parent().remove_child(n); n.free()
	_gear_nodes.clear(); _layered.clear()
	var items: Array = equipment.values()
	items.sort_custom(func(x, y): return int(Gear.ITEMS[x]["layer"]) < int(Gear.ITEMS[y]["layer"]))
	for id in items:
		var it: Dictionary = Gear.ITEMS[id]
		var made: Array = []
		match it["kind"]:
			"part": made = _attach_file(Gear.file_for(it, gname))
			"glb": made = attach_gear(Gear.file_for(it, gname), _gear_mat(String(it.get("mat", "wool")), opts))
			"proc": made = _add_armor(it["build"], opts, male)
		var cond: int = int(opts.get("zustand", it.get("tier", 1)))
		for n in made:
			n.set_meta("zustand", cond)
			_gear_nodes.append(n)
			if n is MeshInstance3D and (n as MeshInstance3D).skin != null:
				_layered.append([n, int(it["layer"]), (n as MeshInstance3D).mesh, (n as MeshInstance3D).skin])
	if _cape_mod: _cape_profile()
	# Verdecken: jede Schicht verliert die Flächen, die eine höhere Schicht vollständig bedeckt
	for rec in _layered + _head_layer:
		var regions := []
		for id in items:
			var it: Dictionary = Gear.ITEMS[id]
			if int(it["layer"]) > int(rec[1]):
				for r in it.get("covers", []):
					if not regions.has(r): regions.append(r)
		(rec[0] as MeshInstance3D).mesh = Gear.filtered(rec[2], rec[3], regions)
	# Haar-Regel des Kopfteils
	var rule := "keep"
	if equipment.has("head"): rule = Gear.ITEMS[equipment["head"]].get("hair", "keep")
	for h in _hair_nodes:
		var show: bool = rule == "keep" or (rule == "short" and (SHORT_HAIR.has(h[1]) or h[1] == "Beard")) or (rule == "hide" and h[1] == "Beard")
		(h[0] as Node3D).visible = show
	_recolor(opts.get("colors", {}))

static var _gmats := {}
## Material für Blender-Teile: Platte, Kette, Gold oder Wollstoff (Umhang in Stofffarbe)
func _gear_mat(k: String, opts: Dictionary) -> Material:
	if k == "metal" or k == "mail" or k == "gold":
		var key := k + String(opts.get("plate", Color(0.8, 0.81, 0.84)).to_html())
		if _gmats.has(key): return _gmats[key]
		# Platte/Kette ohne UV: Welt-Projektion mit Metall-Detailnormalen (Dellen, Kratzer)
		var m := StandardMaterial3D.new()
		m.albedo_color = {"metal": opts.get("plate", Color(0.62, 0.61, 0.6)), "mail": Color(0.42, 0.42, 0.42), "gold": Color(0.9, 0.7, 0.3)}[k]
		m.metallic = 0.72 if k != "mail" else 0.6; m.roughness = 0.42 if k == "metal" else (0.58 if k == "mail" else 0.3)
		m.normal_enabled = true; m.normal_texture = load("res://assets/materials/D_Metall_Normal.png"); m.normal_scale = 0.18 if k != "mail" else 0.9
		m.uv1_triplanar = true; m.uv1_world_triplanar = false; m.uv1_scale = Vector3(2.5, 2.5, 2.5) if k != "mail" else Vector3(22, 22, 22)
		m.rim_enabled = true; m.rim = 0.15
		_gmats[key] = m; return m
	if k == "fur": return Armor.fur(opts.get("fur", Color(0.95, 0.93, 0.88)))
	if k == "trim": return Armor.cloth(opts.get("trim", Color(0.95, 0.75, 0.28)))
	return Armor.wool(opts.get("cloth", Color(0.5, 0.12, 0.1)))

## Ausrüstungsteil aus einer Blender-Datei (gleiches Skelett, eigener Skin) anlegen
func attach_gear(path: String, mat: Material = null) -> Array:
	var s: Node3D = (load(path) as PackedScene).instantiate()
	var made := []
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		var m := MeshInstance3D.new(); m.mesh = (mi as MeshInstance3D).mesh; m.skin = (mi as MeshInstance3D).skin; m.name = mi.name
		skel.add_child(m); m.skeleton = m.get_path_to(skel)
		if mat: m.material_override = mat
		if path.contains("/Cape_"):
			var rw := _cape_reweight(m.mesh, m.skin); m.mesh = rw[0]; m.skin = rw[1]
			_cape_on(); m.set_meta("cape", true)
		made.append(m)
	s.queue_free()
	return made

func _attach_file(n: String) -> Array:
	var s: Node3D = (load(DIR + n + ".gltf") as PackedScene).instantiate()
	var made := []
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		made.append(_attach(mi as MeshInstance3D, (mi as MeshInstance3D).mesh))
	s.queue_free()
	return made

var hair_col := Color(0.32, 0.19, 0.10)
const PART_FILE := {"Male_Ranger_Feet": "Male_Ranger_Feet_Boots", "Male_Ranger_Acc": "Male_Ranger_Acc_Pauldron", "Female_Ranger_Acc": "Female_Ranger_Acc_Pauldrons"}
const OutfitShader := preload("res://shaders/outfit.gdshader")
const Armor := preload("res://scripts/armor.gd")
static var _recolor_cache := {}

const MASKS := {"MI_Peasant": "Peasant", "MI_Ranger": "Ranger"}
## Zustand je Fortschrittsstufe (siehe fortschritt-design.md): Schmutz, Abnutzung, Ausbleichen, Politur, Farbsättigung
const ZUSTAND := [
	{"dirt": 1.0, "wear": 0.95, "grime": 0.75, "polish": -0.9, "richness": 0.0},   # 0 Gestrandet: verdreckt, ausgeblichen, Rost
	{"dirt": 0.8, "wear": 0.7, "grime": 0.35, "polish": -0.35, "richness": 0.0},   # 1 Siedler: abgetragen
	{"dirt": 0.55, "wear": 0.5, "grime": 0.12, "polish": 0.0, "richness": 0.1},    # 2 Dorf: gebraucht, gepflegt
	{"dirt": 0.35, "wear": 0.35, "grime": 0.0, "polish": 0.4, "richness": 0.35},   # 3 Herrschaft: sauber, kräftig
	{"dirt": 0.12, "wear": 0.15, "grime": 0.0, "polish": 0.9, "richness": 0.8},    # 4 Königreich: makellos, satt, poliert
]
static var _mask_stats := {}
static var _details := {}

## Material je Outfit-Teil: Masken-Shader (Stoff/Leder/Metall getrennt) + Farben der Rolle.
## colors: {"stoff1", "stoff2", "leder", "metall"} – ältere Schlüssel a/b/c/leather werden übersetzt.
func _recolor(cols: Dictionary) -> void:
	if _mask_stats.is_empty():
		_mask_stats = JSON.parse_string(FileAccess.get_file_as_string("res://assets/materials/mask_stats.json"))
		for k in ["D_Stoff_Normal", "D_Leder_Normal", "D_Metall_Normal", "D_Metall_Rauheit"]:
			_details[k] = load("res://assets/materials/%s.png" % k)
	for mi in skel.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null: continue
			var outfit := ""
			for pre in MASKS:
				if mat.resource_name.begins_with(pre): outfit = MASKS[pre]
			if outfit == "": continue
			var c := _map_colors(cols, outfit)
			var z: int = int(m.get_meta("zustand", 1))
			var key := outfit + str(c) + str(z)
			if not _recolor_cache.has(key):    # gleiche Kombination → gleiches Material (spart Zeichenaufrufe)
				var sm := ShaderMaterial.new(); sm.shader = OutfitShader
				sm.set_shader_parameter("albedo_tex", mat.albedo_texture)
				sm.set_shader_parameter("normal_tex", mat.normal_texture)
				sm.set_shader_parameter("orm_tex", mat.roughness_texture if mat.roughness_texture else mat.metallic_texture)
				sm.set_shader_parameter("mask_tex", load("res://assets/materials/M_%s_Mask.png" % outfit))
				sm.set_shader_parameter("d_stoff", _details["D_Stoff_Normal"])
				sm.set_shader_parameter("d_leder", _details["D_Leder_Normal"])
				sm.set_shader_parameter("d_metall", _details["D_Metall_Normal"])
				sm.set_shader_parameter("d_metall_rau", _details["D_Metall_Rauheit"])
				var st: Dictionary = _mask_stats[outfit]
				sm.set_shader_parameter("ref_lum", Vector4(st["stoff1"], st["stoff2"], st["leder"], st["metall"]))
				for k in c: sm.set_shader_parameter(k, c[k])
				var Z: Dictionary = ZUSTAND[clampi(z, 0, 4)]
				for k in Z: sm.set_shader_parameter(k, Z[k])
				_recolor_cache[key] = sm
			m.set_surface_override_material(i, _recolor_cache[key])

static func _map_colors(cols: Dictionary, outfit: String) -> Dictionary:
	var c := {}
	for k in ["stoff1", "stoff2", "leder", "metall"]:
		if cols.has(k): c[k] = cols[k]
	if outfit == "Peasant":
		if cols.has("b") and not c.has("stoff1"): c["stoff1"] = cols["b"]
		if cols.has("c") and not c.has("stoff2"): c["stoff2"] = cols["c"]
	else:
		if cols.has("a") and not c.has("stoff1"): c["stoff1"] = cols["a"]
		if cols.has("a") and not c.has("stoff2"):
			var d: Color = (cols["a"] as Color).darkened(0.45); d.a = (cols["a"] as Color).a; c["stoff2"] = d
	if cols.has("leather") and not c.has("leder"):
		var l: Color = cols["leather"]; c["leder"] = Color(l.r * 0.45, l.g * 0.45, l.b * 0.45, l.a)
	return c

var _skin_cache: Skin
func _bind_skin() -> Skin:
	if _skin_cache: return _skin_cache
	_skin_cache = Skin.new()
	for i in skel.get_bone_count():
		_skin_cache.add_named_bind(skel.get_bone_name(i), skel.get_bone_global_rest(i).affine_inverse())
	return _skin_cache

## Rüstungsteil bauen und an seinen Knochen hängen (Teile sind in Ruhepose-Koordinaten gebaut)
func _add_armor(kind: String, o: Dictionary, is_male: bool) -> Array:
	var made := []
	var sx := Transform3D()
	if not is_male: sx = Transform3D(Basis.from_scale(Vector3(0.93, 0.97, 0.93)), Vector3.ZERO)
	var to_root := _to_root()
	var bones := {}
	for i in skel.get_bone_count(): bones[skel.get_bone_name(i)] = i
	var oo := o.duplicate(); oo["_bones"] = bones; oo["_to_skel"] = to_root.affine_inverse() * sx
	if kind == "cape": _cape_on()
	for piece in Armor.build(kind, oo):
		if piece[0] == "*skin":   # gewichtetes Tuch: direkt am Skelett mit eigenem Skin
			var sm := MeshInstance3D.new(); sm.mesh = piece[1]; sm.skin = _bind_skin()
			if kind == "cape": sm.set_meta("cape", true)
			skel.add_child(sm); sm.skeleton = sm.get_path_to(skel)
			made.append(sm)
			continue
		var bi := skel.find_bone(piece[0])
		if bi < 0: continue
		var ba := BoneAttachment3D.new(); ba.bone_name = piece[0]
		skel.add_child(ba)
		var mi := MeshInstance3D.new(); mi.mesh = piece[1]
		mi.transform = (to_root * skel.get_bone_global_rest(bi)).affine_inverse() * sx
		ba.add_child(mi)
		made.append(ba)
	return made

func _to_root() -> Transform3D:
	var t := Transform3D()
	var c: Node = skel
	while c != null and c != self:
		if c is Node3D: t = (c as Node3D).transform * t
		c = c.get_parent()
	return t

# --- Umhang-Knochen --------------------------------------------------------------
# Umhänge hängen unten an einem eigenen Knochen hinter den Schulterblättern. CapeMod dreht ihn jedes Bild
# nach hinten, sobald Knie oder Fuß sonst durchs Tuch stoßen würden, und lässt ihn beim Laufen leicht wehen.
const CapeMod := preload("res://scripts/cape_mod.gd")
var _cape_mod: Node

func _add_cape_bone() -> void:
	if skel.find_bone("cape") >= 0: return
	var sp := skel.find_bone("spine_03")
	if sp < 0: return
	var tr := _to_root()
	var at := tr.affine_inverse() * Vector3(0, 1.45, -0.17)      # hinter den Schulterblättern (Figurkoordinaten)
	var i := skel.get_bone_count()
	skel.add_bone("cape"); skel.set_bone_parent(i, sp)
	# Ruhelage: Achsen wie das Skelett selbst, nur verschoben → global_rest = (I, at)
	skel.set_bone_rest(i, skel.get_bone_global_rest(sp).affine_inverse() * Transform3D(Basis(), at))
	skel.reset_bone_pose(i)
	_skin_cache = null

func _cape_on() -> void:
	if _cape_mod or skel.find_bone("cape") < 0: return
	_cape_mod = CapeMod.new(); _cape_mod.to_root = _to_root()
	skel.add_child(_cape_mod)

## Abstand des Tuchs zum Körper je Höhe und Seite (für CapeMod): Winkel, unter dem das Tuch in Ruhe hängt.
## Liegt ein Gewand (Robe) darunter, muss der Umhang dessen Saum ebenfalls freihalten.
func _cape_profile() -> void:
	var ib := _to_root().basis.inverse()
	var down := (ib * Vector3.DOWN).normalized(); var back := (ib * Vector3.FORWARD).normalized(); var left := (ib * Vector3.RIGHT).normalized()
	var piv: Vector3 = skel.get_bone_global_rest(skel.find_bone("cape")).origin
	var cape := [[], []]; var robe := []
	for i in 12:
		cape[0].append(9.0); cape[1].append(9.0); robe.append(-9.0)
	for n in _gear_nodes:
		if not (n is MeshInstance3D): continue
		var is_cape: bool = n.has_meta("cape")
		var is_robe: bool = (n as MeshInstance3D).name.contains("Robe") and not is_cape
		if not is_cape and not is_robe: continue
		var mesh: Mesh = (n as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			for v: Vector3 in mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
				var r := v - piv
				var ry := r.dot(down); var x := r.dot(left)
				var bin := int(ry / 0.1)
				if bin < 2 or bin >= 12 or absf(x) > 0.24: continue
				var b := r.dot(back)
				if is_cape:
					if absf(x) < 0.03: continue
					var sd := 0 if x > 0.0 else 1
					cape[sd][bin] = minf(cape[sd][bin], b)
				else:
					robe[bin] = maxf(robe[bin], b)
	var prof := [[], []]; var extra := 0.0
	for sd in 2:
		for i in 12:
			var ry := (i + 0.5) * 0.1
			var b: float = cape[sd][i] if cape[sd][i] < 8.0 else 0.17 + ry * 0.18
			prof[sd].append(atan2(b, ry))
			if robe[i] > -8.0: extra = maxf(extra, atan2(robe[i] + 0.03, ry) - prof[sd][i])
	_cape_mod.profile = prof; _cape_mod.min_ang = extra

## Gewichte eines Blender-Umhangs umbauen: unten statt an den Oberschenkeln am Umhang-Knochen
static var _cape_rw := {}
func _cape_reweight(mesh: Mesh, skin: Skin) -> Array:
	if _cape_rw.has(mesh): return _cape_rw[mesh]
	var nskin := skin.duplicate() as Skin
	var ci := nskin.get_bind_count()
	var cb := skel.find_bone("cape")
	nskin.add_named_bind("cape", skel.get_bone_global_rest(cb).affine_inverse())
	var tr := _to_root()
	var names := []
	for b in skin.get_bind_count(): names.append(String(skin.get_bind_name(b)))
	var out := ArrayMesh.new()
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var n := bo.size() / vs.size()
		for v in vs.size():
			var y := (tr * vs[v]).y
			var c := clampf((1.32 - y) / 0.42, 0.0, 1.0); c = c * c * (3.0 - 2.0 * c)
			var pairs := []
			var keep := 0.0
			for k in n:
				var w := we[v * n + k]; var b := bo[v * n + k]
				if w <= 0.0 or b >= names.size() or String(names[b]).begins_with("thigh") or String(names[b]).begins_with("calf"): continue
				pairs.append([b, w]); keep += w
			if keep <= 0.0: pairs = [[names.find("spine_03"), 1.0]]; keep = 1.0
			for e in pairs: e[1] = e[1] / keep * (1.0 - c)
			pairs.append([ci, c])
			pairs.sort_custom(func(a, b): return a[1] > b[1])
			var tot := 0.0
			for k in n: tot += float(pairs[k][1]) if k < pairs.size() else 0.0
			for k in n:
				if k < pairs.size():
					bo[v * n + k] = int(pairs[k][0]); we[v * n + k] = float(pairs[k][1]) / maxf(tot, 0.0001)
				else:
					bo[v * n + k] = 0; we[v * n + k] = 0.0
		arr[Mesh.ARRAY_BONES] = bo; arr[Mesh.ARRAY_WEIGHTS] = we
		var fl := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if n == 8 else 0
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fl)
		out.surface_set_material(si, mesh.surface_get_material(si))
	_cape_rw[mesh] = [out, nskin]
	return _cape_rw[mesh]

## Mesh mit eigenem Skin an unser Skelett hängen (gleiche Knochen → Skin passt)
func _attach(src: MeshInstance3D, mesh: Mesh) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = mesh; m.skin = src.skin; m.name = src.name
	skel.add_child(m); m.skeleton = m.get_path_to(skel)
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i) as StandardMaterial3D
		if mat == null: continue
		if mat.resource_name.contains("Hair"):        # Haare, Bart, Augenbrauen einfärben
			var h := mat.duplicate() as StandardMaterial3D; h.albedo_color = hair_col; h.roughness = 0.7
			m.set_surface_override_material(i, h)
		elif mat.resource_name.contains("Eye"):       # Augen nicht spiegeln/leuchten lassen
			var e := mat.duplicate() as StandardMaterial3D; e.roughness = 0.45; e.metallic_specular = 0.25
			m.set_surface_override_material(i, e)
	return m

## Nur Kopf + Hals aus dem Grundkörper – ausgewählt nach KNOCHEN-Gewichten (nicht nach Höhe):
## ein Dreieck bleibt, wenn alle drei Ecken überwiegend an Kopf/Hals hängen. So kommen keine
## Schulter- oder Nackenteile mit, die sonst durch die Kleidung stechen.
static func _head_mesh(src: Mesh, skin: Skin, key: String) -> ArrayMesh:
	if _head_cache.has(key): return _head_cache[key]
	var a: Array = src.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var wts: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / v.size()
	var headish := {}
	for i in skin.get_bind_count():
		var n := String(skin.get_bind_name(i))
		if n == "Head" or n == "neck_01": headish[i] = true
	var hw := PackedFloat32Array(); hw.resize(v.size())
	for vi in v.size():
		var s := 0.0
		for k in per:
			if headish.has(bones[vi * per + k]): s += wts[vi * per + k]
		hw[vi] = s
	# Zusätzlich: oberer Brustbereich (füllt Hemd-Ausschnitte). Diese Haut wird 1,8 cm nach innen
	# versetzt, damit sie unter jedem Kleidungsstück bleibt und nie durch den Stoff sticht.
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for vi in v.size():
		var p := v[vi]
		var front_v := p.z > 0.0 and absf(p.x) < 0.10 and p.y > 1.405      # Ausschnitt vorn
		var collar := absf(p.x) < 0.115 and p.y > 1.43                    # Kragenring rundum
		if hw[vi] <= HEAD_W and (front_v or collar):
			hw[vi] = 1.0
			v[vi] = p - nrm[vi] * 0.026
		elif hw[vi] > HEAD_W and hw[vi] < 0.9:   # Übergangszone am Halsansatz ebenfalls leicht nach innen
			v[vi] = p - nrm[vi] * 0.006
	a[Mesh.ARRAY_VERTEX] = v
	var keep := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		if hw[idx[t]] > HEAD_W and hw[idx[t + 1]] > HEAD_W and hw[idx[t + 2]] > HEAD_W:
			keep.append(idx[t]); keep.append(idx[t + 1]); keep.append(idx[t + 2])
	a[Mesh.ARRAY_INDEX] = keep
	var flags: int = src.surface_get_format(0) & ~Mesh.ARRAY_FORMAT_INDEX  # Format (inkl. 8 Gewichte) übernehmen
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags | Mesh.ARRAY_FORMAT_INDEX)
	out.surface_set_material(0, src.surface_get_material(0))
	_head_cache[key] = out
	return out

## UAL1 + UAL2 einmal laden (Bibliotheken „ual1“/„ual2“), Spuren auf unseren Pfad umgebogen
static func _libs() -> Array:
	if not _lib_cache.is_empty(): return _lib_cache
	for f in ["UAL1_Standard", "UAL2_Standard"]:
		var sc: Node = (load("res://assets/anim/%s.glb" % f) as PackedScene).instantiate()
		var ap: AnimationPlayer = sc.find_child("AnimationPlayer", true, false)
		var sk: Skeleton3D = sc.find_child("Skeleton3D", true, false)
		var src_path := String(ap.get_node(ap.root_node).get_path_to(sk))
		var lib := AnimationLibrary.new()
		for n in ap.get_animation_list():
			var an: Animation = ap.get_animation(n).duplicate(true)
			for t in an.get_track_count():
				var p := String(an.track_get_path(t))
				# Pfad „<irgendwas>/Skeleton3D:knochen“ → „Armature/Skeleton3D:knochen“
				var bone := p.get_slice(":", 1)
				if p.begins_with(src_path + ":") or p.contains("Skeleton3D:"):
					an.track_set_path(t, NodePath("Armature/Skeleton3D:" + bone))
			if LOOP.has(n) or n.begins_with("Idle") or n.ends_with("_Idle") or n.ends_with("_Fwd"):
				an.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation(n, an)
		_lib_cache.append([f.substr(0, 4).to_lower(), lib])
		sc.queue_free()
	return _lib_cache

## Animation abspielen, sucht in beiden Bibliotheken; weiche Übergänge
func play(n: String, blend := 0.2, speed := 1.0) -> void:
	for lib in ["ual1", "ual2"]:
		var full: String = lib + "/" + n
		if anim.has_animation(full):
			if cur != full: anim.play(full, blend, speed); cur = full
			else: anim.speed_scale = speed
			return

func anim_names() -> PackedStringArray:
	return anim.get_animation_list()
