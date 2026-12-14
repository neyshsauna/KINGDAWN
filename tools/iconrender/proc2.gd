extends RefCounted
# Zweite Runde eigener Modelle: detaillierter, mehr Teile, klarere Farben
const P := preload("res://proc.gd")

static func obj(path: String, tint := Color(1, 1, 1)) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = load(path)
	for s in mi.mesh.get_surface_count():
		var mt = mi.mesh.surface_get_material(s)
		if mt is StandardMaterial3D:
			var d: StandardMaterial3D = mt.duplicate(); d.albedo_color = d.albedo_color.linear_to_srgb() * tint; mi.set_surface_override_material(s, d)
	return mi

static func torus(r_in: float, r_out: float, seg := 16) -> TorusMesh:
	var t := TorusMesh.new(); t.inner_radius = r_in; t.outer_radius = r_out; t.rings = seg; t.ring_segments = 8; return t

static func seg(n: Node3D, a: Vector3, b: Vector3, r1: float, r2: float, mat: Material) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = P.cyl(r2, r1, a.distance_to(b), 6); mi.material_override = mat
	mi.position = (a + b) * 0.5; mi.quaternion = Quaternion(Vector3.UP, (b - a).normalized()); n.add_child(mi)

static func gun(n: Node3D, wood: Color, barrel_len: float, kind: String) -> void:
	var w := P.m(wood, 0, 0.55); var wd := P.m(wood.darkened(0.25), 0, 0.6)
	var iron := P.m(Color(0.32, 0.33, 0.36), 0.9, 0.35); var brass := P.m(Color(0.86, 0.66, 0.28), 0.95, 0.3)
	# Kolben: breit hinten, schmal zum Griff
	P.put(n, P.box(0.13, 0.34, 0.55), w, Vector3(0, -0.08, -0.95), Vector3(-8, 0, 0))
	P.put(n, P.box(0.11, 0.16, 0.5), w, Vector3(0, 0.0, -0.5), Vector3(-4, 0, 0))
	P.put(n, P.box(0.10, 0.12, barrel_len * 0.75), w, Vector3(0, 0.02, -0.25 + barrel_len * 0.375))
	P.put(n, P.box(0.14, 0.36, 0.04), wd, Vector3(0, -0.08, -1.23), Vector3(-8, 0, 0))
	P.put(n, P.cyl(0.035, 0.04, barrel_len, 10), iron, Vector3(0, 0.1, -0.25 + barrel_len * 0.5), Vector3(90, 0, 0))
	for z in [0.25, 0.6, 0.95]:
		if z < barrel_len * 0.75: P.put(n, P.cyl(0.05, 0.05, 0.035, 10), brass, Vector3(0, 0.08, -0.25 + z), Vector3(90, 0, 0))
	P.put(n, P.box(0.13, 0.1, 0.2), brass if kind != "rifle" else iron, Vector3(0, 0.06, -0.32))
	P.put(n, torus(0.05, 0.075, 12), iron, Vector3(0, -0.07, -0.33), Vector3(0, 90, 0))
	match kind:
		"musket":
			P.put(n, P.box(0.04, 0.12, 0.04), iron, Vector3(0.07, 0.16, -0.36), Vector3(-30, 0, 0))   # Hahn
		"rifle":
			P.put(n, P.cyl(0.045, 0.045, 0.45, 10), iron, Vector3(0, 0.22, -0.2), Vector3(90, 0, 0))   # Zielfernrohr
			for z in [-0.42, 0.02]: P.put(n, P.cyl(0.06, 0.06, 0.06, 10), iron, Vector3(0, 0.22, z), Vector3(90, 0, 0))
		"repeat":
			P.put(n, P.cyl(0.03, 0.03, barrel_len * 0.8, 8), brass, Vector3(0, 0.02, -0.15 + barrel_len * 0.4), Vector3(90, 0, 0))   # Röhrenmagazin
			P.put(n, torus(0.05, 0.08, 12), iron, Vector3(0, -0.12, -0.42), Vector3(0, 90, 0))   # Unterhebel

static func build(kind: String, e: Dictionary) -> Node3D:
	var n := Node3D.new()
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	match kind:
		"coins":
			for st in [[Vector3(-0.28, 0, 0.1), 6], [Vector3(0.2, 0, -0.05), 9], [Vector3(0.0, 0, 0.42), 4]]:
				for i in st[1]:
					var c := obj("res://m/Coin.obj", Color(1.1, 1.05, 0.95)); n.add_child(c)
					c.rotation_degrees = Vector3(90, rng.randf() * 360.0, 0); c.scale = Vector3.ONE * 0.9
					c.position = st[0] + Vector3(rng.randf_range(-0.02, 0.02), i * 0.085, rng.randf_range(-0.02, 0.02))
			for i in 3:
				var c := obj("res://m/Coin.obj", Color(1.1, 1.05, 0.95)); n.add_child(c); c.scale = Vector3.ONE * 0.9
				c.rotation_degrees = Vector3(70, i * 50.0, 10); c.position = Vector3(-0.45 + i * 0.4, 0.05, 0.55 - i * 0.1)
		"hide":   # gerolltes Fellbündel mit Lederriemen
			var fur := P.m(Color(0.52, 0.36, 0.22), 0, 1.0); var inner := P.m(Color(0.80, 0.64, 0.44), 0, 0.9)
			P.put(n, P.cyl(0.3, 0.3, 1.1, 14), fur, Vector3.ZERO, Vector3(0, 0, 90))
			P.put(n, P.cyl(0.27, 0.27, 1.12, 14), inner, Vector3.ZERO, Vector3(0, 0, 90))
			for i in 5: P.put(n, torus(0.06 + i * 0.045, 0.085 + i * 0.045, 18), P.m(Color(0.55, 0.38, 0.24) if i % 2 else Color(0.78, 0.6, 0.4)), Vector3(0.565, 0, 0), Vector3(0, 0, 90), Vector3(1, 0.3, 1))
			for x in [-0.3, 0.3]: P.put(n, torus(0.3, 0.35, 18), P.m(Color(0.30, 0.18, 0.1)), Vector3(x, 0, 0), Vector3(0, 0, 90))
			for i in 9: P.put(n, P.cyl(0.0, 0.05, 0.16, 4), fur, Vector3(rng.randf_range(-0.5, 0.5), 0.3 * cos(i * 0.7), 0.3 * sin(i * 0.7)), Vector3(rad_to_deg(i * 0.7) - 90.0, 0, 0))
		"cloth":   # Stoffballen, vorne ein Stück abgewickelt
			var f := P.m(Color(0.30, 0.42, 0.68), 0, 0.95); var f2 := P.m(Color(0.88, 0.80, 0.62), 0, 0.95)
			P.put(n, P.cyl(0.3, 0.3, 1.0, 16), f, Vector3.ZERO, Vector3(0, 0, 90))
			for x in [-0.5, 0.5]:
				for i in 4: P.put(n, torus(0.05 + i * 0.06, 0.07 + i * 0.06, 18), P.m(Color(0.26, 0.37, 0.6) if i % 2 else Color(0.36, 0.5, 0.78)), Vector3(x, 0, 0), Vector3(0, 0, 90), Vector3(1, 0.1, 1))
			P.put(n, P.cyl(0.06, 0.06, 1.15, 8), f2, Vector3.ZERO, Vector3(0, 0, 90))
			P.put(n, P.box(0.98, 0.02, 0.55), f, Vector3(0, -0.26, 0.42), Vector3(25, 0, 0))
			P.put(n, P.box(0.98, 0.022, 0.06), P.m(Color(0.85, 0.7, 0.3), 0.6, 0.4), Vector3(0, -0.36, 0.64), Vector3(25, 0, 0))
		"bpot":   # Bratrüben auf Holzbrett
			P.put(n, P.cyl(0.62, 0.62, 0.07, 20), P.m(Color(0.62, 0.44, 0.26)), Vector3(0, -0.04, 0))
			P.put(n, P.cyl(0.55, 0.55, 0.075, 20), P.m(Color(0.70, 0.52, 0.32)), Vector3(0, -0.035, 0))
			for i in 6:
				var a := i * 1.05 + 0.3; var r := 0.15 + 0.17 * (i % 2)
				P.put(n, P.ball(0.15, 8), P.m(Color(0.92, 0.62, 0.22), 0, 0.35), Vector3(cos(a) * r, 0.08, sin(a) * r), Vector3(rng.randf() * 60.0, rng.randf() * 180.0, 0), Vector3(1.2, 0.8, 0.9))
				P.put(n, P.ball(0.08, 6), P.m(Color(0.55, 0.28, 0.1), 0, 0.5), Vector3(cos(a) * r + 0.05, 0.16, sin(a) * r), Vector3.ZERO, Vector3(1.0, 0.35, 0.8))
			for i in 7: P.put(n, P.box(0.07, 0.01, 0.035), P.m(Color(0.25, 0.55, 0.2)), Vector3(rng.randf_range(-0.35, 0.35), 0.2, rng.randf_range(-0.35, 0.35)), Vector3(0, rng.randf() * 180.0, 0))
		"xbow":
			var w := P.m(Color(0.66, 0.45, 0.26), 0, 0.55); var iron := P.m(Color(0.42, 0.43, 0.47), 0.9, 0.35)
			P.put(n, P.box(0.14, 0.1, 1.3), w, Vector3(0, 0, -0.1))
			P.put(n, P.box(0.14, 0.26, 0.38), w, Vector3(0, -0.08, -0.62), Vector3(-10, 0, 0))
			var pts := []
			for sd in [-1.0, 1.0]:
				var p0 := Vector3(0, 0.03, 0.52)
				for k in 3:
					var ang := deg_to_rad(6.0 + k * 18.0)
					var p1 := p0 + Vector3(sd * cos(ang), 0, -sin(ang)) * 0.25
					seg(n, p0, p1, 0.05 - k * 0.01, 0.04 - k * 0.01, P.m(Color(0.36, 0.36, 0.40), 0.85, 0.4)); p0 = p1
				pts.append(p0)
				seg(n, p0, Vector3(0, 0.05, 0.12), 0.007, 0.007, P.m(Color(0.95, 0.94, 0.9)))
			seg(n, Vector3(0, 0.08, -0.05), Vector3(0, 0.08, 0.62), 0.02, 0.02, P.m(Color(0.80, 0.62, 0.40)))
			seg(n, Vector3(0, 0.08, 0.62), Vector3(0, 0.08, 0.75), 0.045, 0.0, iron)
			P.put(n, P.cyl(0.06, 0.06, 0.1, 8), iron, Vector3(0, 0.03, 0.52), Vector3(90, 0, 0))
		"musket", "rifle", "repeat":
			var g := Node3D.new(); g.rotation_degrees = Vector3(0, 90, 0); g.scale = Vector3(1.5, 1.5, 1.0); n.add_child(g)
			var wc: Color = {"musket": Color(0.70, 0.44, 0.24), "rifle": Color(0.50, 0.32, 0.18), "repeat": Color(0.78, 0.52, 0.30)}[kind]
			gun(g, wc, float({"musket": 1.6, "rifle": 1.5, "repeat": 1.2}[kind]), kind)
		"tunic", "coat":   # Kleidung statt Rüstung: Hemd/Mantel mit Ärmeln und Gürtel
			var c := Color(e.get("c", [0.3, 0.42, 0.66])[0], e.get("c", [0.3, 0.42, 0.66])[1], e.get("c", [0.3, 0.42, 0.66])[2])
			var f := P.m(c, 0, 0.95); var long := kind == "coat"
			P.put(n, P.cyl(0.34, 0.42 if not long else 0.5, 0.75 if not long else 1.15, 10), f, Vector3(0, -0.05 if not long else -0.25, 0), Vector3.ZERO, Vector3(1.0, 1, 0.6))
			P.put(n, P.ball(0.36, 10), f, Vector3(0, 0.32, 0), Vector3.ZERO, Vector3(1.15, 0.45, 0.65))
			for sd in [-1.0, 1.0]:
				seg(n, Vector3(sd * 0.36, 0.33, 0), Vector3(sd * 0.62, -0.18, 0.04), 0.14, 0.11, f)
				P.put(n, P.cyl(0.115, 0.115, 0.08, 8), P.m(c.darkened(0.3)), Vector3(sd * 0.62, -0.18, 0.04), Vector3(0, 0, sd * 27.0))
			P.put(n, P.cyl(0.36, 0.38, 0.08, 10), P.m(Color(0.35, 0.22, 0.12)), Vector3(0, -0.12, 0), Vector3.ZERO, Vector3(1.0, 1, 0.62))
			P.put(n, P.box(0.12, 0.1, 0.03), P.m(Color(0.85, 0.68, 0.3), 0.8, 0.35), Vector3(0, -0.12, 0.24))
			if long:
				P.put(n, torus(0.16, 0.3, 16), P.m(Color(0.88, 0.84, 0.76), 0, 1.0), Vector3(0, 0.42, 0), Vector3(10, 0, 0), Vector3(1.1, 1.4, 0.8))
				for i in 3: P.put(n, P.ball(0.035, 6), P.m(Color(0.25, 0.18, 0.12)), Vector3(0, 0.15 - i * 0.2, 0.31))
			else:
				P.put(n, torus(0.1, 0.15, 14), P.m(c.darkened(0.3)), Vector3(0, 0.44, 0.02), Vector3(80, 0, 0), Vector3(1, 1, 0.5))
		"saddle":
			var lea := P.m(Color(0.55, 0.30, 0.14), 0, 0.6); var dark := P.m(Color(0.36, 0.19, 0.09), 0, 0.7)
			P.put(n, P.ball(0.5, 14), lea, Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(0.75, 0.22, 1.0))
			P.put(n, P.ball(0.25, 12), lea, Vector3(0, 0.12, 0.42), Vector3(-20, 0, 0), Vector3(0.9, 0.9, 0.4))   # Vorderzwiesel
			P.put(n, P.cyl(0.05, 0.07, 0.18, 8), dark, Vector3(0, 0.28, 0.48))   # Horn
			P.put(n, P.ball(0.3, 12), lea, Vector3(0, 0.1, -0.42), Vector3(25, 0, 0), Vector3(1.1, 0.8, 0.35))   # Hinterzwiesel
			P.put(n, P.box(1.0, 0.03, 0.85), P.m(Color(0.62, 0.12, 0.10), 0, 0.9), Vector3(0, -0.1, 0))   # Decke
			P.put(n, P.box(1.02, 0.035, 0.05), P.m(Color(0.86, 0.68, 0.3), 0.7, 0.4), Vector3(0, -0.1, 0.42))
			for sd in [-1.0, 1.0]:
				P.put(n, P.box(0.05, 0.55, 0.32), dark, Vector3(sd * 0.42, -0.32, 0.05))
				P.put(n, P.box(0.02, 0.42, 0.04), dark, Vector3(sd * 0.5, -0.55, 0.05))
				P.put(n, torus(0.08, 0.11, 12), P.m(Color(0.7, 0.7, 0.74), 0.9, 0.3), Vector3(sd * 0.5, -0.8, 0.05), Vector3(0, 0, 90))
		"seal":   # Wachssiegel mit Bändern
			for sd in [-1.0, 1.0]:
				P.put(n, P.box(0.14, 0.02, 0.75), P.m(Color(0.20, 0.35, 0.62), 0, 0.8), Vector3(sd * 0.1, -0.03, -0.35), Vector3(0, sd * 12.0, 0))
			P.put(n, P.cyl(0.42, 0.45, 0.08, 9), P.m(Color(0.70, 0.10, 0.09), 0.05, 0.35))
			for i in 7:
				var a := i * TAU / 7.0
				P.put(n, P.ball(0.1, 6), P.m(Color(0.70, 0.10, 0.09), 0.05, 0.35), Vector3(cos(a) * 0.42, 0, sin(a) * 0.42), Vector3.ZERO, Vector3(1, 0.45, 1))
			P.put(n, P.cyl(0.3, 0.3, 0.05, 20), P.m(Color(0.58, 0.07, 0.07), 0.05, 0.3), Vector3(0, 0.045, 0))
			P.put(n, torus(0.24, 0.27, 24), P.m(Color(0.80, 0.15, 0.12), 0.05, 0.3), Vector3(0, 0.075, 0), Vector3.ZERO, Vector3(1, 0.3, 1))
			var crown := P.m(Color(0.82, 0.16, 0.13), 0.05, 0.3)
			P.put(n, P.box(0.28, 0.03, 0.08), crown, Vector3(0, 0.085, 0.05))
			for x in [-0.11, 0.0, 0.11]: P.put(n, P.cyl(0.0, 0.035, 0.12, 4), crown, Vector3(x, 0.085, -0.04), Vector3(90, 0, 0))
		"tusk":   # gebogener Stoßzahn aus Segmenten
			var ivory := P.m(Color(0.93, 0.87, 0.74), 0, 0.5)
			var p0 := Vector3.ZERO; var a := 0.2
			for k in 9:
				var r := 0.13 * (1.0 - k / 10.0)
				var dir := Vector3(cos(a), sin(a), 0); var ln := 0.2
				P.put(n, P.cyl(r * 0.88, r, ln, 10), ivory.duplicate() if k > 6 else ivory, p0 + dir * ln * 0.5, Vector3(0, 0, rad_to_deg(a) - 90.0))
				p0 += dir * ln; a += 0.2
			P.put(n, P.cyl(0.14, 0.14, 0.05, 10), P.m(Color(0.62, 0.52, 0.4)), Vector3(-0.01, 0.0, 0), Vector3(0, 0, -78))
		"turkey_tail":
			for i in 9:
				var a := deg_to_rad(-80.0 + i * 20.0)
				P.put(n, P.ball(0.3, 6), P.m(Color(0.30, 0.19, 0.12) if i % 2 else Color(0.22, 0.14, 0.09), 0, 0.8), Vector3(sin(a) * 0.32, cos(a) * 0.32, 0), Vector3(0, 0, -rad_to_deg(a)), Vector3(0.3, 1.0, 0.08))
				P.put(n, P.ball(0.09, 6), P.m(Color(0.85, 0.80, 0.70)), Vector3(sin(a) * 0.58, cos(a) * 0.58, 0.01), Vector3(0, 0, -rad_to_deg(a)), Vector3(1.0, 0.35, 0.3))
	return n
