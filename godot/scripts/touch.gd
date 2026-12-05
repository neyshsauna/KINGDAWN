extends CanvasLayer
## Touch-Steuerung für Handy/Tablet.
## Linker Daumen: Stick (erscheint dort, wo man hintippt) · rechter Daumen: umsehen · Knöpfe rechts.
## Aktiv auf Handy/Tablet, auf Geräten mit Touchscreen oder mit dem Startparameter --touch.

var world
var on := false
var can := false       # Gerät hat Touch (Controller kann die Knöpfe nur zeitweise ausblenden)
var sprint := false
var jump := false
var block := false

var stick_id := -1
var stick_o := Vector2.ZERO
var stick_v := Vector2.ZERO
var _stick_was := false
var look_id := -1
var _held := {}          # Finger-Nummer -> Knopfname
var btns := {}           # Name -> [Mitte, Radius, Text]
var cv: Control
var font: Font

const R := 95.0          # Stick-Radius
const LOOK := 0.0055     # Umsehen: Bogenmaß pro Pixel

func setup(w) -> void:
	world = w
	layer = 5
	on = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available() or "--touch" in OS.get_cmdline_user_args()
	font = ThemeDB.fallback_font
	cv = Control.new(); cv.set_anchors_preset(Control.PRESET_FULL_RECT); cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cv); cv.draw.connect(_paint)
	can = on
	visible = on
	if on: get_tree().root.content_scale_factor = 1.25 * float(world.opt("ui"))   # alles größer für Finger

func _vs() -> Vector2:
	# rechter Rand ohne Notch-Bereich
	return get_viewport().get_visible_rect().size - Vector2(world.safe_ins().z, 0)

## Welche Knöpfe gerade gebraucht werden und wo sie liegen
func _layout() -> void:
	btns.clear()
	var vs := _vs()
	var ui = world.ui
	btns["inv"] = [Vector2(vs.x - 80, 80), 46.0, "Schließen" if ui.open else "Inventar"]
	if ui.open: return
	btns["cam"] = [Vector2(vs.x - 190, 80), 40.0, "Kamera"]
	btns["gfx"] = [Vector2(vs.x - 290, 80), 36.0, "Grafik"]
	btns["map"] = [Vector2(vs.x - 380, 80), 36.0, "Karte"]
	btns["menu"] = [Vector2(vs.x - 470, 80), 36.0, "Menü"]
	var b = world.build
	if b and b.ghost:
		btns["place"] = [Vector2(vs.x - 150, vs.y - 240), 74.0, "Setzen"]
		btns["rotate"] = [Vector2(vs.x - 310, vs.y - 170), 52.0, "Drehen"]
		btns["cancel"] = [Vector2(vs.x - 110, vs.y - 410), 48.0, "Abbruch"]
		return
	btns["use"] = [Vector2(vs.x - 150, vs.y - 240), 74.0, "Benutzen"]
	btns["jump"] = [Vector2(vs.x - 310, vs.y - 170), 52.0, "Springen"]
	btns["sprint"] = [Vector2(vs.x - 110, vs.y - 410), 48.0, "Rennen"]
	if world.surv.owns("shield") or world.surv.owns("shield2"):
		btns["block"] = [Vector2(vs.x - 330, vs.y - 330), 44.0, "Blocken"]
	if world.ride and world.ride.has_horse():
		btns["horse"] = [Vector2(vs.x - 470, vs.y - 120), 40.0, "Absitzen" if world.ride.riding else "Pferd"]
	if world.target.get("k", "") == "piece" and world.surv.equipped() == "ham":
		btns["demolish"] = [Vector2(vs.x - 300, vs.y - 340), 44.0, "Abreißen"]

func _hit(p: Vector2) -> String:
	for k in btns:
		if p.distance_to(btns[k][0]) <= btns[k][1] + 12.0: return k
	return ""

func _input(e: InputEvent) -> void:
	if not on and can and e is InputEventScreenTouch and e.pressed: on = true; visible = true   # Finger nach Controller: Knöpfe zurück
	if not on: return
	# Hinweis: Godot liefert Fingerpositionen hier schon in Oberflächen-Koordinaten (getestet)
	if e is InputEventScreenTouch:
		if e.pressed:
			_layout()
			var k := _hit(e.position)
			if k != "":
				_held[e.index] = k; _press(k); get_viewport().set_input_as_handled(); return
			if world.ui.open: return
			if world.ui._hb.get_global_rect().grow(6).has_point(e.position): return   # Werkzeugleiste antippen
			if e.position.x < _vs().x * 0.42 and stick_id < 0:
				stick_id = e.index; stick_o = e.position; stick_v = Vector2.ZERO
			elif look_id < 0:
				look_id = e.index
		else:
			if _held.has(e.index):
				if _held[e.index] == "jump": jump = false
				if _held[e.index] == "block": block = false
				_held.erase(e.index)
			if e.index == stick_id: stick_id = -1; stick_v = Vector2.ZERO
			if e.index == look_id: look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == stick_id:
			var d: Vector2 = e.position - stick_o
			if d.length() > R * 1.6: stick_o = e.position - d.normalized() * R * 1.6   # Stick wandert mit
			stick_v = (d / R).limit_length(1.0)
		elif e.index == look_id and world.player:
			var p = world.player
			var lk: float = LOOK * float(world.opt("sens"))
			p.yaw -= e.relative.x * lk
			p.pitch = clampf(p.pitch - e.relative.y * lk * (-1.0 if world.opt("invert") else 1.0), -1.35, 1.2)

func _press(k: String) -> void:
	var p = world.player
	match k:
		"inv": world.build.cancel(); world.ui.toggle()
		"cam": p.set_first_person(not p.first_person)
		"map": world.map.toggle()
		"menu": world.title.show_pause()
		"gfx": world.set_quality((world.quality + 1) % 4); world.toast("Grafik: " + world.QN[world.quality])
		"use": p._act()
		"jump": jump = true
		"block": block = true
		"sprint": sprint = not sprint
		"horse": world.ride.toggle()
		"place": world.build.try_place()
		"rotate": world.build.ghost_rot += PI / 4.0
		"cancel": world.build.cancel()
		"demolish":
			if world.target.get("k", "") == "piece": world.build.demolish(world.target["i"])

func _process(_dt: float) -> void:
	if not on: return
	# Stick als Bewegungs-Eingabe weitergeben (Tastatur bleibt nutzbar)
	var active: bool = stick_id >= 0 and not world.ui.open
	if active or _stick_was:
		var v := stick_v if active else Vector2.ZERO
		_axis("move_l", "move_r", v.x); _axis("move_f", "move_b", v.y)
	_stick_was = active
	_layout(); cv.queue_redraw()

func _axis(neg: String, pos: String, x: float) -> void:
	if x < -0.05: Input.action_press(neg, -x); Input.action_release(pos)
	elif x > 0.05: Input.action_press(pos, x); Input.action_release(neg)
	else: Input.action_release(neg); Input.action_release(pos)

func _paint() -> void:
	var vs := _vs()
	var dark := Color(0.08, 0.06, 0.04, 0.45)
	var edge := Color(0.95, 0.85, 0.62, 0.75)
	# Stick
	if not world.ui.open:
		var c := stick_o if stick_id >= 0 else Vector2(180, vs.y - 230)
		var a := 1.0 if stick_id >= 0 else 0.45
		cv.draw_circle(c, R, Color(0.07, 0.05, 0.035, 0.5 * a))
		cv.draw_arc(c, R - 2, 0, TAU, 64, Color(0.92, 0.78, 0.5, 0.6 * a), 2.5, true)
		cv.draw_arc(c, R * 0.55, 0, TAU, 48, Color(0.92, 0.78, 0.5, 0.15 * a), 1.0, true)
		cv.draw_circle(c + stick_v * R, 40.0, Color(0.14, 0.1, 0.07, 0.8 * a))
		cv.draw_arc(c + stick_v * R, 39.0, 0, TAU, 40, Color(0.95, 0.82, 0.55, 0.9 * a), 3.0, true)
	# Knöpfe
	# Knöpfe: dunkle Scheibe, Goldring, Symbol, kleine Beschriftung darunter
	var UT = load("res://scripts/ui_theme.gd")
	var IC := {"inv": "_inv", "cam": "_cam", "gfx": "_gfx", "map": "_map", "menu": "_menu", "place": "_build", "rotate": "_rotate", "cancel": "_cancel",
		"use": "_use", "jump": "_jump", "sprint": "_run", "block": "_block", "demolish": "_demolish", "horse": "a_pferd"}
	var lf: Font = UT.font_bold()
	for k in btns:
		var b: Array = btns[k]
		var lit: bool = (k == "sprint" and sprint) or _held.values().has(k)
		cv.draw_circle(b[0] + Vector2(0, 3), b[1], Color(0, 0, 0, 0.35))
		cv.draw_circle(b[0], b[1], Color(0.55, 0.38, 0.14, 0.78) if lit else Color(0.07, 0.05, 0.035, 0.62))
		cv.draw_arc(b[0], b[1] - 1.5, 0, TAU, 48, Color(0.92, 0.78, 0.5, 0.95 if lit else 0.7), 2.5, true)
		cv.draw_arc(b[0], b[1] - 6.0, 0, TAU, 48, Color(0.92, 0.78, 0.5, 0.18), 1.0, true)
		var tx: Texture2D = UT.icon(IC.get(k, "")) if IC.has(k) else null
		var isz: float = b[1] * 1.0
		if tx: cv.draw_texture_rect(tx, Rect2(b[0] - Vector2(isz, isz) * 0.5 - Vector2(0, 6), Vector2(isz, isz)), false)
		var txt: String = tr(b[2])
		var fs := 13 if b[1] < 45.0 else 15
		var w := lf.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tp: Vector2 = b[0] + Vector2(-w / 2.0, b[1] * 0.62)
		cv.draw_string_outline(lf, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.85))
		cv.draw_string(lf, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.95, 0.84))
