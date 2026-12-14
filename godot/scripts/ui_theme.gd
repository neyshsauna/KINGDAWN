extends RefCounted
## Einheitliches Aussehen der ganzen Oberfläche (ein Theme für alles):
## Königsblau & Silber: dunkelblaue Flächen, Silber als Akzent (Name GOLD bleibt für Kompatibilität), Cinzel für Überschriften, Alegreya Sans für Text,
## 9-Slice-Texturen für Rahmen, Knöpfe, Reiter, Plätze und Leisten (assets/ui, selbst erzeugt).

const U := "res://assets/ui/"
const GOLD := Color(0.79, 0.83, 0.88)   # Akzent Silber #c9d3e0
const GOLD_DIM := Color(0.58, 0.64, 0.72)
const ROYAL := Color(0.18, 0.37, 0.62)   # Königsblau für aktive Flächen
const TEXT := Color(0.95, 0.97, 1.0)
const TEXT_DIM := Color(0.66, 0.72, 0.80)
const INK := Color(0.96, 0.97, 1.0)   # Schrift auf königsblauen Flächen
const RED := Color(0.94, 0.45, 0.38)
const GREEN := Color(0.6, 0.85, 0.5)

static var _cache := {}

static func tex(n: String) -> Texture2D:
	var k := "t" + n
	if not _cache.has(k): _cache[k] = load(U + n + ".png")
	return _cache[k]

static func icon(k: String) -> Texture2D:
	var p := U + "icons/" + k + ".png"
	var ck := "i" + k
	if not _cache.has(ck): _cache[ck] = load(p) if ResourceLoader.exists(p) else null
	return _cache[ck]

static func sb(n: String, m: int, pad := Vector4(12, 8, 12, 8)) -> StyleBoxTexture:
	var k := "s%s%d%s" % [n, m, pad]
	if _cache.has(k): return _cache[k]
	var s := StyleBoxTexture.new(); s.texture = tex(n)
	s.texture_margin_left = m; s.texture_margin_right = m; s.texture_margin_top = m; s.texture_margin_bottom = m
	s.content_margin_left = pad.x; s.content_margin_top = pad.y; s.content_margin_right = pad.z; s.content_margin_bottom = pad.w
	_cache[k] = s
	return s

static func font_title() -> Font:
	if not _cache.has("ft"):
		var fv := FontVariation.new(); fv.base_font = load(U + "fonts/Cinzel.ttf"); fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
		fv.fallbacks = [font_body()]; fv.variation_embolden = 0.45
		_cache["ft"] = fv
	return _cache["ft"]

## Controller-Symbole ✕○△□ und Pfeile (DejaVu Sans, Teilmenge) – auch im Browser, wo es keine Systemschriften gibt
static func _sym(f: Font) -> Font:
	f.fallbacks = [load(U + "fonts/PadSymbols.ttf")]
	return f

static func font_body() -> Font:
	if not _cache.has("fb"): _cache["fb"] = _sym(load(U + "fonts/AlegreyaSans-Medium.ttf"))
	return _cache["fb"]

static func font_bold() -> Font:
	if not _cache.has("fbb"): _cache["fbb"] = _sym(load(U + "fonts/AlegreyaSans-Bold.ttf"))
	return _cache["fbb"]

static func panel() -> StyleBoxTexture: return sb("panel", 28, Vector4(26, 22, 26, 22))
static func card(hover := false) -> StyleBoxTexture: return sb("card_hover" if hover else "card", 12, Vector4(14, 10, 14, 10))
static func slot(state := "") -> StyleBoxTexture: return sb("slot" + ("_" + state if state != "" else ""), 16, Vector4(6, 6, 6, 6))

static func build() -> Theme:
	if _cache.has("theme"): return _cache["theme"]
	var t := Theme.new()
	t.default_font = font_body()
	t.default_font_size = 19
	# Text
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.0))
	# Knöpfe
	var bp := Vector4(18, 8, 18, 12)
	t.set_stylebox("normal", "Button", sb("btn", 16, bp))
	t.set_stylebox("hover", "Button", sb("btn_hover", 16, bp))
	t.set_stylebox("pressed", "Button", sb("btn_pressed", 16, bp))
	t.set_stylebox("hover_pressed", "Button", sb("btn_pressed", 16, bp))
	t.set_stylebox("disabled", "Button", sb("btn_disabled", 16, bp))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_font("font", "Button", font_bold())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color(1, 1, 1))
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_hover_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.55, 0.62))
	t.set_color("font_focus_color", "Button", Color(1, 1, 1))
	t.set_constant("h_separation", "Button", 10)
	# Hauptknopf (Variation)
	t.set_type_variation("PrimaryButton", "Button")
	t.set_stylebox("normal", "PrimaryButton", sb("btn_primary", 16, bp))
	t.set_stylebox("hover", "PrimaryButton", sb("btn_primary_hover", 16, bp))
	t.set_color("font_color", "PrimaryButton", INK)
	t.set_color("font_hover_color", "PrimaryButton", INK)
	t.set_color("font_pressed_color", "PrimaryButton", INK); t.set_color("font_hover_pressed_color", "PrimaryButton", INK)
	# Reiter (Variation)
	t.set_type_variation("TabButton", "Button")
	var tp := Vector4(16, 8, 16, 10)
	t.set_stylebox("normal", "TabButton", sb("tab", 12, tp))
	t.set_stylebox("hover", "TabButton", sb("tab_hover", 12, tp))
	t.set_stylebox("pressed", "TabButton", sb("tab_active", 12, tp))
	t.set_stylebox("hover_pressed", "TabButton", sb("tab_active", 12, tp))
	t.set_color("font_color", "TabButton", TEXT_DIM)
	t.set_color("font_pressed_color", "TabButton", INK)
	t.set_color("font_hover_pressed_color", "TabButton", INK)
	t.set_font("font", "TabButton", font_title())
	t.set_color("font_hover_color", "TabButton", TEXT)
	# Rahmen
	t.set_stylebox("panel", "PanelContainer", panel())
	t.set_stylebox("panel", "Panel", panel())
	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", card())
	# Leisten
	t.set_stylebox("background", "ProgressBar", sb("bar_bg", 7, Vector4(2, 2, 2, 2)))
	var fill := sb("bar_gold", 6, Vector4(0, 0, 0, 0)); t.set_stylebox("fill", "ProgressBar", fill)
	t.set_font_size("font_size", "ProgressBar", 13)
	# Regler
	t.set_stylebox("slider", "HSlider", sb("track", 5, Vector4(0, 4, 0, 4)))
	var ga := sb("bar_gold", 6, Vector4(0, 4, 0, 4)); t.set_stylebox("grabber_area", "HSlider", ga); t.set_stylebox("grabber_area_highlight", "HSlider", ga)
	t.set_icon("grabber", "HSlider", tex("knob")); t.set_icon("grabber_highlight", "HSlider", tex("knob"))
	# Häkchen
	for c in ["CheckBox", "CheckButton"]:
		t.set_icon("checked", c, tex("check_on")); t.set_icon("unchecked", c, tex("check_off"))
		for s in ["normal", "hover", "pressed", "hover_pressed", "focus"]: t.set_stylebox(s, c, StyleBoxEmpty.new())
		t.set_color("font_color", c, TEXT); t.set_color("font_hover_color", c, Color(1, 1, 1)); t.set_color("font_pressed_color", c, TEXT)
	# Bildlauf: schmal, golden
	for o in ["VScrollBar", "HScrollBar"]:
		var sc := StyleBoxFlat.new(); sc.bg_color = Color(0, 0, 0, 0.25); sc.set_corner_radius_all(4); sc.content_margin_left = 4; sc.content_margin_right = 4
		var gr := StyleBoxFlat.new(); gr.bg_color = Color(1, 1, 1, 0.28); gr.set_corner_radius_all(4)
		var grh := gr.duplicate(); grh.bg_color = GOLD
		t.set_stylebox("scroll", o, sc); t.set_stylebox("grabber", o, gr); t.set_stylebox("grabber_highlight", o, grh); t.set_stylebox("grabber_pressed", o, grh)
	# Eingabe
	var le := StyleBoxFlat.new(); le.bg_color = Color(0.06, 0.08, 0.12, 0.85); le.border_color = Color(1, 1, 1, 0.18); le.set_border_width_all(1); le.set_corner_radius_all(6)
	le.content_margin_left = 12; le.content_margin_right = 12; le.content_margin_top = 6; le.content_margin_bottom = 6
	var lef := le.duplicate(); lef.border_color = GOLD
	t.set_stylebox("normal", "LineEdit", le); t.set_stylebox("focus", "LineEdit", lef)
	t.set_color("font_color", "LineEdit", TEXT); t.set_color("caret_color", "LineEdit", GOLD)
	# Tooltip
	var tt := StyleBoxFlat.new(); tt.bg_color = Color(0.07, 0.09, 0.14, 0.96); tt.border_color = Color(1, 1, 1, 0.16); tt.set_border_width_all(1); tt.set_corner_radius_all(6)
	tt.content_margin_left = 12; tt.content_margin_right = 12; tt.content_margin_top = 8; tt.content_margin_bottom = 8
	t.set_stylebox("panel", "TooltipPanel", tt)
	t.set_color("font_color", "TooltipLabel", TEXT); t.set_font_size("font_size", "TooltipLabel", 17)
	# Auswahllisten (Beruf usw.)
	var pm := StyleBoxFlat.new(); pm.bg_color = Color(0.07, 0.09, 0.14, 0.98); pm.border_color = Color(1, 1, 1, 0.16); pm.set_border_width_all(1); pm.set_corner_radius_all(8)
	pm.content_margin_left = 6; pm.content_margin_right = 6; pm.content_margin_top = 6; pm.content_margin_bottom = 6
	pm.shadow_color = Color(0, 0, 0, 0.5); pm.shadow_size = 10
	t.set_stylebox("panel", "PopupMenu", pm)
	var ph := StyleBoxFlat.new(); ph.bg_color = Color(0.18, 0.37, 0.62, 0.6); ph.set_corner_radius_all(5)
	t.set_stylebox("hover", "PopupMenu", ph)
	t.set_color("font_color", "PopupMenu", TEXT); t.set_color("font_hover_color", "PopupMenu", Color(1, 1, 1))
	t.set_font_size("font_size", "PopupMenu", 18); t.set_constant("v_separation", "PopupMenu", 10); t.set_constant("icon_max_width", "PopupMenu", 22)
	t.set_icon("radio_checked", "PopupMenu", tex("check_on")); t.set_icon("radio_unchecked", "PopupMenu", StyleBoxEmpty.new() if false else tex("check_off"))
	for s in ["normal", "hover", "pressed", "disabled"]:
		t.set_stylebox(s, "OptionButton", t.get_stylebox(s, "Button"))
	t.set_font("font", "OptionButton", font_bold())
	t.set_color("font_color", "OptionButton", TEXT)
	# Trenner
	var sep := StyleBoxTexture.new(); sep.texture = tex("divider"); sep.content_margin_top = 6; sep.content_margin_bottom = 6
	t.set_stylebox("separator", "HSeparator", sep); t.set_constant("separation", "HSeparator", 14)
	_cache["theme"] = t
	return t

## Leisten-Füllung je Farbe (hp, hun, thr, sta, boss, gold)
static func bar_fill(k: String) -> StyleBoxTexture: return sb("bar_" + k, 6, Vector4(0, 0, 0, 0))

## Überschrift im Spielstil
static func title_label(t: String, size := 28, col := GOLD) -> Label:
	var l := Label.new(); l.text = t
	l.add_theme_font_override("font", font_title()); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col)
	return l

## Bild-Knopf mit Symbol links
static func icon_button(t: String, ic: String, primary := false) -> Button:
	var b := Button.new(); b.text = t
	if ic != "": b.icon = icon(ic); b.expand_icon = false; b.add_theme_constant_override("icon_max_width", 26)
	if primary: b.theme_type_variation = "PrimaryButton"
	return b
