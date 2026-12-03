extends Node
## Eigene Belagerungsgeräte (Web v1.55): Rammbock rollt zum Burgtor und rammt es, Sturmleiter führt auf den Wehrgang,
## Katapult wirft Steine aufs Tor bzw. auf die Wachen. Nur vor feindlichen Burgen baubar.

var world
const RAM := 58
const LADDER := 59
const CAT := 60

func setup(w) -> void:
	world = w

## Modelle (Pieces.make ruft diese auf)
static func ram_model() -> Node3D:
	var N := load("res://scripts/norse.gd")
	var n := Node3D.new()
	for x in [-0.95, 0.95]:
		n.add_child(N._box(Vector3(0.2, 0.2, 4.2), "dark", Vector3(x, 0.55, 0)))
		for z in [-1.5, 1.5]:
			n.add_child(N._cyl(0.48, 0.16, "dark", Vector3(x * 1.12, 0.48, z), Vector3(0, 0, PI / 2), 12))
			n.add_child(N._box(Vector3(0.18, 2.1, 0.18), "wood", Vector3(x, 1.55, z)))
	# Satteldach gegen Pfeile
	for s in [-1.0, 1.0]: n.add_child(N._box(Vector3(1.35, 0.12, 4.4), "wood", Vector3(s * 0.55, 2.75, 0), Vector3(0, 0, s * 0.62)))
	n.add_child(N._box(Vector3(0.14, 0.14, 4.4), "dark", Vector3(0, 3.1, 0)))
	var log := Node3D.new(); log.name = "Balken"; log.position = Vector3(0, 2.2, 0); n.add_child(log)
	for z in [-1.0, 1.0]: log.add_child(N._box(Vector3(0.04, 0.8, 0.04), "dark", Vector3(0, -0.4, z)))
	log.add_child(N._cyl(0.24, 4.6, "wood", Vector3(0, -0.85, -0.3), Vector3(PI / 2, 0, 0), 10))
	log.add_child(N._cyl(0.27, 0.3, "iron", Vector3(0, -0.85, -2.55), Vector3(PI / 2, 0, 0), 10))
	return n

static func ladder_model(L := 9.0) -> Node3D:
	var N := load("res://scripts/norse.gd")
	var n := Node3D.new(); var lad := Node3D.new(); lad.name = "Leiter"; n.add_child(lad)
	for x in [-0.42, 0.42]: lad.add_child(N._box(Vector3(0.12, 0.12, L), "wood", Vector3(x, 0, -L * 0.5)))
	for i in int(L / 0.45): lad.add_child(N._box(Vector3(0.84, 0.07, 0.07), "dark", Vector3(0, 0.04, -0.3 - i * 0.45)))
	return n

static func catapult_model() -> Node3D:
	return load("res://scripts/siege.gd").catapult()

## Darf hier gebaut werden? (zusätzlich zu den normalen Regeln)
func check(id: int, pos: Vector3) -> String:
	var f = world.realm.hostile_fort_near(pos, 85.0 if id == CAT else 60.0)
	if f == null: return tr("nur vor einer feindlichen Burg (Rammbock/Leiter ≤ 60 m vom Tor, Katapult ≤ 85 m)")
	if id == LADDER and _wall_spot(f, pos).is_empty(): return tr("stell die Leiter direkt vor eine Burgmauer")
	return ""

func _wall_spot(f: Dictionary, pos: Vector3) -> Array:
	var best: Array = []; var bd := 12.0
	for w in f.get("walk", []):
		var top: Vector3 = w[0]
		var d := Vector2(top.x - pos.x, top.z - pos.z).length()
		if d < bd and (top - f["gate"]).length() > 7.0: bd = d; best = w
	return best

## Nach dem Platzieren: Leiter an die Mauer lehnen (Fuß draußen, oben über der Brüstung) + Kollision als Rampe
func placed(p: Dictionary) -> void:
	if int(p["id"]) != LADDER: return
	var f = world.realm.hostile_fort_near(p["pos"], 60.0)
	var top: Vector3; var outw: Vector3
	var w: Array = _wall_spot(f, p["pos"]) if f else []
	if not w.is_empty():
		top = w[0]; outw = Vector3(w[1].z, 0, -w[1].x)
		if (top + outw - f["pos"]).length() < (top - f["pos"]).length(): outw = -outw
	elif p["store"].has("lt"):   # Burg schon erobert: gespeicherte Lage nehmen
		var lt: Array = p["store"]["lt"]
		top = Vector3(lt[0], lt[1], lt[2]); outw = Vector3(lt[3], 0, lt[4])
	else: return
	p["store"]["lt"] = [top.x, top.y, top.z, outw.x, outw.z]
	var hi: Vector3 = top + outw * 1.15 + Vector3(0, 1.8, 0)          # über der äußeren Brüstung (Mauer 2 m dick, Brüstung 1,2 m)
	# Fuß so weit draußen, dass die Leiter höchstens ~40° steil ist (Gelände fällt vor der Mauer oft ab)
	var base: Vector3 = top + outw * 4.0
	for i in 40:
		base = top + outw * (1.15 + 3.0 + i * 0.5); base.y = world.h(base.x, base.z)
		if (hi.y - base.y) / ((base - hi) * Vector3(1, 0, 1)).length() <= 0.85: break
	var n: Node3D = p["node"]
	n.position = base; p["pos"] = base
	var dir: Vector3 = hi - base; var L := dir.length()
	for c in n.get_children(): c.queue_free()
	var m := ladder_model(L); n.add_child(m)
	m.look_at_from_position(Vector3.ZERO, dir, Vector3.UP); m.global_position = base
	# Rampe (dünne Box entlang der Leiter) + kleine Plattform oben über der Brüstung
	var sb := StaticBody3D.new(); n.add_child(sb); sb.global_position = base
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(1.0, 0.16, L); cs.shape = bs
	sb.add_child(cs); cs.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), dir * 0.5)
	var pc := CollisionShape3D.new(); var pb := BoxShape3D.new(); pb.size = Vector3(1.4, 0.16, 2.0); pc.shape = pb   # Steg über die Brüstung, dann runter auf den Wehrgang
	sb.add_child(pc); pc.transform = Transform3D(Basis.looking_at(-outw, Vector3.UP), (hi - base) - outw * 1.0 - Vector3(0, 0.08, 0))

func _process(dt: float) -> void:
	if world.player == null or world.build == null: return
	var pp: Vector3 = world.player.global_position
	for p in world.build.placed:
		var id := int(p["id"])
		if id == RAM: _ram(p, dt, pp)
		elif id == CAT: _cat(p, dt, pp)

func _ram(p: Dictionary, dt: float, pp: Vector3) -> void:
	var f = world.realm.hostile_fort_near(p["pos"], 70.0)
	var n: Node3D = p["node"]
	if f == null or not world.realm.gate_closed(f): return
	var out: Vector3 = (f["gate"] - f["pos"]); out.y = 0; out = out.normalized()
	var goal: Vector3 = f["gate"] + out * 2.6
	var pos: Vector3 = p["pos"]
	var d := Vector2(goal.x - pos.x, goal.z - pos.z)
	n.rotation.y = atan2(-d.x, -d.y) if d.length() > 0.3 else atan2(out.x, out.z)
	if d.length() > 0.4:
		if pp.distance_to(pos) > 9.0: return          # nur wenn du ihn anschiebst (≤ 9 m)
		var step: Vector2 = d.normalized() * minf(1.1 * dt, d.length())
		pos += Vector3(step.x, 0, step.y); pos.y = world.h(pos.x, pos.z)
		p["pos"] = pos; n.position = pos
		return
	# am Tor: Balken pendelt, alle 2 s ein Stoß
	var lg: Node3D = n.get_node_or_null("Balken")
	p["rt"] = float(p.get("rt", 0.0)) + dt
	if lg: lg.rotation.x = sin(float(p["rt"]) * PI) * 0.35
	if float(p["rt"]) >= 2.0:
		p["rt"] = 0.0
		world.realm.gate_hit(f, 10.0)
		if pp.distance_to(pos) < 25.0: world.player.shake(0.15)

func _cat(p: Dictionary, dt: float, pp: Vector3) -> void:
	p["ct"] = float(p.get("ct", 3.0)) - dt
	if float(p["ct"]) > 0.0: return
	p["ct"] = 7.0
	if pp.distance_to(p["pos"]) > 35.0: return       # schießt nur, wenn du dabei bist
	var f = world.realm.hostile_fort_near(p["pos"], 90.0)
	if f == null: return
	var tgt: Vector3; var on_gate := false
	if world.realm.gate_closed(f): tgt = f["gate"] + Vector3(0, 1.5, 0); on_gate = true
	else:
		var best = null; var bd := 70.0
		for g in f.get("guards", []) + f.get("archers", []):
			if is_instance_valid(g) and g.alive() and g.position.distance_to(p["pos"]) < bd: bd = g.position.distance_to(p["pos"]); best = g
		if best == null: return
		tgt = best.position
	var n: Node3D = p["node"]
	var dv: Vector3 = tgt - n.global_position
	n.rotation.y = atan2(-dv.x, -dv.z)
	_throw(n, tgt, f, on_gate)

func _throw(n: Node3D, tgt: Vector3, f: Dictionary, on_gate: bool) -> void:
	var arm: Node3D = n.find_child("Arm", true, false)
	if arm:
		var tw := create_tween(); tw.tween_property(arm, "rotation:x", -1.1, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.6); tw.tween_property(arm, "rotation:x", 0.55, 2.2)
	world.sound.play("chop", n.global_position + Vector3(0, 2, 0), 2.0, 0.6)
	var rock := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.3; sm.height = 0.55; sm.radial_segments = 8; sm.rings = 5
	sm.material = load("res://scripts/pieces.gd")._mat("stone"); rock.mesh = sm; add_child(rock)
	var a: Vector3 = n.global_position + Vector3(0, 4.0, 0)
	var dist := a.distance_to(tgt); var dur := clampf(dist / 20.0, 1.0, 3.0)
	var t := 0.0
	rock.global_position = a
	while t < dur and is_instance_valid(rock):
		await get_tree().process_frame
		t += get_process_delta_time()
		var k := t / dur
		rock.global_position = a.lerp(tgt, k) + Vector3(0, sin(k * PI) * dist * 0.3, 0)
	if is_instance_valid(rock): rock.queue_free()
	world.fx_hit(tgt, Color(0.45, 0.4, 0.35)); world.fx_smoke(tgt); world.sound.play("hit", tgt, 4.0, 0.5)
	if on_gate: world.realm.gate_hit(f, 24.0)
	else:
		for g in f.get("guards", []) + f.get("archers", []):
			if is_instance_valid(g) and g.alive() and g.position.distance_to(tgt) < 3.6: g.take_damage(14.0, world.player)
