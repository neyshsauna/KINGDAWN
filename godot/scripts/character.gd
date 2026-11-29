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
const LOOP := ["Walk", "Walk_Formal", "Walk_Carry", "Sprint", "Jump", "Dance", "Driving", "TreeChopping", "Farm_Harvest",
	"Farm_Watering", "Fixing_Kneeling", "Zombie_Scratch", "Sitting_Talking", "Spell_Simple_Idle"]
static var _head_cache := {}

static func make(o: Dictionary) -> Character:
	var c := Character.new(); c.build(o); return c

func build(o: Dictionary) -> void:
	var male: bool = o.get("male", true)
	var g := "Male" if male else "Female"
	hair_col = HAIR_COL.get(o.get("hair_color", "braun"), HAIR_COL["braun"])
	# 1) Outfit-Szene ist die Basis (enthält Armature/Skeleton3D)
	var body: Node3D = (load(DIR + "%s_%s.gltf" % [g, o.get("outfit", "Peasant")]) as PackedScene).instantiate()
	add_child(body)
	skel = body.find_child("Skeleton3D", true, false)
	# 1b) Teile tauschen/ausblenden: "mix": {"Feet": "Ranger"}, "hide": ["Hood", "Pauldron"]
	var mix: Dictionary = o.get("mix", {})
	var hide: Array = o.get("hide", [])
	for mi in skel.find_children("*", "MeshInstance3D", true, false):
		var nm := String(mi.name)
		for slot in mix:
			if nm.contains("_" + slot): mi.visible = false
		for h in hide:
			if nm.contains(h): mi.visible = false
	for slot in mix:
		var f: String = "%s_%s_%s" % [g, mix[slot], slot]
		_attach_file(PART_FILE.get(f, f))
	# 2) Kopf, Augen, Augenbrauen vom Grundkörper
	var base: Node3D = (load(DIR + "Superhero_%s_FullBody.gltf" % g) as PackedScene).instantiate()
	var skin_tex: Texture2D = load(DIR + ("T_Superhero_Male_Ligh.png" if male else "T_Superhero_Female_Light_BaseColor.png")) if o.get("skin", "Light") == "Light" else null
	for mi in base.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var mesh: Mesh = m.mesh
		if m.name.to_lower().begins_with("superhero"):
			mesh = _head_mesh(m.mesh, m.skin, g)
			if skin_tex:
				var mat := (m.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
				mat.albedo_texture = skin_tex; mesh.surface_set_material(0, mat)
		_attach(m, mesh)
	base.queue_free()
	# 3) Frisur (an den Kopfknochen gebunden)
	var hair: String = o.get("hair", "SimpleParted")
	if hair != "":
		_attach_file("Hair_" + hair)
	if o.get("beard", false): _attach_file("Hair_Beard")
	# 3b) Umfärben (Stoffbereiche) und Rüstungsteile
	if o.has("colors"): _recolor(o["colors"])
	for kind in o.get("armor", []):
		_add_armor(kind, o, male)
	# 4) Animationen
	anim = AnimationPlayer.new(); body.add_child(anim)
	anim.root_node = anim.get_path_to(body)
	for lib in _libs(): anim.add_animation_library(lib[0], lib[1])
	play("Idle")

## Ausrüstungsteil aus einer Blender-Datei (gleiches Skelett, eigener Skin) anlegen
func attach_gear(path: String, mat: Material = null) -> Array:
	var s: Node3D = (load(path) as PackedScene).instantiate()
	var made := []
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		var m := MeshInstance3D.new(); m.mesh = (mi as MeshInstance3D).mesh; m.skin = (mi as MeshInstance3D).skin; m.name = mi.name
		skel.add_child(m); m.skeleton = m.get_path_to(skel)
		if mat: m.material_override = mat
		made.append(m)
	s.queue_free()
	return made

func _attach_file(n: String) -> void:
	var s: Node3D = (load(DIR + n + ".gltf") as PackedScene).instantiate()
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		_attach(mi as MeshInstance3D, (mi as MeshInstance3D).mesh)
	s.queue_free()

var hair_col := Color(0.32, 0.19, 0.10)
const PART_FILE := {"Male_Ranger_Feet": "Male_Ranger_Feet_Boots", "Male_Ranger_Acc": "Male_Ranger_Acc_Pauldron", "Female_Ranger_Acc": "Female_Ranger_Acc_Pauldrons"}
const OutfitShader := preload("res://shaders/outfit.gdshader")
const Armor := preload("res://scripts/armor.gd")
static var _recolor_cache := {}

## Stoff umfärben: colors = {"a": Color, "b": Color, "c": Color, "leather": Color}
func _recolor(cols: Dictionary) -> void:
	for mi in skel.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null or not (mat.resource_name.begins_with("MI_Peasant") or mat.resource_name.begins_with("MI_Ranger")): continue
			var key := mat.resource_name + str(cols)
			if not _recolor_cache.has(key):    # gleiche Farbkombination → gleiches Material (spart Zeichenaufrufe)
				var sm := ShaderMaterial.new(); sm.shader = OutfitShader
				sm.set_shader_parameter("albedo_tex", mat.albedo_texture)
				sm.set_shader_parameter("normal_tex", mat.normal_texture)
				sm.set_shader_parameter("orm_tex", mat.roughness_texture if mat.roughness_texture else mat.metallic_texture)
				for k in ["a", "b", "c"]:
					if cols.has(k): sm.set_shader_parameter("col_" + k, cols[k])
				if cols.has("leather"): sm.set_shader_parameter("leather_tint", cols["leather"])
				_recolor_cache[key] = sm
			m.set_surface_override_material(i, _recolor_cache[key])

var _skin_cache: Skin
func _bind_skin() -> Skin:
	if _skin_cache: return _skin_cache
	_skin_cache = Skin.new()
	for i in skel.get_bone_count():
		_skin_cache.add_named_bind(skel.get_bone_name(i), skel.get_bone_global_rest(i).affine_inverse())
	return _skin_cache

## Rüstungsteil bauen und an seinen Knochen hängen (Teile sind in Ruhepose-Koordinaten gebaut)
func _add_armor(kind: String, o: Dictionary, male: bool) -> void:
	var sx := Transform3D()
	if not male: sx = Transform3D(Basis.from_scale(Vector3(0.93, 0.97, 0.93)), Vector3.ZERO)
	var to_root := Transform3D()
	var c: Node = skel
	while c != null and c != self:
		if c is Node3D: to_root = (c as Node3D).transform * to_root
		c = c.get_parent()
	var bones := {}
	for i in skel.get_bone_count(): bones[skel.get_bone_name(i)] = i
	var oo := o.duplicate(); oo["_bones"] = bones; oo["_to_skel"] = to_root.affine_inverse() * sx
	for piece in Armor.build(kind, oo):
		if piece[0] == "*skin":   # gewichtetes Tuch: direkt am Skelett mit eigenem Skin
			var sm := MeshInstance3D.new(); sm.mesh = piece[1]; sm.skin = _bind_skin()
			skel.add_child(sm); sm.skeleton = sm.get_path_to(skel)
			continue
		var bi := skel.find_bone(piece[0])
		if bi < 0: continue
		var ba := BoneAttachment3D.new(); ba.bone_name = piece[0]
		skel.add_child(ba)
		var mi := MeshInstance3D.new(); mi.mesh = piece[1]
		mi.transform = (to_root * skel.get_bone_global_rest(bi)).affine_inverse() * sx
		ba.add_child(mi)

## Mesh mit eigenem Skin an unser Skelett hängen (gleiche Knochen → Skin passt)
func _attach(src: MeshInstance3D, mesh: Mesh) -> void:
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
