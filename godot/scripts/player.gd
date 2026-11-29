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
var chop_tree := -1                     # Baum, an dem gerade gehackt wird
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
	axe = _make_axe()
	var ba := BoneAttachment3D.new(); ba.bone_name = "hand_r"; model.skel.add_child(ba); ba.add_child(axe)
	if first_person: set_first_person(true)

func cycle_outfit() -> void:
	var names: Array = Outfits.ROLES.keys()
	role_i = (role_i + 1) % names.size()
	_build_model(Outfits.role(names[role_i], look))
	var w := get_parent()
	if w and w.has_method("toast"): w.toast("Outfit: " + String(names[role_i]))

func _unhandled_input(e: InputEvent) -> void:
	_just_captured = false
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; _just_captured = true
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if e.keycode == KEY_V: set_first_person(not first_person)
		if e.keycode == KEY_O: cycle_outfit()
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_E: _start_chop()
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _just_captured: _start_chop()
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.0025; pitch = clamp(pitch - e.relative.y * 0.0025, -1.35, 1.2)
	if e is InputEventMouseButton and e.pressed and not first_person:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: cam_dist = maxf(cam_dist - 0.4, 1.4)
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN: cam_dist = minf(cam_dist + 0.4, 6.0)

var _just_captured := false

func _start_chop() -> void:
	if chop_tree >= 0: return
	var w := get_parent()
	if w.hut and global_position.distance_to(w.hut.door_world()) < 2.3:   # Tür geht vor
		w.hut.toggle_door(); return
	var fwd := Basis(Vector3.UP, yaw if first_person else model_yaw) * Vector3(0, 0, -1)
	var i: int = w.tree_in_front(global_position, fwd)
	if i < 0: i = w.tree_in_front(global_position, Basis(Vector3.UP, yaw) * Vector3(0, 0, -1))
	if i < 0: return
	chop_tree = i; chop_phase = 0.0
	var o: Vector3 = w.trees[i]["t"].origin
	model_yaw = atan2(-(o.x - global_position.x), -(o.z - global_position.z))
	var sd: float = 0.55 * (w.trees[i]["t"] as Transform3D).basis.get_scale().x + 0.7   # Abstand, bei dem die Klinge trifft
	var flat := Vector3(global_position.x - o.x, 0, global_position.z - o.z)
	chop_spot = Vector3(o.x, global_position.y, o.z) + flat.normalized() * sd
	model.play("TreeChopping", 0.15)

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
	var spd := JOG
	if Input.is_key_pressed(KEY_SHIFT): spd = SPRINT
	elif Input.is_key_pressed(KEY_CTRL): spd = WALK
	velocity.x = move_toward(velocity.x, dir.x * spd, 30.0 * dt)
	velocity.z = move_toward(velocity.z, dir.z * spd, 30.0 * dt)
	if is_on_floor():
		air_t = 0.0
		if Input.is_key_pressed(KEY_SPACE): velocity.y = 5.2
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
				var w := get_parent(); w.chop_hit(chop_tree, global_position)
				if not w.trees[chop_tree]["alive"]: chop_tree = -1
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
	if chop_tree >= 0: model.rotation.y = model_yaw + PI; return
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
