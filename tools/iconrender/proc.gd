extends RefCounted
# Eigene Low-Poly-Modelle für Gegenstände ohne fertiges Modell (Stil wie Quaternius: wenig Flächen, flache Farben)

static func m(col: Color, metal := 0.0, rough := 0.8) -> StandardMaterial3D:
	var s := StandardMaterial3D.new(); s.albedo_color = col; s.metallic = metal; s.roughness = rough; return s

static func put(n: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat; mi.position = pos; mi.rotation_degrees = rot; mi.scale = sc; n.add_child(mi); return mi

static func cyl(r1: float, r2: float, h: float, seg := 8) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = r1; c.bottom_radius = r2; c.height = h; c.radial_segments = seg; c.rings = 1; return c

static func box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new(); b.size = Vector3(x, y, z); return b

static func ball(r: float, seg := 8) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2; s.radial_segments = seg; s.rings = seg / 2; return s

static func build(kind: String, e: Dictionary) -> Node3D:
	var n := Node3D.new()
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	match kind:
		"pick":
			put(n, cyl(0.045, 0.055, 1.6, 6), m(Color(0.52, 0.34, 0.2)))
			put(n, cyl(0.075, 0.075, 0.16, 6), m(Color(0.35, 0.36, 0.4), 0.8, 0.4), Vector3(0, 0.62, 0))
			for sd in [-1.0, 1.0]:
				put(n, cyl(0.0, 0.095, 0.55, 5), m(Color(0.66, 0.68, 0.72), 0.85, 0.32), Vector3(sd * 0.26, 0.57, 0), Vector3(0, 0, -sd * 102.0))
		"berry":
			for i in 9:
				var a := i * 2.4; var r := 0.12 + 0.1 * (i % 3)
				put(n, ball(0.11, 10), m(Color(0.62, 0.08, 0.16).lerp(Color(0.35, 0.12, 0.45), (i % 3) * 0.4), 0.0, 0.25), Vector3(cos(a) * r, 0.1 + (0.12 if i < 3 else 0.0), sin(a) * r))
			put(n, box(0.3, 0.02, 0.14), m(Color(0.25, 0.55, 0.22)), Vector3(0.1, 0.3, 0), Vector3(0, 30, 25))
		"fiber":
			for i in 14:
				var a := (i - 7) * 2.2
				put(n, cyl(0.008, 0.02, 1.3, 4), m(Color(0.50, 0.62, 0.28).lerp(Color(0.72, 0.70, 0.40), (i % 4) / 4.0)), Vector3((i - 7) * 0.02, 0, 0), Vector3(0, i * 25.0, a))
			put(n, cyl(0.07, 0.07, 0.1, 8), m(Color(0.55, 0.38, 0.22)), Vector3(0, -0.1, 0))
		"wheat":
			for i in 11:
				var a := (i - 5) * 3.5
				var st := Node3D.new(); st.rotation_degrees = Vector3(0, i * 33.0, a); n.add_child(st)
				put(st, cyl(0.01, 0.015, 1.3, 4), m(Color(0.80, 0.68, 0.36)), Vector3(0, 0, 0))
				put(st, ball(0.06, 6), m(Color(0.92, 0.74, 0.32), 0, 0.6), Vector3(0, 0.72, 0), Vector3.ZERO, Vector3(0.8, 2.6, 0.8))
			put(n, cyl(0.075, 0.075, 0.1, 8), m(Color(0.65, 0.2, 0.15)), Vector3(0, -0.15, 0))
		"milk":
			put(n, cyl(0.42, 0.34, 0.6, 12), m(Color(0.58, 0.40, 0.24)), Vector3(0, 0.3, 0))
			for y in [0.12, 0.48]: put(n, cyl(0.44 - y * 0.12, 0.44 - y * 0.12, 0.05, 12), m(Color(0.35, 0.35, 0.38), 0.8, 0.4), Vector3(0, y, 0))
			put(n, cyl(0.40, 0.40, 0.02, 14), m(Color(0.97, 0.97, 0.95), 0, 0.3), Vector3(0, 0.61, 0))
		"boat":
			put(n, ball(0.6, 12), m(Color(0.55, 0.36, 0.2)), Vector3.ZERO, Vector3.ZERO, Vector3(1.7, 0.45, 0.65))
			put(n, ball(0.56, 12), m(Color(0.40, 0.26, 0.15)), Vector3(0, 0.07, 0), Vector3.ZERO, Vector3(1.6, 0.36, 0.56))
			put(n, box(0.12, 0.05, 0.75), m(Color(0.62, 0.44, 0.26)), Vector3(0.1, 0.18, 0))
			for sd in [-1.0, 1.0]:
				put(n, cyl(0.025, 0.025, 1.4, 5), m(Color(0.66, 0.48, 0.3)), Vector3(0.1, 0.25, sd * 0.45), Vector3(90, 0, sd * 15.0))
		"hide":
			put(n, ball(0.6, 10), m(Color(0.55, 0.38, 0.24)), Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.08, 0.72))
			put(n, ball(0.45, 10), m(Color(0.72, 0.55, 0.36)), Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1.0, 0.08, 0.7))
			for sd in [-1.0, 1.0]:
				for z in [-1.0, 1.0]:
					put(n, ball(0.22, 8), m(Color(0.55, 0.38, 0.24)), Vector3(sd * 0.40, -0.005, z * 0.36), Vector3(0, sd * z * 40.0, 0), Vector3(1.7, 0.18, 0.8))
			put(n, ball(0.16, 8), m(Color(0.55, 0.38, 0.24)), Vector3(0.58, -0.005, 0), Vector3.ZERO, Vector3(1.3, 0.2, 0.9))
		"arrows":
			for i in 3:
				var st := Node3D.new(); st.rotation_degrees = Vector3(0, 0, (i - 1) * 12.0); n.add_child(st)
				put(st, cyl(0.018, 0.018, 1.5, 5), m(Color(0.68, 0.50, 0.30)))
				put(st, cyl(0.0, 0.06, 0.16, 4), m(Color(0.62, 0.64, 0.68), 0.85, 0.35), Vector3(0, 0.82, 0))
				for f in 3:
					put(st, box(0.005, 0.22, 0.08), m(Color(0.85, 0.85, 0.82) if i != 1 else Color(0.75, 0.2, 0.15)), Vector3(0, -0.62, 0), Vector3(0, f * 120.0, 0))
		"ammonit":
			for i in 34:
				var a := i * 0.36; var r := 0.04 + i * 0.016
				put(n, ball(0.035 + i * 0.0065, 8), m(Color(0.80, 0.70, 0.54).darkened(0.12 * float(i % 2)), 0, 0.85), Vector3(cos(a) * r, sin(a) * r, 0), Vector3.ZERO, Vector3(1, 1, 0.75))
		"rune":
			put(n, ball(0.5, 7), m(Color(0.46, 0.48, 0.52), 0, 0.95), Vector3.ZERO, Vector3.ZERO, Vector3(0.8, 1.0, 0.3))
			var cut := m(Color(0.35, 0.75, 1.0)); cut.emission_enabled = true; cut.emission = Color(0.3, 0.7, 1.0); cut.emission_energy_multiplier = 1.2
			put(n, box(0.05, 0.55, 0.02), cut, Vector3(0, 0, 0.15))
			put(n, box(0.05, 0.3, 0.02), cut, Vector3(0.1, 0.1, 0.15), Vector3(0, 0, -40))
			put(n, box(0.05, 0.3, 0.02), cut, Vector3(0.1, -0.12, 0.15), Vector3(0, 0, 40))
		"flint":
			put(n, ball(0.5, 6), m(Color(0.30, 0.28, 0.27), 0.1, 0.45), Vector3.ZERO, Vector3(0, 0, 0), Vector3(0.6, 1.0, 0.28))
			put(n, ball(0.42, 6), m(Color(0.45, 0.42, 0.38), 0.0, 0.7), Vector3(0, -0.05, 0.03), Vector3(0, 0, 0), Vector3(0.5, 0.85, 0.27))
		"logs":
			for i in 3:
				var pos: Vector3 = [Vector3(-0.22, 0, 0), Vector3(0.22, 0, 0), Vector3(0, 0.36, 0)][i]
				put(n, cyl(0.2, 0.2, 1.2, 9), m(Color(0.45, 0.30, 0.18)), pos, Vector3(90, 0, 0))
				put(n, cyl(0.17, 0.17, 1.22, 9), m(Color(0.86, 0.68, 0.44)), pos, Vector3(90, 0, 0))
		"wool":
			for i in 11:
				var v := Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, 0.3), rng.randf_range(-0.25, 0.25))
				put(n, ball(rng.randf_range(0.17, 0.24), 8), m(Color(0.94, 0.92, 0.86), 0.0, 1.0), v)
		"cloth", "leather":
			var c := Color(0.82, 0.74, 0.58) if kind == "cloth" else Color(0.50, 0.30, 0.17)
			for i in 3:
				put(n, box(0.9, 0.1, 0.6), m(c.darkened(i * 0.08)), Vector3(i * 0.03, i * 0.11, -i * 0.02), Vector3(0, i * 6.0, 0))
			put(n, box(0.08, 0.36, 0.62), m(Color(0.6, 0.2, 0.15) if kind == "cloth" else Color(0.25, 0.16, 0.1)), Vector3(0.2, 0.12, 0))
		"plank":
			for i in 3:
				put(n, box(1.4, 0.1, 0.26), m(Color(0.72, 0.52, 0.32).darkened(i * 0.06)), Vector3(0, i * 0.11, (i - 1) * 0.05 * 0.0 + (i % 2) * 0.28 - 0.14), Vector3(0, (i - 1) * 4.0, 0))
		"brick":
			for i in 3:
				for j in 2:
					put(n, box(0.5, 0.22, 0.24), m(Color(0.70, 0.30, 0.20).darkened(rng.randf() * 0.12), 0, 0.9), Vector3((j - 0.5) * 0.52 + (i % 2) * 0.12, i * 0.23, 0))
		"patr":
			for i in 5:
				var x := (i - 2) * 0.16
				put(n, cyl(0.06, 0.06, 0.34, 10), m(Color(0.86, 0.66, 0.28), 0.9, 0.3), Vector3(x, 0.17, 0))
				put(n, cyl(0.0, 0.06, 0.12, 10), m(Color(0.55, 0.55, 0.58), 0.9, 0.35), Vector3(x, 0.4, 0))
		"cake":
			put(n, cyl(0.55, 0.5, 0.25, 14), m(Color(0.80, 0.58, 0.32)), Vector3(0, 0.12, 0))
			put(n, cyl(0.47, 0.47, 0.04, 14), m(Color(0.90, 0.50, 0.14), 0.0, 0.5), Vector3(0, 0.26, 0))
			for i in 8:
				var a := i * TAU / 8.0
				put(n, ball(0.06, 6), m(Color(0.95, 0.92, 0.85)), Vector3(cos(a) * 0.3, 0.3, sin(a) * 0.3))
		"rod":
			put(n, cyl(0.02, 0.04, 1.8, 6), m(Color(0.6, 0.42, 0.24)), Vector3(0, 0.0, 0))
			put(n, cyl(0.08, 0.08, 0.1, 10), m(Color(0.3, 0.3, 0.32), 0.8, 0.4), Vector3(0.07, -0.5, 0), Vector3(0, 0, 90))
			put(n, cyl(0.005, 0.005, 0.9, 4), m(Color(0.95, 0.95, 0.95)), Vector3(0.18, 0.5, 0), Vector3(0, 0, -12))
			put(n, ball(0.06, 8), m(Color(0.9, 0.15, 0.1), 0, 0.3), Vector3(0.28, 0.06, 0))
		"club":
			put(n, cyl(0.16, 0.06, 1.3, 7), m(Color(0.48, 0.32, 0.2)))
			for i in 12:
				var a := i * 2.1; var y := 0.18 + (i % 4) * 0.12
				put(n, cyl(0.0, 0.05, 0.26, 4), m(Color(0.7, 0.7, 0.72), 0.8, 0.4), Vector3(cos(a) * 0.17, y, sin(a) * 0.17), Vector3(rad_to_deg(sin(a)) * 1.5, 0, -rad_to_deg(cos(a)) * 1.5))
		"xbow":
			put(n, box(0.1, 0.08, 1.2), m(Color(0.55, 0.36, 0.21)), Vector3(0, 0, -0.1))
			put(n, box(0.09, 0.2, 0.3), m(Color(0.45, 0.29, 0.17)), Vector3(0, -0.1, -0.56))
			put(n, cyl(0.018, 0.018, 0.8, 5), m(Color(0.75, 0.58, 0.36)), Vector3(0, 0.09, 0.08), Vector3(90, 0, 0))
			put(n, cyl(0.0, 0.04, 0.1, 4), m(Color(0.62, 0.64, 0.68), 0.85, 0.35), Vector3(0, 0.09, 0.53), Vector3(90, 0, 0))
			var bow := MeshInstance3D.new(); bow.mesh = load("res://m/Bow_Wooden.obj"); n.add_child(bow)
			var ab := bow.get_aabb(); var sc := 1.1 / maxf(ab.size.y, 0.01)
			bow.scale = Vector3.ONE * sc; bow.rotation_degrees = Vector3(e.get("bx", 0), 0, 90); bow.position = Vector3(0, 0.05, 0.42)
			for si in bow.mesh.get_surface_count():
				var mt = bow.mesh.surface_get_material(si)
				if mt is StandardMaterial3D:
					var d: StandardMaterial3D = mt.duplicate(); d.albedo_color = d.albedo_color.linear_to_srgb() * 1.3; bow.set_surface_override_material(si, d)
		"hat":
			put(n, cyl(0.75, 0.75, 0.04, 16), m(Color(0.88, 0.74, 0.42)))
			put(n, cyl(0.32, 0.4, 0.32, 14), m(Color(0.86, 0.72, 0.40)), Vector3(0, 0.17, 0))
			put(n, cyl(0.405, 0.405, 0.08, 14), m(Color(0.65, 0.18, 0.15)), Vector3(0, 0.07, 0))
		"wsk":
			var big := e.has("big")
			put(n, ball(0.42, 10), m(Color(0.55, 0.36, 0.2) if not big else Color(0.42, 0.28, 0.17)), Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.2, 0.6) * (1.15 if big else 1.0))
			put(n, cyl(0.09, 0.12, 0.25, 8), m(Color(0.35, 0.22, 0.12)), Vector3(0, 0.55, 0))
			put(n, cyl(0.1, 0.1, 0.08, 8), m(Color(0.25, 0.2, 0.15)), Vector3(0, 0.7, 0))
			put(n, cyl(0.02, 0.02, 1.0, 4), m(Color(0.30, 0.2, 0.12)), Vector3(0.38, 0.1, 0), Vector3(0, 0, 25))
		"saddle":
			put(n, ball(0.55, 10), m(Color(0.45, 0.24, 0.12)), Vector3.ZERO, Vector3.ZERO, Vector3(0.8, 0.35, 1.1))
			put(n, cyl(0.06, 0.08, 0.25, 8), m(Color(0.40, 0.22, 0.11)), Vector3(0, 0.22, 0.42))
			put(n, box(0.95, 0.04, 0.8), m(Color(0.55, 0.12, 0.10)), Vector3(0, -0.12, 0))
			for sd in [-1.0, 1.0]:
				put(n, box(0.04, 0.45, 0.06), m(Color(0.30, 0.18, 0.1)), Vector3(sd * 0.45, -0.3, 0))
				put(n, box(0.16, 0.05, 0.12), m(Color(0.6, 0.6, 0.62), 0.8, 0.4), Vector3(sd * 0.45, -0.55, 0))
		"disk":
			put(n, cyl(0.6, 0.6, 0.04, 24), m(Color(0.20, 0.45, 0.38), 0.4, 0.6))
			var gold := m(Color(1.0, 0.8, 0.3), 1.0, 0.3)
			put(n, cyl(0.14, 0.14, 0.05, 20), gold, Vector3(0.12, 0.01, 0.1))
			put(n, cyl(0.12, 0.12, 0.05, 20), gold, Vector3(-0.22, 0.01, -0.05), Vector3.ZERO, Vector3(1, 1, 0.3))
			for i in 9:
				put(n, cyl(0.03, 0.03, 0.05, 6), gold, Vector3(rng.randf_range(-0.4, 0.4), 0.01, rng.randf_range(-0.4, 0.4)))
		"ammonit":
			for i in 10:
				var a := i * 0.75; var r := 0.08 + i * 0.045
				put(n, ball(0.05 + i * 0.012, 8), m(Color(0.78, 0.68, 0.52), 0, 0.85), Vector3(cos(a) * r, sin(a) * r, 0), Vector3.ZERO, Vector3(1, 1, 0.7))
		"car":
			var iron := m(Color(0.16, 0.15, 0.15), 0.7, 0.45); var brass := m(Color(0.78, 0.6, 0.25), 0.8, 0.35); var red := m(Color(0.45, 0.08, 0.06), 0, 0.6)
			put(n, box(1.5, 0.25, 3.0), m(Color(0.52, 0.36, 0.22)), Vector3(0, 0.62, 0))
			put(n, cyl(0.42, 0.42, 1.5, 14), iron, Vector3(0, 1.15, 0.55), Vector3(90, 0, 0))
			for z in [0.05, 0.55, 1.05]: put(n, cyl(0.44, 0.44, 0.06, 14), brass, Vector3(0, 1.15, z), Vector3(90, 0, 0))
			put(n, cyl(0.16, 0.11, 1.0, 10), iron, Vector3(0, 1.95, 1.05))
			put(n, box(1.2, 0.5, 0.8), red, Vector3(0, 0.95, -0.9)); put(n, box(1.2, 0.7, 0.12), red, Vector3(0, 1.3, -1.3))
			for wz in [1.0, -1.0]:
				for wx in [-0.8, 0.8]:
					var r := 0.5 if wz < 0.0 else 0.38
					put(n, cyl(r, r, 0.14, 14), iron, Vector3(wx, r, wz), Vector3(0, 0, 90))
					put(n, cyl(r * 0.35, r * 0.35, 0.16, 10), brass, Vector3(wx, r, wz), Vector3(0, 0, 90))
	return n
