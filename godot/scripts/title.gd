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

func _panel(w := 560.0) -> VBoxContainer:
	_hud(false)
	if root: root.queue_free()
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root)
	var dim := ColorRect.new(); dim.color = Color(0.02, 0.02, 0.05, 0.55); dim.set_anchors_preset(Control.PRESET_FULL_RECT); root.add_child(dim)
	var pc := PanelContainer.new(); pc.add_theme_stylebox_override("panel", world.ui.box(Color(0.11, 0.08, 0.05, 0.95), Color(0.85, 0.65, 0.3), 16, 3))
	pc.custom_minimum_size = Vector2(w, 0); root.add_child(pc)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); pc.add_child(v)
	pc.resized.connect(func(): pc.position = (root.get_viewport_rect().size / world.get_tree().root.content_scale_factor - pc.size) * 0.5)
	return v

func _btn(v: VBoxContainer, t: String, f: Callable, dis := false) -> Button:
	var b := Button.new(); b.text = t; b.custom_minimum_size = Vector2(0, 56); b.add_theme_font_size_override("font_size", 22); b.disabled = dis
	b.pressed.connect(func(): world.sound.ui("click"); f.call())
	v.add_child(b)
	return b

# ---------- Titel ----------
func show_title() -> void:
	mode = "title"; world.get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var v := _panel()
	var t: Label = world.ui.lbl("KINGDAWN", 64, Color(1, 0.82, 0.4)); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
	var st: Label = world.ui.lbl("Vom Gestrandeten zum König", 20, Color(0.9, 0.85, 0.75)); st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(st)
	var has_save := FileAccess.file_exists(world.surv.SAVE)
	if has_save: _btn(v, "Weiterspielen", func(): _resume())
	_btn(v, "Neues Spiel", func(): Engine.set_meta("war_new", false); _confirm_new() if has_save else show_create())
	_btn(v, "Kriegsmodus", func(): Engine.set_meta("war_new", true); _confirm_new() if has_save else show_create())
	_btn(v, "Optionen", func(): show_options("title"))
	if not OS.has_feature("mobile"): _btn(v, "Beenden", func(): world.get_tree().quit())
	var hint: Label = world.ui.lbl("Version 2.3 · Godot · Modelle & Klänge CC0 (Quaternius, Kenney, OpenGameArt)", 13, Color(0.6, 0.55, 0.5))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(hint)

func _confirm_new() -> void:
	var v := _panel()
	v.add_child(world.ui.lbl("Neues Spiel beginnen?", 26, Color(1, 0.82, 0.4)))
	var l: Label = world.ui.lbl("Dein bisheriger Spielstand wird dabei überschrieben.", 18); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l)
	_btn(v, "Ja, neu anfangen", func(): show_create())
	_btn(v, "Zurück", func(): show_title())

# ---------- Charakter-Erstellung ----------
func show_create() -> void:
	var v := _panel(620)
	v.add_child(world.ui.lbl("Wer bist du?", 30, Color(1, 0.82, 0.4)))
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
	_btn(v, "Los geht's!", func():
		look["name"] = name.text.strip_edges() if name.text.strip_edges() != "" else "Ansgar"
		_start_new())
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
	v.add_child(world.ui.lbl("Pause", 34, Color(1, 0.82, 0.4)))
	_btn(v, "Weiterspielen", func(): _resume())
	_btn(v, "Speichern", func(): world.surv.save_game(); world.toast("Gespeichert."); _resume())
	_btn(v, "Optionen", func(): show_options("pause"))
	_btn(v, "Erfolge", func(): show_achievements())
	_btn(v, "Speichern & zum Titel", func():
		world.surv.save_game(); Engine.set_meta("skip_title", false); world.get_tree().paused = false; world.get_tree().reload_current_scene())
	if not OS.has_feature("mobile"): _btn(v, "Speichern & Beenden", func(): world.surv.save_game(); world.get_tree().quit())

func show_achievements() -> void:
	var v := _panel(720)
	v.add_child(world.ui.lbl("Erfolge", 30, Color(1, 0.82, 0.4)))
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(680, 420); v.add_child(sc)
	var l: Label = world.ui.lbl(world.rewards.list_text(), 17); sc.add_child(l)
	_btn(v, "Zurück", func(): show_pause())

# ---------- Optionen ----------
func show_options(back: String) -> void:
	var v := _panel(620)
	v.add_child(world.ui.lbl("Optionen", 30, Color(1, 0.82, 0.4)))
	v.add_child(world.ui.lbl("Grafik", 18))
	var gr := HBoxContainer.new(); v.add_child(gr)
	for q in 4:
		var b := Button.new(); b.text = world.QN[q]; b.custom_minimum_size = Vector2(140, 46); b.toggle_mode = true; b.button_pressed = world.quality == q
		b.pressed.connect(func(): world.set_quality(q); show_options(back))
		gr.add_child(b)
	for e in [["Musik", "music"], ["Effekte", "sfx"]]:
		v.add_child(world.ui.lbl(e[0], 18))
		var s := HSlider.new(); s.min_value = 0; s.max_value = 1; s.step = 0.05; s.custom_minimum_size = Vector2(560, 36)
		s.value = world.sound.vol_music if e[1] == "music" else world.sound.vol_sfx
		s.value_changed.connect(func(x):
			if e[1] == "music": world.sound.set_volumes(world.sound.vol_sfx, x)
			else: world.sound.set_volumes(x, world.sound.vol_music))
		v.add_child(s)
	v.add_child(world.ui.lbl("Sprache", 18))
	var lr := HBoxContainer.new(); v.add_child(lr)
	for lg in [["de", "Deutsch"], ["en", "English"], ["tr", "Türkçe"]]:
		var b := Button.new(); b.text = lg[1]; b.custom_minimum_size = Vector2(180, 46); b.toggle_mode = true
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
