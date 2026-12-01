extends Node
## Ziele: führt vom Gestrandeten bis zum König (angelehnt an Lernwelt/Tutorial und Akte der Browser-Version).
## Das aktuelle Ziel steht oben links; erreichte Ziele geben Münzen.

var world
var idx := 0
var lbl: Label
var card: PanelContainer
var qbox: VBoxContainer

func _head(UT, ic: String, t: String) -> HBoxContainer:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6)
	var i := TextureRect.new(); i.texture = UT.icon(ic); i.custom_minimum_size = Vector2(20, 20); i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; h.add_child(i)
	var l: Label = UT.title_label(t.to_upper(), 13, UT.GOLD); h.add_child(l)
	return h

## Die Geschichte hängt ihre Zeile in dieselbe Karte
func add_story(l: Label) -> void:
	var UT = load("res://scripts/ui_theme.gd")
	var sp := Control.new(); sp.custom_minimum_size.y = 6; qbox.add_child(sp)
	var h := _head(UT, "_story", "Geschichte"); qbox.add_child(h)
	l.get_parent().remove_child(l); qbox.add_child(l)
	l.position = Vector2.ZERO
	l.remove_theme_constant_override("outline_size")
	l.add_theme_font_size_override("font_size", 16); l.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 320
	l.set_meta("head", h)

func _goals() -> Array:
	var w = world
	var s = w.surv
	return [
		["Öffne die zwei Truhen in der Starthütte" if world.hut else "Öffne die zwei Kisten an deinem Karren", func(): return s.owns("axe") and s.owns("ham"), 5],
		["Fälle Bäume: sammle 10 Holz", func(): return s.count("wood") >= 10, 5],
		["Sammle 5 Steine (Kiesel oder Felsen)", func(): return s.count("stone") >= 5, 5],
		["Baue ein Lagerfeuer (Hammer → Tab → Bauen)", func(): return w.build.find_any(2), 10],
		["Erlege ein Tier und brate das Fleisch am Feuer", func(): return s.count("cmeat") > 0 or w.creatures.kills.size() > 0 and s.count("meat") == 0 and s.count("cmeat") > 0, 10],
		["Baue eine Werkbank", func(): return w.build.find_any(5), 10],
		["Baue ein Bett – dort wachst du nach dem Tod auf", func(): return w.build.find_any(18), 10],
		["Finde einen Wanderer (Karte: M) und wirb ihn an", func(): return w.settlers.settlers().size() >= 1, 15],
		["Gib deinem Siedler einen Beruf (Tab → Siedlung)", func(): return w.settlers.settlers().any(func(x): return x.job > 0), 10],
		["Baue ein Lagerhaus für die Siedlung", func(): return w.build.find_any(19), 15],
		["Erforsche zwei Dinge (Tab → Forschung)", func(): return w.research.done.size() >= 2, 15],
		["Lege ein Feld an und säe Weizen", func(): return w.build.placed.any(func(p): return int(p["id"]) == 3 and p["store"].get("c", "") != ""), 10],
		["Mach deine Siedlung zum Weiler", func(): return w.settlers.stage >= 1, 20],
		["Hebe ein Banditenlager aus", func(): return w.creatures.camps.any(func(c): return c["cleared"]), 30],
		["Baue einen Thron und werde Häuptling", func(): return w.realm.rank >= 1, 25],
		["Mach deine Siedlung zum Dorf", func(): return w.settlers.stage >= 2, 30],
		["Werde Freiherr", func(): return w.realm.rank >= 2, 40],
		["Erobere eine Festung", func(): return w.realm.own_f() >= 1, 60],
		["Werde Graf", func(): return w.realm.rank >= 3, 60],
		["Erreiche das Zeitalter der Renaissance", func(): return w.research.era_unlocked() >= 4, 80],
		["Werde Herzog", func(): return w.realm.rank >= 4, 100],
		["Werde König!", func(): return w.realm.rank >= 5, 200],
	]

var G: Array = []
func setup(w) -> void:
	world = w
	G = _goals()
	var UT = load("res://scripts/ui_theme.gd")
	var cl := CanvasLayer.new(); cl.layer = 2; add_child(cl)
	# Auftrags-Karte links: Ziel + Geschichte
	card = PanelContainer.new(); card.position = Vector2(16, 244)
	var st := StyleBoxFlat.new(); st.bg_color = Color(0.05, 0.035, 0.025, 0.62); st.set_corner_radius_all(10)
	st.border_color = Color(0.79, 0.64, 0.38, 0.45); st.border_width_left = 3
	st.content_margin_left = 14; st.content_margin_right = 14; st.content_margin_top = 8; st.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", st); cl.add_child(card)
	qbox = VBoxContainer.new(); qbox.add_theme_constant_override("separation", 2); card.add_child(qbox)
	qbox.add_child(_head(UT, "_goal", "Ziel"))
	lbl = Label.new(); lbl.add_theme_font_size_override("font_size", 17); lbl.add_theme_color_override("font_color", Color(0.97, 0.94, 0.86))
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; lbl.custom_minimum_size.x = 320
	qbox.add_child(lbl)
	_show()
	if world.story and world.story.lbl: add_story(world.story.lbl)

var _t := 0.0
func _process(dt: float) -> void:
	if card:
		card.visible = not world.ui.open and not (world.map and world.map.visible)
		var ins: Vector4 = world.safe_ins(); card.position = Vector2(16 + ins.x, 244 + ins.y)
	_t += dt
	if _t < 1.0: return
	_t = 0.0
	card.get_parent().visible = world.ui.visible and not world.ui.open
	if world.story and world.story.lbl and world.story.lbl.has_meta("head"):
		var empty: bool = world.story.lbl.text == ""
		world.story.lbl.visible = not empty; world.story.lbl.get_meta("head").visible = not empty
	while idx < G.size() and G[idx][1].call():
		var rew: int = G[idx][2]
		world.surv.add("coin", rew)
		world.toast("Ziel erreicht: %s  (+%d Münzen)" % [G[idx][0], rew])
		idx += 1
	_show()

func _show() -> void:
	lbl.text = G[idx][0] if idx < G.size() else "Alle Ziele erreicht – du bist König!"
