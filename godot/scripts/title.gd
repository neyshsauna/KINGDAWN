extends CanvasLayer
## Titelbild, Charakter-Erstellung, Optionen, Pause-Menü.
## Neues Spiel: Spielstand löschen, Szene neu laden, Aussehen aus der Erstellung übernehmen.

var world
var root: Control
var mode := ""            # "title", "pause", ""
var look := {"male": false, "pk": "Elf_Archer", "hair_color": "blond", "name": "Ansgar"}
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
	if world.player and world.player._vm: world.player._vm.visible = on   # Ego-Hand nicht im Menü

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
## Handy/Tablet (Touch) und PC getrennt: PC = Menüliste links wie bei großen Spielen (Maus/Tastatur),
## Touch = große Karten unten in Daumenreichweite, Logo oben mittig.
func _touch() -> bool:
	return (world.touch != null and world.touch.on) or OS.has_feature("mobile")

## Spielstand-Kurzinfo für „Weiterspielen“ (Tag, Name, Weltgröße)
func _save_info(sl := -1) -> String:
	var f := FileAccess.open(world.surv.path(sl), FileAccess.READ)
	if f == null: return ""
	var d = JSON.parse_string(f.get_as_text())
	if not d is Dictionary: return ""
	var w: Dictionary = d.get("world", {})
	var day := int(w.get("cr", {}).get("day", 0)) + 1
	var dif: String = tr(["Friedlich", "Normal", "Hart"][int(d.get("look", {}).get("dif", 1))])
	return "%s  ·  %s %d  ·  %s  ·  %s" % [String(d.get("look", {}).get("name", "")), tr("Tag"), day, tr("Große Welt") if float(w.get("size", 320)) > 320.0 else tr("Kleine Welt"), dif]

## Neues Spiel: freien Platz nehmen, sonst nachfragen (überschreibt den aktuellen)
func _new_game(war: bool, learn := false) -> void:
	Engine.set_meta("war_new", war); Engine.set_meta("learn", learn)
	var S = world.surv
	if not FileAccess.file_exists(S.path()): return show_create()
	for k in [1, 2, 3]:
		if not FileAccess.file_exists(S.path(k)): S.set_slot(k); return show_create()
	_confirm_new()

## Spielstände: 3 Plätze laden, neu beginnen oder löschen
func show_slots() -> void:
	var UT = load("res://scripts/ui_theme.gd"); var S = world.surv
	var touch := _touch()
	var v := _panel(760.0 if not touch else minf(get_viewport().get_visible_rect().size.x - 40.0, 900.0))
	_head(v, "Spielstände")
	for k in [1, 2, 3]:
		var info := _save_info(k)
		var pc := PanelContainer.new(); pc.theme_type_variation = "Card"; v.add_child(pc)
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 12); pc.add_child(h)
		var tv := VBoxContainer.new(); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(tv)
		var tl: Label = UT.title_label("%s %d%s" % [tr("Platz"), k, "  ·  " + tr("zuletzt gespielt") if k == S.slot() and info != "" else ""], 19, UT.GOLD if info != "" else UT.TEXT_DIM)
		tl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; tv.add_child(tl)
		var il: Label = world.ui.lbl(info if info != "" else tr("leer"), 15, UT.TEXT_DIM); il.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; tv.add_child(il)
		var hb := touch
		if info != "":
			var lb := Button.new(); lb.text = "Laden"; lb.theme_type_variation = "PrimaryButton"; lb.custom_minimum_size = Vector2(130, 56 if hb else 46); h.add_child(lb)
			lb.pressed.connect(func():
				S.set_slot(k); Engine.set_meta("skip_title", true); world.get_tree().paused = false; world.get_tree().reload_current_scene())
			var eb := Button.new(); eb.text = "Exportieren"; eb.custom_minimum_size = Vector2(130, 56 if hb else 46); h.add_child(eb)
			eb.pressed.connect(func():
				var out := _export_save(k)
				world.toast(tr("Gespeichert unter: ") + out if out != "" else tr("Export fehlgeschlagen.")))
			var db := Button.new(); db.text = "Löschen"; db.custom_minimum_size = Vector2(120, 56 if hb else 46); h.add_child(db)
			db.pressed.connect(func():
				if db.text != tr("Sicher?"): db.text = tr("Sicher?"); return
				DirAccess.remove_absolute(ProjectSettings.globalize_path(S.path(k))); show_slots())
		else:
			var nb := Button.new(); nb.text = "Neues Spiel"; nb.custom_minimum_size = Vector2(170, 56 if hb else 46); h.add_child(nb)
			nb.pressed.connect(func(): S.set_slot(k); Engine.set_meta("war_new", false); show_create())
	var io := HBoxContainer.new(); io.add_theme_constant_override("separation", 10); v.add_child(io)
	var imp := Button.new(); imp.text = "Spielstand importieren"; imp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; imp.custom_minimum_size.y = 50; io.add_child(imp)
	imp.pressed.connect(func(): show_import())
	var hint: Label = world.ui.lbl(tr("Export-Ordner: ") + _export_dir_label(), 13, UT.TEXT_DIM); hint.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	hint.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY; hint.custom_minimum_size.x = 600; v.add_child(hint)   # langer Pfad ohne Leerzeichen
	_btn(v, "Zurück", func(): show_title())

## PC-Menüeintrag: flach, Cinzel, goldener Balken beim Darüberfahren
func _item(v: Control, t: String, f: Callable, sub := "") -> Button:
	var UT = load("res://scripts/ui_theme.gd")
	var b := Button.new(); b.text = "   " + tr(t); b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(380, 58 if sub == "" else 74)
	b.add_theme_font_override("font", UT.font_title()); b.add_theme_font_size_override("font_size", 25)
	b.add_theme_color_override("font_color", UT.TEXT); b.add_theme_color_override("font_hover_color", UT.GOLD)
	b.add_theme_color_override("font_focus_color", UT.GOLD); b.add_theme_color_override("font_pressed_color", UT.GOLD_DIM)
	var none := StyleBoxEmpty.new()
	var hi := StyleBoxFlat.new(); hi.bg_color = Color(UT.GOLD, 0.13); hi.border_width_left = 4; hi.border_color = UT.GOLD
	hi.content_margin_left = 0
	for st in ["normal", "disabled"]: b.add_theme_stylebox_override(st, none)
	for st in ["hover", "focus", "pressed"]: b.add_theme_stylebox_override(st, hi)
	if sub != "":
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		var sl: Label = world.ui.lbl(sub, 14, UT.TEXT_DIM); sl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		sl.position = Vector2(30, 46); sl.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(sl)
		b.add_theme_constant_override("content_margin_top", 0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.text = "   " + tr(t) + "\n "
	b.mouse_entered.connect(func(): b.grab_focus(); world.sound.play("click2") if world.sound else null)
	b.pressed.connect(func(): f.call())
	v.add_child(b)
	return b

## Touch-Karte: groß, Symbol oben, Text unten (Daumen-tauglich, mind. 96 px hoch)
func _card(h: Control, t: String, ic: String, f: Callable, primary := false, sub := "") -> Button:
	var UT = load("res://scripts/ui_theme.gd")
	var b := Button.new(); b.text = t; b.icon = UT.icon(ic); b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.expand_icon = false; b.add_theme_constant_override("icon_max_width", 34)
	b.custom_minimum_size = Vector2(205 if primary else 150, 104); b.add_theme_font_override("font", UT.font_title()); b.add_theme_font_size_override("font_size", 20)
	var sbn := StyleBoxFlat.new(); sbn.bg_color = Color(0.1, 0.075, 0.05, 0.86) if not primary else Color(0.42, 0.29, 0.1, 0.92)
	sbn.set_corner_radius_all(16); sbn.set_border_width_all(2); sbn.border_color = Color(UT.GOLD, 0.55 if not primary else 0.95)
	sbn.content_margin_top = 14; sbn.content_margin_bottom = 10; sbn.shadow_color = Color(0, 0, 0, 0.35); sbn.shadow_size = 8
	var sbp := sbn.duplicate(); sbp.bg_color = sbn.bg_color.lightened(0.15)
	for st in ["normal", "hover", "focus"]: b.add_theme_stylebox_override(st, sbn)
	b.add_theme_stylebox_override("pressed", sbp)
	b.add_theme_color_override("font_color", UT.TEXT if not primary else Color(1, 0.95, 0.82)); b.add_theme_color_override("font_pressed_color", UT.GOLD)
	b.pressed.connect(func(): f.call())
	if sub != "":
		b.text = t + "\n" + sub; b.add_theme_font_size_override("font_size", 18)
	h.add_child(b)
	return b

## langsame Kamerafahrt hinter dem Titel
func _title_cam() -> void:
	if not world.cam: return
	var hp: Vector3 = world.HUT_POS
	var tw := create_tween().set_loops()
	tw.bind_node(root)
	var pose := func(t: float) -> void:
		var a := lerpf(-0.35, 0.35, t)
		var cp := hp + Vector3(sin(a - 0.9) * 19.0, 0, cos(a - 0.9) * 19.0)
		cp.y = maxf(world.h(cp.x, cp.z), world.WATER_H) + 4.5
		world.cam.global_position = cp; world.cam.look_at(hp + Vector3(4, 1.5, -3), Vector3.UP)
	pose.call(0.0)
	tw.tween_method(pose, 0.0, 1.0, 38.0).set_trans(Tween.TRANS_SINE)
	tw.tween_method(pose, 1.0, 0.0, 38.0).set_trans(Tween.TRANS_SINE)

func show_title() -> void:
	mode = "title"; world.get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hud(false)
	if root: root.queue_free()
	var UT = load("res://scripts/ui_theme.gd")
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root)
	_backdrop(0.0)
	_title_cam()
	var has_save := FileAccess.file_exists(world.surv.path())
	var info := _save_info() if has_save else ""
	var new_game := func(war: bool): _new_game(war)
	var hint: Label = world.ui.lbl("Version 3.20  ·  Modelle & Klänge CC0 (Quaternius, Kenney, OpenGameArt)  ·  Symbole game-icons.net (CC BY 3.0)", 12, Color(0.75, 0.7, 0.6, 0.8))
	if _touch():
		# Handy/Tablet: Logo oben mittig, Karten unten
		var grad := TextureRect.new(); grad.texture = _vgrad(); grad.set_anchors_preset(Control.PRESET_FULL_RECT); grad.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(grad)
		var top := VBoxContainer.new(); top.alignment = BoxContainer.ALIGNMENT_CENTER; root.add_child(top)
		var logo := TextureRect.new(); logo.texture = UT.tex("logo"); logo.custom_minimum_size = Vector2(380, 114)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; top.add_child(logo)
		var st: Label = UT.title_label("Vom Gestrandeten zum König", 18, Color(0.98, 0.93, 0.8)); st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; top.add_child(st)
		st.add_theme_constant_override("outline_size", 8); st.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.85))
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 14); row.alignment = BoxContainer.ALIGNMENT_CENTER; root.add_child(row)
		if has_save: _card(row, "Weiterspielen", "_story", func(): _resume(), true, info.split("  ·  ")[1] if info.count("  ·  ") >= 1 else "")
		_card(row, "Neues Spiel", "_settle", func(): new_game.call(false), not has_save)
		_card(row, "Lernwelt", "_scroll", func(): _new_game(false, true))
		_card(row, "Spielstände", "_chest", func(): show_slots())
		_card(row, "Kriegsmodus", "_swords", func(): new_game.call(true))
		_card(row, "Optionen", "_gfx", func(): show_options("title"))
		hint.add_theme_font_size_override("font_size", 11); root.add_child(hint)
		var place := func():
			var vs: Vector2 = root.get_viewport_rect().size; var ins: Vector4 = world.safe_ins()
			top.position = Vector2((vs.x - top.size.x) * 0.5, maxf(18.0, vs.y * 0.08) + ins.y)
			row.position = Vector2((vs.x - row.size.x) * 0.5, vs.y - row.size.y - 34.0 - ins.w)
			hint.position = Vector2((vs.x - hint.size.x) * 0.5, vs.y - 24.0 - ins.w * 0.5)
		row.resized.connect(place); top.resized.connect(place); place.call()
		row.modulate.a = 0.0; create_tween().tween_property(row, "modulate:a", 1.0, 0.6)
		return
	# PC: Verlauf links, Logo, Menüliste, Tastatur bedienbar
	var side := TextureRect.new(); side.texture = UT.tex("side"); side.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; side.stretch_mode = TextureRect.STRETCH_SCALE
	side.set_anchors_preset(Control.PRESET_LEFT_WIDE); side.custom_minimum_size.x = 760; side.size.x = 760; root.add_child(side)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 4); root.add_child(v)
	var logo := TextureRect.new(); logo.texture = UT.tex("logo"); logo.custom_minimum_size = Vector2(460, 138)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; v.add_child(logo)
	var st: Label = UT.title_label("Vom Gestrandeten zum König", 18, Color(0.86, 0.8, 0.68)); st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(st)
	var gap := Control.new(); gap.custom_minimum_size.y = 34; v.add_child(gap)
	var first: Button
	if has_save: first = _item(v, "Weiterspielen", func(): _resume(), info)
	var ng := _item(v, "Neues Spiel", func(): new_game.call(false))
	if first == null: first = ng
	_item(v, "Lernwelt", func(): _new_game(false, true))
	_item(v, "Spielstände", func(): show_slots())
	_item(v, "Kriegsmodus", func(): new_game.call(true))
	_item(v, "Optionen", func(): show_options("title"))
	_item(v, "Beenden", func(): world.get_tree().quit())
	root.add_child(hint)
	var keys: Label = world.ui.lbl("↑ ↓  wählen     Enter  bestätigen", 13, Color(0.8, 0.74, 0.62, 0.75)); root.add_child(keys)
	var place := func():
		var vs: Vector2 = root.get_viewport_rect().size
		v.position = Vector2(96, maxf(30.0, (vs.y - v.size.y) * 0.46))
		hint.position = Vector2(28, vs.y - 30)
		keys.position = Vector2(vs.x - keys.size.x - 32, vs.y - 32)
		side.size = Vector2(760, vs.y)
	v.resized.connect(place); place.call()
	first.call_deferred("grab_focus")
	v.modulate.a = 0.0
	var tw := create_tween(); tw.tween_property(v, "modulate:a", 1.0, 0.6)

## Verlauf von unten (Touch-Titel: Karten gut lesbar über der Welt)
func _vgrad() -> Texture2D:
	var g := Gradient.new(); g.set_color(0, Color(0, 0, 0, 0)); g.set_color(1, Color(0.03, 0.02, 0.01, 0.78)); g.add_point(0.55, Color(0, 0, 0, 0.05))
	var t := GradientTexture2D.new(); t.gradient = g; t.fill_from = Vector2(0, 0); t.fill_to = Vector2(0, 1); t.width = 8; t.height = 256
	return t

func _confirm_new() -> void:
	var v := _panel()
	_head(v, "Neues Spiel beginnen?")
	var l: Label = world.ui.lbl("Dein bisheriger Spielstand wird dabei überschrieben.", 18); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l)
	_btn(v, "Ja, neu anfangen", func(): show_create())
	_btn(v, "Zurück", func(): show_title())

# ---------- Charakter-Erstellung ----------
const FIG_TXT := {"Elf_Archer": "Waldläuferin aus dem Westen", "Dwarf_Warrior": "Bergvolk, zäh und stur", "Paladin": "Ritter des Ordens",
	"Knight": "Gefallener Hofritter", "Wizard": "Gelehrter mit Bart", "Hunter": "Jäger aus den Wäldern", "Blacksmith": "Schmied ohne Werkstatt",
	"Queen": "Bürgerin aus der Stadt", "Necromancer": "Verstoßener Magier"}
const HCOL_C := {"dunkelbraun": Color8(0x3a, 0x24, 0x18), "braun": Color8(0x7a, 0x4a, 0x24), "schwarz": Color8(0x15, 0x11, 0x0e),
	"blond": Color8(0xc8, 0xa0, 0x50), "rot": Color8(0xb0, 0x4a, 0x28), "grau": Color8(0x9a, 0x9a, 0x9a)}
var _pv_holder: Node3D

## Erstellung mit 3D-Vorschau links (dreht sich), Auswahl rechts. Touch: füllt den Bildschirm, große Felder.
func show_create() -> void:
	var UT = load("res://scripts/ui_theme.gd")
	var touch := _touch()
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var pw: float = minf(vs.x - 32.0, 1120.0) if not touch else vs.x - 24.0 - world.safe_ins().x - world.safe_ins().z
	var v := _panel(pw)
	_head(v, "Wer bist du?")
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 22); v.add_child(hb)
	# links: Vorschau + Name
	var lv := VBoxContainer.new(); lv.add_theme_constant_override("separation", 10); hb.add_child(lv)
	var ph := clampf(vs.y - (230.0 if touch else 300.0), 220.0, 470.0)
	var svc := SubViewportContainer.new(); svc.stretch = true; svc.custom_minimum_size = Vector2(ph * 0.74, ph); lv.add_child(svc)
	var sv := SubViewport.new(); sv.own_world_3d = true; sv.transparent_bg = true; sv.msaa_3d = Viewport.MSAA_4X; svc.add_child(sv)
	var we := WorldEnvironment.new(); var env := Environment.new(); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.72, 0.7); env.ambient_light_energy = 0.9; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; we.environment = env; sv.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 35, 0); sun.light_energy = 1.4; sv.add_child(sun)
	var rim := DirectionalLight3D.new(); rim.rotation_degrees = Vector3(-20, 200, 0); rim.light_energy = 0.8; rim.light_color = Color(1.0, 0.85, 0.6); sv.add_child(rim)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.05, 3.6); cam.fov = 34; sv.add_child(cam); cam.look_at(Vector3(0, 0.92, 0))
	var disc := MeshInstance3D.new(); var dm := CylinderMesh.new(); dm.top_radius = 0.9; dm.bottom_radius = 0.95; dm.height = 0.08; disc.mesh = dm
	var dmat := StandardMaterial3D.new(); dmat.albedo_color = Color(0.28, 0.22, 0.15); disc.material_override = dmat; disc.position.y = -0.04; sv.add_child(disc)
	_pv_holder = Node3D.new(); sv.add_child(_pv_holder)
	var spin := create_tween().set_loops(); spin.bind_node(svc)
	spin.tween_property(_pv_holder, "rotation:y", TAU, 14.0).from(0.0)
	_preview()
	var name := LineEdit.new(); name.text = look["name"]; name.placeholder_text = "Name"; name.custom_minimum_size = Vector2(0, 56 if touch else 48)
	name.add_theme_font_size_override("font_size", 24 if touch else 21); name.max_length = 18; name.alignment = HORIZONTAL_ALIGNMENT_CENTER; lv.add_child(name)
	name.text_changed.connect(func(tx): look["name"] = tx)
	# rechts: Figuren-Karten + Haarfarben + Start
	var rv := VBoxContainer.new(); rv.add_theme_constant_override("separation", 10); rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.add_child(rv)
	rv.add_child(_sub("Figur"))
	var grid := GridContainer.new(); grid.columns = 3; grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8); rv.add_child(grid)
	var cards := []
	for f in PkChar.PLAYER:
		var b := Button.new(); b.toggle_mode = true; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.text = tr(String(f[1])) + ("" if touch and vs.y < 700 else "\n" + tr(FIG_TXT.get(f[0], "")))
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.custom_minimum_size = Vector2(0, 64 if touch else 60); b.add_theme_font_size_override("font_size", 17 if touch else 16)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.theme_type_variation = "TabButton"
		b.button_pressed = look.get("pk", "Elf_Archer") == f[0]
		cards.append(b); grid.add_child(b)
		b.pressed.connect(func():
			look["pk"] = f[0]; look["male"] = not f[0] in ["Elf_Archer", "Queen"]
			for o in cards: o.set_pressed_no_signal(o == b)
			_preview())
	rv.add_child(_sub("Haarfarbe"))
	var cr := HBoxContainer.new(); cr.add_theme_constant_override("separation", 10); rv.add_child(cr)
	var sw := []
	for c in HCOL:
		var b := Button.new(); b.toggle_mode = true; b.custom_minimum_size = Vector2(54, 54) if touch else Vector2(44, 44); b.tooltip_text = tr(c)
		var n := StyleBoxFlat.new(); n.bg_color = HCOL_C[c]; n.set_corner_radius_all(40); n.set_border_width_all(3); n.border_color = Color(1, 0.95, 0.85, 0.3)
		var on := n.duplicate(); on.border_color = UT.GOLD; on.set_border_width_all(4)
		for st in ["normal", "hover", "focus"]: b.add_theme_stylebox_override(st, n)
		b.add_theme_stylebox_override("pressed", on); b.add_theme_stylebox_override("hover_pressed", on)
		b.button_pressed = look["hair_color"] == c
		sw.append(b); cr.add_child(b)
		b.pressed.connect(func():
			look["hair_color"] = c
			for o in sw: o.set_pressed_no_signal(o == b)
			_preview())
	rv.add_child(_sub("Schwierigkeit"))
	var dr := HBoxContainer.new(); dr.add_theme_constant_override("separation", 8); rv.add_child(dr)
	var dbs := []
	for di in 3:
		var b := Button.new(); b.toggle_mode = true; b.theme_type_variation = "TabButton"; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.text = tr(["Friedlich", "Normal", "Hart"][di]) + "\n" + tr(["keine Überfälle, halber Schaden", "wie gedacht", "mehr Gegner, mehr Schaden, schneller Hunger"][di])
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; b.add_theme_font_size_override("font_size", 15)
		b.custom_minimum_size.y = 58 if touch else 52; b.button_pressed = int(look.get("dif", 1)) == di
		dbs.append(b); dr.add_child(b)
		b.pressed.connect(func():
			look["dif"] = di
			for o in dbs: o.set_pressed_no_signal(o == b))
	if not Engine.get_meta("learn", false):
		rv.add_child(_sub("Weltgröße"))
		var wr := HBoxContainer.new(); wr.add_theme_constant_override("separation", 8); rv.add_child(wr)
		var wbs := []
		for wi in 3:
			var b := Button.new(); b.toggle_mode = true; b.theme_type_variation = "TabButton"; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.text = tr(["Normal · 512 m", "Riesig · 768 m", "Gigantisch · 1024 m"][wi]) + "\n" + tr(["läuft auf jedem Gerät flüssig", "2,25× Fläche, mehr Orte", "4× Fläche – erst testen, ob dein Gerät mitkommt"][wi])
			b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; b.add_theme_font_size_override("font_size", 15)
			b.custom_minimum_size.y = 58 if touch else 52; b.button_pressed = int(look.get("ws", 0)) == wi
			wbs.append(b); wr.add_child(b)
			b.pressed.connect(func():
				look["ws"] = wi
				for o in wbs: o.set_pressed_no_signal(o == b))
	var fill := Control.new(); fill.size_flags_vertical = Control.SIZE_EXPAND_FILL; rv.add_child(fill)
	var br := HBoxContainer.new(); br.add_theme_constant_override("separation", 10); rv.add_child(br)
	var bk := Button.new(); bk.text = "Zurück"; bk.custom_minimum_size = Vector2(160, 58 if touch else 52); bk.pressed.connect(func(): show_title()); br.add_child(bk)
	var go := Button.new(); go.text = "Los geht's!"; go.theme_type_variation = "PrimaryButton"; go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.custom_minimum_size.y = 58 if touch else 52; go.add_theme_font_size_override("font_size", 22); br.add_child(go)
	go.pressed.connect(func():
		look["name"] = name.text.strip_edges() if name.text.strip_edges() != "" else "Ansgar"
		_start_new())

## Vorschau-Figur neu bauen (gleiche Optionen wie im Spiel)
func _preview() -> void:
	if not is_instance_valid(_pv_holder): return
	for c in _pv_holder.get_children(): c.queue_free()
	var ch: Character = Character.make({"pk": look.get("pk", "Elf_Archer"), "male": look.get("male", true), "hair_color": look.get("hair_color", "braun")})
	ch.process_mode = Node.PROCESS_MODE_ALWAYS
	_pv_holder.add_child(ch)

func _start_new() -> void:
	world.surv.set_slot(world.surv.slot())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(world.surv.path()))
	# jede neue Welt ist anders; Lernwelt = feste Welt mit Hütte, Zielen und Wegweiser (Friedlich)
	Engine.set_meta("new_seed", 0 if Engine.get_meta("learn", false) else randi_range(1, 999999))
	if Engine.get_meta("learn", false): look["dif"] = 0
	Engine.set_meta("new_size", 512.0 if Engine.get_meta("learn", false) else [512.0, 768.0, 1024.0][clampi(int(look.get("ws", 0)), 0, 2)])
	Engine.set_meta("learn", false)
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
## PC: Menüliste links über der abgedunkelten Welt (wie der Titel). Touch: große Karten in der Mitte.
func show_pause() -> void:
	mode = "pause"; world.get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hud(false)
	if root: root.queue_free()
	var UT = load("res://scripts/ui_theme.gd")
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root)
	_backdrop(0.35)
	var save_title := func():
		world.surv.save_game(); Engine.set_meta("skip_title", false); world.get_tree().paused = false; world.get_tree().reload_current_scene()
	if _touch():
		var top: Label = UT.title_label("Pause", 34); top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(top)
		var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 14); g.add_theme_constant_override("v_separation", 14); root.add_child(g)
		_card(g, "Weiterspielen", "_story", func(): _resume(), true)
		_card(g, "Speichern", "_chest", func(): world.surv.save_game(); world.toast("Gespeichert."); _resume())
		_card(g, "Optionen", "_gfx", func(): show_options("pause"))
		_card(g, "Erfolge", "_trophy", func(): show_achievements())
		_card(g, "Meldungen", "_scroll", func(): show_log())
		_card(g, "Zum Titel", "_crown", save_title)
		var place := func():
			var vs: Vector2 = root.get_viewport_rect().size
			g.position = (vs - g.size) * 0.5 + Vector2(0, 30)
			top.position = Vector2((vs.x - top.size.x) * 0.5, g.position.y - 70.0)
		g.resized.connect(place); place.call()
		return
	var side := TextureRect.new(); side.texture = UT.tex("side"); side.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; side.stretch_mode = TextureRect.STRETCH_SCALE
	side.set_anchors_preset(Control.PRESET_LEFT_WIDE); side.custom_minimum_size.x = 640; side.size.x = 640; root.add_child(side)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 4); root.add_child(v)
	var hl: Label = UT.title_label("Pause", 40); v.add_child(hl)
	var sub: Label = world.ui.lbl(_save_info(), 15, UT.TEXT_DIM); sub.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; v.add_child(sub)
	var gap := Control.new(); gap.custom_minimum_size.y = 26; v.add_child(gap)
	var first := _item(v, "Weiterspielen", func(): _resume())
	_item(v, "Speichern", func(): world.surv.save_game(); world.toast("Gespeichert."); _resume())
	_item(v, "Optionen", func(): show_options("pause"))
	_item(v, "Erfolge", func(): show_achievements())
	_item(v, "Meldungen", func(): show_log())
	_item(v, "Speichern & zum Titel", save_title)
	_item(v, "Speichern & Beenden", func(): world.surv.save_game(); world.get_tree().quit())
	var place := func():
		var vs: Vector2 = root.get_viewport_rect().size
		v.position = Vector2(96, maxf(30.0, (vs.y - v.size.y) * 0.46)); side.size = Vector2(640, vs.y)
	v.resized.connect(place); place.call()
	first.call_deferred("grab_focus")

## Meldungsverlauf (Web v1.56): die letzten 40 Meldungen mit Tag und Uhrzeit
func show_log() -> void:
	var ui = world.ui; var UT = ui.UT
	var v := _panel(820)
	_head(v, "Meldungen")
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(780, minf(460.0, get_viewport().get_visible_rect().size.y - 260.0))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; v.add_child(sc)
	var l := VBoxContainer.new(); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.add_theme_constant_override("separation", 6); sc.add_child(l)
	if world.msg_log.is_empty(): l.add_child(ui.lbl("Noch keine Meldungen.", 16, UT.TEXT_DIM))
	for i in range(world.msg_log.size() - 1, -1, -1):
		var e: Array = world.msg_log[i]
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 12); l.add_child(h)
		var tl: Label = ui.lbl(String(e[0]), 14, UT.GOLD_DIM); tl.custom_minimum_size.x = 120; tl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; h.add_child(tl)
		var ml: Label = ui.lbl(String(e[1]), 16); ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ml.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; h.add_child(ml)
	_btn(v, "Zurück", func(): show_pause())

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
			["Schriften", ["Cinzel – Natanael Gama (SIL OFL 1.1)", "Alegreya Sans – Huerta Tipográfica (SIL OFL 1.1)", "Controller-Symbole: DejaVu Sans (Bitstream-Vera-Lizenz, frei)"]],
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

# ---------- Spielstand Export / Import (wie Web v2.12) ----------
## PC: Downloads/Kingdawn-Spielstaende · iPad/iPhone: App-Ordner „Kingdawn/Export“ (Dateien-App)
func _export_dir() -> String:
	if OS.has_feature("mobile"): return "user://Export"
	var dl := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	return (dl + "/Kingdawn-Spielstaende") if dl != "" else "user://Export"

func _export_dir_label() -> String:
	return tr("Dateien-App → Auf meinem iPad → Kingdawn → Export") if OS.has_feature("mobile") else ProjectSettings.globalize_path(_export_dir())

func _export_save(k: int) -> String:
	var src: String = world.surv.path(k)
	if not FileAccess.file_exists(src): return ""
	DirAccess.make_dir_recursive_absolute(_export_dir())
	var d = JSON.parse_string(FileAccess.get_file_as_string(src))
	var nm := "Spielstand"
	if d is Dictionary: nm = String(d.get("look", {}).get("name", "Spielstand")).validate_filename()
	var out := "%s/Kingdawn_%s_%s.json" % [_export_dir(), nm, Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")]
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null: return ""
	f.store_string(FileAccess.get_file_as_string(src)); f.close()
	return ProjectSettings.globalize_path(out)

func show_import() -> void:
	var UT = load("res://scripts/ui_theme.gd"); var S = world.surv
	var v := _panel(760.0)
	_head(v, "Spielstand importieren")
	var files := []
	var da := DirAccess.open(_export_dir())
	if da:
		for f in da.get_files():
			if f.ends_with(".json"): files.append(f)
	files.sort(); files.reverse()
	if files.is_empty():
		var l: Label = world.ui.lbl(tr("Keine Dateien gefunden. Leg eine exportierte .json-Datei hier ab:") + "\n" + _export_dir_label(), 15, UT.TEXT_DIM)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY; l.custom_minimum_size.x = 600; v.add_child(l)
	for f in files.slice(0, 8):
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); v.add_child(row)
		var l: Label = world.ui.lbl(f, 15); l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.clip_text = true; row.add_child(l)
		for k in [1, 2, 3]:
			var b := Button.new(); b.text = "%s %d" % [tr("Platz"), k]; b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; b.custom_minimum_size = Vector2(90, 44); row.add_child(b)
			b.pressed.connect(func():
				var txt := FileAccess.get_file_as_string(_export_dir() + "/" + f)
				var d = JSON.parse_string(txt)
				# nur echte Kingdawn-Stände übernehmen (Prüfung wie im Web: Felder „world“ und „inv“)
				if not (d is Dictionary and d.has("world") and d.has("inv")) or txt.length() > 12 * 1024 * 1024:
					world.toast("Das ist kein gültiger Kingdawn-Spielstand."); return
				var o := FileAccess.open(S.path(k), FileAccess.WRITE); o.store_string(txt); o.close()
				world.toast(tr("Importiert auf Platz %d.") % k); show_slots())
	_btn(v, "Zurück", func(): show_slots())
