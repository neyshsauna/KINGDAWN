extends Node
## Forschung, Zeitalter, Lernwissen + Quiz (Daten 1:1 aus Kingdawn 1.43: TECH, LRN, ERAS).
## Jede Forschung zeigt danach eine Wissenskarte mit Frage – richtig = +15 Münzen.

var world
var TECH: Array = []
var LRN: Dictionary = {}
var ERAS: Array = []
var done: Array = []       # erforschte IDs
var quiz: Dictionary = {}  # id → 1 richtig / 2 falsch
const ERA_ORDER := ["🪨 Steinzeit", "🌾 Frühzeit", "⚒ Eisenzeit", "🏰 Mittelalter", "⛵ Renaissance", "⚙ Industrialisierung", "⚡ Elektrizität", "📻 Elektronik"]
const ERA_PLAIN := ["Steinzeit", "Frühzeit", "Eisenzeit", "Mittelalter", "Renaissance", "Industrialisierung", "Elektrizität", "Elektronik"]
const FOODS := ["bread", "cmeat", "cfish", "bpot", "ration", "carrot", "berry", "mush", "meat", "potato", "wheat"]

func setup(w) -> void:
	world = w
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/original_forschung.json"))
	TECH = d["TECH"]; LRN = d["LRN"]; ERAS = d["ERAS"]
	LRN.merge(JSON.parse_string(FileAccess.get_file_as_string("res://data/lern_krieg.json")))   # Belagerung & Burgverteidigung (v3.28)
	if TECH.filter(func(t): return String(t[3]) == "belag").is_empty():   # v3.29: Belagerungsturm + Blide
		TECH.append(["⚔ Belagerungsbau", "Belagerungsturm und Blide bauen", {"wood": 40, "stone": 20, "ibar": 6}, "belag", "🏰 Mittelalter"])
		LRN["belag"] = LRN["belagerungsturm"]   # eigene Karte (die Blide-Karte kommt beim ersten Bau)

const KRIEG_NM := {"sturmleiter": "Sturmleiter", "rammbock": "Rammbock", "katapult": "Katapult", "belagerungsturm": "Belagerungsturm", "blide": "Blide", "kanone": "Kanone",
	"zinnen": "Zinnen", "pechnase": "Pechnase", "fallgatter": "Fallgatter", "burggraben": "Burggraben", "ausfall": "Ausfall"}

func has(id: String) -> bool: return id in done

func era_of(t: Array) -> int: return maxi(0, ERA_ORDER.find(String(t[4])))

## Höchstes freigeschaltetes Zeitalter: Steinzeit–Mittelalter nacheinander (je 2 Forschungen der Stufe davor),
## ab Renaissance nach den Original-Bedingungen (ERAS)
func era_unlocked() -> int:
	var e := 0
	for i in range(1, 4):
		var prev := TECH.filter(func(t): return era_of(t) == i - 1 and has(String(t[3])))
		if prev.size() >= 2: e = i
		else: return e
	for k in ERAS.size():
		var need: Array = ERAS[k][1]
		for n in need:
			if not has(String(n)): return e
		e = 4 + k
	return e

func cost(t: Array) -> Dictionary:
	var c: Dictionary = t[2].duplicate()
	var f := 1.0
	if has("print"): f *= 0.75
	if has("comp"): f *= 0.6
	if f < 1.0:
		for k in c: c[k] = maxi(1, int(round(float(c[k]) * f)))
	return c

## Kosten bezahlbar? „food“ = beliebiges Essen (wie im Original)
func can_pay(c: Dictionary) -> bool:
	var s = world.surv
	for k in c:
		if k == "food":
			var n := 0
			for f in FOODS: n += s.count(f)
			if n < int(c[k]): return false
		elif s.count(k) < int(c[k]): return false
	return true

func pay(c: Dictionary) -> void:
	var s = world.surv
	for k in c:
		if k == "food":
			var need := int(c[k])
			for f in FOODS:
				while need > 0 and s.count(f) > 0: s.inv[f] -= 1; need -= 1
		else: s.inv[k] = s.count(k) - int(c[k])
	s.changed.emit()

func why_not(t: Array) -> String:
	if era_of(t) > era_unlocked(): return "Zeitalter noch gesperrt"
	if era_of(t) >= 2 and not world.build.find_any(5): return "braucht eine Werkbank"
	return ""

func research(t: Array) -> void:
	var id := String(t[3])
	if has(id) or why_not(t) != "": return
	var c := cost(t)
	if not can_pay(c): return world.toast("Dafür fehlt Material.")
	var before := era_unlocked()
	pay(c)
	done.append(id)
	if world.skills: world.skills.gain("research")
	world.toast("Erforscht: " + String(t[0]))
	var after := era_unlocked()
	if after > before: world.ui.banner(ERA_PLAIN[after], "Ein neues Zeitalter beginnt", "_era%d" % after)
	world.surv.save_game()
	if LRN.has(id): show_card(id, true)

# ---------- Wissenskarte + Quiz ----------
func show_card(id: String, ask: bool) -> void:
	var ui = world.ui; var UT = ui.UT
	var ts: Array = TECH.filter(func(x): return String(x[3]) == id)
	var title: String = String(ts[0][0]) if not ts.is_empty() else String(KRIEG_NM.get(id, id))
	var was_open: bool = ui.panel.visible
	var body: VBoxContainer = ui.window(title, "_quiz", 800.0, "Wissen aus der echten Geschichte", 0.0, not (ask and not quiz.has(id)))
	var txt = ui.lbl(String(LRN[id][0]), 18); txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; txt.custom_minimum_size.x = 720; body.add_child(txt)
	if ask and not quiz.has(id):
		body.add_child(ui._section("Quiz", "+15 Münzen für die richtige Antwort"))
		var q = ui.lbl(String(LRN[id][1]), 19, UT.GOLD); q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; q.custom_minimum_size.x = 720; body.add_child(q)
		var ans: Array = LRN[id][2].duplicate()
		var right := String(ans[0])
		ans.shuffle()
		var btns: Array = []
		for a in ans:
			var b := Button.new(); b.text = String(a); b.custom_minimum_size = Vector2(0, 48); b.add_theme_font_size_override("font_size", 17)
			btns.append(b); body.add_child(b)
			b.pressed.connect(func():
				var ok := String(a) == right
				quiz[id] = 1 if ok else 2
				for x in btns:
					(x as Button).disabled = true
					if (x as Button).text == right: (x as Button).theme_type_variation = "PrimaryButton"
				if ok: world.surv.add("coin", 15); world.toast("Richtig! +15 Münzen"); world.sound.play("coin")
				else: world.toast("Leider falsch. Richtig wäre: " + right); world.sound.ui("error")
				var cont := Button.new(); cont.text = "Weiter"; cont.custom_minimum_size = Vector2(0, 48)
				cont.pressed.connect(func(): _back(was_open))
				body.add_child(cont))
	else:
		if quiz.has(id): body.add_child(ui.lbl("Quiz: " + ("richtig beantwortet" if quiz[id] == 1 else "falsch beantwortet"), 15, UT.TEXT_DIM))
		var b := Button.new(); b.text = "Zurück"; b.custom_minimum_size = Vector2(0, 46)
		b.pressed.connect(func(): _back(was_open)); body.add_child(b)

func _back(was_open: bool) -> void:
	var ui = world.ui
	ui.close_window(not was_open)
	if was_open: ui.open = true; ui.panel.visible = true

# ---------- Menü-Seite ----------
func fill(box: VBoxContainer) -> void:
	for c in box.get_children(): c.queue_free()
	var ui = world.ui; var UT = ui.UT
	var eu := era_unlocked()
	var hc: PanelContainer = ui.header_card("_era%d" % eu, ERA_PLAIN[eu], "%d / %d erforscht" % [done.size(), TECH.size()])
	(hc.get_meta("v") as VBoxContainer).add_child(ui.mini_bar("_research", done.size(), "gold", 320.0, float(TECH.size())))
	box.add_child(hc)
	for e in ERA_ORDER.size():
		var ts := TECH.filter(func(t): return era_of(t) == e)
		if ts.is_empty(): continue
		var sh := HBoxContainer.new(); sh.add_theme_constant_override("separation", 10); box.add_child(sh)
		sh.add_child(ui.icon_rect("_era%d" % e, 30))
		sh.add_child(UT.title_label(ERA_PLAIN[e], 21, UT.GOLD if e <= eu else UT.TEXT_DIM))
		if e > eu: sh.add_child(ui.badge("gesperrt", UT.TEXT_DIM))
		var grid := GridContainer.new(); grid.columns = 2; grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 10); box.add_child(grid)
		for t in ts:
			var id := String(t[3])
			var c := cost(t)
			var pc := PanelContainer.new(); pc.theme_type_variation = "Card"; pc.custom_minimum_size.x = 490; grid.add_child(pc)
			var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 12); pc.add_child(h)
			var done_t := has(id)
			var why := "" if done_t else why_not(t)
			h.add_child(ui.icon_rect("_check" if done_t else ("_lock" if why != "" else "_era%d" % e), 40))
			var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 2); h.add_child(v)
			var nl = ui.lbl(String(t[0]), 18, UT.TEXT if why == "" else UT.TEXT_DIM); nl.add_theme_font_override("font", UT.font_bold()); v.add_child(nl)
			var dl = ui.lbl(String(t[1]), 14, UT.TEXT_DIM); dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dl.custom_minimum_size.x = 240; v.add_child(dl)
			if done_t:
				if not quiz.has(id): v.add_child(ui.badge("Quiz offen", UT.GOLD))
				var b := Button.new(); b.text = "Wissen"; b.custom_minimum_size = Vector2(120, 42); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				b.pressed.connect(func(): world.ui.toggle(); show_card(id, not quiz.has(id)))
				h.add_child(b); continue
			if why != "":
				v.add_child(ui.lbl(why, 14, UT.RED)); continue
			v.add_child(ui.cost_row(c))
			var rb := Button.new(); rb.text = "Erforschen"; rb.custom_minimum_size = Vector2(140, 42); rb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rb.disabled = not can_pay(c)
			if not rb.disabled: rb.theme_type_variation = "PrimaryButton"
			rb.pressed.connect(func(): world.ui.toggle(); research(t))
			h.add_child(rb)

func save_state() -> Dictionary: return {"done": done, "quiz": quiz}
func load_state(d: Dictionary) -> void:
	done = d.get("done", []); quiz = d.get("quiz", {})
	for k in quiz: quiz[k] = int(quiz[k])
