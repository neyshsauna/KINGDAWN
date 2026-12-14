extends RefCounted
# Waffen mit echten Umrissen: 2D-Profil wird zur Form aufgezogen (Kolben, Schaft), Rest aus Zylindern
const P := preload("res://proc.gd")
const P2 := preload("res://proc2.gd")

# Catmull-Rom-Glättung eines geschlossenen Umrisses
static func smooth(pts: Array, sub := 4) -> PackedVector2Array:
	var out := PackedVector2Array(); var n := pts.size()
	for i in n:
		var p0: Vector2 = pts[(i - 1 + n) % n]; var p1: Vector2 = pts[i]; var p2: Vector2 = pts[(i + 1) % n]; var p3: Vector2 = pts[(i + 2) % n]
		for s in sub:
			var t := float(s) / sub; var t2 := t * t; var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	return out

# Profil in XY aufziehen (Dicke entlang Z), Kanten leicht abgeschrägt
static func extrude(n: Node3D, outline: PackedVector2Array, depth: float, mat: Material, pos := Vector3.ZERO) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx := Geometry2D.triangulate_polygon(outline)
	var bev := depth * 0.18
	var inner := Geometry2D.offset_polygon(outline, -bev)
	var inn: PackedVector2Array = inner[0] if inner.size() > 0 else outline
	var idx2 := Geometry2D.triangulate_polygon(inn)
	for sd in [-1.0, 1.0]:
		var z: float = sd * depth * 0.5
		for i in range(0, idx2.size(), 3):
			var tri := [inn[idx2[i]], inn[idx2[i + 1]], inn[idx2[i + 2]]]
			if sd < 0: tri.reverse()
			for v in tri: st.add_vertex(Vector3(v.x, v.y, z) + pos)
	# Seiten: Außenrand bei ±(depth/2 - bev), Fase zum Innenrand bei ±depth/2
	var m := outline.size()
	for i in m:
		var a := outline[i]; var b := outline[(i + 1) % m]
		var za := depth * 0.5 - bev
		_quad(st, Vector3(a.x, a.y, -za) + pos, Vector3(b.x, b.y, -za) + pos, Vector3(b.x, b.y, za) + pos, Vector3(a.x, a.y, za) + pos)
	# Fasen: nächster Innenpunkt zu jedem Außenpunkt
	for i in m:
		var a := outline[i]; var b := outline[(i + 1) % m]
		var ia := _nearest(inn, a); var ib := _nearest(inn, b)
		for sd in [-1.0, 1.0]:
			var zo: float = sd * (depth * 0.5 - bev); var zi: float = sd * depth * 0.5
			if sd > 0: _quad(st, Vector3(a.x, a.y, zo) + pos, Vector3(b.x, b.y, zo) + pos, Vector3(ib.x, ib.y, zi) + pos, Vector3(ia.x, ia.y, zi) + pos)
			else: _quad(st, Vector3(ia.x, ia.y, zi) + pos, Vector3(ib.x, ib.y, zi) + pos, Vector3(b.x, b.y, zo) + pos, Vector3(a.x, a.y, zo) + pos)
	st.generate_normals()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	(mat as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	n.add_child(mi)

static func _nearest(poly: PackedVector2Array, p: Vector2) -> Vector2:
	var best := poly[0]; var bd := 1e9
	for q in poly:
		var d := q.distance_squared_to(p)
		if d < bd: bd = d; best = q
	return best

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]: st.add_vertex(v)

static func xcyl(n: Node3D, x0: float, x1: float, y: float, r: float, mat: Material, seg := 12) -> void:   # Zylinder entlang X
	P.put(n, P.cyl(r, r, x1 - x0, seg), mat, Vector3((x0 + x1) * 0.5, y, 0), Vector3(0, 0, 90))

static func build(kind: String, e: Dictionary) -> Node3D:
	var n := Node3D.new()
	var iron := P.m(Color(0.30, 0.31, 0.34), 0.9, 0.32); var brass := P.m(Color(0.90, 0.70, 0.30), 0.95, 0.28)
	match kind:
		"musket":   # Steinschloss-Muskete: geschwungener Kolben, langer Vorderschaft, Messingbänder
			var wood := P.m(Color(0.66, 0.38, 0.18), 0, 0.5)
			extrude(n, smooth([Vector2(-1.05, -0.30), Vector2(-1.05, 0.08), Vector2(-0.70, 0.03), Vector2(-0.42, -0.01), Vector2(-0.30, 0.03), Vector2(0.95, 0.03), Vector2(1.02, -0.01), Vector2(0.95, -0.05), Vector2(-0.22, -0.06), Vector2(-0.34, -0.10), Vector2(-0.62, -0.16)]), 0.13, wood)
			xcyl(n, -0.35, 1.45, 0.07, 0.035, iron)
			P.put(n, P.cyl(0.05, 0.05, 0.03, 12), iron, Vector3(1.45, 0.07, 0), Vector3(0, 0, 90))
			for x in [0.35, 0.75]: xcyl(n, x, x + 0.04, 0.03, 0.075, brass)
			extrude(n, smooth([Vector2(-1.07, -0.31), Vector2(-1.07, 0.09), Vector2(-1.03, 0.09), Vector2(-1.03, -0.30)], 2), 0.14, brass)   # Kolbenkappe
			P.put(n, P.box(0.14, 0.06, 0.03), iron, Vector3(-0.28, 0.06, 0.075))   # Schlossplatte
			P.put(n, P.box(0.04, 0.10, 0.03), iron, Vector3(-0.33, 0.13, 0.075), Vector3(0, 0, 25))   # Hahn
			P.put(n, P2.torus(0.04, 0.06, 14), brass, Vector3(-0.15, -0.09, 0), Vector3(0, 0, 0))   # Abzugbügel
		"rifle":   # Gewehr: dunkles Holz, Kammerstängel, Visier
			var wood := P.m(Color(0.46, 0.27, 0.14), 0, 0.45)
			extrude(n, smooth([Vector2(-1.0, -0.27), Vector2(-1.0, 0.09), Vector2(-0.62, 0.05), Vector2(-0.40, 0.00), Vector2(-0.28, 0.04), Vector2(0.85, 0.04), Vector2(0.92, 0.0), Vector2(0.85, -0.05), Vector2(-0.10, -0.06), Vector2(-0.22, -0.12), Vector2(-0.32, -0.14), Vector2(-0.6, -0.15)]), 0.13, wood)
			xcyl(n, -0.32, 1.35, 0.08, 0.032, iron)
			xcyl(n, -0.35, -0.02, 0.08, 0.05, iron)   # Verschluss
			P.put(n, P.cyl(0.012, 0.012, 0.13, 6), iron, Vector3(-0.12, 0.08, 0.1), Vector3(90, 0, 0))   # Kammerstängel
			P.put(n, P.ball(0.03, 8), iron, Vector3(-0.12, 0.08, 0.17))
			P.put(n, P.box(0.04, 0.05, 0.02), iron, Vector3(1.3, 0.13, 0))   # Korn
			for x in [0.3, 0.8]: xcyl(n, x, x + 0.04, 0.05, 0.06, iron)
			P.put(n, P2.torus(0.035, 0.055, 14), iron, Vector3(-0.05, -0.09, 0))
		"repeat":   # Unterhebel-Repetierer: gerader Kolben, Messing-Gehäuse, Röhrenmagazin, Hebelschlaufe
			var wood := P.m(Color(0.74, 0.46, 0.24), 0, 0.45)
			extrude(n, smooth([Vector2(-1.0, -0.26), Vector2(-1.0, 0.08), Vector2(-0.45, 0.03), Vector2(-0.30, 0.02), Vector2(-0.30, -0.08), Vector2(-0.45, -0.12), Vector2(-0.65, -0.16)]), 0.12, wood)
			extrude(n, smooth([Vector2(0.05, -0.02), Vector2(0.05, 0.05), Vector2(0.55, 0.05), Vector2(0.58, 0.01), Vector2(0.55, -0.04)], 2), 0.11, wood)
			P.put(n, P.box(0.36, 0.17, 0.1), brass, Vector3(-0.13, 0.0, 0))
			xcyl(n, 0.05, 1.15, 0.06, 0.03, iron)
			xcyl(n, 0.05, 1.05, -0.0, 0.026, iron)
			P.put(n, P2.torus(0.05, 0.075, 14), iron, Vector3(-0.12, -0.14, 0), Vector3.ZERO, Vector3(1.6, 1, 1))
			P.put(n, P.box(0.05, 0.06, 0.04), iron, Vector3(-0.3, 0.1, 0), Vector3(0, 0, -20))
			for x in [0.6, 1.0]: xcyl(n, x, x + 0.03, 0.03, 0.055, iron)
		"xbow":   # Armbrust von oben: Schaft-Umriss + gebogener Bügel + Sehne + Bolzen
			var wood := P.m(Color(0.68, 0.46, 0.26), 0, 0.5)
			extrude(n, smooth([Vector2(-1.0, -0.12), Vector2(-1.0, 0.12), Vector2(-0.55, 0.08), Vector2(-0.35, 0.06), Vector2(0.75, 0.05), Vector2(0.80, 0.0), Vector2(0.75, -0.05), Vector2(-0.35, -0.06), Vector2(-0.55, -0.08)]), 0.14, wood)
			P.put(n, P.box(0.08, 0.14, 0.18), iron, Vector3(0.62, 0, 0))   # Bügelhalter
			var prod := P.m(Color(0.34, 0.34, 0.38), 0.85, 0.35)
			var tips := []
			for sd in [-1.0, 1.0]:
				var p0 := Vector3(0.62, 0, 0.02)
				for k in 4:
					var ang := deg_to_rad(4.0 + k * 13.0)
					var p1 := p0 + Vector3(-sin(ang), sd * cos(ang), 0) * 0.22
					P2.seg(n, p0, p1, 0.05 - k * 0.008, 0.042 - k * 0.008, prod); p0 = p1
				tips.append(p0)
			var nock := Vector3(-0.22, 0, 0.08)
			for t in tips: P2.seg(n, t, nock, 0.008, 0.008, P.m(Color(0.95, 0.93, 0.88)))
			P2.seg(n, Vector3(-0.22, 0, 0.1), Vector3(0.82, 0, 0.1), 0.02, 0.02, P.m(Color(0.82, 0.64, 0.42)))   # Bolzen
			P2.seg(n, Vector3(0.82, 0, 0.1), Vector3(0.95, 0, 0.1), 0.045, 0.0, iron)
			P.put(n, P2.torus(0.06, 0.09, 14), iron, Vector3(0.88, 0, 0), Vector3(0, 0, 0), Vector3(0.7, 1, 1))   # Spannbügel
			P.put(n, P.box(0.05, 0.04, 0.1), iron, Vector3(-0.2, 0, -0.08))   # Abzug
	return n
