extends SceneTree
## Stilprobe Würfelwelt (nur Vorschau, nicht im Spiel): Gelände, Dorf, Bäume, Figuren, Trupp mit Bannern, Abendlicht.
## godot --path <projekt> -s voxel_demo.gd -- out=/tmp/vx
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var out := "/tmp/vx"

# ---------- Würfel → Netz (nur sichtbare Seiten, Farbe je Würfel, leichte Kantenabdunklung) ----------
const DIRS := [Vector3i(1,0,0), Vector3i(-1,0,0), Vector3i(0,1,0), Vector3i(0,-1,0), Vector3i(0,0,1), Vector3i(0,0,-1)]
const SHADE := [0.86, 0.86, 1.0, 0.6, 0.93, 0.8]   # Seiten je Richtung leicht verschieden hell (klassischer Würfel-Look)
func mesh_from(vox: Dictionary, s: float, origin := Vector3.ZERO) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in vox:
		var c: Color = vox[p]
		for d in 6:
			var dir: Vector3i = DIRS[d]
			if vox.has(p + dir): continue
			var n := Vector3(dir)
			var a: Vector3; var b: Vector3
			if d < 2: a = Vector3(0,1,0); b = Vector3(0,0,1)
			elif d < 4: a = Vector3(0,0,1); b = Vector3(1,0,0)
			else: a = Vector3(1,0,0); b = Vector3(0,1,0)
			var ctr := (Vector3(p) + Vector3(0.5,0.5,0.5) + n * 0.5) * s + origin
			var q := [ctr + (-a - b) * s * 0.5, ctr + (a - b) * s * 0.5, ctr + (a + b) * s * 0.5, ctr + (-a + b) * s * 0.5]
			if n.dot(((q[1] - q[0]).cross(q[2] - q[0]))) > 0: q.reverse()
			var cc := Color(c.r * SHADE[d], c.g * SHADE[d], c.b * SHADE[d])
			st.set_color(cc); st.set_normal(n)
			for i in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[i])
	return st.commit()

func mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.95
	return m
var M: StandardMaterial3D
func put(mesh: Mesh, pos: Vector3, rot := 0.0, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = M; mi.position = pos; mi.rotation.y = rot
	(parent if parent else root.get_child(0)).add_child(mi); return mi

func jit(c: Color, a := 0.06) -> Color:
	var k := 1.0 + rng.randf_range(-a, a); return Color(c.r * k, c.g * k, c.b * k)

# ---------- Gelände: 0,5-m-Blöcke, Wiese mit Farbflecken, Feldweg, Felder ----------
const B := 0.5
var H := {}
func h_at(x: int, z: int) -> int:
	var k := Vector2i(x, z)
	if not H.has(k):
		var d := Vector2(x, z).length()
		var flat := clampf((d - 40.0) / 40.0, 0.0, 1.0)   # sanft ansteigend vom Dorf weg, Hügelkette am Rand
		H[k] = int(round(noise.get_noise_2d(x, z) * 2.5 * flat + noise.get_noise_2d(x * 0.25, z * 0.25) * 9.0 * flat + flat * flat * 10.0))
	return H[k]
func terrain() -> void:
	var vox := {}
	deco = {}
	var R := 170
	for x in range(-R, R):
		for z in range(-R, R):
			var h := h_at(x, z)
			if absi(x) < 22 and absi(z) < 22: h = 0          # Dorfplatz eben
			H[Vector2i(x, z)] = h
			var path := absi(x - int(sin(z * 0.08) * 4)) <= 1 or (absi(z - 2) <= 1 and x > -40)
			var field := x > 26 and x < 52 and z > -30 and z < 2
			for y in range(h - 2, h + 1):
				var c: Color
				if y < h: c = jit(Color(0.45, 0.32, 0.2), 0.08)
				elif path: c = jit(Color(0.62, 0.5, 0.33), 0.07)
				elif field: c = jit(Color(0.78, 0.64, 0.3) if (z % 3 != 0) else Color(0.5, 0.38, 0.22), 0.06)
				else:
					var g := noise.get_noise_2d(x * 3.0, z * 3.0)
					c = jit(Color(0.34, 0.5, 0.19).lerp(Color(0.47, 0.56, 0.24), clampf(g + 0.5, 0, 1)), 0.06)
				vox[Vector3i(x, y, z)] = c
			# Blumen und Gras auf der Wiese
			if not path and not field and absi(x) + absi(z) > 8 and rng.randf() < 0.08:
				var fc: Color = [Color(0.95, 0.85, 0.3), Color(0.85, 0.25, 0.22), Color(0.7, 0.5, 0.9), Color(0.95, 0.95, 0.9)][rng.randi() % 4]
				var bx := x * 8 + rng.randi() % 7; var bz := z * 8 + rng.randi() % 7; var by := (h + 1) * 8
				for t in 3: deco[Vector3i(bx, by + t, bz)] = Color(0.25, 0.45, 0.15)
				deco[Vector3i(bx, by + 3, bz)] = fc; deco[Vector3i(bx + 1, by + 3, bz)] = fc; deco[Vector3i(bx, by + 3, bz + 1)] = fc   # kleine Blume
			elif not path and not field and rng.randf() < 0.18:
				var bx := x * 8 + rng.randi() % 7; var bz := z * 8 + rng.randi() % 7; var by := (h + 1) * 8
				for t in rng.randi_range(2, 4): deco[Vector3i(bx, by + t - 1, bz)] = jit(Color(0.32, 0.52, 0.17), 0.1)   # Grashalm
			if field and z % 3 != 0:
				for q in range(0, 8, 2):
					for t in range(0, 6): deco[Vector3i(x * 8 + q, (h + 1) * 8 + t, z * 8 + 3)] = jit(Color(0.85, 0.7, 0.32), 0.08)   # Getreide
	put(mesh_from(vox, B), Vector3(0, -B, 0))
	put(mesh_from(deco, B / 8.0), Vector3(0, -B, 0))
var deco := {}
func ground(x: float, z: float) -> float: return (h_at(int(floor(x / B)), int(floor(z / B))) + 1) * B - B

# ---------- Häuser: Putz + Fachwerk, rote Ziegeldächer gestuft, Tür, Fenster, Kamin ----------
func house(w: int, d: int, hgt: int, roof: Color) -> ArrayMesh:
	var v := {}
	var wall := Color(0.9, 0.84, 0.72); var beam := Color(0.42, 0.28, 0.17); var stone := Color(0.55, 0.53, 0.5)
	for x in w:
		for z in d:
			for y in hgt:
				if x > 0 and x < w - 1 and z > 0 and z < d - 1: continue
				var corner := (x == 0 or x == w - 1) and (z == 0 or z == d - 1)
				var c := jit(wall, 0.04)
				if y == 0: c = jit(stone, 0.08)
				elif corner or y == hgt - 1 or (x % 4 == 0 and (z == 0 or z == d - 1)) or (z % 4 == 0 and (x == 0 or x == w - 1)): c = jit(beam, 0.05)
				if z == 0 and x == w / 2 and y > 0 and y < 4: c = Color(0.3, 0.2, 0.12)          # Tür
				if (z == 0 or z == d - 1) and y >= 4 and y <= 5 and x % 4 == 2 and x != w / 2: c = Color(0.25, 0.3, 0.36)   # Fenster
				if (x == 0 or x == w - 1) and y >= 4 and y <= 5 and z % 4 == 2: c = Color(0.25, 0.3, 0.36)
				v[Vector3i(x, y, z)] = c
	# Satteldach mit Überstand, Ziegel in Reihen leicht verschieden
	var top := hgt
	for k in range(0, d / 2 + 2):
		for x in range(-1, w + 1):
			for zz in [k - 1, d - k]:
				var c2 := jit(roof, 0.07) if (x + k) % 2 == 0 else jit(roof.darkened(0.12), 0.05)
				v[Vector3i(x, top + k, zz)] = c2
		if k > 0:
			for x in [0, w - 1]:
				for zz in range(k, d - k): v[Vector3i(x, top + k - 1, zz)] = jit(wall, 0.04)   # Giebel
	for y in range(top, top + d / 2 + 3): v[Vector3i(w - 3, y, d / 2 + 1)] = jit(stone, 0.1)   # Kamin
	return mesh_from(v, B * 0.5)

# ---------- Bäume: Stamm + Blätterwolke aus Würfeln ----------
func tree(big: bool) -> ArrayMesh:
	var v := {}
	var th := 7 if big else 5
	for y in th:
		for x in 2:
			for z in 2: v[Vector3i(x, y, z)] = jit(Color(0.4, 0.27, 0.16), 0.06)
	var r := 5 if big else 4
	var cy := th + r - 1
	var leaf := Color(0.3, 0.52, 0.2) if rng.randf() < 0.6 else Color(0.36, 0.56, 0.22)
	for x in range(-r, r + 2):
		for y in range(-r, r + 1):
			for z in range(-r, r + 2):
				var d := Vector3(x - 0.5, y * 1.15, z - 0.5).length()
				if d < r + rng.randf_range(-0.8, 0.4): v[Vector3i(x, cy + y, z)] = jit(leaf, 0.1)
	return mesh_from(v, B * 0.5)

# ---------- Figuren aus feinen Würfeln (0,06 m): Kopf 8³, Rumpf 8×12×4, Arme/Beine 4×12×4 ----------
const PX := 0.058
func figure(o: Dictionary) -> ArrayMesh:
	var v := {}
	var skin: Color = o.get("skin", Color(0.86, 0.62, 0.45))
	var hair: Color = o.get("hair", Color(0.36, 0.22, 0.12))
	var shirt: Color = o.get("shirt", Color(0.78, 0.72, 0.6))
	var vest = o.get("vest", null)
	var pants: Color = o.get("pants", Color(0.32, 0.34, 0.2))
	var boot: Color = o.get("boot", Color(0.38, 0.24, 0.14))
	var belt: Color = o.get("belt", Color(0.24, 0.15, 0.09))
	var helm = o.get("helm", null)
	# Beine (x 0..7, Höhe 0..11)
	for x in 8:
		for z in 4:
			for y in 12:
				var c := pants
				if y < 4: c = boot
				if y == 3 or y == 4 and o.has("cuff"): c = boot.lightened(0.12)
				if x == 3 or x == 4: c = c.darkened(0.12) if y > 3 else c   # Schritt-Naht
				v[Vector3i(x, y, z)] = jit(c, 0.03)
	# Rumpf
	for x in 8:
		for z in 4:
			for y in range(12, 24):
				var c := shirt
				if vest != null and not (z == 0 and x >= 3 and x <= 4): c = vest
				if y == 13: c = belt
				if y == 13 and z == 0 and (x == 3 or x == 4): c = Color(0.7, 0.7, 0.72)   # Schnalle
				if o.has("tabard") and (z == 0 or z == 3) and x >= 1 and x <= 6 and y < 23:
					c = o["tabard"]
					if z == 0 and o.has("emblem") and ((x >= 3 and x <= 4 and y >= 15 and y <= 21) or (y >= 18 and y <= 19 and x >= 2 and x <= 5)): c = o["emblem"]
				v[Vector3i(x, y, z)] = jit(c, 0.03)
	# Arme (Ärmel oben, Haut unten)
	for side in [-1, 1]:
		var x0 := -4 if side < 0 else 8
		for x in range(x0, x0 + 4):
			for z in 4:
				for y in range(12, 24):
					var c := shirt
					if o.has("armor"): c = o["armor"] if y > 17 else skin
					elif y < 17: c = skin
					if y == 17 and not o.has("armor"): c = shirt.darkened(0.1)   # Ärmelumschlag
					if y < 14: c = skin
					v[Vector3i(x, y, z)] = jit(c, 0.03)
	# Kopf 8×8×8 mit Gesicht (vorn = z 0)
	for x in 8:
		for z in range(-2, 6):
			for y in range(24, 32):
				var c := skin
				var zz := z + 2
				if y >= 30 or (zz >= 5) or ((x == 0 or x == 7) and y >= 28): c = hair
				if zz == 0:
					if y == 27 and (x == 1 or x == 2 or x == 5 or x == 6): c = Color(0.95, 0.95, 0.95) if (x == 1 or x == 6) else Color(0.15, 0.12, 0.1)   # Augen
					if y == 28 and (x >= 1 and x <= 2 or x >= 5 and x <= 6): c = hair.darkened(0.2)   # Brauen
					if y == 26 and (x == 3 or x == 4): c = skin.darkened(0.12)    # Nase
					if o.get("beard", false) and y <= 25: c = hair
					if o.get("beard", false) and y == 25 and (x == 3 or x == 4): c = Color(0.55, 0.3, 0.25)   # Mund
				if helm != null and (y >= 29 or zz >= 4 or ((x == 0 or x == 7) and y >= 26)): c = helm
				v[Vector3i(x, y, z)] = jit(c, 0.025)
	if helm != null:   # Helmkamm
		for z in range(-2, 6): v[Vector3i(3, 32, z)] = jit(o.get("crest", helm), 0.05); v[Vector3i(4, 32, z)] = jit(o.get("crest", helm), 0.05)
	return mesh_from(v, PX, Vector3(-4 * PX, 0, -2 * PX))

func shield(col: Color, emb: Color) -> ArrayMesh:
	var v := {}
	for x in 9:
		for y in 13:
			var c := col
			if x == 0 or x == 8 or y == 0 or y == 12: c = Color(0.75, 0.62, 0.3)
			if (x == 4 and y > 2 and y < 10) or (y == 6 and x > 1 and x < 7): c = emb
			v[Vector3i(x, y, 0)] = jit(c, 0.04)
	return mesh_from(v, PX, Vector3(-4.5 * PX, 0, 0))

func spear() -> ArrayMesh:
	var v := {}
	for y in 44: v[Vector3i(0, y, 0)] = jit(Color(0.45, 0.3, 0.18), 0.05)
	for y in range(44, 48): v[Vector3i(0, y, 0)] = Color(0.75, 0.76, 0.78)
	return mesh_from(v, PX)

func banner(col: Color, emb: Color) -> ArrayMesh:
	var v := {}
	for y in 70: v[Vector3i(0, y, 0)] = jit(Color(0.45, 0.3, 0.18), 0.05)
	for x in range(1, 13):
		for y in range(46, 68):
			var c := col
			if y == 46 or y == 67 or x == 12: c = Color(0.85, 0.7, 0.3)
			var cx := x - 6.5; var cy := y - 57.0
			if cx * cx + cy * cy < 12: c = emb
			v[Vector3i(x, y, 0)] = jit(c, 0.04)
	for x in range(-1, 14): v[Vector3i(x, 68, 0)] = Color(0.85, 0.7, 0.3)
	return mesh_from(v, PX)

func campfire() -> ArrayMesh:
	var v := {}
	for a in 10:
		var x := int(round(cos(a * 0.63) * 4)); var z := int(round(sin(a * 0.63) * 4))
		v[Vector3i(x, 0, z)] = jit(Color(0.5, 0.48, 0.46), 0.1)
	for i in range(-3, 4): v[Vector3i(i, 1, 0)] = Color(0.4, 0.26, 0.15); v[Vector3i(0, 1, i)] = Color(0.36, 0.23, 0.13)
	for y in range(2, 6):
		for x in range(-1, 2):
			for z in range(-1, 2):
				if absi(x) + absi(z) + (y - 2) < 4 and rng.randf() < 0.85: v[Vector3i(x, y, z)] = [Color(0.95, 0.35, 0.08), Color(1.0, 0.55, 0.12), Color(1.0, 0.75, 0.25), Color(1.0, 0.9, 0.5)][y - 2]
	return mesh_from(v, PX * 2.2)

# ---------- Szene ----------
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("out="): out = a.substr(4)
	rng.seed = 5; noise.seed = 11; noise.frequency = 0.035
	var w := Node3D.new(); root.add_child(w)
	M = mat()
	var env := WorldEnvironment.new(); var e := Environment.new()
	var sky := Sky.new(); var ps := ProceduralSkyMaterial.new()
	ps.sky_top_color = Color(0.42, 0.58, 0.82); ps.sky_horizon_color = Color(0.98, 0.8, 0.6); ps.ground_horizon_color = Color(0.9, 0.75, 0.6)
	ps.sun_angle_max = 20; ps.sky_curve = 0.12; sky.sky_material = ps
	e.background_mode = Environment.BG_SKY; e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.62, 0.66, 0.78); e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_exposure = 0.95
	e.fog_enabled = true; e.fog_light_color = Color(0.98, 0.82, 0.62); e.fog_density = 0.0035; e.fog_sun_scatter = 0.3; e.fog_aerial_perspective = 0.0; e.fog_sky_affect = 0.25
	e.glow_enabled = true; e.glow_intensity = 0.5; e.glow_bloom = 0.08
	e.adjustment_enabled = true; e.adjustment_saturation = 1.08; e.adjustment_contrast = 1.05
	env.environment = e; w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-24, -128, 0); sun.light_color = Color(1.0, 0.86, 0.68); sun.light_energy = 2.1
	sun.shadow_enabled = true; sun.directional_shadow_max_distance = 90; w.add_child(sun)
	terrain()
	# Dorf um den Platz
	var roofs := [Color(0.72, 0.3, 0.2), Color(0.66, 0.34, 0.22), Color(0.6, 0.27, 0.18)]
	var spots := [Vector3(-14, 0, -12), Vector3(-3, 0, -15), Vector3(9, 0, -14), Vector3(-17, 0, 1), Vector3(13, 0, 4), Vector3(-12, 0, 14), Vector3(5, 0, 15),
		Vector3(-27, 0, -8), Vector3(21, 0, -20), Vector3(-25, 0, 9), Vector3(-6, 0, -27), Vector3(8, 0, -28), Vector3(-20, 0, -22), Vector3(17, 0, 15), Vector3(-2, 0, 26), Vector3(-28, 0, 22)]
	for i in spots.size():
		var p: Vector3 = spots[i]
		put(house(12 + (i % 3) * 2, 10 + (i % 2) * 2, 8 + (i % 2), roofs[i % 3]), Vector3(p.x, ground(p.x, p.z), p.z), [0.0, PI / 2, PI, -PI / 2][i % 4])
	# Bäume außerhalb
	for i in 60:
		var a := rng.randf() * TAU; var r := rng.randf_range(24, 60)
		var x := cos(a) * r; var z := sin(a) * r
		if x > 12 and x < 27 and z > -16 and z < 2: continue
		put(tree(rng.randf() < 0.5), Vector3(x, ground(x, z), z))
	# Lagerfeuer auf dem Platz, Bewohner
	put(campfire(), Vector3(0, 0.0, 0))
	var fire := OmniLight3D.new(); fire.position = Vector3(0, 0.5, 0); fire.light_color = Color(1, 0.6, 0.25); fire.light_energy = 2.0; fire.omni_range = 6; w.add_child(fire)
	var villagers := [
		{"beard": true, "vest": Color(0.36, 0.22, 0.13), "cuff": true},
		{"hair": Color(0.2, 0.14, 0.1), "shirt": Color(0.6, 0.35, 0.3), "pants": Color(0.38, 0.3, 0.22)},
		{"hair": Color(0.75, 0.6, 0.35), "shirt": Color(0.45, 0.55, 0.38), "vest": Color(0.5, 0.36, 0.24)},
		{"beard": true, "hair": Color(0.6, 0.6, 0.58), "shirt": Color(0.5, 0.42, 0.55), "pants": Color(0.3, 0.26, 0.24)},
		{"hair": Color(0.45, 0.25, 0.12), "shirt": Color(0.8, 0.74, 0.6), "vest": Color(0.3, 0.38, 0.5)}]
	var fpos := [Vector3(2.2, 0, 1.2), Vector3(-2.0, 0, 1.6), Vector3(0.6, 0, -2.3), Vector3(-1.8, 0, -1.4), Vector3(3.8, 0, -3.5)]
	for i in villagers.size():
		var p: Vector3 = fpos[i]
		put(figure(villagers[i]), p, atan2(-p.x, -p.z) + PI)
	# Trupp: 8×5 Soldaten in roten Waffenröcken mit Schild, Speer, Helm; Banner
	var army := Node3D.new(); w.add_child(army); army.position = Vector3(30, 0, 12); army.rotation.y = -0.5
	var sold := figure({"tabard": Color(0.72, 0.14, 0.12), "emblem": Color(0.95, 0.8, 0.3), "armor": Color(0.55, 0.56, 0.6), "helm": Color(0.6, 0.6, 0.64), "crest": Color(0.8, 0.15, 0.12), "pants": Color(0.35, 0.3, 0.25), "shirt": Color(0.6, 0.15, 0.12)})
	var sh := shield(Color(0.72, 0.14, 0.12), Color(0.95, 0.8, 0.3)); var sp := spear()
	for r in 5:
		for c in 8:
			var lp := Vector3((c - 3.5) * 1.0, 0, r * 1.1) + Vector3(rng.randf_range(-0.08, 0.08), 0, rng.randf_range(-0.08, 0.08))
			var g := army.global_transform * lp
			var n := put(sold, lp + Vector3(0, ground(g.x, g.z), 0), 0.0, army)
			var s2 := put(sh, Vector3(-0.3, 0.75, -0.18), 0.0, n); s2.rotation.y = 0.15
			put(sp, Vector3(0.32, 0.0, -0.05), 0.0, n)
	for c in [-2, 2]:
		var g := army.global_transform * Vector3(c, 0, -1.3)
		put(banner(Color(0.72, 0.14, 0.12), Color(0.95, 0.8, 0.3)), Vector3(c, ground(g.x, g.z), -1.3), 0.0, army)
	# Kameras
	var cam := Camera3D.new(); w.add_child(cam)
	var ca := CameraAttributesPractical.new(); cam.attributes = ca
	var shots := [
		["dorf", Vector3(-24, 13, 26), Vector3(4, -3, -8), 55.0, false, 0.0],
		["trupp", Vector3(23.5, 2.0, 2.5), Vector3(31, 1.2, 13), 50.0, true, 30.0],
		["feuer", Vector3(-1.0, 1.7, 6.2), Vector3(0.4, 0.9, -0.5), 50.0, true, 22.0],
		["weit", Vector3(42, 11, 40), Vector3(20, 0, 5), 55.0, false, 0.0]]
	for s in shots:
		cam.position = s[1]; cam.look_at(s[2]); cam.fov = s[3]
		ca.dof_blur_far_enabled = false; ca.dof_blur_far_distance = s[5]; ca.dof_blur_far_transition = 25.0; ca.dof_blur_amount = 0.025
		for k in 6: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + "_" + s[0] + ".png")
		print("SHOT ", s[0])
	quit()
