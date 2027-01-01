extends RefCounted
## Modelle der Bauteile (Etappe 1). Lagerfeuer und Schmelzofen selbst gebaut; Werkbank/Truhe vorläufig,
## bis das Fantasy Props MegaKit da ist. Alle Teile: Ursprung am Boden, Vorderseite +Z.

const V := "res://assets/village/"
static var _m := {}

static func _mat(key: String) -> Material:
	if _m.has(key): return _m[key]
	var m := StandardMaterial3D.new()
	if key.begins_with("c:"):   # einfache Farbe, z. B. "c:8a3b2a"
		m.albedo_color = Color.html(key.substr(2)); m.roughness = 0.9; _m[key] = m; return m
	match key:
		"iron": m.albedo_color = Color(0.42, 0.44, 0.47); m.metallic = 0.6; m.roughness = 0.45
		"stone":
			m.albedo_texture = load(V + "T_RockTrim_BaseColor.png"); m.normal_enabled = true; m.normal_texture = load(V + "T_RockTrim_Normal.png")
			m.uv1_triplanar = true; m.uv1_scale = Vector3(1.6, 1.6, 1.6); m.roughness = 0.9
		"masonry":   # Bruchsteinmauerwerk (Brunnen)
			m.albedo_texture = load(V + "T_UnevenBrick_BaseColor.png"); m.normal_enabled = true; m.normal_texture = load(V + "T_UnevenBrick_Normal.png")
			m.uv1_triplanar = true; m.uv1_scale = Vector3(1.3, 1.3, 1.3); m.roughness = 0.95; m.albedo_color = Color(0.74, 0.7, 0.64)
		"bark":
			m.albedo_color = Color(0.36, 0.25, 0.16); m.roughness = 0.95
			m.normal_enabled = true; m.normal_texture = load("res://assets/materials/D_Leder_Normal.png"); m.uv1_scale = Vector3(2, 4, 1)
		"woodcut": m.albedo_color = Color(0.78, 0.6, 0.38); m.roughness = 0.9
		"plank":
			# eigener Ausschnitt nur mit Brettern: T_WoodTrim enthält auch Hirnholz- und Steinstreifen
			m.albedo_texture = load(V + "T_Plank_BaseColor.png"); m.normal_enabled = true; m.normal_texture = load(V + "T_Plank_Normal.png")
			m.uv1_triplanar = true; m.uv1_scale = Vector3(0.8, 0.8, 0.8); m.roughness = 0.85
		"ash": m.albedo_color = Color(0.12, 0.1, 0.09); m.roughness = 1.0
		"ember":
			m.albedo_color = Color(0.2, 0.05, 0.0); m.emission_enabled = true; m.emission = Color(1.0, 0.35, 0.05); m.emission_energy_multiplier = 2.5
		"flame":
			m = StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true
			m.albedo_texture = _soft_tex()
		"smoke":
			m = StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.vertex_color_use_as_albedo = true; m.albedo_texture = _soft_tex()
	_m[key] = m
	return m

static var _soft: Texture2D
static func _soft_tex() -> Texture2D:
	if _soft: return _soft
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new(); t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(0.5, 0.0); t.width = 64; t.height = 64
	_soft = t; return t

static func _mesh(m: Mesh, mat: String, pos: Vector3, rot := Vector3.ZERO, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = _mat(mat)
	mi.position = pos; mi.rotation = rot; mi.scale = sc
	return mi

## Lagerfeuer: Steinring, Holzscheite als Zelt, Glut, Flammen, Rauch, flackerndes Licht
static func campfire(with_fire := true) -> Node3D:
	var n := Node3D.new()
	var sp := SphereMesh.new(); sp.radius = 0.5; sp.height = 1.0; sp.radial_segments = 8; sp.rings = 5
	for k in 9:
		var a := TAU * k / 9.0 + 0.2
		var s := 0.15 + 0.04 * sin(k * 2.3)
		n.add_child(_mesh(sp, "stone", Vector3(cos(a) * 0.5, 0.06, sin(a) * 0.5), Vector3(0, a, 0.2 * sin(k)), Vector3(s * 1.4, s * 0.9, s * 1.1)))
	var ash := CylinderMesh.new(); ash.top_radius = 0.42; ash.bottom_radius = 0.42; ash.height = 0.03
	n.add_child(_mesh(ash, "ash", Vector3(0, 0.015, 0)))
	var lg := CylinderMesh.new(); lg.top_radius = 0.05; lg.bottom_radius = 0.06; lg.height = 0.75; lg.radial_segments = 8
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		var log := _mesh(lg, "bark", Vector3(cos(a) * 0.17, 0.27, sin(a) * 0.17))
		log.rotation = Vector3(0, -a, 0); log.rotate_object_local(Vector3(0, 0, 1), 0.62)
		n.add_child(log)
	var em := SphereMesh.new(); em.radius = 0.18; em.height = 0.12
	n.add_child(_mesh(em, "ember", Vector3(0, 0.05, 0)))
	if not with_fire: return n
	var fl := CPUParticles3D.new(); fl.name = "Flammen"
	fl.amount = 22; fl.lifetime = 0.75; fl.local_coords = false
	var q := QuadMesh.new(); q.size = Vector2(0.32, 0.42); q.material = _mat("flame"); fl.mesh = q
	fl.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; fl.emission_sphere_radius = 0.12
	fl.direction = Vector3.UP; fl.spread = 12; fl.gravity = Vector3(0, 1.2, 0); fl.initial_velocity_min = 0.3; fl.initial_velocity_max = 0.7
	fl.scale_amount_min = 0.7; fl.scale_amount_max = 1.2
	var sc := Curve.new(); sc.add_point(Vector2(0, 0.6)); sc.add_point(Vector2(0.3, 1.0)); sc.add_point(Vector2(1, 0.1)); fl.scale_amount_curve = sc
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.85, 0.4, 0.9)); gr.set_color(1, Color(0.8, 0.12, 0.02, 0.0))
	gr.add_point(0.4, Color(1.0, 0.45, 0.08, 0.75))
	fl.color_ramp = gr; fl.position = Vector3(0, 0.12, 0); n.add_child(fl)
	var sm := CPUParticles3D.new(); sm.name = "Rauch"
	sm.amount = 10; sm.lifetime = 3.0; sm.local_coords = false
	var q2 := QuadMesh.new(); q2.size = Vector2(0.5, 0.5); q2.material = _mat("smoke"); sm.mesh = q2
	sm.direction = Vector3.UP; sm.spread = 8; sm.gravity = Vector3(0.15, 0.35, 0); sm.initial_velocity_min = 0.4; sm.initial_velocity_max = 0.6
	sm.scale_amount_min = 0.8; sm.scale_amount_max = 1.6
	var sc2 := Curve.new(); sc2.add_point(Vector2(0, 0.5)); sc2.add_point(Vector2(1, 2.4)); sm.scale_amount_curve = sc2
	var g2 := Gradient.new(); g2.set_color(0, Color(0.35, 0.33, 0.32, 0.35)); g2.set_color(1, Color(0.6, 0.6, 0.62, 0.0)); sm.color_ramp = g2
	sm.position = Vector3(0, 0.7, 0); n.add_child(sm)
	var l := OmniLight3D.new(); l.name = "Licht"; l.light_color = Color(1.0, 0.6, 0.28); l.light_energy = 2.2; l.omni_range = 7.0
	l.shadow_enabled = false; l.position = Vector3(0, 0.6, 0); n.add_child(l)
	return n

## Schmelzofen: gemauerter Kuppelofen mit glühender Öffnung und kurzem Schlot
static func furnace() -> Node3D:
	if Models.vox: return _furnace_vox()
	var n := Node3D.new()
	var base := CylinderMesh.new(); base.top_radius = 0.72; base.bottom_radius = 0.8; base.height = 1.1; base.radial_segments = 14
	n.add_child(_mesh(base, "stone", Vector3(0, 0.55, 0)))
	var dome := SphereMesh.new(); dome.radius = 0.72; dome.height = 1.1; dome.radial_segments = 14; dome.rings = 7; dome.is_hemisphere = true
	n.add_child(_mesh(dome, "stone", Vector3(0, 1.1, 0), Vector3.ZERO, Vector3(1, 0.9, 1)))
	var ch := CylinderMesh.new(); ch.top_radius = 0.16; ch.bottom_radius = 0.2; ch.height = 0.6; ch.radial_segments = 8
	n.add_child(_mesh(ch, "stone", Vector3(0, 1.85, -0.1)))
	var mouth := BoxMesh.new(); mouth.size = Vector3(0.5, 0.42, 0.12)
	n.add_child(_mesh(mouth, "ember", Vector3(0, 0.42, 0.74)))
	var l := OmniLight3D.new(); l.name = "Licht"; l.light_color = Color(1, 0.5, 0.2); l.light_energy = 1.2; l.omni_range = 4.0; l.position = Vector3(0, 0.5, 1.0); n.add_child(l)
	return n

## Würfelstil: gemauerter Kuppelofen aus Bruchstein (Zellen 12,5 cm): Steine mit Fugen, gestufte Kuppel, Schlot mit Rußkante,
## Ofenmund mit Bogen und Glut, Ruß darum, Asche davor, Holzstapel an der Seite
static func _glutmat() -> StandardMaterial3D:
	var g := StandardMaterial3D.new(); g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; g.vertex_color_use_as_albedo = true; g.vertex_color_is_srgb = true; return g

static func _ofenteil(n: Node3D, v: Dictionary, glut: Dictionary, lp: Vector3) -> Node3D:
	n.set_meta("novox", true)
	var mi := MeshInstance3D.new(); mi.name = "Ofen"; mi.mesh = Vox.mesh_from(v, 0.125, Vox.mat()); n.add_child(mi)
	var gm := MeshInstance3D.new(); gm.name = "Glut"; gm.mesh = Vox.mesh_from(glut, 0.125, _glutmat()); gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(gm)
	var l := OmniLight3D.new(); l.name = "Licht"; l.light_color = Color(1, 0.5, 0.2); l.light_energy = 0.7; l.omni_range = 3.0; l.position = lp; n.add_child(l)
	return n

static func _backstein(x: int, y: int, z: int, grund: Color) -> Color:   # Backstein 4×2 Zellen im Verband, Fugen hell (Kalkmörtel), je Stein ein Ton
	var sx := floori(float(x + z + (y / 2 % 2) * 2) / 4.0)
	var h := absi((sx * 73856093) ^ ((y / 2) * 19349663) ^ (z * 83492791)) % 6
	var c := grund.darkened([0.0, 0.08, -0.05, 0.14, 0.04, -0.02][h])
	if y % 2 == 1 or (x + z + (y / 2 % 2) * 2) % 4 == 0: c = c.lerp(Color(0.5, 0.47, 0.43), 0.3)
	return c

## Ziegelofen: Bienenkorb-Kuppel aus Backstein (r 1 m), Schürloch mit Glut, Rauchloch oben; daneben Rohlinge zum Trocknen und gebrannte Ziegel
static func _ziegelofen_vox() -> Node3D:
	var v := {}; var glut := {}; var r := RandomNumberGenerator.new(); r.seed = 47
	var rot := Color(0.5, 0.29, 0.22)   # gebrannter Backstein, gedeckt
	for y in 18:
		var rad: float = 8.2 if y < 7 else sqrt(maxf(0.0, 67.0 - pow(y - 6.0, 2.0) * 0.62))
		for x in range(-9, 9):
			for z in range(-9, 9):
				var d := Vector2(x + 0.5, z + 0.5).length()
				if d > rad or (d < rad - 2.0 and y < 16): continue
				var c := _backstein(x, y, z, rot)
				if y >= 11: c = c.lerp(Color(0.18, 0.15, 0.14), 0.12 * (y - 10))   # oben verrußt
				if y == 17 and absi(x) <= 1 and absi(z) <= 1: continue   # Rauchloch
				v[Vector3i(x, y, z)] = c
	for x in range(-3, 3):   # Schürloch vorn (+Z), Bogen
		for y in range(1, 6):
			if y == 5 and (x == -3 or x == 2): continue
			for z in range(5, 10): v.erase(Vector3i(x, y, z))
			glut[Vector3i(x, y, 5)] = Color(0.55, 0.08, 0.02).lerp(Color(1.0, 0.5, 0.1), clampf(1.0 - (y - 1) / 4.0, 0.0, 1.0) * r.randf_range(0.6, 1.0))
		for z in [6, 7]: glut[Vector3i(x, 1, z)] = [Color(1.0, 0.78, 0.3), Color(1.0, 0.5, 0.1), Color(0.6, 0.12, 0.03), Color(0.25, 0.06, 0.03)][r.randi() % 4]
	for x in range(-4, 4):
		v[Vector3i(x, 6, 8)] = Color(0.66, 0.6, 0.52) if x % 2 == 0 else Color(0.58, 0.52, 0.46)   # Bogensteine
		for y in range(7, 11):
			var q := Vector3i(x, y, 7 if y < 9 else 6)
			if v.has(q) and r.randf() < 0.8 - (y - 7) * 0.18: v[q] = Color(0.16, 0.13, 0.12).lerp(v[q], 0.3)   # Ruß über dem Schürloch
		if r.randf() < 0.6: v[Vector3i(x + r.randi_range(-1, 1), 0, 10)] = Color(0.2, 0.19, 0.18).lerp(Color(0.34, 0.32, 0.3), r.randf())   # Asche
	for st in 2:   # Ziegelstapel: links gebrannt (rot), rechts Rohlinge (lehmgelb) mit Lücken zum Trocknen
		var x0 := -9 if st == 0 else 11; var gr := Color(0.62, 0.3, 0.2) if st == 0 else Color(0.7, 0.56, 0.38)
		for y in range(0, 8 if st == 0 else 6):
			for i in 3:
				for z in range(-5, 5):
					var lang := y % 2 == 0
					var xx := x0 - 6 + i * 2 if st == 0 else x0 + i * 2
					if st == 1 and z % 3 == 2: continue
					var c := gr.darkened(r.randf_range(-0.04, 0.12))
					if (lang and z % 4 == 0) or (not lang and i == 1 and z % 2 == 0): c = c.darkened(0.15)
					v[Vector3i(xx if st == 1 else xx - 6, y, z)] = c
					v[Vector3i((xx if st == 1 else xx - 6) + 1, y, z)] = c
	for z in range(-6, 6): v[Vector3i(-16, 0, z)] = Color(0.36, 0.25, 0.16); v[Vector3i(-15, 0, z)] = Color(0.36, 0.25, 0.16)   # Palette unter dem Stapel
	for i in 4:   # Brennholz an der Seite
		for x in range(-6, 1):
			for dy in 2:
				for dz in 2: v[Vector3i(x, (i / 2) * 2 + dy, -12 + (i % 2) * 3 + dz)] = Color(0.6, 0.46, 0.29) if (x == -6 or x == 0) else Color(0.35, 0.24, 0.15).darkened(0.08 if (x + dy) % 3 == 0 else 0.0)
	return _ofenteil(Node3D.new(), v, glut, Vector3(0, 0.3, 1.4))

## Hochofen: Schacht 3 m aus Bruchstein, unten breiter, Eisenreifen, oben Gichtglut; vorn Abstich mit glühender Rinne in ein Masselbett; Erz- und Kohlehaufen
static func _hochofen_vox() -> Node3D:
	var v := {}; var glut := {}; var r := RandomNumberGenerator.new(); r.seed = 48
	for y in 24:
		var rad: float = lerpf(7.6, 4.6, float(y) / 23.0)
		for x in range(-8, 8):
			for z in range(-8, 8):
				var d := Vector2(x + 0.5, z + 0.5).length()
				if d > rad or (d < rad - 1.8 and y < 22): continue
				var c: Color = _backstein(x, y, z, Color(0.38, 0.36, 0.34)) if y < 22 else Color(0.2, 0.18, 0.17)
				if y in [4, 11, 18] and d > rad - 1.0: c = Color(0.22, 0.22, 0.24)   # Eisenreifen
				c = c.lerp(Color(0.14, 0.12, 0.11), clampf(float(y - 12) / 12.0, 0.0, 0.65))
				if y >= 22 and d < rad - 1.6: glut[Vector3i(x, y, z)] = [Color(1.0, 0.7, 0.25), Color(1.0, 0.45, 0.1), Color(0.8, 0.2, 0.05)][r.randi() % 3]; continue   # Gicht glüht
				v[Vector3i(x, y, z)] = c
	for x in range(-2, 2):   # Abstich vorn
		for y in range(1, 4):
			for z in range(5, 9): v.erase(Vector3i(x, y, z))
			glut[Vector3i(x, y, 5)] = Color(1.0, 0.75, 0.3).lerp(Color(0.9, 0.3, 0.05), float(y - 1) / 2.0)
	for x in range(-3, 3):
		v[Vector3i(x, 4, 8)] = Color(0.24, 0.24, 0.26)   # Eisensturz
		for y in range(5, 8):
			var q := Vector3i(x, y, 7)
			if v.has(q) and r.randf() < 0.85 - (y - 5) * 0.25: v[q] = Color(0.14, 0.12, 0.11)
	for z in range(6, 17):   # Rinne aus Stein mit fließendem Eisen bis ins Masselbett
		for x in [-2, 1]: v[Vector3i(x, 0, z)] = Color(0.36, 0.35, 0.34)
		for x in [-1, 0]: glut[Vector3i(x, 0, z)] = Color(1.0, 0.62, 0.18).lerp(Color(0.85, 0.22, 0.05), float(z - 6) / 12.0)
	for x in range(-5, 5):
		for z in range(17, 22):
			if x in [-5, 4] or z in [17, 21]: v[Vector3i(x, 0, z)] = Color(0.36, 0.35, 0.34)
			elif (x + 5) % 3 == 0: v[Vector3i(x, 0, z)] = Color(0.3, 0.28, 0.27)
			else: glut[Vector3i(x, 0, z)] = Color(0.75, 0.16, 0.04).lerp(Color(0.35, 0.08, 0.03), r.randf())   # erkaltende Masseln
	for hp in [[-12, -6, Color(0.42, 0.26, 0.2)], [-12, 7, Color(0.13, 0.12, 0.12)]]:   # Erz (rostrot) und Holzkohle (schwarz)
		for x in range(-6, 7):
			for z in range(-6, 7):
				var hh := int(5.0 - Vector2(x, z).length() + r.randf_range(-0.6, 0.6))
				for y in maxi(hh, 0): v[Vector3i(hp[0] + x, y, hp[1] + z)] = (hp[2] as Color).darkened(r.randf_range(-0.08, 0.15))
	return _ofenteil(Node3D.new(), v, glut, Vector3(0, 0.4, 1.4))

static func _furnace_vox() -> Node3D:
	var n := Node3D.new(); n.set_meta("novox", true)
	var C := 0.125; var v := {}; var glut := {}
	var r := RandomNumberGenerator.new(); r.seed = 41
	var stein := func(x: int, y: int, z: int) -> Color:   # Stein 3×2 Zellen im Verband, Fugen dunkel, je Stein ein Ton
		var sx := floori(float(x + z + (y / 2 % 2) * 2) / 3.0)
		var h := absi((sx * 73856093) ^ ((y / 2) * 19349663) ^ (z * 83492791)) % 6
		var c: Color = [Color(0.45, 0.45, 0.46), Color(0.4, 0.4, 0.41), Color(0.5, 0.49, 0.47), Color(0.37, 0.37, 0.39), Color(0.48, 0.45, 0.41), Color(0.43, 0.43, 0.44)][h]   # kühles Grau (warmes Licht macht sonst Rosa daraus)
		if y % 2 == 1 and (x + z + (y / 2 % 2) * 2) % 3 == 0: c = c.darkened(0.25)   # Stoßfuge
		elif y % 2 == 0 and h % 2 == 0: c = c.darkened(0.08)
		return c
	for y in 14:   # Sockel rund (r 6,5), ab Reihe 8 Kuppel in Stufen
		var rad: float = 6.6 if y < 8 else [6.2, 5.6, 4.8, 3.8, 2.6, 1.4][y - 8]
		for x in range(-7, 7):
			for z in range(-7, 7):
				var d := Vector2(x + 0.5, z + 0.5).length()
				if d > rad: continue
				if d < rad - 2.2 and y < 13: continue   # hohl (spart Würfel)
				var c: Color = stein.call(x, y, z)
				if y >= 11: c = c.lerp(Color(0.3, 0.28, 0.27), 0.35 * (y - 10) / 3.0)   # oben verrußt
				v[Vector3i(x, y, z)] = c
	for y in range(12, 18):   # Schlot hinten
		for x in range(-2, 1):
			for z in range(-4, -1):
				var rand := x == -2 or x == 0 or z == -4 or z == -2
				if y == 17 and not rand: v[Vector3i(x, y, z)] = Color(0.08, 0.07, 0.07); continue
				v[Vector3i(x, y, z)] = (stein.call(x, y, z) as Color).darkened(0.12 + 0.12 * float(y - 12) / 5.0) if rand else Color(0.1, 0.09, 0.08)
	for x in range(-3, 3):   # Ofenmund vorn: Bogen 6 breit, 5 hoch, 3 tief; Glut hinten und unten
		for y in range(1, 6):
			if y == 5 and (x == -3 or x == 2): continue   # Bogenecken bleiben Stein
			for z in range(4, 7): v.erase(Vector3i(x, y, z))
			glut[Vector3i(x, y, 3)] = Color(0.55, 0.08, 0.02).lerp(Color(1.0, 0.42, 0.08), clampf(1.0 - (y - 1) / 4.0, 0.0, 1.0) * r.randf_range(0.6, 1.0))   # Rückwand: unten hell, oben dunkelrot
		for z in [4, 5]: glut[Vector3i(x, 1, z)] = [Color(1.0, 0.78, 0.3), Color(1.0, 0.5, 0.1), Color(0.6, 0.12, 0.03), Color(0.25, 0.06, 0.03)][r.randi() % 4]   # Glutbett: helle und erloschene Kohlen
	for x in range(-4, 4):   # Bogensteine hell, Ruß über dem Mund
		v[Vector3i(x, 6, 6)] = Color(0.55, 0.53, 0.5) if x % 2 == 0 else Color(0.49, 0.48, 0.46)
		for y in range(7, 10):
			if v.has(Vector3i(x, y, 6)) and r.randf() < 0.75 - (y - 7) * 0.2: v[Vector3i(x, y, 6)] = Color(0.2, 0.18, 0.17).lerp(v[Vector3i(x, y, 6)], 0.35)
	for x in range(-4, 4):   # Schwelle und Asche davor
		v[Vector3i(x, 0, 7)] = Color(0.34, 0.33, 0.33)
		if r.randf() < 0.6: v[Vector3i(x + r.randi_range(-1, 1), 0, 8)] = Color(0.16, 0.15, 0.15).lerp(Color(0.3, 0.29, 0.28), r.randf())
	for i in 3:   # Holzstapel rechts: drei Scheite längs, Stirnseite hell mit Jahresring
		var oy: int = 0 if i < 2 else 2; var oz: float = -2.0 + i * 3 if i < 2 else -0.5
		for x in range(7, 14):
			for dy in 2:
				for dz in 2:
					var q := Vector3i(x, oy + dy, int(oz) + dz)
					v[q] = Color(0.62, 0.48, 0.3) if (x == 7 or x == 13) else Color(0.36, 0.25, 0.16).darkened(0.08 if (x + dy) % 3 == 0 else 0.0)
	var mi := MeshInstance3D.new(); mi.name = "Ofen"; mi.mesh = Vox.mesh_from(v, C, Vox.mat()); n.add_child(mi)
	var gmat := StandardMaterial3D.new(); gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gmat.vertex_color_use_as_albedo = true; gmat.vertex_color_is_srgb = true   # Glut leuchtet in ihren eigenen Farben
	var gm := MeshInstance3D.new(); gm.name = "Glut"; gm.mesh = Vox.mesh_from(glut, C, gmat); gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(gm)
	var l := OmniLight3D.new(); l.name = "Licht"; l.light_color = Color(1, 0.5, 0.2); l.light_energy = 0.7; l.omni_range = 3.0; l.position = Vector3(0, 0.3, 1.3); n.add_child(l)   # schwächer: tagsüber färbte es die Steine rosa
	return n

## Werkbank (vorläufig): Bretter-Tischplatte, Beine, Schraubstock-Klotz
static func workbench() -> Node3D:
	var n := Node3D.new()
	var top := BoxMesh.new(); top.size = Vector3(1.7, 0.1, 0.85)
	n.add_child(_mesh(top, "plank", Vector3(0, 0.88, 0)))
	var leg := BoxMesh.new(); leg.size = Vector3(0.1, 0.84, 0.1)
	for x in [-0.75, 0.75]:
		for z in [-0.34, 0.34]:
			n.add_child(_mesh(leg, "plank", Vector3(x, 0.42, z)))
	var shelf := BoxMesh.new(); shelf.size = Vector3(1.5, 0.05, 0.7)
	n.add_child(_mesh(shelf, "plank", Vector3(0, 0.22, 0)))
	var blk := BoxMesh.new(); blk.size = Vector3(0.25, 0.18, 0.2)
	n.add_child(_mesh(blk, "woodcut", Vector3(0.55, 1.02, 0.15)))
	return n

const PR := "res://assets/props/"
const FU := "res://assets/furniture/"

## Modell laden und auf die Grundfläche w×d (Meter) einpassen, Ursprung unten mittig
static func fit(path: String, w: float, d: float, keep_h := true) -> Node3D:
	var mn := path.get_file().get_basename()
	if Moebel.hat(mn):   # Würfelstil: von Hand gebaute Fassung in echter Größe
		var mk := Moebel.knoten(mn, path.begins_with(FU))
		if w < 0.3: mk.scale = Vector3.ONE * (w / 0.42)   # Eimer in der Hand
		return mk
	var s: Node3D = (load(path) as PackedScene).instantiate()
	var n := Node3D.new(); n.add_child(s)
	var bb := AABB(); var first := true
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var t := _rel(m, s)
		var b: AABB = t * m.get_aabb()
		bb = b if first else bb.merge(b); first = false
	if first: return n
	var sc := minf(w / maxf(bb.size.x, 0.01), d / maxf(bb.size.z, 0.01))
	if absf(bb.size.z - w) < absf(bb.size.x - w) * 0.5 and w != d: sc = minf(w / maxf(bb.size.z, 0.01), d / maxf(bb.size.x, 0.01))
	s.scale = Vector3.ONE * sc
	s.position = Vector3(-(bb.position.x + bb.size.x * 0.5) * sc, -bb.position.y * sc, -(bb.position.z + bb.size.z * 0.5) * sc)
	return n

static func _rel(n: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c: Node = n
	while c and c != root:
		if c is Node3D: t = (c as Node3D).transform * t
		c = c.get_parent()
	return t

static func chest() -> Node3D: return fit(PR + "Chest_Wood.gltf", 1.1, 0.75)

static func workbench_kit() -> Node3D: return fit(PR + "Workbench.gltf", 1.8, 1.0)

static func bed() -> Node3D: return fit(FU + "Bed.glb", 1.1, 2.1)
## Schlafrolle: weiche Unterlage mit runden Kanten, Wolldecke halb zurückgeschlagen, zusammengerolltes Kopfkissen
static func bedroll() -> Node3D:
	var n := Node3D.new()
	var tx := _canvas()
	var mk := func(col: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.98; m.albedo_texture = tx[0]; m.normal_enabled = true; m.normal_texture = tx[1]; m.normal_scale = 0.5
		return m
	var pad := MeshInstance3D.new(); var pc := CapsuleMesh.new(); pc.radius = 0.38; pc.height = 1.95; pc.radial_segments = 12; pc.rings = 4
	pad.mesh = pc; pad.material_override = mk.call(Color(0.6, 0.53, 0.42)); pad.rotation.x = PI / 2; pad.scale = Vector3(1.0, 1.0, 0.13); pad.position = Vector3(0, 0.05, 0); n.add_child(pad)
	var bl := MeshInstance3D.new(); var bc := BoxMesh.new(); bc.size = Vector3(0.74, 0.06, 1.15)   # Decke liegt flach, Ecken leicht über den Rand
	bl.mesh = bc; bl.material_override = mk.call(Color(0.42, 0.2, 0.14)); bl.position = Vector3(0, 0.1, 0.3); bl.rotation.y = 0.04; n.add_child(bl)
	var fold := MeshInstance3D.new(); var fc := CylinderMesh.new(); fc.top_radius = 0.07; fc.bottom_radius = 0.07; fc.height = 0.78; fc.radial_segments = 8
	fold.mesh = fc; fold.material_override = bl.material_override; fold.rotation.z = PI / 2; fold.position = Vector3(0, 0.12, -0.26); n.add_child(fold)   # umgeschlagene Kante
	var pil := MeshInstance3D.new(); var pi := CylinderMesh.new(); pi.top_radius = 0.11; pi.bottom_radius = 0.11; pi.height = 0.58; pi.radial_segments = 10
	pil.mesh = pi; pil.material_override = mk.call(Color(0.74, 0.7, 0.62)); pil.rotation.z = PI / 2; pil.position = Vector3(0, 0.13, -0.78); n.add_child(pil)
	return n

## Platzhalter für Bauteile ohne eigenes Modell: Holzkasten in Größe w×h×d
static func box(w: float, h: float, d: float) -> Node3D:
	var n := Node3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(w, maxf(h, 0.1), d)
	n.add_child(_mesh(bm, "plank", Vector3(0, maxf(h, 0.1) * 0.5, 0)))
	return n

const House := preload("res://scripts/house.gd")

static func _cyl(r: float, h: float, mat: String, pos: Vector3, rot := Vector3.ZERO, seg := 8, top := -1.0) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.top_radius = r if top < 0 else top; c.bottom_radius = r; c.height = h; c.radial_segments = seg
	return _mesh(c, mat, pos, rot)

static func _box(sz: Vector3, mat: String, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new(); b.size = sz
	return _mesh(b, mat, pos, rot)

## Palisade: 4 m Reihe angespitzter Stämme
static func palisade() -> Node3D:
	var n := Node3D.new()
	for i in 10:
		var x := -1.8 + i * 0.4
		var hh := 2.4 + 0.12 * sin(i * 2.7)
		n.add_child(_cyl(0.19, hh, "bark", Vector3(x, hh * 0.5, 0), Vector3(0, 0, 0.02 * sin(i * 5.1))))
		n.add_child(_cyl(0.19, 0.35, "woodcut", Vector3(x, hh + 0.17, 0), Vector3.ZERO, 8, 0.0))
	n.add_child(_box(Vector3(4.0, 0.14, 0.12), "plank", Vector3(0, 1.7, -0.22)))
	n.add_child(_box(Vector3(4.0, 0.14, 0.12), "plank", Vector3(0, 0.6, -0.22)))
	return n

## Palisadentor: zwei Flügel (Name „Tor“), öffnen per E
static func palisade_gate() -> Node3D:
	var n := Node3D.new()
	for x in [-1.9, 1.9]:
		n.add_child(_cyl(0.24, 3.0, "bark", Vector3(x, 1.5, 0)))
	n.add_child(_box(Vector3(4.2, 0.2, 0.2), "plank", Vector3(0, 2.9, 0)))
	var gate := Node3D.new(); gate.name = "Tor"; n.add_child(gate)
	for side in [-1, 1]:
		var leaf := Node3D.new(); leaf.name = "L" if side < 0 else "R"; leaf.position = Vector3(1.75 * side, 0, 0); gate.add_child(leaf)
		for i in 4:
			leaf.add_child(_cyl(0.15, 2.9, "bark", Vector3(-side * (0.22 + i * 0.4), 0.95, 0)))   # bis 0,5 m in den Boden: offen am Hang schwebt nichts
		leaf.add_child(_box(Vector3(1.6, 0.12, 0.08), "plank", Vector3(-side * 0.82, 1.7, -0.17)))
		leaf.add_child(_box(Vector3(1.6, 0.12, 0.08), "plank", Vector3(-side * 0.82, 0.7, -0.17)))
	return n

## Eisernes Fallgatter vor dem Zauntor (Aufrüstung mit dem Hammer)
static func portcullis() -> Node3D:
	var n := Node3D.new(); n.name = "Fallgatter"
	for i in 9: n.add_child(_box(Vector3(0.1, 2.7, 0.1), "iron", Vector3(-1.6 + i * 0.4, 1.4, 0.32)))
	for j in 5: n.add_child(_box(Vector3(3.6, 0.1, 0.1), "iron", Vector3(0, 0.4 + j * 0.55, 0.32)))
	for i in 9: n.add_child(_box(Vector3(0.14, 0.22, 0.14), "iron", Vector3(-1.6 + i * 0.4, 0.05, 0.32)))   # Spitzen unten
	return n

## Pechnase: Erker auf zwei Pfosten über dem Tor, Bodenöffnungen zum Werfen (Steine, heißes Wasser, Sand)
static func machicolation() -> Node3D:
	var n := Node3D.new()
	for x in [-1.0, 1.0]: n.add_child(_cyl(0.18, 3.4, "bark", Vector3(x, 1.7, 0.6)))
	n.add_child(_box(Vector3(2.6, 0.18, 1.6), "plank", Vector3(0, 3.4, 0.2)))
	n.add_child(_box(Vector3(2.6, 0.9, 0.16), "plank", Vector3(0, 3.95, 0.95)))
	for x in [-1.2, 1.2]: n.add_child(_box(Vector3(0.16, 0.9, 1.6), "plank", Vector3(x, 3.95, 0.2)))
	n.add_child(_box(Vector3(2.8, 0.14, 1.9), "dark", Vector3(0, 4.45, 0.2), Vector3(0.12, 0, 0)))
	for x in [-0.6, 0.0, 0.6]: n.add_child(_box(Vector3(0.36, 0.05, 0.3), "dark", Vector3(x, 3.32, 0.75)))   # Wurflöcher
	n.add_child(_cyl(0.28, 0.4, "iron", Vector3(0.7, 3.7, 0.1)))   # Kessel
	return n

## Graben: nur Randpfähle als Markierung – die Grube selbst gräbt build.gd ins Gelände
static func moat() -> Node3D:
	var n := Node3D.new()
	for x in [-1.8, -0.6, 0.6, 1.8]:
		for z in [-1.35, 1.35]: n.add_child(_cyl(0.07, 0.6, "bark", Vector3(x, 0.2, z), Vector3(0.25 * sign(z), 0, 0)))
	return n

## Feld 4×4: Ackerboden mit Furchen; Pflanzen kommen per field_crops()
static func field() -> Node3D:
	var n := Node3D.new()
	if Models.vox:   # Würfelstil: Acker liegt als Würfel-Erde auf den Blöcken, auch ohne Saat (vorher nur mit Pflanzen → flache Platte schwebte am Hang)
		n.tree_entered.connect(func(): (func(): if is_instance_valid(n) and n.is_inside_tree() and n.get_tree().current_scene and n.get_tree().current_scene.has_method("vq"): _field_drape(n, n.get_tree().current_scene)).call_deferred(), CONNECT_ONE_SHOT)
	var soil := StandardMaterial3D.new(); soil.albedo_color = Color(0.3, 0.2, 0.13); soil.roughness = 1.0
	var b := BoxMesh.new(); b.size = Vector3(4.0, 0.3, 4.0); b.material = soil
	var mi := MeshInstance3D.new(); mi.mesh = b; mi.position.y = -0.1; n.add_child(mi)
	var dk := StandardMaterial3D.new(); dk.albedo_color = Color(0.22, 0.14, 0.09)
	for i in 5:
		var r := BoxMesh.new(); r.size = Vector3(3.8, 0.08, 0.32); r.material = dk
		var m := MeshInstance3D.new(); m.mesh = r; m.position = Vector3(0, 0.07, -1.6 + i * 0.8); n.add_child(m)
	for z in [-2.05, 2.05]: n.add_child(_box(Vector3(4.2, 0.18, 0.14), "bark", Vector3(0, 0.05, z)))
	for x in [-2.05, 2.05]: n.add_child(_box(Vector3(0.14, 0.18, 4.2), "bark", Vector3(x, 0.05, 0)))
	var cr := Node3D.new(); cr.name = "Pflanzen"; n.add_child(cr)
	return n

const CROP_M := {"wheat": "Wheat", "carrot": "Carrot", "potato": "Beet", "pumpkin": "Pumpkin"}
## Pflanzen auf einem Feld zeigen (Stufe 1–4, 0 = leer)
static var _crop_parts := {}   # Pfad → [[Mesh, lokale Transform, Schatten]] (einmal aus der glb gelesen)

## Feldpflanzen als MultiMesh: 25 Pflanzen eines Feldes = 1 Zeichenaufruf je Material (vorher 25–50 je Feld)
static func field_crops(node: Node3D, crop: String, stage: int) -> void:
	var cr: Node3D = node.get_node("Pflanzen")
	for c in cr.get_children(): c.queue_free()
	if crop == "" or stage <= 0: return
	var path := "res://assets/crops/%s_%d.glb" % [CROP_M.get(crop, "Wheat"), clampi(stage, 1, 4)]
	if not _crop_parts.has(path):
		var inst: Node3D = (load(path) as PackedScene).instantiate()
		var parts := []
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null: continue
			var xf := Transform3D.IDENTITY; var nd: Node = mi
			while nd != inst and nd is Node3D: xf = (nd as Node3D).transform * xf; nd = nd.get_parent()
			parts.append([mi.mesh, xf, mi.cast_shadow])
		inst.free()
		_crop_parts[path] = parts
	var fs := node.scale   # größere/kleinere Felder: mehr Reihen statt größerer Pflanzen
	var cols := maxi(2, roundi(3.2 * fs.x / (1.6 if crop == "pumpkin" else 0.8)) + 1)
	var rows := maxi(2, roundi(3.2 * fs.z / 0.8) + 1)
	var sc := 0.32 if crop != "pumpkin" else 0.45
	var xfs: Array[Transform3D] = []
	for ix in cols:
		for iz in rows:
			xfs.append(Transform3D(Basis(Vector3.UP, fmod(ix * 1.7 + iz * 2.3, TAU)).scaled(Vector3(sc / fs.x, sc / fs.y, sc / fs.z)),
				Vector3(-1.6 + ix * 3.2 / (cols - 1), 0.1, -1.6 + iz * 3.2 / (rows - 1))))
	if Models.vox and not node.is_inside_tree():   # erst im Baum kennen wir die Blöcke darunter
		node.tree_entered.connect(func(): field_crops(node, crop, stage), CONNECT_ONE_SHOT); return
	var w: Node = node.get_tree().root.get_node_or_null("Main") if node.is_inside_tree() else null
	if Models.vox and w != null:   # Würfelstil: eigene Würfelpflanzen dicht in den Furchenreihen
		_field_drape(node, w)
		_crops_vox(node, cr, crop, clampi(stage, 1, 4)); return
	if Models.vox and w != null:
		_field_drape(node, w)
		var gi := node.global_transform.affine_inverse()
		for i in xfs.size():
			var wp: Vector3 = node.global_transform * xfs[i].origin
			var top: float = node.get_meta("acker_y") if node.has_meta("acker_y") else w.ground_span(wp.x - 0.2, wp.z - 0.2, wp.x + 0.2, wp.z + 0.2).x + 0.1   # Ackerfläche, leicht im Boden
			xfs[i].origin.y = (gi * Vector3(wp.x, top, wp.z)).y
	for part in _crop_parts[path]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[0]; mm.instance_count = xfs.size()
		if Models.vox:   # Feldpflanzen als Würfel
			var vm: Mesh = load("res://scripts/vox_mesh.gd").mesh_for(part[0], sc * (part[1] as Transform3D).basis.get_scale().x)
			if vm: mm.mesh = vm
		for i in xfs.size(): mm.set_instance_transform(i, xfs[i] * part[1])
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.cast_shadow = part[2]
		cr.add_child(mmi)

## Würfelstil: Ackerboden als 0,125-m-Würfel auf jedem Geländeblock des Feldes (Furchen, Holzrand), statt flacher Kiste
static func _field_drape(node: Node3D, w: Node) -> void:
	if node.has_meta("drape"): return
	node.set_meta("drape", true)
	for c in node.get_children():
		if String(c.name) != "Pflanzen": c.visible = false; c.queue_free()   # gleich unsichtbar: merge.gd läuft noch im selben Bild und würde die alte Kiste mit einbacken
	var gt := node.global_transform; var gi := gt.affine_inverse()
	var hx := 2.0 * gt.basis.get_scale().x; var hz := 2.0 * gt.basis.get_scale().z
	var cen := gt.origin; var rr := maxf(hx, hz) * 1.5
	var v := {}
	var cells := []; var ty0 := -100000
	for ix in range(floori((cen.x - rr) / 0.5), ceili((cen.x + rr) / 0.5)):
		for iz in range(floori((cen.z - rr) / 0.5), ceili((cen.z + rr) / 0.5)):
			var ty := int(round(w.vq(ix, iz) / 0.125))
			var tief := [w.vq(ix - 1, iz) < w.vq(ix, iz) - 0.1, w.vq(ix + 1, iz) < w.vq(ix, iz) - 0.1, w.vq(ix, iz - 1) < w.vq(ix, iz) - 0.1, w.vq(ix, iz + 1) < w.vq(ix, iz) - 0.1]
			for sx in 4:
				for sz in 4:
					var wp := Vector3((ix * 4 + sx + 0.5) * 0.125, 0, (iz * 4 + sz + 0.5) * 0.125)
					var l := gi * Vector3(wp.x, gt.origin.y, wp.z)
					if absf(l.x) > 2.05 or absf(l.z) > 2.05: continue
					# an einer Stufenkante nach unten die äußerste Reihe frei lassen (Grasrand der Stufe; sonst flimmern Erde und Stufenseite übereinander)
					if (sx == 0 and tief[0]) or (sx == 3 and tief[1]) or (sz == 0 and tief[2]) or (sz == 3 and tief[3]): continue
					ty0 = maxi(ty0, ty)
					cells.append([ix * 4 + sx, iz * 4 + sz, ty, l, (ix * 7 + iz * 3 + sx + sz) % 3])
	# 02.01. (Besitzer): Acker liegt wirklich im Boden – kein Hochbeet, kein Rand. Jede Zelle folgt der Geländehöhe ihres Blocks,
	# die Erdschicht wird so weit abgesenkt, dass sie 2 cm über dem Gras liegt; nur die Wälle stehen eine Zelle (12,5 cm) heraus.
	# Furchen laufen gerade im Würfelraster (längs der Weltachse, die der Feldlänge am nächsten ist): Wall 2 Zellen, Furche 2 Zellen.
	var ax := gt.basis.x.normalized(); var quer_z := absf(ax.x) >= absf(ax.z)   # Wälle laufen in x → Abstand quer in z
	var r2 := RandomNumberGenerator.new(); r2.seed = int(cen.x * 13.0 + cen.z * 7.0)
	var spots := []; var schnee := Biome.bei(cen) == Biome.SCHNEE
	const SENK := 0.105   # Absenkung der Erdschicht
	for e in cells:
		var l: Vector3 = e[3]
		var rand := absf(l.x) > 1.8 or absf(l.z) > 1.8
		if rand and (absf(l.x) > 1.92 or absf(l.z) > 1.92) and r2.randf() < 0.3: continue   # nur die äußerste Reihe leicht ausgefranst (mehr wirkte krümelig)
		var q: int = posmod(e[1] if quer_z else e[0], 4)   # Lage quer zu den Wällen
		var wall := (q == 1 or q == 2) and not rand
		var c := Color(0.33, 0.25, 0.17) if wall else Color(0.21, 0.155, 0.11)   # Wall trocken, Furche feucht-dunkel (braun, nicht rot)
		if rand: c = Color(0.27, 0.2, 0.14)   # Randstreifen festgetreten
		if schnee: c = c.lerp(Color(0.74, 0.77, 0.82), 0.35 if wall else 0.15)
		v[Vector3i(e[0], e[2], e[1])] = c.darkened(0.05 * float(e[4]))
		if wall:
			v[Vector3i(e[0], e[2] + 1, e[1])] = c.lightened(0.03 * float(e[4])).darkened(0.04 if r2.randf() < 0.2 else 0.0)
			if q == 1 and posmod(e[0] if quer_z else e[1], 2) == 0 and absf(l.x) < 1.7 and absf(l.z) < 1.7:   # Pflanzstelle: Wallmitte, alle 25 cm
				spots.append(Vector3((e[0] + (0.5 if quer_z else 1.0)) * 0.125, (e[2] + 2) * 0.125 - SENK, (e[1] + (1.0 if quer_z else 0.5)) * 0.125))
	node.set_meta("acker_y", ty0 * 0.125 + 0.02)   # Pflanzen stehen auf dieser Fläche (nur noch für die alte Pflanzen-Art)
	node.set_meta("acker_spots", spots)
	var mi := MeshInstance3D.new(); mi.name = "Acker"; mi.mesh = Vox.mesh_from(v, 0.125, Vox.mat()); mi.top_level = true; mi.set_meta("vox", true)
	node.add_child(mi); mi.global_transform = Transform3D(Basis(), Vector3(0, -SENK, 0))

## Würfel-Feldpflanzen (Zellen 6,25 cm): je Art und Stufe 3 Varianten, als MultiMesh auf die Pflanzstellen der Wälle
static var _cropvox := {}
static func _crops_vox(node: Node3D, cr: Node3D, crop: String, stage: int) -> void:
	var spots: Array = node.get_meta("acker_spots", [])
	if spots.is_empty(): return
	var step := 3 if crop == "pumpkin" else (1 if crop == "wheat" else 2)   # Kürbis braucht Platz, Weizen steht dicht
	var gi := node.global_transform.affine_inverse()
	var per := [[], [], []]
	for i in spots.size():
		if i % step != 0: continue
		var sp: Vector3 = spots[i]
		var h := absi(int(sp.x * 97.0) * 31 + int(sp.z * 89.0) * 17)
		per[h % 3].append(Transform3D(gi.basis.orthonormalized() * Basis(Vector3.UP, float(h % 4) * PI * 0.5), gi * sp))
	for vi in 3:
		if per[vi].is_empty(): continue
		var key := "%s_%d_%d" % [crop, stage, vi]
		if not _cropvox.has(key): _cropvox[key] = Vox.mesh_from(_crop_vox(crop, stage, vi), 0.0625, Vox.mat(1.0, 0.0, 1.0, 0.03))
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _cropvox[key]; mm.instance_count = per[vi].size()
		var sk := node.global_transform.basis.get_scale()   # Feld kann skaliert sein: Pflanzen nicht mitstrecken
		for i in per[vi].size():
			var t: Transform3D = per[vi][i]; t.basis = t.basis.scaled(Vector3(1.0 / sk.x, 1.0 / sk.y, 1.0 / sk.z))
			mm.set_instance_transform(i, t)
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if crop in ["wheat", "pumpkin"] and stage >= 3 and not OS.has_feature("mobile") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cr.add_child(mmi)

static func _crop_vox(crop: String, stage: int, vi: int) -> Dictionary:
	var v := {}; var r := RandomNumberGenerator.new(); r.seed = hash(crop) + stage * 101 + vi * 7
	var gr: Color = [Color(0.29, 0.45, 0.18), Color(0.25, 0.41, 0.16), Color(0.33, 0.47, 0.19)][vi]   # gedecktes Grün (erdig, nicht knallig)
	match crop:
		"wheat":   # Halme in einem Büschel; ab Stufe 3 Ähren, Stufe 4 golden und leicht geneigt
			var hh: int = [0, 3, 7, 10, 12][stage]
			for k in 5 + vi:
				var bx := r.randi_range(-2, 1); var bz := r.randi_range(-2, 1); var lean := r.randi_range(-1, 1) if stage >= 3 else 0
				var h2 := hh + r.randi_range(-2, 2)
				for y in h2:   # Halm: unten grün, nach oben (reif) golden
					var t := float(y) / float(maxi(h2, 1))
					var col: Color = gr.darkened(0.1 * (1.0 - t)) if stage <= 2 else (gr.lerp(Color(0.72, 0.64, 0.3), t * (0.5 if stage == 3 else 1.0)) if stage == 3 else Color(0.62, 0.52, 0.24).lerp(Color(0.8, 0.66, 0.3), t))
					var ox := bx + (lean if y > h2 * 0.65 else 0)
					v[Vector3i(ox, y, bz)] = col
					if y == int(h2 * 0.35) and stage <= 3: v[Vector3i(ox + (1 if k % 2 == 0 else -1), y, bz)] = gr   # Blatt
				if stage >= 3:   # Ähre: 4 Zellen, 2 breit, mit Körnern (hell/dunkel)
					var ox2 := bx + lean
					var ec := Color(0.62, 0.6, 0.28) if stage == 3 else Color(0.85, 0.68, 0.28)
					for y in range(h2, h2 + 4):
						v[Vector3i(ox2, y, bz)] = ec.lightened(0.1 if y % 2 == 0 else 0.0); v[Vector3i(ox2, y, bz + 1)] = ec.darkened(0.12 if y % 2 == 0 else 0.02)
				if stage <= 2 and y_leaf_ok(k): v[Vector3i(bx + 1, int(h2 * 0.5), bz)] = gr.lightened(0.05)   # Blatt
		"carrot", "potato":   # gefiederte Blattbüschel; Karotte zeigt ab Stufe 4 den orangen Kopf, Rübe einen roten
			var hh: int = [0, 2, 4, 6, 7][stage]
			for k in 6 + vi * 2:
				var a := r.randf() * TAU; var rr := r.randf_range(0.0, 1.6) * (0.6 + stage * 0.15)
				var x := int(round(cos(a) * rr)); var z := int(round(sin(a) * rr))
				var h2 := hh + r.randi_range(-1, 1)
				var dx := signi(x) if x != 0 else (1 if k % 2 == 0 else -1); var dz := signi(z)
				for y in h2:   # Stiel, oben gefiedert nach außen
					var o := Vector3i(x + (dx if y > h2 / 2 else 0), y, z + (dz if y > h2 * 0.75 else 0))
					v[o] = gr.lerp(Color(0.22, 0.4, 0.14), r.randf() * 0.5)
					if y >= h2 / 2 and y % 2 == 1: v[o + Vector3i(dz, 0, dx)] = gr.lightened(0.06); v[o - Vector3i(dz, 0, dx)] = gr.darkened(0.06)   # Fiederblättchen
				v[Vector3i(x + dx, h2, z + dz)] = gr.lightened(0.1)
			if stage >= 3:
				var kc := Color(0.92, 0.5, 0.15) if crop == "carrot" else Color(0.62, 0.18, 0.28)
				for q in [Vector3i(0, -1, 0), Vector3i(-1, -1, 0), Vector3i(0, -1, -1), Vector3i(-1, -1, -1)]: v[q] = kc
				if stage == 4:   # Kopf schaut aus der Erde, neben dem Laub
					for q in [Vector3i(1, 0, 1), Vector3i(2, 0, 1), Vector3i(1, 0, 2), Vector3i(2, 0, 2), Vector3i(1, 1, 1), Vector3i(2, 1, 2)]: v[q] = kc.lightened(0.05 if q.y == 1 else 0.0)
		"pumpkin":   # Ranken mit großen Blättern, ab Stufe 3 Kürbis (grün → orange)
			var n := 2 + stage
			for k in n:
				var a := float(k) / n * TAU + r.randf() * 0.5; var d := 2 + stage
				for t in d:
					var p := Vector3i(int(round(cos(a) * t)), 0, int(round(sin(a) * t)))
					v[p] = Color(0.28, 0.45, 0.18)
				var lp := Vector3i(int(round(cos(a) * d)), 0, int(round(sin(a) * d)))
				for dx in range(-1, 2):   # Blatt 3×3, leicht gewölbt
					for dz in range(-1, 2): v[lp + Vector3i(dx, 1 if dx == 0 and dz == 0 else 0, dz) + Vector3i(0, 1, 0)] = gr.darkened(0.08 * absi(dx + dz))
			if stage >= 3:
				var pc := Color(0.45, 0.58, 0.2) if stage == 3 else Color(0.9, 0.5, 0.12)
				var rad := 1.6 if stage == 3 else 2.6
				for x in range(-3, 4):
					for y in range(0, 5):
						for z in range(-3, 4):
							if Vector3(x, (y - rad * 0.8) * 1.25, z).length() < rad: v[Vector3i(x, y, z)] = pc.darkened(0.12 if (x + 3) % 2 == 0 else 0.0)   # Rippen
				v[Vector3i(0, int(rad * 1.6) + 1, 0)] = Color(0.35, 0.3, 0.15); v[Vector3i(0, int(rad * 1.6) + 2, 0)] = Color(0.35, 0.3, 0.15)   # Stiel
	return v

static func y_leaf_ok(k: int) -> bool: return k % 2 == 0

## Brunnen: Steinring, Dach auf zwei Pfosten, Kurbel, Eimer
static func well() -> Node3D:
	var n := Node3D.new()
	if Models.vox: return _well_vox(n)
	n.add_child(_cyl(0.85, 0.85, "masonry", Vector3(0, 0.42, 0), Vector3.ZERO, 14))
	var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.1, 0.2, 0.3); wm.metallic = 0.3; wm.roughness = 0.1
	var water := CylinderMesh.new(); water.top_radius = 0.62; water.bottom_radius = 0.62; water.height = 0.02; water.material = wm
	var wi := MeshInstance3D.new(); wi.mesh = water; wi.position.y = 0.7; n.add_child(wi)
	for x in [-0.75, 0.75]: n.add_child(_box(Vector3(0.14, 2.0, 0.14), "plank", Vector3(x, 1.4, 0)))
	n.add_child(_box(Vector3(1.9, 0.08, 1.2), "plank", Vector3(0, 2.45, 0.32), Vector3(0.5, 0, 0)))
	n.add_child(_box(Vector3(1.9, 0.08, 1.2), "plank", Vector3(0, 2.45, -0.32), Vector3(-0.5, 0, 0)))
	n.add_child(_cyl(0.06, 1.6, "woodcut", Vector3(0, 1.85, 0), Vector3(0, 0, PI / 2)))
	var b: Node3D = (load(PR + "Bucket_Wooden_1.gltf") as PackedScene).instantiate(); b.position = Vector3(0.95, 0.85, 0.2); n.add_child(b)
	return n

## Brunnen im Würfelstil (0,125 m): runder Steinkranz mit Sockelstufe, Wasser, zwei Pfosten, Satteldach, Kurbel, Eimer
static func _well_vox(n: Node3D) -> Node3D:
	var v := {}; var wv := {}
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	var st := func(c: Color) -> Color: return c.darkened(rng.randf() * 0.12)
	for x in range(-9, 9):
		for z in range(-9, 9):
			var d := Vector2(x + 0.5, z + 0.5).length()
			if d < 9.0: v[Vector3i(x, 0, z)] = st.call(Color(0.6, 0.58, 0.54))   # Sockelstufe
			for y in range(1, 7):
				if d < 7.0 and d >= 5.0: v[Vector3i(x, y, z)] = st.call(Color(0.62, 0.6, 0.55) if y < 6 else Color(0.7, 0.68, 0.63))
			if d < 5.0: wv[Vector3i(x, 4, z)] = Color(0.16, 0.3, 0.38).lightened(rng.randf() * 0.06)
	var wood := Color(0.45, 0.32, 0.2)
	for x in [-7, 6]:
		for y in range(7, 20):
			for z in [-1, 0]: v[Vector3i(x, y, z)] = wood.darkened(0.08 if y % 3 == 0 else 0.0)
	for k in 6:   # Dach: gestuft nach ±z
		for x in range(-9, 9):
			for z in [-6 + k, 5 - k]:
				v[Vector3i(x, 19 + k, z)] = Color(0.5, 0.36, 0.24).darkened(0.1 if k % 2 == 0 else 0.0)
				v[Vector3i(x, 19 + k, z + (1 if z < 0 else -1))] = Color(0.5, 0.36, 0.24)
	for x in range(-6, 6): v[Vector3i(x, 14, 0)] = Color(0.4, 0.3, 0.2)   # Welle
	for y in range(11, 14): v[Vector3i(0, y, 0)] = Color(0.3, 0.3, 0.32)   # Seil
	for x in range(-1, 2):
		for z in range(-1, 2):
			for y in range(8, 11): v[Vector3i(x, y, z)] = Color(0.5, 0.36, 0.22) if y < 10 else Color(0.35, 0.35, 0.37)   # Eimer
	for y in range(12, 15): v[Vector3i(7, y, 0)] = Color(0.35, 0.35, 0.37)   # Kurbel
	var mi := MeshInstance3D.new(); mi.mesh = Vox.mesh_from(v, 0.125, Vox.mat()); n.add_child(mi)
	var wi := MeshInstance3D.new(); var wm := StandardMaterial3D.new(); wm.vertex_color_use_as_albedo = true; wm.vertex_color_is_srgb = true; wm.metallic = 0.3; wm.roughness = 0.1
	wi.mesh = Vox.mesh_from(wv, 0.125, wm); wi.material_override = wm; n.add_child(wi)
	return n

## Mühle: Steinturm, Holzkappe, Flügel (Name „Fluegel“, dreht sich)
static func mill() -> Node3D:
	var n := Node3D.new()   # Turmwindmühle: verjüngter Mauerturm, Ziegelhaube, Gitterflügel mit Segeltuch
	n.add_child(_cast(_cyl(1.5, 7.0, "stone", Vector3(0, 1.5, 0), Vector3.ZERO, 16, 1.12), "wall"))
	n.add_child(_cyl(1.55, 0.5, "stone", Vector3(0, 0.2, 0), Vector3.ZERO, 16))
	n.add_child(_cyl(1.22, 0.25, "plank", Vector3(0, 5.05, 0), Vector3.ZERO, 16))
	n.add_child(_cast(_cyl(1.38, 1.7, "stone", Vector3(0, 6.0, 0), Vector3.ZERO, 16, 0.0), "roof"))
	n.add_child(_cast(_box(Vector3(1.05, 2.05, 0.3), "stone", Vector3(0, 1.02, 1.3)), "dark"))
	n.add_child(_box(Vector3(0.9, 1.9, 0.1), "plank", Vector3(0, 0.95, 1.46)))
	for wv in [[2.8, 0.9], [3.9, -2.2], [2.4, 2.6]]:   # kleine Fenster
		n.add_child(_cast(_box(Vector3(0.35, 0.55, 0.1), "stone", Vector3(sin(wv[1]) * 1.3, wv[0], cos(wv[1]) * 1.3), Vector3(0, wv[1], 0)), "dark"))
	var f := Node3D.new(); f.name = "Fluegel"; f.position = Vector3(0, 4.9, 1.45); n.add_child(f)
	f.add_child(_cyl(0.18, 0.4, "woodcut", Vector3.ZERO, Vector3(PI / 2, 0, 0)))
	for k in 4:
		var arm := Node3D.new(); arm.rotation.z = k * PI / 2; f.add_child(arm)
		arm.add_child(_box(Vector3(0.12, 3.4, 0.1), "plank", Vector3(0, 1.8, 0.1)))
		for x in [0.2, 0.85]: arm.add_child(_box(Vector3(0.05, 2.6, 0.05), "plank", Vector3(x, 2.15, 0.12)))
		for i in 7: arm.add_child(_box(Vector3(0.75, 0.045, 0.045), "plank", Vector3(0.52, 0.95 + i * 0.4, 0.12)))
		arm.add_child(_box(Vector3(0.62, 1.8, 0.015), "c:d9cfb4", Vector3(0.52, 2.5, 0.15)))   # Segeltuch (nur oben, wie gerefft)
	return n

## Gehege 8×8: Holzzaun mit Tor vorne
static func pen() -> Node3D:
	var n := Node3D.new()
	for side in 4:
		var ry := side * PI / 2
		for k in 4:
			if side == 0 and k == 1: continue   # Tor-Lücke vorne
			var x := -3.0 + k * 2.0
			var p := Vector3(x, 0, 4.0).rotated(Vector3.UP, ry)
			var f: Node3D = (load(V + "Prop_WoodenFence_Single.gltf") as PackedScene).instantiate()
			f.position = p; f.rotation.y = ry; n.add_child(f)
	# Abteile (Web v2.12): Querzaun mit 2 Durchgängen, hinten Mittelzaun → vorne groß, hinten links/rechts
	for x in [-1.0, 1.0]:
		var f: Node3D = (load(V + "Prop_WoodenFence_Single.gltf") as PackedScene).instantiate()
		f.position = Vector3(x, 0, 0); n.add_child(f)
	for z in [-1.0, -3.0]:
		var f: Node3D = (load(V + "Prop_WoodenFence_Single.gltf") as PackedScene).instantiate()
		f.position = Vector3(0, 0, z); f.rotation.y = PI / 2; n.add_child(f)
	return n

## Bootssteg 2×8 m: Planken auf Pfählen, lokal −Z zeigt aufs Wasser
static func jetty() -> Node3D:
	var n := Node3D.new()
	for k in 8:
		n.add_child(_box(Vector3(2.0, 0.08, 0.95), "plank", Vector3(0, 0.36, 3.5 - k * 1.0)))
	for z in [3.4, 1.0, -1.4, -3.8]:
		for x in [-0.9, 0.9]:
			n.add_child(_cyl(0.09, 2.6, "bark", Vector3(x, -0.85, z)))
	if Models.vox: load("res://scripts/vox_items.gd").convert(n, 0.1)   # Würfelstil im eigenen Raster des Stegs (schräg ins Weltraster gezwängt wurden die Planken zu grünen Treppenstufen)
	return n

## Wachturm: vier Stämme mit Kreuzstreben, Plattform mit Brüstung, Ziegeldach, Leiter, Wimpel
static func tower() -> Node3D:
	var n := Node3D.new()
	for x in [-1.1, 1.1]:
		for z in [-1.1, 1.1]:
			n.add_child(_cyl(0.16, 6.2, "bark", Vector3(x, 3.1, z)))
	for s in 4:   # Kreuzstreben an allen vier Seiten
		var r := s * PI / 2
		for d in [-1.0, 1.0]:
			n.add_child(_box(Vector3(0.1, 4.3, 0.1), "woodcut", Vector3(0, 2.4, 1.12).rotated(Vector3.UP, r), Vector3(0, r, d * 0.52)))
	n.add_child(_box(Vector3(3.1, 0.18, 3.1), "plank", Vector3(0, 4.6, 0)))
	for s in 4:
		var r := s * PI / 2
		n.add_child(_box(Vector3(2.9, 0.55, 0.07), "plank", Vector3(0, 4.97, 1.42).rotated(Vector3.UP, r), Vector3(0, r, 0)))
		n.add_child(_box(Vector3(3.0, 0.1, 0.12), "woodcut", Vector3(0, 5.55, 1.42).rotated(Vector3.UP, r), Vector3(0, r, 0)))
	n.add_child(_cast(_cyl(2.35, 1.5, "plank", Vector3(0, 7.05, 0), Vector3(0, PI / 4, 0), 4, 0.0), "roof"))
	n.add_child(_box(Vector3(3.2, 0.12, 3.2), "woodcut", Vector3(0, 6.28, 0)))
	for i in 9: n.add_child(_box(Vector3(0.12, 0.08, 0.5), "plank", Vector3(1.25, 0.5 + i * 0.5, 0), Vector3(0, 0, 0)))
	for z in [-0.27, 0.27]: n.add_child(_box(Vector3(0.07, 4.7, 0.07), "woodcut", Vector3(1.25, 2.35, z)))
	n.add_child(_cyl(0.04, 1.6, "bark", Vector3(0, 8.4, 0)))
	n.add_child(_box(Vector3(0.7, 0.42, 0.02), "c:9b2a22", Vector3(0.37, 8.95, 0)))   # Wimpel
	if Models.vox: load("res://scripts/vox_items.gd").convert(n, 0.1)   # Würfelstil im eigenen Raster (Farbe aus Material/Textur)
	return n

## Fackel/Laterne auf Pfahl (mit Licht)
static func torch(lantern: bool) -> Node3D:
	var n := Node3D.new()
	n.add_child(_cyl(0.06, 2.2 if not lantern else 2.5, "bark", Vector3(0, 1.1 if not lantern else 1.25, 0)))
	if lantern:
		var l: Node3D = (load(PR + "Lantern_Wall.gltf") as PackedScene).instantiate(); l.position = Vector3(0, 1.3, 0.05); n.add_child(l)
	else:
		var fl := CPUParticles3D.new(); fl.amount = 10; fl.lifetime = 0.5; fl.local_coords = false
		var q := QuadMesh.new(); q.size = Vector2(0.16, 0.24); q.material = _mat("flame"); fl.mesh = q
		fl.direction = Vector3.UP; fl.spread = 10; fl.gravity = Vector3(0, 1, 0); fl.initial_velocity_min = 0.2; fl.initial_velocity_max = 0.4
		var gr := Gradient.new(); gr.set_color(0, Color(1, 0.8, 0.35, 0.9)); gr.set_color(1, Color(0.8, 0.15, 0.02, 0)); fl.color_ramp = gr
		fl.position = Vector3(0, 2.25, 0); n.add_child(fl)
	var li := OmniLight3D.new(); li.name = "Licht"; li.light_color = Color(1, 0.65, 0.32); li.light_energy = 1.2; li.omni_range = 8.0
	li.position = Vector3(0, 2.3 if not lantern else 2.4, 0.3 if lantern else 0.0); n.add_child(li)
	return n

## Holzstapel: Scheite in drei Lagen unter einem kleinen Schindeldach-Brett, zu einem Mesh zusammengefasst
static func woodpile(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var rows := [5, 4, 3]
	for ri in rows.size():
		for k in int(rows[ri]):
			var x := (k - (int(rows[ri]) - 1) * 0.5) * 0.27 + ri * 0.0
			var r := rng.randf_range(0.11, 0.14)
			n.add_child(_cyl(r, 1.05 + rng.randf_range(-0.08, 0.08), "bark", Vector3(x, 0.13 + ri * 0.23, rng.randf_range(-0.05, 0.05)), Vector3(PI / 2, 0, 0), 7))
			n.add_child(_cyl(r * 0.85, 1.07, "woodcut", Vector3(x, 0.13 + ri * 0.23, 0), Vector3(PI / 2, 0, 0), 7))
	for x in [-0.75, 0.75]: n.add_child(_box(Vector3(0.08, 1.2, 0.08), "plank", Vector3(x, 0.6, 0.45)))
	n.add_child(_box(Vector3(1.8, 0.05, 1.3), "plank", Vector3(0, 1.2, 0.05), Vector3(-0.25, 0, 0)))
	load("res://scripts/merge.gd").merge(n)
	return n

## Zelt aus Segeltuch: zwei durchhängende Tuchbahnen über einer Firststange, geschlossene Rückwand, vorn offen mit
## zurückgeschlagenen Planen, dunkler Innenraum, Stangen, Spannseile, Pflöcke. Farbe, Größe und Durchhang je Zelt anders.
static var _canvas_tex: Array = []
static func _canvas() -> Array:
	if not _canvas_tex.is_empty(): return _canvas_tex
	var nz := FastNoiseLite.new(); nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; nz.frequency = 0.02; nz.fractal_octaves = 4   # ruhige Flecken statt Knitterpapier
	var t := NoiseTexture2D.new(); t.width = 256; t.height = 256; t.seamless = true; t.noise = nz
	var g := Gradient.new(); g.set_color(0, Color(0.9, 0.88, 0.85)); g.set_color(1, Color(1.0, 1.0, 0.98)); t.color_ramp = g
	var nz2 := FastNoiseLite.new(); nz2.frequency = 0.25; nz2.fractal_octaves = 1   # feine Webstruktur
	var tn := NoiseTexture2D.new(); tn.width = 256; tn.height = 256; tn.seamless = true; tn.noise = nz2; tn.as_normal_map = true; tn.bump_strength = 1.2
	_canvas_tex = [t, tn]; return _canvas_tex
## Stab von a nach b (Seile, Äste)
static func _rod(a: Vector3, b: Vector3, r: float, mat) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = r; cy.bottom_radius = r; cy.height = a.distance_to(b); cy.radial_segments = 5
	mi.mesh = cy; mi.material_override = mat if mat is Material else _mat(String(mat))
	var y := (b - a).normalized(); var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	return mi

static func tent(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var cols := [Color(0.72, 0.6, 0.42), Color(0.62, 0.5, 0.34), Color(0.78, 0.7, 0.54), Color(0.56, 0.44, 0.3), Color(0.68, 0.6, 0.48)]
	var col: Color = cols[rng.randi() % cols.size()]
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.97; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tx := _canvas(); m.albedo_texture = tx[0]; m.normal_enabled = true; m.normal_texture = tx[1]; m.normal_scale = 0.6
	m.vertex_color_use_as_albedo = true
	var w := rng.randf_range(2.4, 3.0); var h := rng.randf_range(1.6, 2.0); var d := rng.randf_range(3.0, 3.8)
	var sag := rng.randf_range(0.08, 0.16); var eave := 0.12
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NU := 5; var NV := 8
	var slope := func(sx: float, u: float, v: float) -> Vector3:   # u: First→Traufe, v: hinten→vorn
		var x := sx * w * 0.5 * u
		var y := lerpf(h, eave, u) - sag * sin(PI * u) * (0.55 + 0.45 * sin(PI * v))
		y += 0.035 * sin(PI * v * 4.0) * u * u   # Traufe hängt zwischen den Pflöcken leicht durch
		return Vector3(x, y, (v - 0.5) * d)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, sh: float) -> void:
		for e in [[a, ua], [b, ub], [c, uc]]:
			st.set_color(Color(sh, sh, sh)); st.set_uv(e[1]); st.add_vertex(e[0])
	var sl := sqrt(w * w * 0.25 + h * h)
	for sx in [-1.0, 1.0]:
		for iu in NU:
			for iv in NV:
				var u0 := float(iu) / NU; var u1 := float(iu + 1) / NU; var v0 := float(iv) / NV; var v1 := float(iv + 1) / NV
				var p00: Vector3 = slope.call(sx, u0, v0); var p10: Vector3 = slope.call(sx, u1, v0)
				var p11: Vector3 = slope.call(sx, u1, v1); var p01: Vector3 = slope.call(sx, u0, v1)
				var t00 := Vector2(v0 * d, u0 * sl) * 0.6; var t10 := Vector2(v0 * d, u1 * sl) * 0.6
				var t11 := Vector2(v1 * d, u1 * sl) * 0.6; var t01 := Vector2(v1 * d, u0 * sl) * 0.6
				var shade := 1.0 - 0.12 * u0   # unten etwas schmutziger
				if sx > 0: tri.call(p00, p10, p11, t00, t10, t11, shade); tri.call(p00, p11, p01, t00, t11, t01, shade)
				else: tri.call(p00, p11, p10, t00, t11, t10, shade); tri.call(p00, p01, p11, t00, t01, t11, shade)
	# Rückwand
	var rb := Vector3(0, h, -d * 0.5)
	tri.call(rb, Vector3(-w * 0.5, eave, -d * 0.5), Vector3(w * 0.5, eave, -d * 0.5), Vector2(0.9, 0), Vector2(0, 1.2), Vector2(1.8, 1.2), 0.9)
	# vorn zurückgeschlagene Planen (Dreiecke nach außen geklappt)
	var rf := Vector3(0, h, d * 0.5)
	for sx in [-1.0, 1.0]:
		var ef := Vector3(sx * w * 0.5, eave, d * 0.5)
		var out := Vector3(sx * w * 0.62, 0.25, d * 0.5 + 0.35)
		tri.call(rf.lerp(ef, 0.08), ef, out, Vector2(0, 0), Vector2(0, 1.2), Vector2(0.8, 1.0), 0.82)
	st.generate_normals(); st.generate_tangents()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = m; n.add_child(mi)
	# dunkler Innenraum: Boden und eine schattige Innenhaut, damit man nicht durchs Zelt sieht
	var dm := StandardMaterial3D.new(); dm.albedo_color = col.darkened(0.78); dm.roughness = 1.0; dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fl := MeshInstance3D.new(); var fp := PlaneMesh.new(); fp.size = Vector2(w * 0.92, d * 0.95); fl.mesh = fp; fl.material_override = dm; fl.position = Vector3(0, 0.03, 0); n.add_child(fl)
	var inner := MeshInstance3D.new(); var ip := PrismMesh.new(); ip.size = Vector3(w * 0.86, (h - eave) * 0.86, d * 0.96)
	inner.mesh = ip; inner.material_override = dm; inner.position = Vector3(0, eave + (h - eave) * 0.43 - sag * 0.6, -0.05); n.add_child(inner)
	if rng.randf() < 0.4: n.add_child(bedroll()); n.get_child(n.get_child_count() - 1).position = Vector3(rng.randf_range(-0.3, 0.3), 0.04, -0.3)
	# Stangen, Firststange, Spannseile, Pflöcke
	for z in [-d * 0.5, d * 0.5]: n.add_child(_cyl(0.035, h + 0.18, "bark", Vector3(0, (h + 0.18) * 0.5, z), Vector3.ZERO, 6))
	n.add_child(_cyl(0.03, d + 0.3, "bark", Vector3(0, h + 0.03, 0), Vector3(PI / 2, 0, 0), 6))
	var rope := StandardMaterial3D.new(); rope.albedo_color = Color(0.55, 0.47, 0.36); rope.roughness = 1.0
	for sx in [-1.0, 1.0]:
		for z in [-d * 0.38, 0.0, d * 0.38]:
			var a := Vector3(sx * w * 0.5, eave + 0.02, z); var b := Vector3(sx * (w * 0.5 + 0.65), 0.0, z)
			n.add_child(_rod(a, b, 0.008, rope))
			n.add_child(_cyl(0.022, 0.28, "bark", b + Vector3(0, 0.08, 0), Vector3(0, 0, sx * 0.35), 5))
	for z in [-d * 0.5 - 0.6, d * 0.5 + 0.6]:   # vorn/hinten abgespannt
		n.add_child(_rod(Vector3(0, h + 0.1, signf(z) * d * 0.5), Vector3(0, 0.0, z), 0.008, rope))
		n.add_child(_cyl(0.022, 0.28, "bark", Vector3(0, 0.08, z), Vector3.ZERO, 5))
	n.set_meta("size", Vector2(w, d))
	return n

## Kochstelle: Dreibein aus Ästen mit hängendem Topf über dem Feuer
static func tripod() -> Node3D:
	var n := Node3D.new()
	for k in 3:
		var a := k * TAU / 3.0
		n.add_child(_rod(Vector3(cos(a) * 0.8, -0.05, sin(a) * 0.8), Vector3(-cos(a) * 0.08, 1.55, -sin(a) * 0.08), 0.03, "bark"))
	n.add_child(_rod(Vector3(0, 1.45, 0), Vector3(0, 0.98, 0), 0.006, "iron"))
	var pot: Node3D = fit(PR + "Pot_1.gltf", 0.42, 0.42); pot.position = Vector3(0, 0.62, 0); n.add_child(pot)
	return n

## Sitzstamm am Feuer
static func log_seat(len: float) -> Node3D:
	var n := Node3D.new()
	n.add_child(_cyl(0.2, len, "bark", Vector3(0, 0.18, 0), Vector3(0, 0, PI / 2), 8))
	for x in [-len * 0.5, len * 0.5]: n.add_child(_cyl(0.17, 0.02, "woodcut", Vector3(x, 0.18, 0), Vector3(0, 0, PI / 2), 8))
	return n

## Spießfalle: angespitzte Pfähle im Boden
static func spikes() -> Node3D:
	var n := Node3D.new()
	for i in 9:
		var p := Vector3(-0.6 + (i % 3) * 0.6, 0.25, -0.6 + (i / 3) * 0.6)
		n.add_child(_cyl(0.06, 0.6, "woodcut", p, Vector3(0.2 * sin(i * 3.1), 0, 0.2 * cos(i * 2.3)), 6, 0.0))
	return n

## Thron: hoher Holzstuhl mit rotem Polster
static func throne() -> Node3D:
	var n := Node3D.new()
	n.add_child(_box(Vector3(1.6, 0.3, 1.4), "stone", Vector3(0, 0.15, 0)))
	n.add_child(_box(Vector3(1.0, 0.5, 0.9), "plank", Vector3(0, 0.55, 0)))
	n.add_child(_box(Vector3(1.0, 1.8, 0.15), "plank", Vector3(0, 1.4, -0.4)))
	var red := StandardMaterial3D.new(); red.albedo_color = Color(0.55, 0.08, 0.08)
	var c := BoxMesh.new(); c.size = Vector3(0.85, 0.1, 0.75); c.material = red
	var ci := MeshInstance3D.new(); ci.mesh = c; ci.position = Vector3(0, 0.85, 0.05); n.add_child(ci)
	for x in [-0.55, 0.55]: n.add_child(_box(Vector3(0.12, 0.5, 0.8), "plank", Vector3(x, 1.0, 0)))
	return n

static func carpet() -> Node3D:
	var n := Node3D.new()
	var red := StandardMaterial3D.new(); red.albedo_color = Color(0.5, 0.1, 0.1); red.roughness = 1.0
	var b := BoxMesh.new(); b.size = Vector3(2.0, 0.03, 1.4); b.material = red
	var mi := MeshInstance3D.new(); mi.mesh = b; mi.position.y = 0.02; n.add_child(mi)
	return n

## Burgmauer 4 m mit Zinnen und Wehrgang-Kante
static func _cast(mi: MeshInstance3D, key: String) -> MeshInstance3D:
	mi.material_override = load("res://scripts/castle.gd").mat(key); return mi   # Burg-Materialien wie bei den Reichsburgen

static func castle_wall() -> Node3D:
	var n := Node3D.new()   # 4 m hoch, Fundament reicht 2 m in den Hang; Zinnen außen (+Z), oben begehbar
	n.add_child(_cast(_box(Vector3(4.0, 6.0, 1.2), "stone", Vector3(0, 1.0, 0)), "wall"))
	n.add_child(_box(Vector3(4.02, 0.55, 1.4), "stone", Vector3(0, 0.22, 0)))          # Sockel
	n.add_child(_box(Vector3(4.04, 0.22, 0.2), "stone", Vector3(0, 3.82, 0.62)))       # Gesims außen
	for i in 4: n.add_child(_cast(_box(Vector3(0.62, 0.8, 0.42), "stone", Vector3(-1.5 + i * 1.0, 4.4, 0.39)), "wall"))
	for x in [-1.0, 1.0]: n.add_child(_cast(_box(Vector3(0.16, 0.9, 0.06), "stone", Vector3(x, 2.5, 0.61)), "dark"))   # Schießscharten
	return n

static func castle_gate() -> Node3D:
	var n := Node3D.new()
	for x in [-1.55, 1.55]:
		n.add_child(_cast(_box(Vector3(0.9, 6.6, 1.4), "stone", Vector3(x, 1.3, 0)), "wall"))
		n.add_child(_box(Vector3(1.0, 0.55, 1.55), "stone", Vector3(x, 0.22, 0)))
	n.add_child(_cast(_box(Vector3(4.0, 1.2, 1.4), "stone", Vector3(0, 4.0, 0)), "wall"))
	n.add_child(_box(Vector3(2.3, 0.25, 1.5), "stone", Vector3(0, 3.42, 0)))           # Sturzbalken aus Stein
	n.add_child(_box(Vector3(4.04, 0.22, 0.2), "stone", Vector3(0, 4.5, 0.72)))
	for i in 4: n.add_child(_cast(_box(Vector3(0.62, 0.8, 0.42), "stone", Vector3(-1.5 + i * 1.0, 5.0, 0.49)), "wall"))
	var g := Node3D.new(); g.name = "Tor"; n.add_child(g)
	for side in [-1, 1]:
		var leaf := Node3D.new(); leaf.name = "L" if side < 0 else "R"; leaf.position = Vector3(1.1 * side, 0, 0); g.add_child(leaf)
		leaf.add_child(_box(Vector3(1.08, 3.3, 0.14), "plank", Vector3(-side * 0.55, 1.65, 0)))
		for y in [0.6, 1.65, 2.7]: leaf.add_child(_box(Vector3(1.0, 0.1, 0.18), "iron", Vector3(-side * 0.55, y, 0)))
	return n

static func castle_tower() -> Node3D:
	var n: Node3D = load("res://scripts/castle.gd").tower(2.0, 9.0, false)   # wie die Türme der Reichsburgen, oben flach und begehbar
	n.add_child(_cyl(2.18, 0.6, "stone", Vector3(0, 0.25, 0), Vector3.ZERO, 16))
	n.add_child(_cast(_box(Vector3(1.0, 2.0, 0.2), "stone", Vector3(0, 1.0, 1.96)), "dark"))
	n.add_child(_box(Vector3(0.9, 1.9, 0.1), "plank", Vector3(0, 0.95, 2.04)))
	return n

static func castle_stairs() -> Node3D:
	var n := Node3D.new()   # 10 Stufen à 0,4 m: oben genau auf Höhe des Wehrgangs (Burgmauer 4 m)
	for i in 10: n.add_child(_box(Vector3(1.6, 0.4 * (i + 1), 0.4), "stone", Vector3(0, 0.2 * (i + 1), 1.8 - i * 0.4)))
	return n

## Werke der Industriezeit: Ziegelhaus, je nach Werk eigene Ausstattung (8 Fabrik, 46 Sägewerk, 47 Ziegelei, 48 Stahlwerk, 50 Pumpenhaus)
static func works(kind: String) -> Node3D:
	var n: Node3D = House.make(4, 4, "fabrik", "werkstatt")
	_props(n, {"8": "fabrik", "46": "saege", "47": "ziegel", "48": "stahl", "50": "pumpe"}.get(kind, ""))
	if kind == "50": return n   # Pumpenhaus raucht nicht
	var tall: float = 8.0 if kind == "48" else 5.5   # Fabrikschlot überragt die Halle deutlich
	var ch := _cyl(0.42 if kind != "48" else 0.55, tall, "stone", Vector3(1.4, 3.1 + tall * 0.5, -1.2), Vector3.ZERO, 12, 0.3 if kind != "48" else 0.4); n.add_child(ch)
	var rb := StandardMaterial3D.new(); rb.albedo_texture = load("res://assets/village/T_UnevenBrick_BaseColor.png"); rb.albedo_color = Color(0.86, 0.5, 0.4)
	rb.uv1_triplanar = true; rb.uv1_scale = Vector3(0.9, 0.9, 0.9); rb.roughness = 0.95; ch.material_override = rb   # Schlot aus rotem Backstein wie die Halle
	var ring := _cyl(0.5 if kind != "48" else 0.62, 0.25, "iron", Vector3(1.4, 3.1 + tall - 0.4, -1.2), Vector3.ZERO, 12); n.add_child(ring)
	var sm := CPUParticles3D.new(); sm.amount = 14; sm.lifetime = 4.0; sm.local_coords = false
	var q := QuadMesh.new(); q.size = Vector2(0.7, 0.7); q.material = _mat("smoke"); sm.mesh = q
	sm.direction = Vector3.UP; sm.spread = 8; sm.gravity = Vector3(0.2, 0.4, 0); sm.initial_velocity_min = 0.5; sm.initial_velocity_max = 0.8
	var g2 := Gradient.new(); g2.set_color(0, Color(0.3, 0.3, 0.3, 0.45)); g2.set_color(1, Color(0.55, 0.55, 0.58, 0.0)); sm.color_ramp = g2
	var sc2 := Curve.new(); sc2.add_point(Vector2(0, 0.6)); sc2.add_point(Vector2(1, 2.8)); sm.scale_amount_curve = sc2
	sm.position = Vector3(1.4, 3.2 + tall, -1.2); n.add_child(sm)
	return n

## Ausstattung vor dem Haus (rechte Seite, +X): zeigt auf einen Blick, was hier gearbeitet wird
static func _props(n: Node3D, kind: String) -> Node3D:
	var x := 2.75
	match kind:
		"schmiede":   # Amboss auf Klotz, Wassertrog, Schleifstein
			n.add_child(_cyl(0.32, 0.6, "bark", Vector3(x, 0.3, 0.6)))
			n.add_child(_box(Vector3(0.7, 0.22, 0.3), "iron", Vector3(x, 0.72, 0.6)))
			n.add_child(_box(Vector3(0.3, 0.12, 0.22), "iron", Vector3(x + 0.42, 0.78, 0.6)))
			n.add_child(_box(Vector3(0.5, 0.4, 1.2), "plank", Vector3(x, 0.2, -0.8)))
			n.add_child(_box(Vector3(0.38, 0.06, 1.05), "c:3d6f8a", Vector3(x, 0.38, -0.8)))
			n.add_child(_cyl(0.4, 0.12, "stone", Vector3(x + 0.1, 0.75, 1.7), Vector3(0, 0, PI / 2), 12))
			for z in [1.5, 1.9]: n.add_child(_box(Vector3(0.08, 0.75, 0.08), "bark", Vector3(x + 0.1, 0.37, z)))
		"weberei":   # Webrahmen mit buntem Tuch
			for z in [-0.9, 0.9]: n.add_child(_box(Vector3(0.12, 1.8, 0.12), "bark", Vector3(x, 0.9, z)))
			n.add_child(_box(Vector3(0.1, 0.1, 2.0), "bark", Vector3(x, 1.75, 0)))
			n.add_child(_box(Vector3(0.04, 1.2, 1.6), "c:9c3b33", Vector3(x, 1.05, 0)))
			n.add_child(_box(Vector3(0.05, 0.3, 1.6), "c:d8b24a", Vector3(x - 0.01, 1.2, 0)))
		"gerberei":   # Trockengestell mit Häuten, Bottich
			for z in [-1.0, 1.0]: n.add_child(_box(Vector3(0.1, 1.7, 0.1), "bark", Vector3(x, 0.85, z)))
			n.add_child(_box(Vector3(0.08, 0.08, 2.2), "bark", Vector3(x, 1.65, 0)))
			for z in [-0.5, 0.5]: n.add_child(_box(Vector3(0.03, 1.0, 0.8), "c:7a5234", Vector3(x, 1.12, z), Vector3(0.05, 0, 0)))
			n.add_child(_cyl(0.45, 0.6, "plank", Vector3(x + 0.1, 0.3, 1.9), Vector3.ZERO, 10))
			n.add_child(_cyl(0.4, 0.05, "c:4a3a22", Vector3(x + 0.1, 0.58, 1.9), Vector3.ZERO, 10))
		"schneiderei":   # Leine mit Kleidern, Schneiderpuppe
			for z in [-1.2, 1.2]: n.add_child(_box(Vector3(0.08, 1.9, 0.08), "bark", Vector3(x, 0.95, z)))
			n.add_child(_box(Vector3(0.02, 0.02, 2.4), "c:d9cfb8", Vector3(x, 1.85, 0)))
			for i in 3: n.add_child(_box(Vector3(0.03, 0.7, 0.5), ["c:2f5d8a", "c:a23b30", "c:5b7d3a"][i], Vector3(x, 1.45, -0.75 + i * 0.75)))
			n.add_child(_cyl(0.05, 1.0, "bark", Vector3(x + 0.1, 0.5, 2.0)))
			n.add_child(_cyl(0.22, 0.6, "c:e8dcc0", Vector3(x + 0.1, 1.2, 2.0), Vector3.ZERO, 8, 0.16))
		"saege":   # Holzstapel, großes Sägeblatt
			for i in 3: n.add_child(_cyl(0.22, 2.2, "bark", Vector3(x + (i % 2) * 0.4, 0.22 + (i / 2) * 0.38, -0.6 + i * 0.45), Vector3(PI / 2, 0, 0)))
			n.add_child(_cyl(0.7, 0.05, "iron", Vector3(x - 0.2, 1.1, 1.4), Vector3(0, 0, PI / 2), 20))
			n.add_child(_box(Vector3(0.5, 0.7, 1.6), "plank", Vector3(x - 0.2, 0.35, 1.4)))
		"ziegel":   # Ziegelstapel (roh und gebrannt), Brennofen-Kuppel aus Backstein mit glühendem Schürloch
			var zo := _ziegelofen_vox(); zo.position = Vector3(x + 0.35, 0, 0); zo.rotation_degrees.y = 90; n.add_child(zo)
		"stahl":   # Hochofen: Schacht mit Eisenreifen, Abstich mit Rinne, Erz und Holzkohle
			var ho := _hochofen_vox(); ho.position = Vector3(x + 0.35, 0, 0.2); ho.rotation_degrees.y = 90; n.add_child(ho)
		"fabrik":   # Zahnrad an der Wand, Kisten
			var g := Node3D.new(); g.name = "Zahnrad"; g.position = Vector3(2.32, 2.2, 0); n.add_child(g)
			g.add_child(_cyl(0.7, 0.12, "iron", Vector3.ZERO, Vector3(0, 0, PI / 2), 16))
			for k in 8: g.add_child(_box(Vector3(0.12, 0.22, 0.2), "iron", Vector3(0, cos(k * TAU / 8) * 0.78, sin(k * TAU / 8) * 0.78), Vector3(k * TAU / 8, 0, 0)))
			for i in 2: n.add_child(_box(Vector3(0.7, 0.7, 0.7), "plank", Vector3(x, 0.35 + i * 0.7, -1.2)))
		"pumpe":   # Wassertank auf Stelzen, Rohr in den Boden
			for z in [-0.5, 0.5]:
				for dx in [-0.4, 0.4]: n.add_child(_box(Vector3(0.1, 1.6, 0.1), "iron", Vector3(x + dx, 0.8, z)))
			n.add_child(_cyl(0.7, 1.1, "c:6d7f86", Vector3(x, 2.1, 0), Vector3.ZERO, 14))
			n.add_child(_cyl(0.09, 2.2, "iron", Vector3(x - 0.75, 1.1, 0.8)))
	return n

## Bienenstock: Strohkorb (Bienenkorb) auf Holzbank, Bienen schwirren
static func beehive() -> Node3D:
	var n := Node3D.new()
	n.add_child(_box(Vector3(1.4, 0.1, 0.8), "plank", Vector3(0, 0.55, 0)))
	for x in [-0.6, 0.6]: n.add_child(_box(Vector3(0.1, 0.55, 0.6), "bark", Vector3(x, 0.27, 0)))
	for x in [-0.35, 0.35]:
		for k in 4: n.add_child(_cyl(0.34 - k * 0.07, 0.17, "c:c9a45a", Vector3(x, 0.68 + k * 0.15, 0), Vector3.ZERO, 12, 0.34 - (k + 1) * 0.07))
		n.add_child(_box(Vector3(0.1, 0.06, 0.04), "c:2a1d10", Vector3(x, 0.66, 0.31)))   # Flugloch
	var b := CPUParticles3D.new(); b.amount = 10; b.lifetime = 2.5; b.local_coords = true
	var q := SphereMesh.new(); q.radius = 0.025; q.height = 0.05; q.material = _mat("c:2b2205"); b.mesh = q
	b.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; b.emission_sphere_radius = 0.6; b.gravity = Vector3.ZERO
	b.initial_velocity_min = 0.2; b.initial_velocity_max = 0.5; b.spread = 180; b.position = Vector3(0, 1.0, 0.4); n.add_child(b)
	return n

static func _metal(col: Color, met := 0.7, rough := 0.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.metallic = met; m.roughness = rough; return m

static func _mi(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat; mi.position = pos; mi.rotation = rot; return mi

## Generator: Betonsockel, Dynamo mit Kühlrippen und Kupferspulen, Schwungrad, Schaltkasten mit Lämpchen, Kabel
static func generator() -> Node3D:
	var n := Node3D.new()
	var steel := _metal(Color(0.2, 0.32, 0.26), 0.55, 0.45); var dark := _metal(Color(0.12, 0.12, 0.13), 0.7, 0.4)
	var cu := _metal(Color(0.78, 0.45, 0.22), 0.9, 0.3); var conc := _metal(Color(0.55, 0.54, 0.5), 0.0, 0.95)
	var bx := func(sz: Vector3) -> BoxMesh: var b := BoxMesh.new(); b.size = sz; return b
	var cy := func(r: float, hh: float, seg := 20) -> CylinderMesh: var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = hh; c.radial_segments = seg; return c
	n.add_child(_mi(bx.call(Vector3(1.6, 0.3, 1.5)), conc, Vector3(0, 0.15, 0)))
	for z in [-0.45, 0.45]: n.add_child(_mi(bx.call(Vector3(1.3, 0.12, 0.14)), dark, Vector3(0, 0.36, z)))          # Grundrahmen
	n.add_child(_mi(cy.call(0.5, 1.0), steel, Vector3(-0.1, 0.92, 0), Vector3(0, 0, PI / 2)))                     # Gehäuse
	for i in 7: n.add_child(_mi(cy.call(0.56, 0.04), dark, Vector3(-0.52 + i * 0.14, 0.92, 0), Vector3(0, 0, PI / 2)))   # Kühlrippen
	for z in [-0.42, 0.42]: n.add_child(_mi(bx.call(Vector3(0.9, 0.5, 0.12)), dark, Vector3(-0.1, 0.62, z)))       # Füße
	n.add_child(_mi(cy.call(0.09, 0.5), dark, Vector3(0.6, 0.92, 0), Vector3(0, 0, PI / 2)))                     # Welle
	n.add_child(_mi(cy.call(0.42, 0.12, 24), dark, Vector3(0.72, 0.92, 0), Vector3(0, 0, PI / 2)))               # Schwungrad
	var k := TorusMesh.new(); k.inner_radius = 0.5; k.outer_radius = 0.6
	for x in [-0.62, 0.42]: n.add_child(_mi(k, cu, Vector3(x, 0.92, 0), Vector3(0, 0, PI / 2)))                # Kupferwicklung an den Enden
	n.add_child(_mi(bx.call(Vector3(0.36, 0.55, 0.2)), steel, Vector3(-0.55, 0.72, 0.62)))                       # Schaltkasten
	var led := StandardMaterial3D.new(); led.emission_enabled = true; led.emission = Color(0.3, 1.0, 0.4); led.emission_energy_multiplier = 3.0
	var sp := SphereMesh.new(); sp.radius = 0.035; sp.height = 0.07
	n.add_child(_mi(sp, led, Vector3(-0.62, 0.86, 0.73)))
	var gauge := _metal(Color(0.92, 0.9, 0.82), 0.0, 0.6)
	n.add_child(_mi(cy.call(0.07, 0.03), gauge, Vector3(-0.48, 0.7, 0.73), Vector3(PI / 2, 0, 0)))
	n.add_child(_mi(cy.call(0.035, 1.0, 8), dark, Vector3(-0.55, 0.42, 0.72), Vector3(PI / 2, 0, 0)))              # Kabel
	return n

static func lamp() -> Node3D:
	var n := Node3D.new()
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.15, 0.15, 0.17); m.metallic = 0.6
	var c := CylinderMesh.new(); c.top_radius = 0.05; c.bottom_radius = 0.08; c.height = 3.0; c.material = m
	var mi := MeshInstance3D.new(); mi.mesh = c; mi.position.y = 1.5; n.add_child(mi)
	var gl := StandardMaterial3D.new(); gl.emission_enabled = true; gl.emission = Color(1, 0.95, 0.8); gl.emission_energy_multiplier = 3.0
	var sp := SphereMesh.new(); sp.radius = 0.18; sp.height = 0.36; sp.material = gl
	var b := MeshInstance3D.new(); b.mesh = sp; b.position.y = 3.1; n.add_child(b)
	var li := OmniLight3D.new(); li.name = "Licht"; li.light_color = Color(1, 0.96, 0.85); li.light_energy = 1.6; li.omni_range = 12.0; li.position.y = 3.0; n.add_child(li)
	return n

static func cannon() -> Node3D:
	var n := Node3D.new()
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.12, 0.12, 0.13); m.metallic = 0.8; m.roughness = 0.35
	var c := CylinderMesh.new(); c.top_radius = 0.16; c.bottom_radius = 0.26; c.height = 2.0; c.material = m
	var mi := MeshInstance3D.new(); mi.name = "Rohr"; mi.mesh = c; mi.position = Vector3(0, 0.85, 0.3); mi.rotation.x = PI / 2 - 0.2; n.add_child(mi)
	n.add_child(_box(Vector3(0.8, 0.35, 1.4), "plank", Vector3(0, 0.55, 0)))
	for x in [-0.5, 0.5]: n.add_child(_cyl(0.45, 0.12, "plank", Vector3(x, 0.45, 0), Vector3(0, 0, PI / 2), 12))
	return n

## Radarstation: Gittermast mit Plattform und drehender Schüssel / Solarzellen: aufgeständertes Feld mit Zellraster
static func dish_tower(solar: bool) -> Node3D:
	var n := Node3D.new()
	var steel := _metal(Color(0.7, 0.72, 0.75), 0.6, 0.4); var conc := _metal(Color(0.55, 0.54, 0.5), 0.0, 0.95)
	var bx := func(sz: Vector3) -> BoxMesh: var b := BoxMesh.new(); b.size = sz; return b
	if solar:
		var cell := StandardMaterial3D.new(); cell.albedo_color = Color(0.06, 0.1, 0.24); cell.metallic = 0.4; cell.roughness = 0.12
		var grid := _metal(Color(0.75, 0.77, 0.8), 0.8, 0.35)
		for i in 3:
			var x := -1.2 + i * 1.2
			var pnl := Node3D.new(); pnl.position = Vector3(x, 0.95, 0); pnl.rotation.x = 0.5; n.add_child(pnl)
			pnl.add_child(_mi(bx.call(Vector3(1.12, 0.05, 1.62)), grid, Vector3.ZERO))
			pnl.add_child(_mi(bx.call(Vector3(1.04, 0.03, 1.54)), cell, Vector3(0, 0.03, 0)))
			for gx in 3: pnl.add_child(_mi(bx.call(Vector3(0.012, 0.035, 1.54)), grid, Vector3(-0.26 + gx * 0.26, 0.035, 0)))
			for gz in 5: pnl.add_child(_mi(bx.call(Vector3(1.04, 0.035, 0.012)), grid, Vector3(0, 0.035, -0.52 + gz * 0.26)))
			for z in [-0.55, 0.45]:
				var hh: float = 0.95 - z * 0.5
				n.add_child(_mi(bx.call(Vector3(0.06, hh, 0.06)), grid, Vector3(x, hh * 0.5, z * 0.88)))
			n.add_child(_mi(bx.call(Vector3(0.3, 0.12, 1.3)), conc, Vector3(x, 0.06, -0.05)))
		var box := _metal(Color(0.85, 0.85, 0.82), 0.2, 0.6)
		n.add_child(_mi(bx.call(Vector3(0.35, 0.45, 0.18)), box, Vector3(1.75, 0.5, 0.6)))   # Wechselrichter
		return n
	n.add_child(_mi(bx.call(Vector3(2.4, 0.3, 2.4)), conc, Vector3(0, 0.15, 0)))
	var H := 5.2
	for cx in [-1.0, 1.0]:   # vier schräge Eckstiele
		for cz in [-1.0, 1.0]:
			var lg := _mi(bx.call(Vector3(0.1, H + 0.1, 0.1)), steel, Vector3(cx * 0.65, H * 0.5 + 0.3, cz * 0.65))
			lg.rotation = Vector3(cz * 0.07, 0, -cx * 0.07); n.add_child(lg)
	for i in 5:   # Querstreben und Diagonalen an allen Seiten
		var y := 0.6 + i * 1.0; var half := 1.0 - (y / H) * 0.36
		for s in 4:
			var r := s * PI / 2
			n.add_child(_mi(bx.call(Vector3(half * 2.0, 0.05, 0.05)), steel, Vector3(0, y, half).rotated(Vector3.UP, r), Vector3(0, r, 0)))
			if i < 4: n.add_child(_mi(bx.call(Vector3(0.04, 1.35, 0.04)), steel, Vector3(0, y + 0.5, half - 0.03).rotated(Vector3.UP, r), Vector3(0, r, 0.8 if (i + s) % 2 == 0 else -0.8)))
	n.add_child(_mi(bx.call(Vector3(1.5, 0.1, 1.5)), steel, Vector3(0, H + 0.35, 0)))
	var head := Node3D.new(); head.name = "Schuessel"; head.position.y = H + 0.4; n.add_child(head)
	var cy := CylinderMesh.new(); cy.top_radius = 0.18; cy.bottom_radius = 0.25; cy.height = 0.6
	head.add_child(_mi(cy, steel, Vector3(0, 0.3, 0)))
	var d := SphereMesh.new(); d.radius = 1.2; d.height = 0.7; d.is_hemisphere = true
	var dish := _metal(Color(0.86, 0.87, 0.88), 0.3, 0.35); dish.cull_mode = BaseMaterial3D.CULL_DISABLED
	head.add_child(_mi(d, dish, Vector3(0, 1.0, 0.15), Vector3(-1.2, 0, 0)))
	var ar := CylinderMesh.new(); ar.top_radius = 0.02; ar.bottom_radius = 0.03; ar.height = 1.0
	head.add_child(_mi(ar, steel, Vector3(0, 1.25, 0.55), Vector3(-0.37, 0, 0)))
	var red := StandardMaterial3D.new(); red.emission_enabled = true; red.emission = Color(1, 0.1, 0.05); red.emission_energy_multiplier = 3.0
	var sp := SphereMesh.new(); sp.radius = 0.07; sp.height = 0.14
	n.add_child(_mi(sp, red, Vector3(0.7, H + 0.5, 0.7)))   # Warnlicht
	return n

static func efence() -> Node3D:
	var n := Node3D.new()
	for x in [-1.9, 0.0, 1.9]: n.add_child(_box(Vector3(0.12, 2.2, 0.12), "plank", Vector3(x, 1.1, 0)))
	var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.6, 0.6, 0.62); wm.metallic = 0.9
	for y in [0.5, 1.1, 1.7]:
		var c := CylinderMesh.new(); c.top_radius = 0.012; c.bottom_radius = 0.012; c.height = 3.8; c.material = wm
		var mi := MeshInstance3D.new(); mi.mesh = c; mi.position.y = y; mi.rotation.z = PI / 2; n.add_child(mi)
	return n

## Bauteile mit eigener Kollision (begehbare Häuser) oder ohne (Felder, Teppich)
const OWN_COL := [67, 19, 24, 30, 31, 32, 33, 54, 55, 56, 57, 61, 8, 46, 47, 48, 50]
const NO_COL := [0, 3, 23, 43, 29, 58, 59, 60, 62, 63, 64, 65, 66]

static func _smoky(n: Node3D, at: Vector3, k: float) -> Node3D:
	load("res://scripts/castle.gd").smoke(n, at, k); return n

static func make(id: int) -> Node3D:
	match id:
		2: return campfire()
		3: return field()
		4: return tower()
		5: return workbench_kit()
		9: return fit(PR + "Stall_Empty.gltf", 1.84, 0.93)
		13: return torch(false)
		14: return chest()
		16: return furnace()
		17: return torch(true)
		18: return bed()
		19: return House.make(4, 6, "plaster", "lager")
		20: return pen()
		21: return mill()
		22: return well()
		24: return _smoky(House.make(6, 6, "brick", "taverne"), Vector3(1.5, 5.6, -1.2), 0.5)
		27: return palisade()
		28: return palisade_gate()
		29: return spikes()
		30: return _props(_smoky(House.make(4, 4, "brick", "schmiede"), Vector3(1.3, 5.2, -1.2), 1.0), "schmiede")   # Esse: Rauch + Funken
		31, 32, 33: return _props(_smoky(House.make(4, 4, "plaster", ["weberei", "gerberei", "schneiderei"][id - 31]), Vector3(1.0, 4.8, -1.0), 0.5), ["weberei", "gerberei", "schneiderei"][id - 31])
		26: return beehive()
		35: return throne()
		34: return jetty()
		40: return fit(PR + "Table_Large.gltf", 1.6, 0.9)
		41: return fit(PR + "Chair_1.gltf", 0.5, 0.5)
		42: return fit(PR + "Bookcase_2.gltf", 1.4, 0.45)
		43: return carpet()
		44: return fit(PR + "Banner_1.gltf", 1.0, 0.3)
		45: return fit(PR + "Barrel.gltf", 0.7, 0.7)
		10: return castle_wall()
		11: return castle_gate()
		12: return castle_tower()
		15: return castle_stairs()
		6: return generator()
		7: return lamp()
		8, 46, 47, 48, 50: return works(str(id))   # je Werk eigene Ausstattung (siehe works)
		49: return cannon()
		51: return efence()
		52: return dish_tower(false)
		53: return dish_tower(true)
		54: return _smoky(House.make(4, 4, "plaster", "wohnen"), Vector3(1.0, 4.6, -0.9), 0.35)   # Herdfeuer
		55: return _smoky(House.make(4, 6, "plaster", "wohnen"), Vector3(1.0, 4.7, -1.5), 0.35)
		56: return _smoky(House.make(6, 6, "brick", "wohnen"), Vector3(1.5, 5.6, -1.4), 0.4)
		57: return House.make(6, 12, "brick", "thronsaal")   # begehbarer Thronsaal
		61: return House.make(6, 8, "brick", "museum")      # Museum mit Vitrinen
		58: return load("res://scripts/siegeworks.gd").ram_model()
		59: return load("res://scripts/siegeworks.gd").ladder_model(4.0)
		60: return load("res://scripts/siegeworks.gd").catapult_model()
		65: return machicolation()
		66: return moat()
		62: return load("res://scripts/siege_models.gd").tower_model()
		63: return load("res://scripts/siege_models.gd").trebuchet_model()
		64: return load("res://scripts/siege_models.gd").cannon_model()
		68, 69, 70:   # Obstbaum-Setzling (Vorschau beim Bauen)
			var o = load("res://scripts/orchard.gd").new(); var t: Node3D = o.make_tree(id, {}); o.free()
			(t.get_node("Baum") as Node3D).scale = Vector3.ONE * 0.18; return t
	return box(1, 1, 1)
