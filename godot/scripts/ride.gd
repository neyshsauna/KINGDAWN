extends Node3D
## Reiten: Pferd beim Händler kaufen, ins Gehege setzen, Sattel herstellen.
## H (oder Knopf „Pferd“): Pferd rufen / aufsitzen / absitzen. Shift = Galopp.
## Abgestiegen bleibt das Pferd stehen; mit H daneben wieder aufsitzen.

const HORSE := "res://assets/animals/Horse.glb"
const SCALE := 0.25
const SADDLE_H := 0.92
const KAMEL_H := 1.72        # Sitzhöhe auf dem Höcker
var art := "pferd"          # "pferd" oder "kamel"
func nm() -> String: return tr("Kamel" if art == "kamel" else "Pferd")
func sitz() -> float: return KAMEL_H if art == "kamel" else SADDLE_H

var world
var riding := false
var horse: Node3D            # Modell (unter dem Spieler beim Reiten, sonst frei in der Welt)
var ap: AnimationPlayer
var free_pos = null          # Vector3, wenn das Pferd frei herumsteht

func setup(w) -> void:
	world = w

## Gezähmtes Tier wird zum Reittier, wenn noch keins draußen ist
func stall(a: String, p: Vector3, yaw: float) -> bool:
	if free_pos != null or (riding and vehicle == "horse"): return false
	art = a; _make(); world.add_child(horse)
	horse.global_position = Vector3(p.x, world.h(p.x, p.z), p.z); horse.rotation.y = yaw
	free_pos = horse.global_position; return true

func _make() -> void:
	if horse and horse.get_meta("art") == art:
		if horse.get_parent(): horse.get_parent().remove_child(horse)
		return
	if horse: horse.queue_free()
	horse = Node3D.new(); horse.name = "Pferd"; horse.set_meta("art", art)
	var m: Node3D = (load("res://assets/animals/Camel.scn" if art == "kamel" else HORSE) as PackedScene).instantiate()
	m.scale = Vector3.ONE * (1.0 if art == "kamel" else SCALE); horse.add_child(m)
	ap = m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap: ap.play("Idle")

func has_horse() -> bool:
	return riding or free_pos != null or _pen_horse()

func _pen_horse() -> bool:
	for p in world.build.placed:
		if int(p["id"]) == 20 and p["store"].get("an", []).any(func(a): return a in world.farm.REITTIER): return true
	return false

func near_free(r := 4.0) -> bool:
	return free_pos != null and (free_pos as Vector3).distance_to(world.player.global_position) < r

func prompt() -> String:
	if riding: return ""
	if near_car(): return "H  Dampfwagen fahren"
	if near_free(): return "H  Aufsitzen"
	return ""

## H gedrückt
func toggle() -> void:
	if world.player_dead or world.fahrt.an(): return
	if riding: dismount(); return
	if world.surv.owns("scar") and (not has_horse() or near_car() or (car_pos == null and not near_free())):
		mount_car(); return
	if not world.surv.owns("saddle"):
		if has_horse(): world.toast("Zum Reiten brauchst du einen Sattel (Tab → Herstellen an der Werkbank: 5 Fell, 3 Holz).")
		else: world.toast("Du hast kein Pferd. Kauf eins beim Dorfhändler und setz es ins Gehege.")
		return
	if near_free():
		mount(); return
	if free_pos != null:
		# Pfiff: das freie Pferd kommt herbei
		free_pos = null
		mount(); world.toast(tr("Pfiff! Dein %s kommt angetrabt.") % nm())
		return
	var neu: String = world.farm.take_horse()
	if neu != "":
		art = neu; mount(); world.toast(tr("Pfiff! Dein %s kommt aus dem Gehege.") % nm())
		return
	world.toast("Du hast kein Pferd. Kauf eins beim Dorfhändler und setz es ins Gehege.")

func mount() -> void:
	_make()
	if horse.get_parent(): horse.get_parent().remove_child(horse)
	var pl = world.player
	pl.add_child(horse)
	horse.position = Vector3.ZERO
	riding = true; free_pos = null
	if is_instance_valid(_post): _post.queue_free()
	pl.model.position.y = sitz()
	if art == "kamel": horse.get_child(0).get_node("Koerper/Sattel").visible = true
	pl.cam_dist = maxf(pl.cam_dist, 5.4 if art == "kamel" else 4.6)
	world.sound.play("cloth", pl.global_position + Vector3(0, 1, 0), -2.0, 0.8)

func dismount() -> void:
	var pl = world.player
	if vehicle == "car": return _leave_car()
	riding = false
	pl.model.position = Vector3.ZERO
	pl.cam_dist = minf(pl.cam_dist, 3.2)
	var at: Vector3 = pl.global_position
	pl.remove_child(horse); world.add_child(horse)
	horse.global_position = Vector3(at.x, world.h(at.x, at.z), at.z)
	horse.rotation.y = pl.model_yaw + PI
	free_pos = horse.global_position
	_tie(free_pos, pl.model_yaw)
	# Spieler steigt seitlich ab
	var side := Basis(Vector3.UP, pl.model_yaw) * Vector3(1.1, 0, 0)
	pl.global_position = at + side + Vector3(0, 0.3, 0)
	if ap: ap.play("Idle")

## Pferd anbinden (Web v1.78): Pfosten mit Strick neben dem Kopf
var _post: Node3D
func _tie(at: Vector3, yaw: float) -> void:
	if is_instance_valid(_post): _post.queue_free()
	var N := load("res://scripts/norse.gd")
	_post = Node3D.new(); _post.name = "Pfosten"; world.add_child(_post)
	var fwd := Basis(Vector3.UP, yaw) * Vector3(0, 0, -1); var side := Basis(Vector3.UP, yaw) * Vector3(1, 0, 0)
	var pp: Vector3 = at + fwd * 1.6 + side * 0.6; pp.y = world.h(pp.x, pp.z)
	_post.global_position = pp
	_post.add_child(N._cyl(0.09, 1.3, "wood", Vector3(0, 0.6, 0)))
	_post.add_child(N._cyl(0.11, 0.08, "dark", Vector3(0, 1.05, 0)))
	var head: Vector3 = at + fwd * 1.1 + Vector3(0, 1.45, 0) - pp
	var rope := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.015; cm.bottom_radius = 0.015
	var a := Vector3(0, 1.05, 0); var L := a.distance_to(head) + 0.15; cm.height = L
	var rm := StandardMaterial3D.new(); rm.albedo_color = Color(0.55, 0.45, 0.3); cm.material = rm; rope.mesh = cm
	_post.add_child(rope); rope.position = (a + head) * 0.5 - Vector3(0, 0.08, 0)
	rope.look_at(_post.global_position + head, Vector3.UP); rope.rotate_object_local(Vector3.RIGHT, PI / 2)

## Tempo-Faktor für den Spieler
func speed(sprint: bool) -> float:
	if vehicle == "car":
		if world.surv.count("coal") <= 0 and coal_t <= 0.0: return 1.6   # ohne Kohle nur Schieben
		return 15.0 if sprint else 10.0
	return 11.5 if sprint else 5.2

func animate(hs: float, model_yaw: float) -> void:
	if riding and vehicle == "car": return _car_anim(hs, model_yaw)
	if not riding or horse == null: return
	horse.rotation.y = model_yaw + PI
	# Reiter sitzt mittig im Sattel (Versatz in Blickrichtung des Pferdes)
	world.player.model.position = Vector3(0, sitz(), 0) + Basis(Vector3.UP, model_yaw) * Vector3(0, 0, 0.0 if art == "kamel" else -0.28)
	if ap == null: return
	var a := "Idle" if hs < 0.3 else ("Walk" if hs < 6.5 else "Run")
	if ap.current_animation != a: ap.play(a, 0.25)
	ap.speed_scale = 1.0 if a == "Idle" else clampf(hs / (4.0 if a == "Walk" else 10.0), 0.6, 1.6)

func save_state() -> Dictionary:
	var p = world.player.global_position if riding and vehicle == "horse" else free_pos
	var cp = world.player.global_position if riding and vehicle == "car" else car_pos
	return {"out": [p.x, p.y, p.z] if p != null else [], "riding": riding and vehicle == "horse", "art": art, "car": [cp.x, cp.y, cp.z] if cp != null else [], "ct": coal_t}

func load_state(d: Dictionary) -> void:
	var o: Array = d.get("out", [])
	if o.size() == 3:
		art = String(d.get("art", "pferd")); _make(); world.add_child(horse)
		free_pos = Vector3(o[0], o[1], o[2]); horse.global_position = free_pos
		if bool(d.get("riding", false)): mount()
		else: _tie(free_pos, horse.rotation.y - PI)
	var c: Array = d.get("car", [])
	coal_t = float(d.get("ct", 0.0))
	if c.size() == 3:
		_make_car(); world.add_child(car); car_pos = Vector3(c[0], c[1], c[2]); car.global_position = car_pos

# ---------------- Dampfwagen (Industrialisierung, wie Web v1.27) ----------------
## Fährt wie das Pferd (Taste H), fast dreimal so schnell wie zu Fuß, verbrennt 1 Kohle je 45 s Fahrt.
var vehicle := "horse"
var car: Node3D
var car_pos = null
var coal_t := 0.0
var _wheels: Array = []
var _car_cs: CollisionShape3D

func near_car(r := 5.0) -> bool:
	return car_pos != null and (car_pos as Vector3).distance_to(world.player.global_position) < r

func _make_car() -> void:
	if car: return
	car = Node3D.new(); car.name = "Dampfwagen"
	var Pc := load("res://scripts/pieces.gd")
	var C := load("res://scripts/castle.gd")
	var iron := StandardMaterial3D.new(); iron.albedo_color = Color(0.16, 0.15, 0.15); iron.metallic = 0.7; iron.roughness = 0.45
	var brass := StandardMaterial3D.new(); brass.albedo_color = Color(0.78, 0.6, 0.25); brass.metallic = 0.8; brass.roughness = 0.35
	var red := StandardMaterial3D.new(); red.albedo_color = Color(0.45, 0.08, 0.06); red.roughness = 0.6
	var add := func(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
		var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat; mi.position = pos; mi.rotation = rot; car.add_child(mi); return mi
	var chassis := BoxMesh.new(); chassis.size = Vector3(1.5, 0.25, 3.0); add.call(chassis, Pc._mat("plank"), Vector3(0, 0.62, 0))
	var boiler := CylinderMesh.new(); boiler.top_radius = 0.42; boiler.bottom_radius = 0.42; boiler.height = 1.5
	add.call(boiler, iron, Vector3(0, 1.15, 0.55), Vector3(PI / 2, 0, 0))
	for z in [0.05, 0.55, 1.05]:
		var band := CylinderMesh.new(); band.top_radius = 0.44; band.bottom_radius = 0.44; band.height = 0.06
		add.call(band, brass, Vector3(0, 1.15, z), Vector3(PI / 2, 0, 0))
	var stack := CylinderMesh.new(); stack.top_radius = 0.16; stack.bottom_radius = 0.11; stack.height = 1.0
	add.call(stack, iron, Vector3(0, 1.95, 1.05))
	var seat := BoxMesh.new(); seat.size = Vector3(1.2, 0.5, 0.8); add.call(seat, red, Vector3(0, 0.95, -0.9))
	var back := BoxMesh.new(); back.size = Vector3(1.2, 0.7, 0.12); add.call(back, red, Vector3(0, 1.3, -1.3))
	var lamp := SphereMesh.new(); lamp.radius = 0.12; lamp.height = 0.24; add.call(lamp, brass, Vector3(0.5, 1.0, 1.45))
	add.call(lamp, brass, Vector3(-0.5, 1.0, 1.45))
	_wheels = []
	for wz in [1.0, -1.0]:
		for wx in [-0.8, 0.8]:
			var w := CylinderMesh.new(); var r := 0.5 if wz < 0.0 else 0.38
			w.top_radius = r; w.bottom_radius = r; w.height = 0.14
			var piv := Node3D.new(); piv.position = Vector3(wx, r, wz); car.add_child(piv)
			var wm := MeshInstance3D.new(); wm.mesh = w; wm.material_override = iron; wm.rotation.z = PI / 2; piv.add_child(wm)
			var hub := CylinderMesh.new(); hub.top_radius = r * 0.35; hub.bottom_radius = r * 0.35; hub.height = 0.16
			var hm := MeshInstance3D.new(); hm.mesh = hub; hm.material_override = brass; hm.rotation.z = PI / 2; piv.add_child(hm)
			_wheels.append(piv)
	C.smoke(car, Vector3(0, 2.4, 1.05), 0.8)
	car.get_node("Rauch").emitting = false

func mount_car() -> void:
	_make_car()
	if car_pos != null and not near_car():
		world.toast("Dein Dampfwagen steht noch dort, wo du ihn abgestellt hast (Karte)."); return
	if car.get_parent(): car.get_parent().remove_child(car)
	var pl = world.player
	pl.add_child(car); car.position = Vector3.ZERO
	riding = true; vehicle = "car"; car_pos = null
	# eigene Kollision für den Wagen (sonst fährt er mit der Spieler-Kapsel durch Bäume)
	_car_cs = CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(1.5, 1.1, 3.1)
	_car_cs.shape = bs; _car_cs.position = Vector3(0, 1.05, 0); pl.add_child(_car_cs)
	pl.model.position.y = 0.85
	pl.cam_dist = maxf(pl.cam_dist, 5.2)
	if world.surv.count("coal") <= 0 and coal_t <= 0.0: world.toast("Keine Kohle im Gepäck – der Kessel bleibt kalt. Ohne Kohle schiebst du nur.")
	world.sound.play("hit_wood", pl.global_position, -4.0, 0.6)

func _leave_car() -> void:
	var pl = world.player
	riding = false; vehicle = "horse"
	if is_instance_valid(_car_cs): _car_cs.queue_free()
	pl.model.position = Vector3.ZERO
	pl.cam_dist = minf(pl.cam_dist, 3.2)
	var at: Vector3 = pl.global_position
	pl.remove_child(car); world.add_child(car)
	car.global_position = Vector3(at.x, world.h(at.x, at.z), at.z)
	car.rotation.y = pl.model_yaw + PI
	car_pos = car.global_position
	car.get_node("Rauch").emitting = false
	pl.global_position = at + Basis(Vector3.UP, pl.model_yaw) * Vector3(1.5, 0, 0) + Vector3(0, 0.3, 0)

func _car_anim(hs: float, model_yaw: float) -> void:
	var dt := get_process_delta_time()
	car.rotation.y = model_yaw + PI
	if is_instance_valid(_car_cs): _car_cs.rotation.y = model_yaw + PI
	world.player.model.position = Vector3(0, 0.85, 0) + Basis(Vector3.UP, model_yaw) * Vector3(0, 0, -0.9)
	for w in _wheels: (w as Node3D).rotation.x += hs * dt / 0.45
	var moving := hs > 0.5
	car.get_node("Rauch").emitting = moving and (coal_t > 0.0 or world.surv.count("coal") > 0)
	if moving:
		coal_t -= dt
		if coal_t <= 0.0 and world.surv.count("coal") > 0:
			world.surv.inv["coal"] -= 1; world.surv.changed.emit(); coal_t = 45.0
		elif coal_t <= 0.0 and world.surv.count("coal") <= 0 and int(Time.get_ticks_msec() / 1000) % 20 == 0:
			world.toast("Der Kessel ist kalt – du brauchst Kohle.")
