extends CanvasLayer
## Spieloberfläche Etappe 1: Statusleisten, Werkzeugleiste, Aktions-Hinweis, Sammelanzeige, Inventar/Herstellen (Tab).

var surv   # survival.gd
var bars := {}
var slots: Array = []
var prompt: Label
var notes: VBoxContainer
var panel: PanelContainer
var inv_box: GridContainer
var craft_box: VBoxContainer
var build_box: VBoxContainer
var chest_panel: PanelContainer
var chest_p: Dictionary = {}
var open := false
var _hb: HBoxContainer

const WOOD := Color(0.16, 0.11, 0.07, 0.82)
const EDGE := Color(0.55, 0.42, 0.26)

static func box(bg: Color, edge := EDGE, r := 8, b := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = edge
	s.set_border_width_all(b); s.set_corner_radius_all(r); s.set_content_margin_all(8)
	return s

static func lbl(t: String, size := 16, col := Color(0.96, 0.92, 0.84)) -> Label:
	var l := Label.new(); l.text = t
	l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85)); l.add_theme_constant_override("outline_size", 5)
	return l

func setup(s) -> void:
	surv = s
	surv.changed.connect(refresh)
	# Statusleisten oben links
	var st := VBoxContainer.new(); st.position = Vector2(16, 16); st.add_theme_constant_override("separation", 4); add_child(st)
	for k in [["hp", "Leben", Color(0.80, 0.22, 0.18)], ["hun", "Hunger", Color(0.86, 0.55, 0.20)], ["thr", "Durst", Color(0.25, 0.55, 0.88)], ["sta", "Ausdauer", Color(0.88, 0.78, 0.25)]]:
		var row := HBoxContainer.new(); st.add_child(row)
		var n := lbl(k[1], 14); n.custom_minimum_size.x = 74; row.add_child(n)
		var pb := ProgressBar.new(); pb.custom_minimum_size = Vector2(190, 16); pb.max_value = 100; pb.show_percentage = false
		pb.add_theme_stylebox_override("background", box(Color(0, 0, 0, 0.55), Color(0.2, 0.15, 0.1), 5, 1))
		pb.add_theme_stylebox_override("fill", box(k[2], k[2].darkened(0.3), 5, 1))
		row.add_child(pb); bars[k[0]] = pb
	# Werkzeugleiste unten Mitte
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 6); add_child(hb)
	_hb = hb
	for i in 9:
		var p := PanelContainer.new(); p.custom_minimum_size = Vector2(78 if "--touch" in OS.get_cmdline_user_args() or OS.has_feature("mobile") else 96, 62)
		var l := lbl("", 12); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD; p.add_child(l); hb.add_child(p); slots.append([p, l])
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		p.gui_input.connect(func(ev: InputEvent): if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT: surv.select(i))
	# Aktions-Hinweis
	prompt = lbl("", 18); add_child(prompt)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); prompt.position.y -= 100
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Sammelanzeige rechts
	notes = VBoxContainer.new(); add_child(notes)
	notes.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT); notes.position.x -= 230
	_build_panel()
	refresh()

func _build_panel() -> void:
	panel = PanelContainer.new(); panel.add_theme_stylebox_override("panel", box(Color(0.12, 0.085, 0.05, 0.93), EDGE, 12, 3))
	add_child(panel); panel.visible = false
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(900, 520)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 18); panel.add_child(h)
	var left := VBoxContainer.new(); left.custom_minimum_size.x = 360; h.add_child(left)
	left.add_child(lbl("Vorräte  (Essen anklicken = essen)", 20, Color(1, 0.86, 0.55)))
	inv_box = GridContainer.new(); inv_box.columns = 2; left.add_child(inv_box)
	var sp := Control.new(); sp.custom_minimum_size.y = 14; left.add_child(sp)
	left.add_child(lbl("Bauen  (Hammer)", 20, Color(1, 0.86, 0.55)))
	build_box = VBoxContainer.new(); left.add_child(build_box)
	var right := VBoxContainer.new(); right.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(right)
	right.add_child(lbl("Herstellen", 20, Color(1, 0.86, 0.55)))
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(480, 440); right.add_child(sc)
	craft_box = VBoxContainer.new(); craft_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(craft_box)

func toggle() -> void:
	if chest_panel and chest_panel.visible: return close_chest()
	open = not open
	panel.visible = open
	_cap(not open)
	refresh()
	panel.position = (get_viewport().get_visible_rect().size - panel.size) / 2.0

func refresh() -> void:
	if not surv: return
	bars["hp"].value = surv.hp; bars["hun"].value = surv.hun; bars["thr"].value = surv.thr; bars["sta"].value = surv.sta
	for i in 9:
		var t: String = surv.hotbar[i]
		var p: PanelContainer = slots[i][0]; var l: Label = slots[i][1]
		var name: String = surv.NM.get(t, t) if t != "" else ""
		var d: int = int(surv.tools.get(t, 0))
		l.text = "%d\n%s%s" % [i + 1, name, ("\n%d" % d) if d > 0 else ""]
		p.add_theme_stylebox_override("panel", box(Color(0.32, 0.22, 0.10, 0.9) if i == surv.sel else WOOD, Color(1, 0.82, 0.4) if i == surv.sel else EDGE, 8, 3 if i == surv.sel else 2))
	if open: _fill_panel()

func _fill_panel() -> void:
	for c in build_box.get_children(): c.queue_free()
	var bd = surv.world.build
	for id in bd.ALLOWED:
		var b := Button.new(); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.add_theme_font_size_override("font_size", 15)
		b.text = "%s   –   %s" % [bd.pname(id), bd._cost_txt(bd.cost(id))]
		b.disabled = not surv.owns("ham") or not surv.has_cost(bd.cost(id))
		if not b.disabled: b.add_theme_color_override("font_color", Color(1, 0.9, 0.55))
		b.pressed.connect(func(): toggle(); bd.start(id))
		build_box.add_child(b)
	if not surv.owns("ham"): build_box.add_child(lbl("Du brauchst einen Hammer.", 13, Color(0.7, 0.6, 0.5)))
	for c in inv_box.get_children(): c.queue_free()
	for c in craft_box.get_children(): c.queue_free()
	var keys: Array = surv.inv.keys().filter(func(k): return int(surv.inv[k]) > 0)
	keys.sort()
	if keys.is_empty(): inv_box.add_child(lbl("Leer – sammle Holz, Steine, Beeren …", 15))
	for k in keys:
		var b := Button.new(); b.text = "%s  × %d" % [surv.NM.get(k, k), int(surv.inv[k])]
		b.custom_minimum_size = Vector2(170, 34); b.add_theme_font_size_override("font_size", 15)
		if surv.EAT.has(k): b.text += "  (essen)"; b.pressed.connect(func(): surv.eat(k))
		else: b.disabled = true
		inv_box.add_child(b)
	for r in surv.recipes:
		var why: String = surv.recipe_ok(r)
		if why == "Verbesserung": continue
		var cost := ", ".join(r["c"].keys().map(func(k): return "%d %s" % [int(r["c"][k]), surv.NM.get(k, k)]))
		var b := Button.new(); b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 15); b.custom_minimum_size.y = 34
		var have: bool = r.has("id") and surv.owns(String(r["id"]))
		b.text = "%s   –   %s%s" % [r["nm"], cost, ("   (" + why + ")") if why != "" else ("   vorhanden" if have else "")]
		b.tooltip_text = r.get("ds", "")
		b.disabled = why != "" or not surv.has_cost(r["c"])
		if not b.disabled: b.add_theme_color_override("font_color", Color(1, 0.9, 0.55))
		b.pressed.connect(func(): surv.craft(r))
		if why == "": craft_box.add_child(b)
	for r in surv.recipes:   # gesperrte Rezepte unten, ausgegraut
		var why: String = surv.recipe_ok(r)
		if why == "" or why == "Verbesserung": continue
		var l := lbl("%s – %s" % [r["nm"], why], 13, Color(0.6, 0.55, 0.48)); craft_box.add_child(l)

func _touch_on() -> bool:
	return surv.world != null and surv.world.touch != null and surv.world.touch.on

func _cap(c: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if c and not _touch_on() else Input.MOUSE_MODE_VISIBLE

func set_prompt(t: String) -> void:
	if _touch_on(): t = t.replace("E  ", "")
	if prompt.text != t:
		prompt.text = t
		prompt.position.x = (get_viewport().get_visible_rect().size.x - prompt.get_minimum_size().x) / 2.0

## „+2 Beeren“ rechts einblenden, gleiche Ware wird zusammengezählt
var _note := {}
func note(name: String, n: int) -> void:
	if _note.has(name) and is_instance_valid(_note[name][0]):
		_note[name][1] += n; _note[name][0].text = "+%d %s" % [_note[name][1], name]; _note[name][2] = 2.6
		return
	var l := lbl("+%d %s" % [n, name], 18, Color(1, 0.95, 0.7)); notes.add_child(l)
	_note[name] = [l, n, 2.6]

func _process(dt: float) -> void:
	if surv: bars["sta"].value = surv.sta
	var vs := get_viewport().get_visible_rect().size
	_hb.position = Vector2((vs.x - _hb.size.x) / 2.0, vs.y - _hb.size.y - 14.0)
	prompt.position = Vector2((vs.x - prompt.size.x) / 2.0, vs.y - _hb.size.y - 60.0)
	for k in _note.keys():
		_note[k][2] -= dt
		if _note[k][2] <= 0.0:
			if is_instance_valid(_note[k][0]): _note[k][0].queue_free()
			_note.erase(k)


# ---------- Truhe ----------
func open_chest(p: Dictionary) -> void:
	chest_p = p
	if chest_panel == null:
		chest_panel = PanelContainer.new(); chest_panel.add_theme_stylebox_override("panel", box(Color(0.12, 0.085, 0.05, 0.93), EDGE, 12, 3))
		chest_panel.custom_minimum_size = Vector2(820, 460); add_child(chest_panel)
	open = true; chest_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fill_chest()
	chest_panel.position = (get_viewport().get_visible_rect().size - chest_panel.size) / 2.0

func close_chest() -> void:
	chest_panel.visible = false; open = false
	_cap(true)
	surv.save_game()

func _fill_chest() -> void:
	for c in chest_panel.get_children(): c.queue_free()
	var st: Dictionary = chest_p["store"]
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 24); chest_panel.add_child(h)
	for side in [0, 1]:
		var col := VBoxContainer.new(); col.custom_minimum_size.x = 380; h.add_child(col)
		col.add_child(lbl("Dein Inventar" if side == 0 else "Truhe", 20, Color(1, 0.86, 0.55)))
		var all := Button.new(); all.text = "Alles einlagern  →" if side == 0 else "←  Alles nehmen"; all.add_theme_font_size_override("font_size", 15)
		all.pressed.connect(func(): _move_all(side)); col.add_child(all)
		var src: Dictionary = surv.inv if side == 0 else st
		var keys: Array = src.keys().filter(func(k): return int(src[k]) > 0); keys.sort()
		if keys.is_empty(): col.add_child(lbl("leer", 14, Color(0.7, 0.62, 0.52)))
		for k in keys:
			var row := HBoxContainer.new(); col.add_child(row)
			var l := lbl("%s × %d" % [surv.NM.get(k, k), int(src[k])], 15); l.custom_minimum_size.x = 200; row.add_child(l)
			for n in [1, 5, 999]:
				var b := Button.new(); b.text = ("→ " if side == 0 else "← ") + ("alle" if n == 999 else str(n)); b.add_theme_font_size_override("font_size", 13)
				b.pressed.connect(func(): _move(k, n, side)); row.add_child(b)
	var x := Button.new(); x.text = "Schließen (Tab)"; x.pressed.connect(close_chest); chest_panel.get_child(0).add_child(x)

func _move(k: String, n: int, side: int) -> void:
	var st: Dictionary = chest_p["store"]
	var src: Dictionary = surv.inv if side == 0 else st
	var dst: Dictionary = st if side == 0 else surv.inv
	var m := mini(n, int(src.get(k, 0)))
	src[k] = int(src.get(k, 0)) - m; dst[k] = int(dst.get(k, 0)) + m
	surv.changed.emit(); _fill_chest()

func _move_all(side: int) -> void:
	var src: Dictionary = surv.inv if side == 0 else chest_p["store"]
	for k in src.keys(): _move(k, 999, side)

## Treffer: roter Rand blitzt auf
var _hurt: ColorRect
func hurt() -> void:
	if _hurt == null:
		_hurt = ColorRect.new(); _hurt.color = Color(0.7, 0.0, 0.0, 0.0); _hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hurt.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(_hurt); move_child(_hurt, 0)
	_hurt.color.a = 0.35
	var tw := create_tween(); tw.tween_property(_hurt, "color:a", 0.0, 0.45)

## Bildschirm abdunkeln und wieder aufhellen (Schlafen)
var _fade: ColorRect
func fade(t: float) -> void:
	if _fade == null:
		_fade = ColorRect.new(); _fade.color = Color(0, 0, 0, 0); _fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(_fade)
	var tw := create_tween(); tw.tween_property(_fade, "color:a", 1.0, t); tw.tween_interval(0.6); tw.tween_property(_fade, "color:a", 0.0, t)
