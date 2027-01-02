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
const LOOK_W := 5.1      # Umsehen: Bogenmaß je Bildschirmbreite (HTML 1.43: 0,006 je CSS-Pixel × ~850 px)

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

## Welche Knöpfe gerade gebraucht werden und wo sie liegen – Anordnung wie im Web-Spiel 1.43:
## ☰ oben rechts (öffnet das Knopf-Raster), ✋ groß unten rechts, darunter Rennen und Springen.
var hub := false   # ☰-Raster offen
const HUB := [["gfx", "_gfx", "Grafik"], ["cam", "_cam", "Ansicht"], ["t3", "_settle", "Siedlung"], ["t5", "_realm", "Reich"],
	["t1", "_craft", "Herstellen"], ["t2", "_build", "Bauen"], ["map", "_map", "Karte"], ["t0", "_inv", "Inventar"],
	["ach", "_trophy", "Erfolge"], ["t4", "_research", "Forschung"], ["log", "_scroll", "Meldungen"], ["opt", "_music", "Optionen"],
	["save", "_chest", "Speichern"], ["pause", "_crown", "Hauptmenü"], ["admin", "_research", "Admin"]]
func _layout() -> void:
	btns.clear()
	var vs := _vs()
	var ui = world.ui
	if world.map and world.map.visible: return   # die Karte hat eigene Knöpfe
	if ui.open:
		btns["inv"] = [Vector2(vs.x - 40, 40), 28.0, ""]   # ✕ schließt das Fenster
		return
	btns["menu"] = [Vector2(vs.x - 40, 40), 28.0, ""]
	if hub:   # Raster offen – die Knöpfe unten rechts bleiben wie in 1.43
		for i in HUB.size():
			btns[HUB[i][0]] = [Vector2(vs.x - 248 + (i % 4) * 66, 106 + (i / 4) * 76), 26.0, HUB[i][2]]
	var b = world.build
	if b and b.ghost:
		btns["place"] = [Vector2(vs.x - 58, vs.y - 152), 42.0, "Setzen"]
		btns["rotate"] = [Vector2(vs.x - 52, vs.y - 62), 28.0, "Drehen"]
		btns["cancel"] = [Vector2(vs.x - 130, vs.y - 62), 28.0, "Abbruch"]
		return
	var fz = world.laufbahn.feldzug if world.laufbahn else null
	if fz and fz.marsch() and not hub:   # Marsch: oben in der Mitte, unter dem Kompass
		btns["auto"] = [Vector2(vs.x * 0.5 - 50, 76), 28.0, "Automatisch"]
		btns["skip"] = [Vector2(vs.x * 0.5 + 50, 76), 28.0, "Überspringen"]
	if world.testwelt and not hub: btns["test"] = [Vector2(vs.x - 40, 112), 28.0, "Feinde"]
	btns["use"] = [Vector2(vs.x - 58, vs.y - 152), 42.0, ""]
	btns["jump"] = [Vector2(vs.x - 52, vs.y - 62), 28.0, ""]
	btns["sprint"] = [Vector2(vs.x - 130, vs.y - 62), 28.0, ""]
	if world.surv.owns("shield") or world.surv.owns("shield2"):
		btns["block"] = [Vector2(vs.x - 150, vs.y - 160), 28.0, "Blocken"]
	btns["sneak"] = [Vector2(vs.x - 222, vs.y - 132), 28.0, "Schleichen"]
	if world.ride and world.ride.has_horse():
		btns["horse"] = [Vector2(vs.x - 208, vs.y - 62), 28.0, "Absitzen" if world.ride.riding else world.ride.nm()]
	if world.target.get("k", "") == "piece" and world.surv.equipped() == "ham":
		btns["demolish"] = [Vector2(vs.x - 58, vs.y - 250), 28.0, "Abreißen"]

func _hit(p: Vector2) -> String:
	for k in btns:
		if p.distance_to(btns[k][0]) <= btns[k][1] + 12.0: return k
	return ""

func _input(e: InputEvent) -> void:
	if not on and can and e is InputEventScreenTouch and e.pressed: on = true; visible = true   # Finger nach Controller: Knöpfe zurück
	if not on or (world.map and world.map.visible): return   # Karte offen: Finger gehören der Karte
	# Hinweis: Godot liefert Fingerpositionen hier schon in Oberflächen-Koordinaten (getestet)
	if e is InputEventScreenTouch:
		if e.pressed:
			_layout()
			var k := _hit(e.position)
			if k != "":
				_held[e.index] = k; _press(k); get_viewport().set_input_as_handled(); return
			if hub: hub = false; get_viewport().set_input_as_handled(); return
			if world.ui.open: return
			if world.ui._hb.get_global_rect().grow(6).has_point(e.position): return   # Werkzeugleiste antippen
			# Rolle immer nach Bildschirmseite: meldet iOS ein Loslassen nicht, blieb der Stick „gedrückt“ (Figur lief weiter)
			# und der nächste linke Daumen drehte die Kamera (Video 18.12.). Neuer Finger ersetzt den hängenden.
			if e.position.x < _vs().x * 0.42:
				stick_id = e.index; stick_o = e.position; stick_v = Vector2.ZERO
				if look_id == e.index: look_id = -1
			else:
				look_id = e.index; look_last = e.position
				if stick_id == e.index: stick_id = -1; stick_v = Vector2.ZERO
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
			# wie die HTML-Version 1.43: Differenz zur eigenen letzten Fingerposition, nicht e.relative –
			# das sprang auf dem iPhone nach Fingerwechseln (rechnete gegen einen alten Finger) → 360°-Drehungen
			var d: Vector2 = e.position - look_last; look_last = e.position
			if d.length() > _vs().x * 0.2: return   # unmöglicher Sprung in einem Schritt: verwerfen
			var p = world.player; var lk: float = LOOK_W / _vs().x * float(world.opt("sens"))
			p.yaw -= d.x * lk
			p.pitch = clampf(p.pitch - d.y * lk * (-1.0 if world.opt("invert") else 1.0), -1.35, 1.2)

func _press(k: String) -> void:
	var p = world.player
	if hub and k != "menu": hub = false
	match k:
		"inv": world.build.cancel(); world.ui.toggle()
		"menu": hub = not hub
		"cam": p.toggle_view()
		"map": world.map.toggle()
		"pause": world.title.show_pause()
		"ach": world.title.show_pause(); world.title.show_achievements()
		"log": world.title.show_pause(); world.title.show_log()
		"opt": world.title.show_pause(); world.title.show_options("pause")
		"save": world.surv.save_hand()
		"admin": world.admin.open()
		"test": world.testwelt.open()
		"gfx": world.set_quality((world.quality + 1) % 4); world.toast("Grafik: " + world.QN[world.quality])
		"t0", "t1", "t2", "t3", "t4", "t5":
			world.build.cancel(); world.ui.tab = int(k.substr(1))
			if world.ui.open: world.ui._fill_panel()
			else: world.ui.toggle()
		"use": p._act()
		"jump": jump = true
		"block": block = true
		"sprint": sprint = not sprint
		"sneak": if world.stealth: world.stealth.toggle()
		"horse": world.ride.toggle()
		"auto": world.laufbahn.feldzug.auto_an(not world.laufbahn.feldzug.auto)
		"skip": world.laufbahn.feldzug.L_vs().ueberspringen()
		"place": world.build.try_place()
		"rotate": world.build.ghost_rot += PI / 4.0
		"cancel": world.build.cancel()
		"demolish":
			if world.target.get("k", "") == "piece": world.build.demolish(world.target["i"])

func loslassen() -> void:   # alle Finger vergessen (Fenster geht auf)
	stick_id = -1; stick_v = Vector2.ZERO; look_id = -1; _held.clear(); jump = false; block = false

var look_last := Vector2.ZERO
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
	# Stick nur zeigen, solange ein Finger ihn hält (1.43: kein fester Stick am Rand)
	if not world.ui.open and stick_id >= 0:
		var c := stick_o
		cv.draw_circle(c, R, Color(0.06, 0.08, 0.12, 0.35))
		cv.draw_arc(c, R - 2, 0, TAU, 64, Color(1, 1, 1, 0.35), 2.0, true)
		cv.draw_circle(c + stick_v * R, 34.0, Color(1, 1, 1, 0.28))
	var UT = load("res://scripts/ui_theme.gd")
	var IC := {"inv": "_close", "menu": "_menu", "place": "_build", "rotate": "_rotate", "cancel": "_cancel",
		"use": "_use", "jump": "_jump", "sprint": "_run", "block": "_block", "demolish": "_demolish", "horse": "a_pferd", "sneak": "knife", "auto": "_run", "skip": "_goal", "test": "_swords"}
	for h in HUB: IC[h[0]] = h[1]
	var lf: Font = UT.font_bold()
	if hub:   # Raster-Fenster unter ☰ wie 1.43
		var r := Rect2(vs.x - 290, 72, 278, 76 * ceili(HUB.size() / 4.0) + 12)
		var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.055, 0.07, 0.086, 0.88); sb.set_corner_radius_all(14)
		sb.border_color = Color(1, 1, 1, 0.12); sb.set_border_width_all(1); cv.draw_style_box(sb, r)
	for k in btns:
		var b: Array = btns[k]
		var lit: bool = (k == "sprint" and sprint) or (k == "sneak" and world.stealth != null and world.stealth.sneak) or _held.values().has(k) or (k == "menu" and hub) or (k == "auto" and world.laufbahn.feldzug.auto)
		var big: bool = k in ["use", "place"]
		var fill := Color(0.36, 0.6, 0.26, 0.85) if big else Color(0.1, 0.12, 0.15, 0.78)   # ✋ grün wie 1.43, sonst dunkel
		if lit: fill = fill.lightened(0.3)
		cv.draw_circle(b[0] + Vector2(0, 3), b[1], Color(0, 0, 0, 0.3))
		cv.draw_circle(b[0], b[1], fill)
		cv.draw_arc(b[0], b[1] - 1.0, 0, TAU, 48, Color(1, 1, 1, 0.28), 2.0, true)
		var tx: Texture2D = UT.icon(IC.get(k, "")) if IC.has(k) else null
		var isz: float = b[1] * 1.15
		if k == "menu":   # ☰ wie 1.43
			for j in 3: cv.draw_line(b[0] + Vector2(-10, -7 + j * 7), b[0] + Vector2(10, -7 + j * 7), Color(1, 1, 1, 0.92), 3.0, true)
		elif tx: cv.draw_texture_rect(tx, Rect2(b[0] - Vector2(isz, isz) * 0.5, Vector2(isz, isz)), false)
		var txt: String = tr(b[2])
		if txt == "": continue
		var fs := 12
		var w := lf.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tp: Vector2 = b[0] + Vector2(-w / 2.0, b[1] + 15.0)
		cv.draw_string_outline(lf, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.85))
		cv.draw_string(lf, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.95, 0.97, 1.0))
