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
			cam = Camera3D.new(); cam.fov = 42.0; cam.far = 1500.0; world.add_child(cam)
			var ca := CameraAttributesPractical.new()   # Kino-Look: Ferne weich, Gebiet scharf
			ca.dof_blur_far_enabled = true; ca.dof_blur_far_distance = 140.0; ca.dof_blur_far_transition = 260.0; ca.dof_blur_amount = 0.022
			cam.attributes = ca
		cam.current = true
	else:
		world.cam.current = true
		if cam: cam.queue_free(); cam = null
		_mark(Vector3.INF)

## Gebiet wählen. mode "neu" (neue Welt) oder "tod" (neu beginnen nach dem Tod). done(p: Vector3) nach dem Erwachen.
func open(mode: String, done: Callable) -> void:
	_done = done; _sel = -1; busy = false
	_take(true)
	world.player.visible = false
	if mode == "neu": world.tod = 0.33   # tief stehende Morgensonne: lange Schatten statt flachem Mittagslicht
	var e0 := Vector3(-world.SIZE * 0.40, 0, world.SIZE * 0.40)
	cam.global_position = _air(e0, 34.0); at = Vector3(0, world.h(0, 0) + 6.0, 0); cam.look_at(at)
	_build_ui(mode)
	_fly(_air(Vector3(-world.SIZE * 0.30, 0, world.SIZE * 0.31), 30.0), Vector3(world.SIZE * 0.05, world.h(0, 0) + 4.0, -world.SIZE * 0.05), 6.0, 0.0)

func _build_ui(mode: String) -> void:
	var UT = load("res://scripts/ui_theme.gd")
	var u := _u()
	var vs := get_viewport().get_visible_rect().size
	if _root: _root.queue_free()
	_root = Control.new(); _root.set_anchors_preset(Control.PRESET_FULL_RECT); _root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_root)
	# Abdunklung unten (Lesbarkeit), oben links leicht
	var g := Gradient.new(); g.set_color(0, Color(0.03, 0.05, 0.1, 0.0)); g.set_color(1, Color(0.03, 0.05, 0.1, 0.86))
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1); gt.width = 4; gt.height = 64
	var shade := TextureRect.new(); shade.texture = gt; shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.position = Vector2(0, vs.y * 0.56); shade.size = Vector2(vs.x, vs.y * 0.44); shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(shade)
	# oben: Frage mit Silberlinie
	var head: Label = UT.title_label("Wo beginnt deine Geschichte?" if mode == "neu" else "Wo willst du neu beginnen?", int(30 * u), UT.TEXT)
	head.position = Vector2(vs.x * 0.04, vs.y * 0.06); head.add_theme_constant_override("outline_size", int(8 * u)); head.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	_root.add_child(head)
	var dv := TextureRect.new(); dv.texture = UT.tex("divider"); dv.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; dv.size = Vector2(520 * u, 16 * u)
	dv.position = Vector2(vs.x * 0.04, vs.y * 0.06 + 50 * u); dv.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(dv)
	_diffs = []
	var dz := []
	for k in DIRS.size(): dz.append([world.region_danger(spot(k)), k])
	dz.sort_custom(func(a, b): return a[0] < b[0])
	for k in DIRS.size():
		var rank := 0
		for q in dz.size(): if dz[q][1] == k: rank = q
		_diffs.append(world.region_info(spot(k), rank))
	var cx := vs.x * 0.5
	var by := vs.y - 318.0 * u   # Oberkante des Wählers
	# Schwertbanner mit Gebietsname
	_ban = Control.new(); _ban.size = Vector2(400, 96) * u; _ban.position = Vector2(cx - _ban.size.x * 0.5, by); _ban.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(_ban)
	_ban.draw.connect(func():
		var w := _ban.size.x; var h := _ban.size.y; var n := 30.0 * u
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w - n, h * 0.5), Vector2(w, h), Vector2(0, h), Vector2(n, h * 0.5)])
		_ban.draw_colored_polygon(pts, Color(0.11, 0.25, 0.45, 0.92))
		var hi := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w - n * 0.5, h * 0.25), Vector2(n * 0.5, h * 0.25)])
		_ban.draw_colored_polygon(hi, Color(1, 1, 1, 0.06))
		pts.append(pts[0]); _ban.draw_polyline(pts, UT.GOLD, 2.0 * u, true)
		var in2 := PackedVector2Array(); for p in pts: in2.append(p.lerp(Vector2(w, h) * 0.5, 0.06))
		_ban.draw_polyline(in2, Color(UT.GOLD, 0.35), 1.0 * u, true))
	_title = UT.title_label("", int(50 * u), UT.TEXT); _title.add_theme_constant_override("outline_size", int(6 * u)); _title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; _title.size = _ban.size; _title.clip_text = true; _ban.add_child(_title)
	# Pfeile links/rechts
	_arrows = []
	for d in [-1, 1]:
		var b := Button.new(); b.custom_minimum_size = Vector2(68, 68) * u; b.size = b.custom_minimum_size; b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "disabled"]:
			var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.05, 0.08, 0.15, 0.9) if st != "hover" else Color(0.11, 0.25, 0.45, 0.95)
			sb.set_corner_radius_all(int(34 * u)); sb.set_border_width_all(int(2 * u)); sb.border_color = UT.GOLD
			b.add_theme_stylebox_override(st, sb)
		b.position = Vector2(cx + d * (_ban.size.x * 0.5 + 56 * u) - b.size.x * 0.5, by + (_ban.size.y - b.size.y) * 0.5)
		var dd: int = d
		b.draw.connect(func():
			var c := b.size * 0.5; var a := 13.0 * u
			b.draw_colored_polygon(PackedVector2Array([c + Vector2(dd * a * 0.75, 0), c + Vector2(-dd * a * 0.55, -a), c + Vector2(-dd * a * 0.55, a)]), Color(0.92, 0.95, 1.0)))
		b.pressed.connect(func(): step(dd))
		_root.add_child(b); _arrows.append(b)
		var cap := _lbl(int(14 * u), UT.TEXT_DIM); cap.name = "Cap"; cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; cap.size = Vector2(b.size.x, 20 * u)
		cap.position = b.position + Vector2(0, b.size.y + 2 * u); cap.add_theme_constant_override("outline_size", 0); _root.add_child(cap); b.set_meta("cap", cap)
	# Schwierigkeit + Umgebung
	_diff = _lbl(int(24 * u), UT.GOLD); _diff.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _diff.size = Vector2(vs.x, 30 * u); _diff.position = Vector2(0, by + _ban.size.y + 8 * u); _root.add_child(_diff)
	_info = _lbl(int(19 * u), UT.TEXT); _info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _info.size = Vector2(vs.x, 26 * u); _info.position = Vector2(0, by + _ban.size.y + 40 * u); _root.add_child(_info)
	# Rauten: ein Gebiet je Raute, Farbe = Schwierigkeit; antippbar
	_btns.clear()
	var ry := by + _ban.size.y + 82 * u
	for i in DIRS.size():
		var b := Button.new(); b.flat = true; b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(40, 40) * u; b.size = b.custom_minimum_size
		b.tooltip_text = tr(DIRS[i][0])
		for st in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.position = Vector2(cx + (i - 3.5) * 54 * u - b.size.x * 0.5, ry - b.size.y * 0.5)
		var ii: int = i
		b.draw.connect(func():
			var c := b.size * 0.5; var on := ii == _sel; var hv := b.is_hovered()
			var col: Color = DCOL.get(_diffs[ii][0], Color.WHITE)
			var r := (11.0 if on else (9.5 if hv else 8.0)) * u
			if on: b.draw_arc(c, 17.0 * u, 0, TAU, 40, UT.GOLD, 2.0 * u, true)
			b.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), Color(col, 1.0 if on or hv else 0.7)))
		b.mouse_entered.connect(b.queue_redraw); b.mouse_exited.connect(b.queue_redraw)
		b.pressed.connect(func(): select(ii))
		_root.add_child(b); _btns.append(b)
	# Start + Zufall
	_go = _btn("Hier beginnen", int(22 * u), Vector2(330, 58) * u); _go.size = _go.custom_minimum_size; _go.disabled = true; _go.theme_type_variation = "PrimaryButton"; _go.pressed.connect(_begin)
	_go.position = Vector2(cx - _go.size.x * 0.5, ry + 30 * u); _root.add_child(_go)
	var rnd := _btn("Zufall", int(18 * u), Vector2(120, 58) * u); rnd.size = rnd.custom_minimum_size; rnd.position = _go.position + Vector2(_go.size.x + 14 * u, 0)
	rnd.pressed.connect(func():
		var k := randi() % DIRS.size()
		if k == _sel: k = (k + 1 + randi() % (DIRS.size() - 1)) % DIRS.size()
		_slide(1); select(k))
	_root.add_child(rnd)
	_title.text = tr("Wähle ein Gebiet"); _fit_title(34); _diff.text = ""; _info.text = ""
	_caps()

var _diffs := []

## Name passt immer zwischen die Banner-Kerben (lange Namen wie „Nordwest“ werden kleiner)
func _fit_title(base: int) -> void:
	var u := _u(); var f: Font = _title.get_theme_font("font")
	var avail: float = _ban.size.x - 2.0 * 44.0 * u
	var sz := int(base * u)
	while sz > 12 and f.get_string_size(_title.text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > avail: sz -= 2
	_title.add_theme_font_size_override("font_size", sz)
var _ban: Control
var _arrows := []
var _touch_x := -1.0

## Pfeil-Tasten-Hinweise: am Controller L1/R1 bzw. LB/RB, sonst nichts (Maus/Finger brauchen keinen)
func _caps() -> void:
	var pd = world.pad
	for k in _arrows.size():
		var cap: Label = (_arrows[k] as Button).get_meta("cap")
		cap.text = ("L1" if pd.ps() else "LB") if k == 0 else ("R1" if pd.ps() else "RB")
		cap.visible = pd != null and pd.active

## Blättern: −1 / +1 (ohne Auswahl beginnt es beim ersten bzw. letzten Gebiet)
func step(d: int) -> void:
	if busy or _root == null: return
	_slide(d)
	select(posmod(_sel + d, DIRS.size()) if _sel >= 0 else (0 if d > 0 else DIRS.size() - 1))

## Name gleitet aus der Richtung herein
func _slide(d: int) -> void:
	if _title == null: return
	_title.position.x = d * 60.0 * _u(); _title.modulate.a = 0.0
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_title, "position:x", 0.0, 0.35); tw.tween_property(_title, "modulate:a", 1.0, 0.25)

func _unhandled_input(e: InputEvent) -> void:
	if _root == null or busy: return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_LEFT, KEY_A, KEY_Q: step(-1); get_viewport().set_input_as_handled()
			KEY_RIGHT, KEY_D, KEY_E: step(1); get_viewport().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if _sel >= 0: _begin(); get_viewport().set_input_as_handled()
	# Wischen am Bildschirm (iPad/iPhone): nach links = nächstes Gebiet
	if e is InputEventScreenTouch:
		if e.pressed: _touch_x = e.position.x
		elif _touch_x >= 0.0:
			var dx: float = e.position.x - _touch_x; _touch_x = -1.0
			if absf(dx) > 90.0 * _u(): step(-1 if dx > 0 else 1)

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
	for b in _btns: (b as Control).queue_redraw()
	if _title: _fit_title(50)
	_caps()
	var p := spot(i)
	var dz := []
	for k in DIRS.size(): dz.append([world.region_danger(spot(k)), k])
	dz.sort_custom(func(a, b): return a[0] < b[0])
	var rank := 0
	for k in dz.size(): if dz[k][1] == i: rank = k
	var inf: Array = world.region_info(p, rank)
	_title.text = tr(DIRS[i][0]); _diff.text = tr(inf[0]); _diff.add_theme_color_override("font_color", DCOL.get(inf[0], Color.WHITE))
	_info.text = inf[1]; _go.disabled = false
	_mark(p)
	_orb_a = atan2(p.z, p.x) + 0.35   # von außen ins Land schauen
	# Kamera außen vom Gebiet, Blick ins Land (sonst sieht man den Inselrand). Bester Winkel: weit weg (flach),
	# keine Burg/kein Dorf vor der Linse
	var a0 := _orb_a; var best := -INF
	for k in range(-4, 5):
		var a: float = a0 + k * 0.3
		var c := _orbit_pos(p, a)
		var sc: float = _orbit_dist(p, a) - absf(k) * 2.0
		if world.realm.places.any(func(q): return Vector2(q["pos"].x - c.x, q["pos"].z - c.z).length() < maxf(42.0, float(q.get("rad", 0.0)) + 20.0) or _seg_d(Vector2(c.x, c.z), Vector2(p.x, p.z), Vector2(q["pos"].x, q["pos"].z)) < 22.0): sc -= 100.0
		if sc > best: best = sc; _orb_a = a
	_orb_0 = _orb_a; _orb_t = 0.0
	_fly(_orbit_pos(p, _orb_a), p - Vector3(0, 5, 0), 3.4, 18.0)

var _tw: Tween
var _orb_a := 0.0
var _orb_0 := 0.0
var _orb_t := 0.0

## Wie weit die Kamera in Richtung a vom Gebiet weg darf, ohne über den Inselrand zu kommen (kleine Welten)
func _orbit_dist(p: Vector3, a: float) -> float:
	var dir := Vector3(cos(a), 0, sin(a)); var lim: float = world.SIZE * 0.5 - 16.0
	var dist := 78.0
	while dist > 34.0 and (absf(p.x + dir.x * dist) > lim or absf(p.z + dir.z * dist) > lim): dist -= 4.0
	return dist

## Abstand von Punkt q zur Strecke a–b (2D)
static func _seg_d(a: Vector2, b: Vector2, q: Vector2) -> float:
	var ab := b - a; var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return q.distance_to(a + ab * t)
var _marker: Node3D

## Punkt h Meter über dem Gelände (nie unter Wasserhöhe)
func _air(p: Vector3, hh: float) -> Vector3:
	return Vector3(p.x, maxf(world.h(p.x, p.z), world.WATER_H) + hh, p.z)

## Kameraposition auf dem Kreis um das Gebiet: 58 m weg, sicher über den Baumkronen (Bäume bis ~15 m)
func _orbit_pos(p: Vector3, a: float) -> Vector3:
	var dist := _orbit_dist(p, a)
	var c := p + Vector3(cos(a), 0, sin(a)) * dist
	var g := -INF
	for k in 3:   # höchster Boden auf dem Weg zur Kamera: keine Krone direkt vor der Linse
		var q := c.lerp(p, k * 0.25); g = maxf(g, world.h(q.x, q.z))
	var k := dist / 78.0   # näher dran (kleine Welt) → auch tiefer, sonst wird es ein Blick senkrecht nach unten
	return Vector3(c.x, maxf(maxf(g, world.WATER_H) + 10.0 + 12.0 * k, p.y + 4.0 + 22.0 * k), c.z)

## Langsames Kreisen ums gewählte Gebiet, solange nichts anderes läuft
func _process(dt: float) -> void:
	if _root and is_instance_valid(_root) and not _arrows.is_empty() and is_instance_valid(_arrows[0]) and ((_arrows[0] as Button).get_meta("cap") as Label).visible != (world.pad != null and world.pad.active): _caps()
	if cam == null or busy or _sel < 0 or (_tw and _tw.is_running()): return
	_orb_t += dt; _orb_a = _orb_0 + sin(_orb_t * 0.13) * 0.3   # sanftes Pendeln statt ganzer Runde (bleibt im freien Blickwinkel)
	var p := spot(_sel)
	cam.global_position = cam.global_position.lerp(_orbit_pos(p, _orb_a), minf(1.0, dt * 2.0)); at = p - Vector3(0, 5, 0); cam.look_at(at)   # Blick etwas unter den Platz: er steht über dem Banner
	if cam.attributes: (cam.attributes as CameraAttributesPractical).dof_blur_far_distance = cam.global_position.distance_to(p) + 60.0

## Lichtsäule + königsblaue Fahne am Startplatz (INF = entfernen)
func _mark(p: Vector3) -> void:
	if _marker and is_instance_valid(_marker): _marker.queue_free()
	_marker = null
	if p == Vector3.INF: return
	_marker = Node3D.new(); world.add_child(_marker); _marker.global_position = Vector3(p.x, world.h(p.x, p.z), p.z)
	# Lichtsäule: zwei Billboard-Flächen mit weichem Rand (Kern + Schein), oben ausgeblendet
	var img := Image.create(32, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		var hb: float = 1.0 - y / 127.0   # Höhe von unten 0..1
		var vy: float = smoothstep(0.0, 0.04, hb) * pow(1.0 - hb, 1.6)
		for x in 32:
			var d: float = absf(x / 31.0 * 2.0 - 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, pow(1.0 - d, 2.2) * vy))
	var tex := ImageTexture.create_from_image(img)
	for r in [[1.8, 1.0], [5.0, 0.55], [12.0, 0.25]]:   # Kern, Schein, weiter Hof
		var m := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(r[0], 80.0); m.mesh = qm
		var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; mt.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; mt.albedo_texture = tex; mt.albedo_color = Color(0.62, 0.78, 1.0, r[1])
		mt.no_depth_test = false; m.material_override = mt; m.position.y = 40.0; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _marker.add_child(m)
	# leuchtender Kreis am Boden
	var rimg := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
			rimg.set_pixel(x, y, Color(1, 1, 1, clampf(exp(-pow((d - 0.72) / 0.12, 2.0)) + 0.35 * clampf(1.0 - d, 0.0, 1.0), 0.0, 1.0)))
	var gl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(9, 9); gl.mesh = pm
	var gm := StandardMaterial3D.new(); gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm.albedo_texture = ImageTexture.create_from_image(rimg); gm.albedo_color = Color(0.62, 0.8, 1.0, 0.9); gm.no_depth_test = false
	gl.material_override = gm; gl.position.y = 0.25; gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _marker.add_child(gl)
	var li := OmniLight3D.new(); li.light_color = Color(0.6, 0.75, 1.0); li.light_energy = 3.0; li.omni_range = 12.0; li.position.y = 2.0; _marker.add_child(li)
	var fl: Node3D = load("res://scripts/castle.gd").flag(Color(0.18, 0.37, 0.62), 5.5); fl.position = Vector3(2.2, 0, 0); _marker.add_child(fl)
	_marker.scale = Vector3(1, 0.01, 1)
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(_marker, "scale", Vector3.ONE, 0.9)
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
	_mark(Vector3.INF)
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
	if bed == Vector3.INF: b2.theme_type_variation = "PrimaryButton"
	b2.pressed.connect(func(): _root.queue_free(); _root = null; open("tod", done))
	(v.get_child(1) as Button).grab_focus()
