extends Node
## Admin-Modus zum Testen (Nutzer 19.12., überarbeitet 28.12.): Schalter statt vollem Rucksack, Gegenstände einzeln holen,
## Fortschritt, Zeit und Jahreszeit. Öffnen: Menü → „Admin“ (Touch) bzw. Taste F10 (PC).

var world   # main.gd
var _kat := "Rohstoffe"
var _menge := 10
var _leeren := false   # „Rucksack leeren“ fragt einmal nach

func open() -> void:
	_leeren = false
	var ui = world.ui; var s = world.surv
	var body: VBoxContainer = ui.window("Admin-Modus", "_research", 820.0, "Nur zum Testen · ändert den Spielstand", 640.0)
	# Schalter: grün hervorgehoben = an
	var sch := _reihe(body, "Schalter")
	for x in [["Unverwundbar und satt", "god"], ["Alles kostenlos", "gratis"], ["Ohne Gewicht", "leicht"]]:
		var b := _knopf(sch, "", func(): pass)
		var zeig := func(): b.text = tr(String(x[0])) + ": " + tr("AN" if s.get(x[1]) else "AUS"); b.theme_type_variation = "PrimaryButton" if s.get(x[1]) else ""
		zeig.call()
		b.pressed.connect(func(): s.set(x[1], not s.get(x[1])); zeig.call(); s.changed.emit())
	# Gegenstände einzeln
	var wahl := _reihe(body, "Gegenstände holen – antippen")
	var mengen := _reihe(body, "")
	var feld := HFlowContainer.new(); feld.add_theme_constant_override("h_separation", 6); feld.add_theme_constant_override("v_separation", 6); body.add_child(feld)
	var gr := ButtonGroup.new(); var gm := ButtonGroup.new()
	for k in _kategorien():
		var b := _knopf(wahl, k, func(): _kat = k; _fuelle(feld, mengen)); b.toggle_mode = true; b.button_group = gr; b.set_pressed_no_signal(k == _kat)
	for n in [1, 10, 50]:
		var b := _knopf(mengen, "+%d" % n, func(): _menge = n); b.toggle_mode = true; b.button_group = gm; b.set_pressed_no_signal(n == _menge)
	_fuelle(feld, mengen)
	var auf := _reihe(body, "Rucksack")
	var lb: Button = _knopf(auf, "Rucksack leeren", func(): pass)
	lb.pressed.connect(func():
		if not _leeren: _leeren = true; lb.text = "Wirklich? Münzen und Werkzeuge bleiben"; return
		_leeren = false; lb.text = "Rucksack leeren"; s.inv = {"coin": s.count("coin")}; s.changed.emit(); _fuelle(feld, mengen))
	_knopf(auf, "+1000 Münzen", func(): s.add("coin", 1000))
	for r in [
		["Spieler und Fortschritt", [
			["Voll heilen und satt", func(): s.hp = s.max_hp(); s.hun = 100.0; s.thr = 100.0; s.sta = 100.0; s.changed.emit()],
			["+1 Stufe (Talentpunkt)", func(): world.skills.gain("admin", world.skills.need(world.skills.level + 1) - world.skills.xp)],
			["+100 Ruhm", func(): world.realm.fame += 100],
			["Alles erforscht", func(): for t in world.research.TECH: if not world.research.done.has(String(t[3])): world.research.done.append(String(t[3]))],
		]],
		["Uhrzeit", [
			["Morgen", func(): world.tod = 0.28], ["Mittag", func(): world.tod = 0.5],
			["Abend", func(): world.tod = 0.72], ["Nacht", func(): world.tod = 0.95],
		]],
		["Jahreszeit", [
			["Frühling", func(): _season(0)], ["Sommer", func(): _season(1)],
			["Herbst", func(): _season(2)], ["Winter", func(): _season(3)], ["Normal", func(): _season(-1)],
		]],
	]:
		var f := _reihe(body, String(r[0]))
		for b in r[1]: _knopf(f, String(b[0]), func(): (b[1] as Callable).call(); world.toast("Admin: " + tr(String(b[0]))))

func _reihe(body: Control, titel: String) -> HFlowContainer:
	if titel != "": body.add_child(world.ui.lbl(titel, 15, world.ui.UT.TEXT_DIM))
	var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", 8); f.add_theme_constant_override("v_separation", 8); body.add_child(f)
	return f

func _knopf(f: Control, t: String, cb: Callable) -> Button:
	var b: Button = world.ui.UT.icon_button(t, "", false); b.custom_minimum_size = Vector2(0, 46); b.pressed.connect(cb); f.add_child(b)
	return b

## Alles, was es gibt, sortiert. Werkzeuge = Rezepte mit eigener Kennung (Verband und Eintopf wirken sofort, sind also keine)
func _kategorien() -> Dictionary:
	var s = world.surv; var k := {"Rohstoffe": [], "Essen": [], "Waffen und Werkzeuge": [], "Rüstung und Kleidung": [], "Tiere": []}
	var geraet: Array = s.recipes.filter(func(r): return r.has("id")).map(func(r): return String(r["id"]))
	for t in s.NM:
		if t in ["hand", "coin", "bnd", "meal"]: continue
		if s.NOHOT.has(t): k["Rüstung und Kleidung"].append(t)
		elif geraet.has(t): k["Waffen und Werkzeuge"].append(t)
		elif String(t).begins_with("a_"): k["Tiere"].append(t)
		elif s.EAT.has(t): k["Essen"].append(t)
		else: k["Rohstoffe"].append(t)
	return k

func _fuelle(feld: Control, mengen: Control) -> void:
	var ui = world.ui; var s = world.surv
	for c in feld.get_children(): c.queue_free()
	var geraet: bool = _kat in ["Waffen und Werkzeuge", "Rüstung und Kleidung"]
	mengen.visible = not geraet
	for k in _kategorien()[_kat]:
		var b := Button.new(); b.custom_minimum_size = Vector2(138, 92); b.icon = ui.UT.icon(k); b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP; b.clip_text = true
		b.add_theme_font_size_override("font_size", 12); b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; feld.add_child(b)
		var zeig := func():
			var st: int = s.tier_of(k) if k in ["axe", "pick"] else 0
			b.text = tr(String(s.NM[k])) + "\n" + (((tr("Stufe %d") % st) if st > 0 else ("✓" if s.owns(k) else "–")) if geraet else "×%d" % s.count(k))
		zeig.call()
		b.pressed.connect(func():
			if not geraet: s.add(k, _menge)
			elif k in ["axe", "pick"] and s.owns(k) and s.tier_of(k) < 3: s.tier[k] = s.tier_of(k) + 1; s.tools[k] = s.dur_max(k); s.changed.emit()   # nochmal antippen = Eisen, dann Obsidian
			elif not s.owns(k): s.give_tool(k)
			zeig.call())

func _season(i: int) -> void:
	world.seasons.forced = i; world.seasons._last = -1
