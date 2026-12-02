extends CanvasLayer
## Titelbild, Charakter-Erstellung, Optionen, Pause-Menü.
## Neues Spiel: Spielstand löschen, Szene neu laden, Aussehen aus der Erstellung übernehmen.

var world
var root: Control
var mode := ""            # "title", "pause", ""
var look := {"male": true, "hair": "SimpleParted", "hair_color": "dunkelbraun", "beard": true, "name": "Ansgar"}
const HAIRS_M := ["SimpleParted", "Buzzed", "Long"]
const HAIRS_F := ["Long", "Buns", "BuzzedFemale"]
const HCOL := ["dunkelbraun", "braun", "schwarz", "blond", "rot", "grau"]

func setup(w) -> void:
	world = w
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS

func _hud(on: bool) -> void:
	world.ui.visible = on
	if world.hud: world.hud.get_parent().visible = on
	if world.touch: world.touch.visible = on and world.touch.on
	if world.goals and world.goals.card: world.goals.card.get_parent().visible = on

func _panel(w := 560.0) -> VBoxContainer:
	_hud(false)
	if root: root.queue_free()
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root)
	_backdrop(0.45)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(w, 0); root.add_child(pc)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); pc.add_child(v)
	pc.resized.connect(func(): pc.position = (root.get_viewport_rect().size - pc.size) * 0.5)
	return v

## Abdunkeln + Vignette hinter Menüs
func _backdrop(dim_a: float) -> void:
	var UT = load("res://scripts/ui_theme.gd")
	var dim := ColorRect.new(); dim.color = Color(0.03, 0.02, 0.015, dim_a); dim.set_anchors_preset(Control.PRESET_FULL_RECT); root.add_child(dim)
	var vg := TextureRect.new(); vg.texture = UT.tex("vignette"); vg.set_anchors_preset(Control.PRESET_FULL_RECT)
	vg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; vg.stretch_mode = TextureRect.STRETCH_SCALE; vg.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(vg)

func _sub(t: String) -> Label:
	var UT = load("res://scripts/ui_theme.gd")
	var l: Label = UT.title_label(tr(t).to_upper(), 14, UT.GOLD_DIM); l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l

## Überschrift + Zierlinie für Menüseiten
func _head(v: VBoxContainer, t: String) -> void:
	var UT = load("res://scripts/ui_theme.gd")
	var l: Label = UT.title_label(t, 30); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	v.add_child(HSeparator.new())

func _btn(v: VBoxContainer, t: String, f: Callable, dis := false, primary := false) -> Button:
	var b := Button.new(); b.text = t; b.custom_minimum_size = Vector2(0, 54); b.add_theme_font_size_override("font_size", 21); b.disabled = dis
	if primary: b.theme_type_variation = "PrimaryButton"
	b.pressed.connect(func(): f.call())
	v.add_child(b)
	return b

# ---------- Titel ----------
## Titelbild im Stil großer Spiele: Welt im Hintergrund, Menüspalte links auf dunklem Verlauf, Logo
func show_title() -> void:
	mode = "title"; world.get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hud(false)
	if root: root.queue_free()
	var UT = load("res://scripts/ui_theme.gd")
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root)
	_backdrop(0.0)
	# Kamerafahrt-Blick auf Hütte und See (statt Schulterblick)
	if world.cam:
		var hp: Vector3 = world.HUT_POS
		world.cam.global_position = hp + Vector3(-15, 4.5, 13)
		world.cam.global_position.y = maxf(world.cam.global_position.y, world.h(hp.x - 15, hp.z + 13) + 3.0)
		world.cam.look_at(hp + Vector3(6, 1.0, -2), Vector3.UP)
	var side := TextureRect.new(); side.texture = UT.tex("side"); side.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; side.stretch_mode = TextureRect.STRETCH_SCALE
	side.set_anchors_preset(Control.PRESET_LEFT_WIDE); side.custom_minimum_size.x = 820; side.size.x = 820; root.add_child(side)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); root.add_child(v)
	v.custom_minimum_size.x = 400
	var logo := TextureRect.new(); logo.texture = UT.tex("logo"); logo.custom_minimum_size = Vector2(440, 132)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; v.add_child(logo)
	var st: Label = UT.title_label("Vom Gestrandeten zum König", 18, Color(0.86, 0.8, 0.68)); st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(st)
	var sep := HSeparator.new(); v.add_child(sep)
	var has_save := FileAccess.file_exists(world.surv.SAVE)
	if has_save: _btn(v, "Weiterspielen", func(): _resume(), false, true)
	_btn(v, "Neues Spiel", func(): Engine.set_meta("war_new", false); _confirm_new() if has_save else show_create(), false, not has_save)
	_btn(v, "Kriegsmodus", func(): Engine.set_meta("war_new", true); _confirm_new() if has_save else show_create())
	_btn(v, "Optionen", func(): show_options("title"))
	if not OS.has_feature("mobile"): _btn(v, "Beenden", func(): world.get_tree().quit())
	var hint: Label = world.ui.lbl("Version 3.1  ·  Modelle & Klänge CC0 (Quaternius, Kenney, OpenGameArt)  ·  Symbole game-icons.net (CC BY 3.0)", 12, Color(0.6, 0.55, 0.48))
	root.add_child(hint)
	var place := func():
		var vs: Vector2 = root.get_viewport_rect().size
		v.position = Vector2(84, maxf(30.0, (vs.y - v.size.y) * 0.5))
		hint.position = Vector2(24, vs.y - 30)
		side.size = Vector2(820, vs.y)
	v.resized.connect(place); place.call()
	v.modulate.a = 0.0
	var tw := create_tween(); tw.tween_property(v, "modulate:a", 1.0, 0.5)

func _confirm_new() -> void:
	var v := _panel()
	_head(v, "Neues Spiel beginnen?")
	var l: Label = world.ui.lbl("Dein bisheriger Spielstand wird dabei überschrieben.", 18); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l)
	_btn(v, "Ja, neu anfangen", func(): show_create())
	_btn(v, "Zurück", func(): show_title())

# ---------- Charakter-Erstellung ----------
func show_create() -> void:
	var v := _panel(620)
	_head(v, "Wer bist du?")
	var name := LineEdit.new(); name.text = look["name"]; name.placeholder_text = "Name"; name.custom_minimum_size = Vector2(0, 50)
	name.add_theme_font_size_override("font_size", 22); name.max_length = 18; v.add_child(name)
	var row := HBoxContainer.new(); v.add_child(row)
	for g in [[true, "Mann"], [false, "Frau"]]:
		var b := Button.new(); b.text = g[1]; b.custom_minimum_size = Vector2(290, 52); b.add_theme_font_size_override("font_size", 20)
		b.toggle_mode = true; b.button_pressed = look["male"] == g[0]
		b.pressed.connect(func():
			look["male"] = g[0]; look["hair"] = (HAIRS_M if g[0] else HAIRS_F)[0]; look["beard"] = g[0]
			look["name"] = name.text; show_create())
		row.add_child(b)
	v.add_child(world.ui.lbl("Frisur", 18))
	var hr := HBoxContainer.new(); v.add_child(hr)
	for hname in (HAIRS_M if look["male"] else HAIRS_F):
		var b := Button.new(); b.text = {"SimpleParted": "Scheitel", "Buzzed": "Kurz", "Long": "Lang", "Buns": "Dutt", "BuzzedFemale": "Kurz"}[hname]
		b.custom_minimum_size = Vector2(190, 46); b.toggle_mode = true; b.button_pressed = look["hair"] == hname
		b.pressed.connect(func(): look["hair"] = hname; look["name"] = name.text; show_create())
		hr.add_child(b)
	v.add_child(world.ui.lbl("Haarfarbe", 18))
	var cr := HBoxContainer.new(); v.add_child(cr)
	for c in HCOL:
		var b := Button.new(); b.text = c; b.custom_minimum_size = Vector2(96, 44); b.toggle_mode = true; b.button_pressed = look["hair_color"] == c
		b.pressed.connect(func(): look["hair_color"] = c; look["name"] = name.text; show_create())
		cr.add_child(b)
	if look["male"]:
		var bb := CheckBox.new(); bb.text = "Bart"; bb.button_pressed = look.get("beard", true); bb.add_theme_font_size_override("font_size", 18)
		bb.toggled.connect(func(on): look["beard"] = on); v.add_child(bb)
	var go := _btn(v, "Los geht's!", func():
		look["name"] = name.text.strip_edges() if name.text.strip_edges() != "" else "Ansgar"
		_start_new())
	go.theme_type_variation = "PrimaryButton"
	_btn(v, "Zurück", func(): show_title())

func _start_new() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(world.surv.SAVE))
	Engine.set_meta("new_seed", randi_range(1, 999999))   # jede neue Welt ist anders
	var f := FileAccess.open("user://new_look.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(look)); f.close()
	Engine.set_meta("skip_title", true)
	world.get_tree().paused = false
	world.get_tree().reload_current_scene()

func _resume() -> void:
	mode = ""; if root: root.queue_free(); root = null
	_hud(true)
	world.get_tree().paused = false
	if not (world.touch and world.touch.on): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------- Pause ----------
func show_pause() -> void:
	mode = "pause"; world.get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var v := _panel()
	_head(v, "Pause")
	_btn(v, "Weiterspielen", func(): _resume(), false, true)
	_btn(v, "Speichern", func(): world.surv.save_game(); world.toast("Gespeichert."); _resume())
	_btn(v, "Optionen", func(): show_options("pause"))
	_btn(v, "Erfolge", func(): show_achievements())
	_btn(v, "Speichern & zum Titel", func():
		world.surv.save_game(); Engine.set_meta("skip_title", false); world.get_tree().paused = false; world.get_tree().reload_current_scene())
	if not OS.has_feature("mobile"): _btn(v, "Speichern & Beenden", func(): world.surv.save_game(); world.get_tree().quit())

func show_achievements() -> void:
	var ui = world.ui; var UT = ui.UT; var rw = world.rewards
	var v := _panel(820)
	_head(v, "Erfolge")
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 12); v.add_child(top)
	top.add_child(ui.icon_rect("_trophy", 40))
	var tv := VBoxContainer.new(); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(tv)
	tv.add_child(ui.lbl("%d von %d freigeschaltet" % [rw.got.size(), rw.ACH.size()], 17))
	tv.add_child(ui.mini_bar("", rw.got.size(), "gold", 600.0, float(rw.ACH.size())))
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(780, minf(420.0, get_viewport().get_visible_rect().size.y - 300.0))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; v.add_child(sc)
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 10)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(g)
	for a in rw.ACH:
		var got: bool = rw.got.has(a[0])
		var pc := PanelContainer.new(); pc.theme_type_variation = "Card"; pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(pc)
		if not got: pc.modulate = Color(0.72, 0.72, 0.72)
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 12); pc.add_child(h)
		h.add_child(ui.icon_rect("_trophy" if got else "_lock", 38))
		var cv := VBoxContainer.new(); cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cv.add_theme_constant_override("separation", 0); h.add_child(cv)
		var nl = ui.lbl(a[1], 16, UT.GOLD if got else UT.TEXT); nl.add_theme_font_override("font", UT.font_bold()); cv.add_child(nl)
		var dl = ui.lbl(a[2], 14, UT.TEXT_DIM); dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cv.add_child(dl)
		if a.size() > 3: h.add_child(ui.badge("+%d" % int(a[3]), UT.GREEN if got else UT.TEXT_DIM))
	_btn(v, "Zurück", func(): show_pause())

# ---------- Optionen ----------
var _opt_tab := 0
const OPT_TABS := [["Grafik", "_gfx"], ["Audio", "_music"], ["Steuerung", "_cam"], ["Spiel", "_menu"]]

func show_options(back: String) -> void:
	var ui = world.ui; var UT = ui.UT
	var v := _panel(820)
	_head(v, "Optionen")
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 6); v.add_child(tabs)
	for i in OPT_TABS.size():
		var tb: Button = UT.icon_button(OPT_TABS[i][0], OPT_TABS[i][1]); tb.theme_type_variation = "TabButton"; tb.toggle_mode = true
		tb.button_pressed = i == _opt_tab; tb.custom_minimum_size = Vector2(0, 46); tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(func(): _opt_tab = i; show_options(back)); tabs.add_child(tb)
	var c := VBoxContainer.new(); c.add_theme_constant_override("separation", 12); c.custom_minimum_size = Vector2(760, 330); v.add_child(c)
	match _opt_tab:
		0:
			c.add_child(_sub("Qualität"))
			var gr := HBoxContainer.new(); gr.add_theme_constant_override("separation", 6); c.add_child(gr)
			for q in 4:
				var b := Button.new(); b.text = world.QN[q]; b.custom_minimum_size = Vector2(0, 46); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.toggle_mode = true; b.button_pressed = world.quality == q; b.theme_type_variation = "TabButton"
				b.pressed.connect(func(): world.set_quality(q); show_options(back)); gr.add_child(b)
			c.add_child(ui.lbl(["Für ältere Handys: kürzere Sichtweite, einfache Schatten.", "Ausgewogen für Tablets und die meisten Handys.", "Schöne Schatten, mehr Gras und Weitsicht.", "Alles auf Maximum – für starke PCs."][world.quality], 15, UT.TEXT_DIM))
			_slider(c, "Sichtfeld", 55.0, 95.0, 1.0, float(world.opt("fov")), "%d°", func(x): world.set_opt("fov", x))
			_slider(c, "Größe der Oberfläche", 0.8, 1.3, 0.05, float(world.opt("ui")), "%d %%", func(x): world.set_opt("ui", x), 100.0, true)
			if not OS.has_feature("mobile"):
				_check(c, "Vollbild", world.get_window().mode == Window.MODE_FULLSCREEN, func(on): world.get_window().mode = Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED)
		1:
			_slider(c, "Musik", 0.0, 1.0, 0.05, world.sound.vol_music, "%d %%", func(x): world.sound.set_volumes(world.sound.vol_sfx, x), 100.0)
			_slider(c, "Effekte", 0.0, 1.0, 0.05, world.sound.vol_sfx, "%d %%", func(x): world.sound.set_volumes(x, world.sound.vol_music), 100.0)
		2:
			_slider(c, "Empfindlichkeit", 0.3, 2.5, 0.05, float(world.opt("sens")), "%d %%", func(x): world.set_opt("sens", x), 100.0)
			_check(c, "Y-Achse umkehren", bool(world.opt("invert")), func(on): world.set_opt("invert", on))
			c.add_child(_sub("Tasten"))
			var keys := GridContainer.new(); keys.columns = 2; keys.add_theme_constant_override("h_separation", 24); keys.add_theme_constant_override("v_separation", 6); c.add_child(keys)
			for kk in [["W A S D", "Laufen"], ["Shift", "Rennen"], ["Leertaste", "Springen"], ["E / Linksklick", "Benutzen, Schlagen"], ["Rechtsklick", "Blocken"], ["1 – 9", "Werkzeug wählen"], ["Tab", "Menü"], ["M", "Karte"], ["H", "Pferd rufen"], ["Esc", "Pause"]]:
				var kh := HBoxContainer.new(); kh.add_theme_constant_override("separation", 10); keys.add_child(kh)
				var cap := PanelContainer.new(); cap.add_theme_stylebox_override("panel", UT.sb("keycap", 10, Vector4(10, 3, 10, 6))); cap.custom_minimum_size.x = 120
				var kl = ui.lbl(kk[0], 14); kl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED if kk[0] in ["W A S D", "M", "H", "Tab", "1 – 9"] else Node.AUTO_TRANSLATE_MODE_INHERIT
				kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; kl.add_theme_font_override("font", UT.font_bold()); kl.add_theme_color_override("font_color", Color(0.2, 0.13, 0.06))
				cap.add_child(kl); kh.add_child(cap)
				var dl = ui.lbl(kk[1], 15, UT.TEXT_DIM); dl.size_flags_vertical = Control.SIZE_SHRINK_CENTER; kh.add_child(dl)
		3:
			_check(c, "Kamerawackeln und Treffer-Stopp", bool(world.opt("shake")), func(on): world.set_opt("shake", on))
			_check(c, "Schadenszahlen anzeigen", bool(world.opt("dmgnum")), func(on): world.set_opt("dmgnum", on))
			_check(c, "Wegweiser zum aktuellen Ziel", bool(world.opt("guide")), func(on): world.set_opt("guide", on))
			_check(c, "Steuerungshinweise am Anfang", bool(world.opt("hints")), func(on): world.set_opt("hints", on))
			c.add_child(_sub("Sprache"))
			var lr := HBoxContainer.new(); lr.add_theme_constant_override("separation", 6); c.add_child(lr)
			for lg in [["de", "Deutsch"], ["en", "English"], ["tr", "Türkçe"]]:
				var b := Button.new(); b.text = lg[1]; b.custom_minimum_size = Vector2(0, 46); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.toggle_mode = true; b.theme_type_variation = "TabButton"; b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
				b.button_pressed = TranslationServer.get_locale().begins_with(lg[0])
				b.pressed.connect(func():
					var I = load("res://scripts/i18n.gd")
					I.apply(lg[0]); I.save_lang(lg[0]); show_options(back))
				lr.add_child(b)
	var bot := HBoxContainer.new(); bot.add_theme_constant_override("separation", 10); v.add_child(bot)
	var cr: Button = UT.icon_button("Mitwirkende", "_scroll"); cr.custom_minimum_size = Vector2(0, 48); cr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cr.pressed.connect(func(): show_credits(back)); bot.add_child(cr)
	var bk := Button.new(); bk.text = "Zurück"; bk.theme_type_variation = "PrimaryButton"; bk.custom_minimum_size = Vector2(0, 48); bk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bk.pressed.connect(func(): show_title() if back == "title" else show_pause()); bot.add_child(bk)

func _slider(c: Control, t: String, mn: float, mx: float, st: float, val: float, fmt: String, cb: Callable, mul := 1.0, on_release := false) -> void:
	var ui = world.ui
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 16); c.add_child(h)
	var l = ui.lbl(t, 17); l.custom_minimum_size.x = 230; h.add_child(l)
	var s := HSlider.new(); s.min_value = mn; s.max_value = mx; s.step = st; s.value = val; s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; s.custom_minimum_size.y = 32; h.add_child(s)
	var vl = ui.lbl(fmt % int(round(val * mul)), 17, ui.UT.GOLD); vl.custom_minimum_size.x = 70; vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; h.add_child(vl)
	s.value_changed.connect(func(x):
		vl.text = fmt % int(round(x * mul))
		if not on_release: cb.call(x))
	if on_release: s.drag_ended.connect(func(_ch): cb.call(s.value))

func _check(c: Control, t: String, on: bool, cb: Callable) -> void:
	var b := CheckBox.new(); b.text = t; b.button_pressed = on; b.add_theme_font_size_override("font_size", 18)
	b.toggled.connect(func(x): cb.call(x)); c.add_child(b)

func show_credits(back: String) -> void:
	var ui = world.ui; var UT = ui.UT
	var v := _panel(760)
	var lg := TextureRect.new(); lg.texture = UT.tex("logo"); lg.custom_minimum_size = Vector2(420, 126); lg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; lg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(lg)
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(700, minf(380.0, get_viewport().get_visible_rect().size.y - 330.0)); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; v.add_child(sc)
	var cv := VBoxContainer.new(); cv.add_theme_constant_override("separation", 6); cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(cv)
	for blk in [["Spiel", ["Kingdawn – ein Überlebens- und Aufbauspiel von der Steinzeit bis ins Industriezeitalter", "Gebaut mit Godot Engine 4.5 (MIT-Lizenz)"]],
			["Grafik", ["3D-Modelle und Animationen: Quaternius (CC0)", "Hirsch, Reh und Huhn: OpenGameArt.org (CC0)", "Symbole: game-icons.net – Lorc, Delapouite, Skoll, sbed u. a. (CC BY 3.0)", "Rahmen, Knöpfe und Logo: eigens für Kingdawn erstellt"]],
			["Schriften", ["Cinzel – Natanael Gama (SIL OFL 1.1)", "Alegreya Sans – Huerta Tipográfica (SIL OFL 1.1)"]],
			["Klang", ["Kenney – RPG Audio und Interface Sounds (CC0)", "StarNinjas – Monster Growls (CC0)", "Musik: Medieval – Kings Feast, Forest Exploration (CC0)"]]]:
		cv.add_child(_sub(blk[0]))
		for ln in blk[1]:
			var l = ui.lbl(ln, 16); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 660; cv.add_child(l)
	cv.add_child(ui.lbl("Danke fürs Spielen!", 18, UT.GOLD))
	_btn(v, "Zurück", func(): show_options(back))

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		if mode == "pause": _resume(); get_viewport().set_input_as_handled()
		elif mode == "" and not world.ui.open and world.build.ghost == null and not world.map.visible:
			show_pause(); get_viewport().set_input_as_handled()
