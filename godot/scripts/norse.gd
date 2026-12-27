extends RefCounted
## Nordmänner-Bauten für die Jarl-Insel: Langhaus mit Grasdach, Langschiff, Schilde, Runenstein, Trockengestell.
## Alles aus einfachen Formen + Holz-/Steintexturen, Licht über paint.gdshader (Wolkenschatten wie die Welt).

const Pieces := preload("res://scripts/pieces.gd")
const V := "res://assets/village/"

static var _m := {}

static func mat(key: String) -> Material:
	if _m.has(key): return _m[key]
	var m: Material
	match key:
		"wood", "dark":
			# gemalte Bretter (senkrecht), Farbe je Brett leicht anders; Licht über paint.gdshader
			var p := ShaderMaterial.new(); p.shader = load("res://shaders/paint.gdshader")
			p.set_shader_parameter("tex", _planks()); p.set_shader_parameter("has_tex", true); p.set_shader_parameter("sat", 1.0)
			p.set_shader_parameter("col", Color(0.56, 0.43, 0.33) if key == "wood" else Color(0.36, 0.28, 0.22))
			p.set_shader_parameter("tri", true)
			m = p
		"turf":
			var p := ShaderMaterial.new(); p.shader = load("res://shaders/paint.gdshader")
			p.set_shader_parameter("tex", load("res://tex/grass_d.jpg")); p.set_shader_parameter("has_tex", true)
			p.set_shader_parameter("nmap", load("res://tex/grass_n.jpg")); p.set_shader_parameter("has_n", true)
			p.set_shader_parameter("col", Color(0.62, 0.78, 0.42)); p.set_shader_parameter("sat", 0.95); p.set_shader_parameter("tri", true)
			m = p
		"hull":
			var s := StandardMaterial3D.new(); s.albedo_texture = load(V + "T_WoodTrim_BaseColor.png")
			s.normal_enabled = true; s.normal_texture = load(V + "T_WoodTrim_Normal.png"); s.uv1_scale = Vector3(4, 1, 1)
			s.albedo_color = Color(0.62, 0.48, 0.36); s.roughness = 0.85; s.cull_mode = BaseMaterial3D.CULL_DISABLED
			m = s
		"sail":
			var s := StandardMaterial3D.new(); s.albedo_texture = _stripes(); s.cull_mode = BaseMaterial3D.CULL_DISABLED
			s.roughness = 0.95; s.albedo_color = Color(0.95, 0.92, 0.88)
			m = s
		"iron":
			var s := StandardMaterial3D.new(); s.albedo_color = Color(0.32, 0.31, 0.3); s.metallic = 0.7; s.roughness = 0.45; m = s
		"rune":
			var s := StandardMaterial3D.new(); s.albedo_color = Color(0.6, 0.12, 0.08); s.roughness = 0.8; m = s
		_:
			m = Pieces._mat(key)
	_m[key] = m
	return m

## einfarbiges Material, je Farbe nur einmal (damit merge.gd zusammenfassen kann)
static func _flat(col: Color) -> StandardMaterial3D:
	var k := "c" + col.to_html()
	if not _m.has(k):
		var s := StandardMaterial3D.new(); s.albedo_color = col; s.roughness = 0.8; _m[k] = s
	return _m[k]

## Bretter-Textur: 8 senkrechte Bretter mit Fugen, Maserung und unterschiedlicher Tönung
static func _planks() -> ImageTexture:
	if _m.has("planks_tex"): return _m["planks_tex"]
	var W := 256; var img := Image.create(W, W, true, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var tone := []
	for b in 8: tone.append(rng.randf_range(0.82, 1.12))
	for y in W:
		for x in W:
			var b := x / 32; var fx := x % 32
			var grain := 0.92 + 0.08 * sin(float(y) * 0.11 + sin(float(x) * 0.7 + b * 3.0) * 2.0) + rng.randf_range(-0.03, 0.03)
			var v: float = tone[b] * grain
			if fx < 2 or fx > 30: v *= 0.45
			if (y + b * 37) % 128 < 2: v *= 0.55          # Brettstöße
			img.set_pixel(x, y, Color(v, v * 0.97, v * 0.93))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img); _m["planks_tex"] = t
	return t

static func _stripes() -> ImageTexture:
	var img := Image.create(64, 8, false, Image.FORMAT_RGB8)
	for x in 64:
		var red := (x / 8) % 2 == 0
		for y in 8: img.set_pixel(x, y, Color(0.62, 0.1, 0.07) if red else Color(0.9, 0.86, 0.76))
	return ImageTexture.create_from_image(img)

static func _mi(mesh: Mesh, m: String, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat(m); mi.position = pos; mi.rotation = rot
	return mi

static func _box(sz: Vector3, m: String, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new(); b.size = sz
	return _mi(b, m, pos, rot)

static func _cyl(r: float, h: float, m: String, pos: Vector3, rot := Vector3.ZERO, seg := 10) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = h; c.radial_segments = seg; c.rings = 1
	return _mi(c, m, pos, rot)

## Rundschild mit Farbe, Rand und Eisenbuckel; schaut nach +Z
static func shield(col: Color) -> Node3D:
	var n := Node3D.new()
	var c := CylinderMesh.new(); c.top_radius = 0.42; c.bottom_radius = 0.42; c.height = 0.05; c.radial_segments = 16
	c.material = _flat(col)
	var d := MeshInstance3D.new(); d.mesh = c; d.rotation.x = PI / 2; n.add_child(d)
	var hm := _flat(Color(0.9, 0.85, 0.72) if col.get_luminance() < 0.5 else Color(0.25, 0.2, 0.15))
	var stripe := MeshInstance3D.new(); stripe.mesh = BoxMesh.new(); (stripe.mesh as BoxMesh).size = Vector3(0.84, 0.14, 0.02); stripe.mesh.material = hm
	stripe.position.z = 0.03; n.add_child(stripe)
	var rim := TorusMesh.new(); rim.inner_radius = 0.39; rim.outer_radius = 0.45; rim.rings = 16; rim.ring_segments = 4
	n.add_child(_mi(rim, "iron", Vector3.ZERO, Vector3(PI / 2, 0, 0)))
	var boss := SphereMesh.new(); boss.radius = 0.1; boss.height = 0.12
	n.add_child(_mi(boss, "iron", Vector3(0, 0, 0.05)))
	return n

const SHIELD_COLS := [Color(0.58, 0.12, 0.08), Color(0.78, 0.6, 0.2), Color(0.2, 0.3, 0.45), Color(0.15, 0.15, 0.14), Color(0.42, 0.3, 0.15)]

## Langhaus: Länge entlang Z, Tür an der Giebelseite +Z. Grasdach, geschnitzte Giebelbalken, Schilde an den Seiten.
## Gibt Node3D zurück; Kollision als StaticBody3D für Wände.
static func longhouse(L: float, W: float, hall := false) -> Node3D:
	var n := Node3D.new()
	var wh := 2.0; var ridge := W * 0.85 + 0.6; var ov := 0.9
	n.add_child(_box(Vector3(W + 0.5, 1.2, L + 0.5), "stone", Vector3(0, -0.5, 0)))
	n.add_child(_box(Vector3(W - 0.4, 0.06, L - 0.4), "dark", Vector3(0, 0.12, 0)))
	var body := StaticBody3D.new(); n.add_child(body)
	var walls := [[Vector3(0.35, wh, L), Vector3(-W / 2, wh / 2, 0)], [Vector3(0.35, wh, L), Vector3(W / 2, wh / 2, 0)],
		[Vector3(W, wh, 0.35), Vector3(0, wh / 2, -L / 2)],
		[Vector3((W - 1.8) / 2, wh, 0.35), Vector3(-(0.9 + (W - 1.8) / 4), wh / 2, L / 2)], [Vector3((W - 1.8) / 2, wh, 0.35), Vector3(0.9 + (W - 1.8) / 4, wh / 2, L / 2)]]
	for wd in walls:
		n.add_child(_box(wd[0], "wood", wd[1]))
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = wd[0]; cs.shape = bs; cs.position = wd[1]; body.add_child(cs)
	# senkrechte Pfosten außen (Stabbau-Optik)
	for z in range(int(-L / 2) + 1, int(L / 2), 2):
		for x in [-W / 2 - 0.2, W / 2 + 0.2]:
			n.add_child(_box(Vector3(0.22, wh + 0.2, 0.22), "dark", Vector3(x, wh / 2, z)))
	# Grasdach
	var ex := W / 2 + ov; var rise := ridge - (wh - 0.25)
	var ang := atan2(rise, ex); var slab := sqrt(ex * ex + rise * rise) + 0.25
	for sgn in [-1.0, 1.0]:
		var c := Vector3(sgn * ex / 2, (wh - 0.25) + rise / 2, 0)
		n.add_child(_box(Vector3(slab, 0.38, L + 1.6), "turf", c + Vector3(0, 0.12, 0), Vector3(0, 0, -sgn * ang)))
		n.add_child(_box(Vector3(slab, 0.12, L + 1.7), "dark", c - Vector3(0, 0.12, 0), Vector3(0, 0, -sgn * ang)))
		# Windbretter an beiden Giebeln
		for zz in [-(L / 2 + 0.85), L / 2 + 0.85]:
			n.add_child(_box(Vector3(slab + 0.2, 0.32, 0.12), "dark", c + Vector3(0, 0.2, zz), Vector3(0, 0, -sgn * ang)))
	# Giebeldreiecke
	for zz in [-L / 2, L / 2]:
		var pm := PrismMesh.new(); pm.size = Vector3(W, ridge - wh, 0.3)
		n.add_child(_mi(pm, "wood", Vector3(0, wh + (ridge - wh) / 2, zz)))
		# gekreuzte Giebelbalken mit Drachenkopf
		for sgn in [-1.0, 1.0]:
			n.add_child(_box(Vector3(0.2, 2.4, 0.18), "dark", Vector3(sgn * 0.35, ridge + 0.75, zz + signf(zz) * 0.85), Vector3(0, 0, sgn * 0.55)))
			n.add_child(_box(Vector3(0.34, 0.22, 0.2), "dark", Vector3(sgn * 0.95, ridge + 1.75, zz + signf(zz) * 0.85), Vector3(0, 0, sgn * 0.2)))
	# Tür: Rahmen, dunkle Öffnung, Vordach
	for x in [-0.95, 0.95]: n.add_child(_box(Vector3(0.22, 2.3, 0.3), "dark", Vector3(x, 1.15, L / 2 + 0.1)))
	n.add_child(_box(Vector3(2.2, 0.25, 0.32), "dark", Vector3(0, 2.25, L / 2 + 0.1)))
	# Schilde an den Längsseiten
	var k := 0
	for z in range(int(-L / 2) + 2, int(L / 2) - 1, 2):
		for sgn in [-1.0, 1.0]:
			var sh := shield(SHIELD_COLS[k % SHIELD_COLS.size()]); k += 1
			sh.position = Vector3(sgn * (W / 2 + 0.24), 1.25, z); sh.rotation.y = sgn * PI / 2
			n.add_child(sh)
	# Rauch aus dem Dachfirst
	var smoke := CPUParticles3D.new(); smoke.amount = 10; smoke.lifetime = 5.0; smoke.direction = Vector3(0.3, 1, 0); smoke.spread = 12.0
	smoke.initial_velocity_min = 0.5; smoke.initial_velocity_max = 0.9; smoke.gravity = Vector3(0.15, 0.05, 0)
	smoke.scale_amount_min = 1.0; smoke.scale_amount_max = 2.2
	var qm := QuadMesh.new(); qm.size = Vector2(1, 1); qm.material = Pieces._mat("smoke"); smoke.mesh = qm
	var g := Gradient.new(); g.set_color(0, Color(0.45, 0.43, 0.42, 0.35)); g.set_color(1, Color(0.6, 0.6, 0.62, 0.0)); smoke.color_ramp = g
	smoke.position = Vector3(0, ridge + 0.3, -L * 0.15); n.add_child(smoke)
	# Innen: lange Feuerstelle, Bänke, Licht
	n.add_child(_box(Vector3(1.3, 0.22, L * 0.35), "stone", Vector3(0, 0.2, -L * 0.05)))
	var fire: Node3D = Pieces.campfire(); fire.position = Vector3(0, 0.3, -L * 0.05); n.add_child(fire)
	for x in [-W / 2 + 0.7, W / 2 - 0.7]:
		n.add_child(_box(Vector3(0.9, 0.45, L - 2.5), "dark", Vector3(x, 0.35, -0.3)))
	if hall:
		var th: Node3D = Pieces.throne(); th.position = Vector3(0, 0.15, -L / 2 + 1.3); n.add_child(th)
	if Models.vox: load("res://scripts/vox_items.gd").convert(n, 0.125)   # Würfelstil im eigenen Raster (Farbe aus Material/Textur)
	return n

## Langschiff (Bug zeigt nach +Z): geschwungener Rumpf aus Planken, Drachensteven, Mast mit gestreiftem Segel, Schilde, Riemen
static func longship(sail_up := true) -> Node3D:
	var n := Node3D.new()
	var L := 15.0; var NS := 24; var NG := 7
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	for i in NS + 1:
		var t := float(i) / NS
		var z := lerpf(-L / 2, L / 2, t)
		var s := sin(PI * t)
		var w := 1.75 * pow(s, 0.55); var dep := 1.15 * pow(s, 0.35) + 0.05
		var top := 0.95 + 1.1 * pow(absf(2.0 * t - 1.0), 5.0)
		var row := []
		for j in NG + 1:
			var a := lerpf(-PI / 2, PI / 2, float(j) / NG)
			row.append([Vector3(w * sin(a), top - dep * cos(a), z), Vector2(t * 4.0, float(j) / NG)])
		pts.append(row)
	for i in NS:
		for j in NG:
			var q := [pts[i][j], pts[i + 1][j], pts[i + 1][j + 1], pts[i][j + 1]]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_uv(q[idx][1]); st.add_vertex(q[idx][0])
	st.generate_normals()
	var hull := MeshInstance3D.new(); hull.mesh = st.commit(); hull.material_override = mat("hull"); n.add_child(hull)
	# Deck, Steven mit Drachenkopf und Schwanz
	n.add_child(_box(Vector3(2.4, 0.08, L * 0.62), "dark", Vector3(0, 0.55, 0)))
	for sgn in [1.0, -1.0]:
		var base := Vector3(0, 2.0, sgn * L / 2)
		for k in 4:
			var a := 0.35 + k * 0.32
			n.add_child(_box(Vector3(0.22, 0.7, 0.24), "dark", base + Vector3(0, 0.3 + k * 0.42, sgn * (0.15 + k * 0.18)), Vector3(sgn * -a, 0, 0)))
		if sgn > 0:
			n.add_child(_box(Vector3(0.3, 0.3, 0.75), "dark", base + Vector3(0, 2.0, 0.95)))
			n.add_child(_box(Vector3(0.24, 0.12, 0.45), "rune", base + Vector3(0, 1.82, 1.15)))
	# Mast, Rahe, Segel
	n.add_child(_cyl(0.12, 8.5, "dark", Vector3(0, 4.6, 0.3)))
	if sail_up:
		n.add_child(_cyl(0.07, 6.2, "dark", Vector3(0, 8.0, 0.45), Vector3(0, 0, PI / 2)))
		var q := QuadMesh.new(); q.size = Vector2(5.8, 4.6)
		var sail := _mi(q, "sail", Vector3(0, 5.65, 0.5)); n.add_child(sail)
	else:
		n.add_child(_cyl(0.07, 6.2, "dark", Vector3(0, 1.4, 0.3), Vector3(PI / 2, 0, 0)))
	# Schilde an der Reling, Riemen
	var k2 := 0
	for z in range(-5, 6, 1):
		var t := (float(z) + L / 2) / L; var s := sin(PI * t)
		var w := 1.75 * pow(s, 0.55)
		for sgn in [-1.0, 1.0]:
			var sh := shield(SHIELD_COLS[k2 % 4]); k2 += 1
			sh.scale = Vector3.ONE * 0.85; sh.position = Vector3(sgn * (w + 0.05), 1.05, float(z)); sh.rotation.y = sgn * PI / 2
			n.add_child(sh)
			if z % 2 == 0:
				n.add_child(_box(Vector3(3.4, 0.07, 0.1), "wood", Vector3(sgn * (w + 1.4), 0.7, float(z) + 0.5), Vector3(0, 0, sgn * -0.35)))
	if Models.vox: load("res://scripts/vox_items.gd").convert(n, 0.1)   # Würfelstil im eigenen Raster (Farbe aus Material/Textur)
	return n

## Runenstein: hoher, unregelmäßiger Stein mit rotem Runenband
static func runestone() -> Node3D:
	var n := Node3D.new()
	var s := _box(Vector3(1.1, 2.6, 0.5), "stone", Vector3(0, 1.2, 0), Vector3(0, 0, 0.05)); n.add_child(s)
	n.add_child(_box(Vector3(0.9, 0.12, 0.52), "rune", Vector3(0, 1.9, 0), Vector3(0, 0, 0.05)))
	n.add_child(_box(Vector3(0.12, 1.4, 0.52), "rune", Vector3(0.3, 1.1, 0), Vector3(0, 0, 0.05)))
	n.add_child(_box(Vector3(1.6, 0.25, 1.0), "stone", Vector3(0, 0.0, 0)))
	if Models.vox: load("res://scripts/vox_items.gd").convert(n, 0.0625)   # Würfelstil im eigenen Raster (Farbe aus Material/Textur)
	return n

## Trockengestell mit Fellen und Fisch
static func drying_rack() -> Node3D:
	var n := Node3D.new()
	for x in [-1.4, 1.4]:
		n.add_child(_cyl(0.07, 2.2, "dark", Vector3(x, 1.0, 0)))
	n.add_child(_cyl(0.05, 3.0, "dark", Vector3(0, 2.0, 0), Vector3(0, 0, PI / 2)))
	var hide := StandardMaterial3D.new(); hide.albedo_color = Color(0.45, 0.32, 0.2); hide.cull_mode = BaseMaterial3D.CULL_DISABLED; hide.roughness = 0.95
	for x in [-0.8, 0.1]:
		var q := QuadMesh.new(); q.size = Vector2(0.8, 1.1); q.material = hide
		var mi := MeshInstance3D.new(); mi.mesh = q; mi.position = Vector3(x, 1.45, 0); n.add_child(mi)
	var fishm := StandardMaterial3D.new(); fishm.albedo_color = Color(0.62, 0.6, 0.52); fishm.metallic = 0.3; fishm.roughness = 0.5
	for i in 4:
		var c := CapsuleMesh.new(); c.radius = 0.07; c.height = 0.5; c.material = fishm
		var mi := MeshInstance3D.new(); mi.mesh = c; mi.position = Vector3(0.75 + i * 0.18, 1.7, 0); n.add_child(mi)
	if Models.vox: load("res://scripts/vox_items.gd").convert(n, 0.05)   # Würfelstil im eigenen Raster (Farbe aus Material/Textur)
	return n

## Waffenständer mit Speeren und Äxten
static func weapon_rack() -> Node3D:
	var n := Node3D.new()
	n.add_child(_box(Vector3(1.8, 0.12, 0.3), "dark", Vector3(0, 1.1, 0)))
	n.add_child(_box(Vector3(1.8, 0.12, 0.3), "dark", Vector3(0, 0.2, 0)))
	for i in 5:
		var x := -0.7 + i * 0.35
		n.add_child(_cyl(0.03, 2.2, "wood", Vector3(x, 1.1, 0.05), Vector3(0.12, 0, 0), 6))
		var tip := PrismMesh.new(); tip.size = Vector3(0.1, 0.28, 0.03)
		n.add_child(_mi(tip, "iron", Vector3(x, 2.33, 0.18), Vector3(0.12, 0, 0)))
	if Models.vox: load("res://scripts/vox_items.gd").convert(n, 0.05)   # Würfelstil im eigenen Raster (Farbe aus Material/Textur)
	return n
