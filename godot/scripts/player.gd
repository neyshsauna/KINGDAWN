extends CharacterBody3D
## Spieler: Schulterkamera (Standard) oder Ego-Sicht (Taste V).
## WASD laufen · Shift rennen · Strg langsam gehen · Leertaste springen · Maus umsehen

var yaw := 0.0
var pitch := -0.15
var first_person := false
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
	if _tool_node:
		_tool_node.position = AXE_POS; _tool_node.rotation_degrees = AXE_ROT; ba.add_child(_tool_node)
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
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_E: _act()
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _just_captured: _act()
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.0025; pitch = clamp(pitch - e.relative.y * 0.0025, -1.35, 1.2)
	if e is InputEventMouseButton and e.pressed and not first_person:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: cam_dist = maxf(cam_dist - 0.4, 1.4)
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN: cam_dist = minf(cam_dist + 0.4, 6.0)

var _just_captured := false

func _act() -> void:
	if chop_tree >= 0 or gather_t > 0.0: return
	get_parent().interact(self)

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

func _physics_process(dt: float) -> void:
	# Bewegung relativ zur Blickrichtung der Kamera
	var inp := Input.get_vector("move_l", "move_r", "move_f", "move_b")
	var basis_y := Basis(Vector3.UP, yaw)
	var dir := (basis_y * Vector3(inp.x, 0, inp.y))
	if dir.length() > 1.0: dir = dir.normalized()
	var w := get_parent()
	if w.ui and w.ui.open: inp = Vector2.ZERO; dir = Vector3.ZERO
	var spd := JOG
	var sv = w.surv
	var tc = w.touch
	var sprinting: bool = (Input.is_key_pressed(KEY_SHIFT) or (tc != null and tc.sprint)) and dir.length() > 0.1 and sv != null and sv.sta > 1.0
	if sprinting: spd = SPRINT
	elif Input.is_key_pressed(KEY_CTRL): spd = WALK
	if sv: sv.sta = clampf(sv.sta + (-14.0 if sprinting else 9.0) * dt, 0.0, 100.0)
	if gather_t > 0.0:
		spd = 0.0
		var before := gather_t
		gather_t -= dt
		if before > 0.45 and gather_t <= 0.45: w.gather_done(gather_kind, gather_i)
		if gather_t <= 0.0: gather_t = 0.0
	velocity.x = move_toward(velocity.x, dir.x * spd, 30.0 * dt)
	velocity.z = move_toward(velocity.z, dir.z * spd, 30.0 * dt)
	if is_on_floor():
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
				else:
					w.rock_hit(chop_tree, global_position)
					if not w.res[chop_tree]["alive"]: chop_tree = -1
				if chop_tree >= 0 and not w.surv.owns("axe" if chop_kind == "tree" else "pick"): chop_tree = -1   # Werkzeug zerbrochen
			chop_phase = ph
	move_and_slide()
	_animate(dt, dir)
	update_cam(dt)

func _animate(dt: float, dir: Vector3) -> void:
	var hs := Vector2(velocity.x, velocity.z).length()
	# Figur dreht sich weich in Laufrichtung (Ego-Sicht: immer in Blickrichtung)
	if first_person: model_yaw = yaw
	elif hs > 0.3: model_yaw = lerp_angle(model_yaw, atan2(-velocity.x, -velocity.z), clampf(dt * 10.0, 0.0, 1.0))
	model.rotation.y = model_yaw + PI       # Quaternius-Figuren schauen nach +Z
	if chop_tree >= 0 or gather_t > 0.0: model.rotation.y = model_yaw + PI; return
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
	cam.global_transform = Transform3D(rot, want)
