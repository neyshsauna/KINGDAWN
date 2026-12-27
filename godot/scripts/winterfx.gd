extends Node3D
## Jahreszeiten-Details (Nutzer 19./20.12.): Fußspuren im Schnee, Atem in der Kälte,
## fallendes Laub im Herbst, Blütenblätter im Frühling, Schmetterlinge an Sommertagen.

var world   # main.gd
const N := 64            # Stiefelabdrücke im Umlauf (Ring-Puffer in einer MultiMesh = 1 Zeichenaufruf)
const NP := 240          # Pfotenabdrücke der Tiere
var _boots := {}         # {"mm": MultiMesh, "age": PackedFloat32Array, "i": int}
var _paws := {}
var _last := Vector3.INF
var _left := false
var _breath: CPUParticles3D
var _bt := 0.0
var _fall: CPUParticles3D   # Laub (Herbst) bzw. Blütenblätter (Frühling) um die Kamera
var _fall_s := -1
var _bfly: Array[Node3D] = []
var _bst: Array = []
var _ff: CPUParticles3D   # Glühwürmchen in Sommernächten   # je Schmetterling: Ziel, Ruhezeit, Geschwindigkeit, Flügelphase
var _bt2 := 0.0
var _lm: StandardMaterial3D

func setup(w) -> void:
	world = w
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.albedo_color = Color(0.4, 0.45, 0.56, 0.6)
	mat.albedo_texture = _print_tex()   # weicher Stiefelabdruck (Ballen + Ferse) statt Rechteck
	mat.roughness = 1.0; mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	var q := QuadMesh.new(); q.size = Vector2(0.15, 0.27); q.orientation = PlaneMesh.FACE_Y; q.material = mat
	_boots = _pool(q, N)
	_breath = CPUParticles3D.new(); _breath.emitting = false; _breath.one_shot = true; _breath.amount = 6; _breath.lifetime = 1.4
	_breath.explosiveness = 0.6; _breath.direction = Vector3(0, 0.3, -1); _breath.spread = 18.0
	_breath.initial_velocity_min = 0.25; _breath.initial_velocity_max = 0.45; _breath.gravity = Vector3(0, 0.12, 0)
	_breath.scale_amount_min = 0.08; _breath.scale_amount_max = 0.16
	var curve := Curve.new(); curve.add_point(Vector2(0, 0.4)); curve.add_point(Vector2(1, 1.6)); _breath.scale_amount_curve = curve
	var bm := StandardMaterial3D.new(); bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; bm.vertex_color_use_as_albedo = true
	var sm := SphereMesh.new(); sm.radius = 0.5; sm.height = 1.0; sm.radial_segments = 6; sm.rings = 3; sm.material = bm
	_breath.mesh = sm
	if Models.vox:   # Würfelstil: Atem als kleine Würfelwölkchen
		var bx := BoxMesh.new(); bx.size = Vector3.ONE * 0.5; bm.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED; bx.material = bm; _breath.mesh = bx
		_breath.scale_amount_min = 0.05; _breath.scale_amount_max = 0.09
	var g := Gradient.new(); g.set_color(0, Color(0.95, 0.97, 1.0, 0.45)); g.set_color(1, Color(0.95, 0.97, 1.0, 0.0)); _breath.color_ramp = g
	add_child(_breath)
	_fall = CPUParticles3D.new(); _fall.amount = 70; _fall.lifetime = 9.0; _fall.preprocess = 9.0; _fall.emitting = false
	_fall.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; _fall.emission_box_extents = Vector3(11, 1, 11)
	_fall.direction = Vector3(0.3, -1, 0.1); _fall.spread = 25.0; _fall.gravity = Vector3(0.25, -0.55, 0.1)
	_fall.initial_velocity_min = 0.2; _fall.initial_velocity_max = 0.5
	_fall.angular_velocity_min = -180.0; _fall.angular_velocity_max = 180.0; _fall.angle_min = 0.0; _fall.angle_max = 360.0
	_fall.scale_amount_min = 0.7; _fall.scale_amount_max = 1.3
	var lq := QuadMesh.new(); lq.size = Vector2(0.15, 0.11)
	var lm := StandardMaterial3D.new(); lm.vertex_color_use_as_albedo = true; lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; lm.billboard_keep_scale = true; lm.roughness = 1.0
	lm.albedo_texture = _leaf_tex(); lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # Billboards gegen die Sonne wurden schwarz (Mobil-Renderer); Helligkeit folgt der Sonne
	if Models.vox: lm.albedo_texture = null; lm.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED; lq.size = Vector2(0.09, 0.09)   # Würfelstil: Blätter/Blüten als kleine Farbquadrate
	_lm = lm
	lq.material = lm; _fall.mesh = lq
	add_child(_fall)
	var pq := QuadMesh.new(); pq.size = Vector2(0.13, 0.13); pq.orientation = PlaneMesh.FACE_Y
	var pm := StandardMaterial3D.new(); pm.albedo_texture = _paw_tex(); pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_color = Color(0.42, 0.48, 0.6); pm.roughness = 1.0; pm.vertex_color_use_as_albedo = true; pq.material = pm
	_paws = _pool(pq, NP)
	_ff = CPUParticles3D.new(); _ff.amount = 90; _ff.lifetime = 5.0; _ff.preprocess = 5.0; _ff.emitting = false
	_ff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; _ff.emission_box_extents = Vector3(9, 0.8, 9)
	_ff.direction = Vector3(0, 1, 0); _ff.spread = 180.0; _ff.gravity = Vector3.ZERO
	_ff.initial_velocity_min = 0.05; _ff.initial_velocity_max = 0.25
	var fg := Gradient.new(); fg.set_color(0, Color(0.8, 1.0, 0.3, 0.0)); fg.set_color(1, Color(0.8, 1.0, 0.3, 0.0))
	fg.add_point(0.3, Color(0.85, 1.0, 0.35, 1.0)); fg.add_point(0.45, Color(0.85, 1.0, 0.35, 0.15)); fg.add_point(0.6, Color(0.85, 1.0, 0.35, 1.0))   # zweimal aufleuchten
	_ff.color_ramp = fg
	var fq := QuadMesh.new(); fq.size = Vector2(0.15, 0.15)
	var fmat := StandardMaterial3D.new(); fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fmat.vertex_color_use_as_albedo = true
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; fmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fmat.albedo_texture = _glow_tex(); fmat.albedo_color = Color(1.8, 1.8, 1.8); fq.material = fmat; _ff.mesh = fq
	add_child(_ff)
	var body_m := StandardMaterial3D.new(); body_m.albedo_color = Color(0.07, 0.05, 0.04); body_m.roughness = 1.0; body_m.metallic_specular = 0.1
	var body := CapsuleMesh.new(); body.radius = 0.011; body.height = 0.1; body.radial_segments = 6; body.rings = 2; body.material = body_m
	for k in 6:   # Schmetterlinge: Körper + zwei Flügel (Vorder- und Hinterflügel in einer Textur), je Art eigene Zeichnung
		var b := Node3D.new(); b.visible = false; add_child(b)
		var wm := StandardMaterial3D.new(); wm.cull_mode = BaseMaterial3D.CULL_DISABLED; wm.albedo_texture = _wing_tex(k)
		wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; wm.alpha_scissor_threshold = 0.5
		wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; wm.albedo_color = Color(0.9, 0.9, 0.88)   # beidseitig gleich hell (sonst Unterseite schwarz/blau gespiegelt)
		wm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var bod := MeshInstance3D.new(); bod.mesh = body; bod.rotation.x = PI / 2; bod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; b.add_child(bod)
		for sd in [-1.0, 1.0]:
			var pv := Node3D.new(); pv.name = "W" + str(int(sd)); b.add_child(pv)   # Gelenk am Körper: dreht um die Längsachse = Flügelschlag
			var wq := MeshInstance3D.new(); var qq := QuadMesh.new(); qq.size = Vector2(0.16, 0.17); qq.material = wm
			wq.mesh = qq; wq.position = Vector3(sd * 0.085, 0, 0); wq.rotation.x = -PI / 2; wq.scale.x = sd   # links gespiegelt
			wq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pv.add_child(wq)
		b.set_meta("ph", k * 1.7); _bfly.append(b)
		_bst.append({"tgt": Vector3.ZERO, "rest": 0.0, "vel": Vector3.ZERO, "flap": randf() * TAU, "new": true})

func _process(dt: float) -> void:
	if _lm and world.sun: var lv := clampf(world.sun.light_energy * 0.45 + 0.12, 0.12, 0.95); _lm.albedo_color = Color(lv, lv, lv)
	var p = world.player
	if p == null or world.seasons == null: return
	var snow: float = world.seasons.snow
	_season_fx(dt, p)
	_pool_tick(_boots, dt, snow)
	_animal_tracks(dt, p, snow)
	if snow < 0.6 or p.swimming or not p.is_on_floor(): _last = Vector3.INF; return
	var pos: Vector3 = p.global_position
	if _last == Vector3.INF: _last = pos
	var mv := Vector2(pos.x - _last.x, pos.z - _last.z)
	if mv.length() >= 0.62:
		var dir := mv.normalized(); var side := Vector2(-dir.y, dir.x) * (0.11 if _left else -0.11); _left = not _left
		var q := Vector3(pos.x + side.x, 0, pos.z + side.y); q.y = world.h(q.x, q.z) + 0.03
		_pool_put(_boots, Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)), q)); _last = pos
	_bt -= dt
	if _bt <= 0.0:   # Atemwölkchen alle ~2,8 s vor dem Gesicht
		_bt = 2.8
		var fw := Vector3(-sin(p.model_yaw), 0, -cos(p.model_yaw))
		_breath.global_position = pos + Vector3(0, 1.55, 0) + fw * 0.25
		_breath.direction = fw + Vector3(0, 0.3, 0); _breath.restart(); _breath.emitting = true

func _print_tex() -> ImageTexture:
	var img := Image.create(32, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 32:
			var u := (x - 15.5) / 15.5
			var a1 := 1.0 - (u * u + pow((y - 20.0) / 19.0, 2.0))   # Ballen
			var a2 := 1.0 - (u * u * 1.5 + pow((y - 50.0) / 12.0, 2.0))   # Ferse
			var a := clampf(maxf(a1, a2) * 3.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

func _season_fx(dt: float, p) -> void:
	var si: int = world.seasons.index()
	var cam := get_viewport().get_camera_3d()
	var want := si if si in [0, 2] else -1
	if want != _fall_s:   # Farben je Jahreszeit: Herbst Rost/Rot/Gold, Frühling Rosa/Weiß
		_fall_s = want; _fall.emitting = want >= 0
		var g := Gradient.new()
		if want == 2: g.set_color(0, Color(0.85, 0.35, 0.08)); g.set_color(1, Color(0.62, 0.16, 0.08)); g.add_point(0.5, Color(0.95, 0.68, 0.15))   # erst Enden setzen, dann Mitte (add_point verschiebt die Indizes)
		else: g.set_color(0, Color(0.93, 0.48, 0.64)); g.set_color(1, Color(0.97, 0.68, 0.79))   # Kirschblüten-Rosa (hell wirkte im Sonnenlicht wie Schnee)
		_fall.color_initial_ramp = g
		_fall.amount = 110 if want == 2 else 30
		_fall.scale_amount_min = 0.7 if want == 2 else 0.45; _fall.scale_amount_max = 1.3 if want == 2 else 0.75
	if cam and _fall.emitting: _fall.global_position = cam.global_position + Vector3(0, 5, 0) - cam.global_transform.basis.z * 6.0
	var ff_on: bool = si == 1 and not world.is_day() and not p.swimming
	if _ff.emitting != ff_on: _ff.emitting = ff_on
	if ff_on: _ff.global_position = p.global_position + Vector3(0, 0.9, 0)
	var fly: bool = si == 1 and world.is_day() and not p.swimming
	_bt2 += dt
	for k in _bfly.size():
		var b := _bfly[k]
		if not fly: b.visible = false; _bst[k]["new"] = true; continue
		_butterfly(b, _bst[k], p, dt)

## Flug wie echt: von Blume zu Blume (Ziele nahe beim Spieler), zittriger Kurs, ~9 Flügelschläge/s,
## zwischendurch Gleiten und Rasten am Boden mit langsam geöffneten Flügeln.
func _butterfly(b: Node3D, st: Dictionary, p, dt: float) -> void:
	b.visible = true
	var pp: Vector3 = p.global_position
	if st["new"] or b.global_position.distance_to(pp) > 14.0:   # neu oder abgehängt: am Rand des Blickfelds neu auftauchen
		var a := randf() * TAU; var r := randf_range(3.0, 7.0)
		var q := pp + Vector3(cos(a) * r, 0, sin(a) * r); q.y = world.h(q.x, q.z) + randf_range(0.6, 1.4)
		b.global_position = q; st["base"] = q; st["tgt"] = q; st["rest"] = 0.0; st["vel"] = Vector3.ZERO; st["new"] = false
	var pos: Vector3 = st.get("base", b.global_position)   # Flugbahn ohne das Auf und Ab der Flügelschläge
	var resting: bool = st["rest"] > 0.0
	if resting:
		st["rest"] -= dt
		var open := 0.5 + 0.5 * sin(_bt2 * 1.6 + float(b.get_meta("ph")))   # langsames Öffnen/Schließen beim Sonnen
		b.get_node("W-1").rotation.z = -1.35 + open * 1.25; b.get_node("W1").rotation.z = 1.35 - open * 1.25
		return
	var tgt: Vector3 = st["tgt"]
	var near := 0.12 if st.get("flower", false) else 0.35
	if pos.distance_to(tgt) < near:   # angekommen: auf der Blüte sitzen (oder kurz am Boden) – sonst weiter
		if st.get("flower", false):
			st["base"] = tgt; b.global_position = tgt; b.rotation.x = 0.0; st["rest"] = randf_range(2.5, 6.0)
		elif pos.y - world.h(pos.x, pos.z) < 0.25 and randf() < 0.3: st["rest"] = randf_range(1.0, 2.5)
		st["flower"] = false
		var fl: Vector3 = world.flower_near(pp, 7.0) if randf() < 0.6 else Vector3.INF
		if fl != Vector3.INF:
			tgt = fl + Vector3(0, 0.02, 0); st["flower"] = true
		else:
			var a := randf() * TAU; var r := randf_range(1.5, 6.0)
			tgt = pp + Vector3(cos(a) * r, 0, sin(a) * r)
			tgt.y = world.h(tgt.x, tgt.z) + (0.12 if randf() < 0.3 else randf_range(0.7, 1.8))   # Landeplatz oder Flughöhe
		if tgt.y < world.WATER_H + 0.3: tgt.y = world.WATER_H + 1.0
		st["tgt"] = tgt
	var ph: float = b.get_meta("ph")
	var dist := pos.distance_to(tgt)
	var calm := clampf(dist / 1.2, 0.15, 1.0)   # Landeanflug: langsamer und ruhiger
	var want := (tgt - pos).normalized() * 1.3 * maxf(calm, 0.35)
	want += Vector3(sin(_bt2 * 3.1 + ph) * 0.9, sin(_bt2 * 4.7 + ph * 2.0) * 0.7, cos(_bt2 * 2.6 + ph) * 0.9) * calm   # zittriger Falterkurs
	var vel: Vector3 = st["vel"]; vel = vel.lerp(want, clampf(dt * 3.0, 0.0, 1.0)); st["vel"] = vel
	var np := pos + vel * dt
	np.y = maxf(np.y, world.h(np.x, np.z) + (0.02 if st.get("flower", false) and dist < 0.5 else 0.1))
	st["base"] = np
	var hv := Vector2(vel.x, vel.z)
	if hv.length() > 0.05: b.rotation.y = lerp_angle(b.rotation.y, atan2(vel.x, vel.z), clampf(dt * 6.0, 0.0, 1.0))
	b.rotation.x = -0.25   # Körper leicht nach oben geneigt
	var glide := sin(_bt2 * 0.7 + ph) > 0.88   # kurze Gleitphasen (~15 % der Zeit)
	st["flap"] += dt * (TAU * 9.0 if not glide else 0.0)
	var f: float = st["flap"]
	var ang := 0.45 + 0.85 * sin(f) if not glide else 0.25   # Schlag von leicht unten (-0.4) bis fast senkrecht (1.3)
	b.get_node("W-1").rotation.z = -ang; b.get_node("W1").rotation.z = ang
	b.global_position = np + Vector3(0, 0.012 * sin(f + 1.2) if not glide else 0.0, 0)

func _leaf_tex() -> ImageTexture:   # Blattform (spitz, Mittelrippe), weiß – Farbe kommt aus den Partikeln
	var img := Image.create(32, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 32:
			var u := (x - 15.5) / 15.5; var v := (y - 11.5) / 11.5
			var a := 1.0 if v * v < pow(1.0 - absf(u), 1.3) * 0.95 else 0.0
			var rib := 0.82 if absf(v) < 0.08 else 1.0
			img.set_pixel(x, y, Color(rib, rib, rib, a))
	return ImageTexture.create_from_image(img)

## Flügeltextur je Art (rechter Flügel; u = vom Körper nach außen, v = vorn nach hinten): Vorder- und Hinterflügel, Adern, Zeichnung
func _wing_tex(kind: int) -> ImageTexture:
	const N := 64
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var base: Color = [Color(0.72, 0.18, 0.1), Color(0.98, 0.9, 0.25), Color(0.96, 0.95, 0.9), Color(0.45, 0.66, 0.98), Color(0.93, 0.48, 0.12), Color(0.1, 0.09, 0.09)][kind % 6]
	for y in N:
		for x in N:
			var u := (x + 0.5) / N; var v := (y + 0.5) / N
			# Vorderflügel: Dreieck mit runder Spitze nach vorn-außen; Hinterflügel: rundlicher Lappen hinten
			var fw := Vector2((u - 0.05) / 0.95, (v - 0.05) / 0.6)
			var inf := fw.x > 0.0 and fw.y > 0.0 and fw.y < 1.0 and fw.length() < 1.05 and fw.y < 0.2 + fw.x * 1.4
			var hc := Vector2((u - 0.33) / 0.42, (v - 0.68) / 0.33)
			var inh := hc.length() < 1.0 and u > 0.03
			if not (inf or inh): img.set_pixel(x, y, Color(0, 0, 0, 0)); continue
			var c := base
			var edge := (fw.length() > 0.9 and inf and not inh) or (hc.length() > 0.86 and inh and not inf)
			match kind % 6:
				0:   # Tagpfauenauge: rotbraun, Augenflecken auf Vorder- und Hinterflügel
					for eye in [[Vector2(0.72, 0.2), 0.14], [Vector2(0.42, 0.75), 0.13]]:
						var d := Vector2(u, v).distance_to(eye[0]) / float(eye[1])
						if d < 1.0: c = Color(0.08, 0.08, 0.1) if d < 0.35 else (Color(0.35, 0.5, 0.95) if d < 0.6 else (Color(0.95, 0.85, 0.5) if d < 0.85 else Color(0.25, 0.1, 0.08)))
					if edge: c = Color(0.25, 0.15, 0.1)
				1:   # Zitronenfalter: gelb, kleiner oranger Punkt
					if Vector2(u, v).distance_to(Vector2(0.5, 0.35)) < 0.05: c = Color(0.95, 0.5, 0.1)
				2:   # Kohlweißling: cremeweiß, schwarze Spitze, schwarzer Punkt
					if inf and fw.length() > 0.75 and fw.y < 0.6: c = Color(0.12, 0.12, 0.12)
					if Vector2(u, v).distance_to(Vector2(0.55, 0.38)) < 0.055: c = Color(0.12, 0.12, 0.12)
				3:   # Bläuling: blau, weißer Saum
					c = c.lerp(Color(0.25, 0.4, 0.85), clampf(1.0 - u, 0.0, 1.0) * 0.5)
					if edge: c = Color(0.95, 0.95, 0.97)
				4:   # Kleiner Fuchs: orange, schwarze Flecken, dunkler Rand mit blauen Tupfen
					for sp in [Vector2(0.35, 0.18), Vector2(0.55, 0.12), Vector2(0.45, 0.35)]:
						if Vector2(u, v).distance_to(sp) < 0.06: c = Color(0.1, 0.08, 0.06)
					if edge: c = Color(0.35, 0.55, 0.95) if int((u + v) * 14.0) % 3 == 0 else Color(0.12, 0.1, 0.08)
				5:   # Admiral: schwarz, rote Binde, weiße Flecken an der Spitze
					if inf and absf(fw.x - fw.y * 0.4 - 0.45) < 0.09: c = Color(0.85, 0.2, 0.1)
					if inh and hc.length() > 0.7 and hc.y > 0.0: c = Color(0.85, 0.2, 0.1)
					for sp in [Vector2(0.8, 0.1), Vector2(0.9, 0.2), Vector2(0.68, 0.07)]:
						if Vector2(u, v).distance_to(sp) < 0.045: c = Color(0.95, 0.95, 0.95)
			var vein := absf(fposmod(atan2(v - 0.45, u) * 3.0, 1.0) - 0.5) < 0.04 and u > 0.12   # feine Adern
			if vein: c = c.darkened(0.25)
			c = c.darkened(clampf(0.35 - u, 0.0, 0.35))   # Flügelansatz dunkler (Behaarung)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _glow_tex() -> ImageTexture:   # weicher Leuchtpunkt
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var r := Vector2(x - 7.5, y - 7.5).length() / 7.5
			var a := clampf(1.0 - r, 0.0, 1.0); a = a * a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

## Tierspuren: jedes Tier in 30 m Umkreis hinterlässt im Schnee Pfotenabdrücke (paarweise versetzt), die nach ~40 s verblassen
func _animal_tracks(dt: float, p, snow: float) -> void:
	_pool_tick(_paws, dt, snow)
	if snow < 0.6 or world.creatures == null: return
	var pp: Vector3 = p.global_position
	for c in world.creatures.list:
		if not is_instance_valid(c) or not c.visible: continue
		var cp: Vector3 = c.global_position
		if cp.distance_squared_to(pp) > 900.0 or cp.y < world.WATER_H: continue
		var lt: Vector3 = c.get_meta("_tr", cp)
		var mv := Vector2(cp.x - lt.x, cp.z - lt.z)
		if not c.has_meta("_tr"): c.set_meta("_tr", cp); continue
		if mv.length() >= 0.45:
			var dir := mv.normalized(); var sd := Vector2(-dir.y, dir.x)
			for side in [-1.0, 1.0]:   # linke und rechte Pfote
				var q := Vector3(cp.x + sd.x * side * 0.09 + dir.x * side * 0.12, 0, cp.z + sd.y * side * 0.09 + dir.y * side * 0.12)
				q.y = world.h(q.x, q.z) + 0.025
				_pool_put(_paws, Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)), q))
			c.set_meta("_tr", cp)

func _paw_tex() -> ImageTexture:   # Ballen + vier Zehen
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var blobs := [[Vector2(16, 20), 6.5], [Vector2(9, 10), 3.2], [Vector2(14, 7), 3.2], [Vector2(19, 7), 3.2], [Vector2(24, 10), 3.2]]
	for y in 32:
		for x in 32:
			var a := 0.0
			for b in blobs: a = maxf(a, clampf(1.0 - Vector2(x, y).distance_to(b[0]) / float(b[1]), 0.0, 1.0))
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a * 2.2, 0.0, 0.8)))
	return ImageTexture.create_from_image(img)

## Abdruck-Puffer: eine MultiMesh (Welt-Koordinaten), Alpha je Abdruck über die Instanzfarbe, verblasst nach 25–40 s
func _pool(mesh: Mesh, n: int) -> Dictionary:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh; mm.instance_count = n
	var hide := Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -1000, 0))
	for k in n: mm.set_instance_transform(k, hide); mm.set_instance_color(k, Color(1, 1, 1, 0))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true; mi.custom_aabb = AABB(Vector3(-4000, -100, -4000), Vector3(8000, 600, 8000)); add_child(mi)
	var age := PackedFloat32Array(); age.resize(n); age.fill(999.0)
	return {"mm": mm, "age": age, "i": 0, "n": n}

func _pool_put(pl: Dictionary, xf: Transform3D) -> void:
	var i: int = pl["i"]
	(pl["mm"] as MultiMesh).set_instance_transform(i, xf); (pl["mm"] as MultiMesh).set_instance_color(i, Color(1, 1, 1, 1))
	pl["age"][i] = 0.0; pl["i"] = (i + 1) % int(pl["n"])

func _pool_tick(pl: Dictionary, dt: float, snow: float) -> void:
	var mm: MultiMesh = pl["mm"]; var age: PackedFloat32Array = pl["age"]
	for k in int(pl["n"]):
		if age[k] > 60.0: continue
		age[k] += dt
		var a := clampf(1.0 - (age[k] - 25.0) / 15.0, 0.0, 1.0) * snow
		mm.set_instance_color(k, Color(1, 1, 1, a))
		if a <= 0.01: age[k] = 999.0; mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -1000, 0)))
	pl["age"] = age
