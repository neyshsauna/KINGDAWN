extends Node
## Ziele: führt vom Gestrandeten bis zum König (angelehnt an Lernwelt/Tutorial und Akte der Browser-Version).
## Das aktuelle Ziel steht oben links; erreichte Ziele geben Münzen.

var world
var idx := 0
var lbl: Label

func _goals() -> Array:
	var w = world
	var s = w.surv
	return [
		["Öffne die zwei Truhen in der Starthütte", func(): return s.owns("axe") and s.owns("ham"), 5],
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
	var cl := CanvasLayer.new(); cl.layer = 2; add_child(cl)
	lbl = Label.new(); lbl.position = Vector2(16, 170)
	lbl.add_theme_font_size_override("font_size", 17); lbl.add_theme_color_override("font_color", Color(1, 0.88, 0.55))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK); lbl.add_theme_constant_override("outline_size", 6)
	cl.add_child(lbl)
	_show()

var _t := 0.0
func _process(dt: float) -> void:
	_t += dt
	if _t < 1.0: return
	_t = 0.0
	lbl.get_parent().visible = world.ui.visible
	while idx < G.size() and G[idx][1].call():
		var rew: int = G[idx][2]
		world.surv.add("coin", rew)
		world.toast("Ziel erreicht: %s  (+%d Münzen)" % [G[idx][0], rew])
		idx += 1
	_show()

func _show() -> void:
	lbl.text = ("Ziel: " + G[idx][0]) if idx < G.size() else "Alle Ziele erreicht – du bist König!"
