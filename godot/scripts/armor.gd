extends RefCounted
## Rüstungs- und Kleidungsteile, im Code gebaut (Stil: Village-Kit-Texturen wie die Axt).
## Jedes Teil wird in Modell-Koordinaten der Ruhepose (T-Pose, Blick +Z, Füße y=0) gebaut
## und per BoneAttachment3D an einen Knochen gehängt → bewegt sich mit den Animationen.
## Maße stammen aus tools/measure.gd (Mann; Frau wird über `fs` skaliert).

const V := "res://assets/village/"
const METAL_UV := Vector2(0.81, 0.915)   # grauer Metallstreifen im Holz-Trim-Sheet

# --- Materialien --------------------------------------------------------------
static var _mats := {}

static func metal(tint := Color(0.88, 0.89, 0.93)) -> StandardMaterial3D:
	var k := "m" + tint.to_html()
	if _mats.has(k): return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(V + "T_WoodTrim_BaseColor.png")
	m.albedo_color = tint
	m.vertex_color_use_as_albedo = true
	m.metallic = 0.5; m.roughness = 0.4
	m.vertex_color_is_srgb = true
	_mats[k] = m; return m

static func gold() -> StandardMaterial3D:
	if _mats.has("gold"): return _mats["gold"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.72, 0.28); m.metallic = 0.75; m.roughness = 0.32
	m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
	_mats["gold"] = m; return m

static func cloth(c: Color) -> StandardMaterial3D:
	var k := "c" + c.to_html()
	if _mats.has(k): return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = 0.92
	m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
	m.normal_enabled = true; m.normal_texture = load(V + "T_Plaster_Normal.png"); m.normal_scale = 0.35
	m.uv1_scale = Vector3(3, 3, 3)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[k] = m; return m

## Wollstoff für Blender-Teile (UV in Metern): feines Gewebe, matt, weicher Randglanz
static func wool(c: Color) -> StandardMaterial3D:
	var k := "w" + c.to_html()
	if _mats.has(k): return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = 0.95
	m.normal_enabled = true; m.normal_texture = load("res://assets/materials/D_Stoff_Normal.png"); m.normal_scale = 0.6
	m.uv1_scale = Vector3(16, 16, 1)
	m.rim_enabled = true; m.rim = 0.25; m.rim_tint = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[k] = m; return m

static func fur(c := Color(0.93, 0.9, 0.84)) -> StandardMaterial3D:
	var k := "f" + c.to_html()
	if _mats.has(k): return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = 1.0
	m.vertex_color_use_as_albedo = true
	m.normal_enabled = true; m.normal_texture = load(V + "T_Plaster_Normal.png"); m.normal_scale = 1.0
	m.uv1_scale = Vector3(6, 6, 6)
	_mats[k] = m; return m

# --- Grundformen ---------------------------------------------------------------
## Ellipsoid-Ausschnitt: Mitte c, Radien r, Breitengrad lat0..lat1 (−90 unten … +90 oben), Längengrad lon0..lon1 (0 = +Z vorn)
static func ellip(st: SurfaceTool, c: Vector3, r: Vector3, lat0: float, lat1: float, lon0 := -180.0, lon1 := 180.0, seg := 14, rings := 7, col := Color.WHITE, uvy := 0.86) -> void:
	for i in rings:
		var a0 := deg_to_rad(lerpf(lat0, lat1, float(i) / rings)); var a1 := deg_to_rad(lerpf(lat0, lat1, float(i + 1) / rings))
		for j in seg:
			var b0 := deg_to_rad(lerpf(lon0, lon1, float(j) / seg)); var b1 := deg_to_rad(lerpf(lon0, lon1, float(j + 1) / seg))
			var p := func(a: float, b: float) -> Vector3:
				return c + Vector3(sin(b) * cos(a) * r.x, sin(a) * r.y, cos(b) * cos(a) * r.z)
			var q := [p.call(a0, b0), p.call(a0, b1), p.call(a1, b1), p.call(a1, b0)]
			_quad(st, q, col, Vector2(float(j) / seg * 0.5, uvy))

## Röhre mit Profil: rings = [[y, rx, rz_vorn, rz_hinten, z_mitte], …], optional nur Vorderseite (lon-Bereich)
static func tube(st: SurfaceTool, rings: Array, seg := 16, lon0 := -180.0, lon1 := 180.0, col := Color.WHITE, uvy := 0.86, off := Vector3.ZERO) -> void:
	for i in rings.size() - 1:
		var A: Array = rings[i]; var B: Array = rings[i + 1]
		for j in seg:
			var b0 := deg_to_rad(lerpf(lon0, lon1, float(j) / seg)); var b1 := deg_to_rad(lerpf(lon0, lon1, float(j + 1) / seg))
			var p := func(R: Array, b: float) -> Vector3:
				var rz: float = R[2] if cos(b) > 0.0 else R[3]
				return off + Vector3(sin(b) * float(R[1]), float(R[0]), float(R[4]) + cos(b) * rz)
			_quad(st, [p.call(A, b0), p.call(A, b1), p.call(B, b1), p.call(B, b0)], col, Vector2(float(j) / seg * 0.5, uvy))

static func _quad(st: SurfaceTool, q: Array, col: Color, uv: Vector2) -> void:
	for k in [0, 2, 1, 0, 3, 2]:
		st.set_color(col); st.set_uv(uv + Vector2(float(k % 2) * 0.03, 0.0)); st.add_vertex(q[k])

## Flaches, leicht gewölbtes Tuch (z. B. Wappenrock, Umhang): Breite oben/unten, Wölbung nach außen
static func panel(st: SurfaceTool, top: Vector3, bottom: Vector3, w_top: float, w_bot: float, bulge: float, out_dir: float, col := Color.WHITE, trim := Color(-1, 0, 0), cols := 6, rows := 8) -> void:
	var us := [0.0, 0.07]
	for j in range(1, cols): us.append(0.07 + 0.86 * j / float(cols))
	us.append(0.93); us.append(1.0)
	var vs := []
	for i in range(rows): vs.append(0.92 * i / float(rows))
	vs.append(0.92); vs.append(1.0)
	var has_trim := trim.r >= 0.0
	for i in vs.size() - 1:
		for j in us.size() - 1:
			var pts := []
			for d in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var u: float = us[j + d[0]]; var v: float = vs[i + d[1]]
				var w := lerpf(w_top, w_bot, v)
				var p := top.lerp(bottom, v) + Vector3((u - 0.5) * w, 0, 0)
				p.z += out_dir * bulge * sin(u * PI) * (1.0 - 0.3 * v)
				pts.append(p)
			var edge := has_trim and (j == 0 or j == us.size() - 2 or i == vs.size() - 2)
			for k in [0, 2, 1, 0, 3, 2]:
				st.set_color(trim if edge else col)
				st.set_uv(Vector2(us[j], vs[i])); st.add_vertex(pts[k])

## Gewichtetes (geskinntes) Tuch: folgt oben dem Oberkörper, unten Becken bzw. Oberschenkeln.
## legs = true: unterhalb der Hüfte nach links/rechts auf die Oberschenkel verteilt (Wappenrock, Schürze)
static func skinned_panel(o: Dictionary, top: Vector3, bottom: Vector3, w_top: float, w_bot: float, bulge: float, out_dir: float, col: Color, trim: Color, legs: bool, cols := 8, rows := 12) -> ArrayMesh:
	var bones: Dictionary = o["_bones"]
	var xf: Transform3D = o["_to_skel"]
	var st := _st()
	var us := [0.0, 0.07]
	for j in range(1, cols): us.append(0.07 + 0.86 * j / float(cols))
	us.append(0.93); us.append(1.0)
	var vs := []
	for i in range(rows): vs.append(0.93 * i / float(rows))
	vs.append(0.93); vs.append(1.0)
	var has_trim := trim.r >= 0.0
	for i in vs.size() - 1:
		for j in us.size() - 1:
			var pts := []
			for d in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var u: float = us[j + d[0]]; var v: float = vs[i + d[1]]
				var p := top.lerp(bottom, v) + Vector3((u - 0.5) * lerpf(w_top, w_bot, v), 0, 0)
				p.z += out_dir * bulge * sin(u * PI) * (1.0 - 0.3 * v)
				pts.append(p)
			var edge := has_trim and (j == 0 or j == us.size() - 2 or i == vs.size() - 2)
			for k in [0, 2, 1, 0, 3, 2]:
				var p: Vector3 = pts[k]
				var w := _weights(p, legs)
				if not legs and bones.has("cape"):   # Umhang: unten am Umhang-Knochen (CapeMod hält ihn hinter den Beinen)
					var c := clampf((1.32 - p.y) / 0.42, 0.0, 1.0); c = c * c * (3.0 - 2.0 * c)
					w = [["spine_03", 1.0 - c], ["cape", c], ["spine_02", 0.0], ["pelvis", 0.0]]
				var bi := PackedInt32Array(); var bw := PackedFloat32Array()
				for e in w:
					bi.append(int(bones.get(e[0], 0))); bw.append(float(e[1]))
				st.set_color(trim if edge else col)
				st.set_uv(Vector2(p.x * 2.0, p.y * 2.0))
				st.set_bones(bi); st.set_weights(bw)
				st.add_vertex(xf * p)
	st.generate_normals(); st.set_material(cloth(Color.WHITE))
	return st.commit()

## 4 Knochengewichte je nach Höhe: Brust → Bauch → Becken → (Oberschenkel)
static func _weights(p: Vector3, legs: bool) -> Array:
	var y := p.y
	if y > 1.30: return [["spine_03", 1.0], ["spine_02", 0.0], ["spine_01", 0.0], ["pelvis", 0.0]]
	if y > 1.12:
		var t := (1.30 - y) / 0.18
		return [["spine_03", 1.0 - t], ["spine_02", t], ["spine_01", 0.0], ["pelvis", 0.0]]
	if y > 0.95:
		var t := (1.12 - y) / 0.17
		return [["spine_02", (1.0 - t) * 0.6], ["spine_01", (1.0 - t) * 0.4], ["pelvis", t], ["spine_03", 0.0]]
	if not legs:   # Umhang: unten halb Oberkörper, halb Becken → schwingt nicht mit jeder Hüftbewegung aus
		return [["pelvis", 0.5], ["spine_02", 0.3], ["spine_03", 0.2], ["spine_01", 0.0]]
	# unterhalb der Hüfte: je weiter unten und seitlich, desto mehr folgt das Tuch dem Bein
	var down := clampf((0.95 - y) / 0.30, 0.0, 1.0)
	var side := clampf(p.x / 0.09, -1.0, 1.0)          # +x = links (Figur blickt +Z)
	var wl := down * clampf(0.5 + side * 0.5, 0.0, 1.0)
	var wr := down * clampf(0.5 - side * 0.5, 0.0, 1.0)
	return [["pelvis", 1.0 - down], ["thigh_l", wl], ["thigh_r", wr], ["spine_01", 0.0]]

static func _mesh(st: SurfaceTool, mat: Material) -> ArrayMesh:
	st.generate_normals(); st.set_material(mat)
	return st.commit()

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st

# --- Teile ---------------------------------------------------------------------
## Rückgabe je Teil: Array von [Knochenname, ArrayMesh]
static func build(kind: String, o: Dictionary) -> Array:
	var cl: Color = o.get("cloth", Color(0.62, 0.12, 0.10))
	var tr: Color = o.get("trim", Color(0.92, 0.72, 0.30))
	var mt: Color = o.get("metal", Color(0.88, 0.89, 0.93))
	var fc: Color = o.get("fur", Color(0.42, 0.30, 0.20))
	match kind:
		"helm_nasal":   # Normannenhelm: spitze Haube, Stirnband, Nasenschutz
			var st := _st()
			ellip(st, Vector3(0, 1.705, -0.012), Vector3(0.118, 0.155, 0.135), 0, 90, -180, 180, 16, 6)
			tube(st, [[1.672, 0.121, 0.138, 0.138, -0.012], [1.712, 0.122, 0.139, 0.139, -0.012]], 16, -180, 180, Color(0.6, 0.6, 0.62))
			# Nasenschutz
			var n := [Vector3(-0.018, 1.70, 0.128), Vector3(0.018, 1.70, 0.128), Vector3(0.014, 1.60, 0.135), Vector3(-0.014, 1.60, 0.135)]
			_quad(st, n, Color(0.7, 0.7, 0.72), Vector2(0.1, 0.86))
			return [["Head", _mesh(st, metal(mt))]]
		"helm_kettle":  # Eisenhut der Wachen: Kuppel + breite Krempe
			var st := _st()
			ellip(st, Vector3(0, 1.715, -0.01), Vector3(0.12, 0.12, 0.135), 0, 90, -180, 180, 16, 5)
			tube(st, [[1.712, 0.122, 0.137, 0.137, -0.01], [1.69, 0.20, 0.215, 0.215, -0.01], [1.682, 0.205, 0.22, 0.22, -0.01]], 20, -180, 180, Color(0.85, 0.85, 0.88))
			return [["Head", _mesh(st, metal(mt))]]
		"helm_great":   # Topfhelm der Ritter, mit Sehschlitz und Kreuz
			var st := _st()
			tube(st, [[1.57, 0.128, 0.15, 0.14, -0.01], [1.735, 0.13, 0.152, 0.142, -0.01]], 18)
			tube(st, [[1.735, 0.13, 0.152, 0.142, -0.01], [1.755, 0.13, 0.152, 0.142, -0.01]], 18, -40, 40, Color(0.08, 0.08, 0.09))
			tube(st, [[1.755, 0.13, 0.152, 0.142, -0.01], [1.83, 0.128, 0.148, 0.138, -0.01]], 18)
			ellip(st, Vector3(0, 1.83, -0.01), Vector3(0.128, 0.04, 0.143), 0, 90, -180, 180, 18, 3)
			var gst := _st()   # goldenes Kreuz vorn
			_quad(gst, [Vector3(-0.012, 1.73, 0.157), Vector3(0.012, 1.73, 0.157), Vector3(0.012, 1.59, 0.157), Vector3(-0.012, 1.59, 0.157)], Color.WHITE, Vector2.ZERO)
			_quad(gst, [Vector3(-0.06, 1.68, 0.156), Vector3(0.06, 1.68, 0.156), Vector3(0.06, 1.66, 0.156), Vector3(-0.06, 1.66, 0.156)], Color.WHITE, Vector2.ZERO)
			return [["Head", _mesh(st, metal(mt))], ["Head", _mesh(gst, gold())]]
		"crown":
			var st := _st()
			tube(st, [[1.775, 0.112, 0.128, 0.128, -0.012], [1.815, 0.114, 0.13, 0.13, -0.012]], 20)
			for k in 8:   # Zacken
				var b := TAU * k / 8.0
				var dir := Vector3(sin(b), 0, cos(b))
				var base := Vector3(0, 1.815, -0.012) + Vector3(dir.x * 0.115, 0, dir.z * 0.131)
				var side := Vector3(dir.z, 0, -dir.x) * 0.028
				for t in [[base - side, base + side, base + Vector3(0, 0.05, 0) + dir * 0.004]]:
					for v in [t[0], t[1], t[2], t[0], t[2], t[1]]:
						st.set_color(Color.WHITE); st.add_vertex(v)
			return [["Head", _mesh(st, gold())]]
		"breastplate":  # Brustpanzer (Oberkörper) + Bauchreifen (Becken)
			var st := _st()
			tube(st, [[1.12, 0.168, 0.150, 0.140, 0.01], [1.24, 0.178, 0.165, 0.145, 0.01], [1.36, 0.19, 0.172, 0.150, 0.0], [1.44, 0.175, 0.16, 0.150, -0.01], [1.50, 0.12, 0.10, 0.11, -0.03]], 18)
			var lo := _st()
			tube(lo, [[0.90, 0.19, 0.16, 0.16, -0.01], [0.98, 0.185, 0.16, 0.155, -0.01], [1.06, 0.175, 0.155, 0.15, 0.0], [1.13, 0.17, 0.152, 0.142, 0.01]], 18, -180, 180, Color(0.85, 0.85, 0.88))
			return [["spine_03", _mesh(st, metal(mt))], ["pelvis", _mesh(lo, metal(mt))]]
		"pauldrons":
			var out := []
			for s in [-1.0, 1.0]:
				var st := _st()
				ellip(st, Vector3(0.215 * s, 1.465, -0.02), Vector3(0.10, 0.085, 0.105), -10, 90, -180, 180, 14, 5)
				ellip(st, Vector3(0.215 * s, 1.43, -0.02), Vector3(0.112, 0.07, 0.115), -15, 40, -180, 180, 14, 3, Color(0.85, 0.85, 0.88))
				out.append(["upperarm_" + ("l" if s > 0 else "r"), _mesh(st, metal(mt))])
			return out
		"tabard":       # Wappenrock: vorn + hinten, ein Stück, geskinnt
			var out := []
			# über Plattenrüstung weiter abstehen (sonst stechen Brustpanzer und Bauchreifen durch)
			var pl: float = 0.045 if (o.get("gear", []) as Array).has("brustpanzer") else 0.0
			for d in [1.0, -1.0]:
				var zt := (0.11 + pl) if d > 0 else (-0.175 - pl)
				var zb := (0.15 + pl * 1.3) if d > 0 else (-0.20 - pl * 1.3)
				out.append(["*skin", skinned_panel(o, Vector3(0, 1.47, zt - 0.01), Vector3(0, 0.62, zb - 0.02), 0.30, 0.40, 0.05, d, cl, tr, true)])
			# Wappenschild vorn auf der Brust
			var em := _st()
			var sh := PackedVector2Array([Vector2(-0.06, 0.07), Vector2(0.06, 0.07), Vector2(0.06, 0.0), Vector2(0.0, -0.075), Vector2(-0.06, 0.0)])
			var tri := Geometry2D.triangulate_polygon(sh)
			for t in tri:
				em.set_color(tr); em.add_vertex(Vector3(sh[t].x, 1.31 + sh[t].y, 0.178 + pl))
			var em2 := _st()   # Balken im Schild
			var ez := 0.180 + pl
			_quad(em2, [Vector3(-0.012, 1.375, ez), Vector3(0.012, 1.375, ez), Vector3(0.012, 1.245, ez), Vector3(-0.012, 1.245, ez)], cl, Vector2.ZERO)
			_quad(em2, [Vector3(-0.055, 1.33, ez), Vector3(0.055, 1.33, ez), Vector3(0.055, 1.305, ez), Vector3(-0.055, 1.305, ez)], cl, Vector2.ZERO)
			out.append(["spine_03", _mesh(em, cloth(Color.WHITE))])
			out.append(["spine_03", _mesh(em2, cloth(Color.WHITE))])
			return out
		"cape":
			var cape := skinned_panel(o, Vector3(0, 1.50, -0.16), Vector3(0, 0.40, -0.34), 0.40, 0.62, 0.10, -1.0, cl, tr, false, 8, 12)
			var col := _st()   # Pelzkragen
			tube(col, [[1.45, 0.175, 0.15, 0.16, -0.02], [1.49, 0.165, 0.14, 0.155, -0.03], [1.53, 0.12, 0.105, 0.12, -0.04]], 18)
			return [["*skin", cape], ["spine_03", _mesh(col, fur(fc))]]
		"apron":        # Lederschürze (Schmied), geskinnt
			var lc := Color(0.36, 0.22, 0.12)
			return [["*skin", skinned_panel(o, Vector3(0, 1.42, 0.125), Vector3(0, 0.55, 0.13), 0.24, 0.36, 0.04, 1.0, lc, lc.darkened(0.35), true)]]
		"scarf":        # Gesichtstuch (Bandit)
			var st := _st()
			ellip(st, Vector3(0, 1.655, 0.0), Vector3(0.098, 0.085, 0.132), -70, 5, -105, 105, 14, 5, cl)
			return [["Head", _mesh(st, cloth(Color.WHITE))]]
		"belt":
			var st := _st()
			tube(st, [[0.96, 0.19, 0.18, 0.165, -0.01], [1.01, 0.188, 0.178, 0.163, -0.01]], 18, -180, 180, Color(0.25, 0.15, 0.08))
			var bk := _st()
			_quad(bk, [Vector3(-0.025, 1.005, 0.172), Vector3(0.025, 1.005, 0.172), Vector3(0.025, 0.965, 0.172), Vector3(-0.025, 0.965, 0.172)], Color.WHITE, Vector2.ZERO)
			return [["pelvis", _mesh(st, cloth(Color.WHITE))], ["pelvis", _mesh(bk, gold())]]
		"wraps":        # Fußlappen des Gestrandeten: Stoffbahnen um Fuß und Wade, mit Schnur gebunden
			var out := []
			var lin := Color(0.38, 0.29, 0.18); var dk := Color(0.27, 0.20, 0.13); var cord := Color(0.22, 0.16, 0.10)
			for sd in [1.0, -1.0]:
				var x: float = 0.0906 * sd
				var sfx: String = "_l" if sd > 0.0 else "_r"
				var cf := _st()   # Wade: überlappende Bahnen (abwechselnd hell/dunkel → gewickelt)
				for i in 7:
					var y0 := 0.13 + i * 0.05; var y1 := y0 + 0.058
					var r0 := lerpf(0.058, 0.066, i / 6.0); var r1 := r0 + 0.004
					tube(cf, [[y0, r0, r0, r0 + 0.004, -0.04 + i * 0.001], [y1, r1, r1, r1 + 0.004, -0.04 + i * 0.001]], 14, -180, 180, lin if i % 2 == 0 else dk, 0.86, Vector3(x, 0, 0))
				var cd := _st()
				for y in [0.17, 0.27, 0.37]:
					var r: float = lerpf(0.062, 0.071, (float(y) - 0.13) / 0.35)
					tube(cd, [[y, r, r, r + 0.004, -0.04], [y + 0.012, r, r, r + 0.004, -0.04]], 12, -180, 180, cord, 0.86, Vector3(x, 0, 0))
				var ft := _st()   # Fuß: Ferse bis Zehen eingeschlagen
				tube(ft, [[0.0, 0.046, 0.150, 0.060, -0.04], [0.02, 0.054, 0.158, 0.066, -0.04], [0.05, 0.056, 0.150, 0.066, -0.04], [0.08, 0.052, 0.11, 0.064, -0.04], [0.11, 0.050, 0.07, 0.062, -0.04], [0.14, 0.058, 0.06, 0.062, -0.04]], 16, -180, 180, lin.darkened(0.1), 0.86, Vector3(x, 0, 0))
				var sole := _st()
				_quad(sole, [Vector3(x - 0.05, 0.002, 0.13), Vector3(x + 0.05, 0.002, 0.13), Vector3(x + 0.05, 0.002, -0.10), Vector3(x - 0.05, 0.002, -0.10)], Color(0.25, 0.2, 0.15), Vector2.ZERO)
				out.append(["calf" + sfx, _mesh(cf, cloth(Color.WHITE))])
				out.append(["calf" + sfx, _mesh(cd, cloth(Color.WHITE))])
				out.append(["foot" + sfx, _mesh(ft, cloth(Color.WHITE))])
				out.append(["foot" + sfx, _mesh(sole, cloth(Color.WHITE))])
			return out
		"rope":         # Strick statt Gürtel, mit Knoten und herabhängenden Enden
			var rc := Color(0.50, 0.40, 0.26)
			var st := _st()
			tube(st, [[1.055, 0.182, 0.172, 0.16, -0.01], [1.07, 0.182, 0.172, 0.16, -0.01]], 22, -180, 180, rc)
			tube(st, [[1.07, 0.18, 0.17, 0.158, -0.01], [1.084, 0.18, 0.17, 0.158, -0.01]], 22, -180, 180, rc.darkened(0.2))
			var kn := _st()
			tube(kn, [[1.045, 0.016, 0.016, 0.016, 0.0], [1.068, 0.022, 0.022, 0.022, 0.0], [1.09, 0.016, 0.016, 0.016, 0.0]], 8, -180, 180, rc.darkened(0.1), 0.86, Vector3(0.07, 0, 0.158))
			for e in [[0.06, 0.16], [0.085, 0.13]]:
				tube(kn, [[0.88 + e[1] * 0.3, 0.007, 0.007, 0.007, 0.0], [1.055, 0.008, 0.008, 0.008, 0.0]], 6, -180, 180, rc, 0.86, Vector3(e[0], 0, 0.17))
			return [["pelvis", _mesh(st, cloth(Color.WHITE))], ["pelvis", _mesh(kn, cloth(Color.WHITE))]]
	push_warning("Unbekanntes Rüstungsteil: " + kind)
	return []
