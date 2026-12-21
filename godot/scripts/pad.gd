extends CanvasLayer
## Controller (PlayStation, Xbox und andere; Kabel oder Bluetooth) auf PC, iPad und im Browser.
## Im Spiel steuern die Tasten direkt; in Menüs bewegt der linke Stick einen Zeiger, ✕/A klickt.
## Sobald der Controller benutzt wird, verschwinden die Touch-Knöpfe; ein Fingertipp holt sie zurück.

var world
var active := false      # zuletzt wurde der Controller benutzt
var move := Vector2.ZERO # linker Stick fürs Laufen (im Menü null)
var sprint := false
var jump := false
var block := false
var cur := Vector2.ZERO  # Menü-Zeiger in Oberflächen-Koordinaten
var _cv: Control
var _r2 := false
var _l1_t := -1.0        # wie lange L1 schon gehalten wird (Befehlsrad)
var _sq_t := -1.0        # wie lange □/X schon gehalten wird (Abreißen)
var _click_down := false

const DZ := 0.22
const LOOK := 2.6        # Kamera: Bogenmaß pro Sekunde bei vollem Ausschlag
const CUR := 900.0       # Zeiger: Pixel pro Sekunde
const HOLD := 0.6        # □ so lange halten = abreißen

func setup(w) -> void:
	world = w
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cv = Control.new(); _cv.set_anchors_preset(Control.PRESET_FULL_RECT); _cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cv); _cv.draw.connect(_paint)
	Input.joy_connection_changed.connect(func(_d: int, c: bool): if not c: _ax.clear(); _bt.clear(); _sleep())

## PlayStation-Controller zeigen ✕○△□, alle anderen A B X Y
func ps() -> bool:
	if OS.get_environment("PADPS") == "1": return true   # Test: PlayStation-Symbole erzwingen
	var j := Input.get_connected_joypads()
	if j.is_empty(): return false
	var n := Input.get_joy_name(j[0]).to_lower()
	return n.contains("ps") or n.contains("sony") or n.contains("dualsense") or n.contains("dualshock") or n.contains("wireless controller")

## Tastenkappe für Hinweise: "E" -> □ / X usw.
func cap(k: String) -> String:
	var p := ps()
	match k:
		"E": return "□" if p else "X"
		"H": return "↑"
		"X": return "□" if p else "X"
		"L": return "R2" if p else "RT"
		"R": return "← →"
		"C": return "○" if p else "B"
		"A": return "✕" if p else "A"
	return k

func _menu() -> bool:
	return world.ui.open or world.title.mode != "" or world.map.visible or _startwahl()

func _startwahl() -> bool:
	return world.startwahl != null and world.startwahl._root != null and is_instance_valid(world.startwahl._root) and not world.startwahl._root.is_queued_for_deletion()

func _wake() -> void:
	if active: return
	active = true
	var vr: Vector2 = get_viewport().get_visible_rect().size
	if cur == Vector2.ZERO: cur = vr * 0.5
	if world.touch and world.touch.on:
		world.touch.on = false; world.touch.visible = false

## Tastatur/Maus/Finger meldet sich: Controller-Modus aus
func _sleep() -> void:
	if not active: return
	active = false; move = Vector2.ZERO; jump = false; block = false
	_cv.queue_redraw()

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadMotion: _ax[e.axis] = e.axis_value
	if e is InputEventJoypadButton: _bt[e.button_index] = e.pressed
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5):
		_wake()
	elif (e is InputEventKey and e.pressed and e.device != -2) or e is InputEventScreenTouch or (e is InputEventMouseButton and e.device != -2):
		_sleep(); return
	if e is InputEventJoypadMotion and e.axis == JOY_AXIS_TRIGGER_RIGHT:
		var on: bool = e.axis_value > 0.5
		if on != _r2:
			_r2 = on
			if _menu(): _click(on)
			elif on: _attack()
		return
	if not e is InputEventJoypadButton: return
	var b: int = e.button_index
	if _menu():
		match b:
			JOY_BUTTON_A: _click(e.pressed)
			JOY_BUTTON_X:
				if e.pressed: _info()   # □/X = Infos (wie Rechtsklick)
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
				if e.pressed: snap({JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT}[b])
			JOY_BUTTON_B, JOY_BUTTON_START:
				if e.pressed: _back()
			JOY_BUTTON_Y:
				if e.pressed and world.ui.open: world.ui.toggle()
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:   # L1/R1 bzw. LB/RB: Reiter wechseln
				var u = world.ui
				if e.pressed and _startwahl(): world.startwahl.step(1 if b == JOY_BUTTON_RIGHT_SHOULDER else -1)
				elif e.pressed and u.open and not (u.modal and is_instance_valid(u.modal)):
					u.tab = posmod(u.tab + (1 if b == JOY_BUTTON_RIGHT_SHOULDER else -1), u.TABS.size()); u._fill_panel()
			JOY_BUTTON_BACK:
				if e.pressed and world.map.visible: world.map.toggle()
		get_viewport().set_input_as_handled()
		return
	var p = world.player
	if b == JOY_BUTTON_A: jump = e.pressed
	if b == JOY_BUTTON_X:
		_sq_t = 0.0 if e.pressed else -1.0
		if not e.pressed: return
	var bf = world.befehle
	if b == JOY_BUTTON_LEFT_SHOULDER and bf and bf.visible:   # L1 kurz = Werkzeug zurück, L1 halten = Befehlsrad
		if e.pressed: _l1_t = 0.0
		else:
			if bf.open: bf.release()
			elif _l1_t >= 0.0: world.surv.select(posmod(world.surv.sel - 1, world.surv.hotbar.size()))
			_l1_t = -1.0
		get_viewport().set_input_as_handled(); return
	if b == JOY_BUTTON_RIGHT_SHOULDER and e.pressed and bf and bf.open: bf.cycle(); get_viewport().set_input_as_handled(); return
	if not e.pressed: return
	match b:
		JOY_BUTTON_X: p._act()
		JOY_BUTTON_B:
			if world.build.ghost: world.build.cancel()
			elif world.stealth: world.stealth.toggle()   # Kreis/B: Schleichen
		JOY_BUTTON_Y: world.build.cancel(); world.ui.toggle()
		JOY_BUTTON_LEFT_SHOULDER: world.surv.select(posmod(world.surv.sel - 1, world.surv.hotbar.size()))
		JOY_BUTTON_RIGHT_SHOULDER: world.surv.select(posmod(world.surv.sel + 1, world.surv.hotbar.size()))
		JOY_BUTTON_LEFT_STICK: sprint = not sprint
		JOY_BUTTON_RIGHT_STICK: p.toggle_view()
		JOY_BUTTON_DPAD_UP: if world.ride: world.ride.toggle()
		JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_BACK, JOY_BUTTON_TOUCHPAD: world.map.toggle()
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			var d := -1.0 if b == JOY_BUTTON_DPAD_LEFT else 1.0
			if world.build.ghost: world.build.ghost_rot += d * PI / 4.0
			elif not p.first_person: p.cam_dist = clampf(p.cam_dist + d * 0.4, 1.4, 6.0)
		JOY_BUTTON_START: world.title.show_pause()
	get_viewport().set_input_as_handled()

func _attack() -> void:
	if world.build.ghost: world.build.try_place()
	else: world.player._act()

func _back() -> void:
	if world.title.mode == "pause": world.title._resume()
	elif world.ui.open: world.ui.toggle()
	elif world.map.visible: world.map.toggle()
	else:
		# Titel- und Untermenüs hören auf Esc
		var k := InputEventKey.new(); k.keycode = KEY_ESCAPE; k.pressed = true; k.device = -2
		var k2: InputEventKey = k.duplicate(); k2.pressed = false
		Input.parse_input_event(k); Input.parse_input_event(k2)

func _win(p: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * p

func _click(down: bool, btn := MOUSE_BUTTON_LEFT) -> void:
	if btn == MOUSE_BUTTON_LEFT:
		if down == _click_down: return
		_click_down = down
	var m := InputEventMouseButton.new()
	m.device = -2   # eigene Markierung: kommt vom Controller, nicht von der Maus
	m.button_index = btn; m.pressed = down
	m.position = _win(cur); m.global_position = m.position
	m.button_mask = (MOUSE_BUTTON_MASK_LEFT if btn == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if down else 0
	Input.parse_input_event(m)

## Welche Oberfläche gerade vorne liegt: nur dort wird gesprungen (nicht auf Knöpfe hinter einem Fenster)
func _scope() -> Node:
	if world.title.mode != "": return world.title
	if _startwahl(): return world.startwahl._root
	if world.ui.open: return world.ui.modal if world.ui.modal and is_instance_valid(world.ui.modal) else world.ui
	if world.map.visible: return world.map
	return null

## Bedienbare Felder: Knöpfe, Regler, Eingabefelder und Inventar-Felder (Control mit eigenem Klick-Handler)
func targets() -> Array:
	var sc := _scope()
	if sc == null: return []
	var vr: Rect2 = get_viewport().get_visible_rect()
	var out := []
	for n in sc.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.mouse_filter == Control.MOUSE_FILTER_IGNORE: continue
		var ok: bool = (c is BaseButton and not (c as BaseButton).disabled) or c is Slider or c is LineEdit or (c is PanelContainer and c.gui_input.get_connections().size() > 0)
		if not ok: continue
		var r := c.get_global_rect()
		if r.size.x < 4 or not vr.has_point(r.get_center()): continue
		var p := c.get_parent()
		var clipped := false
		while p is Control:
			if (p as Control).clip_contents and not (p as Control).get_global_rect().has_point(r.get_center()): clipped = true; break
			p = p.get_parent()
		if not clipped: out.append(c)
	return out

## D-Pad: Zeiger springt zum nächsten Feld in dieser Richtung; gibt es keins, wird die Liste weitergerollt
func snap(d: Vector2) -> void:
	var best: Control = null
	var bs := INF
	for c in targets():
		var v: Vector2 = (c as Control).get_global_rect().get_center() - cur
		var along := v.dot(d)
		if along < 6.0: continue
		var s := along + absf(v.cross(d)) * 2.5
		if s < bs: bs = s; best = c
	if best:
		_move_to(best.get_global_rect().get_center())
	elif d.y != 0.0:
		for i in 3: _wheel(d.y < 0.0)

func _move_to(p: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.device = -2
	m.relative = p - cur; cur = p
	m.position = _win(cur); m.global_position = m.position
	Input.parse_input_event(m)
	_cv.queue_redraw()

## Rechtsklick unter dem Zeiger: direkt an das Feld (bzw. seinen nächsten Eltern-Knoten mit Klick-Handler) geben.
## shortcut: ein über parse_input_event erzeugter Rechtsklick kam in Godot 4.5 nicht beim Feld an – daher direkt; ersetzen, falls das behoben ist.
func _info() -> void:
	var c: Node = get_viewport().gui_get_hovered_control()
	while c is Control and c.gui_input.get_connections().is_empty(): c = c.get_parent()
	if not c is Control: return
	var m := InputEventMouseButton.new(); m.device = -2; m.button_index = MOUSE_BUTTON_RIGHT; m.pressed = true
	m.position = (c as Control).get_global_transform_with_canvas().affine_inverse() * cur; m.global_position = cur
	(c as Control).gui_input.emit(m)

func _wheel(up: bool) -> void:
	for down in [true, false]:
		var m := InputEventMouseButton.new(); m.device = -2
		m.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN; m.pressed = down
		m.position = _win(cur); m.global_position = m.position
		Input.parse_input_event(m)

var _wheel_t := 0.0
var _ax := {}           # Achse -> Wert, aus den Ereignissen mitgeschrieben
var _bt := {}           # gedrückte Tasten

func _process(dt: float) -> void:
	if not active:
		move = Vector2.ZERO
		return
	var ls := Vector2(_ax.get(JOY_AXIS_LEFT_X, 0.0), _ax.get(JOY_AXIS_LEFT_Y, 0.0))
	var rs := Vector2(_ax.get(JOY_AXIS_RIGHT_X, 0.0), _ax.get(JOY_AXIS_RIGHT_Y, 0.0))
	ls = Vector2.ZERO if ls.length() < DZ else ls.limit_length(1.0)
	rs = Vector2.ZERO if rs.length() < DZ else rs.limit_length(1.0)
	block = float(_ax.get(JOY_AXIS_TRIGGER_LEFT, 0.0)) > 0.4
	if _menu():
		move = Vector2.ZERO; jump = false
		var v := ls
		if v != Vector2.ZERO:
			var vr: Vector2 = get_viewport().get_visible_rect().size
			cur = (cur + v * CUR * dt).clamp(Vector2.ZERO, vr)
			var m := InputEventMouseMotion.new(); m.device = -2
			m.position = _win(cur); m.global_position = m.position; m.relative = v
			m.button_mask = MOUSE_BUTTON_MASK_LEFT if _click_down else 0
			Input.parse_input_event(m)
		_wheel_t -= dt
		if absf(rs.y) > 0.5 and _wheel_t <= 0.0:
			_wheel(rs.y < 0.0); _wheel_t = 0.08
	else:
		move = ls
		var p = world.player
		if _l1_t >= 0.0:
			_l1_t += dt
			if _l1_t >= 0.25 and world.befehle and not world.befehle.open: world.befehle.open_wheel("pad"); _l1_t = -1.0
		if world.befehle and world.befehle.open: rs = Vector2.ZERO   # rechter Stick zeigt im Rad statt die Kamera zu drehen
		if rs != Vector2.ZERO and p:
			var sn: float = float(world.opt("sens"))
			p.yaw -= rs.x * LOOK * sn * dt
			p.pitch = clampf(p.pitch - rs.y * LOOK * 0.7 * sn * dt * (-1.0 if world.opt("invert") else 1.0), -1.35, 1.2)
		if _sq_t >= 0.0:
			_sq_t += dt
			if _sq_t >= HOLD:
				_sq_t = -1.0
				if world.target.get("k", "") == "piece": world.build.demolish(world.target["i"])
	_cv.queue_redraw()

func _paint() -> void:
	if not active or not _menu(): return
	# Zeiger: silberner Pfeil mit dunklem Rand
	var c := cur
	var pts := PackedVector2Array([c, c + Vector2(0, 26), c + Vector2(7, 20), c + Vector2(12, 31), c + Vector2(17, 29), c + Vector2(12, 18), c + Vector2(20, 18)])
	_cv.draw_colored_polygon(pts, Color(0.86, 0.9, 0.96))
	pts.append(c)
	_cv.draw_polyline(pts, Color(0.05, 0.08, 0.16), 2.0, true)
