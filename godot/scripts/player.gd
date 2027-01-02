extends CharacterBody3D
## Spieler: Schulterkamera (Standard) oder Ego-Sicht (Taste V).
## WASD laufen · Shift rennen · Strg langsam gehen · Leertaste springen · Maus umsehen

var yaw := 0.0
var pitch := -0.15
var first_person := false  # Standard: Kamera von hinten (3.16); V/Kamera-Knopf = Ego-Sicht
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
var cine_t := 0.0                        # Zwischensequenz (leises Ausschalten): keine Steuerung
var cine_cam := false
var cine_eye := Vector3.INF               # Zwischensequenz: feste Kamera (Auge, Ziel)
var cine_at := Vector3.ZERO
var cam_dist := 3.6                     # gewünschter Abstand draußen (Mausrad 1,4–6 m)

const SHOULDER := Vector3(0.95, 1.62, 0.0)   # Schulterpunkt rechts über dem Kopf; bei 0,45 verdeckte die eigene Figur den Gegner davor (02.01.)
var _sx := 0.95   # seitlicher Abstand gerade, an Wänden kleiner
const SHOULDER_IN := Vector3(0.3, 1.5, 0.0)   # drinnen: näher an den Kopf
var _cd := 3.6               # geglätteter Kamera-Abstand
var _indoor := false         # in einem Haus / unter einer Decke
var _room_d := 3.0           # drinnen erlaubter Abstand (aus der Raumgröße)
var _ceil := 1e9             # Deckenhöhe über dem Kopf (Weltkoordinate)
var _cam_scan_t := 0.0
var _faded := {}             # Haus → Durchsichtigkeit 0..0,8
var _self_t := 0.0
var _cam_ball := SphereShape3D.new()
const WALK := 1.9
const JOG := 4.2
const SPRINT := 7.2

const Outfits := preload("res://scripts/outfits.gd")
var look: Dictionary
var role_i := 0

func setup(c: Camera3D, lk: Dictionary) -> void:
	collision_mask |= 2   # Möbel (Ebene 2): Spieler stößt an, Kamera-Kugel prüft nur Ebene 1
	_cam_ball.radius = 0.22
	cam = c
	floor_max_angle = deg_to_rad(57.0 if Models.vox else 50.0)   # Haustreppen 44°; Würfelwelt: 1-Block-Stufen geben in der Höhenkarte schräge Dreiecke bis 54,7°
	look = lk
	var cf := ConfigFile.new()   # zuletzt gewählte Sicht (Ich-Sicht / von hinten) gilt auch nach dem Neustart
	if cf.load("user://settings.cfg") == OK: first_person = bool(cf.get_value("view", "fp", first_person))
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
	for h in [["hand_r", "Hand"], ["lowerarm_l", "HandL"]]: var ba := BoneAttachment3D.new(); ba.bone_name = h[0]; ba.name = h[1]; model.skel.add_child(ba)
	_ruecken_k = ""
	var t := tool_kind; tool_kind = "-"; set_tool(t)
	if first_person: set_first_person(true)

func _neu(t: String) -> Node3D:
	if t == "axe": return AxeScript.make()
	if t == "pick": return AxeScript.make_pick()
	if t in ["wsword", "sword", "sword2", "sword3", "knife", "spear", "club", "gsword", "ham", "whammer", "spade"]: return _weapon(t)
	if t == "bow": return _bow()
	if t in ["musket", "rifle", "repeat"]: return _gun(t)
	if t == "xbow": return _xbow()
	if t == "rod": return _rod()
	if t == "torch": return _torch()
	return null
## Würfelmodelle schon beim Laden bauen, sonst stockt der erste Griff zu jeder Waffe
func vorwaermen(ts: Array) -> void:
	for t in ts:
		var n := _neu(t)
		if n: Weapons.hold(n, t); n.free()

## Werkzeug in der Hand zeigen (Axt, Spitzhacke; Hand/Hammer vorerst ohne Modell)
func set_tool(t: String) -> void:
	if t == tool_kind: return
	tool_kind = t
	if _tool_node and is_instance_valid(_tool_node): _tool_node.queue_free()
	_tool_node = null
	if t in ["kiste", "bucket"]:   # Mithelfen im Dorf: mit beiden Händen vor dem Bauch, bleibt beim Gehen gerade (Maße: fit() liefert Möbel in echter Größe)
		var P = load("res://scripts/pieces.gd"); _tool_node = P.fit(P.PR + ("Crate_Wooden.gltf" if t == "kiste" else "Bucket_Wooden_1.gltf"), 0.46, 0.46)
		_tool_node.scale = Vector3.ONE * (0.58 if t == "kiste" else 0.8)
		_tool_node.position = Vector3(0, 0.74 if t == "kiste" else 0.72, 0.36 if t == "kiste" else 0.32); model.add_child(_tool_node)
		if first_person: set_first_person(true)
		return
	var ba := model.skel.get_node_or_null("HandL" if t == "bow" else "Hand")
	if ba == null: return
	_tool_node = _neu(t)
	if _tool_node:
		Weapons.hold(_tool_node, t)   # gemeinsamer Griff für alle Figuren (weapons.gd)
		ba.add_child(_tool_node)
		if model.has_method("item_neu"): model.item_neu(_tool_node)
	if first_person: set_first_person(true)

func cycle_outfit() -> void:
	var names: Array = Outfits.ROLES.keys()
	role_i = (role_i + 1) % names.size()
	_build_model(Outfits.role(names[role_i], look))
	var w := get_parent()
	if w and w.has_method("toast"): w.toast("Outfit: " + String(names[role_i]))

func _unhandled_input(e: InputEvent) -> void:
	_just_captured = false
	if (get_parent().ui and get_parent().ui.open) or (get_parent().map and get_parent().map.visible): return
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
		if e.keycode == KEY_V: toggle_view()
		if e.keycode == KEY_C and get_parent().stealth: get_parent().stealth.toggle()
		if e.keycode == KEY_O: cycle_outfit()
		var fz = get_parent().laufbahn.feldzug if get_parent().laufbahn else null
		if e.keycode == KEY_G and fz and fz.marsch(): fz.auto_an(not fz.auto)
		if e.keycode == KEY_N and fz and fz.marsch(): fz.L_vs().ueberspringen()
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
	"sword": [18.0, 2.1, "Sword_Regular_A", 0.32, 0.75, 1.3], "spear": [15.0, 2.9, "Spear_Thrust", 0.42, 0.85, 1.2],
	"sword2": [30.0, 2.1, "Sword_Regular_A", 0.32, 0.75, 1.3], "sword3": [38.0, 2.2, "Sword_Regular_A", 0.32, 0.75, 1.3], "gsword": [34.0, 2.3, "Sword_Heavy_Combo", 0.55, 1.25, 1.2],
	"whammer": [30.0, 2.0, "Sword_Attack", 0.55, 1.2, 1.0],
}
const SWING_AIR := ["wsword", "sword", "club", "spear", "sword2", "sword3", "gsword", "whammer", "knife"]
var atk_t := -1.0
var atk_hit := false
var atk_w: Array = []
var atk_k := ""
var blocking := false
var _shield_k := ""          # sichtbarer Schild am linken Unterarm (wie bei den NPCs)
var shoot_cd := 0.0
var shake_t := 0.0

func _act() -> void:
	var w := get_parent()
	if atk_t >= 0.0: return start_attack()   # merkt sich den nächsten Schlag
	if w.player_dead or chop_tree >= 0 or gather_t > 0.0: return
	var eq: String = w.surv.equipped()
	if w.fahrt and w.fahrt.an(): return w.fahrt.menue()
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
	if w.player_dead: return
	if atk_t >= 0.0:   # zu früh gedrückt: nicht verschlucken, sondern gleich nach diesem Schlag ausführen
		if atk_t > float(atk_w[4]) * 0.3: atk_merk = true
		return
	var eq: String = w.surv.equipped()
	if RANGED.has(eq): return shoot()
	if w.fahrt and w.fahrt.an(): return
	atk_k = eq if WPN.has(eq) else "hand"
	atk_w = WPN[atk_k]; atk_t = 0.0; atk_hit = false; atk_merk = false
	# Hiebe wechseln rechts/links, der dritte nach zwei Treffern kommt von oben (Volltreffer)
	hieb_n = 2 if combo >= 2 and w.clock - _last_hit < _combo_zeit() else (1 if hieb_n == 0 and w.clock - _hieb_zeit < 1.6 else 0)
	_hieb_zeit = w.clock; _hieb_von = _vm.transform.orthonormalized() if _vm and is_instance_valid(_vm) else Transform3D()
	if not first_person: model_yaw = yaw
	var tg = w.target.get("c", null)
	if tg and is_instance_valid(tg):
		var d: Vector3 = tg.global_position - global_position
		model_yaw = atan2(-d.x, -d.z)
	var an := String(atk_w[2])
	if an == "Spear_Thrust":   # eigener Clip, erst beim Gebrauch erzeugt; andere Skelette hauen wie mit dem Schwert
		load("res://scripts/pk_anim.gd").install(model)
		if not (model.anim and model.anim.has_animation("spear_stoss")): an = "Sword_Attack"
	var tempo := float(atk_w[5]); var PA = load("res://scripts/pk_anim.gd")
	if an != "Spear_Thrust" and PA.has_clips(model):   # Kombo auch von außen: rechts, Rückhand, von oben; Zweihänder mit beiden Händen
		var eig: String = "Zwei_%d" % hieb_n if atk_k == "gsword" else ["Punch_R", "", "Punch_R"][hieb_n] if atk_k == "hand" else "Hieb_%d" % hieb_n
		if eig != "": an = eig; tempo = PA.TREFF / float(atk_w[3])
	model.cur = ""; model.play(an, 0.08, tempo)
	if not atk_k in VM_SWORDS: w.sound.play("swing", global_position + Vector3(0, 1.3, 0), -6.0)   # Klingen zischen erst beim Durchziehen (_attack_tick)

var atk_merk := false        # nächster Schlag schon gedrückt
var hieb_n := 0              # 0 von rechts, 1 Rückhand, 2 von oben
var _hieb_zeit := -9.0
var _hieb_von := Transform3D()
var krit := false            # laufender Treffer ist ein Volltreffer (creature.take_damage: stärkeres Taumeln)
func _combo_zeit() -> float: return maxf(0.95, float(atk_w[4]) + 0.4) if not atk_w.is_empty() else 0.95   # schwere Waffen brauchen länger als die 0,95 s der Web-Fassung
func _rumms(ms: int, st: float) -> void:   # kurzes Vibrieren auf dem Handy
	if get_parent().opt_shake: Input.vibrate_handheld(ms, st)

var combo := 0
var _last_hit := -9.0
func _attack_tick(dt: float) -> void:
	var w := get_parent()
	var before := atk_t
	atk_t += dt
	var ab: float = float(atk_w[3]) * 0.5
	if atk_k in VM_SWORDS and before < ab and atk_t >= ab: w.sound.play("hieb", global_position + Vector3(0, 1.3, 0), -5.0, 0.82 if atk_k == "gsword" else 1.25 if atk_k == "knife" else 1.0)
	if before < float(atk_w[3]) and atk_t >= float(atk_w[3]) and not atk_hit:
		atk_hit = true
		var fwd := Vector3(-sin(model_yaw), 0, -cos(model_yaw))
		var dmg: float = float(atk_w[0]) * (1.5 if w.surv.buff_t > 0.0 else 1.0) * (w.laufbahn.wert("schaden") if w.laufbahn else 1.0)
		if atk_k in ["sword", "sword2", "sword3", "gsword", "wsword"] and w.research.has("smith"): dmg *= 1.5
		# Combo (Web v1.52): dritter Treffer innerhalb 0,95 s nach dem vorigen = Volltreffer ×1,6
		var now: float = w.clock   # Spielzeit: ein Ruckler reißt die Kombo nicht ab
		combo = combo + 1 if now - _last_hit < _combo_zeit() else 1
		var crit := combo >= 3
		if crit: dmg *= 1.6
		krit = crit
		var n: int = w.creatures.hit_cone(global_position, fwd, float(atk_w[1]), dmg, self)
		krit = false
		if n > 0:
			_last_hit = now; _rumms(40 if crit else 22, 0.9 if crit else 0.5)
			if crit:
				combo = 0
				w.ui.hitmark(true); shake(0.32)
				var l := Label3D.new(); l.text = tr("Volltreffer!"); l.font_size = 40; l.fixed_size = true; l.pixel_size = 0.0009
				l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.modulate = Color(1.0, 0.6, 0.2); l.outline_size = 10
				w.add_child(l); l.global_position = global_position + fwd * 1.6 + (Vector3(-fwd.z, 0, fwd.x) * 0.55 + Vector3(0, 1.45, 0) if first_person else Vector3(0, 2.1, 0))   # Ego: neben dem Gegner statt hinter der Zielanzeige
				var tw := w.create_tween(); tw.tween_property(l, "global_position:y", l.global_position.y + (0.3 if first_person else 0.8), 0.8); tw.tween_callback(l.queue_free)
		else: combo = 0
		if n > 0:
			shake(0.12)
			if w.surv.DUR.has(atk_k): w.surv.wear(atk_k)
	if atk_t >= float(atk_w[4]):
		atk_t = -1.0
		if atk_merk:
			atk_merk = false
			if not (w.ui and w.ui.open): start_attack()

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
	if not first_person:   # Kamera hinter der Schulter: auf den Punkt in der Bildmitte zielen, nicht parallel daneben
		var aim_q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + dir * 90.0, 1, [get_rid()])
		var ah := get_world_3d().direct_space_state.intersect_ray(aim_q)
		var aim_p: Vector3 = ah["position"] if not ah.is_empty() else cam.global_position + dir * 90.0
		dir = (aim_p - (global_position + Vector3(0, 1.45, 0))).normalized()
	model_yaw = atan2(-dir.x, -dir.z)
	model.cur = ""; model.play("Pistol_Shoot" if eq != "bow" else "Bow_Shoot", 0.08, 1.0)
	var muzzle := global_position + Vector3(0, 1.45, 0) + dir * 0.9
	if bool(rw[5]):
		w.sound.play("gunshot", muzzle, 2.0, randf_range(0.95, 1.05))
		if w.stealth: w.stealth.make_noise(40.0)   # Schüsse hört man weit
		w.fx_smoke(muzzle)
		var fl := OmniLight3D.new(); fl.light_color = Color(1.0, 0.75, 0.4); fl.light_energy = 6.0; fl.omni_range = 6.0
		w.add_child(fl); fl.global_position = muzzle
		w.get_tree().create_timer(0.06).timeout.connect(fl.queue_free)
		shake(0.18)
	else:
		w.sound.play("cloth", global_position + Vector3(0, 1.4, 0), -3.0, 1.6)
	var a := Arrow.new()
	a.world = w; a.dmg = float(rw[3]) * (1.3 if eq in ["bow", "xbow"] and w.research.has("hunt") else 1.0); a.grav = float(rw[4]); a.bullet = bool(rw[5])   # Jagdkunst: Bogen +30 %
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
	var tl: int = get_parent().surv.tier_of("axe" if kind == "tree" else "pick")
	model.anim.speed_scale = [1.0, 1.0, 1.5, 2.0][clampi(tl, 0, 3)]   # Eisen 1,5×, Obsidian 2× so schnell

## Sammeln mit der Hand (Kiesel, Pilze, Beeren, Gras) oder Trinken am Ufer
func start_gather(kind: String, i: int) -> void:
	gather_kind = kind; gather_i = i; gather_t = 1.1
	var w := get_parent()
	if i >= 0:
		var o: Vector3 = w.res[i]["t"].origin
		model_yaw = atan2(-(o.x - global_position.x), -(o.z - global_position.z))
	model.play("Farm_Harvest" if kind != "water" else "Crouch_Idle", 0.15)

## Handgriff beim Mithelfen im Dorf (arbeit.gd): Bewegung, Dauer, Blickrichtung, geliehenes Werkzeug
func start_arbeit(clip: String, dauer: float, blick: float, zeug: String) -> void:
	gather_kind = "arbeit"; gather_i = -1; gather_t = dauer; model_yaw = blick
	if zeug != "": set_tool(zeug)
	model.play(clip, 0.15)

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
func _xbow() -> Node3D:   # Armbrust: Schaft mit Kolben, Bolzenrinne, gebogener Eisenbügel, Sehne, Steigbügel, Abzug, eingelegter Bolzen
	var root := Node3D.new()
	var W := load("res://scripts/weapons.gd")
	W._box(root, Vector3(0.05, 0.06, 0.62), "wood", Vector3(0, 0, -0.05))
	W._box(root, Vector3(0.07, 0.11, 0.15), "darkwood", Vector3(0, -0.02, 0.25))
	W._box(root, Vector3(0.02, 0.012, 0.5), "darkwood", Vector3(0, 0.034, -0.08))
	W._box(root, Vector3(0.16, 0.035, 0.045), "iron", Vector3(0, 0.01, -0.34))
	for sx in [-1.0, 1.0]:
		W._box(root, Vector3(0.22, 0.03, 0.035), "iron", Vector3(sx * 0.18, 0.01, -0.3), Vector3(0, -sx * 0.32, 0))   # Enden nach hinten geschwungen
	W._box(root, Vector3(0.56, 0.008, 0.008), "#d9d2bf", Vector3(0, 0.02, -0.262)).set_meta("vox", true)   # Sehne von Spitze zu Spitze
	W._box(root, Vector3(0.09, 0.014, 0.014), "iron", Vector3(0, 0.0, -0.4))
	W._box(root, Vector3(0.014, 0.05, 0.02), "iron", Vector3(0, -0.055, 0.06))
	W._box(root, Vector3(0.012, 0.012, 0.36), "#6b4a2a", Vector3(0, 0.045, -0.12))
	W._box(root, Vector3(0.02, 0.02, 0.04), "steel", Vector3(0, 0.045, -0.32))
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
	sm.top_radius = 0.005; sm.bottom_radius = 0.005; st.set_meta("vox", true)   # Sehne bleibt dünn, nicht als Würfelbrett
	st.position = Vector3(0, 0, (cos(0.8) - 1.0) * 0.32); root.add_child(st)
	return root


const GRIP := {"wsword": 0.14, "sword": 0.15, "sword2": 0.16, "sword3": 0.17, "gsword": 0.26, "knife": 0.16}   # Grifflänge (weapons.gd)
const AxeScript := preload("res://scripts/axe.gd")
const Weapons := preload("res://scripts/weapons.gd")

## Schild in der Nebenhand (Original shOK): nicht weggesteckt, nicht mit Bogen/Zweihänder/Gewehr, nicht zu Pferd
const TWO_HAND := ["bow", "gsword", "xbow", "musket", "rifle", "repeat"]
func sh_ok() -> String:
	var wd := get_parent()
	if wd == null or wd.surv == null or tool_kind in TWO_HAND or (wd.ride and wd.ride.riding): return ""
	return wd.surv.shield_k()

## Sichtbare Kleidung (wear.gd) nach dem Stand im Inventar: Rüstung + Wappenrock, Strohhut, Mantel, Stiefel, Schild auf dem Rücken
const Wear := preload("res://scripts/wear.gd")
func dress() -> void:
	var wd := get_parent()
	if wd == null or wd.surv == null or model == null: return
	var sv = wd.surv
	var back := ""
	if (sv.owns("shield") or sv.owns("shield2")) and not sv.eq["shX"] and sh_ok() == "": back = "shield2" if sv.owns("shield2") else "shield"
	var st := {"arm": sv.arm_e(), "hat": sv.hat_on(), "coat": sv.coat_on(), "boot": sv.boot_on()}
	_ruecken(back)
	if not (wd.laufbahn and wd.laufbahn.an()):   # Kleidung je Fortschritt: Lager = Gestrandet … Stadt = Herrschaft, König (am Thron) = Königreich
		st["z"] = 4 if (wd.realm and wd.realm.rank >= 5) else clampi(wd.settlers.stage if wd.settlers else 0, 0, 3)
	var arms: Dictionary = wd.realm.arms if wd.realm else {}
	var key := str(st) + str(arms)
	if key == _dress_k and model.has_meta("wear_key"): return   # jedes Bild nur vergleichen, neu bauen nur bei Änderung
	_dress_k = key
	if (st["arm"] != "" or int(st.get("z", 0)) >= 3) and wd.realm:
		st["c1"] = wd.realm.my_col(); st["c2"] = wd.realm.ARMS_COL[int(arms.get("c2", 8)) % wd.realm.ARMS_COL.size()]; st["crest"] = wd.realm.arms_tex()
	st["k"] = key
	Wear.apply(model, st)
	st = st.duplicate(); st["shb"] = back; model.set_meta("wear_st", st)   # für die Inventar-Vorschau (equip_ui.gd)
	if first_person: set_first_person(true)   # neue Teile nur als Schatten zeigen, Ärmel der Ego-Hand neu einfärben
var _dress_k := ""
## Schild auf dem Rücken: eigener Knoten, nur ein- und ausgeblendet. Im Körpernetz kostete jeder Wechsel auf Zweihänder oder Bogen
## einen kompletten Neubau der Figur (Besitzer 02.01.: 8–19 FPS beim Waffenwechsel).
var _ruecken_k := ""
func _ruecken(k: String) -> void:
	var n: Node3D = model.skel.get_node_or_null("Ruecken")
	if n: n.visible = k != ""
	if k == "" or k == _ruecken_k: return
	_ruecken_k = k
	if n: model.skel.remove_child(n); n.queue_free()
	var bi: int = model.skel.find_bone("spine003")
	if bi < 0: return
	n = BoneAttachment3D.new(); n.name = "Ruecken"; (n as BoneAttachment3D).bone_name = "spine003"; model.skel.add_child(n)
	var sh: Node3D = Weapons.shield("kite" if k == "shield2" else "round", Color(0.55, 0.56, 0.6) if k == "shield2" else Color(0.5, 0.33, 0.18)); n.add_child(sh)
	var M: Transform3D = model.global_transform.affine_inverse() * model.skel.global_transform * model.skel.get_bone_global_rest(bi)
	sh.transform = M.affine_inverse() * Transform3D(Basis.from_euler(Vector3(0.0, PI, 0.12)).scaled(Vector3.ONE * 0.8), Vector3(0, 0.74, -0.27))
	if first_person: for mi in n.find_children("*", "MeshInstance3D", true, false): (mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Schild am linken Unterarm zeigen, sobald einer im Inventar ist (Eisenschild vor Holzschild)
func _show_shield(k: String) -> void:
	_shield_k = k
	if first_person: _vm_neu()
	var old := model.skel.get_node_or_null("Shield")
	if old: old.queue_free()
	if k == "": return
	var bl := BoneAttachment3D.new(); bl.bone_name = "lowerarm_l"; bl.name = "Shield"; model.skel.add_child(bl)
	var sh: Node3D = Weapons.shield("kite" if k == "shield2" else "round", Color(0.55, 0.56, 0.6) if k == "shield2" else Color(0.5, 0.33, 0.18))
	bl.add_child(Weapons.strap(sh))

## Spieler wechselt die Sicht (V-Taste / Kamera-Knopf): wechseln, merken, kurz anzeigen
func toggle_view() -> void:
	set_first_person(not first_person)
	var cf := ConfigFile.new(); cf.load("user://settings.cfg"); cf.set_value("view", "fp", first_person); cf.save("user://settings.cfg")
	get_parent().toast(tr("Ich-Sicht") if first_person else tr("Sicht von hinten"))

func set_first_person(on: bool) -> void:
	first_person = on
	# Ego-Sicht: Figur unsichtbar, wirft aber weiter Schatten
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_vm_neu()   # Werkzeug-Knoten erst fertig bauen lassen, dann kopieren

## Ego-Sicht wie im Original (HTML: hold/fpHand/fpArmU): Werkzeug in einer „Hand“-Gruppe vor der Kamera rechts unten,
## kleine Faust aus zwei Klötzen (Hautfarbe, Daumen), Unterarm + Ärmel als Zylinder von der Schulter (außerhalb des Bilds)
## bis zur Faust; folgt jedem Schwung. Fernwaffen ohne Arm. Haltung je Art: Schwert, Nahkampfwaffe, Werkzeug.
var _vm: Node3D           # „hold“ (Kameraraum)
var _vm_t := 0.0
var _vm_arm: MeshInstance3D
var _vm_slv: MeshInstance3D
var _vm_hr := Vector3(-0.12, 0.0, 0.0)   # Grundhaltung (HRX, y, HRZ)
var _vm_part := 0.5
var _vm_rng := false
const EgoKampf := preload("res://scripts/ego_kampf.gd")
var _vm_l: Node3D            # Schild mit linker Faust
var _vm_larm: MeshInstance3D
var _vm_lslv: MeshInstance3D
var _vm_spur: MeshInstance3D
var _vm_art := ""            # eigene Hiebe (ego_kampf.ART), "bogen", "gewehr", "faust"; leer = Werkzeug wie im Original
var _vm_r: MeshInstance3D    # rechte Hand an der Sehne (Bogen)
var _vm_pf: Node3D           # aufgelegter Pfeil
var _vm_fd := []             # Sehne: zwei Hälften
var _vm_spitze := 0.6
var _vm_block := 0.0         # Schild gehoben 0…1
var _vm_stoss := 0.0         # Rückstoß im Schild nach einem abgewehrten Treffer
var _vm_zug := Vector2.ZERO  # Hand hängt beim Umschauen leicht nach
var _vm_blick := Vector2.ZERO
var _ego_rot := Vector3.ZERO # Kamera beim Schlag und Wackeln: Nicken, Drehen, Rollen
const VM_SCHULTER_L := Vector3(-0.46, -0.80, 0.02)
func ego_abgewehrt() -> void: _vm_stoss = 1.0; _rumms(45, 0.8)
func _ego_basis() -> Basis: return Basis.from_euler(_ego_rot)
const VM_POS := Vector3(0.3, -0.36, -0.65)    # Original: hold.position
const VM_SHOULDER := Vector3(0.42, -0.8, 0.02) # Original: FV2, Schulter unten rechts außerhalb des Bilds
const VM_SKIN := Color(0.78, 0.56, 0.4)
const VM_FIST_Y := 0.06
const VM_LONG := {"hoe": 0.42, "spade": 0.4, "spear": 0.62}   # Griffhöhe am Stiel in der Ego-Sicht
const VM_VORN := {"hoe": 3.67}   # Drehung um den Stiel, bis der Kopf nach vorn zeigt
const VM_CLOTH := Color(0.27, 0.47, 0.24)
const VM_SWORDS := ["sword", "sword2", "sword3", "gsword", "wsword", "knife"]

var _vm_wartet := false
func _vm_neu() -> void:   # Werkzeug- und Schildwechsel im selben Bild: nur einmal bauen
	if not _vm_wartet: _vm_wartet = true; _vm_build.call_deferred()
func _vm_teile() -> Array: return ([_vm, _vm_arm, _vm_slv, _vm_l, _vm_larm, _vm_lslv, _vm_spur, _vm_r, _vm_pf] + _vm_fd).filter(func(n): return is_instance_valid(n))

func _vm_build() -> void:
	_vm_wartet = false
	for n in _vm_teile(): n.queue_free()   # Arm und Ärmel hängen einzeln an der Kamera, sonst bleiben sie dort (auch in der Sicht von hinten)
	_vm = null; _vm_arm = null; _vm_slv = null; _vm_l = null; _vm_larm = null; _vm_lslv = null; _vm_spur = null; _vm_r = null; _vm_pf = null; _vm_fd = []
	if not first_person or cam == null or model == null: return
	var haut = (model.get_meta("pk_p") as Dictionary).get("skin") if model and model.has_meta("pk_p") else null   # Hautfarbe der eigenen Figur
	if not haut is Color: haut = VM_SKIN
	_vm = vm_hand(tool_kind, _tool_node if _tool_node and is_instance_valid(_tool_node) else null, haut)
	_vm.position = VM_POS; cam.add_child(_vm)
	_vm_hr = _vm.get_meta("hr"); _vm_art = _vm.get_meta("art")
	if _vm.get_meta("arm"):
		var slv := _sleeve(); _vm_part = float(slv[2])
		var rods := vm_arm_meshes(slv, haut)
		_vm_arm = rods[0]; _vm_slv = rods[1]; cam.add_child(_vm_arm); cam.add_child(_vm_slv)
		if _vm_art in ["klinge", "zwei", "kopf"]:   # Länge der Waffe für die Spur
			_vm_spitze = 0.3
			for mi in _vm.find_children("*", "MeshInstance3D", true, false):
				var tf := Transform3D(); var q: Node = mi
				while q != _vm: tf = (q as Node3D).transform * tf; q = q.get_parent()
				_vm_spitze = maxf(_vm_spitze, (tf * (mi as MeshInstance3D).get_aabb()).end.y)
			_vm_spur = EgoKampf.spur(); cam.add_child(_vm_spur)
		if _vm_art == "bogen":
			_vm_r = VoxHand.faust(haut); cam.add_child(_vm_r)
			_vm_pf = EgoKampf.pfeil(); cam.add_child(_vm_pf)
			_vm_fd = [EgoKampf.faden(), EgoKampf.faden()]; for f in _vm_fd: cam.add_child(f)
		if _shield_k != "" and sh_ok() != "" and _vm_art != "faust":   # linker Arm mit Schild
			_vm_l = EgoKampf.schild(_shield_k); cam.add_child(_vm_l)
			var fl := VoxHand.faust(haut); fl.scale = Vector3(-1, 1, 1); fl.rotation.z = PI * 0.5; fl.position = Vector3(0.0, 0.0, 0.02); _vm_l.add_child(fl)
		elif _vm_art == "faust": _vm_l = Node3D.new(); cam.add_child(_vm_l); _vm_l.add_child(links(haut))
		if _vm_l or _vm_art in ["zwei", "bogen", "gewehr"]:
			var rl := vm_arm_meshes(slv, haut); _vm_larm = rl[0]; _vm_lslv = rl[1]; cam.add_child(_vm_larm); cam.add_child(_vm_lslv)
	_vm_tick(0.0, 0.0)
	vm_zeigen(vm_an)

static func links(haut: Color) -> MeshInstance3D: var f := VoxHand.faust(haut); f.scale = Vector3(-1, 1, 1); f.position.x = -f.position.x; return f   # linke Faust = gespiegelte rechte

var vm_an := true   # im Titel/Menü aus; gilt auch für Hände, die erst danach fertig gebaut werden
func vm_zeigen(on: bool) -> void:
	vm_an = on
	for n in _vm_teile(): n.visible = on

## Hand-Gruppe der Ego-Sicht: Werkzeug + Faust; Griffstelle des Werkzeugs (weapons.HOLD) sitzt mitten in der Faust,
## Knauf/Stielende schaut unten heraus. Auch für tools/vmview.gd.
static func vm_hand(k: String, src: Node3D, haut := VM_SKIN) -> Node3D:
	var h := Node3D.new()
	var art: String = EgoKampf.ART.get(k, "bogen" if k in ["bow", "lbow"] else "gewehr" if k in ["xbow", "musket", "rifle", "repeat"] else "faust" if k in ["", "hand"] else "")
	h.set_meta("art", art)
	h.set_meta("hr", Vector3(-0.55, 0.15, 0.32) if k == "torch" else Vector3(-0.12, 0.0, 0.0))
	var trag := k in ["kiste", "bucket"]   # mit beiden Händen von unten getragen: ragt mittig unten ins Bild
	h.set_meta("arm", not trag)
	if art == "bogen": h.add_child(EgoKampf.bogen()); h.add_child(links(haut))
	elif src and art != "faust":
		var t: Node3D = src.duplicate(); t.transform = Transform3D.IDENTITY
		if t.has_meta("ptw"): t.remove_meta("ptw")
		if k == "torch": t.scale = Vector3.ONE * 0.8   # kürzer und nach vorn geneigt: Flamme im Bild
		elif art in ["klinge", "zwei"] and k != "knife": t.scale = Vector3.ONE * 0.72   # flache Seite zur Kamera (Original drehte um 90°, hier stand die Klinge dann hauchdünn hochkant)
		elif k == "whammer": t.scale = Vector3.ONE * 0.84
		elif VM_LONG.has(k): t.scale = Vector3.ONE * (0.72 if k != "spear" else 0.8)   # lange Stiele: weiter oben greifen, damit Blatt/Spitze im Bild ist
		if trag: t.scale = Vector3.ONE * (0.42 if k == "kiste" else 0.6)
		if VM_VORN.has(k): t.rotation.y = float(VM_VORN[k])
		var gy: float = -0.07 if k == "knife" else -0.065 if art == "zwei" else float(VM_LONG[k]) if VM_LONG.has(k) else (float(Weapons.HOLD[k]) if Weapons.HOLD.has(k) else 0.0)
		t.position.y = VM_FIST_Y - gy * t.scale.y   # Griffstelle mitten in der Faust
		if trag: t.position = Vector3(-0.3, -0.34, -0.2)
		if art == "gewehr": t.position = Vector3.ZERO   # Lauf zeigt nach −Z, Oberseite nach +Y
		h.add_child(t)
		if art in ["klinge", "zwei"]: EgoKampf.klinge(t)
	if h.get_meta("arm") and art != "bogen":
		var fa := VoxHand.faust(haut)
		if art == "gewehr":   # beide Hände greifen von unten: rechts am Abzug, links unter dem Schaft
			var um := Basis(Vector3.RIGHT, -PI * 0.5); var fl := links(haut); var vorn := -0.20 if k == "xbow" else -0.30
			fa.transform = Transform3D(um, Vector3(0.01, -0.055, 0.13)); fl.transform = Transform3D(um.scaled_local(Vector3(-1, 1, 1)), Vector3(-0.01, -0.055, vorn)); h.add_child(fl)
			h.set_meta("f", Vector3(0.012, -0.075, 0.16)); h.set_meta("fl", Vector3(-0.012, -0.075, vorn + 0.03))
		else: fa.position.y += VM_FIST_Y
		h.add_child(fa)
		if art == "zwei": var f2 := links(haut); f2.position.y += VM_FIST_Y - 0.135; h.add_child(f2); h.set_meta("fl", Vector3(-0.012, VM_FIST_Y - 0.155, 0.02))
	for mi in h.find_children("*", "GeometryInstance3D", true, false): (mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return h

## Ärmel der Ego-Hand passend zur Kleidung: Mantel, Eisen (glänzt), Leder, sonst die Hemdfarbe der Figur
func _sleeve() -> Array:
	var sv = get_parent().surv if get_parent() else null
	if sv and sv.coat_on(): return [Wear.COAT, 0.0, 0.88]   # [Farbe, Metall, Ärmellänge ab Schulter]
	if sv and sv.arm_e() == "arm2": return [Color(0.56, 0.58, 0.62), 0.55, 0.88]
	if sv and sv.arm_e() == "arm": return [Color(0.4, 0.26, 0.15), 0.0, 0.88]
	var c := Wear.sleeve_col(model, VM_CLOTH)
	var skin := c.h > 0.015 and c.h < 0.12 and c.s > 0.18 and c.s < 0.7 and c.v > 0.55
	return [c, 0.0, 0.5 if skin else 0.85]   # Figur mit langen Ärmeln: Stoff bis kurz vor die Faust

static func vm_arm_meshes(slv := [VM_CLOTH, 0.0], haut := VM_SKIN) -> Array:
	if Models.vox: return [VoxHand.arm(haut, 6, false), VoxHand.arm(slv[0], 9, true, float(slv[1]) > 0.0)]   # Würfelstil: Handgelenk schmaler als die Faust, Ärmel mit Bündchen
	var skin := StandardMaterial3D.new(); skin.albedo_color = VM_SKIN; skin.roughness = 0.9
	var cloth := StandardMaterial3D.new(); cloth.albedo_color = slv[0]; cloth.metallic = slv[1]; cloth.roughness = 0.95 - 0.5 * float(slv[1])
	var a := MeshInstance3D.new(); var am := CylinderMesh.new(); am.top_radius = 0.042; am.bottom_radius = 0.05; am.height = 1.0; am.radial_segments = 8
	a.mesh = am; a.material_override = skin
	var sl := MeshInstance3D.new(); var sm := CylinderMesh.new(); sm.top_radius = 0.06; sm.bottom_radius = 0.066; sm.height = 1.0; sm.radial_segments = 8
	sl.mesh = sm; sl.material_override = cloth
	for mi in [a, sl]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return [a, sl]

## Zylinder (Höhe 1, Mitte im Ursprung) von a nach b strecken; Anteil = Länge des Ärmels
static func _vm_rod(mi: MeshInstance3D, a: Vector3, b: Vector3, part: float) -> void:
	var v := b - a; var L := v.length() * part
	var y := v.normalized(); var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, y * L, x.cross(y)), a + y * L * 0.5)

func _vm_tick(dt: float, hs: float) -> void:
	if _vm == null: return
	_vm_t += dt * 9.0
	var boba := clampf(hs / 4.0, 0.0, 1.0)   # Original: Math.sin(t*9)*BOBA*.012
	# Schlag getaktet am echten Treffer-Zeitpunkt; s = 0…1 wie im Original sin(swing/.3·π)
	var p := -1.0; var hit := 0.5
	if atk_t >= 0.0: p = atk_t / float(atk_w[4]); hit = float(atk_w[3]) / float(atk_w[4])
	elif chop_tree >= 0: p = chop_phase; hit = 0.75
	elif model.cur in ["farm", "fix", "interact"] and model.anim.is_playing(): p = fposmod(model.anim.current_animation_position, 1.0); hit = 0.5
	var s := 0.0
	if p >= 0.0: s = smoothstep(0.0, hit, p) if p < hit else 1.0 - smoothstep(hit, 1.0, p)
	var wk := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake_t * 0.05
	_ego_rot = wk
	var bl := Vector2(yaw, pitch); var dv := Vector2(angle_difference(_vm_blick.x, bl.x), bl.y - _vm_blick.y); _vm_blick = bl
	_vm_zug = (_vm_zug + dv * 0.10).limit_length(0.045) * exp(-10.0 * dt)
	_vm_block = move_toward(_vm_block, 1.0 if blocking and atk_t < 0.0 else 0.0, dt * 7.0); _vm_stoss *= exp(-9.0 * dt)
	var laeuft := atk_t >= 0.0 and atk_k == (tool_kind if tool_kind != "" else "hand")
	if _vm_l and _vm_art != "faust":
		_vm_l.transform = EgoKampf.schild_lage(smoothstep(0.0, 1.0, _vm_block), s, _vm_stoss)
		_vm_l.position += Vector3(_vm_zug.x, -_vm_zug.y + sin(_vm_t + 1.2) * boba * 0.012, 0)
	match _vm_art:
		"klinge", "zwei", "kopf", "speer":
			var ruhe: Array = EgoKampf.RUHEN[_vm_art]; var n: int = EgoKampf.nr(_vm_art, hieb_n)
			if laeuft:
				_vm.transform = EgoKampf.hieb(n, p, hit, _hieb_von, atk_merk, ruhe)
				if get_parent().opt_shake: _ego_rot += (EgoKampf.KAMERA[n] as Vector3) * EgoKampf.schwung(p, hit) * (1.35 if atk_k in ["gsword", "whammer"] else 1.0)
			elif p >= 0.0 and _vm_art == "kopf": n = 4 if chop_tree >= 0 else 5; _hieb_von = EgoKampf.lage(ruhe); _vm.transform = EgoKampf.hieb(n, p, hit, _hieb_von, false, ruhe)   # Fällen, Hacken, Hämmern
			else:
				_vm.transform = EgoKampf.lage(ruhe)
				_vm.position += Vector3(0.10, -0.08, 0.06) * smoothstep(0.0, 1.0, _vm_block)
			if _vm_spur: EgoKampf.spur_zeichnen(_vm_spur, n, p if laeuft else -1.0, hit, _hieb_von, _vm_spitze, Color(1.0, 0.93, 0.8, 0.22) if _vm_art == "kopf" or atk_k == "wsword" else Color(1, 1, 1, 0.5), ruhe)
		"bogen":
			_vm.transform = EgoKampf.lage(EgoKampf.BOGEN)
			if shot_age < 0.3: _vm.position += Vector3(0.0, 0.006, -0.05) * sin(shot_age / 0.3 * PI)   # Bogen springt beim Lösen nach vorn
		"gewehr":
			var kk := 1.0 - smoothstep(0.0, 0.35, shot_age) if shot_age < 0.35 else 0.0   # Rückstoß: kurz nach hinten und hoch
			_vm.transform = Transform3D(Basis.from_euler(Vector3(0.06 + kk * 0.16, 0.10, 0.0)), Vector3(0.15, -0.20, -0.46 + kk * 0.07))
		"faust":   # Boxen: rechts und links im Wechsel, der dritte als gerader rechter Schlag mit Körper
			var li := laeuft and hieb_n == 1; var st := s * (1.15 if hieb_n == 2 else 1.0); var wach: bool = laeuft or get_parent().combat_t > 0.0
			_vm_deck = move_toward(_vm_deck, 1.0 if wach else 0.0, dt * 5.0); var dk := smoothstep(0.0, 1.0, _vm_deck)
			_vm.transform = Transform3D(Basis.from_euler(Vector3(0.25 - 0.1 * dk, 0.12, -0.1)), Vector3(0.33, -0.36, -0.62).lerp(Vector3(0.24, -0.37, -0.60), dk))
			_vm_l.transform = Transform3D(Basis.from_euler(Vector3(0.15, -0.12, 0.1)), Vector3(-0.30, -0.66, -0.58).lerp(Vector3(-0.22, -0.35, -0.64), dk))
			var w0: Node3D = _vm_l if li else _vm
			if p >= 0.0: w0.transform = w0.transform.interpolate_with(Transform3D(Basis.from_euler(Vector3(0.0, 0.25 if not li else -0.25, -0.5 if not li else 0.5)), Vector3(0.03 if not li else -0.03, -0.20, -0.96)), st)
			if laeuft and get_parent().opt_shake: _ego_rot += Vector3(-0.01, 0.018 * (-1.0 if li else 1.0), 0.0) * st
			_vm_l.position += Vector3(_vm_zug.x, -_vm_zug.y + sin(_vm_t + 1.2) * boba * 0.012, 0)
		_:
			_vm.rotation = Vector3(_vm_hr.x - s * 1.4, _vm_hr.y, _vm_hr.z); _vm.position = Vector3(0.3, -0.36, -0.65 - s * 0.12)
	_vm.position += Vector3(_vm_zug.x, -_vm_zug.y + sin(_vm_t) * boba * 0.012, 0)
	if _vm_arm == null: return
	var ho := Vector3(0.012, 0.03, 0.02); var re: Vector3 = _vm.transform * (_vm.get_meta("f", ho) as Vector3); var li2 := Vector3.INF
	if _vm_art == "bogen":
		var ab: Array = EgoKampf.bogen_ablauf(shot_age); var B := _vm.transform; var hoch := 0.075; var spitze := Vector3(0, EgoKampf.B_H - 0.006, 0.091)
		var nock := Vector3(0, hoch * 0.0 + hoch, lerpf(0.091, EgoKampf.B_NOCK, ab[0]))
		if shot_age < 0.25: nock.z += sin(shot_age * 130.0) * 0.012 * (1.0 - shot_age / 0.25)   # Sehne schwirrt nach
		for i in 2: _vm_rod(_vm_fd[i], B * Vector3(0, spitze.y * (1 - i * 2), spitze.z), B * nock, 1.0)
		var hr: Vector3 = (ab[2] as Vector3) + Vector3(0, hoch, 0)
		_vm_r.transform = B * Transform3D(Basis.from_euler(Vector3(0.0, 0.5, -0.25)), hr + Vector3(0.045, -0.01, 0.045))
		_vm_pf.visible = ab[1] and vm_an
		_vm_pf.transform = B * Transform3D(Basis.looking_at(Vector3(-0.035, hoch, -0.02) - Vector3(0, hoch, EgoKampf.B_NOCK), Vector3.UP), hr)
		re = _vm_r.transform * Vector3(0.012, 0.0, 0.03); li2 = B * Vector3(-0.012, -0.03, 0.02)
	elif _vm.has_meta("fl"): li2 = _vm.transform * (_vm.get_meta("fl") as Vector3)
	elif _vm_l: li2 = _vm_l.transform * (Vector3(0, 0, 0.05) if _vm_art != "faust" else Vector3(-0.012, -0.03, 0.02))
	if _vm_art == "faust": re = _vm.transform * Vector3(0.012, VM_FIST_Y - 0.03, 0.02)
	_vm_rod(_vm_arm, VM_SHOULDER, re, 1.0); _vm_rod(_vm_slv, VM_SHOULDER, re, _vm_part)
	if _vm_larm: _vm_rod(_vm_larm, VM_SCHULTER_L, li2, 1.0); _vm_rod(_vm_lslv, VM_SCHULTER_L, li2, _vm_part)
var _vm_deck := 0.0          # Fäuste oben 0…1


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
	var shw := sh_ok()
	blocking = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and shw != "" and wd.build.ghost == null and not wd.ui.open
	if wd.pad and wd.pad.active: blocking = wd.pad.block and shw != "" and wd.build.ghost == null and not wd.ui.open
	if wd.touch and wd.touch.on: blocking = wd.touch.block and shw != ""
	if shw != _shield_k: _show_shield(shw)
	dress()
	# Bewegung relativ zur Blickrichtung der Kamera
	var inp := Input.get_vector("move_l", "move_r", "move_f", "move_b")
	if wd.pad and wd.pad.active: inp = (inp + wd.pad.move).limit_length(1.0)
	var basis_y := Basis(Vector3.UP, yaw)
	var dir := (basis_y * Vector3(inp.x, 0, inp.y))
	if dir.length() > 1.0: dir = dir.normalized()
	var w := get_parent()
	if w.laufbahn and w.laufbahn.feldzug and w.laufbahn.feldzug.auto: dir = w.laufbahn.feldzug.mitlaufen(self, dir, dt)
	if (w.ui and w.ui.open) or (w.map and w.map.visible): inp = Vector2.ZERO; dir = Vector3.ZERO
	if w.fahrt and w.fahrt.an(): w.fahrt.schritt(self, dt); update_cam(dt); return
	if w.boat and w.boat.on:
		w.boat.move(self, dir, Input.is_key_pressed(KEY_SHIFT) or (w.touch != null and w.touch.sprint) or (w.pad != null and w.pad.active and w.pad.sprint), dt)
		update_cam(dt)
		return
	if cine_t > 0.0:   # leises Ausschalten: Tween bewegt dich
		cine_t -= dt; velocity = Vector3.ZERO; update_cam(dt); return
	var spd := JOG
	var sv = w.surv
	var tc = w.touch
	var sprinting: bool = (Input.is_key_pressed(KEY_SHIFT) or (tc != null and tc.sprint) or (w.pad != null and w.pad.active and w.pad.sprint)) and dir.length() > 0.1 and sv != null and sv.sta > 1.0
	var rd = w.ride
	var on_horse: bool = rd != null and rd.riding
	if sprinting and w.stealth and w.stealth.sneak: w.stealth.sneak = false   # Sprinten beendet das Schleichen
	if sprinting: spd = SPRINT
	elif Input.is_key_pressed(KEY_CTRL): spd = WALK
	elif w.stealth and w.stealth.sneak: spd = WALK * 0.85
	if on_horse: spd = rd.speed(sprinting)
	elif sv: spd *= sv.load_factor() * (1.1 if sv.boot_on() else 1.0) * (w.laufbahn.wert("tempo") if w.laufbahn else 1.0)   # zu schwer beladen → langsamer; Wanderstiefel +10 %; Volk
	if sv: sv.sta = clampf(sv.sta + (-14.0 * (0.25 if on_horse else 1.0) * (w.laufbahn.wert("ausdauer") if w.laufbahn else 1.0) if sprinting else 9.0) * dt, 0.0, 100.0)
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
	# Winter: Seen zugefroren → man läuft (und rutscht) auf dem Eis statt zu schwimmen
	var on_ice: bool = w.seasons != null and w.seasons.snow > 0.85 and Vector2(global_position.x, global_position.z).length() < w.SIZE * 0.46 - 6.0 and w.h(global_position.x, global_position.z) < wy - 0.05 and (w.caves == null or w.caves.current < 0)
	if on_ice: swimming = false
	elif _was_on_ice and swimming:   # Tauwetter: das Eis trägt nicht mehr
		w.toast("Das Eis bricht – du fällst ins Wasser!")
		if w.has_method("ice_break_fx"): w.ice_break_fx(global_position)
	_was_on_ice = on_ice
	if swimming:
		spd = minf(spd, 2.6)
		if sv: sv.sta = clampf(sv.sta - 4.0 * dt, 0.0, 100.0)
	var acc := 7.0 if on_ice else 30.0   # Eis: glatt
	velocity.x = move_toward(velocity.x, dir.x * spd, acc * dt)
	velocity.z = move_toward(velocity.z, dir.z * spd, acc * dt)
	# Schwimm-Animation liegt waagrecht auf Höhe des Ursprungs → Ursprung knapp unter der Oberfläche
	if swimming and global_position.y < wy - 0.6:
		velocity.y = minf(maxf(velocity.y, 0.0) + 8.0 * dt, 2.5)
		air_t = 0.0
	elif swimming and global_position.y <= wy - 0.4:
		velocity.y = 0.0; air_t = 0.0
	elif on_ice and global_position.y <= wy + 0.05:
		global_position.y = maxf(global_position.y, wy); velocity.y = maxf(velocity.y, 0.0); air_t = 0.0
		if Input.is_key_pressed(KEY_SPACE) or (tc != null and tc.jump) or (w.pad != null and w.pad.jump): velocity.y = 5.2
	elif is_on_floor():
		air_t = 0.0
		if Input.is_key_pressed(KEY_SPACE) or (tc != null and tc.jump) or (w.pad != null and w.pad.jump): velocity.y = 5.2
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
	if chop_tree < 0 and model.anim.speed_scale != 1.0: model.anim.speed_scale = 1.0
	if chop_tree >= 0 or gather_t > 0.0 or atk_t >= 0.0 or shot_age < 0.35: model.rotation.y = model_yaw + PI; return
	if blocking: model_yaw = yaw; model.rotation.y = model_yaw + PI; model.play("Sword_Block", 0.15); return
	var rd = get_parent().ride
	if rd and rd.riding:
		rd.animate(hs, model_yaw); model.play("Driving", 0.25); return
	var fs = get_parent().fishing
	if fs and fs.state != "" and hs < 0.3: model_yaw = yaw; model.rotation.y = model_yaw + PI; model.play("Idle_Torch", 0.25); return
	if swimming: model.play("Swim_Fwd" if hs > 0.3 else "Swim_Idle", 0.25); return
	if tool_kind in ["kiste", "bucket"]: model.play("Walk_Carry", 0.2, hs / 1.5); return
	if air_t > 0.15: model.play("Jump", 0.15)
	elif get_parent().stealth and get_parent().stealth.sneak and not swimming:
		if model.anim and not model.anim.has_animation("sneak_walk"): load("res://scripts/pk_anim.gd").install(model)
		if hs < 0.3: model.play("Sneak_Idle", 0.25)
		else: model.play("Sneak_Walk", 0.2, hs / 1.4)   # eigene Clips (pk_anim.gd): geduckt, Hände vorn
	elif hs < 0.3: model.play("Idle", 0.25)
	elif hs < 2.6: model.play("Walk", 0.2, hs / 1.5)
	elif hs < 5.6: model.play("Jog_Fwd", 0.2, hs / 4.0)
	else: model.play("Sprint", 0.2, hs / 7.0)

## Kamera: Ego = Augenhöhe; Schulter = hinter/über der rechten Schulter, rückt bei Hindernissen heran
## Umschauen in jedem gezeichneten Bild statt nur im Physik-Takt (60 Hz): sonst „hakt“ die Drehung,
## wenn Bild- und Physiktakt nicht genau zusammenpassen (iPhone/Browser). Nur wenn niemand sonst die Kamera bewegt hat.
var _cam_last := Transform3D()
var _was_on_ice := false

func _process(_dt: float) -> void:
	if cine_cam and cine_eye != Vector3.INF: return   # Zwischensequenz: update_cam führt die Kamera
	if not first_person: pitch = clampf(pitch, -1.1, 0.45)   # sonst rutscht die Kamera unter die Figur (Video 18.12.)
	if cam == null or not cam.current or not cam.global_transform.is_equal_approx(_cam_last): return
	var rot := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var t: Transform3D
	if first_person:
		t = Transform3D(rot * _ego_basis(), global_position + Vector3(0, _auge(), 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.12))
	else:
		var sh: Vector3 = SHOULDER_IN if _indoor else SHOULDER
		var pivot := global_position + Basis(Vector3.UP, yaw) * Vector3(_sx, sh.y + _auge() - 1.62, 0)
		if _indoor: pivot.y = minf(pivot.y, _ceil - 0.35)
		var want := pivot + rot * Vector3(0, 0, 1) * _cd
		if _indoor: want.y = minf(want.y, _ceil - 0.3)
		t = Transform3D(rot, want)
	cam.global_transform = t; _cam_last = cam.global_transform

## Augenhöhe: im Sattel höher (auf dem Kamel steckte die Kamera sonst im Hals)
func _auge() -> float:
	var rd = get_parent().get("ride")
	return 1.62 if rd == null or not rd.riding or rd.vehicle == "car" else rd.sitz() + 1.25

func update_cam(dt := 0.016) -> void:
	if cine_cam and cine_eye != Vector3.INF:   # Zwischensequenz: weich zur festen Einstellung
		var want := Transform3D(Basis.IDENTITY, cine_eye).looking_at(cine_at, Vector3.UP)
		cam.global_transform = cam.global_transform.interpolate_with(want, clampf(dt * 9.0, 0.0, 1.0))
		_cam_last = cam.global_transform
		return
	var rot := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	if first_person:
		cam.global_transform = Transform3D(rot * _ego_basis(), global_position + Vector3(0, _auge(), 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.12))
		_cam_last = cam.global_transform
		return
	_cam_scan_t -= dt
	if _cam_scan_t <= 0.0: _cam_scan_t = 0.15; _cam_scan()
	var sh: Vector3 = SHOULDER_IN if _indoor else SHOULDER
	var seite := PhysicsShapeQueryParameters3D.new(); seite.shape = _cam_ball; seite.collision_mask = 1; seite.exclude = [get_rid()]   # Schulterpunkt nie in der Wand
	seite.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, minf(sh.y + _auge() - 1.62, _ceil - 0.35) if _indoor else sh.y + _auge() - 1.62, 0)); seite.motion = Basis(Vector3.UP, yaw) * Vector3(sh.x, 0, 0)
	var platz: float = sh.x * get_world_3d().direct_space_state.cast_motion(seite)[0]; _sx = minf(lerpf(_sx, platz, 1.0 - exp(-6.0 * dt)), platz)
	var pivot := global_position + Basis(Vector3.UP, yaw) * Vector3(_sx, sh.y + _auge() - 1.62, 0)
	if _indoor: pivot.y = minf(pivot.y, _ceil - 0.35)
	var back: Vector3 = rot * Vector3(0, 0, 1)
	var dist_t: float = _room_d if _indoor else (3.1 if cine_cam else cam_dist)
	var ss := get_world_3d().direct_space_state
	# Kugel statt Strahl: die Kamera kommt nicht durch Wände, Decken oder Hänge.
	# Draußen: trifft die Kugel ein Haus, wird es durchsichtig statt die Kamera heranzureißen.
	var ex: Array[RID] = [get_rid()]
	var occl := {}
	var sp := PhysicsShapeQueryParameters3D.new(); sp.shape = _cam_ball; sp.collision_mask = 1
	sp.transform = Transform3D(Basis.IDENTITY, pivot); sp.motion = back * dist_t
	var safe := dist_t
	for i in 4:
		sp.exclude = ex
		var cm := ss.cast_motion(sp)
		safe = cm[0] * dist_t
		if cm[0] >= 1.0 or _indoor: break
		var hp := PhysicsShapeQueryParameters3D.new(); hp.shape = _cam_ball; hp.collision_mask = 1; hp.exclude = ex
		hp.transform = Transform3D(Basis.IDENTITY, pivot + back * (cm[1] * dist_t))
		var ri := ss.get_rest_info(hp)
		if ri.is_empty(): break
		var body = instance_from_id(int(ri["collider_id"]))
		var hn := _house_of(body)
		if hn == null: break
		occl[hn] = true; ex.append(ri["rid"])
	var d_t := maxf(minf(dist_t, safe), 0.3)
	# heran schnell (nie hinter das Hindernis), zurück langsam und weich
	_cd = minf(lerpf(_cd, d_t, 1.0 - exp(-14.0 * dt)), maxf(safe, 0.3)) if d_t < _cd else lerpf(_cd, d_t, 1.0 - exp(-3.0 * dt))
	var want := pivot + back * _cd
	if _indoor: want.y = minf(want.y, _ceil - 0.3)
	if shake_t > 0.0: want += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake_t * 0.25
	cam.global_transform = Transform3D(rot, want); _cam_last = cam.global_transform
	_fade_houses(occl, dt)
	if not cine_cam: _fade_people(pivot, want)
	# ganz nah an der Figur (enge Ecke): Figur halb durchsichtig, damit man nicht in den Kopf schaut
	var mt := clampf((0.9 - _cd) / 0.5, 0.0, 0.7)
	if absf(mt - _self_t) > 0.02:
		_self_t = mt
		for g in model.find_children("*", "GeometryInstance3D", true, false): (g as GeometryInstance3D).transparency = mt

## Figuren (Leute, Tiere) direkt vor der Kamera oder auf der Linie zur eigenen Figur werden durchsichtig
var _faded_people := {}
func _fade_people(pivot: Vector3, cp: Vector3) -> void:
	var cr = get_parent().creatures
	if cr == null: return
	var now := {}
	var seg := pivot - cp
	for c in cr.list:
		if not is_instance_valid(c) or (c as Node3D).global_position.distance_squared_to(cp) > 144.0: continue   # nur Figuren nahe der Kamera
		for hy in [0.5, 1.1, 1.7]:   # ganzer Körper, nicht nur die Mitte: die Sichtlinie läuft meist auf Kopfhöhe
			var q: Vector3 = (c as Node3D).global_position + Vector3(0, hy, 0)
			var t := clampf((q - cp).dot(seg) / maxf(seg.length_squared(), 0.01), 0.0, 1.0)
			if q.distance_to(cp + seg * t) < 0.75: now[c] = true; break
	for c in now:
		if not _faded_people.has(c):
			for g in (c as Node).find_children("*", "GeometryInstance3D", true, false): (g as GeometryInstance3D).transparency = 0.8
	for c in _faded_people:
		if not now.has(c) and is_instance_valid(c):
			for g in (c as Node).find_children("*", "GeometryInstance3D", true, false): (g as GeometryInstance3D).transparency = 0.0
	_faded_people = now

## Alle 0,15 s: drinnen? (in einem Haus oder Decke über dem Kopf) – dann Raumgröße und Deckenhöhe messen
func _cam_scan() -> void:
	var ss := get_world_3d().direct_space_state
	var head := global_position + Vector3(0, 1.5, 0)
	var up := ss.intersect_ray(PhysicsRayQueryParameters3D.create(head, head + Vector3(0, 7, 0), 1, [get_rid()]))
	_ceil = (up.position.y as float) if not up.is_empty() else 1e9
	var hn := _house_at(global_position + Vector3(0, 0.4, 0))
	if hn:   # Hausdecken haben keine Kollision: Decke des Stockwerks, in dem die Figur steht
		var wh: float = 3.12
		var fl := floorf((global_position.y + 0.4 - hn.global_position.y) / wh)
		_ceil = minf(_ceil, hn.global_position.y + (fl + 1.0) * wh - 0.15)
	_indoor = hn != null or not up.is_empty()
	if not _indoor: return
	# acht Strahlen in Kopfhöhe: der Raum bestimmt, wie weit die Kamera zurück darf
	var ds: Array = []
	for i in 8:
		var a := i * TAU / 8.0
		var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(head, head + Vector3(sin(a), 0, cos(a)) * 6.0, 1, [get_rid()]))
		ds.append(6.0 if h.is_empty() else head.distance_to(h.position))
	ds.sort()
	_room_d = clampf(float(ds[4]) * 0.8, 1.3, 3.0)   # mittlere Raumweite, nicht die nächste Wand

func _house_at(p: Vector3) -> Node3D:
	for n in get_tree().get_nodes_in_group("dach"):
		var hn := n as Node3D
		if hn.global_position.distance_squared_to(p) > 400.0: continue
		var hv: Vector3 = hn.get_meta("half")
		var l: Vector3 = hn.global_transform.affine_inverse() * p
		if absf(l.x) < hv.x and absf(l.z) < hv.z and l.y > -0.5 and l.y < hv.y: return hn
	return null

func _house_of(c: Object) -> Node3D:
	var n := c as Node
	while n:
		if n.is_in_group("dach"): return n as Node3D
		n = n.get_parent()
	return null

## Verdeckende Häuser weich aus- und wieder einblenden (Wände, Dach, alles des Hauses)
func _fade_houses(occl: Dictionary, dt: float) -> void:
	for hn in occl: if not _faded.has(hn): _faded[hn] = 0.0
	for hn in _faded.keys():
		if not is_instance_valid(hn): _faded.erase(hn); continue
		var a: float = move_toward(float(_faded[hn]), 0.88 if occl.has(hn) else 0.0, dt * 3.0)
		_faded[hn] = a
		for g in (hn as Node).find_children("*", "GeometryInstance3D", true, false): (g as GeometryInstance3D).transparency = a
		if a <= 0.0: _faded.erase(hn)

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
