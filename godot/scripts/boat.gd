extends Node3D
## Ruderboot (wie im Original: 20 Holz + 2 Fell an der Werkbank).
## Am Ufer aufs Wasser schauen → E „Boot zu Wasser lassen“. E am Boot = einsteigen.
## Im Boot: WASD rudern, Shift schneller, E am Ufer = aussteigen. Das Boot bleibt dort liegen.

const SPEED := 4.2
const FAST := 7.0

var world
var on := false
var node: Node3D            # Bootsmodell
var oars: Array = []
var placed := false         # liegt irgendwo auf dem Wasser
var _row := 0.0

func setup(w) -> void:
	world = w
	node = _make(); add_child(node); node.visible = false

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.8; return m

func _box(sz: Vector3, p: Vector3, m: Material, parent: Node3D, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = sz; bm.material = m
	mi.mesh = bm; mi.position = p; mi.rotation = rot; parent.add_child(mi); return mi

func _make() -> Node3D:
	var n := Node3D.new(); n.name = "Ruderboot"
	var wood := _mat(Color(0.5, 0.33, 0.18)); var dark := _mat(Color(0.33, 0.21, 0.11))
	_box(Vector3(1.0, 0.08, 2.6), Vector3(0, 0.05, 0), dark, n)                  # Boden
	for sx in [-1, 1]:
		_box(Vector3(0.08, 0.42, 2.5), Vector3(0.52 * sx, 0.25, 0), wood, n)       # Seitenwände
		_box(Vector3(0.08, 0.42, 0.75), Vector3(0.3 * sx, 0.25, -1.48), wood, n, Vector3(0, -0.6 * sx, 0))   # Bug
	_box(Vector3(1.0, 0.42, 0.08), Vector3(0, 0.25, 1.27), wood, n)               # Heck
	_box(Vector3(1.0, 0.06, 0.3), Vector3(0, 0.3, 0.2), dark, n)                  # Ruderbank
	for sx in [-1, 1]:
		var pivot := Node3D.new(); pivot.position = Vector3(0.55 * sx, 0.45, 0.1); n.add_child(pivot)
		var o := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.025; cm.bottom_radius = 0.025; cm.height = 1.9; cm.material = wood
		o.mesh = cm; o.rotation = Vector3(0, 0, 1.2 * sx); o.position = Vector3(0.75 * sx, -0.25, 0); pivot.add_child(o)
		_box(Vector3(0.05, 0.25, 0.14), Vector3(1.55 * sx, -0.62, 0), wood, pivot)
		oars.append(pivot)
	return n

func has_boat() -> bool: return world.surv.owns("boat")

## Tiefes Wasser an einer Stelle?
func deep(p: Vector3) -> bool: return world.h(p.x, p.z) < world.WATER_H - 0.35

func near_boat(pos: Vector3) -> bool:
	return placed and not on and node.global_position.distance_to(Vector3(pos.x, node.global_position.y, pos.z)) < 3.0

## Ufer vor dem Spieler mit Wasser davor → Platz fürs Boot
func launch_spot() -> Variant:
	var pl = world.player
	var fwd := Vector3(-sin(pl.yaw), 0, -cos(pl.yaw))
	for k in range(2, 10):
		var p: Vector3 = pl.global_position + fwd * (k * 0.5)
		if deep(p): return Vector3(p.x, world.WATER_H, p.z)
	return null

func prompt() -> String:
	if on:
		return "E  Aussteigen" if _land_ahead() != null else "Rudern: WASD · Shift schneller"
	if near_boat(world.player.global_position): return "E  Ins Boot steigen"
	if has_boat() and not placed and launch_spot() != null: return "E  Boot zu Wasser lassen"
	return ""

func act() -> bool:
	if on:
		var l = _land_ahead()
		if l == null: world.toast("Hier ist kein Ufer – ruder näher an Land."); return true
		_leave(l); return true
	if near_boat(world.player.global_position): _board(); return true
	if has_boat() and not placed:
		var s = launch_spot()
		if s == null: return false
		placed = true; node.visible = true
		node.global_position = s; node.rotation.y = world.player.yaw
		world.sound.play("splash", s, -2.0)
		world.toast("Dein Ruderboot liegt im Wasser – E zum Einsteigen.")
		return true
	return false

func _board() -> void:
	var pl = world.player
	on = true
	var bp: Vector3 = node.global_position
	pl.model_yaw = node.global_rotation.y - PI
	remove_child(node); pl.add_child(node); node.position = Vector3.ZERO; node.rotation = Vector3.ZERO
	pl.global_position = Vector3(bp.x, world.WATER_H - 0.12, bp.z)
	pl.model.position = Vector3(0, 0.2, 0.15)
	pl.velocity = Vector3.ZERO
	world.sound.play("splash", pl.global_position, -6.0, 1.4)

func _leave(land: Vector3) -> void:
	var pl = world.player
	on = false
	var at: Vector3 = pl.global_position
	pl.remove_child(node); add_child(node)
	node.global_position = Vector3(at.x, world.WATER_H - 0.12, at.z); node.rotation.y = pl.model_yaw + PI
	pl.model.position = Vector3.ZERO
	pl.global_position = land + Vector3(0, 0.4, 0)
	pl.velocity = Vector3.ZERO

func _land_ahead() -> Variant:
	var pl = world.player
	for a in [0.0, 0.7, -0.7, 1.4, -1.4, PI]:
		var dir := Vector3(-sin(pl.model_yaw + a), 0, -cos(pl.model_yaw + a))
		for k in range(2, 7):
			var p: Vector3 = pl.global_position + dir * (k * 0.5)
			var y: float = world.h(p.x, p.z)
			if y > world.WATER_H + 0.15:
				var q: Vector3 = p + dir * 1.0            # ein Stück an Land
				return Vector3(q.x, world.h(q.x, q.z), q.z)
	return null

## Bewegung im Boot (vom Spieler pro Physik-Schritt aufgerufen)
func move(pl, dir: Vector3, fast: bool, dt: float) -> void:
	var spd := FAST if fast else SPEED
	var want := dir * spd
	pl.velocity.x = move_toward(pl.velocity.x, want.x, 6.0 * dt)
	pl.velocity.z = move_toward(pl.velocity.z, want.z, 6.0 * dt)
	pl.velocity.y = 0.0
	var np: Vector3 = pl.global_position + Vector3(pl.velocity.x, 0, pl.velocity.z) * dt
	if not deep(np):
		pl.velocity.x = 0.0; pl.velocity.z = 0.0
	else:
		pl.global_position = Vector3(np.x, world.WATER_H - 0.12 + sin(world.clock * 1.7) * 0.03, np.z)
	var hs := Vector2(pl.velocity.x, pl.velocity.z).length()
	if hs > 0.3: pl.model_yaw = lerp_angle(pl.model_yaw, atan2(-pl.velocity.x, -pl.velocity.z), clampf(dt * 3.0, 0.0, 1.0))
	node.rotation.y = pl.model_yaw + PI - pl.rotation.y
	pl.model.rotation.y = pl.model_yaw   # sitzt mit dem Rücken zum Bug (rudert)
	_row += dt * (hs * 0.9)
	for i in oars.size():
		var o: Node3D = oars[i]
		o.rotation = Vector3(sin(_row * 3.0) * 0.5, 0, 0)
	pl.model.play("Sitting_Idle", 0.25)

func save_state() -> Dictionary:
	var p: Vector3 = node.global_position
	return {"placed": placed or on, "p": [p.x, p.z], "rot": node.global_rotation.y}

func load_state(d: Dictionary) -> void:
	if bool(d.get("placed", false)):
		var a: Array = d.get("p", [0, 0])
		placed = true; node.visible = true
		node.global_position = Vector3(float(a[0]), world.WATER_H - 0.12, float(a[1])); node.rotation.y = float(d.get("rot", 0.0))
