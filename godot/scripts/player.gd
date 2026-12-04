extends CharacterBody3D
## Spieler: Schulterkamera (Standard) oder Ego-Sicht (Taste V).
## WASD laufen · Shift rennen · Strg langsam gehen · Leertaste springen · Maus umsehen

var yaw := 0.0
var pitch := -0.15
var first_person := true   # wie im Web: Ego-Sicht mit Hand und Werkzeug; V/Kamera-Knopf = Schulterkamera
var cam: Camera3D
var model: Character
var model_yaw := 0.0
var air_t := 0.0
var chop_tree := -1                     # Baum/Felsen, an dem gerade geschlagen wird
var chop_kind := "tree"                 # "tree" | "rock"
var gather_t := 0.0                     # Sammeln mit der Hand läuft
var gather_kind := ""
var gather_i := -1
var tool_kind := ""
var _tool_node: Node3D
var chop_phase := 0.0
var chop_spot := Vector3.ZERO
var axe: Node3D
var cam_dist := 3.2                     # aktuelle Kameradistanz (wird bei Hindernissen kürzer)

const SHOULDER := Vector3(0.45, 1.62, 0.0)   # Schulterpunkt rechts über dem Kopf
const ARM := 3.2                              # Kamera-Abstand hinter der Schulter
const WALK := 1.9
const JOG := 4.2
const SPRINT := 7.2

const Outfits := preload("res://scripts/outfits.gd")
var look: Dictionary
var role_i := 0

func setup(c: Camera3D, lk: Dictionary) -> void:
	cam = c
	floor_max_angle = deg_to_rad(50.0)   # Haustreppen in 4-m-Häusern sind 44° steil
	look = lk
	_build_model(look)

## Figur (neu) aufbauen – auch zum Durchschalten der Rollen-Outfits (Taste O)
func _build_model(lk: Dictionary) -> void:
	var rot := 0.0
	if model:
		rot = model.rotation.y
		model.queue_free()
	model = Character.make(lk)
	model.rotation.y = rot
	add_child(model)
	var ba := BoneAttachment3D.new(); ba.bone_name = "hand_r"; ba.name = "Hand"; model.skel.add_child(ba)
	var t := tool_kind; tool_kind = "-"; set_tool(t)
	if first_person: set_first_person(true)

## Werkzeug in der Hand zeigen (Axt, Spitzhacke; Hand/Hammer vorerst ohne Modell)
func set_tool(t: String) -> void:
	if t == tool_kind: return
	tool_kind = t
	if _tool_node and is_instance_valid(_tool_node): _tool_node.queue_free()
	_tool_node = null
	var ba := model.skel.get_node_or_null("Hand")
	if ba == null: return
	if t == "axe": _tool_node = AxeScript.make()
	elif t == "pick": _tool_node = AxeScript.make_pick()
	elif t in ["wsword", "sword", "sword2", "sword3", "knife", "spear", "club", "gsword"]: _tool_node = _weapon(t)
	elif t == "bow": _tool_node = _bow()
	elif t in ["musket", "rifle", "repeat"]: _tool_node = _gun(t)
	elif t == "xbow": _tool_node = _xbow()
	elif t == "rod": _tool_node = _rod()
	elif t == "torch": _tool_node = _torch()
	if _tool_node:
		_tool_node.position = AXE_POS; _tool_node.rotation_degrees = AXE_ROT
		if t in ["wsword", "sword", "sword2", "sword3", "knife", "spear", "club", "gsword"]:
			_tool_node.rotation_degrees = Vector3(180, 0, 0); _tool_node.position = Vector3(0, 0.02, 0.02)
		if t == "rod": _tool_node.rotation_degrees = Vector3(150, 0, 0)
		ba.add_child(_tool_node)
	if first_person: set_first_person(true)

func cycle_outfit() -> void:
	var names: Array = Outfits.ROLES.keys()
	role_i = (role_i + 1) % names.size()
	_build_model(Outfits.role(names[role_i], look))
	var w := get_parent()
	if w and w.has_method("toast"): w.toast("Outfit: " + String(names[role_i]))

func _unhandled_input(e: InputEvent) -> void:
	_just_captured = false
	if get_parent().ui and get_parent().ui.open: return
	var tc = get_parent().touch
	if tc and tc.on and (e is InputEventMouseButton or e is InputEventMouseMotion): return   # Touch übernimmt
	var bd = get_parent().build
	if bd and bd.ghost:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: bd.try_place(); return
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT: bd.cancel(); return
		if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_R: bd.ghost_rot += PI / 4.0; return
		if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE: bd.cancel(); return
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; _just_captured = true
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if e.keycode == KEY_V: set_first_person(not first_person)
		if e.keycode == KEY_O: cycle_outfit()
		if e.keycode == KEY_H and get_parent().ride: get_parent().ride.toggle()
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_E: _act()
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _just_captured: _act()
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sn: float = 0.0025 * float(get_parent().opt("sens"))
		yaw -= e.relative.x * sn; pitch = clamp(pitch - e.relative.y * sn * (-1.0 if get_parent().opt("invert") else 1.0), -1.35, 1.2)
	if e is InputEventMouseButton and e.pressed and not first_person:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: cam_dist = maxf(cam_dist - 0.4, 1.4)
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN: cam_dist = minf(cam_dist + 0.4, 6.0)

var _just_captured := false

## Waffen: [Schaden, Reichweite, Animation, Trefferzeitpunkt s, Dauer s, Anim-Tempo]
const WPN := {
	"hand": [5.0, 1.6, "Punch_Jab", 0.28, 0.55, 1.4], "knife": [7.0, 1.7, "Punch_Cross", 0.3, 0.6, 1.4],
	"wsword": [9.0, 2.0, "Sword_Attack", 0.4, 0.8, 1.35], "club": [12.0, 2.0, "Sword_Attack", 0.45, 0.9, 1.2],
	"axe": [8.0, 1.9, "Sword_Attack", 0.42, 0.85, 1.3], "pick": [7.0, 1.9, "Sword_Attack", 0.42, 0.85, 1.3],
	"ham": [6.0, 1.8, "Sword_Attack", 0.42, 0.85, 1.3], "torch": [7.0, 1.8, "Sword_Attack", 0.42, 0.85, 1.3],
	"sword": [18.0, 2.1, "Sword_Regular_A", 0.32, 0.75, 1.3], "spear": [15.0, 2.9, "Sword_Attack", 0.42, 0.85, 1.2],
	"sword2": [30.0, 2.1, "Sword_Regular_A", 0.32, 0.75, 1.3], "sword3": [38.0, 2.2, "Sword_Regular_A", 0.32, 0.75, 1.3], "gsword": [34.0, 2.3, "Sword_Heavy_Combo", 0.55, 1.25, 1.2],
	"whammer": [30.0, 2.0, "Sword_Attack", 0.55, 1.2, 1.0],
}
const SWING_AIR := ["wsword", "sword", "club", "spear", "sword2", "sword3", "gsword", "whammer", "knife"]
var atk_t := -1.0
var atk_hit := false
var atk_w: Array = []
var atk_k := ""
var blocking := false
var shoot_cd := 0.0
var shake_t := 0.0

func _act() -> void:
	var w := get_parent()
	if w.player_dead or chop_tree >= 0 or gather_t > 0.0 or atk_t >= 0.0: return
	var eq: String = w.surv.equipped()
	if w.boat:
		if w.boat.on:
			if w.boat._land_ahead() != null or not RANGED.has(eq): w.boat.act(); return
		elif w.boat.near_boat(global_position) or (w.boat.has_boat() and not w.boat.placed and w.target.get("k", "") in ["water", ""] and w.boat.launch_spot() != null):
			if w.boat.act(): return
	if RANGED.has(eq): return shoot()
	if w.ride and w.ride.riding:
		if w.target.get("k", "") == "": return w.toast("Vom Pferd aus kannst du nur schießen (Bogen, Armbrust, Gewehr). H = absitzen.")
		w.ride.dismount()
	if eq == "rod" and w.fishing: return w.fishing.act()
	var tk: String = w.target.get("k", "")
	if tk == "" and (eq in SWING_AIR or w.creatures.hostile_near(global_position, 3.5)): return start_attack()
	w.interact(self)

## Nahkampf: Schlag in Blickrichtung, trifft alles im Kegel
func start_attack() -> void:
	var w := get_parent()
	if atk_t >= 0.0 or w.player_dead: return
	var eq: String = w.surv.equipped()
	if RANGED.has(eq): return shoot()
	atk_k = eq if WPN.has(eq) else "hand"
	atk_w = WPN[atk_k]; atk_t = 0.0; atk_hit = false
	if not first_person: model_yaw = yaw
	var tg = w.target.get("c", null)
	if tg and is_instance_valid(tg):
		var d: Vector3 = tg.global_position - global_position
		model_yaw = atan2(-d.x, -d.z)
	model.cur = ""; model.play(String(atk_w[2]), 0.08, float(atk_w[5]))
	w.sound.play("swing", global_position + Vector3(0, 1.3, 0), -6.0)

var combo := 0
var _last_hit := -9.0
func _attack_tick(dt: float) -> void:
	var w := get_parent()
	var before := atk_t
	atk_t += dt
	if before < float(atk_w[3]) and atk_t >= float(atk_w[3]) and not atk_hit:
		atk_hit = true
		var fwd := Vector3(-sin(model_yaw), 0, -cos(model_yaw))
		var dmg: float = float(atk_w[0]) * (1.5 if w.surv.buff_t > 0.0 else 1.0)
		if atk_k in ["sword", "sword2", "sword3", "gsword", "wsword"] and w.research.has("smith"): dmg *= 1.5
		# Combo (Web v1.52): dritter Treffer innerhalb 0,95 s nach dem vorigen = Volltreffer ×1,6
		var now := Time.get_ticks_msec() / 1000.0
		combo = combo + 1 if now - _last_hit < 0.95 else 1
		var crit := combo >= 3
		if crit: dmg *= 1.6
		var n: int = w.creatures.hit_cone(global_position, fwd, float(atk_w[1]), dmg, self)
		if n > 0:
			_last_hit = now
			if crit:
				combo = 0
				w.ui.hitmark(true); w.hitstop(0.09); shake(0.25)
				var l := Label3D.new(); l.text = tr("Volltreffer!"); l.font_size = 40; l.fixed_size = true; l.pixel_size = 0.0009
				l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.modulate = Color(1.0, 0.6, 0.2); l.outline_size = 10
				w.add_child(l); l.global_position = global_position + fwd * 1.6 + Vector3(0, 2.1, 0)
				var tw := w.create_tween(); tw.tween_property(l, "global_position:y", l.global_position.y + 0.8, 0.8); tw.tween_callback(l.queue_free)
		else: combo = 0
		if n > 0:
			shake(0.12)
			if w.surv.DUR.has(atk_k): w.surv.wear(atk_k)
	if atk_t >= float(atk_w[4]): atk_t = -1.0

## Fernwaffen: [Munition, Nachladen s, Tempo m/s, Schaden, Schwerkraft-Anteil, Feuerwaffe, Magazin]
const RANGED := {
	"bow": ["arw", 0.9, 42.0, 16.0, 0.45, false, 1], "xbow": ["arw", 1.8, 62.0, 26.0, 0.25, false, 1],
	"musket": ["pulver", 3.5, 160.0, 48.0, 0.04, true, 1], "rifle": ["patr", 1.3, 190.0, 55.0, 0.03, true, 1],
	"repeat": ["patr", 0.32, 190.0, 40.0, 0.03, true, 8],
}
var mag := {}          # Fernwaffe → Schuss im Magazin (Repetiergewehr)
var reload_t := 0.0
var shot_age := 9.0
var swimming := false

## Fernwaffe abfeuern: Pfeil/Bolzen fliegt sichtbar, Kugel sehr schnell mit Mündungsfeuer und Rauch
func shoot() -> void:
	var w := get_parent()
	var eq: String = w.surv.equipped()
	var rw: Array = RANGED.get(eq, RANGED["bow"])
	if shoot_cd > 0.0 or reload_t > 0.0: return
	var ammo: String = rw[0]
	var magn: int = int(rw[6])
	if magn > 1:
		if int(mag.get(eq, 0)) <= 0:
			var n: int = mini(magn, w.surv.count(ammo))
			if n <= 0: return w.toast("Keine %s! Stell welche her (Tab → Herstellen, Werkbank)." % w.surv.NM.get(ammo, ammo))
			w.surv.inv[ammo] = w.surv.count(ammo) - n; w.surv.changed.emit()
			mag[eq] = n; reload_t = 2.4
			w.sound.play("click2", global_position + Vector3(0, 1.4, 0), -2.0)
			w.toast("Nachladen … (%d Schuss)" % n)
			return
		mag[eq] = int(mag[eq]) - 1
	else:
		if w.surv.count(ammo) <= 0:
			if ammo == "arw": return w.toast("Keine Pfeile! Stell welche her (Tab → Herstellen: 1 Holz, 1 Stein, 1 Faser → 8 Pfeile).")
			return w.toast("Keine %s! Stell welche her (Tab → Herstellen, Werkbank)." % w.surv.NM.get(ammo, ammo))
		w.surv.inv[ammo] = w.surv.count(ammo) - 1; w.surv.changed.emit()
	shoot_cd = float(rw[1]); shot_age = 0.0
	var dir: Vector3 = -cam.global_transform.basis.z
	model_yaw = atan2(-dir.x, -dir.z)
	model.cur = ""; model.play("Pistol_Shoot" if bool(rw[5]) else "Spell_Simple_Shoot", 0.08, 1.4)
	var muzzle := global_position + Vector3(0, 1.45, 0) + dir * 0.9
	if bool(rw[5]):
		w.sound.play("gunshot", muzzle, 2.0, randf_range(0.95, 1.05))
		w.fx_smoke(muzzle)
		var fl := OmniLight3D.new(); fl.light_color = Color(1.0, 0.75, 0.4); fl.light_energy = 6.0; fl.omni_range = 6.0
		w.add_child(fl); fl.global_position = muzzle
		w.get_tree().create_timer(0.06).timeout.connect(fl.queue_free)
		shake(0.18)
	else:
		w.sound.play("cloth", global_position + Vector3(0, 1.4, 0), -3.0, 1.6)
	var a := Arrow.new()
	a.world = w; a.dmg = float(rw[3]); a.grav = float(rw[4]); a.bullet = bool(rw[5])
	w.add_child(a)
	a.launch(global_position + Vector3(0, 1.45, 0) + dir * 0.6, dir * float(rw[2]))

class Arrow extends MeshInstance3D:
	var world
	var vel := Vector3.ZERO
	var life := 4.0
	var stuck := false
	var dmg := 16.0
	var grav := 0.45
	var bullet := false
	func launch(p: Vector3, v: Vector3) -> void:
		var cm := CylinderMesh.new(); cm.top_radius = 0.012; cm.bottom_radius = 0.012; cm.height = 0.75
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.55, 0.4, 0.25); cm.material = m
		if bullet:
			# Leuchtspur: kurzer heller Strich
			cm.top_radius = 0.008; cm.bottom_radius = 0.008; cm.height = 1.6
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(1.0, 0.85, 0.5)
			life = 1.2
		mesh = cm; global_position = p; vel = v; _orient()
	func _orient() -> void:
		if vel.length() > 0.1: look_at(global_position + vel, Vector3.UP); rotate_object_local(Vector3.RIGHT, PI / 2)
	func _physics_process(dt: float) -> void:
		life -= dt
		if life <= 0.0: queue_free(); return
		if stuck: return
		var steps := 3 if not bullet else 10
		for i in steps:
			vel.y -= 9.8 * grav * dt / steps
			global_position += vel * dt / steps
			var c = world.creatures.hit_point(global_position, 0.45 if bullet else 0.35)
			if c:
				c.take_damage(dmg * (1.5 if world.surv.buff_t > 0.0 else 1.0), world.player)
				if bullet: world.fx_hit(global_position, Color(0.6, 0.05, 0.05))
				queue_free(); return
			if global_position.y < world.h(global_position.x, global_position.z):
				if bullet:
					world.fx_hit(global_position, Color(0.45, 0.38, 0.3)); queue_free(); return
				stuck = true; life = 12.0; return
		_orient()

func shake(t: float) -> void:
	if get_parent().opt_shake: shake_t = maxf(shake_t, t)

## Schlagen (Baum mit Axt, Felsen mit Spitzhacke): an die Trefferstelle rücken, Animation, Treffer bei 75 %
func start_swing(kind: String, i: int, t: Transform3D) -> void:
	chop_tree = i; chop_kind = kind; chop_phase = 0.0
	var o := t.origin
	model_yaw = atan2(-(o.x - global_position.x), -(o.z - global_position.z))
	var sc := t.basis.get_scale().x
	var sd: float = (0.55 * sc + 0.7) if kind == "tree" else (0.45 * sc + 0.75)
	var flat := Vector3(global_position.x - o.x, 0, global_position.z - o.z)
	chop_spot = Vector3(o.x, global_position.y, o.z) + flat.normalized() * sd
	model.play("TreeChopping", 0.15)

## Sammeln mit der Hand (Kiesel, Pilze, Beeren, Gras) oder Trinken am Ufer
func start_gather(kind: String, i: int) -> void:
	gather_kind = kind; gather_i = i; gather_t = 1.1
	var w := get_parent()
	if i >= 0:
		var o: Vector3 = w.res[i]["t"].origin
		model_yaw = atan2(-(o.x - global_position.x), -(o.z - global_position.z))
	model.play("Farm_Harvest" if kind != "water" else "Crouch_Idle", 0.15)

## Axt: handgebaut mit Village-Kit-Texturen (scripts/axe.gd)
## Waffen in der Hand: Schwert aus dem Requisiten-Kit, eingefärbt je Material
func _weapon(t: String) -> Node3D:
	return load("res://scripts/weapons.gd").make(t)

## Gewehr: Lauf (Metall) + Schaft (Holz), Muskete länger
func _gun(t: String) -> Node3D:
	var root := Node3D.new()
	var metal := StandardMaterial3D.new(); metal.albedo_color = Color(0.22, 0.22, 0.24); metal.metallic = 0.8; metal.roughness = 0.35
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color(0.42, 0.25, 0.13); wood.roughness = 0.6
	var L := 1.15 if t == "musket" else 0.95
	var barrel := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.016; cm.bottom_radius = 0.02; cm.height = L; cm.material = metal
	barrel.mesh = cm; barrel.rotation_degrees = Vector3(90, 0, 0); barrel.position = Vector3(0, 0.03, -L * 0.35); root.add_child(barrel)
	var stock := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.05, 0.1, 0.5); bm.material = wood
	stock.mesh = bm; stock.position = Vector3(0, -0.02, 0.22); root.add_child(stock)
	var fore := MeshInstance3D.new(); var fm := BoxMesh.new(); fm.size = Vector3(0.045, 0.05, L * 0.55); fm.material = wood
	fore.mesh = fm; fore.position = Vector3(0, 0.0, -L * 0.2); root.add_child(fore)
	if t == "repeat":
		var magz := MeshInstance3D.new(); var mm := BoxMesh.new(); mm.size = Vector3(0.035, 0.12, 0.08); mm.material = metal
		magz.mesh = mm; magz.position = Vector3(0, -0.08, 0.0); root.add_child(magz)
	root.rotation_degrees = Vector3(0, 0, 0)
	return root

## Armbrust: Schaft + quer liegender Bogen
func _xbow() -> Node3D:
	var root := Node3D.new()
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color(0.45, 0.3, 0.17)
	var st := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.06, 0.07, 0.7); bm.material = wood
	st.mesh = bm; root.add_child(st)
	var arc := MeshInstance3D.new(); var am := BoxMesh.new(); am.size = Vector3(0.7, 0.04, 0.05); am.material = wood
	arc.mesh = am; arc.position = Vector3(0, 0.03, -0.3); root.add_child(arc)
	return root

## Fackel: Stab mit glühendem Kopf und Licht
func _torch() -> Node3D:
	var root := Node3D.new()
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color(0.4, 0.26, 0.14)
	var st := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.03; cm.bottom_radius = 0.025; cm.height = 0.6; cm.material = wood
	st.mesh = cm; st.position = Vector3(0, 0.25, 0); root.add_child(st)
	var wrap := MeshInstance3D.new(); var wm := CylinderMesh.new(); wm.top_radius = 0.045; wm.bottom_radius = 0.035; wm.height = 0.12
	var wmat := StandardMaterial3D.new(); wmat.albedo_color = Color(0.22, 0.15, 0.1); wm.material = wmat; wrap.mesh = wm; wrap.position = Vector3(0, 0.55, 0); root.add_child(wrap)
	root.add_child(flame(Vector3(0, 0.63, 0), 1.0))
	var l := OmniLight3D.new(); l.light_color = Color(1, 0.62, 0.3); l.light_energy = 1.2; l.omni_range = 6.0; l.position = Vector3(0, 0.7, 0); root.add_child(l)
	return root

## Angel: langer dünner Stock
func _rod() -> Node3D:
	var root := Node3D.new()
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color(0.55, 0.4, 0.22)
	var r := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.008; cm.bottom_radius = 0.02; cm.height = 1.9; cm.material = wood
	r.mesh = cm; r.position = Vector3(0, 0.85, 0); root.add_child(r)
	root.set_meta("tip", Vector3(0, 1.8, 0))
	return root

## Einfacher Bogen: gebogener Holzstab aus Segmenten + Sehne
func _bow() -> Node3D:
	var root := Node3D.new()
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color(0.45, 0.3, 0.17); wood.roughness = 0.8
	var n := 9
	for i in n:
		var t0 := (float(i) / n - 0.5) * 1.6; var t1 := (float(i + 1) / n - 0.5) * 1.6
		var p0 := Vector3(0, sin(t0) * 0.62, (cos(t0) - 1.0) * 0.32); var p1 := Vector3(0, sin(t1) * 0.62, (cos(t1) - 1.0) * 0.32)
		var seg := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.016; cm.bottom_radius = 0.016; cm.height = p0.distance_to(p1) + 0.01
		cm.material = wood; seg.mesh = cm; seg.position = (p0 + p1) * 0.5
		seg.look_at_from_position(seg.position, p1, Vector3.FORWARD); seg.rotate_object_local(Vector3.RIGHT, PI / 2)
		root.add_child(seg)
	var st := MeshInstance3D.new(); var sm := CylinderMesh.new(); sm.top_radius = 0.003; sm.bottom_radius = 0.003; sm.height = sin(0.8) * 1.24
	var sw := StandardMaterial3D.new(); sw.albedo_color = Color(0.9, 0.88, 0.8); sm.material = sw; st.mesh = sm
	st.position = Vector3(0, 0, (cos(0.8) - 1.0) * 0.32); root.add_child(st)
	return root

func _make_axe() -> Node3D:
	var n: Node3D = AxeScript.make()
	n.position = AXE_POS; n.rotation_degrees = AXE_ROT
	return n

const AxeScript := preload("res://scripts/axe.gd")
const AXE_POS := Vector3(0.0, -0.09, 0.02)   # Hand greift unten am Stiel
const AXE_ROT := Vector3(0, 0, 0)            # getestet: Stiel verlängert beim Aufprall die Arme

func set_first_person(on: bool) -> void:
	first_person = on
	# Ego-Sicht: Figur unsichtbar, wirft aber weiter Schatten
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_vm_build()

## Ego-Sicht wie im Web: klobige Comic-Hand mit dem Werkzeug unten rechts im Bild
var _vm: Node3D
var _vm_t := 0.0
func _vm_build() -> void:
	if _vm: _vm.queue_free(); _vm = null
	if not first_person or cam == null: return
	_vm = Node3D.new(); cam.add_child(_vm)
	var mat := func(c: Color, rough := 0.85) -> StandardMaterial3D:
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; return m
	var skin: StandardMaterial3D = mat.call(Color8(0xd6, 0xa3, 0x7c), 0.7)
	var cloth: StandardMaterial3D = mat.call(Color(0.30, 0.36, 0.22))
	var cuff: StandardMaterial3D = mat.call(Color(0.36, 0.25, 0.15))
	var add := func(mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
		var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = m; mi.position = pos; mi.rotation = rot; _vm.add_child(mi); return mi
	# Unterarm im Ärmel: kommt schräg von rechts unten aus dem Bild, endet mit Stulpe am Handgelenk
	var arm_dir := Vector3(0.38, -0.42, 0.82).normalized()
	var sl := CylinderMesh.new(); sl.top_radius = 0.034; sl.bottom_radius = 0.046; sl.height = 0.34; sl.radial_segments = 14
	add.call(sl, cloth, arm_dir * 0.21, _rot_to(arm_dir))
	var cf := CylinderMesh.new(); cf.top_radius = 0.037; cf.bottom_radius = 0.037; cf.height = 0.035; cf.radial_segments = 14
	add.call(cf, cuff, arm_dir * 0.05, _rot_to(arm_dir))
	# Faust: Handballen + 4 gekrümmte Finger + Daumen (Kapseln → weiche Formen statt Würfel)
	var palm := CapsuleMesh.new(); palm.radius = 0.03; palm.height = 0.085; palm.radial_segments = 12
	add.call(palm, skin, Vector3(0, -0.005, 0.0), Vector3(0, 0, PI / 2))
	for k in 4:
		var fg := CapsuleMesh.new(); fg.radius = 0.0125; fg.height = 0.048; fg.radial_segments = 8
		add.call(fg, skin, Vector3(-0.03 + k * 0.02, 0.005 - absf(k - 1.5) * 0.003, -0.03), Vector3(PI / 2 - 0.35, 0, 0))
	var th := CapsuleMesh.new(); th.radius = 0.013; th.height = 0.05; th.radial_segments = 8
	add.call(th, skin, Vector3(-0.042, 0.022, -0.012), Vector3(0.2, 0, -0.9))
	if _tool_node:
		var t := _tool_node.duplicate() as Node3D
		t.transform = Transform3D.IDENTITY
		var hold := Node3D.new(); _vm.add_child(hold); hold.add_child(t)
		_vm_orient(hold, t)
	for mi in _vm.find_children("*", "GeometryInstance3D", true, false): (mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vm_tick(0.0, 0.0)

## Basis, die die Y-Achse (Zylinder/Kapsel) auf dir dreht
func _rot_to(dir: Vector3) -> Vector3:
	return Basis(Quaternion(Vector3.UP, dir.normalized())).get_euler()

## Werkzeug/Waffe in der Ego-Hand ausrichten: Griff in der Faust, Spitze/Klinge nach oben-vorn,
## Kopf (Axt/Hacke) nach vorn; Gewehre zeigen nach vorn. Länge auf ~0,5 m normiert.
func _vm_orient(hold: Node3D, t: Node3D) -> void:
	var bb := AABB(); var first := true
	for mi in t.find_children("*", "GeometryInstance3D", true, false):
		if mi is GPUParticles3D or mi is CPUParticles3D: continue
		var gi := mi as GeometryInstance3D
		var xf: Transform3D = t.global_transform.affine_inverse() * gi.global_transform if t.is_inside_tree() else _rel_xf(t, gi)
		var b: AABB = xf * gi.get_aabb()
		bb = b if first else bb.merge(b); first = false
	if first: return
	var ext := bb.size
	var ax := 0 if ext.x >= ext.y and ext.x >= ext.z else (1 if ext.y >= ext.z else 2)
	var tip_s := 1.0 if (bb.end[ax] > -bb.position[ax]) else -1.0     # Spitze = weiter vom Griff (Ursprung) entfernte Seite
	if tool_kind == "torch": tip_s = 1.0 if ax == 1 else tip_s
	var ax2 := (ax + 1) % 3 if ext[(ax + 1) % 3] >= ext[(ax + 2) % 3] else (ax + 2) % 3
	var head_s := 1.0 if (bb.end[ax2] > -bb.position[ax2]) else -1.0
	var la := Vector3.ZERO; la[ax] = tip_s
	var lb := Vector3.ZERO; lb[ax2] = head_s
	var gun := tool_kind in ["musket", "rifle", "repeat", "xbow", "rod"]
	var d_tip := Vector3(-0.08, 0.05, -1.0).normalized() if gun else Vector3(-0.3, 0.85, -0.65).normalized()
	var d_head := Vector3(0, 1, 0) if gun else (Vector3(-1, 0, -0.2) if tool_kind == "bow" else Vector3(0, 0.35, -1.0))
	d_head = (d_head - d_tip * d_head.dot(d_tip)).normalized()
	var src := Basis(la, lb, la.cross(lb)); var dst := Basis(d_tip, d_head, d_tip.cross(d_head))
	var L: float = ext[ax]
	var sc: float = clampf((0.6 if gun else 0.4) / maxf(L, 0.05), 0.2, 1.6)
	var B: Basis = (dst * src.inverse()).scaled(Vector3.ONE * sc)
	# Griffpunkt: Achsenmitte quer, längs 15 % vom unteren Ende (bei Gewehren: Schaftmitte)
	var grip := bb.get_center()
	grip[ax] = (bb.position[ax] if tip_s > 0 else bb.end[ax]) + tip_s * L * (0.35 if gun else 0.15)
	t.transform = Transform3D(B, -(B * grip))
	hold.position = Vector3(0, 0.0, -0.01)

func _rel_xf(root: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY; var c: Node = n
	while c and c != root:
		if c is Node3D: xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf

## Hand wippt beim Laufen und schwingt bei Axt, Schwert, Ernte
func _vm_tick(dt: float, hs: float) -> void:
	if _vm == null: return
	_vm_t += dt * (2.0 + hs * 2.2)
	var bob := sin(_vm_t) * 0.012 * minf(hs, 4.0)
	var sw := 0.0
	if model.cur in ["chop", "sword", "punch", "farm", "fix", "interact"] and model.anim.current_animation_length > 0.0:
		sw = sin(clampf(model.anim.current_animation_position / model.anim.current_animation_length, 0, 1) * PI)
	_vm.position = Vector3(0.31, -0.22 + bob - sw * 0.06, -0.48 - sw * 0.12)
	_vm.rotation = Vector3(-sw * 1.3, 0.1 + sw * 0.25, sw * 0.3)

func _physics_process(dt: float) -> void:
	var wd := get_parent()
	if wd.player_dead:
		velocity = Vector3(0, velocity.y - 14.0 * dt, 0); move_and_slide(); update_cam(dt); return
	shoot_cd = maxf(0.0, shoot_cd - dt); shake_t = maxf(0.0, shake_t - dt); shot_age += dt
	# Sicherheitsnetz: unter das Gelände gerutscht (Teleport in einen Hang, Jolt schiebt dann nicht hoch) → zurück nach oben
	if (wd.caves == null or wd.caves.current < 0):
		var gy: float = wd.h(global_position.x, global_position.z)
		if global_position.y < gy - 1.2 and gy > wd.WATER_H - 3.0:
			global_position.y = gy + 0.3; velocity.y = 0.0
	if reload_t > 0.0:
		reload_t -= dt
	if atk_t >= 0.0: _attack_tick(dt)
	blocking = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and (wd.surv.owns("shield") or wd.surv.owns("shield2")) and wd.build.ghost == null and not wd.ui.open
	if wd.touch and wd.touch.on: blocking = wd.touch.block and (wd.surv.owns("shield") or wd.surv.owns("shield2"))
	# Bewegung relativ zur Blickrichtung der Kamera
	var inp := Input.get_vector("move_l", "move_r", "move_f", "move_b")
	var basis_y := Basis(Vector3.UP, yaw)
	var dir := (basis_y * Vector3(inp.x, 0, inp.y))
	if dir.length() > 1.0: dir = dir.normalized()
	var w := get_parent()
	if w.ui and w.ui.open: inp = Vector2.ZERO; dir = Vector3.ZERO
	if w.boat and w.boat.on:
		w.boat.move(self, dir, Input.is_key_pressed(KEY_SHIFT) or (w.touch != null and w.touch.sprint), dt)
		update_cam(dt)
		return
	var spd := JOG
	var sv = w.surv
	var tc = w.touch
	var sprinting: bool = (Input.is_key_pressed(KEY_SHIFT) or (tc != null and tc.sprint)) and dir.length() > 0.1 and sv != null and sv.sta > 1.0
	var rd = w.ride
	var on_horse: bool = rd != null and rd.riding
	if sprinting: spd = SPRINT
	elif Input.is_key_pressed(KEY_CTRL): spd = WALK
	if on_horse: spd = rd.speed(sprinting)
	elif sv: spd *= sv.load_factor()   # zu schwer beladen → langsamer
	if sv: sv.sta = clampf(sv.sta + (-14.0 * (0.25 if on_horse else 1.0) if sprinting else 9.0) * dt, 0.0, 100.0)
	if atk_t >= 0.0 or blocking: spd *= 0.35
	if gather_t > 0.0:
		spd = 0.0
		var before := gather_t
		gather_t -= dt
		if before > 0.45 and gather_t <= 0.45: w.gather_done(gather_kind, gather_i)
		if gather_t <= 0.0: gather_t = 0.0
	# Schwimmen: im tiefen Wasser treibt man oben, langsamer, kostet Ausdauer
	var wy: float = w.WATER_H
	swimming = w.h(global_position.x, global_position.z) < wy - 1.15 and (w.caves == null or w.caves.current < 0)
	if swimming:
		spd = minf(spd, 2.6)
		if sv: sv.sta = clampf(sv.sta - 4.0 * dt, 0.0, 100.0)
	velocity.x = move_toward(velocity.x, dir.x * spd, 30.0 * dt)
	velocity.z = move_toward(velocity.z, dir.z * spd, 30.0 * dt)
	# Schwimm-Animation liegt waagrecht auf Höhe des Ursprungs → Ursprung knapp unter der Oberfläche
	if swimming and global_position.y < wy - 0.6:
		velocity.y = minf(maxf(velocity.y, 0.0) + 8.0 * dt, 2.5)
		air_t = 0.0
	elif swimming and global_position.y <= wy - 0.4:
		velocity.y = 0.0; air_t = 0.0
	elif is_on_floor():
		air_t = 0.0
		if Input.is_key_pressed(KEY_SPACE) or (tc != null and tc.jump): velocity.y = 5.2
	else:
		velocity.y -= 14.0 * dt; air_t += dt
	if chop_tree >= 0:
		if inp.length() > 0.2 or not is_on_floor(): chop_tree = -1      # Weglaufen bricht ab
		else:
			var to := chop_spot - global_position; to.y = 0
			velocity.x = to.x * 6.0; velocity.z = to.z * 6.0                # weich an die Schlagposition rücken
			var ln := model.anim.current_animation_length
			var ph := model.anim.current_animation_position / maxf(ln, 0.01)
			if chop_phase < 0.75 and ph >= 0.75:                          # Moment des Aufpralls (getestet)
				if chop_kind == "tree":
					w.chop_hit(chop_tree, global_position)
					if not w.trees[chop_tree]["alive"]: chop_tree = -1
				elif chop_kind == "ore":
					if not w.caves.vein_hit(chop_tree, global_position): chop_tree = -1
				else:
					w.rock_hit(chop_tree, global_position)
					if not w.res[chop_tree]["alive"]: chop_tree = -1
				if chop_tree >= 0 and not w.surv.owns("axe" if chop_kind == "tree" else "pick"): chop_tree = -1   # Werkzeug zerbrochen
			chop_phase = ph
	move_and_slide()
	_animate(dt, dir)
	_vm_tick(dt, Vector2(velocity.x, velocity.z).length())
	update_cam(dt)

func _animate(dt: float, dir: Vector3) -> void:
	var hs := Vector2(velocity.x, velocity.z).length()
	# Figur dreht sich weich in Laufrichtung (Ego-Sicht: immer in Blickrichtung)
	if first_person: model_yaw = yaw
	elif hs > 0.3: model_yaw = lerp_angle(model_yaw, atan2(-velocity.x, -velocity.z), clampf(dt * 10.0, 0.0, 1.0))
	model.rotation.y = model_yaw + PI       # Quaternius-Figuren schauen nach +Z
	if chop_tree >= 0 or gather_t > 0.0 or atk_t >= 0.0 or shot_age < 0.35: model.rotation.y = model_yaw + PI; return
	if blocking: model_yaw = yaw; model.rotation.y = model_yaw + PI; model.play("Sword_Block", 0.15); return
	var rd = get_parent().ride
	if rd and rd.riding:
		rd.animate(hs, model_yaw); model.play("Driving", 0.25); return
	var fs = get_parent().fishing
	if fs and fs.state != "" and hs < 0.3: model_yaw = yaw; model.rotation.y = model_yaw + PI; model.play("Idle_Torch", 0.25); return
	if swimming: model.play("Swim_Fwd" if hs > 0.3 else "Swim_Idle", 0.25); return
	if air_t > 0.15: model.play("Jump", 0.15)
	elif hs < 0.3: model.play("Idle", 0.25)
	elif hs < 2.6: model.play("Walk", 0.2, hs / 1.5)
	elif hs < 5.6: model.play("Jog_Fwd", 0.2, hs / 4.0)
	else: model.play("Sprint", 0.2, hs / 7.0)

## Kamera: Ego = Augenhöhe; Schulter = hinter/über der rechten Schulter, rückt bei Hindernissen heran
func update_cam(dt := 0.016) -> void:
	var rot := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	if first_person:
		cam.global_transform = Transform3D(rot, global_position + Vector3(0, 1.62, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.12))
		return
	var pivot := global_position + Basis(Vector3.UP, yaw) * Vector3(SHOULDER.x, SHOULDER.y, 0)
	var want := pivot + rot * Vector3(0, 0, cam_dist)
	var q := PhysicsRayQueryParameters3D.create(pivot, want, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit: want = pivot + (want - pivot).normalized() * maxf(pivot.distance_to(hit.position) - 0.25, 0.4)
	if shake_t > 0.0: want += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake_t * 0.25
	cam.global_transform = Transform3D(rot, want)


## Flackernde Flamme (weiche additive Partikel + glühender Kern) – Fackel, Laternen
static func flame(pos: Vector3, size := 1.0) -> Node3D:
	var n := Node3D.new(); n.position = pos
	var core := MeshInstance3D.new(); var cm := SphereMesh.new(); cm.radius = 0.035 * size; cm.height = 0.09 * size; core.mesh = cm
	var km := StandardMaterial3D.new(); km.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; km.albedo_color = Color(1.0, 0.85, 0.45); core.material_override = km
	n.add_child(core)
	var fire := GPUParticles3D.new(); fire.amount = 26; fire.lifetime = 0.55; fire.local_coords = false
	var pm := ParticleProcessMaterial.new(); pm.direction = Vector3.UP; pm.spread = 12.0
	pm.initial_velocity_min = 0.35 * size; pm.initial_velocity_max = 0.7 * size; pm.gravity = Vector3(0, 0.8, 0)
	pm.scale_min = 0.7; pm.scale_max = 1.1
	var sc := Curve.new(); sc.add_point(Vector2(0, 0.6)); sc.add_point(Vector2(0.25, 1.0)); sc.add_point(Vector2(1, 0.0)); var ct := CurveTexture.new(); ct.curve = sc; pm.scale_curve = ct
	var gr := Gradient.new(); gr.set_color(0, Color(1.0, 0.75, 0.3, 1.0)); gr.set_color(1, Color(0.9, 0.2, 0.05, 0.0)); gr.add_point(0.4, Color(1.0, 0.45, 0.1, 0.9))
	var gt := GradientTexture1D.new(); gt.gradient = gr; pm.color_ramp = gt
	fire.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(0.13, 0.17) * size
	var fm := StandardMaterial3D.new(); fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; fm.vertex_color_use_as_albedo = true
	var rt := GradientTexture2D.new(); rt.fill = GradientTexture2D.FILL_RADIAL; rt.fill_from = Vector2(0.5, 0.5); rt.fill_to = Vector2(0.5, 0.0)
	var rg := Gradient.new(); rg.set_color(0, Color(1, 1, 1, 1)); rg.set_color(1, Color(1, 1, 1, 0)); rt.gradient = rg
	fm.albedo_texture = rt; q.material = fm; fire.draw_pass_1 = q
	n.add_child(fire)
	return n
