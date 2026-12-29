extends Node3D
## Höhlen an Berghängen (wie im Original): Eingang in der Welt, innen eine dunkle Halle tief unter der Erde
## (eigener Raum, Übergang mit Abblenden). Innen: Erzadern (Eisen, Kohle, Gold, Obsidian), Schatztruhe, Untote
## und Höhlenwölfe. Ohne Fackel sieht man kaum etwas.

const N := "res://assets/nature/%s.gltf"
const DEPTH := -300.0
const R := 15.0
## Erzart → [Name, Farbe der Kristalle, Ausbeute je Schlag]
const ORE := {
	"ore": ["Eisenerz", Color(0.78, 0.42, 0.2), 1],
	"coal": ["Kohle", Color(0.06, 0.06, 0.07), 2],
	"gold": ["Golderz", Color(1.0, 0.8, 0.2), 1],
	"obs": ["Obsidian", Color(0.25, 0.1, 0.4), 1],
}
const LAYOUT := [["ore", "ore", "ore", "coal", "coal", "coal", "gold"], ["ore", "ore", "coal", "coal", "gold", "gold", "obs", "obs"]]

var world
var caves: Array = []        # {i, ent: Vector3 (vor dem Eingang), face: Vector3, c: Vector3 (Hallenmitte), node, built, veins[], chest, spawn_t}
var current := -1
var light: OmniLight3D       # Licht am Spieler in der Höhle
var _env_saved := {}
var rng := RandomNumberGenerator.new()

func setup(w) -> void:
	world = w
	rng.seed = 5150 + world.world_seed
	var sites := _find_sites(2)
	for i in sites.size():
		var s: Array = sites[i]
		var c := Vector3(-110.0 if i == 0 else 110.0, DEPTH, -110.0 if i == 0 else 110.0)
		var cv := {"i": i, "ent": s[0], "face": s[1], "c": c, "node": null, "built": false, "veins": [], "chest": false, "spawn_t": -1e9}
		caves.append(cv)
		_build_entrance(cv)
	light = OmniLight3D.new(); light.visible = false; light.shadow_enabled = false
	light.light_color = Color(1.0, 0.72, 0.42); add_child(light)

## Orte für Eingänge: Hang (6–13 m hoch), 70–135 m vom Start, fern von Dörfern, Lagern und See
func _find_sites(n: int) -> Array:
	var out := []
	for k in 6000:
		if out.size() >= n: break
		var a := rng.randf() * TAU; var r := rng.randf_range(70.0, 135.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var y: float = world.h(p.x, p.z)
		if y < 6.0 or y > 13.0: continue
		var g := Vector2(world.h(p.x + 1, p.z) - world.h(p.x - 1, p.z), world.h(p.x, p.z + 1) - world.h(p.x, p.z - 1)) * 0.5
		if g.length() < 0.25 or g.length() > 0.9: continue
		var ok := true
		for pl in world.realm.places:
			if (pl["pos"] as Vector3).distance_to(p) < maxf(45.0, float(pl.get("rad", 0.0)) + 25.0): ok = false
		for cp in world.creatures.camps:
			if (cp["pos"] as Vector3).distance_to(Vector3(p.x, cp["pos"].y, p.z)) < 35.0: ok = false
		for o in out:
			if (o[0] as Vector3).distance_to(p) < 80.0: ok = false
		if world.in_lake(p, 15.0): ok = false
		if not ok: continue
		# Eingang schaut den Hang hinab
		var face := Vector3(g.x, 0, g.y).normalized()   # zeigt bergauf
		p.y = y
		out.append([p, face])
	return out

var cave_mat: Material = null    # Felsmaterial innen (ohne Moos)
func _rock(path: String, xf: Transform3D, parent: Node3D) -> void:
	for part in Models.parts(path):
		var mi := MeshInstance3D.new(); mi.mesh = part[0]; mi.transform = xf * (part[1] as Transform3D); parent.add_child(mi)
		if cave_mat and parent.name.begins_with("Innen") or (cave_mat and parent.get_parent() and String(parent.get_parent().name).begins_with("Innen")):
			mi.material_override = cave_mat

func _box_col(parent: Node3D, size: Vector3, xf: Transform3D) -> void:
	var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = size
	cs.shape = bs; b.add_child(cs); b.transform = xf; parent.add_child(b)

func _mat(col: Color, emis := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.4
	if emis > 0.0: m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = emis
	return m

# ---------- Eingang in der Welt ----------
func _build_entrance(cv: Dictionary) -> void:
	var p: Vector3 = cv["ent"]; var up: Vector3 = cv["face"]
	var n := Node3D.new(); n.name = "Hoehle%d" % cv["i"]; add_child(n)
	var yaw := atan2(-up.x, -up.z)            # Eingang schaut bergab
	var base := Transform3D(Basis(Vector3.UP, yaw), p)
	world.clear_area(p, 9.0)
	# Stollen: dunkle Öffnung im Hang, Grubenholz-Rahmen, Felsen links/rechts/oben (lokal −Z = in den Berg)
	var tun := MeshInstance3D.new(); var tb := BoxMesh.new(); tb.size = Vector3(2.5, 2.9, 4.0)
	var hm := StandardMaterial3D.new(); hm.albedo_color = Color(0.0, 0.0, 0.0); hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tb.material = hm; tun.mesh = tb; tun.transform = base * Transform3D(Basis(), Vector3(0, 1.3, -2.4)); n.add_child(tun)
	var rk := [["Rock_Medium_1", Vector3(-2.9, -0.3, -1.4), 1.15], ["Rock_Medium_2", Vector3(2.9, -0.3, -1.4), 1.2],
		["Rock_Medium_3", Vector3(0, 2.5, -2.6), 1.1], ["Rock_Medium_1", Vector3(-3.2, 0.6, -3.8), 1.5], ["Rock_Medium_2", Vector3(3.3, 0.6, -4.0), 1.5],
		["Rock_Medium_3", Vector3(0, 1.2, -5.0), 1.8]]
	for r in rk:
		var xf: Transform3D = base * Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * float(r[2])), r[1])
		_rock(N % r[0], xf, n)
	var wood := _mat(Color(0.4, 0.27, 0.15))
	for sx in [-1.35, 1.35]:
		var post := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.24, 3.0, 0.24); bm.material = wood
		post.mesh = bm; post.transform = base * Transform3D(Basis(), Vector3(sx, 1.4, -0.35)); n.add_child(post)
	var lin := MeshInstance3D.new(); var lm := BoxMesh.new(); lm.size = Vector3(3.3, 0.28, 0.32); lm.material = wood
	lin.mesh = lm; lin.transform = base * Transform3D(Basis(), Vector3(0, 2.95, -0.35)); n.add_child(lin)
	var tl := OmniLight3D.new(); tl.light_color = Color(1.0, 0.6, 0.3); tl.light_energy = 1.5; tl.omni_range = 5.0
	tl.transform = base * Transform3D(Basis(), Vector3(1.6, 2.2, 0.2)); n.add_child(tl)
	var fl := MeshInstance3D.new(); var fs := SphereMesh.new(); fs.radius = 0.12; fs.height = 0.28; fs.material = _mat(Color(1.0, 0.55, 0.15), 6.0)
	fl.mesh = fs; fl.transform = base * Transform3D(Basis(), Vector3(1.6, 2.3, -0.15)); n.add_child(fl)
	_box_col(n, Vector3(7.0, 6.0, 3.0), base * Transform3D(Basis(), Vector3(0, 2.0, -2.8)))
	load("res://scripts/merge.gd").merge(n)
	cv["door"] = (base * Vector3(0, 0, 0.6))
	cv["door"].y = world.h(cv["door"].x, cv["door"].z)
	cv["yaw"] = yaw
	world.add_obstacle(base * Vector3(0, 0, -2.5), 4.0)

## Nah am Eingang? (für Hinweis „E Höhle betreten“)
func near_door(pos: Vector3) -> int:
	if current >= 0: return -1
	for cv in caves:
		if (cv["door"] as Vector3).distance_to(pos) < 2.6: return cv["i"]
	return -1

func near_exit(pos: Vector3) -> bool:
	if current < 0: return false
	var cv: Dictionary = caves[current]
	return (cv["c"] + Vector3(0, 0, R - 2.0)).distance_to(pos) < 2.6

# ---------- Innenraum ----------
func _build_inside(cv: Dictionary) -> void:
	cv["built"] = true
	var c: Vector3 = cv["c"]
	var n := Node3D.new(); n.name = "Innen%d" % cv["i"]; add_child(n); n.position = c
	cv["node"] = n
	var rockm := StandardMaterial3D.new(); rockm.albedo_texture = load("res://tex/rock_d.jpg"); rockm.uv1_scale = Vector3(6, 6, 6)
	rockm.albedo_color = Color(0.9, 0.84, 0.78); rockm.roughness = 0.95
	rockm.normal_enabled = true; rockm.normal_texture = load("res://tex/rock_n.jpg")
	var wm := ShaderMaterial.new(); wm.shader = load("res://shaders/paint.gdshader")
	wm.set_shader_parameter("col", Color(1.0, 0.92, 0.82)); wm.set_shader_parameter("moss", 0.0)
	wm.set_shader_parameter("tex", load("res://tex/rock_d.jpg")); wm.set_shader_parameter("has_tex", true)
	cave_mat = wm
	# Boden
	var fl := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = R + 3; cm.bottom_radius = R + 3; cm.height = 0.4; cm.radial_segments = 32
	var fm := rockm.duplicate() as StandardMaterial3D; fm.albedo_texture = load("res://tex/dirt_d.jpg"); fm.albedo_color = Color(0.85, 0.72, 0.6)
	cm.material = fm; fl.mesh = cm; fl.position.y = -0.2; n.add_child(fl)
	_box_col(n, Vector3(2 * R + 8, 1.0, 2 * R + 8), Transform3D(Basis(), Vector3(0, -0.5, 0)))
	# Kuppel (von innen sichtbar)
	var dome := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = R + 3; sm.height = 2 * (R + 3); sm.is_hemisphere = true
	sm.radial_segments = 32; sm.rings = 12
	var dm := rockm.duplicate() as StandardMaterial3D; dm.cull_mode = BaseMaterial3D.CULL_FRONT; dm.albedo_color = Color(0.7, 0.64, 0.58)
	sm.material = dm; dome.mesh = sm; dome.scale = Vector3(1, 0.5, 1); dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(dome)
	# Wandfelsen + Wand-Kollision
	var ring := 22
	for k in ring:
		var a := TAU * k / ring
		var rp := Vector3(cos(a), 0, sin(a)) * (R + 1.2)
		_rock(N % ("Rock_Medium_%d" % (k % 3 + 1)), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.5, 2.1)), rp * 1.08 + Vector3(0, -0.5, 0)), n)
		if k % 2 == 0: _rock(N % ("Rock_Medium_%d" % ((k + 1) % 3 + 1)), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.6, 2.2)), rp * 1.12 + Vector3(0, 3.2, 0)), n)
		var seg := TAU * (R + 1.0) / ring + 0.8
		_box_col(n, Vector3(seg, 9.0, 1.6), Transform3D(Basis(Vector3.UP, -a + PI / 2), Vector3(cos(a), 0, sin(a)) * (R + 0.6) + Vector3(0, 4.0, 0)))
	# Säulen
	for k in 3:
		var a := TAU * k / 3.0 + 0.7
		var pp := Vector3(cos(a), 0, sin(a)) * 6.5
		_rock(N % "Rock_Medium_2", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.75, 3.6, 0.75)), pp + Vector3(0, -0.4, 0)), n)
		var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = 1.1; cy.height = 8.0
		cs.shape = cy; b.add_child(cs); b.position = pp + Vector3(0, 4, 0); n.add_child(b)
	# Ausgang: Lichtschein + Grubenholz
	var ex := Vector3(0, 0, R - 1.0)
	var wood := _mat(Color(0.4, 0.27, 0.15))
	for sx in [-1.3, 1.3]:
		var post := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.22, 3.0, 0.22); bm.material = wood
		post.mesh = bm; post.position = ex + Vector3(sx, 1.5, 0); n.add_child(post)
	var lin := MeshInstance3D.new(); var lm := BoxMesh.new(); lm.size = Vector3(3.0, 0.25, 0.3); lm.material = wood
	lin.mesh = lm; lin.position = ex + Vector3(0, 3.0, 0); n.add_child(lin)
	var glow := MeshInstance3D.new(); var gq := QuadMesh.new(); gq.size = Vector2(2.4, 2.8)
	gq.material = _mat(Color(0.75, 0.85, 1.0), 2.5); glow.mesh = gq; glow.position = ex + Vector3(0, 1.4, 0.3); glow.rotation.y = PI; n.add_child(glow)
	var dl := OmniLight3D.new(); dl.light_color = Color(0.6, 0.75, 1.0); dl.light_energy = 1.4; dl.omni_range = 8.0; dl.position = ex + Vector3(0, 2.0, -1.0); n.add_child(dl)
	# Wandfackeln (3, sparsam fürs Handy)
	for k in 3:
		var a := TAU * k / 3.0 - PI / 2 + 0.4
		var tp := Vector3(cos(a), 0, sin(a)) * (R - 0.8) + Vector3(0, 2.2, 0)
		var st := MeshInstance3D.new(); var stm := CylinderMesh.new(); stm.top_radius = 0.05; stm.bottom_radius = 0.04; stm.height = 0.6; stm.material = wood
		st.mesh = stm; st.position = tp; n.add_child(st)
		var fl2 := MeshInstance3D.new(); var fs := SphereMesh.new(); fs.radius = 0.13; fs.height = 0.3; fs.material = _mat(Color(1.0, 0.55, 0.15), 6.0)
		fl2.mesh = fs; fl2.position = tp + Vector3(0, 0.38, 0); n.add_child(fl2)
		var tl := OmniLight3D.new(); tl.light_color = Color(1.0, 0.6, 0.3); tl.light_energy = 3.0; tl.omni_range = 13.0; tl.position = tp + Vector3(0, 0.6, 0) - tp.normalized() * 0.5
		n.add_child(tl)
	# Erzadern an der Wand
	var lay: Array = LAYOUT[cv["i"] % LAYOUT.size()]
	for k in lay.size():
		var a := TAU * (k + 0.5) / lay.size() + 0.2
		if absf(wrapf(a - PI / 2, -PI, PI)) < 0.35: a += 0.45     # nicht direkt am Ausgang
		var vp := Vector3(cos(a), 0, sin(a)) * (R - 1.6)
		var vn := Node3D.new(); vn.position = vp; vn.rotation.y = -a; n.add_child(vn)
		_rock(N % "Rock_Medium_3", Transform3D(Basis().scaled(Vector3(0.55, 0.6, 0.55)), Vector3(0, -0.2, 0)), vn)
		var cr := Node3D.new(); cr.name = "Kristalle"; vn.add_child(cr)
		var kind: String = lay[k]
		var col: Color = ORE[kind][1]
		var em := 1.2 if kind == "gold" else (0.6 if kind == "obs" else 0.15)
		for j in 7:
			var c2 := MeshInstance3D.new(); var pm := PrismMesh.new(); pm.size = Vector3(0.22, rng.randf_range(0.35, 0.7), 0.22); pm.material = _mat(col, em)
			c2.mesh = pm; c2.position = Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.5, 1.2), rng.randf_range(-0.5, 0.5))
			c2.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6)); cr.add_child(c2)
		cv["veins"].append({"kind": kind, "pos": c + vp, "node": cr, "hp": 5, "back": 0.0})
	# Schatztruhe am hinteren Ende
	var ch: Node3D = (load("res://assets/props/Chest_Wood.gltf") as PackedScene).instantiate() if ResourceLoader.exists("res://assets/props/Chest_Wood.gltf") else Node3D.new()
	ch.position = Vector3(0, 0, -(R - 2.5)); n.add_child(ch)
	cv["chest_pos"] = c + ch.position
	n.visible = false

# ---------- Betreten / Verlassen ----------
func enter(i: int) -> void:
	var cv: Dictionary = caves[i]
	cv["seen"] = true   # Bergleute kennen jetzt diese Höhle
	if not cv["built"]: _build_inside(cv)
	world.ui.fade(0.25)
	await get_tree().create_timer(0.3).timeout
	current = i
	cv["node"].visible = true
	var pl = world.player
	pl.global_position = cv["c"] + Vector3(0, 0.4, R - 4.5)
	pl.velocity = Vector3.ZERO; pl.yaw = 0.0; pl.model_yaw = 0.0
	_dark(true)
	_spawn_foes(cv)
	if world.story: world.story.on_cave(i)
	world.toast("Du betrittst die Höhle. Pass auf – hier unten lauern Untote und Höhlenwölfe." + ("" if world.surv.owns("torch") else "  Mit einer Fackel siehst du mehr!"))

func leave() -> void:
	if current < 0: return
	var cv: Dictionary = caves[current]
	world.ui.fade(0.25)
	await get_tree().create_timer(0.3).timeout
	cv["node"].visible = false
	current = -1
	_dark(false)
	var pl = world.player
	var d: Vector3 = cv["door"]
	pl.global_position = d + Vector3(sin(cv["yaw"]), 0, cos(cv["yaw"])) * 1.8 + Vector3(0, 0.5, 0)
	pl.velocity = Vector3.ZERO; pl.yaw = cv["yaw"] + PI

func _dark(on: bool) -> void:
	var env: Environment = world.env
	if on:
		_env_saved = {"fog": env.fog_enabled, "vfog": env.volumetric_fog_enabled, "bg": env.background_mode, "bgc": env.background_color}
		world.sun.visible = false; world.moon.visible = false
		env.fog_enabled = false; env.volumetric_fog_enabled = false
		env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0)
		env.ambient_light_color = Color(0.5, 0.46, 0.44); env.ambient_light_energy = 0.9
		light.visible = true
	else:
		world.sun.visible = true; world.moon.visible = true
		env.fog_enabled = _env_saved.get("fog", true); env.volumetric_fog_enabled = _env_saved.get("vfog", false)
		env.background_mode = _env_saved.get("bg", Environment.BG_SKY)
		light.visible = false
		world.set_quality(world.quality)

func _spawn_foes(cv: Dictionary) -> void:
	if world.clock - float(cv["spawn_t"]) < 400.0: return
	cv["spawn_t"] = world.clock
	var c: Vector3 = cv["c"]
	var kinds := ["untoter", "untoter", "hoehlenwolf"] if cv["i"] == 0 else ["untoter", "untoter", "untoter", "hoehlenwolf", "hoehlenwolf"]
	for k in kinds.size():
		var a := TAU * k / kinds.size() + 1.0
		var p := c + Vector3(cos(a), 0, sin(a)) * rng.randf_range(4.0, 10.0)
		var cr = world.creatures.spawn(kinds[k], p)
		cr.cave = cv["i"]; cr.burn = false; cr.home = p

## Boden-Höhe und Begehbarkeit in der Höhle (für Lebewesen)
func floor_y(i: int) -> float: return (caves[i]["c"] as Vector3).y
func walkable(i: int, p: Vector3) -> bool:
	var c: Vector3 = caves[i]["c"]
	var d := Vector2(p.x - c.x, p.z - c.z)
	if d.length() > R - 1.2: return false
	for k in 3:
		var a := TAU * k / 3.0 + 0.7
		if d.distance_to(Vector2(cos(a), sin(a)) * 6.5) < 1.8: return false
	return true

# ---------- Erz abbauen / Truhe ----------
func vein_in_front(pos: Vector3, fwd: Vector3) -> int:
	if current < 0: return -1
	var cv: Dictionary = caves[current]
	for k in cv["veins"].size():
		var v: Dictionary = cv["veins"][k]
		if float(v["back"]) > world.clock: continue
		var d: Vector3 = v["pos"] - pos; d.y = 0
		if d.length() < 2.6 and (d.length() < 1.0 or d.normalized().dot(Vector3(fwd.x, 0, fwd.z).normalized()) > 0.3): return k
	return -1

func vein_text(k: int) -> String:
	var v: Dictionary = caves[current]["veins"][k]
	return ("E  %s abbauen" % ORE[v["kind"]][0]) + ("" if world.surv.owns("pick") else "  (du brauchst eine Spitzhacke)")

func vein_xf(k: int) -> Transform3D:
	return Transform3D(Basis(), caves[current]["veins"][k]["pos"])

func vein_hit(k: int, from: Vector3) -> bool:
	var v: Dictionary = caves[current]["veins"][k]
	world.surv.wear("pick")
	world.sound.play("chop", v["pos"], -2.0, 1.7)
	var kind: String = v["kind"]
	if kind in ["obs", "gold"] and world.surv.tier_of("pick") < 2:
		world.toast(tr("%s ist zu hart für Stein – du brauchst eine Eisenspitzhacke (Werkbank).") % tr(ORE[kind][0]))
		return false
	var mul := 2 if (kind == "coal" and world.research.has("coalm")) or (kind in ["ore", "gold"] and world.research.has("iron")) else 1   # Eisenwerkzeug: doppelt Erz
	world.surv.add(kind, world.surv.amu(int(ORE[kind][2]) * mul) if kind in ["ore", "coal", "gold"] else int(ORE[kind][2]) * mul)
	world._chips(v["pos"] + Vector3(0, 0.7, 0), from, 10, ORE[kind][1])
	v["hp"] = int(v["hp"]) - 1
	if int(v["hp"]) <= 0:
		v["hp"] = 5; v["back"] = world.clock + 900.0
		(v["node"] as Node3D).visible = false
		get_tree().create_timer(900.0).timeout.connect(func(): (v["node"] as Node3D).visible = true)
		return false
	return true

func chest_near(pos: Vector3) -> bool:
	if current < 0: return false
	var cv: Dictionary = caves[current]
	return not cv["chest"] and (cv["chest_pos"] as Vector3).distance_to(pos) < 2.4

func open_chest() -> void:
	var cv: Dictionary = caves[current]
	cv["chest"] = true
	var loot := {"coin": 40, "gbar": 1, "ibar": 3, "obs": 2} if cv["i"] == 0 else {"coin": 70, "gbar": 2, "ibar": 4, "gold": 3}
	for k in loot: world.surv.add(k, loot[k])
	world.sound.play("coin")
	world.toast("Schatztruhe! Münzen, Barren und Edelsteine.")
	if world.events and randf() < 0.5: world.events.new_treasure()

## Licht am Spieler: mit Fackel hell, sonst schwacher Schein
func _process(_dt: float) -> void:
	if current < 0: return
	var pl = world.player
	var torch: bool = world.surv.owns("torch")
	light.global_position = pl.global_position + Vector3(0, 2.0, 0)
	light.omni_range = 13.0 if torch else 5.0
	light.light_energy = (2.0 + sin(world.clock * 17.0) * 0.15 + sin(world.clock * 7.0) * 0.1) if torch else 0.7

func save_state() -> Dictionary:
	return {"chest": caves.map(func(c): return c["chest"]), "seen": caves.map(func(c): return c.get("seen", false))}

func load_state(d: Dictionary) -> void:
	var ch: Array = d.get("chest", [])
	for i in mini(ch.size(), caves.size()): caves[i]["chest"] = bool(ch[i])
	var se: Array = d.get("seen", [])
	for i in mini(se.size(), caves.size()): caves[i]["seen"] = bool(se[i])

## Spielstand: Position draußen vor dem Eingang, falls man in der Höhle speichert
func surface_pos() -> Variant:
	if current < 0: return null
	var cv: Dictionary = caves[current]
	return cv["door"] + Vector3(sin(cv["yaw"]), 0, cos(cv["yaw"])) * 1.8
