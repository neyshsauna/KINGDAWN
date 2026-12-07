extends CanvasLayer
## Ladebildschirm wie ein kleiner Film: kurze Filmclips aus dem Spiel (echte Kamerafahrten, .ogv) mit Musik,
## blenden weich über; fehlt ein Clip, läuft das Standbild mit Ken-Burns-Fahrt,
## Kinobalken, Text je Szene, unten die Sonnenaufgangs-Linie als echter Fortschritt.
## Neue Welt beginnt mit „Der Anfang“ (Blick übers Tal), ein Spielstand mit einer zufälligen Szene.
## Der Tipp steht in einem eigenen, gut lesbaren Kasten unten links.
## Während die Welt in großen Schritten gebaut wird, steht das Bild kurz – main.gd ruft step() zwischen den Schritten.

const D := "res://assets/ui/loading/"
const SCENES := [
	["anfang", "DER ANFANG", "Du erwachst – mit nichts.", "Zweige von Büschen, Steine vom Boden – daraus baust du deine erste Axt."],
	["kampf", "KAMPF & EROBERUNG", "Führe dein Heer vor die feindliche Burg.", "Mit einem Schild blockst du Treffer – Rechtsklick, L2 oder LT halten."],
	["dorf", "SIEDLUNG", "Aus einem Lager wird ein Dorf.", "Gib deinen Siedlern Berufe – dann wächst dein Dorf von allein."],
	["jagd", "JAGD & ÜBERLEBEN", "Hunger, Durst und die Wildnis.", "Pirsch dich an – mit dem Bogen triffst du bis 24 m weit."],
	["heer", "BELAGERUNG", "Ritter, Reiter, Katapulte.", "Schließe Bündnisse mit Dörfern – Verbündete kämpfen an deiner Seite."],
	["nacht", "DIE NACHT", "Wenn es dunkel wird, zählt jede Fackel.", "Eine Fackel in der Hand leuchtet dir nachts den Weg."],
	["blutmond", "EREIGNISSE", "Wenn der Blutmond aufgeht …", "Wird es rot am Himmel, kommt der Blutmond: Untote und Wölfe ziehen gegen deine Siedlung."]]
const SLIDE := 6.5      # Sekunden je Szene
const FADE := 1.4

var _img: Array[Control] = []   # zwei Ebenen zum Überblenden (je Bild + Filmclip)
var _mus: AudioStreamPlayer
var _front := 0
var _i := 0
var _t := 0.0
var _kick: Label; var _ttl: Label; var _tip: Label; var _cap: Control; var _tipbox: Control
var _bar: ColorRect; var _barbg: ColorRect; var _stat: Label; var _num: Label
var _p := 0.0
var _root: Control

func setup(new_world: bool) -> void:
	layer = 120; process_mode = Node.PROCESS_MODE_ALWAYS
	var UT = load("res://scripts/ui_theme.gd")
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var u: float = clampf(vs.y / 720.0, 0.75, 2.0)   # Schriftgröße folgt der Bildschirmhöhe
	_root = Control.new(); _root.set_anchors_preset(Control.PRESET_FULL_RECT); _root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_root)
	var bg := ColorRect.new(); bg.color = Color(0.03, 0.025, 0.04); bg.set_anchors_preset(Control.PRESET_FULL_RECT); _root.add_child(bg)
	for k in 2:   # Ebene: Standbild (Ersatz) und darüber der Filmclip, beide füllen den Schirm (16:9 beschnitten)
		var sl := Control.new(); sl.set_anchors_preset(Control.PRESET_FULL_RECT); sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sl.modulate.a = 0.0; _root.add_child(sl); _img.append(sl)
		var tr_ := TextureRect.new(); tr_.name = "Bild"; tr_.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; sl.add_child(tr_)
		var vp := VideoStreamPlayer.new(); vp.name = "Film"; vp.expand = true; vp.loop = false; vp.volume_db = -80.0   # Clip 4,5 s, danach steht das letzte Bild bis zur Überblendung
		var cw := maxf(vs.x, vs.y * 16.0 / 9.0); vp.size = Vector2(cw, cw * 9.0 / 16.0); vp.position = (vs - vp.size) * 0.5
		vp.mouse_filter = Control.MOUSE_FILTER_IGNORE; sl.add_child(vp)
	# Musik: leise einblenden (Lautstärke aus den Einstellungen)
	var cf := ConfigFile.new(); var mv := 0.6
	if cf.load("user://settings.cfg") == OK: mv = float(cf.get_value("audio", "music", 0.6))
	if mv > 0.01:
		_mus = AudioStreamPlayer.new(); _mus.stream = load("res://assets/sound/music_forest.ogg"); _mus.volume_db = -40.0; add_child(_mus); _mus.play()
		create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(_mus, "volume_db", linear_to_db(mv) - 6.0, 2.5)
	# Abdunklung: Ränder (Vignette) und links hinter dem Text
	_root.add_child(_grad(Gradient.new(), true))
	_root.add_child(_grad(Gradient.new(), false))
	var bars := []
	for top in [true, false]:
		var b := ColorRect.new(); b.color = Color.BLACK; _root.add_child(b); bars.append(b)
		b.anchor_right = 1.0
		if top: b.anchor_bottom = 0.07
		else: b.anchor_top = 0.89; b.anchor_bottom = 1.0
	# Logo oben links
	var lg := HBoxContainer.new(); lg.position = Vector2(vs.x * 0.042, vs.y * 0.10); lg.add_theme_constant_override("separation", int(10 * u)); _root.add_child(lg)
	var kr := TextureRect.new(); kr.texture = load(D + "krone.png"); kr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	kr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT; kr.custom_minimum_size = Vector2(46, 27) * u; lg.add_child(kr)
	var nm: Label = UT.title_label("KINGDAWN", int(22 * u), UT.GOLD); lg.add_child(nm)
	# Text je Szene
	_cap = VBoxContainer.new(); _cap.position = Vector2(vs.x * 0.042, vs.y * 0.30); _cap.custom_minimum_size.x = minf(vs.x * 0.42, 560 * u)
	_cap.add_theme_constant_override("separation", int(12 * u)); _root.add_child(_cap)
	_kick = _lbl(int(14 * u), UT.GOLD, UT.font_bold()); _cap.add_child(_kick)
	_ttl = _lbl(int(36 * u), Color(1.0, 0.96, 0.88), UT.font_title()); _ttl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _cap.add_child(_ttl)
	for l in [_kick, _ttl]: l.custom_minimum_size.x = _cap.custom_minimum_size.x
	# Tipp-Kasten: dunkel, goldene Kante links, Symbol, eigene Überschrift – liest sich auf jedem Bild
	var tb := PanelContainer.new(); _tipbox = tb
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.055, 0.04, 0.03, 0.86); sb.border_color = Color(0.85, 0.66, 0.29, 0.4); sb.set_border_width_all(1)
	sb.border_width_left = int(4 * u); sb.set_corner_radius_all(int(6 * u)); sb.shadow_color = Color(0, 0, 0, 0.45); sb.shadow_size = int(10 * u)
	sb.content_margin_left = 16 * u; sb.content_margin_right = 18 * u; sb.content_margin_top = 12 * u; sb.content_margin_bottom = 13 * u
	tb.add_theme_stylebox_override("panel", sb); _root.add_child(tb)
	var th := HBoxContainer.new(); th.add_theme_constant_override("separation", int(14 * u)); tb.add_child(th)
	var ic := TextureRect.new(); ic.texture = UT.icon("_quiz"); ic.custom_minimum_size = Vector2(30, 30) * u; ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; ic.modulate = UT.GOLD; th.add_child(ic)
	var tv := VBoxContainer.new(); tv.add_theme_constant_override("separation", int(3 * u)); th.add_child(tv)
	var tt: Label = UT.title_label(tr("TIPP"), int(13 * u), UT.GOLD); tv.add_child(tt)
	_tip = Label.new(); _tip.add_theme_font_override("font", UT.font_body()); _tip.add_theme_font_size_override("font_size", int(19 * u))
	_tip.add_theme_color_override("font_color", Color(0.99, 0.95, 0.87)); _tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.custom_minimum_size.x = minf(vs.x * 0.40, 520 * u); tv.add_child(_tip)
	tb.resized.connect(func(): tb.position = Vector2(vs.x * 0.042, vs.y * 0.875 - tb.size.y))
	# Sonnenaufgangs-Linie (echter Fortschritt)
	_barbg = ColorRect.new(); _barbg.color = Color(1.0, 0.9, 0.7, 0.16); _root.add_child(_barbg)
	_barbg.position = Vector2(vs.x * 0.042, vs.y * 0.905); _barbg.size = Vector2(vs.x * 0.916, maxf(2.0, 2.0 * u))
	_bar = ColorRect.new(); _bar.color = Color(1.0, 0.88, 0.6); _barbg.add_child(_bar); _bar.size = Vector2(0, _barbg.size.y)
	_stat = _lbl(int(13 * u), UT.GOLD, UT.font_bold()); _stat.position = Vector2(vs.x * 0.042, vs.y * 0.925); _root.add_child(_stat)
	_num = _lbl(int(13 * u), Color(0.6, 0.56, 0.5), UT.font_body()); _root.add_child(_num)
	_num.position = Vector2(vs.x * 0.958 - 220 * u, vs.y * 0.925); _num.custom_minimum_size.x = 220 * u; _num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_i = 0 if new_world else randi() % SCENES.size()
	_show(true)
	set_progress(0.0)

func _lbl(sz: int, col: Color, f: Font) -> Label:
	var l := Label.new(); l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col)
	l.add_theme_font_override("font", f); l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 0); l.add_theme_constant_override("shadow_offset_y", 2); l.add_theme_constant_override("shadow_outline_size", 6)
	return l

## radial = Vignette an den Rändern, sonst Abdunklung links hinter dem Text
func _grad(g: Gradient, radial: bool) -> TextureRect:
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.width = 256; gt.height = 256
	if radial:
		gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.45); gt.fill_to = Vector2(1.15, 1.1)
		g.set_color(0, Color(0, 0, 0, 0)); g.set_color(1, Color(0, 0, 0, 0.6)); g.set_offset(0, 0.55)
	else:
		gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0.62, 0)
		g.set_color(0, Color(0.02, 0.02, 0.035, 0.85)); g.set_color(1, Color(0.02, 0.02, 0.035, 0.0))
	var t := TextureRect.new(); t.texture = gt; t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_SCALE; t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func _show(first: bool) -> void:
	var s: Array = SCENES[_i]
	var back := _img[1 - _front] if not first else _img[_front]
	(back.get_node("Bild") as TextureRect).texture = load(D + s[0] + ".jpg")
	var vp: VideoStreamPlayer = back.get_node("Film")
	var clip: String = D + s[0] + ".ogv"
	vp.visible = ResourceLoader.exists(clip)
	if vp.visible: vp.stream = load(clip); vp.play()
	# Kamerafahrt: abwechselnd hinein- und herauszoomen, leicht seitlich
	var vs: Vector2 = get_viewport().get_visible_rect().size
	back.pivot_offset = vs * 0.5
	var zin := _i % 2 == 0
	var z := 0.03 if vp.visible else 0.11   # Clip bewegt sich selbst: kaum zoomen, damit er scharf bleibt
	back.scale = Vector2.ONE * (1.0 if zin else 1.0 + z); back.position = Vector2.ZERO
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
	tw.tween_property(back, "scale", Vector2.ONE * (1.0 + z if zin else 1.0), SLIDE + FADE)
	if not vp.visible: tw.tween_property(back, "position", Vector2(vs.x * (-0.02 if _i % 3 == 0 else 0.02), vs.y * -0.012), SLIDE + FADE)
	tw.tween_property(back, "modulate:a", 1.0, 0.6 if first else FADE)
	if not first:
		tw.tween_property(_img[_front], "modulate:a", 0.0, FADE)
		_front = 1 - _front
	_kick.text = tr(s[1]); _ttl.text = tr(s[2]); _tip.text = tr(s[3])
	_num.text = tr("Szene %d von %d") % [_i + 1, SCENES.size()]
	_cap.modulate.a = 0.0; _tipbox.modulate.a = 0.0
	var tc := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tc.tween_interval(0.3); tc.tween_property(_cap, "modulate:a", 1.0, 0.9); tc.tween_property(_tipbox, "modulate:a", 1.0, 0.7)

func _process(dt: float) -> void:
	_t += dt
	if _t >= SLIDE:
		_t = 0.0; _i = (_i + 1) % SCENES.size(); _show(false)

func set_progress(p: float) -> void:
	_p = clampf(p, 0.0, 1.0)
	_bar.size.x = _barbg.size.x * _p
	_stat.text = tr("Ein neuer Tag beginnt") if _p >= 1.0 else tr("Die Sonne geht auf … %d %%") % int(_p * 100.0)

## zwischen zwei Bauschritten: Fortschritt setzen und einmal zeichnen lassen
func step(p: float) -> void:
	set_progress(p)
	await get_tree().process_frame

func finish() -> void:
	set_progress(1.0)
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(0.5); tw.tween_property(_root, "modulate:a", 0.0, 0.8)
	if _mus: tw.parallel().tween_property(_mus, "volume_db", -40.0, 1.2)
	tw.tween_callback(queue_free)
