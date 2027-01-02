extends CanvasLayer
## Spieloberfläche: Statusleisten, Werkzeugleiste mit Symbolen, Aktions-Hinweis, Sammelanzeige,
## Menü mit Reitern (Inventar, Herstellen, Bauen, Siedlung, Forschung, Reich). Aussehen: scripts/ui_theme.gd.

const UT := preload("res://scripts/ui_theme.gd")
var surv   # survival.gd
var bars := {}
var slots: Array = []
var prompt: Label
var prompt_box: PanelContainer
var prompt_key: TextureRect
var prompt_keyl: Label
var notes: VBoxContainer
var panel: PanelContainer
var inv_box: GridContainer
var craft_box: VBoxContainer
var build_box: VBoxContainer
var chest_panel: PanelContainer
var chest_p: Dictionary = {}
var open := false
var _hb: HBoxContainer
var sel_name: Label
var _sel_t := 0.0

const WOOD := Color(0.07, 0.09, 0.14, 0.78)   # Glas (Name bleibt)
const EDGE := Color(1, 1, 1, 0.16)

## Rahmen: große Fenster bekommen den Leder-/Goldrahmen, kleine Elemente eine schlichte Fläche
static func box(bg: Color, edge := EDGE, r := 8, b := 2) -> StyleBox:
	if b >= 3 and bg.get_luminance() < 0.4: return UT.panel()
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = edge
	s.set_border_width_all(mini(b, 2)); s.set_corner_radius_all(r); s.set_content_margin_all(10)
	s.anti_aliasing = true
	if b >= 3: s.shadow_color = Color(0, 0, 0, 0.45); s.shadow_size = 12; s.set_content_margin_all(22)
	return s

static func lbl(t: String, size := 16, col := UT.TEXT) -> Label:
	var l := Label.new(); l.text = t
	l.add_theme_font_size_override("font_size", size + 1)
	if size >= 22:
		l.add_theme_font_override("font", UT.font_title())
		if col.is_equal_approx(Color(1, 0.86, 0.55)) or col.is_equal_approx(Color(1, 0.82, 0.4)): col = UT.GOLD
	if col.is_equal_approx(Color(1, 0.86, 0.55)): col = UT.GOLD
	l.add_theme_color_override("font_color", col)
	return l

## Text über der 3D-Welt (mit Kontur, damit er überall lesbar bleibt)
static func hud_lbl(t: String, size := 16, col := Color(0.97, 0.98, 1.0)) -> Label:
	var l := Label.new(); l.text = t
	l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.85)); l.add_theme_constant_override("outline_size", 6)
	return l

func _mobile() -> bool: return "--touch" in OS.get_cmdline_user_args() or OS.has_feature("mobile")

func setup(s) -> void:
	surv = s
	get_tree().node_added.connect(_on_node_added)
	# leichte Kino-Vignette über der Welt (unter dem HUD) – Blick wird zur Mitte geführt
	var vg := TextureRect.new(); vg.texture = UT.tex("vignette"); vg.set_anchors_preset(Control.PRESET_FULL_RECT)
	vg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; vg.mouse_filter = Control.MOUSE_FILTER_IGNORE; vg.modulate.a = 0.28; add_child(vg)
	surv.changed.connect(refresh)
	# Statusleisten oben links: Symbol + Leiste
	var st := VBoxContainer.new(); st.name = "Status"; st.visible = false; st.position = Vector2(18, 16)   # ersetzt durch hud_web.gd, Leisten bleiben als Datenquelle
	st.add_theme_constant_override("separation", 5); add_child(st)
	for k in [["hp", "Leben"], ["hun", "Hunger"], ["thr", "Durst"], ["sta", "Ausdauer"]]:
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); st.add_child(row)
		var ic := TextureRect.new(); ic.texture = UT.icon("_" + k[0]); ic.custom_minimum_size = Vector2(26, 26)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; ic.tooltip_text = k[1]
		row.add_child(ic)
		var pb := ProgressBar.new(); pb.custom_minimum_size = Vector2(200, 16); pb.max_value = 100; pb.show_percentage = false
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.add_theme_stylebox_override("fill", UT.bar_fill(k[0])); row.add_child(pb); bars[k[0]] = pb
	# Werkzeugleiste unten Mitte
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 6); add_child(hb)
	_hb = hb
	var sz := 72.0 if _mobile() else 66.0
	for i in 9:
		var p := PanelContainer.new(); p.custom_minimum_size = Vector2(sz, sz)
		p.add_theme_stylebox_override("panel", UT.slot())
		var c := Control.new(); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(c)
		var ic := TextureRect.new(); ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.set_anchors_preset(Control.PRESET_FULL_RECT); ic.offset_left = 6; ic.offset_top = 6; ic.offset_right = -6; ic.offset_bottom = -8
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(ic)
		var num := hud_lbl(str(i + 1), 13, Color(1, 1, 1, 0.6)); num.position = Vector2(2, -4); c.add_child(num)
		var dur := ProgressBar.new(); dur.show_percentage = false; dur.max_value = 1.0; dur.custom_minimum_size = Vector2(0, 5)
		dur.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); dur.offset_top = -5; dur.offset_left = 6; dur.offset_right = -6
		var dbg := StyleBoxFlat.new(); dbg.bg_color = Color(0, 0, 0, 0.6); dbg.set_corner_radius_all(2); dur.add_theme_stylebox_override("background", dbg)
		var dfl := StyleBoxFlat.new(); dfl.bg_color = Color(0.6, 0.85, 0.5); dfl.set_corner_radius_all(2); dur.add_theme_stylebox_override("fill", dfl)
		dur.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(dur)
		hb.add_child(p); slots.append([p, ic, dur, dfl])
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		p.gui_input.connect(func(ev: InputEvent): if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT: surv.select(i))
	sel_name = hud_lbl("", 18, UT.GOLD); sel_name.add_theme_font_override("font", UT.font_bold()); add_child(sel_name)
	# Aktions-Hinweis: Tastenkappe + Text auf dunkler Pille
	prompt_box = PanelContainer.new(); prompt_box.add_theme_stylebox_override("panel", UT.sb("pill", 14, Vector4(10, 4, 18, 4))); add_child(prompt_box)
	var ph := HBoxContainer.new(); ph.add_theme_constant_override("separation", 10); prompt_box.add_child(ph)
	prompt_key = TextureRect.new(); prompt_key.texture = UT.tex("keycap"); prompt_key.custom_minimum_size = Vector2(32, 32)
	prompt_key.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; prompt_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER; ph.add_child(prompt_key)
	prompt_keyl = Label.new(); prompt_keyl.add_theme_font_override("font", UT.font_bold()); prompt_keyl.add_theme_font_size_override("font_size", 18)
	prompt_keyl.add_theme_color_override("font_color", UT.INK); prompt_keyl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_keyl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; prompt_keyl.set_anchors_preset(Control.PRESET_FULL_RECT); prompt_keyl.offset_bottom = -3
	prompt_key.add_child(prompt_keyl)
	prompt = Label.new(); prompt.add_theme_font_size_override("font_size", 19); prompt.add_theme_color_override("font_color", UT.TEXT)
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; ph.add_child(prompt)
	prompt_box.visible = false
	# Sammelanzeige rechts
	notes = VBoxContainer.new(); notes.add_theme_constant_override("separation", 4); add_child(notes)
	notes.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT); notes.position.x -= 250
	_build_panel()
	refresh()

var tab := 0
var tab_btns: Array = []
var pages: Array = []
var build_cat := 0
var page_title: Label
const TABS := ["Inventar", "Herstellen", "Bauen", "Siedlung", "Forschung", "Reich"]
const TAB_IC := ["_inv", "_craft", "_build", "_settle", "_research", "_realm"]

func _build_panel() -> void:
	panel = PanelContainer.new(); add_child(panel); panel.visible = false
	panel.custom_minimum_size = Vector2(1080, 640)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); panel.add_child(v)
	var tb := HBoxContainer.new(); tb.add_theme_constant_override("separation", 4); v.add_child(tb)
	for i in TABS.size():
		var b := Button.new(); b.text = TABS[i]; b.theme_type_variation = "TabButton"; b.toggle_mode = true
		b.icon = UT.icon(TAB_IC[i]); b.add_theme_constant_override("icon_max_width", 24)
		b.custom_minimum_size = Vector2(170, 48); b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(func(): tab = i; _fill_panel())
		tb.add_child(b); tab_btns.append(b)
		# Banner-Spitze unter dem aktiven Reiter (Variante A)
		var tip := Polygon2D.new(); tip.name = "Tip"; tip.polygon = PackedVector2Array([Vector2(-11, -1), Vector2(11, -1), Vector2(0, 9)]); tip.color = Color(0.11, 0.25, 0.45)
		var tl := Line2D.new(); tl.points = PackedVector2Array([Vector2(-11, -1), Vector2(0, 9), Vector2(11, -1)]); tl.width = 1.5; tl.default_color = UT.GOLD; tip.add_child(tl)
		tip.visible = false; b.add_child(tip)
		b.resized.connect(func(): tip.position = Vector2(b.size.x / 2.0, b.size.y))
	var hs := HSeparator.new(); v.add_child(hs)
	for i in TABS.size():
		var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(1030, 520); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		v.add_child(sc); pages.append(sc)
		var inner := VBoxContainer.new(); inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL; inner.add_theme_constant_override("separation", 8); sc.add_child(inner)
	var p0: VBoxContainer = pages[0].get_child(0)
	_detail = PanelContainer.new(); _detail.theme_type_variation = "Card"; _detail.visible = false; p0.add_child(_detail)
	equip = preload("res://scripts/equip_ui.gd").new(); equip.name = "Equip"; p0.add_child(equip); equip.setup(self)
	var wr := HBoxContainer.new(); wr.name = "Gewicht"; wr.add_theme_constant_override("separation", 12); p0.add_child(wr)
	wr.add_child(icon_rect("_bag", 30))
	var wl := lbl("", 17, UT.TEXT); wl.name = "L"; wl.custom_minimum_size.x = 330; wr.add_child(wl)
	var wb := ProgressBar.new(); wb.name = "B"; wb.show_percentage = false; wb.custom_minimum_size = Vector2(320, 14); wb.size_flags_vertical = Control.SIZE_SHRINK_CENTER; wr.add_child(wb)
	_sup_hint = _section("Vorräte", "Antippen für Infos" if _mobile() else "Klick zum Essen · Rechtsklick für Infos"); p0.add_child(_sup_hint)
	inv_box = GridContainer.new(); inv_box.columns = 12; inv_box.add_theme_constant_override("h_separation", 8); inv_box.add_theme_constant_override("v_separation", 8); p0.add_child(inv_box)
	p0.add_child(_section("Werkzeuge & Ausrüstung", ""))
	var tg := GridContainer.new(); tg.columns = 12; tg.name = "Tools"; tg.add_theme_constant_override("h_separation", 8); tg.add_theme_constant_override("v_separation", 8); p0.add_child(tg)
	p0.add_child(_section("Fertigkeiten", "Erfahrung aus Arbeit und Kampf – jede Stufe gibt einen Punkt"))
	var sk := VBoxContainer.new(); sk.name = "Skills"; sk.add_theme_constant_override("separation", 8); p0.add_child(sk)
	craft_box = pages[1].get_child(0)
	build_box = pages[2].get_child(0)
	extra_box = pages[3].get_child(0)

var extra_box: VBoxContainer
var equip   # equip_ui.gd: Ausrüstungs-Plätze mit Figur-Vorschau
var _detail: PanelContainer   # Touch: Infokarte zum angetippten Gegenstand (statt Maus-Tooltip)

## Infokarte: Symbol, Name, Anzahl/Zustand, Wirkung und die passende Aktion als großer Knopf
func show_detail(k: String, n: int, info: String, act: String, cb: Callable, can := true) -> void:
	for c in _detail.get_children(): c.queue_free()
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 16); _detail.add_child(h)
	h.add_child(icon_rect(k, 72))
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(v)
	var t := lbl(String(surv.NM.get(k, k)) + ("  ×%d" % n if n > 1 else ""), 22); t.add_theme_font_override("font", UT.font_bold()); v.add_child(t)
	if info != "":
		var il := lbl(info, 17, UT.TEXT_DIM); il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; il.custom_minimum_size.x = 400; v.add_child(il)
	if act != "":
		var b := Button.new(); b.text = act; b.custom_minimum_size = Vector2(220, 60); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 20); b.disabled = not can
		if can: b.theme_type_variation = "PrimaryButton"
		b.pressed.connect(func():
			cb.call(); _fill_panel()
			var left: int = surv.count(k) if not surv.tools.has(k) else 1
			if left <= 0: _detail.visible = false
			else: t.text = String(surv.NM.get(k, k)) + ("  ×%d" % left if left > 1 else ""))
		h.add_child(b)
	if k != "hand" and surv.world and surv.world.boden:   # auf den Boden legen: einzeln oder alles
		var wv := VBoxContainer.new(); wv.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(wv)
		for w in ([1, 0] if n > 1 else [1]):
			var wb := Button.new(); wb.text = "Alles hinwerfen" if w == 0 else ("1 hinwerfen" if n > 1 else "Hinwerfen"); wb.custom_minimum_size = Vector2(170, 48); wv.add_child(wb)
			wb.pressed.connect(func():
				if not surv.world.boden.ablegen(k, w if w > 0 else surv.count(k)): return
				_fill_panel()
				var rest: int = surv.count(k) if not surv.tools.has(k) else 0
				if rest <= 0: _detail.visible = false
				else: t.text = String(surv.NM.get(k, k)) + ("  ×%d" % rest if rest > 1 else ""))
	var x := Button.new(); x.text = "✕"; x.custom_minimum_size = Vector2(60, 60); x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	x.pressed.connect(func(): _detail.visible = false); h.add_child(x)
	_detail.visible = true

## Antippen/Klicken eines Felds: PC = sofort handeln (Rechtsklick = Infos), Touch = Infokarte
func _slot_input(sl: Control, on_click: Callable, on_info: Callable) -> void:
	sl.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			if _touch_on() or _mobile() or ev.button_index == MOUSE_BUTTON_RIGHT: on_info.call()
			elif ev.button_index == MOUSE_BUTTON_LEFT: on_click.call()
		elif ev is InputEventScreenTouch and ev.pressed: on_info.call())

## Abschnitts-Überschrift: Titel in Cinzel + leise Unterzeile
func _section(t: String, sub: String) -> Control:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 14)
	var l := UT.title_label(t, 21); h.add_child(l)
	if sub != "":
		var s2 := lbl(sub, 15, UT.TEXT_DIM); s2.size_flags_vertical = Control.SIZE_SHRINK_END; h.add_child(s2)
	return h

## Kleines Symbol
func icon_rect(k: String, sz := 28.0) -> TextureRect:
	var i := TextureRect.new(); i.texture = UT.icon(k); i.custom_minimum_size = Vector2(sz, sz)
	i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return i

## Abzeichen (Status), farbig umrandet
func badge(t: String, col: Color) -> PanelContainer:
	var pc := PanelContainer.new(); var st := StyleBoxFlat.new()
	st.bg_color = Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.9); st.border_color = col; st.set_border_width_all(1); st.set_corner_radius_all(10)
	st.content_margin_left = 10; st.content_margin_right = 10; st.content_margin_top = 1; st.content_margin_bottom = 2
	pc.add_theme_stylebox_override("panel", st); pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := lbl(t, 14, col); l.add_theme_font_override("font", UT.font_bold()); pc.add_child(l)
	return pc

## Schmale Leiste mit Symbol (z. B. Hunger, Laune, Beziehung)
func mini_bar(ic: String, v: float, kind: String, w := 120.0, mx := 100.0) -> HBoxContainer:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 5)
	if ic != "": h.add_child(icon_rect(ic, 20))
	var pb := ProgressBar.new(); pb.custom_minimum_size = Vector2(w, 12); pb.max_value = mx; pb.value = v; pb.show_percentage = false
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER; pb.add_theme_stylebox_override("fill", UT.bar_fill(kind)); h.add_child(pb)
	return h

## Überschriftskarte oben auf einer Seite
func header_card(ic: String, title: String, sub: String) -> PanelContainer:
	var pc := PanelContainer.new(); pc.theme_type_variation = "Card"
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 16); pc.add_child(h)
	h.add_child(icon_rect(ic, 56))
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 2); h.add_child(v)
	v.add_child(UT.title_label(title, 26))
	if sub != "": v.add_child(lbl(sub, 16, UT.TEXT_DIM))
	pc.set_meta("v", v); pc.set_meta("h", h)
	return pc

## Fenster (Händler, Hof, Bittsteller, Belohnung …): abgedunkelter Hintergrund,
## Kopfzeile mit Symbol, Titel, Untertitel und Schließen-Knopf. Gibt den Inhaltsbereich zurück.
func window(title: String, ic: String, w: float, sub := "", max_h := 0.0, closable := true) -> VBoxContainer:
	close_window(false)
	if panel and panel.visible: panel.visible = false
	var vsz: Vector2 = get_viewport().get_visible_rect().size
	var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_STOP; add_child(root)
	var dim := ColorRect.new(); dim.color = Color(0.03, 0.02, 0.01, 0.0); dim.set_anchors_preset(Control.PRESET_FULL_RECT); root.add_child(dim)
	var vig := TextureRect.new(); vig.texture = UT.tex("vignette"); vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; vig.mouse_filter = Control.MOUSE_FILTER_IGNORE; vig.modulate.a = 0.0; root.add_child(vig)
	var cc := CenterContainer.new(); cc.set_anchors_preset(Control.PRESET_FULL_RECT); cc.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(cc)
	var pc := PanelContainer.new(); pc.add_theme_stylebox_override("panel", UT.panel()); pc.custom_minimum_size.x = minf(w, vsz.x - 24.0); cc.add_child(pc)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); pc.add_child(v)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 14); v.add_child(h)
	if ic != "": h.add_child(icon_rect(ic, 44))
	var tv := VBoxContainer.new(); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tv.add_theme_constant_override("separation", 0)
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(tv)
	tv.add_child(UT.title_label(title, 26))
	var sl := lbl(sub, 15, UT.TEXT_DIM); sl.visible = sub != ""; tv.add_child(sl); root.set_meta("sub", sl)
	if closable:
		var x := Button.new(); x.icon = UT.icon("_close"); x.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER; x.add_theme_constant_override("icon_max_width", 22); x.custom_minimum_size = Vector2(46, 46)
		x.size_flags_vertical = Control.SIZE_SHRINK_CENTER; x.tooltip_text = "Schließen"; x.pressed.connect(close_window); h.add_child(x)
	v.add_child(HSeparator.new())
	var body := VBoxContainer.new(); body.add_theme_constant_override("separation", 10)
	if max_h > 0.0:
		var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size.y = minf(max_h, vsz.y - 190.0); v.add_child(sc)
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(body)
	else: v.add_child(body)
	root.set_meta("closable", closable)
	open = true; modal = root; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if surv.world.sound: surv.world.sound.ui("open")
	pc.modulate.a = 0.0
	pc.resized.connect(func(): pc.pivot_offset = pc.size / 2.0)
	pc.scale = Vector2(0.96, 0.96)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(pc, "modulate:a", 1.0, 0.18); tw.tween_property(pc, "scale", Vector2.ONE, 0.22)
	tw.tween_property(dim, "color:a", 0.55, 0.2); tw.tween_property(vig, "modulate:a", 0.8, 0.2)
	return body

func set_window_sub(t: String) -> void:
	if modal and is_instance_valid(modal) and modal.has_meta("sub"):
		var l: Label = modal.get_meta("sub"); l.text = t; l.visible = t != ""

func close_window(recapture := true) -> void:
	if modal and is_instance_valid(modal):
		modal.queue_free()
		if recapture and surv.world.sound: surv.world.sound.ui("close")
	modal = null
	if recapture: open = false; _cap(true)

## Großes Banner in der Bildmitte für wichtige Ereignisse (Eroberung, Titel, Zeitalter, Boss)
var _banner: Control
func banner(title: String, sub := "", ic := "", col := UT.GOLD) -> void:
	var waited := 0.0
	while open and waited < 120.0:   # nicht über offene Fenster legen – erst nach dem Schließen zeigen
		await get_tree().create_timer(0.3).timeout; waited += 0.3
	if _banner and is_instance_valid(_banner): _banner.queue_free()
	var vsz: Vector2 = get_viewport().get_visible_rect().size
	var root := Control.new(); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root); _banner = root
	var band := TextureRect.new(); band.texture = UT.tex("banner"); band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; band.stretch_mode = TextureRect.STRETCH_SCALE
	band.size = Vector2(minf(900.0, vsz.x - 40.0), 150.0); band.position = Vector2((vsz.x - band.size.x) / 2.0, vsz.y * 0.2); band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(band)
	var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.position = band.position; v.size = band.size
	v.add_theme_constant_override("separation", 2); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(v)
	var th := HBoxContainer.new(); th.alignment = BoxContainer.ALIGNMENT_CENTER; th.add_theme_constant_override("separation", 14); v.add_child(th)
	if ic != "": th.add_child(icon_rect(ic, 46))
	var tl := UT.title_label(title, 40, col); tl.add_theme_constant_override("outline_size", 6); tl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7)); th.add_child(tl)
	if sub != "":
		var sl := hud_lbl(sub, 19, UT.TEXT); sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(sl)
	root.modulate.a = 0.0; v.scale = Vector2(1.08, 1.08); v.pivot_offset = v.size / 2.0
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "modulate:a", 1.0, 0.35); tw.parallel().tween_property(v, "scale", Vector2.ONE, 0.6)
	tw.tween_interval(3.2); tw.tween_property(root, "modulate:a", 0.0, 0.8); tw.tween_callback(root.queue_free)
	if surv.world.sound: surv.world.sound.ui("ok")

## Erfolg freigeschaltet: Karte gleitet oben herein
func achievement_pop(nm: String, desc: String, reward: int) -> void:
	var vsz: Vector2 = get_viewport().get_visible_rect().size
	var pc := PanelContainer.new(); pc.add_theme_stylebox_override("panel", UT.sb("toast", 18, Vector4(18, 12, 22, 12))); pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pc)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 14); pc.add_child(h)
	h.add_child(icon_rect("_trophy", 50))
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 0); h.add_child(v)
	v.add_child(UT.title_label("Erfolg freigeschaltet", 14, UT.GOLD_DIM))
	var nl := lbl(nm, 20, UT.GOLD); nl.add_theme_font_override("font", UT.font_bold()); v.add_child(nl)
	v.add_child(lbl(desc + ("   ·   +%d Münzen" % reward if reward > 0 else ""), 14, UT.TEXT_DIM))
	await get_tree().process_frame
	pc.position = Vector2((vsz.x - pc.size.x) / 2.0, -pc.size.y - 10.0)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(pc, "position:y", 18.0, 0.5); tw.tween_interval(4.0)
	tw.tween_property(pc, "modulate:a", 0.0, 0.6); tw.tween_callback(pc.queue_free)
	if surv.world.sound: surv.world.sound.ui("ok")

## Todesbildschirm: rote Abblende, Titel, Hinweis, dann wieder aufblenden
func death_screen(sub: String) -> void:
	var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root)
	var bg := ColorRect.new(); bg.color = Color(0.12, 0.0, 0.0, 1.0); bg.set_anchors_preset(Control.PRESET_FULL_RECT); bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(bg)
	var vig := TextureRect.new(); vig.texture = UT.tex("vignette"); vig.set_anchors_preset(Control.PRESET_FULL_RECT); vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; vig.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(vig)
	var cc := CenterContainer.new(); cc.set_anchors_preset(Control.PRESET_FULL_RECT); cc.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(cc)
	var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", 14); cc.add_child(v)
	var ic := icon_rect("_skull", 72); ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; ic.modulate = Color(0.9, 0.75, 0.7); v.add_child(ic)
	var t := UT.title_label("Du bist gefallen", 54, Color(0.92, 0.32, 0.25)); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
	var dv := TextureRect.new(); dv.texture = UT.tex("divider"); dv.custom_minimum_size = Vector2(420, 18); dv.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; dv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(dv)
	var s := lbl(sub, 19, UT.TEXT); s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(s)
	root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 1.0, 0.6); tw.tween_interval(2.6); tw.tween_property(root, "modulate:a", 0.0, 1.2); tw.tween_callback(root.queue_free)

## Inventarplatz mit Symbol und Anzahl
func item_slot(k: String, n: int, size := 74.0, dur := -1.0) -> PanelContainer:
	var p := PanelContainer.new(); p.custom_minimum_size = Vector2(size, size)
	p.add_theme_stylebox_override("panel", UT.slot())
	var c := Control.new(); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(c)
	var ic := TextureRect.new(); ic.texture = UT.icon(k); ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = 7; ic.offset_top = 6; ic.offset_right = -7; ic.offset_bottom = -9; ic.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(ic)
	if n > 1:
		var nl := hud_lbl(str(n), 15, Color(1, 0.97, 0.9)); nl.add_theme_font_override("font", UT.font_bold())
		nl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); nl.grow_horizontal = Control.GROW_DIRECTION_BEGIN; nl.grow_vertical = Control.GROW_DIRECTION_BEGIN
		nl.offset_right = -5; nl.offset_bottom = 0; c.add_child(nl)
	if dur >= 0.0:
		var pb := ProgressBar.new(); pb.show_percentage = false; pb.max_value = 1.0; pb.value = dur; pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pb.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); pb.offset_top = -6; pb.offset_left = 7; pb.offset_right = -7; pb.offset_bottom = -2
		var bg := StyleBoxFlat.new(); bg.bg_color = Color(0, 0, 0, 0.6); bg.set_corner_radius_all(2); pb.add_theme_stylebox_override("background", bg)
		var fl := StyleBoxFlat.new(); fl.bg_color = Color(0.6, 0.85, 0.5) if dur > 0.3 else Color(0.95, 0.45, 0.35); fl.set_corner_radius_all(2); pb.add_theme_stylebox_override("fill", fl)
		c.add_child(pb)
	p.tooltip_text = surv.NM.get(k, k) + ("  ×%d" % n if n > 1 else "")
	p.mouse_entered.connect(func(): p.add_theme_stylebox_override("panel", UT.slot("hover")))
	p.mouse_exited.connect(func(): p.add_theme_stylebox_override("panel", UT.slot()))
	return p

## Kosten als kleine Symbol-Chips (rot, wenn es fehlt)
func cost_row(c: Dictionary) -> HBoxContainer:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10)
	for k in c:
		var have: int = surv.avail(k)
		if k == "food" and surv.world.research:
			have = 0
			for f in surv.world.research.FOODS: have += surv.count(f)
		var ch := HBoxContainer.new(); ch.add_theme_constant_override("separation", 3)
		var ic := TextureRect.new(); ic.texture = UT.icon(k); ic.custom_minimum_size = Vector2(24, 24); ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; ic.tooltip_text = "Essen" if k == "food" else surv.NM.get(k, k); ch.add_child(ic)
		var l := lbl("%d" % int(c[k]), 16, UT.TEXT if have >= int(c[k]) else UT.RED); l.add_theme_font_override("font", UT.font_bold()); ch.add_child(l)
		h.add_child(ch)
	return h

## Karte: Symbol, Name, Beschreibung, Kosten, Knopf
func card_row(ic: String, title: String, desc: String, cost: Dictionary, btn_t: String, enabled: bool, cb: Callable, note_t := "") -> PanelContainer:
	var pc := PanelContainer.new(); pc.theme_type_variation = "Card"
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 14); pc.add_child(h)
	var i := TextureRect.new(); i.texture = UT.icon(ic); i.custom_minimum_size = Vector2(52, 52); i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; h.add_child(i)
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 2); h.add_child(v)
	var tl := lbl(title, 18, UT.TEXT if enabled else UT.TEXT_DIM); tl.add_theme_font_override("font", UT.font_bold()); v.add_child(tl)
	if desc != "":
		var dl := lbl(desc, 15, UT.TEXT_DIM); dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dl.custom_minimum_size.x = 420; v.add_child(dl)
	if not cost.is_empty(): h.add_child(cost_row(cost))
	if note_t != "":
		var nl := lbl(note_t, 15, UT.GOLD_DIM); nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(nl)
	if btn_t != "":
		var b := Button.new(); b.text = btn_t; b.custom_minimum_size = Vector2(170, 58) if (_touch_on() or _mobile()) else Vector2(150, 46); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.disabled = not enabled
		if enabled: b.theme_type_variation = "PrimaryButton"
		b.pressed.connect(cb); h.add_child(b)
	return pc

var modal: Control = null     # Händler, Hof, Bittsteller – Tab/Esc schließt
func toggle() -> void:
	if modal and is_instance_valid(modal):
		if not modal.has_meta("closable") or modal.get_meta("closable"): close_window()
		return
	if chest_panel and chest_panel.visible: return close_chest()
	open = not open
	panel.visible = open
	if _banner and is_instance_valid(_banner): _banner.visible = not open   # Ereignis-Band nicht übers Menü legen
	surv.world.toast_place()   # laufende Meldung nicht über Reiter/Inhalt liegen lassen
	if surv.world.sound: surv.world.sound.ui("open" if open else "close")
	_cap(not open)
	# Größe an den Bildschirm anpassen (Handy, Tablet, PC)
	var vsz: Vector2 = get_viewport().get_visible_rect().size
	# Touch: fast bildschirmfüllend, große Felder und Tabs; PC: kompaktes Fenster mit Maus-Tooltips
	var tch: bool = _touch_on() or _mobile()
	var pw: float = (vsz.x - 16.0) if tch else minf(1080.0, vsz.x - 24.0)
	var ph: float = (vsz.y - 16.0) if tch else minf(640.0, vsz.y - 24.0)
	panel.custom_minimum_size = Vector2(pw, ph)
	for pg in pages: (pg as ScrollContainer).custom_minimum_size = Vector2(pw - 50.0, ph - (140.0 if tch else 130.0))
	var slot_w: float = 100.0 if tch else 82.0
	var cols: int = clampi(int((pw - 70.0) / slot_w), 5, 12)
	inv_box.columns = cols; (pages[0].get_child(0).get_node("Tools") as GridContainer).columns = cols
	for b in tab_btns:
		(b as Button).custom_minimum_size = Vector2(minf(220.0 if tch else 170.0, (pw - (190.0 if tch else 70.0)) / 6.0), 60.0 if tch else 48.0)   # Touch: Platz für den Schließen-Knopf oben rechts
		(b as Button).add_theme_font_size_override("font_size", 19 if tch else 18)
	_detail.visible = tch and _detail.visible
	refresh()
	panel.reset_size()
	var vs := vsz
	panel.position = ((vs - panel.size) / 2.0).max(Vector2.ZERO)
	if open:
		panel.modulate.a = 0.0; panel.scale = Vector2(0.98, 0.98); panel.pivot_offset = panel.size * 0.5
		var tw := create_tween().set_parallel(); tw.tween_property(panel, "modulate:a", 1.0, 0.12); tw.tween_property(panel, "scale", Vector2.ONE, 0.12)

func refresh() -> void:
	if not surv: return
	bars["hp"].max_value = surv.max_hp(); bars["hp"].value = surv.hp; bars["hun"].value = surv.hun; bars["thr"].value = surv.thr; bars["sta"].value = surv.sta
	for i in 9:
		var t: String = surv.hotbar[i]
		var p: PanelContainer = slots[i][0]; var ic: TextureRect = slots[i][1]; var dur: ProgressBar = slots[i][2]
		ic.texture = UT.icon(t) if t != "" else null
		p.tooltip_text = surv.NM.get(t, t) if t != "" else ""
		var d: int = int(surv.tools.get(t, 0)); var mx: int = surv.dur_max(t)
		dur.visible = d > 0 and mx > 0
		if dur.visible:
			dur.value = float(d) / float(mx)
			(slots[i][3] as StyleBoxFlat).bg_color = Color(0.6, 0.85, 0.5) if dur.value > 0.3 else Color(0.95, 0.45, 0.35)
		p.visible = t != "" or i == surv.sel   # wie 1.43: nur belegte Plätze zeigen
		p.add_theme_stylebox_override("panel", UT.slot("sel") if i == surv.sel else UT.slot())
		p.scale = Vector2.ONE * (1.06 if i == surv.sel else 1.0); p.pivot_offset = p.custom_minimum_size * 0.5
	var eq: String = surv.equipped()
	if sel_name and sel_name.get_meta("k", "") != eq:
		sel_name.set_meta("k", eq); sel_name.text = surv.NM.get(eq, eq); _sel_t = 2.0; sel_name.modulate.a = 1.0
	if open: _fill_panel()

var _sup_hint: Control
func _fill_panel() -> void:
	var pd = surv.world.pad
	if _sup_hint and _sup_hint.get_child_count() > 1 and not _mobile():   # Hinweis passend zum Eingabegerät
		(_sup_hint.get_child(1) as Label).text = (tr("%s essen · %s Infos") % [pd.cap("A"), pd.cap("X")]) if pd and pd.active else tr("Klick zum Essen · Rechtsklick für Infos")
	for i in pages.size():
		pages[i].visible = i == tab
		(tab_btns[i] as Button).set_pressed_no_signal(i == tab)
		var tip = (tab_btns[i] as Button).get_node_or_null("Tip")
		if tip: tip.visible = i == tab
	match tab:
		0: _fill_inv()
		1: _fill_craft()
		2: _fill_build()
		3: if surv.world.has_method("fill_settlement"): surv.world.fill_settlement(pages[3].get_child(0))
		4: if surv.world.has_method("fill_research"): surv.world.fill_research(pages[4].get_child(0))
		5: if surv.world.diplomacy: surv.world.diplomacy.fill(pages[5].get_child(0))

func _fill_inv() -> void:
	if equip: equip.fill()
	for c in inv_box.get_children(): c.queue_free()
	var wr: Node = pages[0].get_child(0).get_node("Gewicht")
	var kg: float = surv.load_kg(); var cp: float = surv.cap()
	(wr.get_node("L") as Label).text = tr("Gewicht %d / %d kg") % [int(kg), int(cp)] + (tr(" – überladen, du bist langsamer!") if kg > cp else "")
	(wr.get_node("L") as Label).add_theme_color_override("font_color", Color(1.0, 0.45, 0.35) if kg > cp else UT.TEXT)
	var pb: ProgressBar = wr.get_node("B"); pb.max_value = cp; pb.value = minf(kg, cp)
	pb.modulate = Color(1.0, 0.4, 0.35) if kg > cp else Color(0.6, 0.95, 0.5)
	var keys: Array = surv.inv.keys().filter(func(k): return int(surv.inv[k]) > 0)
	keys.sort_custom(func(a, b): return (0 if surv.EAT.has(a) else 1) < (0 if surv.EAT.has(b) else 1) or ((surv.EAT.has(a) == surv.EAT.has(b)) and String(surv.NM.get(a, a)) < String(surv.NM.get(b, b))))
	if keys.is_empty(): inv_box.add_child(lbl("Leer – sammle Holz, Steine, Beeren …", 16, UT.TEXT_DIM))
	var tch: bool = _touch_on() or _mobile()
	for k in keys:
		var n := int(surv.inv[k])
		var sl := item_slot(k, n, 92.0 if tch else 74.0)
		if surv.EAT.has(k):
			sl.tooltip_text += "\n" + tr("Klick zum Essen")
			var info: String = tr("Stillt %d Hunger") % int(surv.EAT[k])
			_slot_input(sl, func(): surv.eat(k); _fill_panel(), func(): show_detail(k, n, info, tr("Jetzt essen"), func(): surv.eat(k)))
		else:
			_slot_input(sl, func(): pass, func(): show_detail(k, n, tr("Rohstoff – zum Herstellen und Bauen"), "", func(): pass))
		inv_box.add_child(sl)
	var tg: GridContainer = pages[0].get_child(0).get_node("Tools")
	for c in tg.get_children(): c.queue_free()
	for t in surv.tools:
		if t == "hand": continue
		var d: int = int(surv.tools[t]); var mx: int = surv.dur_max(t)
		var sl := item_slot(t, 1, 92.0 if tch else 74.0, (float(d) / mx) if d > 0 and mx > 0 else -1.0)
		if d > 0: sl.tooltip_text += "  (%d/%d)" % [d, mx]
		var rc: Dictionary = surv.repair_cost(t)
		var parts: Array = []
		for k in rc: parts.append("%d %s" % [rc[k], tr(String(surv.NM.get(k, k)))])
		var worn: bool = d > 0 and d < mx and not rc.is_empty()
		if worn: sl.tooltip_text += "\n" + tr("Klick zum Reparieren") + ": " + ", ".join(parts)
		var tinfo: String = (tr("Zustand %d / %d") % [d, mx]) if d > 0 else tr("Hält ewig")
		if worn: tinfo += "\n" + tr("Reparatur") + ": " + ", ".join(parts)
		if surv.hotbar.find(t) < 0 and not (t in surv.NOHOT):   # passte nicht mehr in die Leiste
			_slot_input(sl, func(): surv.in_leiste(t); _fill_panel(), func(): show_detail(t, 1, tinfo, tr("In die Leiste"), func(): surv.in_leiste(t)))
			tg.add_child(sl); continue
		_slot_input(sl, func(): if worn: surv.repair(t); _fill_panel(),
			func(): show_detail(t, 1, tinfo, tr("Reparieren") if worn else "", func(): surv.repair(t), worn and surv.has_cost(rc)))
		tg.add_child(sl)
	if surv.world.get("skills"): surv.world.skills.fill(pages[0].get_child(0).get_node("Skills"), self)

func _fill_craft() -> void:
	for c in craft_box.get_children(): c.queue_free()
	if surv.world and surv.world.build.near(30, surv.world.player.global_position) and not surv.repairable().is_empty():   # an der Schmiede: reparieren
		craft_box.add_child(_section("Schmiede: reparieren", "nur ein Viertel der Herstellkosten"))
		for t in surv.repairable():
			var c: Dictionary = surv.repair_cost(t)
			craft_box.add_child(card_row(t, tr(surv.NM.get(t, t)), tr("Haltbarkeit %d / %d") % [int(surv.tools[t]), surv.dur_max(t)], c, "Reparieren", surv.has_cost(c), func(): surv.repair(t); _fill_craft()))
	var cats := {"tool": "Werkzeuge", "war": "Waffen", "armor": "Rüstung", "food": "Kochen (Lagerfeuer)", "smelt": "Schmelzen (Ofen)", "mill": "Mühle", "light": "Licht", "misc": "Sonstiges"}
	for cat in cats:
		var rs: Array = surv.recipes.filter(func(r): return r.get("cat", "") == cat and not (r.has("up") and surv.recipe_ok(r) == "Hast du schon"))
		if rs.is_empty(): continue
		craft_box.add_child(_section(cats[cat], ""))
		for r in rs:
			var why: String = surv.recipe_ok(r)
			var have: bool = r.has("id") and surv.owns(String(r["id"])) and not surv.DUR.has(String(r["id"]))
			var ic: String = String(r.get("id", ""))
			if ic == "" and r.has("out"): ic = String(r["out"].keys()[0])
			var ok: bool = why == "" and surv.has_cost(r["c"]) and not have
			var note_t := why if why != "" else ("vorhanden" if have else "")
			var mx: int = surv.max_craft(r)
			var multi: bool = r.has("out") and mx > 1   # Mehrfach nur bei Gütern; Werkzeuge gibt es einzeln
			var n: int = clampi(int(craft_qty.get(r["nm"], 1)), 1, maxi(mx, 1)) if multi else 1
			var cost: Dictionary = {}
			for k in r["c"]: cost[k] = int(r["c"][k]) * n
			var row := card_row(ic, r["nm"], r.get("ds", ""), cost, ("%d× herstellen" % n) if n > 1 else "Herstellen", ok,
				func(): surv.craft(r, mx if Input.is_key_pressed(KEY_SHIFT) else n); craft_qty.erase(r["nm"]); _fill_panel(), note_t)
			if multi: _qty_stepper(row, r["nm"], n, mx)
			craft_box.add_child(row)

var craft_qty := {}   # gewählte Anzahl je Rezept (Mehrfach-Herstellen)
func _qty_stepper(row: PanelContainer, key: String, n: int, mx: int) -> void:
	var h: HBoxContainer = row.get_child(0)
	var st := HBoxContainer.new(); st.name = "Qty"; st.set_meta("key", key); st.add_theme_constant_override("separation", 4); st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var big := _touch_on() or _mobile()
	var setn := func(v: int): craft_qty[key] = clampi(v, 1, mx); _fill_panel()
	for d in [["−", -1], ["+", 1]]:
		var b := Button.new(); b.text = d[0]; b.custom_minimum_size = Vector2(44, 44) if big else Vector2(32, 32); b.focus_mode = Control.FOCUS_NONE
		b.disabled = (n <= 1 and d[1] < 0) or (n >= mx and d[1] > 0)
		var dv: int = d[1]; b.pressed.connect(func(): setn.call(n + dv))
		if d[1] > 0:
			var nl := lbl("%d×" % n, 18, UT.TEXT); nl.add_theme_font_override("font", UT.font_bold()); nl.custom_minimum_size.x = 40; nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; st.add_child(nl)
		st.add_child(b)
	var mb := Button.new(); mb.text = "MAX %d" % mx; mb.focus_mode = Control.FOCUS_NONE; mb.add_theme_font_size_override("font_size", 14)
	mb.custom_minimum_size = Vector2(0, 44 if big else 32); mb.pressed.connect(func(): setn.call(mx)); st.add_child(mb)
	# Mausrad über dem Zähler ändert die Anzahl
	st.mouse_filter = Control.MOUSE_FILTER_STOP
	st.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			setn.call(n + (1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -1)); st.accept_event())
	h.add_child(st); h.move_child(st, h.get_child_count() - 2)

func _fill_build() -> void:
	for c in build_box.get_children(): c.queue_free()
	var bd = surv.world.build
	var row := HFlowContainer.new(); row.add_theme_constant_override("h_separation", 4); build_box.add_child(row)
	for i in bd.CATS.size():
		var b := Button.new(); b.text = bd.CATS[i][0]; b.theme_type_variation = "TabButton"; b.toggle_mode = true; b.button_pressed = i == build_cat
		b.custom_minimum_size = Vector2(0, 42); b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func(): build_cat = i; _fill_panel())
		row.add_child(b)
	if not surv.owns("ham"): build_box.add_child(lbl("Du brauchst einen Hammer (Herstellen → Werkzeuge).", 16, UT.RED))
	for id in bd.CATS[build_cat][1]:
		var lock: String = bd.locked(id)
		var ok: bool = lock == "" and surv.owns("ham") and surv.has_cost(bd.cost(id))
		var ic: String = {59: "s_leiter", 58: "s_ramm", 60: "s_katapult", 62: "s_turm", 63: "s_blide", 64: "s_kanone"}.get(id, "_build")
		build_box.add_child(card_row(ic, bd.pname(id), bd.desc(id), bd.cost(id), "Bauen", ok, func(): toggle(); bd.start(id), lock))

func _touch_on() -> bool:
	return surv.world != null and surv.world.touch != null and surv.world.touch.on

func _cap(c: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if c and not _touch_on() else Input.MOUSE_MODE_VISIBLE

func set_prompt(t: String) -> void:
	var key := ""
	for k in ["E  ", "H  ", "X  "]:
		if t.begins_with(k): key = k.strip_edges(); t = t.substr(3)
	if t.contains("    ·    X  "):
		t = t.replace("    ·    X  ", "   ·   [X] ")
	if _touch_on() and key == "E": key = ""
	var pd = surv.world.pad if surv.world != null else null
	if pd and pd.active:
		if key != "": key = pd.cap(key)
		t = t.replace("[X]", "[%s halten]" % pd.cap("X")).replace("Linksklick", pd.cap("L")).replace("Rechtsklick", pd.cap("C"))
	t = surv.world.keys(t)
	if prompt.text != t or prompt_keyl.text != key:
		prompt.text = t; prompt_keyl.text = key
		prompt_keyl.add_theme_font_size_override("font_size", 30 if key in ["✕", "○", "△", "□"] else 18)   # Symbole sind in der Schrift klein
		prompt_key.visible = key != ""
		prompt_box.visible = t != ""
		prompt_box.reset_size()

## „+2 Beeren“ rechts einblenden, gleiche Ware wird zusammengezählt
var _note := {}
func note(name: String, n: int, key := "") -> void:
	if _note.has(name) and is_instance_valid(_note[name][0]):
		_note[name][1] += n; _note[name][3].text = "+%d  %s" % [_note[name][1], tr(name)]; _note[name][2] = 2.6
		_note[name][0].modulate.a = 1.0
		return
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8)
	var ic := TextureRect.new(); ic.texture = UT.icon(key) if key != "" else null; ic.custom_minimum_size = Vector2(30, 30)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; row.add_child(ic)
	var l := hud_lbl("+%d  %s" % [n, tr(name)], 18, UT.TEXT); l.add_theme_font_override("font", UT.font_bold()); row.add_child(l)
	notes.add_child(row)
	_note[name] = [row, n, 2.6, l]

func _process(dt: float) -> void:
	_low_hp(dt)
	if surv: bars["sta"].value = surv.sta
	var vs := get_viewport().get_visible_rect().size
	var ins: Vector4 = surv.world.safe_ins() if surv else Vector4.ZERO
	if panel.visible: panel.position = ((vs - panel.size) / 2.0).max(Vector2.ZERO)   # Größe steht erst nach dem Layout fest
	(get_node("Status") as Control).position = Vector2(18 + ins.x, 16 + ins.y)
	notes.position.x = vs.x - 250.0 - ins.z
	_hb.position = Vector2((vs.x - _hb.size.x) / 2.0, vs.y - _hb.size.y - 16.0 - ins.w)
	prompt_box.position = Vector2((vs.x - prompt_box.size.x) / 2.0, vs.y - _hb.size.y - 150.0)   # über Herzen/Keulen
	if sel_name:
		_sel_t -= dt
		sel_name.modulate.a = clampf(_sel_t, 0.0, 1.0)
		sel_name.position = Vector2((vs.x - sel_name.size.x) / 2.0, vs.y - _hb.size.y - 124.0)
		prompt_box.position.y -= 0.0 if _sel_t <= 0.0 else 22.0
	for k in _note.keys():
		_note[k][2] -= dt
		if _note[k][2] < 0.5 and is_instance_valid(_note[k][0]): _note[k][0].modulate.a = maxf(0.0, _note[k][2] / 0.5)
		if _note[k][2] <= 0.0:
			if is_instance_valid(_note[k][0]): _note[k][0].queue_free()
			_note.erase(k)


# ---------- Truhe ----------
func open_chest(p: Dictionary) -> void:
	chest_p = p
	if chest_panel == null:
		chest_panel = PanelContainer.new(); add_child(chest_panel)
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
	var outer := VBoxContainer.new(); outer.add_theme_constant_override("separation", 12); chest_panel.add_child(outer)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 28); outer.add_child(h)
	for side in [0, 1]:
		var col := VBoxContainer.new(); col.custom_minimum_size.x = 470; col.add_theme_constant_override("separation", 10); h.add_child(col)
		col.add_child(_section("Dein Inventar" if side == 0 else "Truhe", (tr("Gewicht %d / %d kg") % [int(surv.load_kg()), int(surv.cap())] + " · " if side == 0 else "") + tr("Antippen = ganzen Stapel verschieben")))
		var src: Dictionary = surv.inv if side == 0 else st
		var keys: Array = src.keys().filter(func(k): return typeof(src[k]) in [TYPE_INT, TYPE_FLOAT] and int(src[k]) > 0); keys.sort()
		var g := GridContainer.new(); g.columns = 6; g.add_theme_constant_override("h_separation", 6); g.add_theme_constant_override("v_separation", 6)
		var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(470, 330); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.add_child(g); col.add_child(sc)
		if keys.is_empty(): g.add_child(lbl("leer", 16, UT.TEXT_DIM))
		for k in keys:
			var sl := item_slot(k, int(src[k]), 72.0)
			sl.gui_input.connect(func(ev: InputEvent):
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT: _move(k, 999, side))
			g.add_child(sl)
		var all := Button.new(); all.text = "Alles einlagern  →" if side == 0 else "←  Alles nehmen"; all.custom_minimum_size.y = 46
		all.pressed.connect(func(): _move_all(side)); col.add_child(all)
	var x := Button.new(); x.text = "Schließen (Tab)"; x.custom_minimum_size.y = 48; x.theme_type_variation = "PrimaryButton"
	x.pressed.connect(close_chest); outer.add_child(x)
	chest_panel.reset_size()
	chest_panel.position = ((get_viewport().get_visible_rect().size - chest_panel.size) / 2.0).max(Vector2.ZERO)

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
## Treffer-Markierung in der Bildmitte (bei Kill rot und größer)
var _hm: Control
func hitmark(kill := false) -> void:
	if _hm == null:
		_hm = Control.new(); _hm.mouse_filter = Control.MOUSE_FILTER_IGNORE; _hm.set_anchors_preset(Control.PRESET_CENTER); add_child(_hm)
		_hm.draw.connect(func():
			var c: Color = _hm.get_meta("c", Color.WHITE); var r: float = _hm.get_meta("r", 9.0)
			for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				_hm.draw_line(d.normalized() * r * 0.5 + Vector2(0, 1), d.normalized() * r * 1.4 + Vector2(0, 1), Color(0, 0, 0, 0.5 * c.a), 4.0, true)
				_hm.draw_line(d.normalized() * r * 0.5, d.normalized() * r * 1.4, c, 2.0, true))
	_hm.position = get_viewport().get_visible_rect().size / 2.0
	_hm.set_meta("c", Color(1, 0.25, 0.2) if kill else Color(1, 1, 1)); _hm.set_meta("r", 13.0 if kill else 9.0)
	_hm.modulate.a = 1.0; _hm.queue_redraw()
	var tw := create_tween(); tw.tween_interval(0.12); tw.tween_property(_hm, "modulate:a", 0.0, 0.2)

## Wenig Leben: pulsierender roter Rand
var _low: TextureRect
var _low_t := 0.0
var _hb_t := 0.0
func _low_hp(dt: float) -> void:
	if surv == null: return
	var k := clampf(1.0 - surv.hp / 30.0, 0.0, 1.0)
	if k <= 0.0 and _low == null: return
	if _low == null:
		_low = TextureRect.new(); _low.texture = UT.tex("vignette"); _low.set_anchors_preset(Control.PRESET_FULL_RECT)
		_low.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _low.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_low); move_child(_low, 0)
	# Herzschlag: schneller und lauter, je weniger Leben; der rote Rand pulsiert im Takt
	_hb_t -= dt
	if k > 0.0 and _hb_t <= 0.0 and surv.hp > 0.0:
		_hb_t = lerpf(1.15, 0.55, k)
		if surv.world.sound: surv.world.sound.ui("heartbeat", lerpf(-16.0, -3.0, k))
		_low_t = 0.0
	_low_t += dt
	var pulse := exp(-_low_t * 7.0) + 0.6 * exp(-maxf(_low_t - 0.28, 0.0) * 8.0) * float(_low_t > 0.28)
	_low.modulate = Color(0.85, 0.05, 0.02, k * (0.4 + 0.35 * pulse))
	_low.visible = k > 0.0

## Jeder Knopf im Spiel klickt hörbar und reagiert auf Überfahren
func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("snd"):
		n.set_meta("snd", true)
		(n as BaseButton).pressed.connect(func():
			if surv and surv.world.sound: surv.world.sound.ui("click", -6.0))
		(n as BaseButton).mouse_entered.connect(func():
			if surv and surv.world.sound and not (n as BaseButton).disabled: surv.world.sound.ui("hover", -22.0))

func hurt(st := 1.0) -> void:
	if _hurt == null:
		_hurt = ColorRect.new(); _hurt.color = Color(0.7, 0.0, 0.0, 0.0); _hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hurt.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(_hurt); move_child(_hurt, 0)
	_hurt.color.a = maxf(_hurt.color.a, 0.35 * st)
	var tw := create_tween(); tw.tween_property(_hurt, "color:a", 0.0, 0.45)

## Bildschirm abdunkeln und wieder aufhellen (Schlafen)
var _fade: ColorRect
func fade(t: float) -> void:
	if _fade == null:
		_fade = ColorRect.new(); _fade.color = Color(0, 0, 0, 0); _fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(_fade)
	var tw := create_tween(); tw.tween_property(_fade, "color:a", 1.0, t); tw.tween_interval(0.6); tw.tween_property(_fade, "color:a", 0.0, t)
