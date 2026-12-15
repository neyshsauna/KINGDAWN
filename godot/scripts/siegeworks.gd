extends Node
## Eigene Belagerungsgeräte (Web v1.55): Rammbock rollt zum Burgtor und rammt es, Sturmleiter führt auf den Wehrgang,
## Katapult wirft Steine aufs Tor bzw. auf die Wachen. Nur vor feindlichen Burgen baubar.

var world
const RAM := 58
const LADDER := 59
const CAT := 60
const TOWER := 62
const TREB := 63
const GUN := 64
# Fernwaffen: Reichweite, Takt (s), Schaden am Tor, an Wachen
const RANGED := {60: [90.0, 7.0, 24.0, 14.0], 63: [115.0, 12.0, 40.0, 22.0], 64: [100.0, 9.0, 50.0, 30.0]}

func setup(w) -> void:
	world = w

## Modelle (Pieces.make ruft diese auf)
static func ram_model() -> Node3D:
	var N := load("res://scripts/norse.gd")
	var n := Node3D.new()
	for x in [-0.95, 0.95]:
		n.add_child(N._box(Vector3(0.2, 0.2, 4.2), "dark", Vector3(x, 0.55, 0)))
		for z in [-1.5, 1.5]:
			var rad := Node3D.new(); rad.name = "Rad%d" % n.get_child_count(); rad.position = Vector3(x * 1.12, 0.48, z); n.add_child(rad)
			rad.add_child(N._cyl(0.48, 0.16, "dark", Vector3.ZERO, Vector3(0, 0, PI / 2), 12))
			for k in 3: rad.add_child(N._box(Vector3(0.05, 0.86, 0.08), "wood", Vector3(0, 0, 0), Vector3(k * PI / 3.0, 0, 0)))   # Speichen (zeigen das Drehen)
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
	var f = world.realm.hostile_fort_near(pos, {CAT: 85.0, TREB: 110.0, GUN: 95.0}.get(id, 60.0))
	if f == null: return tr("nur vor einer feindlichen Burg (Rammbock/Leiter/Turm ≤ 60 m, Katapult ≤ 85 m, Kanone ≤ 95 m, Blide ≤ 110 m)")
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
	var fresh: bool = not p["store"].has("up")   # frisch gebaut → aufrichten, beim Laden sofort stehen
	p["store"]["up"] = 1
	for c in n.get_children(): c.queue_free()
	var m := ladder_model(L); n.add_child(m)
	m.look_at_from_position(Vector3.ZERO, dir, Vector3.UP); m.global_position = base
	if fresh:   # liegt erst flach auf dem Boden (Richtung Mauer) und richtet sich in 1,6 s auf
		var q1: Quaternion = m.quaternion
		var flat := Vector3(dir.x, 0.0, dir.z)
		var q0 := Basis.looking_at(flat.normalized() + Vector3(0, 0.05, 0), Vector3.UP).get_rotation_quaternion()
		m.quaternion = q0
		var tw := create_tween(); tw.tween_method(func(k: float): if is_instance_valid(m): m.quaternion = q0.slerp(q1, k), 0.0, 1.0, 1.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func(): world.sound.play("hit_wood", top, 2.0, 0.7))
	# Rampe (dünne Box entlang der Leiter) + kleine Plattform oben über der Brüstung
	var sb := StaticBody3D.new(); n.add_child(sb); sb.global_position = base
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(1.0, 0.16, L); cs.shape = bs
	sb.add_child(cs); cs.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), dir * 0.5)
	var pc := CollisionShape3D.new(); var pb := BoxShape3D.new(); pb.size = Vector3(1.4, 0.16, 2.0); pc.shape = pb   # Steg über die Brüstung, dann runter auf den Wehrgang
	sb.add_child(pc); pc.transform = Transform3D(Basis.looking_at(-outw, Vector3.UP), (hi - base) - outw * 1.0 - Vector3(0, 0.08, 0))
	if fresh:   # begehbar erst, wenn sie steht
		cs.disabled = true; pc.disabled = true
		get_tree().create_timer(1.7).timeout.connect(func(): if is_instance_valid(cs): cs.disabled = false; pc.disabled = false)

func _process(dt: float) -> void:
	if world.player == null or world.build == null: return
	var pp: Vector3 = world.player.global_position
	for p in world.build.placed:
		var id := int(p["id"])
		if id == RAM: _ram(p, dt, pp)
		elif id == TOWER: _tower(p, dt, pp)
		elif RANGED.has(id): _cat(p, dt, pp)

func _ram(p: Dictionary, dt: float, pp: Vector3) -> void:
	var f = world.realm.hostile_fort_near(p["pos"], 70.0)
	var n: Node3D = p["node"]
	if f != null and not world.realm.gate_closed(f) and bool(f.get("gbroken", false)): world.realm.crew_charge(p)   # Tor offen: Mannschaft stürmt
	if f == null or not world.realm.gate_closed(f): return
	var crew: int = world.realm.crew_at(p)
	var manned: bool = crew >= 2 or pp.distance_to(p["pos"]) <= 9.0   # Mannschaft (ab 2 Soldaten) oder du schiebst selbst
	var out: Vector3 = (f["gate"] - f["pos"]); out.y = 0; out = out.normalized()
	var goal: Vector3 = f["gate"] + out * 2.6
	var pos: Vector3 = p["pos"]
	var d := Vector2(goal.x - pos.x, goal.z - pos.z)
	n.rotation.y = atan2(-d.x, -d.y) if d.length() > 0.3 else atan2(out.x, out.z)
	if d.length() > 0.4:
		if not manned: return
		var step: Vector2 = d.normalized() * minf((1.1 if crew < 4 else 1.4) * dt, d.length())
		pos += Vector3(step.x, 0, step.y); pos.y = world.h(pos.x, pos.z)
		p["pos"] = pos; n.position = pos
		for r in n.find_children("Rad*", "", false, false): (r as Node3D).rotation.x -= step.length() / 0.48   # Räder rollen
		return
	if not manned: return   # ohne Mannschaft steht der Bock still
	# am Tor: Balken langsam zurückziehen (1,6 s), dann nach vorn schnellen (0,3 s) – Stoß beim Aufprall
	var lg: Node3D = n.get_node_or_null("Balken")
	var t0: float = float(p.get("rt", 0.0)); var t1: float = t0 + dt
	p["rt"] = t1
	if lg:
		if t1 < 1.6: lg.rotation.x = -0.55 * ease(t1 / 1.6, 0.6)
		else: lg.rotation.x = lerpf(-0.55, 0.18, ease(clampf((t1 - 1.6) / 0.3, 0.0, 1.0), 2.4))
	if t0 < 1.9 and t1 >= 1.9:   # Aufprall
		world.realm.gate_hit(f, 10.0 + 2.0 * mini(crew, 6))   # mehr Leute am Balken = härterer Stoß
		world.fx_smoke(f["gate"] + out * 0.6 + Vector3(0, 1.2, 0))
		if pp.distance_to(pos) < 25.0: world.player.shake(0.2)
		var tor: Node3D = f.get("gtor")
		if is_instance_valid(tor):   # Torflügel erzittern
			for i in 2:
				var leaf: Node3D = tor.get_child(i); var r0 := leaf.rotation
				var tw := create_tween(); tw.tween_property(leaf, "rotation:y", r0.y + (0.06 if i == 0 else -0.06), 0.06); tw.tween_property(leaf, "rotation:y", r0.y, 0.25)
	if t1 >= 2.3: p["rt"] = 0.0

func _cat(p: Dictionary, dt: float, pp: Vector3) -> void:
	var id := int(p["id"]); var R: Array = RANGED[id]
	var c0: float = float(p.get("ct", 3.0)); var c1 := c0 - dt
	p["ct"] = c1
	var n0: Node3D = p["node"]
	var manned: bool = pp.distance_to(p["pos"]) <= 35.0 or world.realm.crew_at(p) >= 2   # du oder eine Mannschaft
	if id == CAT and c0 > 3.2 and c1 <= 3.2 and manned and world.realm.hostile_fort_near(p["pos"], R[0]) != null:
		_wind(n0)   # Spannen: Arm wird mit der Ratsche heruntergezogen, Stein in die Schale
	if c1 > 0.0: return
	p["ct"] = R[1]
	if not manned: return       # schießt nur, wenn du oder eine Mannschaft dabei ist
	var f = world.realm.hostile_fort_near(p["pos"], R[0])
	if f == null: return
	if id == GUN:   # Kanone braucht Schwarzpulver (aus deinem Lager)
		if not world.surv.has_cost({"pulver": 1}):
			if not p.get("nopw", false): world.toast("Die Feldkanone braucht Schwarzpulver."); p["nopw"] = true
			return
		world.surv.pay({"pulver": 1}); p["nopw"] = false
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
	if id == CAT: _throw(n, tgt, f, on_gate)
	else: _shoot(n, id, tgt, f, on_gate)

## Blide (Arm schwingt hoch, Stein fliegt in hohem Bogen) und Feldkanone (Rückstoß, Rauch, flache Bahn)
func _shoot(n: Node3D, id: int, tgt: Vector3, f: Dictionary, on_gate: bool) -> void:
	var R: Array = RANGED[id]
	var a: Vector3 = n.global_position + Vector3(0, 5.0, 0)
	if id == TREB:
		var arm: Node3D = n.find_child("Arm", true, false)
		if arm:
			var hang := func(r: float):   # Gewicht und Schlinge hängen lotrecht weiter, während der Arm schwingt
				if not is_instance_valid(arm): return
				arm.rotation.x = r
				for c in arm.get_children(): if c.name in ["Gewicht", "Schlinge"]: c.rotation.x = -r
			var tw := create_tween(); tw.tween_method(hang, 0.8, -2.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_interval(0.8); tw.tween_method(hang, -2.0, 0.8, 4.0).set_trans(Tween.TRANS_SINE)
			await get_tree().create_timer(0.55).timeout
			a = arm.global_transform * Vector3(0, 0, -3.6) if is_instance_valid(arm) else a
		world.sound.play("chop", n.global_position + Vector3(0, 3, 0), 4.0, 0.45)
	else:
		var rohr: Node3D = n.find_child("Rohr", true, false)
		if rohr:
			a = rohr.global_transform * Vector3(0, 0, -1.9)
			var z0: float = rohr.position.z
			var tw := create_tween(); tw.tween_property(rohr, "position:z", z0 + 0.45, 0.06); tw.tween_property(rohr, "position:z", z0, 0.8)
		world.sound.play("cannon", a, 6.0, 0.9); world.fx_smoke(a); world.fx_smoke(a + Vector3(0, 0.4, 0))
	if world.player.global_position.distance_to(n.global_position) < 18.0: world.player.shake(0.12)
	var rock := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.4 if id == TREB else 0.18; sm.height = sm.radius * 2.0; sm.radial_segments = 8; sm.rings = 5
	sm.material = load("res://scripts/pieces.gd")._mat("stone" if id == TREB else "iron"); rock.mesh = sm; add_child(rock)
	var dist := a.distance_to(tgt); var dur := clampf(dist / (22.0 if id == TREB else 60.0), 0.6, 4.0); var arc: float = 0.35 if id == TREB else 0.06
	var t := 0.0
	rock.global_position = a
	while t < dur and is_instance_valid(rock):
		await get_tree().process_frame
		t += get_process_delta_time()
		var k := t / dur
		rock.global_position = a.lerp(tgt, k) + Vector3(0, sin(k * PI) * dist * arc, 0)
	if is_instance_valid(rock): rock.queue_free()
	if world.player.global_position.distance_to(tgt) < 30.0: world.player.shake(0.2)
	world.fx_hit(tgt, Color(0.45, 0.4, 0.35)); world.fx_smoke(tgt); world.sound.play("hit", tgt, 6.0, 0.4)
	if on_gate: world.realm.gate_hit(f, R[2])
	else:
		for g in f.get("guards", []) + f.get("archers", []):
			if is_instance_valid(g) and g.alive() and g.position.distance_to(tgt) < 4.0: g.take_damage(R[3], world.player)

## Belagerungsturm: rollt mit Mannschaft (≥ 3) oder dir (≤ 9 m) an die nächste Mauer, lässt die Brücke herab;
## danach steigt die Mannschaft über die Brücke auf den Wehrgang und stürmt (wie über eine Leiter)
func _tower(p: Dictionary, dt: float, pp: Vector3) -> void:
	if p["store"].has("lt"): return   # steht schon an der Mauer
	var f = world.realm.hostile_fort_near(p["pos"], 70.0)
	if f == null: return
	var n: Node3D = p["node"]
	if not p.has("goal"):
		var best: Array = []; var bd := 1e9
		for w in f.get("walk", []):
			var d := Vector2(w[0].x - p["pos"].x, w[0].z - p["pos"].z).length()
			if d < bd and (w[0] - f["gate"]).length() > 8.0: bd = d; best = w
		if best.is_empty(): return
		var top: Vector3 = best[0]; var outw := Vector3(best[1].z, 0, -best[1].x)
		if (top + outw - f["pos"]).length() < (top - f["pos"]).length(): outw = -outw
		p["goal"] = [top, outw]
	var top: Vector3 = p["goal"][0]; var outw: Vector3 = p["goal"][1]
	var stop: Vector3 = top + outw * 3.2
	var d := Vector2(stop.x - p["pos"].x, stop.z - p["pos"].z)
	var crew: int = world.realm.crew_at(p)
	var face := -outw
	n.rotation.y = lerp_angle(n.rotation.y, atan2(-face.x, -face.z), minf(1.0, dt * 2.0))
	if d.length() > 0.3:
		if crew < 3 and pp.distance_to(p["pos"]) > 9.0: return
		var step: Vector2 = d.normalized() * minf(0.6 * dt, d.length())
		var np: Vector3 = p["pos"] + Vector3(step.x, 0, step.y); np.y = world.h(np.x, np.z)
		p["pos"] = np; n.position = np
		for r in n.find_children("Rad*", "", false, false): r.rotation.x -= step.length() / 0.6
		return
	# angekommen: Brücke senken, Weg für die Mannschaft speichern (wie bei der Leiter)
	p["store"]["lt"] = [top.x, top.y, top.z, outw.x, outw.z]
	var br: Node3D = n.find_child("Bruecke", true, false)
	if br: create_tween().tween_property(br, "rotation:x", -PI / 2.0, 1.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	world.sound.play("hit_wood", top, 6.0, 0.6)
	world.toast("Der Belagerungsturm steht an der Mauer – die Brücke fällt!")
	world.realm.tower_ready(p)

func _wind(n: Node3D) -> void:
	var arm: Node3D = n.find_child("Arm", true, false)
	if arm == null: return
	var tw := create_tween(); tw.tween_property(arm, "rotation:x", 1.05, 3.0).set_trans(Tween.TRANS_SINE)
	for i in 8:   # Ratschen-Klicken
		get_tree().create_timer(0.3 + i * 0.35).timeout.connect(func(): if is_instance_valid(n): world.sound.play("hit_wood", n.global_position + Vector3(0, 1, 0), -10.0, 2.2))
	var cup: Node3D = arm.get_child(2) if arm.get_child_count() > 2 else null
	if cup and cup.get_node_or_null("Stein") == null:
		var rk := MeshInstance3D.new(); rk.name = "Stein"; var sm := SphereMesh.new(); sm.radius = 0.28; sm.height = 0.5; sm.radial_segments = 8; sm.rings = 5
		sm.material = load("res://scripts/pieces.gd")._mat("stone"); rk.mesh = sm; rk.position = Vector3(0, 0.28, 0); cup.add_child(rk)

func _throw(n: Node3D, tgt: Vector3, f: Dictionary, on_gate: bool) -> void:
	var arm: Node3D = n.find_child("Arm", true, false)
	var a: Vector3 = n.global_position + Vector3(0, 4.0, 0)
	if arm:
		var cup: Node3D = arm.get_child(2) if arm.get_child_count() > 2 else null
		var held = cup.get_node_or_null("Stein") if cup else null
		if held: held.queue_free()
		var tw := create_tween(); tw.tween_property(arm, "rotation:x", -1.1, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.5); tw.tween_property(arm, "rotation:x", 0.55, 1.6)
		await get_tree().create_timer(0.16).timeout   # Stein löst sich oben aus der Schale
		if is_instance_valid(cup): a = cup.global_position
	world.sound.play("chop", n.global_position + Vector3(0, 2, 0), 2.0, 0.6)
	world.player.shake(0.08) if world.player.global_position.distance_to(n.global_position) < 15.0 else null
	var rock := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.3; sm.height = 0.55; sm.radial_segments = 8; sm.rings = 5
	sm.material = load("res://scripts/pieces.gd")._mat("stone"); rock.mesh = sm; add_child(rock)
	var dist := a.distance_to(tgt); var dur := clampf(dist / 20.0, 1.0, 3.0)
	var t := 0.0
	rock.global_position = a
	while t < dur and is_instance_valid(rock):
		await get_tree().process_frame
		t += get_process_delta_time()
		var k := t / dur
		rock.global_position = a.lerp(tgt, k) + Vector3(0, sin(k * PI) * dist * 0.3, 0)
		rock.rotation += Vector3(0.25, 0.15, 0)
	if is_instance_valid(rock): rock.queue_free()
	if world.player.global_position.distance_to(tgt) < 30.0: world.player.shake(0.15)
	world.fx_hit(tgt, Color(0.45, 0.4, 0.35)); world.fx_smoke(tgt); world.sound.play("hit", tgt, 4.0, 0.5)
	if on_gate: world.realm.gate_hit(f, 24.0)
	else:
		for g in f.get("guards", []) + f.get("archers", []):
			if is_instance_valid(g) and g.alive() and g.position.distance_to(tgt) < 3.6: g.take_damage(14.0, world.player)
