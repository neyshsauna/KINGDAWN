class_name Axe
## Handgebaute Axt im Stil des Village-Kits (Holz-/Metalltexturen von dort).
## Stiel entlang +Y (Griff bei y=0), Schneide zeigt nach +X. ~350 Dreiecke.

const V := "res://assets/village/"

static func make() -> Node3D:
	var n := Node3D.new()
	n.name = "Axe"
	var mi := MeshInstance3D.new()
	var am := ArrayMesh.new()
	_handle(am)
	_head(am)
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	n.add_child(mi)
	return n

# --- Materialien -------------------------------------------------------------
static func _wood() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(V + "T_WoodTrim_BaseColor.png")
	m.normal_enabled = true; m.normal_texture = load(V + "T_WoodTrim_Normal.png")
	m.roughness_texture = load(V + "T_WoodTrim_Roughness.png")
	m.uv1_scale = Vector3(1, 1, 1)
	return m

static func _iron() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	# grauer Metallstreifen unten im Holz-Trim-Sheet, per Vertexfarbe getönt
	m.albedo_texture = load(V + "T_WoodTrim_BaseColor.png")
	m.roughness = 0.45
	m.metallic = 0.6
	m.vertex_color_use_as_albedo = true
	return m

static func _leather() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.24, 0.14, 0.08); m.roughness = 0.9
	return m

# --- Stiel: leicht geschwungen, unten dicker, mit Lederwicklung --------------
static func _handle(am: ArrayMesh) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lt := SurfaceTool.new(); lt.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 8
	const RINGS := 10
	const LEN := 0.80
	var rings: Array = []
	for r in RINGS + 1:
		var t := float(r) / RINGS
		var y := -0.06 + t * LEN
		var rad := lerpf(0.024, 0.017, t)
		if t < 0.06: rad += 0.006            # Knauf unten
		var bend := sin(t * PI) * 0.012      # sanfter Schwung nach hinten
		rings.append([Vector3(-bend, y, 0), rad, t])
	for r in RINGS:
		var a: Array = rings[r]; var b: Array = rings[r + 1]
		var grip: bool = float(a[2]) < 0.32 and float(a[2]) > 0.04
		var s := lt if grip else st
		var g := 1.08 if grip else 1.0
		for k in SIDES:
			var a0 := TAU * k / SIDES; var a1 := TAU * (k + 1) / SIDES
			var p := func(c: Array, ang: float) -> Vector3:
				return (c[0] as Vector3) + Vector3(cos(ang), 0, sin(ang)) * float(c[1]) * g
			var q0: Vector3 = p.call(a, a0); var q1: Vector3 = p.call(a, a1)
			var q2: Vector3 = p.call(b, a1); var q3: Vector3 = p.call(b, a0)
			# Textur-Streifen „helles Holz“ (oben im Trim-Sheet): Maserung läuft in U = Stiellänge
			var v0 := 0.03 + float(k) / SIDES * 0.24; var v1 := 0.03 + float(k + 1) / SIDES * 0.24
			var u0 := float(a[2]) * 0.9; var u1 := float(b[2]) * 0.9
			for e in [[q0, Vector2(u0, v0)], [q2, Vector2(u1, v1)], [q1, Vector2(u0, v1)], [q0, Vector2(u0, v0)], [q3, Vector2(u1, v0)], [q2, Vector2(u1, v1)]]:
				s.set_uv(e[1]); s.add_vertex(e[0])
	st.generate_normals(); st.set_material(_wood()); st.commit(am)
	lt.generate_normals(); lt.set_material(_leather()); lt.commit(am)

# --- Kopf: Bartaxt-Klinge, zur Schneide hin dünn, Schneide hell geschliffen ---
static func _head(am: ArrayMesh) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Umriss in X/Y (Stiel bei x=0), gegen den Uhrzeigersinn
	var outline := PackedVector2Array([
		Vector2(-0.040, 0.655), Vector2(0.030, 0.660), Vector2(0.085, 0.675), Vector2(0.140, 0.715),
		Vector2(0.168, 0.690), Vector2(0.178, 0.640), Vector2(0.176, 0.590), Vector2(0.165, 0.540),
		Vector2(0.140, 0.515), Vector2(0.105, 0.560), Vector2(0.060, 0.590), Vector2(0.030, 0.595),
		Vector2(-0.040, 0.598)])
	var tris := Geometry2D.triangulate_polygon(outline)
	var half := func(p: Vector2) -> float:
		return lerpf(0.022, 0.003, clampf((p.x - 0.03) / 0.145, 0.0, 1.0))
	var col := func(p: Vector2) -> Color:
		# geschliffene Schneide hell, Rest dunkles Schmiedeeisen
		var e := smoothstep(0.135, 0.165, p.x)
		return Color(0.42, 0.42, 0.44).lerp(Color(0.95, 0.95, 0.97), e)
	for side in [1.0, -1.0]:
		for i in range(0, tris.size(), 3):
			var idx := [tris[i], tris[i + 1], tris[i + 2]]
			if side < 0: idx.reverse()
			for j in idx:
				var p: Vector2 = outline[j]
				st.set_color(col.call(p)); st.set_uv(_muv(p)); st.add_vertex(Vector3(p.x, p.y, side * float(half.call(p))))
	# Seitenwände
	for i in outline.size():
		var p0: Vector2 = outline[i]; var p1: Vector2 = outline[(i + 1) % outline.size()]
		var h0: float = half.call(p0); var h1: float = half.call(p1)
		var a := Vector3(p0.x, p0.y, h0); var b := Vector3(p1.x, p1.y, h1)
		var c := Vector3(p1.x, p1.y, -h1); var d := Vector3(p0.x, p0.y, -h0)
		for v in [[a, p0], [d, p0], [c, p1], [a, p0], [c, p1], [b, p1]]:
			st.set_color(col.call(v[1])); st.set_uv(_muv(v[1])); st.add_vertex(v[0])
	# Eisenring unter dem Kopf
	_ring(st, 0.585, 0.022, 0.024)
	st.generate_normals(); st.set_material(_iron()); st.commit(am)

static func _ring(st: SurfaceTool, y: float, h: float, r: float) -> void:
	const S := 8
	for k in S:
		var a0 := TAU * k / S; var a1 := TAU * (k + 1) / S
		var q0 := Vector3(cos(a0) * r, y, sin(a0) * r); var q1 := Vector3(cos(a1) * r, y, sin(a1) * r)
		var q2 := q1 + Vector3(0, h, 0); var q3 := q0 + Vector3(0, h, 0)
		for v in [q0, q2, q1, q0, q3, q2]:
			st.set_color(Color(0.45, 0.45, 0.47)); st.set_uv(Vector2(float(k) / S * 0.2, 0.86)); st.add_vertex(v)

static func _muv(p: Vector2) -> Vector2:
	return Vector2(p.x * 2.0, clampf(0.81 + (p.y - 0.59) / 0.13 * 0.10, 0.815, 0.915))

## Spitzhacke: gleicher Stiel, gebogener Eisenkopf mit zwei Spitzen (quer zur Schlagrichtung +X)
static func make_pick() -> Node3D:
	var n := Node3D.new(); n.name = "Pick"
	var mi := MeshInstance3D.new(); var am := ArrayMesh.new()
	_handle(am)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG := 14
	const SIDES := 7
	var pts := []
	for i in SEG + 1:
		var t := float(i) / SEG * 2.0 - 1.0           # −1 … 1
		var x := t * 0.25
		var y := 0.66 - 0.07 * t * t                  # Bogen nach unten zu den Spitzen
		var r := lerpf(0.026, 0.003, pow(absf(t), 1.3))
		pts.append([Vector3(x, y, 0), r])
	for i in SEG:
		var a: Array = pts[i]; var b: Array = pts[i + 1]
		var ta: Vector3 = ((b[0] as Vector3) - (a[0] as Vector3)).normalized()
		var na := ta.cross(Vector3.BACK).normalized()
		for k in SIDES:
			var a0 := TAU * k / SIDES; var a1 := TAU * (k + 1) / SIDES
			var ring := func(c: Array, ang: float) -> Vector3:
				return (c[0] as Vector3) + (na * cos(ang) + Vector3.BACK * sin(ang)) * float(c[1])
			var q := [ring.call(a, a0), ring.call(a, a1), ring.call(b, a1), ring.call(b, a0)]
			for j in [0, 1, 2, 0, 2, 3]:
				var col := Color(0.5, 0.5, 0.52).lerp(Color(0.92, 0.92, 0.94), clampf(absf(float(i) / SEG * 2.0 - 1.0) * 1.4 - 0.4, 0.0, 1.0))
				st.set_color(col); st.set_uv(Vector2(0.2 + float(k) / SIDES * 0.2, 0.86)); st.add_vertex(q[j])
	_ring(st, 0.585, 0.06, 0.024)
	st.generate_normals(); st.set_material(_iron()); st.commit(am)
	mi.mesh = am; n.add_child(mi)
	return n
