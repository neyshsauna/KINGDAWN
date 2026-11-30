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
	world.toast("Erforscht: " + String(t[0]))
	var after := era_unlocked()
	if after > before: world.toast("Neues Zeitalter: %s!" % ERA_PLAIN[after])
	world.surv.save_game()
	if LRN.has(id): show_card(id, true)

# ---------- Wissenskarte + Quiz ----------
var card: PanelContainer
func show_card(id: String, ask: bool) -> void:
	var ui = world.ui
	if card: card.queue_free()
	card = PanelContainer.new(); card.add_theme_stylebox_override("panel", ui.box(Color(0.14, 0.1, 0.06, 0.97), Color(0.9, 0.75, 0.4), 14, 3))
	card.custom_minimum_size = Vector2(760, 0)
	ui.add_child(card)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); card.add_child(v)
	var t: Array = TECH.filter(func(x): return String(x[3]) == id)[0]
	v.add_child(ui.lbl("Wissen: " + String(t[0]), 24, Color(1, 0.86, 0.5)))
	var txt = ui.lbl(String(LRN[id][0]), 17); txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; txt.custom_minimum_size.x = 720; v.add_child(txt)
	if ask and not quiz.has(id):
		v.add_child(ui.lbl(String(LRN[id][1]), 19, Color(0.95, 0.9, 0.7)))
		var ans: Array = LRN[id][2].duplicate()
		var right := String(ans[0])
		ans.shuffle()
		for a in ans:
			var b := Button.new(); b.text = String(a); b.custom_minimum_size = Vector2(700, 44); b.add_theme_font_size_override("font_size", 16)
			b.pressed.connect(func():
				quiz[id] = 1 if String(a) == right else 2
				if String(a) == right:
					world.surv.add("coin", 15); world.toast("Richtig! +15 Münzen")
				else: world.toast("Leider falsch. Richtig wäre: " + right)
				card.queue_free(); card = null)
			v.add_child(b)
	else:
		if quiz.has(id): v.add_child(ui.lbl("Quiz: " + ("richtig beantwortet" if quiz[id] == 1 else "falsch beantwortet"), 15, Color(0.7, 0.7, 0.6)))
		var b := Button.new(); b.text = "Schließen"; b.custom_minimum_size = Vector2(200, 44)
		b.pressed.connect(func(): card.queue_free(); card = null); v.add_child(b)
	await world.get_tree().process_frame
	if card: card.position = (ui.get_viewport().get_visible_rect().size - card.size) / 2.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# ---------- Menü-Seite ----------
func fill(box: VBoxContainer) -> void:
	for c in box.get_children(): c.queue_free()
	var ui = world.ui
	var eu := era_unlocked()
	box.add_child(ui.lbl("Zeitalter: %s   ·   %d / %d erforscht" % [ERA_PLAIN[eu], done.size(), TECH.size()], 22, Color(1, 0.86, 0.55)))
	for e in ERA_ORDER.size():
		var ts := TECH.filter(func(t): return era_of(t) == e)
		if ts.is_empty(): continue
		var col := Color(1, 0.86, 0.55) if e <= eu else Color(0.55, 0.5, 0.45)
		box.add_child(ui.lbl(ERA_PLAIN[e] + ("" if e <= eu else "  (gesperrt)"), 19, col))
		for t in ts:
			var id := String(t[3])
			var c := cost(t)
			var ctxt := ", ".join(c.keys().map(func(k): return "%d %s" % [int(c[k]), "Essen" if k == "food" else world.surv.NM.get(k, k)]))
			if has(id):
				var b := Button.new(); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.y = 36
				b.text = "✓ %s – %s   (Wissen ansehen%s)" % [t[0], t[1], "" if quiz.has(id) else ", Quiz offen"]
				b.add_theme_font_size_override("font_size", 15); b.add_theme_color_override("font_color", Color(0.6, 0.85, 0.55))
				b.pressed.connect(func(): world.ui.toggle(); show_card(id, not quiz.has(id)))
				box.add_child(b); continue
			var why := why_not(t)
			if why != "":
				box.add_child(ui.lbl("   %s – %s  (%s)" % [t[0], ctxt, why], 14, Color(0.55, 0.5, 0.45))); continue
			var b := Button.new(); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.y = 40
			b.text = "%s   –   %s   ·   %s" % [t[0], ctxt, t[1]]; b.add_theme_font_size_override("font_size", 15)
			b.disabled = not can_pay(c)
			if not b.disabled: b.add_theme_color_override("font_color", Color(1, 0.9, 0.55))
			b.pressed.connect(func(): world.ui.toggle(); research(t))
			box.add_child(b)

func save_state() -> Dictionary: return {"done": done, "quiz": quiz}
func load_state(d: Dictionary) -> void:
	done = d.get("done", []); quiz = d.get("quiz", {})
	for k in quiz: quiz[k] = int(quiz[k])
