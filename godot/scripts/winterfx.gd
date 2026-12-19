extends Node3D
## Winter-Details am Spieler (Nutzer 19.12.): Fußspuren im Schnee (verblassen nach ~40 s) und sichtbarer Atem in der Kälte.

var world   # main.gd
const N := 48            # Spuren im Umlauf (Ring-Puffer, keine neuen Knoten zur Laufzeit)
var _prints: Array[MeshInstance3D] = []
var _age := PackedFloat32Array()
var _i := 0
var _last := Vector3.INF
var _left := false
var _breath: CPUParticles3D
var _bt := 0.0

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

func _process(dt: float) -> void:
	var p = world.player
	if p == null or world.seasons == null: return
	var snow: float = world.seasons.snow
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
