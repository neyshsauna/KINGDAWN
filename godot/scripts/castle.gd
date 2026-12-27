extends RefCounted
## Burgen und Ringmauern wie im Web-Spiel (vWall/Festungen): Steinmauer mit Zinnen und Fundament,
## Rundtürme mit Ziegelhaube, Torhaus mit offenen Flügeln und Fallgitter, Bergfried mit Ecktürmchen und Fahne.
## Dörfer bekommen je nach Stufe eine Palisade oder eine Steinmauer. Alles folgt dem Gelände.

const V := "res://assets/village/"
const Pieces := preload("res://scripts/pieces.gd")
static var _m := {}
static var walk: Array = []   # Wehrgang-Punkte des zuletzt gebauten Rings [Oberkante, Richtung] – für Mauerschützen

static func mat(key: String, col := Color.WHITE) -> Material:
	var k := key + (col.to_html() if key == "cloth" else "")
	if _m.has(k): return _m[k]
	var m := StandardMaterial3D.new()
	match key:
		"wall":
			m.albedo_texture = load(V + "T_UnevenBrick_BaseColor.png"); m.normal_enabled = true; m.normal_texture = load(V + "T_UnevenBrick_Normal.png")
			m.uv1_triplanar = true; m.uv1_scale = Vector3(0.45, 0.45, 0.45); m.albedo_color = Color(0.93, 0.9, 0.85); m.roughness = 0.92
		"roof":
			# Turmhelme mit dunklen Schindeln statt oranger Ziegel (Poly Haven roof_slates_02, CC0)
			m.albedo_texture = load(V + "ph/roof_slates_02_diff.jpg"); m.normal_enabled = true; m.normal_texture = load(V + "ph/roof_slates_02_nor.jpg")
			m.uv1_triplanar = true; m.uv1_scale = Vector3(0.6, 0.6, 0.6); m.roughness = 0.9; m.albedo_color = Color(0.58, 0.58, 0.62)
		"iron": m.albedo_color = Color(0.17, 0.16, 0.16); m.metallic = 0.6; m.roughness = 0.5
		"dark": m.albedo_color = Color(0.05, 0.045, 0.04); m.roughness = 1.0
		"cloth": m.albedo_color = col; m.roughness = 0.9; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_m[k] = m
	return m

static func _box(sz: Vector3, key: String, pos: Vector3, rot := 0.0, col := Color.WHITE) -> MeshInstance3D:
	var b := BoxMesh.new(); b.size = sz
	var mi := MeshInstance3D.new(); mi.mesh = b; mi.material_override = mat(key, col); mi.position = pos; mi.rotation.y = rot
	return mi

static func _cyl(r: float, hh: float, key: String, pos: Vector3, top := -1.0, seg := 14) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.top_radius = r if top < 0.0 else top; c.bottom_radius = r; c.height = hh; c.radial_segments = seg
	var mi := MeshInstance3D.new(); mi.mesh = c; mi.material_override = mat(key); mi.position = pos
	return mi

static func _body(parent: Node3D, shape: Shape3D, pos: Vector3, rot := 0.0) -> void:
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); cs.shape = shape
	sb.position = pos; sb.rotation.y = rot; sb.add_child(cs); parent.add_child(sb)

## Wimpel/Banner (hängend) in Reichsfarbe mit hellem Rand
static func banner(col: Color, w := 1.1, hh := 2.2) -> Node3D:
	var n := Node3D.new()
	n.add_child(_box(Vector3(w + 0.16, hh + 0.12, 0.03), "cloth", Vector3(0, -hh * 0.5, 0), 0.0, Color(0.85, 0.72, 0.35)))
	n.add_child(_box(Vector3(w, hh, 0.05), "cloth", Vector3(0, -hh * 0.5, 0.01), 0.0, col))
	n.add_child(_box(Vector3(w + 0.3, 0.08, 0.08), "iron", Vector3(0, 0.02, 0.02)))
	return n

## Fahne an Stange (Name „Tuch“ → realm._set_flag färbt um)
static func flag(col: Color, pole := 6.0) -> Node3D:
	var n := Node3D.new()
	n.add_child(_cyl(0.06, pole, "iron", Vector3(0, pole * 0.5, 0), -1.0, 6))
	var t := _box(Vector3(1.6, 1.0, 0.04), "cloth", Vector3(0.82, pole - 0.6, 0), 0.0, col); t.name = "Tuch"; n.add_child(t)
	return n

## Mauerstück: Länge L, Höhe H über dem tiefsten Punkt, Dicke T, Zinnen außen (+Z), Brüstung innen
static func wall_seg(L: float, H: float, T: float) -> Node3D:
	var n := Node3D.new(); n.set_meta("novox", true)   # grob gerastert von voxelize.gd, nicht fein von vox_mesh.gd
	n.add_child(_box(Vector3(L, H + 3.0, T), "wall", Vector3(0, (H - 3.0) * 0.5, 0)))
	n.add_child(_box(Vector3(L + 0.05, 0.35, T + 0.3), "wall", Vector3(0, H - 0.1, 0)))   # Gesims
	var k := maxi(1, int(L / 1.5))
	for i in k:
		var x := -L * 0.5 + (i + 0.5) * L / k
		n.add_child(_box(Vector3(L / k * 0.55, 0.95, 0.45), "wall", Vector3(x, H + 0.55, T * 0.5 - 0.2)))
	n.add_child(_box(Vector3(L, 0.45, 0.3), "wall", Vector3(0, H + 0.25, -T * 0.5 + 0.15)))
	return n

## Rundturm mit Zinnenkranz und Ziegelhaube, optional Banner außen
static func tower(r: float, H: float, roof := true) -> Node3D:
	var n := Node3D.new(); n.set_meta("novox", true)   # grob gerastert von voxelize.gd, nicht fein von vox_mesh.gd
	n.add_child(_cyl(r, H + 3.0, "wall", Vector3(0, (H - 3.0) * 0.5, 0), -1.0, 16))
	n.add_child(_cyl(r + 0.25, 0.4, "wall", Vector3(0, H + 0.1, 0), -1.0, 16))
	for i in 12:
		var a := TAU * i / 12.0
		n.add_child(_box(Vector3(0.7, 0.9, 0.45), "wall", Vector3(cos(a) * (r + 0.05), H + 0.75, sin(a) * (r + 0.05)), -a + PI * 0.5))
	if roof:
		n.add_child(_cyl(r * 0.92, 1.2, "wall", Vector3(0, H + 0.9, 0), -1.0, 16))
		n.add_child(_cyl(r + 0.55, r * 1.7, "roof", Vector3(0, H + 1.5 + r * 0.85, 0), 0.0, 16))
	for i in 3:   # Schießscharten
		var a := TAU * i / 3.0 + 0.5
		n.add_child(_box(Vector3(0.22, 1.1, 0.3), "dark", Vector3(cos(a) * r, H * 0.55, sin(a) * r), -a + PI * 0.5))
	return n

## Torhaus: zwei Vierecktürme, Torbogen, Fallgitter oben, Flügel offen (Name „Tor“)
static func gatehouse(H: float, T: float, col: Color) -> Node3D:
	var n := Node3D.new(); n.set_meta("novox", true)   # grob gerastert von voxelize.gd, nicht fein von vox_mesh.gd
	for sx in [-1.0, 1.0]:
		n.add_child(_box(Vector3(3.2, H + 6.5, T + 1.6), "wall", Vector3(sx * 3.6, (H + 0.5) * 0.5, 0)))
		for i in 3:
			n.add_child(_box(Vector3(0.7, 0.9, 0.5), "wall", Vector3(sx * 3.6 + (i - 1) * 1.1, H + 3.9, (T + 1.6) * 0.5 - 0.2)))
		n.add_child(_box(Vector3(0.22, 1.2, 0.3), "dark", Vector3(sx * 3.6, H * 0.6, (T + 1.6) * 0.5)))
	n.add_child(_box(Vector3(4.2, 2.2, T + 1.2), "wall", Vector3(0, H + 1.6, 0)))           # Torbogen-Sturz
	n.add_child(_box(Vector3(4.4, 0.4, T + 1.4), "wall", Vector3(0, H + 0.4, 0)))
	for i in 5:   # Zinnen über dem Tor
		n.add_child(_box(Vector3(0.55, 0.8, 0.45), "wall", Vector3(-1.6 + i * 0.8, H + 3.1, (T + 1.2) * 0.5 - 0.2)))
	for i in 7:   # hochgezogenes Fallgitter
		n.add_child(_box(Vector3(0.08, 1.6, 0.08), "iron", Vector3(-1.8 + i * 0.6, H - 0.2, 0.3)))
	n.add_child(_box(Vector3(4.0, 0.1, 0.1), "iron", Vector3(0, H - 0.9, 0.3)))
	var g := Node3D.new(); g.name = "Tor"; n.add_child(g)
	for side in [-1.0, 1.0]:
		var leaf := Node3D.new(); leaf.position = Vector3(2.0 * side, 0, -T * 0.5 + 0.2); leaf.rotation.y = side * -1.35; g.add_child(leaf)
		leaf.add_child(_box(Vector3(1.95, H - 0.4, 0.16), "plank" if false else "wall", Vector3(-side * 0.98, (H - 1.0) * 0.5 - 0.3, 0)))   # reicht 0,6 m unter den Torboden: offen über abfallendem Gelände schwebt der Flügel nicht
		for y in [0.8, H - 2.0]: leaf.add_child(_box(Vector3(1.9, 0.12, 0.2), "iron", Vector3(-side * 0.98, y, 0)))
	(g.get_child(0).get_child(0) as MeshInstance3D).material_override = Pieces._mat("plank")
	(g.get_child(1).get_child(0) as MeshInstance3D).material_override = Pieces._mat("plank")
	var b := banner(col, 1.3, 2.6); b.position = Vector3(0, H + 0.2, (T + 1.2) * 0.5 + 0.05); n.add_child(b)
	return n

## Bergfried: Viereckturm mit Ecktürmchen, Tür, Fenstern und Fahne
static func keep(w: float, H: float, col: Color, door_y := 0.0) -> Node3D:   # door_y: Boden vor der Tür über dem Turmfuß
	var n := Node3D.new(); n.set_meta("novox", true)   # grob gerastert von voxelize.gd, nicht fein von vox_mesh.gd
	n.add_child(_box(Vector3(w, H + 3.0, w), "wall", Vector3(0, (H - 3.0) * 0.5, 0)))
	n.add_child(_box(Vector3(w + 0.5, 0.45, w + 0.5), "wall", Vector3(0, H, 0)))
	for s in 4:
		var rot := s * PI * 0.5
		for i in 5:
			var p := Vector3(-w * 0.4 + i * w * 0.2, H + 0.65, w * 0.5).rotated(Vector3.UP, rot)
			n.add_child(_box(Vector3(0.75, 0.9, 0.45), "wall", p, rot))
		for y in [H * 0.45, H * 0.72]:
			n.add_child(_box(Vector3(0.5, 1.2, 0.2), "dark", Vector3(0, y, w * 0.5).rotated(Vector3.UP, rot), rot))
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			var t := tower(1.05, H + 1.6, true); t.position = Vector3(cx * w * 0.5, 0, cz * w * 0.5); n.add_child(t)
	n.add_child(_box(Vector3(1.6, 2.6, 0.25), "dark", Vector3(0, door_y + 1.3, w * 0.5)))
	n.add_child(_box(Vector3(1.4, 2.4, 0.12), "wall", Vector3(0, door_y + 1.2, w * 0.5 + 0.1)))
	(n.get_child(n.get_child_count() - 1) as MeshInstance3D).material_override = Pieces._mat("plank")
	var f := flag(col, 5.0); f.position = Vector3(0, H + 0.2, 0); n.add_child(f)
	var b := banner(col, 1.6, 3.4); b.position = Vector3(0, H - 1.0, w * 0.5 + 0.05); n.add_child(b)
	return n

## Ringmauer um c (Vieleck mit `sides` Ecken, Radius R). gates = Kanten-Indizes mit Tor.
## style "stone": Steinmauer + Rundtürme + Torhäuser; "pal": Palisade mit Holztoren.
## Liefert die Tor-Mitten (Weltkoordinaten), damit Straßen/Wege dort ankommen.
static var probe: Array = []
static func ring(world, root: Node3D, c: Vector3, R: float, sides: int, style: String, gates: Array, col: Color, H := 6.0, a0 := 0.0, skip := Callable()) -> Array:
	var gp := []
	walk = []
	var T := 2.0
	var n0 := root.get_child_count()
	var pts := []
	for i in sides:
		var a := a0 + TAU * i / sides
		pts.append(c + Vector3(cos(a) * R, 0, sin(a) * R))
	for i in sides:
		var p0: Vector3 = pts[i]; var p1: Vector3 = pts[(i + 1) % sides]
		var dir := (p1 - p0); dir.y = 0; var L := dir.length(); dir /= L
		var rot := atan2(-dir.z, dir.x) + PI   # lokale X entlang der Kante (gespiegelt), +Z zeigt nach außen
		var parts := [[0.0, L]]
		if gates.has(i): parts = [[0.0, L * 0.5 - (4.2 if style == "stone" else 2.2)], [L * 0.5 + (4.2 if style == "stone" else 2.2), L]]
		for pr in parts:
			# 2 m Platz nur für die Ecktürme; am Tor schließt die Mauer ans Torhaus an (sonst 1 m Lücke neben dem Tor)
			var l0: float = pr[0] + (2.0 if style == "stone" and pr[0] == 0.0 else 0.0); var l1: float = pr[1] - (2.0 if style == "stone" and pr[1] == L else 0.0)
			if l1 - l0 < 0.8: continue
			if style == "stone":
				# in Stücke ≤ 6 m, jedes auf eigener Geländehöhe
				var k := maxi(1, ceili((l1 - l0) / 6.0))
				for j in k:
					var s0 := l0 + (l1 - l0) * j / k; var s1 := l0 + (l1 - l0) * (j + 1) / k
					var m := p0 + dir * ((s0 + s1) * 0.5)
					var y: float = minf(minf(world.h(m.x, m.z), world.h((p0 + dir * s0).x, (p0 + dir * s0).z)), world.h((p0 + dir * s1).x, (p0 + dir * s1).z))
					if y < world.WATER_H + 0.3: continue   # keine Mauer im Wasser
					if skip.is_valid() and skip.call(m): continue   # Lücke an eigenen Gebäuden
					var seg := wall_seg(s1 - s0 + 0.05, H, T); seg.position = Vector3(m.x, y - 0.2, m.z) - root.global_position; seg.rotation.y = rot
					root.add_child(seg)
					# Mauerkörper bis zur Wehrgang-Oberkante (begehbar) + äußere Zinnen-Brüstung
					var bs := BoxShape3D.new(); bs.size = Vector3(s1 - s0, H + 2.0, T)
					_body(root, bs, Vector3(m.x, y - 0.2 + (H - 2.0) * 0.5, m.z) - root.global_position, rot)
					var ps := BoxShape3D.new(); ps.size = Vector3(s1 - s0, 1.2, 0.5)
					var outw := Vector3(dir.z, 0, -dir.x)
					_body(root, ps, Vector3(m.x, y - 0.2 + H + 0.6, m.z) + outw * (T * 0.5 - 0.25) - root.global_position, rot)
					walk.append([Vector3(m.x, y - 0.2 + H, m.z), dir])
					for q in maxi(1, int((s1 - s0) / 2.2)):
						var op := p0 + dir * (s0 + (q + 0.5) * (s1 - s0) / maxi(1, int((s1 - s0) / 2.2)))
						world.add_obstacle(op, 1.6)
			else:
				var k := maxi(1, roundi((l1 - l0) / 4.0))
				for j in k:
					var s0 := l0 + (l1 - l0) * j / k; var s1 := l0 + (l1 - l0) * (j + 1) / k
					var m := p0 + dir * ((s0 + s1) * 0.5)
					if world.h(m.x, m.z) < world.WATER_H + 0.3: continue
					if skip.is_valid() and skip.call(m): continue
					if OS.get_environment("WALLPROBE") == "1": probe.append(Vector3(m.x, world.h(m.x, m.z), m.z))   # Test: Bauhöhe merken
					var seg: Node3D = Pieces.palisade(); seg.scale.x = (s1 - s0) / 4.0
					seg.position = Vector3(m.x, world.h(m.x, m.z) - 0.15, m.z) - root.global_position; seg.rotation.y = rot
					root.add_child(seg)
					var bs := BoxShape3D.new(); bs.size = Vector3(s1 - s0, 3.0, 0.6)
					_body(root, bs, Vector3(m.x, world.h(m.x, m.z) + 1.5, m.z) - root.global_position, rot)
					world.add_obstacle(m, 1.5); world.add_obstacle(p0 + dir * s0, 1.0)
		if gates.has(i):
			var gm := p0 + dir * (L * 0.5)
			gp.append(gm)
			if style == "stone":
				var gy: float = minf(world.h(gm.x, gm.z), minf(world.h(gm.x + dir.x * 3.6, gm.z + dir.z * 3.6), world.h(gm.x - dir.x * 3.6, gm.z - dir.z * 3.6)))
				var gh := gatehouse(H, T, col); gh.position = Vector3(gm.x, gy - 0.2, gm.z) - root.global_position; gh.rotation.y = rot; root.add_child(gh)
				for sx in [-1.0, 1.0]:
					var tp: Vector3 = gm + dir * (sx * 3.6)
					var bs := BoxShape3D.new(); bs.size = Vector3(3.2, H + 4.0, T + 1.6)
					_body(root, bs, Vector3(tp.x, gy + (H + 4.0) * 0.5, tp.z) - root.global_position, rot)
					world.add_obstacle(tp, 2.2)
			else:
				var pg: Node3D = Pieces.palisade_gate(); pg.position = Vector3(gm.x, world.h(gm.x, gm.z) - 0.1, gm.z) - root.global_position; pg.rotation.y = rot
				var tor: Node3D = pg.get_node("Tor")
				tor.get_node("L").rotation.y = 1.3; tor.get_node("R").rotation.y = -1.3   # offen
				root.add_child(pg)
				for sx in [-1.9, 1.9]: world.add_obstacle(gm + dir * sx, 0.6)
	# Treppe auf den Wehrgang: an der Mauer neben jedem Tor, quer von innen hinauf
	if style == "stone":
		for gi in gates:
			var e := (int(gi) + 1) % sides
			var q0: Vector3 = pts[e]; var q1: Vector3 = pts[(e + 1) % sides]
			_ramp(world, root, (q0 + q1) * 0.5, (q1 - q0).normalized(), H, T)
	# Ecktürme (Stein) bzw. Eckpfosten (Palisade)
	for i in sides:
		var p: Vector3 = pts[i]
		if world.h(p.x, p.z) < world.WATER_H + 0.3: continue
		if style == "stone":
			var ty: float = world.h(p.x, p.z)
			for o in [Vector2(2.6, 0), Vector2(-2.6, 0), Vector2(0, 2.6), Vector2(0, -2.6)]: ty = minf(ty, world.h(p.x + o.x, p.z + o.y))
			var t := tower(2.7, H + 2.5, true); t.position = Vector3(p.x, ty - 0.2, p.z) - root.global_position; root.add_child(t)
			if i % 2 == 0:
				var out := (p - c); out.y = 0; out = out.normalized()
				var b := banner(col, 1.1, 2.4); b.position = t.position + out * 2.75 + Vector3(0, H + 1.6, 0); b.rotation.y = atan2(out.x, out.z); root.add_child(b)
			var cs := CylinderShape3D.new(); cs.radius = 2.7; cs.height = H + 4.0
			_body(root, cs, Vector3(p.x, ty + (H + 4.0) * 0.5, p.z) - root.global_position)
			world.add_obstacle(p, 3.3)
		else:
			var post := _cyl(0.28, 3.4, "wall", Vector3(p.x, world.h(p.x, p.z) + 1.5, p.z) - root.global_position, 0.2, 8)
			post.material_override = Pieces._mat("bark"); root.add_child(post)
	# Fackeln an den Toren (nur Flammen, Licht kostet auf dem iPad zu viel)
	if Models.vox: load("res://scripts/voxelize.gd").run(world, root, root.get_children().slice(n0))   # Würfelstil
	return gp

## Rauch aus Schornstein/Esse (stark = Schmiede/Werk); dazu ein kleiner Kamin auf dem Dach
static func smoke(parent: Node3D, pos: Vector3, strength := 1.0) -> void:
	var ch := _cyl(0.32, 1.4, "wall", pos + Vector3(0, -0.5, 0), -1.0, 8); parent.add_child(ch)
	var sm := CPUParticles3D.new(); sm.name = "Rauch"; sm.amount = int(6 + 8 * strength); sm.lifetime = 4.5; sm.local_coords = false
	var q := QuadMesh.new(); q.size = Vector2(0.8, 0.8) * (0.7 + strength * 0.5); q.material = Pieces._mat("smoke"); sm.mesh = q
	sm.direction = Vector3.UP; sm.spread = 10; sm.gravity = Vector3(0.25, 0.35, 0.1); sm.initial_velocity_min = 0.5; sm.initial_velocity_max = 0.9
	sm.scale_amount_min = 1.0; sm.scale_amount_max = 2.4
	var sc := Curve.new(); sc.add_point(Vector2(0, 0.5)); sc.add_point(Vector2(1, 1.6)); sm.scale_amount_curve = sc
	var g := Gradient.new(); g.set_color(0, Color(0.42, 0.4, 0.38, 0.5 * (0.6 + strength * 0.4))); g.set_color(1, Color(0.65, 0.65, 0.68, 0.0)); sm.color_ramp = g
	sm.position = pos + Vector3(0, 0.3, 0); sm.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 14, 8))
	sm.set_meta("nomerge", true)
	parent.add_child(sm)
	if strength >= 1.0:   # Funken aus der Esse
		var sp := CPUParticles3D.new(); sp.amount = 6; sp.lifetime = 1.0; sp.local_coords = false
		var q2 := QuadMesh.new(); q2.size = Vector2(0.08, 0.08); q2.material = Pieces._mat("flame"); sp.mesh = q2
		sp.direction = Vector3.UP; sp.spread = 25; sp.gravity = Vector3(0, -1.5, 0); sp.initial_velocity_min = 1.5; sp.initial_velocity_max = 3.0
		var gr := Gradient.new(); gr.set_color(0, Color(1, 0.75, 0.3, 1)); gr.set_color(1, Color(1, 0.3, 0.05, 0)); sp.color_ramp = gr
		sp.position = pos + Vector3(0, 0.3, 0); sp.set_meta("nomerge", true); parent.add_child(sp)

## Treppe innen an der Mauer vom Boden auf den Wehrgang (begehbar für den Spieler)
static func _ramp(world, root: Node3D, mid: Vector3, dir: Vector3, H: float, T: float) -> void:
	var inw := Vector3(-dir.z, 0, dir.x)
	var mb := mid + inw * (T * 0.5 - 0.2)                     # oben: Innenkante der Mauer
	var yb: float = minf(world.h(mid.x, mid.z), minf(world.h(mid.x + dir.x * 3.0, mid.z + dir.z * 3.0), world.h(mid.x - dir.x * 3.0, mid.z - dir.z * 3.0))) - 0.2 + H
	var lr := H * 1.7
	var a: Vector3 = mb + inw * lr
	var ya: float = world.h(a.x, a.z)
	if yb - ya < 1.0: return
	a.y = ya; var b := Vector3(mb.x, yb, mb.z)
	var n := int(lr / 0.42)
	var rot := atan2(-inw.z, inw.x)
	for k in n:
		var q := a.lerp(b, (k + 1.0) / n)
		var hh := q.y - (ya - 0.8)
		root.add_child(_box(Vector3(lr / n + 0.03, hh, 1.8), "wall", Vector3(q.x, ya - 0.8 + hh * 0.5, q.z) - root.global_position, rot))
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(1.8, 0.3, a.distance_to(b) + 0.5); cs.shape = bs; sb.add_child(cs)
	var off := Vector3(0, -0.12, 0)
	sb.transform = Transform3D(Basis(), (a + b) * 0.5 + off - root.global_position).looking_at(b + off - root.global_position, Vector3.UP)
	root.add_child(sb)
	world.add_obstacle(a.lerp(b, 0.3), 1.2); world.add_obstacle(a.lerp(b, 0.7), 1.2)
