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

## Nächstes passendes Ziel in der Welt (für den Wegweiser); INF = keins
func _near(pts: Array) -> Vector3:
	var pp: Vector3 = world.player.global_position
	var best := Vector3.INF; var bd := 1e9
	for q: Vector3 in pts:
		var d: float = pp.distance_squared_to(q)
		if d < bd: bd = d; best = q
	return best

func _goals() -> Array:
	var w = world
	var s = w.surv
	var T := {
		0: func(): return w.HUT_POS + Vector3(0, 1.0, 0),
		1: func(): return _near(w.trees.filter(func(t): return t["alive"]).map(func(t): return (t["t"] as Transform3D).origin + Vector3(0, 2.0, 0))),
		2: func(): return _near(w.res.filter(func(r): return r["alive"] and r["kind"] in ["fels", "kiesel"]).map(func(r): return (r["t"] as Transform3D).origin + Vector3(0, 1.0, 0))),
		4: func(): return _near(w.creatures.list.filter(func(c): return is_instance_valid(c) and c.alive() and c.spec.get("ai", "") == "passive").map(func(c): return c.global_position + Vector3(0, 1.2, 0))),
		7: func(): return _near(w.realm.places.filter(func(p): return w.arbeit.moeglich(p)).map(func(p): return p["pos"] + Vector3(0, 3.0, 0))),
		8: func(): return _near(w.settlers.wanderers().map(func(c): return c.global_position + Vector3(0, 2.0, 0))),
		14: func(): return _near(w.creatures.camps.filter(func(c): return not c["cleared"]).map(func(c): return c["pos"] + Vector3(0, 2.5, 0))),
		18: func(): return _near(w.realm.places.filter(func(p): return p["t"] == "f" and not p["own"]).map(func(p): return p["pos"] + Vector3(0, 4.0, 0))),
	}
	var L := [
		["Öffne die zwei Truhen in der Starthütte" if world.hut else "Stell dir eine Axt und einen Hammer her (Äste und Steine vom Boden aufheben; Tab → Herstellen)", func(): return s.owns("axe") and s.owns("ham"), 5],
		["Fälle Bäume: sammle 10 Holz", func(): return s.count("wood") >= 10, 5],
		["Sammle 5 Steine (Kiesel oder Felsen)", func(): return s.count("stone") >= 5, 5],
		["Baue ein Lagerfeuer (Hammer → Tab → Bauen)", func(): return w.build.find_any(2), 10],
		["Erlege ein Tier und brate das Fleisch am Feuer", func(): return s.count("cmeat") > 0 or w.creatures.kills.size() > 0 and s.count("meat") == 0 and s.count("cmeat") > 0, 10],
		["Baue eine Werkbank", func(): return w.build.find_any(5), 10],
		["Baue ein Bett – dort wachst du nach dem Tod auf", func(): return w.build.find_any(18), 10],
		["Hilf in einem Dorf mit und verdiene Münzen (sprich mit den Bewohnern)", func(): return w.arbeit.fertig_n >= 1, 5],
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
	for i in L.size(): L[i].append(T.get(i, Callable()))
	return L

var G: Array = []
func setup(w) -> void:
	world = w
	G = _goals()
	var UT = load("res://scripts/ui_theme.gd")
	var cl := CanvasLayer.new(); cl.layer = 2; add_child(cl)
	# Auftrags-Karte links: Ziel + Geschichte
	card = PanelContainer.new(); card.position = Vector2(16, 62)
	var st := StyleBoxFlat.new(); st.bg_color = Color(0.07, 0.09, 0.14, 0.62); st.set_corner_radius_all(12)
	st.border_color = UT.GOLD; st.border_width_left = 3
	st.content_margin_left = 14; st.content_margin_right = 14; st.content_margin_top = 8; st.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", st); cl.add_child(card)
	card.gui_input.connect(func(e: InputEvent): if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed: _open_t = 8.0)
	qbox = VBoxContainer.new(); qbox.add_theme_constant_override("separation", 2); card.add_child(qbox)
	qbox.add_child(_head(UT, "_goal", "Ziel"))
	lbl = Label.new(); lbl.add_theme_font_size_override("font_size", 17); lbl.add_theme_color_override("font_color", UT.TEXT)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; lbl.custom_minimum_size.x = 470
	qbox.add_child(lbl)
	_show()
	if world.story and world.story.lbl: add_story(world.story.lbl)
	q_head = _head(UT, "_scroll", "Auftrag"); qbox.add_child(q_head)
	q_lbl = Label.new(); q_lbl.add_theme_font_size_override("font_size", 16); q_lbl.add_theme_color_override("font_color", Color(0.98, 0.9, 0.7))
	q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; q_lbl.custom_minimum_size.x = 320; qbox.add_child(q_lbl)
	# Wegweiser: goldene Raute über dem nächsten passenden Ziel (am Bildrand, wenn außer Sicht)
	mark = VBoxContainer.new(); mark.alignment = BoxContainer.ALIGNMENT_CENTER; mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sch := PanelContainer.new(); sch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; sch.mouse_filter = Control.MOUSE_FILTER_IGNORE; mark.add_child(sch)
	var sf := StyleBoxFlat.new(); sf.bg_color = Color(0.07, 0.09, 0.14, 0.85); sf.set_corner_radius_all(26); sf.set_border_width_all(2); sf.border_color = UT.GOLD; sf.set_content_margin_all(8)
	sch.add_theme_stylebox_override("panel", sf)   # dunkle Scheibe: auf Wald und bei Nacht war das nackte Zeichen kaum zu sehen
	var ic := TextureRect.new(); ic.texture = UT.icon("_goal"); ic.custom_minimum_size = Vector2(34, 34)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sch.add_child(ic)
	mark_lbl = Label.new(); mark_lbl.add_theme_font_size_override("font_size", 17); mark_lbl.add_theme_color_override("font_color", UT.GOLD)
	mark_lbl.add_theme_constant_override("outline_size", 5); mark_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8)); mark_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.add_child(mark_lbl); mark.size = Vector2(70, 78); mark.visible = false
	cl.add_child(mark)

var q_head: HBoxContainer   # laufender Auftrag (quests.gd)
var q_lbl: Label
var mark: VBoxContainer
var mark_lbl: Label
var _tgt := Vector3.INF
var _tgt_t := 0.0

func _update_mark(dt: float) -> void:
	_tgt_t -= dt
	if _tgt_t <= 0.0:
		_tgt_t = 0.5
		_tgt = Vector3.INF
		if world.laufbahn.an(): _tgt = world.laufbahn.weg.ziel()
		elif idx < G.size() and (G[idx][3] as Callable).is_valid() and bool(world.opt("guide")):
			_tgt = G[idx][3].call()
		if world.laufbahn.vs.ziel() != Vector3.INF: _tgt = world.laufbahn.vs.ziel()
		if world.arbeit.an(): _tgt = world.arbeit.ziel()
		var fz: Vector3 = world.laufbahn.feldzug.ziel()
		if fz != Vector3.INF: _tgt = fz   # Feldzug geht vor
	var cam: Camera3D = world.get_viewport().get_camera_3d()
	var show: bool = _tgt != Vector3.INF and cam != null and world.ui.visible and not world.ui.open and not (world.map and world.map.visible)
	var dist := 0.0
	if show:
		dist = world.player.global_position.distance_to(_tgt)
		show = dist > 3.0
	mark.visible = show
	if not show: return
	var vs: Vector2 = world.get_viewport().get_visible_rect().size
	var behind := cam.is_position_behind(_tgt)
	var sp := cam.unproject_position(_tgt)
	if behind: sp = vs - sp     # hinter der Kamera: an den gegenüberliegenden Rand spiegeln
	var m := 48.0
	var c := vs * 0.5
	if behind or sp.x < m or sp.y < m or sp.x > vs.x - m or sp.y > vs.y - m:
		var d := sp - c
		if d.length() < 1.0: d = Vector2(0, 1)
		var k := minf((c.x - m) / maxf(absf(d.x), 0.001), (c.y - m) / maxf(absf(d.y), 0.001))
		sp = c + d * k
	mark.position = sp - mark.size * 0.5
	mark_lbl.text = "%d m" % int(dist)

var _t := 0.0
func _process(dt: float) -> void:
	if mark: _update_mark(dt)
	if card:
		card.visible = not world.ui.open and not (world.map and world.map.visible)
		# Nutzer 18.12.: Karte mitten im Blick nervt → nach 8 s klein (eine Zeile) links unter der Karte; Antippen öffnet sie wieder
		_open_t -= dt
		var small := _open_t <= 0.0
		if small != _small: _set_small(small)
		var ins: Vector4 = world.safe_ins(); var vsz: Vector2 = card.get_viewport_rect().size
		card.position = Vector2(16 + ins.x, vsz.y * 0.36) if small else Vector2((vsz.x - card.size.x) * 0.5, 34 + ins.y)
	_t += dt
	if _t < 1.0: return
	_t = 0.0
	card.get_parent().visible = world.ui.visible and not world.ui.open
	if world.story and world.story.lbl and world.story.lbl.has_meta("head"):
		var empty: bool = world.story.lbl.text == "" or world.laufbahn.weg.laeuft()   # im Volk-Modus erst die eigene Geschichte
		world.story.lbl.visible = not empty and not _small; world.story.lbl.get_meta("head").visible = not empty and not _small
	var qtx: String = world.laufbahn.feldzug.text()
	if qtx == "": qtx = world.arbeit.text()
	if qtx == "": qtx = world.laufbahn.vs.text()
	if qtx == "": qtx = world.quests.text()
	q_lbl.text = qtx; q_lbl.visible = qtx != ""; q_head.visible = q_lbl.visible and not _small
	lbl.visible = not (_small and qtx != "")   # klein: nur das, was gerade dran ist
	while not world.laufbahn.an() and idx < G.size() and G[idx][1].call():
		var rew: int = G[idx][2]
		world.surv.add("coin", rew)
		world.toast("Ziel erreicht: %s  (+%d Münzen)" % [G[idx][0], rew])
		idx += 1
		if world.skills: world.skills.gain("goal")
		_tgt_t = 0.0
	_show()
	card.reset_size()   # Zeilen kamen dazu oder fielen weg

var _open_t := 8.0
var _small := false
func _set_small(v: bool) -> void:
	_small = v
	for i in qbox.get_child_count():
		var c := qbox.get_child(i)
		if i > 1 and c != q_lbl: (c as CanvasItem).visible = not v and not (c is Label and (c as Label).text == "")
	lbl.visible = not (v and q_lbl.text != "")
	for l in [lbl, q_lbl]:   # klein: schmal, aber bis zu vier Zeilen – abgeschnitten fehlte sonst das Wichtigste („Sprich mit V…“)
		l.custom_minimum_size.x = 250.0 if v else (470.0 if l == lbl else 320.0); l.add_theme_font_size_override("font_size", 14 if v else (17 if l == lbl else 16))
		l.max_lines_visible = 4 if v else -1; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS if v else TextServer.OVERRUN_NO_TRIMMING
	card.reset_size()

func _show() -> void:
	var old := lbl.text
	if world.laufbahn and world.laufbahn.an(): lbl.text = world.laufbahn.weg.text()
	else: lbl.text = world.keys(G[idx][0]) if idx < G.size() else "Alle Ziele erreicht – du bist König!"
	if lbl.text != old and old != "": _open_t = 8.0
