extends CanvasLayer
## Trupp-Leiste + Befehlsrad (v3.27): mittendrin als Feldherr – du kämpfst selbst und gibst deinen Trupps Befehle.
## PC: F halten, Maus in Richtung des Befehls, loslassen (oder klicken) · Q wechselt den Trupp
## Controller: L1 halten, rechter Stick, loslassen · R1 wechselt den Trupp, solange das Rad offen ist
## Touch: Trupp-Abzeichen antippen, dann Befehl antippen

const UT = preload("res://scripts/ui_theme.gd")
# Rad-Felder im Uhrzeigersinn ab oben → Befehl (5 = Formation wechseln)
const SECT := [2, 3, 1, 5, 4, 0]
const SECT_IC := ["_target", "_swords", "_block", "shield", "_run", "_person"]
const SECT_SUB := ["dein Blick", "alle los", "hier stehen", "Linie/Keil/Kreis", "zurück zu dir", "hinter dir"]
const R0 := 62.0
const R1 := 168.0

var world
var sel := 0                 # gewählter Trupp (Index in realm.SQ)
var open := false
var vec := Vector2.ZERO      # Zeigerrichtung im Rad (Maus/Stick)
var _how := ""               # "key", "pad", "tap"
var _bar: VBoxContainer
var _wheel: Control
var _t := 0.0

func setup(w) -> void:
	world = w; layer = 6
	_bar = VBoxContainer.new(); _bar.add_theme_constant_override("separation", 8); add_child(_bar)
	_wheel = Control.new(); _wheel.set_anchors_preset(Control.PRESET_FULL_RECT); _wheel.visible = false
	_wheel.draw.connect(_draw_wheel); _wheel.gui_input.connect(_wheel_input); add_child(_wheel)

func _u() -> float: return clampf(get_viewport().get_visible_rect().size.y / 720.0, 0.8, 1.8)
func _shown() -> bool:
	return world.hud != null and world.hud.get_parent().visible and not world.ui.open and not world.player_dead and world.realm != null

func _process(dt: float) -> void:
	var on: bool = _shown() and not world.realm.army_alive().is_empty()
	if not on and open: close()
	visible = on
	if not on: return
	var al: Array = world.realm.squads_alive()
	if not al.has(sel): sel = al[0]
	if open and _how == "pad":
		var rs := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		vec = rs * 120.0 if rs.length() > 0.35 else Vector2.ZERO
		_wheel.queue_redraw()
	_t -= dt
	if _t <= 0.0: _t = 0.25; _fill_bar(al)

## Trupp-Leiste links: Symbol, Name, Mannstärke, aktueller Befehl, Lebensbalken
func _fill_bar(al: Array) -> void:
	var u := _u(); var R = world.realm
	var vs := get_viewport().get_visible_rect().size
	_bar.position = Vector2(14 * u, vs.y * 0.36)
	for c in _bar.get_children(): c.queue_free()
	for si in al:
		var mem: Array = R.squad_members(si)
		var hp := 0.0; var mx := 0.0
		for m in mem: hp += m.hp; mx += float(m.spec.get("hp", 60))
		var q: Dictionary = R.squads[si]
		var b := Button.new(); b.custom_minimum_size = Vector2(196, 58) * u; b.focus_mode = Control.FOCUS_NONE
		var st := StyleBoxFlat.new(); st.bg_color = Color(0.05, 0.09, 0.17, 0.88); st.set_corner_radius_all(int(10 * u))
		st.border_color = UT.GOLD if si == sel else Color(0.45, 0.52, 0.63); st.set_border_width_all(int((3 if si == sel else 2) * u))
		for k in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(k, st)
		b.pressed.connect(func(): sel = si; open_wheel("tap"))
		_bar.add_child(b)
		var ic := TextureRect.new(); ic.texture = UT.icon(R.SQ_IC[si]); ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; ic.position = Vector2(8, 8) * u; ic.size = Vector2(36, 36) * u; ic.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(ic)
		var o: int = int(q.get("o", 0)) if R.army_mode in [0, 1] else -1
		var otxt: String = tr(R.ORDER_NM[o]) if o >= 0 else tr(R.ARMY_MODES[R.army_mode])
		var l1: Label = world.ui.lbl(tr(R.SQ_NM[si]), int(15 * u), UT.TEXT); l1.position = Vector2(52, 4) * u; b.add_child(l1)
		var l2: Label = world.ui.lbl(tr("%d Mann") % mem.size() + "  ·  " + otxt + "  ·  " + tr(R.FORM_NM[int(q.get("form", 0))]), int(12 * u), UT.TEXT_DIM); l2.position = Vector2(52, 24) * u; b.add_child(l2)
		for l in [l1, l2]: l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg := ColorRect.new(); bg.color = Color(1, 1, 1, 0.15); bg.position = Vector2(52, 46) * u; bg.size = Vector2(134, 5) * u; bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(bg)
		var f := clampf(hp / maxf(1.0, mx), 0.0, 1.0)
		var fg := ColorRect.new(); fg.color = UT.GREEN if f > 0.6 else (Color(0.95, 0.72, 0.3) if f > 0.3 else UT.RED)
		fg.position = bg.position; fg.size = Vector2(134 * f, 5) * Vector2(u, u); fg.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(fg)
	var hint: String = "L1 halten: Befehle" if world.pad and world.pad.active else ("Abzeichen antippen" if world.touch and world.touch.on else "F halten: Befehle · Q: Trupp")
	var hl: Label = world.ui.lbl(tr(hint), int(12 * u), UT.TEXT); hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hl.add_theme_constant_override("outline_size", int(4 * u)); hl.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.09, 0.9)); _bar.add_child(hl)

func cycle(d := 1) -> void:
	var al: Array = world.realm.squads_alive()
	if al.is_empty(): return
	sel = al[posmod(al.find(sel) + d, al.size())]
	_t = 0.0; _wheel.queue_redraw()
	if not open: world.toast(tr("Trupp: %s") % tr(world.realm.SQ_NM[sel]))

func open_wheel(how: String) -> void:
	if world.realm.army_alive().is_empty() or not _shown(): return
	open = true; _how = how; vec = Vector2.ZERO
	_wheel.visible = true; _wheel.mouse_filter = Control.MOUSE_FILTER_STOP if how == "tap" else Control.MOUSE_FILTER_IGNORE
	Engine.time_scale = 0.35   # Zeit läuft langsamer, solange du befiehlst (wie in großen Action-Spielen)
	_wheel.queue_redraw()

func close() -> void:
	open = false; _wheel.visible = false; Engine.time_scale = 1.0

## Befehl ausführen, auf den der Zeiger zeigt (nichts, wenn er in der Mitte steht)
func release() -> void:
	if not open: return
	var k := _sect(vec)
	close()
	if k >= 0: world.realm.order(sel, SECT[k]); _t = 0.0

func _sect(v: Vector2) -> int:
	if v.length() < 40.0: return -1
	var a := fposmod(atan2(v.x, -v.y) + PI / 6.0, TAU)   # 0 = oben, im Uhrzeigersinn
	return int(a / (TAU / 6.0)) % 6

func _input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventKey and not e.echo and e.keycode == KEY_F:
		if e.pressed and not open: open_wheel("key")
		elif not e.pressed and open and _how == "key": release()
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_Q:
		cycle(); get_viewport().set_input_as_handled()
	elif open and _how == "key" and e is InputEventMouseMotion:
		vec = (vec + e.relative).limit_length(120.0); _wheel.queue_redraw()
		get_viewport().set_input_as_handled()   # Kamera dreht nicht, solange das Rad offen ist
	elif open and _how == "key" and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		release(); get_viewport().set_input_as_handled()

func _wheel_input(e: InputEvent) -> void:
	var p := Vector2.INF
	if e is InputEventScreenTouch and e.pressed: p = e.position
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: p = e.position
	if p == Vector2.INF: return
	var c := _wheel.size * 0.5; var v := p - c
	if v.length() > R1 * _u() + 20.0: close()          # daneben: schließen
	elif v.length() < R0 * _u(): cycle()                # Mitte: nächster Trupp
	else: vec = v; release()
	_wheel.accept_event()

func _draw_wheel() -> void:
	var u := _u(); var c := _wheel.size * 0.5; var r0 := R0 * u; var r1 := R1 * u
	_wheel.draw_circle(c, r1 + 16 * u, Color(0.02, 0.04, 0.09, 0.45))
	var hk := _sect(vec)
	var f: Font = UT.font_bold(); var fb: Font = UT.font_body()
	for k in 6:
		var a0 := -PI / 2.0 - PI / 6.0 + k * TAU / 6.0 + 0.03; var a1 := a0 + TAU / 6.0 - 0.06
		var pts := PackedVector2Array()
		for j in 13: pts.append(c + Vector2.from_angle(lerpf(a0, a1, j / 12.0)) * r1)
		for j in 13: pts.append(c + Vector2.from_angle(lerpf(a1, a0, j / 12.0)) * r0)
		var col := UT.ROYAL if k == hk else Color(0.08, 0.13, 0.24, 0.94)
		_wheel.draw_colored_polygon(pts, col)
		pts.append(pts[0]); _wheel.draw_polyline(pts, UT.GOLD if k == hk else Color(0.55, 0.62, 0.72, 0.8), 2.0 * u, true)
		var m := c + Vector2.from_angle((a0 + a1) * 0.5) * (r0 + r1) * 0.5
		var tx: Texture2D = UT.icon(SECT_IC[k])
		if tx: _wheel.draw_texture_rect(tx, Rect2(m - Vector2(17, 34) * u, Vector2(34, 34) * u), false)
		var sally: bool = SECT[k] == 3 and world.realm.sally_ready()   # bei Belagerung: Ausfall statt Sturm
		var nm: String = tr("Formation") if SECT[k] == 5 else tr(world.realm.ORDER_NM[8 if sally else SECT[k]])
		_wheel.draw_string(f, m + Vector2(-80, 16) * u, nm, HORIZONTAL_ALIGNMENT_CENTER, 160 * u, int(16 * u), UT.TEXT)
		var sub: String = tr(world.realm.FORM_NM[int(world.realm.squads[sel].get("form", 0))]) if SECT[k] == 5 else (tr("Geräte zerstören") if sally else tr(SECT_SUB[k]))
		_wheel.draw_string(fb, m + Vector2(-80, 32) * u, sub, HORIZONTAL_ALIGNMENT_CENTER, 160 * u, int(12 * u), UT.TEXT_DIM)
	_wheel.draw_circle(c, r0, Color(0.05, 0.08, 0.16, 0.97))
	_wheel.draw_arc(c, r0, 0, TAU, 48, UT.GOLD, 2.0 * u, true)
	_wheel.draw_string(UT.font_title(), c + Vector2(-r0, -4 * u), tr(world.realm.SQ_NM[sel]).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, r0 * 2.0, int(14 * u), UT.TEXT)
	_wheel.draw_string(fb, c + Vector2(-r0, 16 * u), tr("%d Mann") % world.realm.squad_members(sel).size(), HORIZONTAL_ALIGNMENT_CENTER, r0 * 2.0, int(12 * u), UT.TEXT_DIM)
	var hint: String = "rechter Stick · L1 loslassen · R1 Trupp" if _how == "pad" else ("Befehl antippen · Mitte: nächster Trupp" if _how == "tap" else "Maus bewegen · F loslassen · Q Trupp")
	_wheel.draw_string(fb, c + Vector2(-260, r1 + 44 * u), tr(hint), HORIZONTAL_ALIGNMENT_CENTER, 520, int(14 * u), UT.TEXT)
