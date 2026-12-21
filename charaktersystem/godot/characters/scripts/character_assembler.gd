@tool
class_name CharacterAssembler
extends Node3D
## Baut aus einem CharacterAppearance eine fertige Figur:
##  1. Rig-Szene (Skeleton3D + AnimationPlayer) instanzieren, mitgelieferte Teile-Meshes entfernen
##  2. Teile auswählen + Ausblendregeln anwenden (geschlossener Helm → keine Haare/Bart, Robe → keine Hose …)
##  3. alle sichtbaren Teile zu EINEM skinned Mesh mit EINEM Material zusammenfügen (1 Draw-Call je Figur)
##  4. Farben/Abnutzung über das Material (geteilt zwischen Figuren mit gleichen Farben)
## Gleiche Teile-Kombination → gleiches Mesh aus dem Cache, gleiche Farben → gleiches Material.

signal assembled

const SHADER := preload("res://characters/shaders/kd_char.gdshader")
const BODY_SLOTS: PackedStringArray = ["BODY_HEAD", "BODY_TORSO", "BODY_ARMS", "BODY_HANDS", "BODY_LEGS", "BODY_FEET"]
const MESH_CACHE_MAX := 96

static var _mesh_cache := {}    # mesh_key → [ArrayMesh, Skin]
static var _mesh_order: Array = []
static var _mat_cache := {}     # material_key → ShaderMaterial

@export var appearance: CharacterAppearance:
	set(v):
		if appearance and appearance.changed.is_connected(_rebuild_deferred): appearance.changed.disconnect(_rebuild_deferred)
		appearance = v
		if appearance: appearance.changed.connect(_rebuild_deferred)
		_rebuild_deferred()

var rig_root: Node3D           # instanzierte Rig-Szene
var skeleton: Skeleton3D
var anim: AnimationPlayer
var body_mesh: MeshInstance3D
var visible_parts: PackedStringArray = []   # Debug: welche Teile gerade sichtbar sind
var _pending := false
var _sockets := {}

func _ready() -> void:
	if appearance and rig_root == null: build()

func _rebuild_deferred() -> void:
	if _pending or not is_inside_tree(): return
	_pending = true
	(func(): _pending = false; build()).call_deferred()

## Figur (neu) bauen. Gibt false zurück, wenn Rig/Katalog fehlen.
func build() -> bool:
	if appearance == null: return false
	var cat := CharacterCatalog.get_rig(String(appearance.rig))
	if not cat.ok: return false
	# Rig nur neu instanzieren, wenn es wechselt (Animationen laufen sonst weiter)
	if rig_root == null or rig_root.get_meta("rig", "") != cat.rig_name:
		if rig_root: rig_root.queue_free()
		_sockets.clear()
		rig_root = cat.scene.instantiate()
		rig_root.set_meta("rig", cat.rig_name)
		add_child(rig_root)
		skeleton = rig_root.find_children("*", "Skeleton3D", true, false).front()
		var aps := rig_root.find_children("*", "AnimationPlayer", true, false)
		anim = aps.front() if not aps.is_empty() else null
		for mi in skeleton.find_children("*", "MeshInstance3D", true, false): mi.free()   # Teile kommen gleich zusammengefügt
		body_mesh = MeshInstance3D.new(); body_mesh.name = "Body"
		skeleton.add_child(body_mesh)
		body_mesh.skeleton = NodePath("..")
	var sel := resolve(appearance, cat)
	visible_parts = PackedStringArray(sel.map(func(e): return e["node"]))
	var key := appearance.mesh_key()
	var built: Array
	if _mesh_cache.has(key):
		built = _mesh_cache[key]
	else:
		built = merge(sel.map(func(e): return cat.parts.get(e["node"], {})).filter(func(p): return not p.is_empty()), skeleton)
		_mesh_cache[key] = built; _mesh_order.append(key)
		if _mesh_order.size() > MESH_CACHE_MAX: _mesh_cache.erase(_mesh_order.pop_front())
	body_mesh.mesh = built[0]
	body_mesh.skin = built[1]
	body_mesh.material_override = material_for(appearance)
	rig_root.scale = Vector3(appearance.build, appearance.height, appearance.build)
	assembled.emit()
	return true

## Welche Teile sind sichtbar? Auswahl + Grundkörper + Ausblendregeln. Gibt Katalog-Einträge zurück.
static func resolve(app: CharacterAppearance, cat: CharacterCatalog) -> Array:
	var want := {}   # Slot → Teil
	for s in BODY_SLOTS:
		if cat.has(s, "base", app.body): want[s] = "base"
	for s in app.items:
		var it := String(app.items[s])
		if it != "" and cat.has(s, it, app.body): want[s] = it
		elif it != "": push_warning("Charakter: Teil %s__%s (Körper %s) gibt es im Rig %s nicht – übersprungen" % [s, it, app.body, cat.rig_name])
	# Ausblendregeln sammeln (nur von Ausrüstung, nicht vom Körper)
	var hide := {}
	var cap := false
	for s in want:
		if s in BODY_SLOTS: continue
		for h in cat.find(s, want[s], app.body).get("hides", []):
			if h == "HAIR~cap": cap = true
			else: hide[h] = true
	for h in hide: want.erase(h)
	if cap and want.has("HAIR"):   # Hut/offener Helm: Frisur in Mützen-Form, sonst ganz weg
		var c := String(want["HAIR"]) + "_cap"
		if cat.has("HAIR", c, app.body): want["HAIR"] = c
		else: want.erase("HAIR")
	var out := []
	for s in want: out.append(cat.find(s, want[s], app.body))
	return out

## Teile zu einem Mesh zusammenfügen. parts = [{"arrays": [Oberflächen-Arrays], "skin": Skin}]
## Knochen-Indizes werden über die Skin-Bindungen auf Skelett-Knochen umgerechnet; das neue Skin hat
## genau eine Bindung je Skelett-Knochen. Ergebnis: [ArrayMesh, Skin]
static func merge(parts: Array, skel: Skeleton3D) -> Array:
	var V := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var UV := PackedVector2Array()
	var B := PackedInt32Array(); var W := PackedFloat32Array(); var I := PackedInt32Array()
	var binds := {}   # Skelett-Knochen → Bind-Pose
	var warned := false
	for p in parts:
		var skin: Skin = p["skin"]
		var map := PackedInt32Array()
		if skin:
			for bi in skin.get_bind_count():
				var sb := skin.get_bind_bone(bi)
				if sb < 0: sb = skel.find_bone(skin.get_bind_name(bi))
				map.append(sb)
				if sb < 0: continue
				var pose := skin.get_bind_pose(bi)
				if not binds.has(sb): binds[sb] = pose
				elif not warned and not (binds[sb] as Transform3D).is_equal_approx(pose):
					warned = true
					push_warning("Charakter: Teile haben unterschiedliche Bind-Posen (Transforms in Blender anwenden, neu exportieren)")
		for a in p["arrays"]:
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n := vs.size()
			if n == 0: continue
			var base := V.size()
			V.append_array(vs)
			var ns = a[Mesh.ARRAY_NORMAL]
			if ns != null and (ns as PackedVector3Array).size() == n: N.append_array(ns)
			else:
				for _i in n: N.append(Vector3.UP)
			var cs = a[Mesh.ARRAY_COLOR]
			if cs != null and (cs as PackedColorArray).size() == n: C.append_array(cs)
			else:
				for _i in n: C.append(Color(0.5 / 16.0, 1, 1, 1))   # ohne Farb-Ebene: Haut
			var uvs = a[Mesh.ARRAY_TEX_UV]
			if uvs != null and (uvs as PackedVector2Array).size() == n: UV.append_array(uvs)
			else:
				for _i in n: UV.append(Vector2.ZERO)
			var bones = a[Mesh.ARRAY_BONES]; var wts = a[Mesh.ARRAY_WEIGHTS]
			if bones == null or wts == null or map.is_empty():
				for _i in n: B.append_array(PackedInt32Array([0, 0, 0, 0])); W.append_array(PackedFloat32Array([1.0, 0, 0, 0]))
			else:
				var per: int = (bones as PackedInt32Array).size() / n
				for v in n:
					# stärkste 4 Einflüsse, neu normiert
					var inf := []
					for k in per:
						var w: float = wts[v * per + k]
						if w > 0.0: inf.append([w, map[bones[v * per + k]] if bones[v * per + k] < map.size() else -1])
					inf.sort_custom(func(x, y): return x[0] > y[0])
					var tot := 0.0
					for k in mini(4, inf.size()):
						if inf[k][1] >= 0: tot += inf[k][0]
					for k in 4:
						if k < inf.size() and inf[k][1] >= 0 and tot > 0.0:
							B.append(inf[k][1]); W.append(inf[k][0] / tot)
						else:
							B.append(0); W.append(0.0)
			var idx = a[Mesh.ARRAY_INDEX]
			if idx != null and (idx as PackedInt32Array).size() > 0:
				for k in idx: I.append(k + base)
			else:
				for k in n: I.append(base + k)
	var skin_out := Skin.new()
	for b in skel.get_bone_count():
		skin_out.add_bind(b, binds.get(b, skel.get_bone_global_rest(b).affine_inverse()))
	var mesh := ArrayMesh.new()
	if V.is_empty(): return [mesh, skin_out]
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_COLOR] = C; arr[Mesh.ARRAY_TEX_UV] = UV
	arr[Mesh.ARRAY_BONES] = B; arr[Mesh.ARRAY_WEIGHTS] = W; arr[Mesh.ARRAY_INDEX] = I
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	# Hülle großzügig: animierte Glieder ragen über die Ruhe-Pose hinaus (sonst verschwindet die Figur am Bildrand)
	mesh.custom_aabb = mesh.get_aabb().grow(0.6)
	return [mesh, skin_out]

## Material je Farbkombination (geteilt)
static func material_for(app: CharacterAppearance) -> ShaderMaterial:
	var k := app.material_key()
	if _mat_cache.has(k): return _mat_cache[k]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("pal", app.palette_array())
	m.set_shader_parameter("wear", app.wear)
	_mat_cache[k] = m
	return m

## Treffer-Blitz nur für diese Figur (eigenes Material für die Dauer des Blitzes)
func flash(t := 0.12) -> void:
	if body_mesh == null: return
	var shared := body_mesh.material_override as ShaderMaterial
	var own := shared.duplicate() as ShaderMaterial
	own.set_shader_parameter("flash", 0.8)
	body_mesh.material_override = own
	await get_tree().create_timer(t).timeout
	if is_instance_valid(body_mesh) and body_mesh.material_override == own: body_mesh.material_override = shared

## Halte-Punkt für Waffen/Schild/Köcher (später): Socket_HandR, Socket_HandL, Socket_Back, Socket_Hip
func socket(name_: String) -> BoneAttachment3D:
	if _sockets.has(name_) and is_instance_valid(_sockets[name_]): return _sockets[name_]
	if skeleton == null or skeleton.find_bone(name_) < 0: return null
	var ba := BoneAttachment3D.new(); ba.name = name_; ba.bone_name = name_
	skeleton.add_child(ba)
	_sockets[name_] = ba
	return ba

## Für Speicherstände/Debug
static func cache_info() -> String:
	return "%d Meshes, %d Materialien im Cache" % [_mesh_cache.size(), _mat_cache.size()]
