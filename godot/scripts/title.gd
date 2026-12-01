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
	return UT.title_label(t.to_upper(), 14, UT.GOLD_DIM)

## Überschrift + Zierlinie für Menüseiten
func _head(v: VBoxContainer, t: String) -> void:
	var UT = load("res://scripts/ui_theme.gd")
	var l: Label = UT.title_label(t, 30); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	v.add_child(HSeparator.new())

func _btn(v: VBoxContainer, t: String, f: Callable, dis := false, primary := false) -> Button:
	var b := Button.new(); b.text = t; b.custom_minimum_size = Vector2(0, 54); b.add_theme_font_size_override("font_size", 21); b.disabled = dis
	if primary: b.theme_type_variation = "PrimaryButton"
	b.pressed.connect(func(): world.sound.ui("click"); f.call())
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
	var hint: Label = world.ui.lbl("Version 2.4  ·  Modelle & Klänge CC0 (Quaternius, Kenney, OpenGameArt)  ·  Symbole game-icons.net (CC BY 3.0)", 12, Color(0.6, 0.55, 0.48))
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
func show_options(back: String) -> void:
	var v := _panel(620)
	_head(v, "Optionen")
	v.add_child(_sub("Grafik"))
	var gr := HBoxContainer.new(); v.add_child(gr)
	for q in 4:
		var b := Button.new(); b.text = world.QN[q]; b.custom_minimum_size = Vector2(140, 46); b.toggle_mode = true; b.button_pressed = world.quality == q
		b.theme_type_variation = "TabButton"
		b.pressed.connect(func(): world.set_quality(q); show_options(back))
		gr.add_child(b)
	for e in [["Musik", "music"], ["Effekte", "sfx"]]:
		v.add_child(_sub(e[0]))
		var s := HSlider.new(); s.min_value = 0; s.max_value = 1; s.step = 0.05; s.custom_minimum_size = Vector2(560, 36)
		s.value = world.sound.vol_music if e[1] == "music" else world.sound.vol_sfx
		s.value_changed.connect(func(x):
			if e[1] == "music": world.sound.set_volumes(world.sound.vol_sfx, x)
			else: world.sound.set_volumes(x, world.sound.vol_music))
		v.add_child(s)
	v.add_child(_sub("Sprache"))
	var lr := HBoxContainer.new(); v.add_child(lr)
	for lg in [["de", "Deutsch"], ["en", "English"], ["tr", "Türkçe"]]:
		var b := Button.new(); b.text = lg[1]; b.custom_minimum_size = Vector2(186, 46); b.toggle_mode = true; b.theme_type_variation = "TabButton"
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.button_pressed = TranslationServer.get_locale().begins_with(lg[0])
		b.pressed.connect(func():
			var I = load("res://scripts/i18n.gd")
			I.apply(lg[0]); I.save_lang(lg[0]); show_options(back))
		lr.add_child(b)
	if not OS.has_feature("mobile"):
		var fs := CheckBox.new(); fs.text = "Vollbild"; fs.add_theme_font_size_override("font_size", 18)
		fs.button_pressed = world.get_window().mode == Window.MODE_FULLSCREEN
		fs.toggled.connect(func(on): world.get_window().mode = Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED); v.add_child(fs)
	_btn(v, "Zurück", func(): show_title() if back == "title" else show_pause())

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		if mode == "pause": _resume(); get_viewport().set_input_as_handled()
		elif mode == "" and not world.ui.open and world.build.ghost == null and not world.map.visible:
			show_pause(); get_viewport().set_input_as_handled()
