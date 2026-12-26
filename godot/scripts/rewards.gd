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
	_rare()
	for a in ACH:
		if got.has(a[0]): continue
		if _cond(a[0]):
			got[a[0]] = true; _save()
			if int(a[3]) > 0: world.surv.add("coin", int(a[3]), false)
			world.ui.achievement_pop(a[1], a[2], int(a[3]))
			return

## Seltene Ausrüstung wie im Original-Hinweis: Wanderstiefel ab Spielerstufe 15, Glücksamulett nach 10 Forschungen
func _rare() -> void:
	var sv = world.surv
	if not sv.owns("boot") and world.skills and world.skills.level >= 15:
		sv.give_tool("boot"); world.toast(tr("✨ 🥾 Wanderstiefel – +10 % Laufgeschwindigkeit")); world.sound.play("coin")
	if not sv.owns("amu") and world.research and world.research.done.size() >= 10:
		sv.give_tool("amu"); world.toast(tr("✨ 🍀 Glücksamulett – +15 % Holz, Stein & Erz")); world.sound.play("coin")

## Tagesbelohnung: einmal pro echtem Kalendertag
func _daily(force := false) -> void:
	if not force and OS.get_cmdline_user_args().size() > 0: return   # nicht in Tests
	var today := Time.get_date_string_from_system()
	if today == last_day and not force: return
	var yest := Time.get_date_string_from_unix_time(Time.get_unix_time_from_system() - 86400)
	streak = streak + 1 if last_day == yest else 1
	last_day = today; _save()
	var d := mini(streak, 7)
	var coins := 10 * d
	var bonus: Array = {1: ["ration", 3], 2: ["arw", 10], 3: ["cmeat", 3], 4: ["ibar", 2], 5: ["bread", 4], 6: ["gbar", 1], 7: ["ibar", 5]}[d]
	world.surv.add("coin", coins, false); world.surv.add(bonus[0], bonus[1], false)
	var ui = world.ui; var UT = ui.UT
	var body: VBoxContainer = ui.window("Tagesbelohnung", "_chest", 720.0, "%d. Tag in Folge%s" % [streak, " – Höchstbonus!" if streak >= 7 else ""], 0.0, false)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); row.alignment = BoxContainer.ALIGNMENT_CENTER; body.add_child(row)
	for i in range(1, 8):
		var c := PanelContainer.new(); c.custom_minimum_size = Vector2(84, 104)
		c.add_theme_stylebox_override("panel", UT.slot("sel" if i == d else ("" if i > d else "hover")))
		if i < d: c.modulate = Color(0.75, 0.75, 0.75)
		var cv := VBoxContainer.new(); cv.alignment = BoxContainer.ALIGNMENT_CENTER; cv.add_theme_constant_override("separation", 2); c.add_child(cv)
		var tl = ui.lbl("Tag %d" % i, 13, UT.GOLD if i == d else UT.TEXT_DIM); tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; cv.add_child(tl)
		var ic = ui.icon_rect("_check" if i < d else "_coin", 34); ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; cv.add_child(ic)
		var cl = ui.lbl("%d" % (10 * i), 15); cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; cl.add_theme_font_override("font", UT.font_bold()); cv.add_child(cl)
		row.add_child(c)
	body.add_child(ui._section("Heute", ""))
	var gh := HBoxContainer.new(); gh.add_theme_constant_override("separation", 12); gh.alignment = BoxContainer.ALIGNMENT_CENTER; body.add_child(gh)
	for it in [["coin", coins], [bonus[0], bonus[1]]]:
		gh.add_child(ui.item_slot(it[0], it[1], 72.0))
		var nl = ui.lbl("%d× %s" % [it[1], tr(String(world.surv.NM.get(it[0], it[0])))], 17); nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER; gh.add_child(nl)
	body.add_child(ui.lbl("Komm morgen wieder – die Belohnung wächst bis zum 7. Tag.", 15, UT.TEXT_DIM))
	var ok: Button = UT.icon_button("Abholen", "_chest", true); ok.custom_minimum_size = Vector2(0, 54); body.add_child(ok)
	world.sound.play("coin")
	ok.pressed.connect(func(): ui.close_window(); world.surv.changed.emit())

## Liste für das Pausemenü
func list_text() -> String:
	var t := "Erfolge: %d / %d\n\n" % [got.size(), ACH.size()]
	for a in ACH:
		t += ("[x] " if got.has(a[0]) else "[  ] ") + "%s – %s\n" % [a[1], a[2]]
	return t
