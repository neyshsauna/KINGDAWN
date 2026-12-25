extends Node
## Forschung und Zeitalter (Daten 1:1 aus Kingdawn 1.43: TECH, ERAS). Keine Lerninhalte (Entscheid 25.12.).

var world
var TECH: Array = []
var ERAS: Array = []
var done: Array = []       # erforschte IDs
const ERA_ORDER := ["🪨 Steinzeit", "🌾 Frühzeit", "⚒ Eisenzeit", "🏰 Mittelalter", "⛵ Renaissance", "⚙ Industrialisierung", "⚡ Elektrizität", "📻 Elektronik"]
const ERA_PLAIN := ["Steinzeit", "Frühzeit", "Eisenzeit", "Mittelalter", "Renaissance", "Industrialisierung", "Elektrizität", "Elektronik"]
const FOODS := ["bread", "cmeat", "cfish", "bpot", "ration", "carrot", "berry", "mush", "meat", "potato", "wheat"]

func setup(w) -> void:
	world = w
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/original_forschung.json"))
	TECH = d["TECH"]; ERAS = d["ERAS"]
	if TECH.filter(func(t): return String(t[3]) == "belag").is_empty():   # v3.29: Belagerungsturm + Blide
		TECH.append(["⚔ Belagerungsbau", "Belagerungsturm und Blide bauen", {"wood": 40, "stone": 20, "ibar": 6}, "belag", "🏰 Mittelalter"])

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
				continue
			if why != "":
				v.add_child(ui.lbl(why, 14, UT.RED)); continue
			v.add_child(ui.cost_row(c))
			var rb := Button.new(); rb.text = "Erforschen"; rb.custom_minimum_size = Vector2(140, 42); rb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rb.disabled = not can_pay(c)
			if not rb.disabled: rb.theme_type_variation = "PrimaryButton"
			rb.pressed.connect(func(): world.ui.toggle(); research(t))
			h.add_child(rb)

func save_state() -> Dictionary: return {"done": done}
func load_state(d: Dictionary) -> void:
	done = d.get("done", [])
