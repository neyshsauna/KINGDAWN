extends Node3D
## Jahreszeiten-Details (Nutzer 19./20.12.): Fußspuren im Schnee, Atem in der Kälte,
## fallendes Laub im Herbst, Blütenblätter im Frühling, Schmetterlinge an Sommertagen.

var world   # main.gd
const N := 48            # Spuren im Umlauf (Ring-Puffer, keine neuen Knoten zur Laufzeit)
var _prints: Array[MeshInstance3D] = []
var _age := PackedFloat32Array()
var _i := 0
var _last := Vector3.INF
var _left := false
var _breath: CPUParticles3D
var _bt := 0.0
var _fall: CPUParticles3D   # Laub (Herbst) bzw. Blütenblätter (Frühling) um die Kamera
var _fall_s := -1
var _bfly: Array[Node3D] = []
var _bt2 := 0.0

func setup(w) -> void:
	world = w
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.albedo_color = Color(0.4, 0.45, 0.56, 0.6)
	mat.albedo_texture = _print_tex()   # weicher Stiefelabdruck (Ballen + Ferse) statt Rechteck
	mat.roughness = 1.0; mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var q := QuadMesh.new(); q.size = Vector2(0.15, 0.27); q.orientation = PlaneMesh.FACE_Y; q.material = mat
	for k in N:
		var m := MeshInstance3D.new(); m.mesh = q; m.visible = false
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); _prints.append(m)
	_age.resize(N)
	_breath = CPUParticles3D.new(); _breath.emitting = false; _breath.one_shot = true; _breath.amount = 6; _breath.lifetime = 1.4
	_breath.explosiveness = 0.6; _breath.direction = Vector3(0, 0.3, -1); _breath.spread = 18.0
	_breath.initial_velocity_min = 0.25; _breath.initial_velocity_max = 0.45; _breath.gravity = Vector3(0, 0.12, 0)
	_breath.scale_amount_min = 0.08; _breath.scale_amount_max = 0.16
	var curve := Curve.new(); curve.add_point(Vector2(0, 0.4)); curve.add_point(Vector2(1, 1.6)); _breath.scale_amount_curve = curve
	var bm := StandardMaterial3D.new(); bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; bm.vertex_color_use_as_albedo = true
	var sm := SphereMesh.new(); sm.radius = 0.5; sm.height = 1.0; sm.radial_segments = 6; sm.rings = 3; sm.material = bm
	_breath.mesh = sm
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
	lq.material = lm; _fall.mesh = lq
	add_child(_fall)
	var wm := StandardMaterial3D.new(); wm.cull_mode = BaseMaterial3D.CULL_DISABLED; wm.albedo_texture = _wing_tex(); wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	wm.vertex_color_use_as_albedo = false
	for k in 6:   # Schmetterlinge: zwei Flügel, flattern über die Wiese nahe beim Spieler
		var b := Node3D.new(); b.visible = false; add_child(b)
		var col: Color = [Color(1.0, 0.62, 0.15), Color(0.95, 0.95, 0.85), Color(0.45, 0.6, 1.0), Color(1.0, 0.85, 0.2), Color(0.9, 0.35, 0.25), Color(0.95, 0.95, 0.85)][k]
		var m2 := wm.duplicate() as StandardMaterial3D; m2.albedo_color = col
		for sd in [-1.0, 1.0]:
			var wq := MeshInstance3D.new(); var qq := QuadMesh.new(); qq.size = Vector2(0.14, 0.12); qq.center_offset = Vector3(sd * 0.07, 0, 0); qq.material = m2
			var pv := Node3D.new(); pv.name = "W" + str(int(sd)); b.add_child(pv)   # Gelenk am Körper: dreht um die Längsachse = Flügelschlag
			wq.mesh = qq; wq.rotation.x = -PI / 2; wq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pv.add_child(wq)
		b.set_meta("ph", k * 1.7); _bfly.append(b)

func _process(dt: float) -> void:
	var p = world.player
	if p == null or world.seasons == null: return
	var snow: float = world.seasons.snow
	_season_fx(dt, p)
	for k in N:   # verblassen
		if _prints[k].visible:
			_age[k] += dt
			var a := clampf(1.0 - (_age[k] - 25.0) / 15.0, 0.0, 1.0) * snow
			if a <= 0.01: _prints[k].visible = false
			else: _prints[k].transparency = 1.0 - a
	if snow < 0.6 or p.swimming or not p.is_on_floor(): _last = Vector3.INF; return
	var pos: Vector3 = p.global_position
	if _last == Vector3.INF: _last = pos
	var mv := Vector2(pos.x - _last.x, pos.z - _last.z)
	if mv.length() >= 0.62:
		var dir := mv.normalized(); var side := Vector2(-dir.y, dir.x) * (0.11 if _left else -0.11); _left = not _left
		var q := Vector3(pos.x + side.x, 0, pos.z + side.y); q.y = world.h(q.x, q.z) + 0.03
		var m := _prints[_i]; m.visible = true; m.transparency = 0.0; _age[_i] = 0.0
		m.global_transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)), q)
		_i = (_i + 1) % N; _last = pos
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
		else: g.set_color(0, Color(1.0, 0.8, 0.88)); g.set_color(1, Color(1.0, 0.95, 0.96))
		_fall.color_initial_ramp = g
		_fall.amount = 110 if want == 2 else 70
	if cam and _fall.emitting: _fall.global_position = cam.global_position + Vector3(0, 5, 0) - cam.global_transform.basis.z * 6.0
	var fly: bool = si == 1 and world.is_day() and not p.swimming
	_bt2 += dt
	for k in _bfly.size():
		var b := _bfly[k]
		if not fly: b.visible = false; continue
		var ph: float = b.get_meta("ph")
		var c: Vector3 = p.global_position + Vector3(sin(_bt2 * 0.13 + ph) * 3.5 + sin(_bt2 * 0.41 + ph * 2.0) * 1.2, 0, cos(_bt2 * 0.11 + ph * 1.3) * 3.5 + cos(_bt2 * 0.37 + ph) * 1.2)
		c.y = world.h(c.x, c.z) + 0.85 + 0.3 * sin(_bt2 * 1.3 + ph)   # über den Grashalmen
		if c.y < world.WATER_H + 0.2: b.visible = false; continue
		var prev := b.global_position
		b.visible = true; b.global_position = c
		var mv := c - prev
		if mv.length() > 0.001: b.rotation.y = atan2(mv.x, mv.z)
		var flap := sin(_bt2 * 24.0 + ph * 5.0) * 1.1
		b.get_node("W-1").rotation.z = flap; b.get_node("W1").rotation.z = -flap

func _leaf_tex() -> ImageTexture:   # Blattform (spitz, Mittelrippe), weiß – Farbe kommt aus den Partikeln
	var img := Image.create(32, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 32:
			var u := (x - 15.5) / 15.5; var v := (y - 11.5) / 11.5
			var a := 1.0 if v * v < pow(1.0 - absf(u), 1.3) * 0.95 else 0.0
			var rib := 0.82 if absf(v) < 0.08 else 1.0
			img.set_pixel(x, y, Color(rib, rib, rib, a))
	return ImageTexture.create_from_image(img)

func _wing_tex() -> ImageTexture:   # Flügel: runde Form, dunkler Rand, heller Punkt
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var u := (x - 15.5) / 15.5; var v := (y - 15.5) / 15.5
			var r := u * u + v * v * 1.3
			var a := 1.0 if r < 0.95 else 0.0
			var c := 1.0 if r < 0.6 else 0.25
			if (u - 0.1) * (u - 0.1) + (v + 0.2) * (v + 0.2) < 0.05: c = 1.6
			img.set_pixel(x, y, Color(c, c, c, a))
	return ImageTexture.create_from_image(img)
