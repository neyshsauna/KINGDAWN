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
	if world.player: world.player.vm_zeigen(on)   # Ego-Hand nicht im Menü

func _panel(w := 560.0) -> VBoxContainer:
	_hud(false)
	if root: root.queue_free()
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root)
	_backdrop(0.45)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(w, 0); root.add_child(pc)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); pc.add_child(v)
	# Umbrechender Text ohne feste Breite macht das Fenster endlos hoch: Knöpfe lägen außerhalb des Bildschirms
	v.child_entered_tree.connect(func(c): if c is Label and c.autowrap_mode != TextServer.AUTOWRAP_OFF and c.custom_minimum_size.x < 1.0: c.custom_minimum_size.x = w - 70.0)
	var ctr := func():
		if not is_instance_valid(pc): return
		var vs := root.get_viewport_rect().size
		pc.scale = Vector2.ONE * minf(1.0, (vs.y - 16.0) / maxf(pc.size.y, 1.0))   # passt immer ganz aufs Handy
		pc.position = (vs - pc.size * pc.scale) * 0.5
	pc.resized.connect(ctr); root.resized.connect(ctr)   # auch beim Drehen des Handys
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
	var d = world.surv.read_save(sl)
	if not d is Dictionary: return ""
	var w: Dictionary = d.get("world", {})
	var day := int(w.get("cr", {}).get("day", 0)) + 1
	var dif: String = tr(["Friedlich", "Normal", "Hart"][int(d.get("look", {}).get("dif", 1))])
	return "%s  ·  %s %d  ·  %s  ·  %s" % [String(d.get("look", {}).get("name", "")), tr("Tag"), day, tr("Große Welt") if float(w.get("size", 320)) > 320.0 else tr("Kleine Welt"), dif]

## Neues Spiel: freien Platz nehmen, sonst nachfragen (überschreibt den aktuellen)
## Volk wählen: Start als Bürger, dann hocharbeiten (laufbahn.gd)
func show_volk() -> void:
	var UT = load("res://scripts/ui_theme.gd")
	var pw := 720.0 if not _touch() else minf(get_viewport().get_visible_rect().size.x - 40.0, 860.0)
	var v := _panel(pw)   # umbrechende Texte brauchen eine feste Breite, sonst wird das Fenster endlos hoch
	_head(v, "Als Volk starten")
	var l: Label = world.ui.lbl("Du beginnst als einfacher Bürger eines Reichs und arbeitest dich hoch, bis du es regierst.", 17); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = pw - 70.0; v.add_child(l)
	for k in Volk.V:
		var e: Dictionary = Volk.V[k]
		var pc := PanelContainer.new(); pc.theme_type_variation = "Card"; v.add_child(pc)
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 14); pc.add_child(h)
		var fa := ColorRect.new(); fa.color = e["col"]; fa.custom_minimum_size = Vector2(14, 60); h.add_child(fa)
		var tv := VBoxContainer.new(); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(tv)
		tv.add_child(UT.title_label(e["leute"], 24, UT.GOLD))
		var il: Label = world.ui.lbl(e["info"], 15, UT.TEXT_DIM); il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; il.custom_minimum_size.x = pw - 290.0; tv.add_child(il)
		var rl: Label = world.ui.lbl("  →  ".join(e["raenge"].map(func(x): return tr(String(x[0])))), 14, UT.TEXT); rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; rl.custom_minimum_size.x = pw - 290.0; tv.add_child(rl)
		for pm in [["plus", "+ ", UT.GREEN], ["minus", "− ", Color(0.95, 0.5, 0.42)]]:   # Stärken und Schwächen
			for t in e.get(pm[0], []):
				var sl: Label = world.ui.lbl(pm[1] + tr(String(t)), 15, pm[2]); sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; sl.custom_minimum_size.x = pw - 290.0; tv.add_child(sl)
		var b := Button.new(); b.text = "Wählen"; b.theme_type_variation = "PrimaryButton"; b.custom_minimum_size = Vector2(150, 56); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func(): _new_game(false, k)); h.add_child(b)
	_btn(v, "Zurück", func(): show_title())

var _slot_vor := -1   # Platz vor „Neues Spiel“: wer abbricht, spielt wieder dort weiter
func _new_game(war: bool, volk := "") -> void:
	Engine.set_meta("volk_new", volk)
	Engine.set_meta("war_new", war)
	var S = world.surv
	if _slot_vor < 0: _slot_vor = S.slot()
	if not FileAccess.file_exists(S.path()): return show_create()
	for k in [1, 2, 3]:
		if not FileAccess.file_exists(S.path(k)): S.set_slot(k); return show_create()
	_confirm_new()

## Testwelt: Thema wählen und sofort loslegen (testwelt.gd); rührt keinen Spielstand an
func show_testwelt() -> void:
	var v := _panel()
	_head(v, "Testwelt")
	var l: Label = world.ui.lbl("Zum Ausprobieren, ohne zu suchen. Nichts wird gespeichert, deine Spielstände bleiben unberührt.", 16); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l)
	var T: Dictionary = load("res://scripts/testwelt.gd").THEMEN
	for k in T: _item(v, T[k][0], func(): _start_test(k), tr(T[k][1]))
	_btn(v, "Zurück", func(): show_title())

func _start_test(k: String) -> void:
	Engine.set_meta("testwelt", k); Engine.set_meta("new_seed", 7); Engine.set_meta("new_size", 512.0)
	Engine.set_meta("war_new", false); Engine.set_meta("volk_new", ""); Engine.set_meta("skip_title", true)
	world.get_tree().paused = false; world.get_tree().reload_current_scene()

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
				S.remove_save(k); show_slots())
		else:
			var nb := Button.new(); nb.text = "Neues Spiel"; nb.custom_minimum_size = Vector2(170, 56 if hb else 46); h.add_child(nb)
			nb.pressed.connect(func(): _slot_vor = S.slot(); S.set_slot(k); Engine.set_meta("war_new", false); Engine.set_meta("volk_new", ""); show_create())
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
	var big := _touch()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(400, (64 if big else 56) if sub == "" else (82 if big else 74))
	b.add_theme_font_override("font", UT.font_title()); b.add_theme_font_size_override("font_size", 27 if big else 25)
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
		sl.position = Vector2(26, 52); sl.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(sl)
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
	var sbn := StyleBoxFlat.new(); sbn.bg_color = Color(0.07, 0.09, 0.14, 0.86) if not primary else Color(0.18, 0.3, 0.42, 0.92)
	sbn.set_corner_radius_all(16); sbn.set_border_width_all(2); sbn.border_color = Color(UT.GOLD, 0.55 if not primary else 0.95)
	sbn.content_margin_top = 14; sbn.content_margin_bottom = 10; sbn.shadow_color = Color(0, 0, 0, 0.35); sbn.shadow_size = 8
	var sbp := sbn.duplicate(); sbp.bg_color = sbn.bg_color.lightened(0.15)
	for st in ["normal", "hover", "focus"]: b.add_theme_stylebox_override(st, sbn)
	b.add_theme_stylebox_override("pressed", sbp)
	b.add_theme_color_override("font_color", UT.TEXT if not primary else UT.INK); b.add_theme_color_override("font_pressed_color", UT.GOLD)
	b.pressed.connect(func(): f.call())
	if sub != "":
		b.text = t + "\n" + sub; b.add_theme_font_size_override("font_size", 18)
	h.add_child(b)
	return b

## Hinter dem Titel wechseln Szenen der Welt (Burg im Morgenrot, Dorf am Abend, Burg im Abendrot),
## jede mit langsamer Kamerafahrt; beim Weiterspielen wird die echte Tageszeit wiederhergestellt.
var _tod_keep := -1.0
var _shot_i := randi() % 4

func _title_shots() -> Array:
	var R = world.realm
	var fs: Array = R.places.filter(func(q): return q["t"] == "f") if R else []
	var vs: Array = R.places.filter(func(q): return q["t"] == "v") if R else []
	var hp: Vector3 = world.HUT_POS
	var out := []
	if not fs.is_empty():   # Burg im Morgenrot: Fahrt auf die Burg zu, über den Baumwipfeln
		var c: Vector3 = fs[0]["pos"]; var d := (hp - c); d.y = 0; d = (d.normalized() if d.length() > 1.0 else Vector3(0, 0, 1)).rotated(Vector3.UP, 0.7)
		var sd0 := d.cross(Vector3.UP)
		out.append({"tod": 0.3, "fly": true, "a": c + d * 90.0, "b": c + d * 66.0, "ha": 30.0, "hb": 24.0, "look": c + Vector3(0, 4, 0) + sd0 * 40.0})
	if not vs.is_empty():   # Dorf in der Abenddämmerung: langsamer Schwenk um das Dorf
		var v: Vector3 = vs[0]["pos"]
		out.append({"tod": 0.69, "fly": true, "a": v + Vector3(58, 0, 26), "b": v + Vector3(28, 0, 56), "ha": 34.0, "hb": 28.0, "look": v + Vector3(-12, 0, 12)})
	# See im Morgenlicht: knapp übers Wasser gleiten, Blick zur Insel in der Mitte
	var l2: Vector2 = world.lake_c(); var lc := Vector3(l2.x, 0, l2.y); var lr: float = 64.0 if world.lake2 else 40.0
	var ld := (Vector3.ZERO - lc); ld.y = 0; ld = ld.normalized() if ld.length() > 1.0 else Vector3(1, 0, 0)
	var lt := ld.cross(Vector3.UP)
	out.insert(1, {"tod": 0.32, "fly": true, "a": lc - ld * (lr * 0.88) - lt * 22.0, "b": lc - ld * (lr * 0.88) + lt * 22.0, "ha": 8.0, "hb": 10.0, "look": lc + Vector3(0, 5, 0)})
	return out

func _title_cam() -> void:
	if not world.cam: return
	if _tod_keep < 0.0: _tod_keep = world.tod
	if not world.cam.has_meta("attr0"): world.cam.set_meta("attr0", world.cam.attributes)
	var ca := CameraAttributesPractical.new()
	ca.dof_blur_far_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"   # Web/iPhone: Tiefenunschärfe wirkt dort wie milchiger Schleier
	ca.dof_blur_far_distance = 150.0; ca.dof_blur_far_transition = 260.0; ca.dof_blur_amount = 0.02
	world.cam.attributes = ca
	var shots := _title_shots()
	if OS.get_environment("SHOT") != "": _shot_i = int(OS.get_environment("SHOT"))   # Test: feste Einstellung
	var fade := ColorRect.new(); fade.color = Color(0, 0, 0, 1); fade.set_anchors_preset(Control.PRESET_FULL_RECT); fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade); root.move_child(fade, 0)
	var play := func(self_ref: Callable) -> void:
		if not is_instance_valid(root) or mode != "title": return
		var sh: Dictionary = shots[_shot_i % shots.size()]; _shot_i += 1
		world.tod = sh["tod"]; world._apply_tod()
		if world.flying != sh["fly"]: world.fly_mode(sh["fly"])
		var pose := func(t: float) -> void:
			var p: Vector3 = (sh["a"] as Vector3).lerp(sh["b"], t)
			# höchster Boden im Umkreis 28 m statt nur direkt darunter: sonst flog die Kamera am Hang durch Baumkronen
			var gy: float = maxf(world.h(p.x, p.z), world.WATER_H)
			for k in 8:
				var o := Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * 28.0
				gy = maxf(gy, world.h(p.x + o.x, p.z + o.z) + 14.0)   # +14: Baumkronen am Rand
			p.y = gy + lerpf(sh["ha"], sh["hb"], t)
			world.cam.global_position = p; world.cam.look_at(sh["look"], Vector3.UP)
			if world.cam.attributes is CameraAttributesPractical: (world.cam.attributes as CameraAttributesPractical).dof_blur_far_distance = maxf(80.0, p.distance_to(sh["look"]) + 40.0)
		pose.call(0.0)
		var tw := create_tween(); tw.bind_node(root)
		tw.tween_property(fade, "color:a", 0.0, 1.2)
		tw.parallel().tween_method(pose, 0.0, 1.0, 17.0).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(fade, "color:a", 1.0, 1.0).set_delay(16.0)
		tw.tween_callback(func(): self_ref.call(self_ref))
	play.call(play)

## echte Tageszeit und Sichtweite zurück, wenn das Spiel weiterläuft
func _title_restore() -> void:
	if _tod_keep >= 0.0: world.tod = _tod_keep; world._apply_tod(); _tod_keep = -1.0
	if world.cam and world.cam.has_meta("attr0"): world.cam.attributes = world.cam.get_meta("attr0"); world.cam.remove_meta("attr0")
	if world.flying: world.fly_mode(false)

func show_title() -> void:
	mode = "title"; world.get_tree().paused = true
	if _slot_vor >= 0: world.surv.set_slot(_slot_vor); _slot_vor = -1
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hud(false)
	if root: root.queue_free()
	var UT = load("res://scripts/ui_theme.gd")
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root)
	_backdrop(0.0)
	_title_cam()
	var touch := _touch()
	var has_save := FileAccess.file_exists(world.surv.path())
	var info := _save_info() if has_save else ""
	var new_game := func(war: bool): _new_game(war)
	var hint: Label = world.ui.lbl("Version 4.03  ·  Modelle & Klänge CC0 (Quaternius, Kenney, OpenGameArt)  ·  Symbole game-icons.net (CC BY 3.0)", 11 if touch else 12, Color(0.75, 0.7, 0.6, 0.75))
	# Verlauf links (Menü gut lesbar), Logo, Untertitel, Menüliste – auf PC und Tablet gleich, auf Touch größer
	var side := TextureRect.new(); side.texture = UT.tex("side"); side.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; side.stretch_mode = TextureRect.STRETCH_SCALE
	side.set_anchors_preset(Control.PRESET_LEFT_WIDE); side.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(side)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 2); root.add_child(v)
	var logo := TextureRect.new(); logo.texture = UT.tex("logo"); logo.custom_minimum_size = Vector2(440, 132)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; v.add_child(logo)
	var sf := FontVariation.new(); sf.base_font = UT.font_title(); sf.spacing_glyph = 4
	var st: Label = UT.title_label("ERST EIN FEUER. DANN EIN REICH.", 17, UT.TEXT); st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.add_theme_font_override("font", sf); st.add_theme_constant_override("outline_size", 6); st.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.01, 0.8)); v.add_child(st)
	var gap := Control.new(); gap.custom_minimum_size.y = 26 if touch else 34; v.add_child(gap)
	var first: Button
	if has_save: first = _item(v, "Weiterspielen", func(): _resume(), info)
	var ng := _item(v, "Neues Spiel", func(): new_game.call(false))
	if first == null: first = ng
	_item(v, "Als Volk starten", func(): show_volk())
	_item(v, "Spielstände", func(): show_slots())
	_item(v, "Kriegsmodus", func(): new_game.call(true))
	_item(v, "Testwelt", func(): show_testwelt())
	_item(v, "Optionen", func(): show_options("title"))
	if not OS.has_feature("mobile"): _item(v, "Beenden", func(): world.get_tree().quit())
	root.add_child(hint)
	var keys: Label = world.ui.lbl("↑ ↓  wählen     Enter  bestätigen", 13, Color(UT.TEXT_DIM, 0.75)); root.add_child(keys); keys.visible = not touch
	var place := func():
		var vs: Vector2 = root.get_viewport_rect().size; var ins: Vector4 = world.safe_ins()
		var frei := vs.y - 44.0 - ins.y   # unten steht die Versionszeile
		v.scale = Vector2.ONE * minf(1.0, (frei - 8.0) / maxf(v.size.y, 1.0))   # niedrige Handys: ganzes Menü verkleinern statt unten abschneiden
		v.position = Vector2(maxf(56.0, vs.x * 0.05) + ins.x, ins.y + maxf(8.0, (frei - v.size.y * v.scale.y) * 0.45))
		hint.position = Vector2(28 + ins.x, vs.y - 26 - ins.w * 0.5)
		keys.position = Vector2(vs.x - keys.size.x - 32, vs.y - 32)
		side.offset_right = minf(820.0, vs.x * 0.62)
	v.resized.connect(place); root.resized.connect(place); place.call()   # auch beim Drehen des Handys
	if not touch: first.call_deferred("grab_focus")
	v.modulate.a = 0.0
	var tw := create_tween(); tw.tween_property(v, "modulate:a", 1.0, 0.8)

## Verlauf von unten (Touch-Titel: Karten gut lesbar über der Welt)
func _vgrad() -> Texture2D:
	var g := Gradient.new(); g.set_color(0, Color(0, 0, 0, 0)); g.set_color(1, Color(0.03, 0.02, 0.01, 0.78)); g.add_point(0.55, Color(0, 0, 0, 0.05))
	var t := GradientTexture2D.new(); t.gradient = g; t.fill_from = Vector2(0, 0); t.fill_to = Vector2(0, 1); t.width = 8; t.height = 256
	return t

func _confirm_new() -> void:
	var v := _panel()
	_head(v, "Neues Spiel beginnen?")
	var l: Label = world.ui.lbl("Alle Plätze sind belegt. Welcher Spielstand soll überschrieben werden?", 18); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l)
	for k in [1, 2, 3]:
		var b := _btn(v, "%s %d  ·  %s" % [tr("Platz"), k, _save_info(k)], func(): world.surv.set_slot(k); show_create())
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_btn(v, "Zurück", func(): show_title())

# ---------- Charakter-Erstellung ----------
const FIG_TXT := {"Elf_Archer": "Waldläuferin aus dem Westen", "Dwarf_Warrior": "Bergvolk, zäh und stur", "Paladin": "Ritter des Ordens",
	"Knight_01": "Gefallener Hofritter", "Wizard": "Gelehrter mit Bart", "Hunter": "Jäger aus den Wäldern", "Blacksmith": "Schmied ohne Werkstatt",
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
	var ph := clampf(vs.y - (330.0 if touch else 380.0), 200.0, 400.0)
	var stage := Control.new(); stage.custom_minimum_size = Vector2(ph * 0.82, ph); lv.add_child(stage)
	var glow := TextureRect.new(); glow.texture = _spot(); glow.set_anchors_preset(Control.PRESET_FULL_RECT); glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE; glow.mouse_filter = Control.MOUSE_FILTER_IGNORE; stage.add_child(glow)
	var svc := SubViewportContainer.new(); svc.stretch = true; svc.set_anchors_preset(Control.PRESET_FULL_RECT); stage.add_child(svc)
	var sv := SubViewport.new(); sv.own_world_3d = true; sv.transparent_bg = true; sv.msaa_3d = Viewport.MSAA_4X; svc.add_child(sv)
	# Studiolicht wie bei den Figurenbildern: gedämpftes Umgebungslicht, warmes Hauptlicht, kühles Kantenlicht (nichts überstrahlt)
	var we := WorldEnvironment.new(); var env := Environment.new(); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.64, 0.72); env.ambient_light_energy = 0.45; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; we.environment = env; sv.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 40, 0); sun.light_energy = 1.25; sun.light_color = Color(1.0, 0.9, 0.78); sv.add_child(sun)   # ohne Schatten: gab Streifen auf Gesicht und Rüstung
	var rim := DirectionalLight3D.new(); rim.rotation_degrees = Vector3(-15, 200, 0); rim.light_energy = 1.1; rim.light_color = Color(0.7, 0.8, 1.0); sv.add_child(rim)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.0, 3.7); cam.fov = 32; sv.add_child(cam); cam.look_at(Vector3(0, 0.8, 0))
	var disc := MeshInstance3D.new(); var dm := CylinderMesh.new(); dm.top_radius = 0.72; dm.bottom_radius = 0.78; dm.height = 0.1; disc.mesh = dm
	var dmat := StandardMaterial3D.new(); dmat.albedo_color = Color(0.05, 0.08, 0.15); dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; disc.material_override = dmat; disc.position.y = -0.05; sv.add_child(disc)
	var ring := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 0.74; tm.outer_radius = 0.79; ring.mesh = tm
	var rmat := StandardMaterial3D.new(); rmat.albedo_color = Color(0.79, 0.83, 0.88); rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rmat; tm.inner_radius = 0.76; tm.outer_radius = 0.785; ring.position.y = 0.0; sv.add_child(ring)
	_pv_holder = Node3D.new(); sv.add_child(_pv_holder)
	var sway := create_tween().set_loops(); sway.bind_node(svc)   # dreht sich langsam hin und her, Gesicht bleibt sichtbar
	sway.tween_property(_pv_holder, "rotation:y", 0.55, 4.0).from(-0.55).set_trans(Tween.TRANS_SINE)
	sway.tween_property(_pv_holder, "rotation:y", -0.55, 4.0).set_trans(Tween.TRANS_SINE)
	_preview()
	var name := LineEdit.new(); name.text = look["name"]; name.placeholder_text = "Name"; name.custom_minimum_size = Vector2(0, 56 if touch else 48)
	name.add_theme_font_size_override("font_size", 24 if touch else 21); name.max_length = 18; name.alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nrow := HBoxContainer.new(); nrow.add_theme_constant_override("separation", 6); lv.add_child(nrow); nrow.add_child(name)
	# Würfel: zufälliger Name – damit kommt man auch ohne Tastatur (Controller) zu einem Namen
	var dice := Button.new(); dice.text = tr("Zufall")
	dice.tooltip_text = tr("Zufälliger Name"); dice.custom_minimum_size = Vector2(0, 56 if touch else 48); nrow.add_child(dice)
	dice.pressed.connect(func():
		var Settlers = load("res://scripts/settlers.gd")
		var pool: Array = Settlers.NAMES_M if look["male"] else Settlers.NAMES_F
		var nn: String = name.text
		while nn == name.text: nn = String(pool.pick_random())
		name.text = nn; look["name"] = nn)
	name.text_changed.connect(func(tx): look["name"] = tx)
	_name_passend = func():   # Name passt zum Geschlecht, solange man keinen eigenen getippt hat
		var St = load("res://scripts/settlers.gd"); var falsch: Array = St.NAMES_F if look["male"] else St.NAMES_M + ["Ansgar"]
		if name.text in falsch: name.text = "Ansgar" if look["male"] else String(St.NAMES_F.pick_random()); look["name"] = name.text
	_name_passend.call()
	if OS.has_feature("web") and touch:
		name.editable = false
		name.gui_input.connect(func(ev):
			if ev is InputEventScreenTouch and ev.pressed or ev is InputEventMouseButton and ev.pressed:
				var r = JavaScriptBridge.eval("prompt(%s, %s)" % [JSON.stringify(tr("Wie heißt du?")), JSON.stringify(name.text)], true)
				if r is String and r.strip_edges() != "":
					name.text = r.strip_edges().left(18); look["name"] = name.text)
	# rechts: Würfel-Baukasten (nur Aussehen, Ausrüstung erspielt man) – Reihen wie in der HTML-Fassung plus Frisur/Bart/Körperbau
	var rv := VBoxContainer.new(); rv.add_theme_constant_override("separation", 10); rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.add_child(rv)
	var scr := ScrollContainer.new(); scr.size_flags_vertical = Control.SIZE_EXPAND_FILL; scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scr.custom_minimum_size.y = ph; rv.add_child(scr)
	var ov := VBoxContainer.new(); ov.add_theme_constant_override("separation", 8); ov.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scr.add_child(ov)
	_kit_defaults()
	var redo := []   # Reihen neu markieren (nach Zufall)
	var beard_row := []
	var opt_row := func(title: String, key: String, labels: Array, vals: Array) -> void:
		ov.add_child(_sub(title))
		var fl := HFlowContainer.new(); fl.add_theme_constant_override("h_separation", 6); fl.add_theme_constant_override("v_separation", 6); ov.add_child(fl)
		var bs := []
		for k in labels.size():
			var b := Button.new(); b.toggle_mode = true; b.theme_type_variation = "TabButton"; b.text = tr(String(labels[k]))
			b.custom_minimum_size = Vector2(0, 52 if touch else 42); b.add_theme_font_size_override("font_size", 17 if touch else 15)
			bs.append(b); fl.add_child(b)
			b.pressed.connect(func():
				look[key] = vals[k]
				if key == "male":
					for n in beard_row: n.visible = look["male"]
					_name_passend.call()
				for o in bs: o.set_pressed_no_signal(o == b)
				_preview())
		var mark := func(): for k in bs.size(): bs[k].set_pressed_no_signal(look.get(key) == vals[k])
		mark.call(); redo.append(mark)
		if key == "k_bart": beard_row.append_array([ov.get_child(ov.get_child_count() - 2), fl])
	var col_row := func(title: String, key: String, cols: Array, vals: Array) -> void:
		ov.add_child(_sub(title))
		var fl := HFlowContainer.new(); fl.add_theme_constant_override("h_separation", 8); fl.add_theme_constant_override("v_separation", 8); ov.add_child(fl)
		var bs := []
		for k in cols.size():
			var b := Button.new(); b.toggle_mode = true; b.custom_minimum_size = Vector2(52, 52) if touch else Vector2(42, 42)
			var n := StyleBoxFlat.new(); n.bg_color = cols[k]; n.set_corner_radius_all(40); n.set_border_width_all(3); n.border_color = Color(0.86, 0.9, 0.96, 0.3)
			var on := n.duplicate(); on.border_color = UT.GOLD; on.set_border_width_all(4)
			for st in ["normal", "hover", "focus"]: b.add_theme_stylebox_override(st, n)
			b.add_theme_stylebox_override("pressed", on); b.add_theme_stylebox_override("hover_pressed", on)
			bs.append(b); fl.add_child(b)
			b.pressed.connect(func():
				look[key] = vals[k]
				for o in bs: o.set_pressed_no_signal(o == b)
				_preview())
		var mark := func(): for k in bs.size(): bs[k].set_pressed_no_signal(look.get(key) == vals[k])
		mark.call(); redo.append(mark)
	opt_row.call("Geschlecht", "male", ["Mann", "Frau"], [true, false])
	opt_row.call("Körperbau", "k_bau", ["Schlank", "Normal", "Kräftig"], [0, 1, 2])
	col_row.call("Hautton", "k_haut", VoxChar.SKIN, range(VoxChar.SKIN.size()))
	col_row.call("Augen", "k_augen", VoxChar.EYES, range(VoxChar.EYES.size()))
	opt_row.call("Frisur", "k_frisur", ["Kurz", "Seitenscheitel", "Lang", "Zopf", "Locken", "Dutt", "Irokese", "Glatze", "Pferdeschwanz"], VoxChar.FRISUREN + ["pferd"])
	col_row.call("Haarfarbe", "hair_color", HCOL.map(func(c): return HCOL_C[c]), HCOL)
	opt_row.call("Bart", "k_bart", ["Keiner", "Stoppeln", "Schnauzer", "Kinnbart", "Vollbart", "Langer Bart"], VoxChar.BAERTE)
	for n in beard_row: n.visible = look["male"]
	col_row.call("Kleidung", "k_kleid", VoxChar.KLEID, range(VoxChar.KLEID.size()))
	col_row.call("Fraktion – Farbe deiner Soldaten und Wachen", "fc", load("res://scripts/realm.gd").ARMS_COL, range(load("res://scripts/realm.gd").ARMS_COL.size()))
	var rnd := Button.new(); rnd.text = tr("Zufälliges Aussehen"); rnd.custom_minimum_size.y = 52 if touch else 44; ov.add_child(rnd)
	rnd.pressed.connect(func():
		_kit_random()
		for m in redo: m.call()
		for n in beard_row: n.visible = look["male"]
		_name_passend.call(); _preview())
	var ov2 := ov   # Schwierigkeit/Weltgröße kommen mit in die Liste
	rv = ov2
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
			b.text = tr(["Normal · 768 m", "Riesig · 1024 m", "Gigantisch · 1536 m"][wi]) + "\n" + tr(["kürzeste Ladezeit", "1,8× Fläche, mehr Orte", "4× Fläche – erst testen, ob dein Gerät mitkommt"][wi])
			b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; b.add_theme_font_size_override("font_size", 15)
			b.custom_minimum_size.y = 58 if touch else 52; b.button_pressed = int(look.get("ws", 0)) == wi
			wbs.append(b); wr.add_child(b)
			b.pressed.connect(func():
				look["ws"] = wi
				for o in wbs: o.set_pressed_no_signal(o == b))
	var br := HBoxContainer.new(); br.add_theme_constant_override("separation", 10); scr.get_parent().add_child(br)
	var bk := Button.new(); bk.text = "Zurück"; bk.custom_minimum_size = Vector2(160, 58 if touch else 52); bk.pressed.connect(func(): show_title()); br.add_child(bk)
	var go := Button.new(); go.text = "Weiter"; go.theme_type_variation = "PrimaryButton"; go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.custom_minimum_size.y = 58 if touch else 52; go.add_theme_font_size_override("font_size", 22); br.add_child(go)
	go.pressed.connect(func():
		look["name"] = name.text.strip_edges() if name.text.strip_edges() != "" else "Ansgar"
		_start_new())

var _name_passend := func(): pass
## Baukasten: Standardwerte (auch für Spielstände von vorher) und Zufall
func _kit_defaults() -> void:
	if look.has("k_frisur"): return
	look["k_bau"] = 1; look["k_haut"] = 1; look["k_augen"] = 0; look["k_frisur"] = "kurz" if look.get("male", true) else "zopf"
	look["k_bart"] = ""; look["k_kleid"] = 0; look["fc"] = 0; look["k_seed"] = randi() % 100000
	if not look.has("hair_color"): look["hair_color"] = "braun"
	look.erase("pk")

func _kit_random() -> void:
	look["male"] = randf() < 0.5
	look["k_bau"] = [0, 1, 1, 2].pick_random(); look["k_haut"] = randi() % VoxChar.SKIN.size(); look["k_augen"] = randi() % VoxChar.EYES.size()
	look["k_frisur"] = (VoxChar.FRISUREN + ["pferd"]).pick_random() if look["male"] else ["lang", "zopf", "dutt", "locken", "pferd", "kurz"].pick_random()
	look["hair_color"] = HCOL.pick_random(); look["k_bart"] = VoxChar.BAERTE.pick_random() if look["male"] else ""
	look["k_kleid"] = randi() % VoxChar.KLEID.size(); look["k_seed"] = randi() % 100000

## Figuren, bei denen Haare oder Bart zu sehen sind (Ritter, Paladin, Zauberer, Nekromant tragen Helm/Kapuze)
const HAIR_PK := ["Elf_Archer", "Dwarf_Warrior", "Hunter", "Blacksmith", "Queen"]

## weicher Lichtkegel hinter der Vorschau-Figur
func _spot() -> Texture2D:
	var g := Gradient.new(); g.set_color(0, Color(0.55, 0.7, 1.0, 0.30)); g.set_color(1, Color(0.55, 0.7, 1.0, 0.0))
	var t := GradientTexture2D.new(); t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.4); t.fill_to = Vector2(0.5, 0.0); t.width = 128; t.height = 160
	return t

## Vorschau-Figur neu bauen (gleiche Optionen wie im Spiel)
func _preview() -> void:
	if not is_instance_valid(_pv_holder): return
	for c in _pv_holder.get_children(): c.queue_free()
	_kit_defaults()
	var ch: Character = Character.make(look.duplicate())
	ch.process_mode = Node.PROCESS_MODE_ALWAYS
	_pv_holder.add_child(ch)

func _start_new() -> void:
	world.surv.set_slot(world.surv.slot())
	world.surv.remove_save()
	Engine.set_meta("new_seed", randi_range(1, 999999))   # jede neue Welt ist anders
	Engine.set_meta("new_size", [768.0, 1024.0, 1536.0][clampi(int(look.get("ws", 0)), 0, 2)])
	var f := FileAccess.open("user://new_look.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(look)); f.close()
	Engine.set_meta("skip_title", true)
	world.get_tree().paused = false
	world.get_tree().reload_current_scene()

func _resume() -> void:
	if mode == "title": _title_restore()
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
		world.surv.save_game(); Engine.set_meta("testwelt", null); Engine.set_meta("skip_title", false); world.get_tree().paused = false; world.get_tree().reload_current_scene()
	if _touch():
		var top: Label = UT.title_label("Pause", 34); top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(top)
		var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 14); g.add_theme_constant_override("v_separation", 14); root.add_child(g)
		_card(g, "Weiterspielen", "_story", func(): _resume(), true)
		_card(g, "Speichern", "_chest", func(): world.surv.save_hand(); _resume())
		_card(g, "Optionen", "_gfx", func(): show_options("pause"))
		_card(g, "Erfolge", "_trophy", func(): show_achievements())
		_card(g, "Meldungen", "_scroll", func(): show_log())
		_card(g, "Leistungstest", "_research", func(): _resume(); world.bench())
		_card(g, "Zum Titel", "_crown", save_title)
		var place := func():
			var vs: Vector2 = root.get_viewport_rect().size
			g.position = (vs - g.size) * 0.5 + Vector2(0, 30)
			top.position = Vector2((vs.x - top.size.x) * 0.5, g.position.y - 70.0)
		g.resized.connect(place); root.resized.connect(place); place.call()
		return
	var side := TextureRect.new(); side.texture = UT.tex("side"); side.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; side.stretch_mode = TextureRect.STRETCH_SCALE
	side.set_anchors_preset(Control.PRESET_LEFT_WIDE); side.custom_minimum_size.x = 640; side.size.x = 640; root.add_child(side)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 4); root.add_child(v)
	var hl: Label = UT.title_label("Pause", 40); v.add_child(hl)
	var sub: Label = world.ui.lbl(tr("Testwelt") if world.testwelt else _save_info(), 15, UT.TEXT_DIM); sub.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; v.add_child(sub)
	var gap := Control.new(); gap.custom_minimum_size.y = 26; v.add_child(gap)
	var first := _item(v, "Weiterspielen", func(): _resume())
	_item(v, "Speichern", func(): world.surv.save_hand(); _resume())
	_item(v, "Optionen", func(): show_options("pause"))
	_item(v, "Erfolge", func(): show_achievements())
	_item(v, "Leistungstest", func(): _resume(); world.bench())
	_item(v, "Meldungen", func(): show_log())
	_item(v, "Zum Titel" if world.testwelt else "Speichern & zum Titel", save_title)
	_item(v, "Beenden" if world.testwelt else "Speichern & Beenden", func(): world.surv.save_game(); world.get_tree().quit())
	var place := func():
		var vs: Vector2 = root.get_viewport_rect().size
		v.position = Vector2(96, maxf(30.0, (vs.y - v.size.y) * 0.46)); side.size = Vector2(640, vs.y)
	v.resized.connect(place); root.resized.connect(place); place.call()   # auch beim Drehen des Handys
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
			var pd = world.pad
			var p: bool = pd != null and pd.ps()
			var lists := [["Tasten", [["W A S D", "Laufen"], ["Shift", "Rennen"], ["Leertaste", "Springen"], ["E / Linksklick", "Benutzen, Schlagen"], ["Rechtsklick", "Blocken"], ["1 – 9", "Werkzeug wählen"], ["Tab", "Menü"], ["M", "Karte"], ["H", "Pferd rufen"], ["Esc", "Pause"]]],
				["Controller", [["L-Stick", "Laufen"], ["R-Stick", "Umsehen"], ["L3", "Rennen"], ["✕" if p else "A", "Springen"], ["□" if p else "X", "Benutzen (halten: abreißen)"], ["R2" if p else "RT", "Schlagen, Bauteil setzen"], ["L2" if p else "LT", "Blocken"], ["L1 / R1" if p else "LB / RB", "Werkzeug wählen"], ["△" if p else "Y", "Menü"], ["↓", "Karte"], ["↑", "Pferd rufen"], ["← →", "Drehen, Kamera-Abstand"], ["R3", "Ansicht wechseln"], ["Options" if p else "Menü-Taste", "Pause"]]],
				["Controller in Menüs", [["L-Stick", "Zeiger bewegen"], ["Steuerkreuz", "Zum nächsten Feld springen"], ["✕" if p else "A", "Auswählen"], ["□" if p else "X", "Infos"], ["○" if p else "B", "Zurück"], ["L1 / R1" if p else "LB / RB", "Reiter wechseln"], ["R-Stick", "Liste rollen, Regler/Zähler ändern"]]]]
			# Nur was zum Gerät passt (alles zusammen passt nicht auf den Bildschirm): Controller verbunden → Controller-Belegung
			lists = lists.slice(1) if not Input.get_connected_joypads().is_empty() else lists.slice(0, 1)
			for li in lists:
				c.add_child(_sub(li[0]))
				var keys := GridContainer.new(); keys.columns = 2; keys.add_theme_constant_override("h_separation", 24); keys.add_theme_constant_override("v_separation", 6); c.add_child(keys)
				for kk in li[1]:
					var kh := HBoxContainer.new(); kh.add_theme_constant_override("separation", 10); keys.add_child(kh)
					var cap := PanelContainer.new(); cap.add_theme_stylebox_override("panel", UT.sb("keycap", 10, Vector4(10, 3, 10, 6))); cap.custom_minimum_size.x = 120
					var kl = ui.lbl(kk[0], 14); kl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED if kk[0] in ["W A S D", "M", "H", "Tab", "1 – 9", "L3", "R3", "R2", "L2", "RT", "LT", "↓", "↑", "← →", "✕", "□", "○", "△", "A", "B", "X", "Y", "Options", "L1 / R1", "LB / RB"] else Node.AUTO_TRANSLATE_MODE_INHERIT
					kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; kl.add_theme_font_override("font", UT.font_bold()); kl.add_theme_color_override("font_color", UT.INK)
					cap.add_child(kl); kh.add_child(cap)
					var dl = ui.lbl(kk[1], 15, UT.TEXT_DIM); dl.size_flags_vertical = Control.SIZE_SHRINK_CENTER; kh.add_child(dl)
		3:
			_check(c, "Kamerawackeln und Treffer-Stopp", bool(world.opt("shake")), func(on): world.set_opt("shake", on))
			_check(c, "Schadenszahlen anzeigen", bool(world.opt("dmgnum")), func(on): world.set_opt("dmgnum", on))
			_check(c, "Wegweiser zum aktuellen Ziel", bool(world.opt("guide")), func(on): world.set_opt("guide", on))
			_check(c, "Steuerungshinweise am Anfang", bool(world.opt("hints")), func(on): world.set_opt("hints", on))
			_check(c, "Leistungsanzeige (FPS, Zeichenaufrufe)", bool(world.opt("perf")), func(on): world.set_opt("perf", on); world.perf_on = on)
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
			["Grafik", ["3D-Modelle und Animationen: Quaternius (CC0)", "Hirsch, Reh und Huhn: OpenGameArt.org (CC0)", "Dachtexturen (Stroh, Schindeln, alte Ziegel): Poly Haven (CC0)", "Symbole: game-icons.net – Lorc, Delapouite, Skoll, sbed u. a. (CC BY 3.0)", "Rahmen, Knöpfe und Logo: eigens für Kingdawn erstellt"]],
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
				if not S.write_save(txt, k): world.toast("Speichern fehlgeschlagen – ist der Speicher voll?"); return
				world.toast(tr("Importiert auf Platz %d.") % k); show_slots())
	_btn(v, "Zurück", func(): show_slots())
