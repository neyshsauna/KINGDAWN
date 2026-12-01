extends Node
## Tagesbelohnung (jeden echten Tag: Münzen + Bonus, Serie bis 7 Tage) und Erfolge (dauerhaft, mit Belohnung).

const CFG := "user://rewards.cfg"
## [Schlüssel, Name, Beschreibung, Münzen]
const ACH := [
	["fire", "Funkenschläger", "Ein Lagerfeuer bauen", 5],
	["house", "Dach über dem Kopf", "Ein Wohnhaus bauen", 10],
	["fish", "Petri Heil", "Einen Fisch angeln", 5],
	["hunt", "Jäger", "Einen Hirsch oder ein Wildschwein erlegen", 8],
	["bandits", "Banditenschreck", "5 Banditen besiegen", 15],
	["group", "Gemeinschaft", "3 Siedler anwerben", 10],
	["village", "Dorfgründer", "Siedlungsstufe Dorf erreichen", 20],
	["animals", "Tierfreund", "3 Tiere in einem Gehege halten", 10],
	["rider", "Reiter", "Auf einem Pferd reiten", 10],
	["research5", "Wissbegierig", "5 Forschungen abschließen", 10],
	["research15", "Gelehrter", "15 Forschungen abschließen", 25],
	["power", "Es werde Licht", "Einen Generator bauen", 15],
	["castle", "Burgherr", "Eine Burgmauer bauen", 20],
	["conquer", "Eroberer", "Eine Festung erobern", 30],
	["rich", "Wohlhabend", "200 Münzen besitzen", 0],
	["count", "Graf", "Den Titel Graf erlangen", 25],
	["winter", "Winterfest", "Einen Winter überstehen", 20],
	["king", "König", "Den Thron besteigen", 50],
]

var world
var got := {}
var notes := {}
var streak := 0
var last_day := ""
var _daily_done := false
var _t := 0.0

func setup(w) -> void:
	world = w
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var cf := ConfigFile.new()
	if cf.load(CFG) == OK:
		got = cf.get_value("ach", "got", {}); notes = cf.get_value("ach", "notes", {})
		streak = int(cf.get_value("daily", "streak", 0)); last_day = String(cf.get_value("daily", "last", ""))

func _save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("ach", "got", got); cf.set_value("ach", "notes", notes)
	cf.set_value("daily", "streak", streak); cf.set_value("daily", "last", last_day)
	cf.save(CFG)

func note(k: String) -> void:
	notes[k] = true

func _cond(k: String) -> bool:
	var w = world
	var kills: Dictionary = w.creatures.kills
	match k:
		"fire": return w.build.find_any(2)
		"house": return w.build.find_any(54) or w.build.find_any(55) or w.build.find_any(56)
		"fish": return notes.has("fish")
		"hunt": return int(kills.get("hirsch", 0)) + int(kills.get("wildschwein", 0)) > 0
		"bandits": return int(kills.get("bandit", 0)) >= 5
		"group": return w.settlers.settlers().size() >= 3
		"village": return w.settlers.stage >= 2
		"animals":
			for p in w.build.placed:
				if int(p["id"]) == 20 and p["store"].get("an", []).size() >= 3: return true
			return false
		"rider": return w.ride.riding
		"research5": return w.research.done.size() >= 5
		"research15": return w.research.done.size() >= 15
		"power": return w.build.find_any(6)
		"castle": return w.build.find_any(10)
		"conquer":
			for pl in w.realm.places:
				if pl["t"] == "f" and pl["own"]: return true
			return false
		"rich": return w.surv.count("coin") >= 200
		"count": return w.realm.rank >= 3
		"winter": return w.creatures.day > w.seasons.DAYS * 4
		"king": return w.realm.rank >= 5
	return false

func _process(dt: float) -> void:
	if world.title and world.title.mode != "": return
	_t += dt
	if _t < 2.0: return
	_t = 0.0
	if not _daily_done and world.clock > 3.0:
		_daily_done = true; _daily()
	for a in ACH:
		if got.has(a[0]): continue
		if _cond(a[0]):
			got[a[0]] = true; _save()
			if int(a[3]) > 0: world.surv.add("coin", int(a[3]), false)
			world.toast("Erfolg: %s! %s%s" % [a[1], a[2], ("  (+%d Münzen)" % a[3]) if int(a[3]) > 0 else ""])
			world.sound.ui("ok")
			return

## Tagesbelohnung: einmal pro echtem Kalendertag
func _daily() -> void:
	if OS.get_cmdline_user_args().size() > 0: return   # nicht in Tests
	var today := Time.get_date_string_from_system()
	if today == last_day: return
	var yest := Time.get_date_string_from_unix_time(Time.get_unix_time_from_system() - 86400)
	streak = streak + 1 if last_day == yest else 1
	last_day = today; _save()
	var d := mini(streak, 7)
	var coins := 10 * d
	var bonus: Array = {1: ["ration", 3], 2: ["arw", 10], 3: ["cmeat", 3], 4: ["ibar", 2], 5: ["bread", 4], 6: ["gbar", 1], 7: ["ibar", 5]}[d]
	world.surv.add("coin", coins, false); world.surv.add(bonus[0], bonus[1], false)
	var ui = world.ui
	var panel := PanelContainer.new(); panel.add_theme_stylebox_override("panel", ui.box(Color(0.12, 0.085, 0.05, 0.96), ui.EDGE, 14, 3))
	panel.custom_minimum_size = Vector2(560, 0); ui.add_child(panel)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10); panel.add_child(v)
	v.add_child(ui.lbl("Tagesbelohnung", 30, Color(1, 0.82, 0.4)))
	v.add_child(ui.lbl("%d. Tag in Folge%s" % [streak, " – Höchstbonus!" if streak >= 7 else ""], 18))
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 6); v.add_child(row)
	for i in range(1, 8):
		var c := PanelContainer.new(); c.custom_minimum_size = Vector2(70, 60)
		c.add_theme_stylebox_override("panel", ui.box(Color(0.35, 0.25, 0.1) if i <= d else Color(0.18, 0.14, 0.1), ui.EDGE if i == d else Color(0.4, 0.3, 0.2), 8, 2))
		var l = ui.lbl("Tag %d\n%d M" % [i, 10 * i], 14); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; c.add_child(l); row.add_child(c)
	v.add_child(ui.lbl("Heute: %d Münzen + %d %s" % [coins, bonus[1], world.surv.NM.get(bonus[0], bonus[0])], 20, Color(0.8, 1.0, 0.7)))
	v.add_child(ui.lbl("Komm morgen wieder, dann gibt es mehr!", 15, Color(0.8, 0.75, 0.65)))
	var ok := Button.new(); ok.text = "Abholen"; ok.custom_minimum_size = Vector2(0, 52); v.add_child(ok)
	ui.open = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	world.sound.play("coin")
	await get_tree().process_frame
	panel.position = (ui.get_viewport().get_visible_rect().size / get_tree().root.content_scale_factor - panel.size) / 2.0
	ok.pressed.connect(func(): panel.queue_free(); ui.open = false; ui._cap(true); world.surv.changed.emit())
	ui.modal = panel

## Liste für das Pausemenü
func list_text() -> String:
	var t := "Erfolge: %d / %d\n\n" % [got.size(), ACH.size()]
	for a in ACH:
		t += ("[x] " if got.has(a[0]) else "[  ] ") + "%s – %s\n" % [a[1], a[2]]
	return t
