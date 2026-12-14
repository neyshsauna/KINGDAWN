extends CanvasLayer
## Startgebiet wählen wie bei ARK, aber live: die Kamera fliegt über die echte Welt zum gewählten Gebiet.
## „Hier beginnen“ → Erwachen: eine Lichtkugel (die Seele) stürzt im Bogen vom Himmel in den liegenden Körper,
## Lichtring und Blitz, der Held steht auf. Dasselbe Erwachen gibt es nach dem Tod (am Bett oder neu wählen).
## Ohne Ortsnamen: angezeigt werden nur Schwierigkeit und was in der Nähe ist.

const DIRS := [["NORD", -PI * 0.5], ["NORDOST", -PI * 0.25], ["OST", 0.0], ["SÜDOST", PI * 0.25],
	["SÜD", PI * 0.5], ["SÜDWEST", PI * 0.75], ["WEST", PI], ["NORDWEST", -PI * 0.75]]
const DCOL := {"LEICHT": Color(0.36, 0.8, 0.45), "MITTEL": Color(0.95, 0.7, 0.25), "SCHWER": Color(0.92, 0.33, 0.27)}

var world
var cam: Camera3D
var at := Vector3.ZERO
var _sel := -1
var _spots := {}
var _root: Control
var _title: Label; var _diff: Label; var _info: Label; var _go: Button
var _btns: Array[Button] = []
var _done: Callable
var busy := false

func setup(w) -> void:
	world = w; layer = 25; process_mode = Node.PROCESS_MODE_ALWAYS

func _u() -> float: return clampf(get_viewport().get_visible_rect().size.y / 720.0, 0.8, 2.0)

## Kamera übernehmen (Flugmodus: weite Sicht, wenig Nebel) und HUD/Spieler ausblenden
func _take(on: bool) -> void:
	world.title._hud(not on)
	world.player.set_physics_process(not on)
	world.fly_mode(on)
	if on:
		if cam == null:
			cam = Camera3D.new(); cam.fov = 55.0; cam.far = 1500.0; world.add_child(cam)
		cam.current = true
	else:
		world.cam.current = true
		if cam: cam.queue_free(); cam = null

## Gebiet wählen. mode "neu" (neue Welt) oder "tod" (neu beginnen nach dem Tod). done(p: Vector3) nach dem Erwachen.
func open(mode: String, done: Callable) -> void:
	_done = done; _sel = -1; busy = false
	_take(true)
	world.player.visible = false
	cam.global_position = Vector3(-world.SIZE * 0.3, 85, world.SIZE * 0.36); at = Vector3(0, 0, -world.SIZE * 0.05); cam.look_at(at)
	_build_ui(mode)
	_fly(Vector3(-world.SIZE * 0.16, 70, world.SIZE * 0.26), Vector3(world.SIZE * 0.05, 0, -world.SIZE * 0.08), 5.0, 0.0)

func _build_ui(mode: String) -> void:
	var UT = load("res://scripts/ui_theme.gd")
	var u := _u()
	var vs := get_viewport().get_visible_rect().size
	if _root: _root.queue_free()
	_root = Control.new(); _root.set_anchors_preset(Control.PRESET_FULL_RECT); _root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_root)
	# oben: Frage
	var head: Label = UT.title_label("Wo beginnt deine Geschichte?" if mode == "neu" else "Wo willst du neu beginnen?", int(30 * u), UT.TEXT)
	head.position = Vector2(vs.x * 0.04, vs.y * 0.06); head.add_theme_constant_override("outline_size", int(8 * u)); head.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_root.add_child(head)
	# rechts: Kompass mit 8 Gebieten + Zufällig in der Mitte
	var r := 118.0 * u
	var cc := Vector2(vs.x - r - 70.0 * u, vs.y * 0.5 - 20.0 * u)
	var disc := Panel.new(); disc.size = Vector2(r * 2.0 + 110 * u, r * 2.0 + 70 * u); disc.position = cc - disc.size * 0.5
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.06, 0.08, 0.12, 0.55); sb.set_corner_radius_all(int(r)); disc.add_theme_stylebox_override("panel", sb)
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(disc)
	_btns.clear()
	for i in DIRS.size():
		var b := _btn(DIRS[i][0], int(15 * u), Vector2(104, 40) * u)
		var a: float = DIRS[i][1]
		b.position = cc + Vector2(cos(a), sin(a)) * r - b.custom_minimum_size * 0.5
		b.pressed.connect(func(): select(i))
		_root.add_child(b); _btns.append(b)
	var rnd := _btn("ZUFALL", int(14 * u), Vector2(84, 40) * u); rnd.position = cc - rnd.custom_minimum_size * 0.5
	rnd.pressed.connect(func(): select(randi() % DIRS.size())); _root.add_child(rnd)
	# unten links: Gebiet, Schwierigkeit, Umgebung, Start
	var box := VBoxContainer.new(); box.position = Vector2(vs.x * 0.04, vs.y * 0.62); box.add_theme_constant_override("separation", int(6 * u)); _root.add_child(box)
	_title = UT.title_label("", int(44 * u), UT.TEXT); _title.add_theme_constant_override("outline_size", int(10 * u)); _title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75)); box.add_child(_title)
	_diff = _lbl(int(20 * u), UT.GOLD); box.add_child(_diff)
	_info = _lbl(int(17 * u), UT.TEXT); box.add_child(_info)
	_go = _btn("Hier beginnen", int(20 * u), Vector2(260, 56) * u); _go.disabled = true; _go.theme_type_variation = "PrimaryButton"; _go.pressed.connect(_begin)
	box.add_child(_go)
	_title.text = ""; _diff.text = ""; _info.text = "Wähle ein Gebiet."

func _lbl(sz: int, col: Color) -> Label:
	var UT = load("res://scripts/ui_theme.gd")
	var l := Label.new(); l.add_theme_font_override("font", UT.font_bold()); l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col); l.add_theme_constant_override("outline_size", 8); l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	return l

func _btn(t: String, sz: int, mn: Vector2) -> Button:
	var b := Button.new(); b.text = t; b.custom_minimum_size = mn; b.add_theme_font_size_override("font_size", sz)
	return b

func spot(i: int) -> Vector3:
	if not _spots.has(i): _spots[i] = world.region_spot(DIRS[i][1])
	return _spots[i]

func select(i: int) -> void:
	if busy: return
	_sel = i
	for k in _btns.size(): _btns[k].modulate = Color(0.75, 0.86, 1.0) if k == i else Color.WHITE
	var p := spot(i)
	var dz := []
	for k in DIRS.size(): dz.append([world.region_danger(spot(k)), k])
	dz.sort_custom(func(a, b): return a[0] < b[0])
	var rank := 0
	for k in dz.size(): if dz[k][1] == i: rank = k
	var inf: Array = world.region_info(p, rank)
	_title.text = tr(DIRS[i][0]); _diff.text = tr(inf[0]); _diff.add_theme_color_override("font_color", DCOL.get(inf[0], Color.WHITE))
	_info.text = inf[1]; _go.disabled = false
	var out := Vector3(p.x, 0, p.z).normalized(); var side := out.cross(Vector3.UP)
	_fly(p + out * 46.0 + side * 16.0 + Vector3(0, 30, 0), p + Vector3(0, 3, 0), 3.2, 24.0)

var _tw: Tween
## Kamera im Bogen fliegen (quadratische Bezierkurve), Blickpunkt gleitet mit
func _fly(to: Vector3, look: Vector3, dur: float, arc: float) -> Tween:
	if _tw: _tw.kill()
	var a0 := cam.global_position; var l0 := at
	var mid := (a0 + to) * 0.5 + Vector3(0, arc, 0)
	_tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tw.tween_method(func(t: float):
		if not is_instance_valid(cam): return
		cam.global_position = a0.lerp(mid, t).lerp(mid.lerp(to, t), t); at = l0.lerp(look, t); cam.look_at(at), 0.0, 1.0, dur)
	return _tw

func _begin() -> void:
	if _sel < 0 or busy: return
	var p := spot(_sel)
	if _root: _root.queue_free(); _root = null
	await awaken(p, true)

## Erwachen an p. from_sky: Kamera ist schon in der Luft (Startwahl); sonst fliegt sie erst hoch über p.
func awaken(p: Vector3, from_sky: bool) -> void:
	busy = true
	if not from_sky:
		_take(true)
		cam.global_position = p + Vector3(8, 40, 26); at = p; cam.look_at(at)
	var pl = world.player
	world.clear_area(p, 9.0)   # freier Platz: keine Bäume im Bild beim Herunterfliegen
	# Körper liegt am Boden (Ende der Sterbe-Animation)
	pl.global_position = Vector3(p.x, world.h(p.x, p.z) + 0.05, p.z); pl.velocity = Vector3.ZERO
	pl.visible = true
	var ap: AnimationPlayer = pl.model.anim
	pl.model.cur = ""; pl.model.play("Death01", 0.0)
	var an: String = ap.current_animation   # echter Name in der Animations-Bibliothek
	ap.seek(ap.current_animation_length, true); ap.pause()
	var chest: Vector3 = pl.global_position + Vector3(0, 0.35, 0)
	# Seele: leuchtende Kugel mit Lichtschweif
	var soul := Node3D.new(); world.add_child(soul)
	var orb := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.55; sm.height = 1.1; orb.mesh = sm
	var om := StandardMaterial3D.new(); om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; om.albedo_color = Color(1.0, 0.92, 0.65)
	om.emission_enabled = true; om.emission = Color(1.0, 0.8, 0.4); om.emission_energy_multiplier = 6.0; orb.material_override = om; soul.add_child(orb)
	var li := OmniLight3D.new(); li.light_color = Color(1.0, 0.82, 0.5); li.light_energy = 8.0; li.omni_range = 16.0; soul.add_child(li)
	var tr_ := _trail(); soul.add_child(tr_)
	var s0: Vector3 = chest + Vector3(0, 26, 0) + (cam.global_position - chest).normalized() * 6.0   # hoch über dem Körper
	soul.global_position = s0
	world.sound.play("zap", cam.global_position, -6.0, 0.5)
	# Sturz im Bogen (zwei Windungen), Kamera jagt hinterher
	var side := (s0 - chest).cross(Vector3.UP).normalized()
	var cam0: Vector3 = cam.global_position
	var camend: Vector3 = chest + Vector3(3.4, 0, 4.8)
	camend.y = maxf(world.h(camend.x, camend.z) + 1.5, chest.y + 1.4)
	var tw := create_tween()
	tw.tween_method(func(t: float):
		var e := t * t * (3.0 - 2.0 * t)
		var spiral := side.rotated(Vector3.UP, t * TAU * 2.0) * sin(t * PI) * 7.0
		soul.global_position = s0.lerp(chest, e * e) + spiral + Vector3(0, sin(t * PI) * 6.0, 0)
		if is_instance_valid(cam):
			var cmid: Vector3 = chest + Vector3(4.0, 16.0, 5.5)   # erst über den Körper, dann hinunter (nicht durch Baumkronen)
			var cp: Vector3 = cam0.lerp(cmid, e).lerp(cmid.lerp(camend, e), e)
			cp.y = maxf(cp.y, world.h(cp.x, cp.z) + 1.2)   # nie durch den Boden
			cam.global_position = cp
			at = chest.lerp(soul.global_position, 0.45 * (1.0 - e))   # Körper im Bild, die Seele fällt hinein
			cam.look_at(at), 0.0, 1.0, 2.8)
	await tw.finished
	# Einschlag: Lichtring, Blitz, kurz Zeitlupe
	soul.queue_free()
	_ring(chest - Vector3(0, 0.3, 0))
	_flash()
	world.sound.play("thunder1", chest, -8.0, 0.75)
	var g0: float = world.env.glow_intensity
	world.env.glow_intensity = 2.2
	Engine.time_scale = 0.35
	await get_tree().create_timer(0.35, true, false, true).timeout
	Engine.time_scale = 1.0
	var gt := create_tween(); gt.tween_property(world.env, "glow_intensity", g0, 1.2)
	# Aufstehen: Sterbe-Animation rückwärts
	if an != "": ap.play(an, 0.0, -1.3, true)
	await get_tree().create_timer(ap.current_animation_length / 1.3 * 0.95).timeout
	pl.model.cur = ""; pl.model.play("Idle", 0.25)
	# Kamera geht hinter den Helden, dann übernimmt die normale Kamera
	var back: Vector3 = pl.global_position + Vector3(sin(pl.model_yaw), 0, cos(pl.model_yaw)) * 3.6 + Vector3(0, 2.0, 0)
	await _fly(back, pl.global_position + Vector3(0, 1.4, 0), 1.1, 0.4).finished
	_take(false)
	busy = false
	if _done.is_valid(): _done.call(p)

## Funkenschweif hinter der Seele
func _trail() -> GPUParticles3D:
	var pt := GPUParticles3D.new(); pt.amount = 90; pt.lifetime = 0.9; pt.local_coords = false
	var pm := ParticleProcessMaterial.new(); pm.direction = Vector3(0, 1, 0); pm.spread = 180.0; pm.initial_velocity_min = 0.2; pm.initial_velocity_max = 1.2
	pm.gravity = Vector3(0, 0.6, 0); pm.scale_min = 0.4; pm.scale_max = 1.0
	var cr := Curve.new(); cr.add_point(Vector2(0, 1)); cr.add_point(Vector2(1, 0)); var ct := CurveTexture.new(); ct.curve = cr; pm.scale_curve = ct
	pm.color = Color(1.0, 0.85, 0.5)
	pt.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(0.22, 0.22)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.vertex_color_use_as_albedo = true; m.albedo_color = Color(1, 0.85, 0.5)
	q.material = m; pt.draw_pass_1 = q
	return pt

## flacher Lichtring, der sich am Boden ausbreitet
func _ring(p: Vector3) -> void:
	var r := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 0.9; tm.outer_radius = 1.0; r.mesh = tm
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_color = Color(1.0, 0.85, 0.5, 1.0); r.material_override = m
	world.add_child(r); r.global_position = p + Vector3(0, 0.15, 0); r.scale = Vector3(0.3, 0.3, 0.3)
	var tw := create_tween().set_parallel()
	tw.tween_property(r, "scale", Vector3(9, 1, 9), 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, 1.0)
	tw.chain().tween_callback(r.queue_free)

func _flash() -> void:
	var f := ColorRect.new(); f.color = Color(0.92, 0.95, 1.0, 0.0); f.set_anchors_preset(Control.PRESET_FULL_RECT); f.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(f)
	var tw := create_tween()
	tw.tween_property(f, "color:a", 0.85, 0.08); tw.tween_property(f, "color:a", 0.0, 0.9); tw.tween_callback(f.queue_free)

## Nach dem Tod: am Bett aufwachen (wenn vorhanden) oder ein Gebiet neu wählen
func death_menu(bed: Vector3, done: Callable) -> void:
	var UT = load("res://scripts/ui_theme.gd")
	var u := _u()
	if _root: _root.queue_free()
	_root = Control.new(); _root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(_root)
	var bg := ColorRect.new(); bg.color = Color(0.12, 0.0, 0.0, 0.55); bg.set_anchors_preset(Control.PRESET_FULL_RECT); _root.add_child(bg)
	var cc := CenterContainer.new(); cc.set_anchors_preset(Control.PRESET_FULL_RECT); _root.add_child(cc)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", int(14 * u)); cc.add_child(v)
	var t: Label = UT.title_label("Du bist gefallen", int(52 * u), Color(0.92, 0.4, 0.32)); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
	if bed != Vector3.INF:
		var d: float = bed.distance_to(world.player.global_position)
		var b1 := _btn(tr("Am Bett aufwachen") + "  ·  %d m" % int(d), int(20 * u), Vector2(440, 64) * u); b1.theme_type_variation = "PrimaryButton"; v.add_child(b1)
		b1.pressed.connect(func(): _root.queue_free(); _root = null; await awaken(bed, false); done.call(bed))
	var b2 := _btn("Neu beginnen – Gebiet wählen", int(20 * u), Vector2(440, 64) * u); v.add_child(b2)
	b2.pressed.connect(func(): _root.queue_free(); _root = null; open("tod", done))
	(v.get_child(1) as Button).grab_focus()
