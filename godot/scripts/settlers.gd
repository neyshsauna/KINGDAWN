extends Node3D
## Siedlung: Wanderer anwerben, Berufe, Lager, Essen, Zufriedenheit, Siedlungsstufen (Kingdawn 1.43, vereinfacht).

const Settler := preload("res://scripts/settler.gd")

const JOBS := ["Ohne Beruf", "Holzfäller", "Steinhauer", "Bauer", "Koch", "Wache", "Jäger", "Sammler", "Müller", "Schmied", "Schmelzer", "Weber", "Gerber", "Schneider", "Fischer", "Bergmann", "Geleitschutz"]
const JOB_DS := ["läuft in der Siedlung herum", "fällt Bäume → Holz", "baut Felsen ab → Stein", "sät und erntet auf Feldern",
	"kocht am Lagerfeuer nach dem Kochplan", "bewacht die Siedlung, kämpft gegen Feinde", "jagt Wild → Fleisch, Fell",
	"sammelt Beeren, Pilze, Fasern, Steine", "mahlt Weizen zu Mehl (Mühle)", "schmiedet Werkzeug für die Siedler (Schmiede)",
	"schmilzt Erz zu Barren (Schmelzofen: 2 Erz + 1 Kohle)", "webt Tuch (Weberei: 2 Wolle)", "gerbt Leder (Gerberei: 2 Fell)",
	"näht Kleidung (Schneiderei: 2 Tuch + 1 Leder)", "fängt Fische am Bootssteg"]
const JOB_ROLE := {0: "bauer", 1: "bauer", 2: "schmied", 3: "bauer", 4: "baeuerin_rot", 5: "wache", 6: "waldlaeufer", 7: "bauer", 8: "gelehrter", 9: "schmied", 10: "schmied", 11: "baeuerin_rot", 12: "bauer", 13: "gelehrter", 14: "waldlaeufer"}
const JOB_TOOL := {1: "axe", 2: "pick", 3: "hoe", 5: "sword", 6: "bow", 9: "ham", 14: "rod"}   # was die Figur sichtbar in der Hand trägt
## Werkzeug der Siedler (wie im Web-Original): ohne passendes Werkzeug nur halbes Tempo, es nutzt sich ab
const NEED := {1: "axe", 2: "pick", 3: "hoe", 5: "sword", 6: "bow", 15: "pick", 16: "sword"}
const TNM := {"axe": "Axt", "pick": "Spitzhacke", "hoe": "Hacke", "sword": "Schwert", "bow": "Bogen"}
const TIC := {"axe": "axe", "pick": "pick", "hoe": "spade", "sword": "sword", "bow": "bow"}
const TCOST := {"axe": {"wood": 2, "stone": 2}, "pick": {"wood": 2, "stone": 3}, "hoe": {"wood": 3, "stone": 1}, "sword": {"wood": 1, "ibar": 2}, "bow": {"wood": 3, "fiber": 2}}
const TOOL_LIFE := 900.0
## Werkstatt-Berufe (Web v1.23/1.24): Beruf → [Gebäude, Zutaten, Ergebnis, Sekunden, Höchstmenge im Lager]
const SHOP := {10: [16, {"ore": 2, "coal": 1}, {"ibar": 1}, 20.0, 99], 11: [31, {"wool": 2}, {"cloth": 1}, 16.0, 99],
	12: [32, {"hide": 2}, {"leather": 1}, 16.0, 99], 13: [33, {"cloth": 2, "leather": 1}, {"garb": 1}, 24.0, 5], 14: [34, {}, {"fish": 1}, 14.0, 99]}   # Sekunden Arbeit pro Werkzeug
var tstock := {}           # Werkzeug-Vorrat der Siedlung (Art → Anzahl)
const NAMES_M := ["Konrad", "Ulrich", "Heinrich", "Otto", "Walther", "Gottfried", "Bernhard", "Dietrich", "Lothar", "Ruprecht", "Eckhart", "Albrecht", "Wolfram", "Hartmut", "Siegfried", "Leopold"]
const NAMES_F := ["Adelheid", "Gertrud", "Mechthild", "Hildegard", "Kunigunde", "Irmgard", "Agnes", "Elisabeth", "Margarete", "Richardis", "Gisela", "Brunhild"]
const STAGES := ["Lager", "Weiler", "Dorf", "Kleinstadt", "Stadt"]
const FOODS := ["bread", "cmeat", "cfish", "bpot", "soup", "roast", "ration", "carrot", "berry", "mush"]

var world
var list: Array = []          # alle (Wanderer + Siedler)
var stage := 0
var _eat_t := 0.0
var _stage_t := 0.0
var _wan_t := 0.0
var claimed := {}             # Ziel-Schlüssel → Siedler (Arbeitsteilung)
var court_mood := 0           # Hof-Stimmung (Bittsteller), baut sich langsam ab

func setup(w) -> void:
	world = w
	for i in 3: _spawn_wanderer()

func settlers() -> Array: return list.filter(func(s): return s.recruited)
func wanderers() -> Array: return list.filter(func(s): return not s.recruited and s.villager == "")

func _spawn_wanderer() -> void:
	var p: Vector3 = world.creatures._rand_spot(35.0, 120.0, world.HUT_POS)
	if p == Vector3.INF: return
	var male := randf() < 0.55
	var nm: String = (NAMES_M if male else NAMES_F).pick_random()
	spawn({"nm": nm, "male": male, "rec": false}, p)

func spawn(d: Dictionary, p: Vector3) -> Node3D:
	var s := Node3D.new(); s.set_script(Settler); add_child(s)
	s.setup(world, self, d, Vector3(p.x, world.h(p.x, p.z), p.z))
	list.append(s)
	return s

# ---------------- Siedlungsmitte, Lager, Betten ----------------
func base() -> Vector3:
	var f = find_piece(2)
	if f: return f["pos"]
	return world.HUT_POS + Vector3(4.5, 0, 3.0)

func find_piece(id: int) -> Variant:
	var best = null; var bd := 1e9
	for p in world.build.placed:
		if int(p["id"]) == id:
			var d: float = p["pos"].distance_to(world.HUT_POS)
			if d < bd: bd = d; best = p
	return best

## Lager der Siedlung: Lagerhaus → eigene Truhe → Inventar des Spielers
func _stock_piece() -> Variant:
	var w = find_piece(19)
	if w: return w
	for p in world.build.placed:
		if int(p["id"]) == 14 and int(p["start"]) == 0: return p
	return null

func stock() -> Dictionary:
	var p = _stock_piece()
	return p["store"] if p else world.surv.inv

func stock_pos() -> Vector3:
	var p = _stock_piece()
	if p == null: return world.player.global_position
	if int(p["id"]) == 19: return p["pos"] + Vector3(-1.3, 0, 4.6).rotated(Vector3.UP, p["rot"])
	return p["pos"] + Vector3(0, 0, 1.2).rotated(Vector3.UP, p["rot"])

func put(k: String, n: int) -> void:
	var p = _stock_piece()
	if p: p["store"][k] = int(p["store"].get(k, 0)) + n
	else: world.surv.add(k, n)

func take(k: String, n: int) -> bool:
	var st := stock()
	if int(st.get(k, 0)) < n: return false
	st[k] = int(st[k]) - n
	if st == world.surv.inv: world.surv.changed.emit()
	return true

## Schlafplätze: Starthütte 2, Bett 1, Hütte 2, Wohnhaus 3, Steinhaus 4
const BEDS := {18: 1, 54: 2, 55: 3, 56: 4}
func capacity() -> int:
	var c := 2
	if world.realm: c += world.realm.rank * 2
	for p in world.build.placed: c += world.build.beds_of(p)
	return c

func bed_for(s) -> Vector3:
	var i := settlers().find(s)
	var k := 0
	for p in world.build.placed:
		var n: int = world.build.beds_of(p)
		if i < k + n:
			if int(p["id"]) == 18: return p["pos"]
			return p["pos"] + Vector3(-1.3, 0, 3.6).rotated(Vector3.UP, p["rot"])
		k += n
	return world.HUT_POS + Vector3(-0.3, 0, 3.2).rotated(Vector3.UP, deg_to_rad(world.HUT_ROT))

# ---------------- Arbeitsteilung ----------------
func _claim(key: String, s) -> bool:
	var o = claimed.get(key)
	if o != null and o != s and is_instance_valid(o) and o.task.get("key", "") == key: return false
	claimed[key] = s
	return true

func find_tree(s) -> int:
	var b := base(); var best := -1; var bd := 48.0
	for i in world.trees.size():
		var tr: Dictionary = world.trees[i]
		if not tr["alive"]: continue
		var d: float = Vector2(tr["t"].origin.x - b.x, tr["t"].origin.z - b.z).length()
		if d < bd and d > 6.0 and _claim("t%d" % i, s): bd = d; best = i
	if best >= 0: s.task["key"] = "t%d" % best; claimed["t%d" % best] = s
	return best

func find_res(s, kinds: Array) -> int:
	var b := base(); var best := -1; var bd := 50.0
	for i in world.res.size():
		var r: Dictionary = world.res[i]
		if not r["alive"] or not (r["kind"] in kinds): continue
		if r["kind"] == "busch" and r["back"] > world.clock: continue
		var d: float = Vector2(r["t"].origin.x - b.x, r["t"].origin.z - b.z).length()
		if d < bd:
			var o = claimed.get("r%d" % i)
			if o != null and o != s and is_instance_valid(o): continue
			bd = d; best = i
	if best >= 0: claimed["r%d" % best] = s
	return best

func find_field(s) -> Variant:
	var bd = world.build
	var best = null; var score := -1
	for p in bd.placed:
		if int(p["id"]) != 3: continue
		var o = claimed.get("f%d" % p["node"].get_instance_id())
		if o != null and o != s and is_instance_valid(o): continue
		var sc := 0
		if bd.field_ripe(p): sc = 3
		elif p["store"].get("c", "") == "": sc = 2 if _has_seed() else 0
		if sc > score: score = sc; best = p
	if best and score > 0:
		claimed["f%d" % best["node"].get_instance_id()] = s
		return best
	return null

func _has_seed() -> bool:
	var st := stock()
	for k in ["wheat", "carrot", "potato", "pumpkin"]:
		if int(st.get(k, 0)) > 0: return true
	return false

# ---------------- Anwerben ----------------
func recruit_cost_ok() -> String:
	if settlers().size() >= capacity(): return "Kein Schlafplatz frei – bau ein Bett oder ein Haus."
	if free_join: return ""
	var n := 0
	for k in FOODS: n += world.surv.count(k)
	if n < 3: return "Du brauchst 3 Essen, um jemanden anzuwerben."
	return ""

var free_join := false
func recruit(s) -> void:
	free_join = s.has_meta("refugee")   # Flüchtlinge kommen ohne Essen
	var why := recruit_cost_ok()
	free_join = false
	if why != "": return world.toast(why)
	var need := 0 if s.has_meta("refugee") else 3
	for k in FOODS:
		while need > 0 and world.surv.count(k) > 0:
			world.surv.inv[k] -= 1; need -= 1
	world.surv.changed.emit()
	s.recruited = true
	s.set_job(0)
	world.toast("%s gehört jetzt zu deiner Siedlung! Gib %s einen Beruf: Tab → Siedlung." % [s.nm, "ihm" if s.male else "ihr"])
	world.surv.save_game()

func settler_died(s) -> void:
	if s.recruited: world.toast("%s ist gestorben." % s.nm)
	list.erase(s); s.queue_free()

# ---------------- Laufzeit ----------------
const AnimLod := preload("res://scripts/anim_lod.gd")
var _far := 0.0
func _process(dt: float) -> void:
	if world.player == null: return
	var pp: Vector3 = world.player.global_position
	_far += dt
	var ft := _far > 0.4
	if ft: _far = 0.0
	for s in list.duplicate():
		if not is_instance_valid(s): continue
		var d: float = s.position.distance_to(pp)
		if s.asleep:
			if ft: s.tick(0.4)
			AnimLod.apply(s, d, dt)
			continue
		if d < 35.0: s.tick(dt)
		elif d < 110.0:   # Mittelfeld: jedes 2. Bild (versetzt)
			if (Engine.get_process_frames() + s.get_instance_id()) % 2 == 0: s.tick(minf(dt * 2.0, 0.1))
		elif ft: s.tick(0.4)
		var vis: bool = d < 150.0 and not s.asleep
		if s.visible != vis: s.visible = vis
		AnimLod.apply(s, d, dt)
	_eat_t += dt
	if _eat_t > 14.0: _eat_t = 0.0; _eat_tick()
	_stage_t += dt
	if _stage_t > 5.0: _stage_t = 0.0; _stage_check()
	_wan_t += dt
	if _wan_t > 60.0:
		_wan_t = 0.0
		if list.filter(func(s): return not s.recruited and s.villager == "").size() < 2: _spawn_wanderer()

## Essen (alle 14 s) und Zufriedenheit
func _eat_tick() -> void:
	court_mood = int(move_toward(court_mood, 0, 1))
	var st := stock()
	var mt := mood_target()
	var ra: int = int(world.realm.ed.get("ra", 1)) if world.realm else 1
	for s in settlers():
		# Kleidung (Schneider): nackte Siedler holen sich ein Stück aus dem Lager, es nutzt sich ab
		if s.dr <= 0.0 and int(st.get("garb", 0)) > 0:
			st["garb"] = int(st["garb"]) - 1; s.dr = 1.0; s._build_model()
		elif s.dr > 0.0:
			s.dr = maxf(0.0, s.dr - 0.012)
			if s.dr <= 0.0: s._build_model()
		s.hun = maxf(0.0, s.hun - [1.4, 2.0, 2.6][ra])   # Rationen: knapp / normal / üppig
		if s.hun < 55.0:
			for k in FOODS:
				if int(st.get(k, 0)) > 0:
					st[k] = int(st[k]) - 1
					s.hun = minf(100.0, s.hun + float(world.surv.EAT.get(k, 10)))
					break
		var target: float = mt - (25.0 if s.hun < 15.0 else 0.0)
		s.mood = move_toward(s.mood, target, 2.0)
		if s.mood < 20.0: s.low_mood_ticks += 1
		else: s.low_mood_ticks = 0
		if s.low_mood_ticks == 3: world.toast("%s ist unzufrieden (Essen, Schlafplatz, Brunnen?)." % s.nm)
		if s.low_mood_ticks >= 8:
			world.toast("%s hat die Siedlung verlassen." % s.nm)
			s.recruited = false; s.wander_home = s.position + Vector3(40, 0, 0); s.set_job(0)
	if st == world.surv.inv: world.surv.changed.emit()

## Arbeitstempo: Talent (0,8 … 1,2) × Erlass Arbeitszeit (kurz 0,85 / normal 1 / lang 1,2)
func work_mul(s) -> float:
	var ed: Dictionary = world.realm.ed if world.realm else {}
	var m: float = (0.7 + 0.1 * s.talent()) * [0.85, 1.0, 1.2][int(ed.get("wk", 1))]
	if NEED.has(s.job) and not s.has_tool(): m *= 0.5
	var bid: int = int(SHOP[s.job][0]) if SHOP.has(s.job) else ({8: 21, 9: 30}.get(s.job, -1))
	if bid >= 0:   # modernisierte Werkstatt
		var pc = find_piece(bid)
		if pc: m *= world.build.shop_mul(pc)
	return m

## Werkzeug aus dem Vorrat nehmen (true = bekommen)
func take_tool(k: String) -> bool:
	if int(tstock.get(k, 0)) <= 0: return false
	tstock[k] = int(tstock[k]) - 1
	return true

func give_tool(k: String, n := 1) -> void:
	tstock[k] = int(tstock.get(k, 0)) + n

## Welches Werkzeug wird am dringendsten gebraucht? (Siedler ohne/mit fast kaputtem Werkzeug, Vorrat < 2)
func most_needed() -> String:
	var best := ""; var bn := 0
	for sp in settlers():
		var k: String = NEED.get(sp.job, "")
		if k == "" or int(tstock.get(k, 0)) >= 2: continue
		var n := 2 if not sp.has_tool() else (1 if sp.tl < 0.35 else 0)
		if n > bn: bn = n; best = k
	return best

func can_pay_stock(c: Dictionary) -> bool:
	for k in c:
		if int(stock().get(k, 0)) < int(c[k]): return false
	return true

func mood_target() -> float:
	var m := 50.0
	if world.realm: m += world.realm.edict_mood()
	if find_piece(22): m += 8.0          # Brunnen
	if find_piece(24): m += 10.0         # Taverne
	if find_piece(2): m += 4.0
	if find_piece(7): m += 12.0 if world.research.has("bulb") else 6.0   # Lampe (Glühlampe: doppelt)
	if world.research.has("radio"): m += 8.0
	if world.events: m += world.events.museum_mood()
	var food_kinds := 0
	var st := stock()
	for k in FOODS:
		if int(st.get(k, 0)) > 0: food_kinds += 1
	m += minf(food_kinds * 3.0, 12.0)
	if settlers().size() > capacity(): m -= 20.0
	m += court_mood
	m += world.build.shop_mood()
	var ss := settlers()
	if not ss.is_empty(): m += 12.0 * float(ss.filter(func(q): return q.dr > 0.0).size()) / ss.size()   # eingekleidet
	for p in world.build.placed:
		if int(p["id"]) in [40, 41, 42, 43, 44, 45]: m += 1.0
	return clampf(m, 0.0, 100.0)

## Siedlungsstufen (Bedingungen wie im Original, vereinfacht)
func stage_need(s: int) -> Array:
	match s:
		1: return [["2 Siedler", settlers().size() >= 2], ["Lagerfeuer", find_piece(2) != null]]
		2: return [["5 Siedler", settlers().size() >= 5], ["Lagerhaus", find_piece(19) != null], ["Brunnen", find_piece(22) != null], ["2 Häuser", _count_houses() >= 2]]
		3: return [["9 Siedler", settlers().size() >= 9], ["Taverne", find_piece(24) != null], ["Schmiede", find_piece(30) != null], ["4 Häuser", _count_houses() >= 4]]
		4: return [["14 Siedler", settlers().size() >= 14], ["Marktstand", find_piece(9) != null], ["Mühle", find_piece(21) != null], ["7 Häuser", _count_houses() >= 7]]
	return []

func _count_houses() -> int:
	var n := 0
	for p in world.build.placed:
		if int(p["id"]) in [54, 55, 56]: n += 1
	return n

func _stage_check() -> void:
	while stage < 4:
		var ok := true
		for r in stage_need(stage + 1): ok = ok and r[1]
		if not ok: break
		stage += 1
		world.build.stage = stage
		var coins: int = [0, 20, 50, 100, 200][stage]
		world.surv.add("coin", coins)
		world.toast("Deine Siedlung ist jetzt ein %s! (+%d Münzen, neue Bauteile frei)" % [STAGES[stage], coins])

# ---------------- Menü „Siedlung“ ----------------
const JOB_IC := ["_person", "axe", "pick", "wheat", "soup", "sword", "bow", "berry", "flour", "ham", "ibar", "cloth", "leather", "garb", "fish", "ore", "sword"]

func fill(box: VBoxContainer) -> void:
	for c in box.get_children(): c.queue_free()
	var ui = world.ui; var UT = ui.UT
	var hc: PanelContainer = ui.header_card("_settle", STAGES[stage], "%d / %d Siedler" % [settlers().size(), capacity()])
	var hv: VBoxContainer = hc.get_meta("v")
	hv.add_child(ui.mini_bar("_person", _avg_mood(), "gold", 260.0))
	if stage < 4:
		var nr := HFlowContainer.new(); nr.add_theme_constant_override("h_separation", 6); nr.add_theme_constant_override("v_separation", 4)
		nr.add_child(ui.lbl("Nächste Stufe – %s:" % STAGES[stage + 1], 15, UT.TEXT_DIM))
		for r in stage_need(stage + 1): nr.add_child(ui.badge(("✓ " if r[1] else "") + String(r[0]), UT.GREEN if r[1] else UT.TEXT_DIM))
		hv.add_child(nr)
	if world.harbor: hv.add_child(ui.lbl(world.harbor.line(), 14, Color(0.7, 0.85, 1.0)))
	for hint in chain_hints(): hv.add_child(ui.lbl("⚠ " + hint, 14, UT.GOLD))
	box.add_child(hc)
	# Lager als Symbol-Raster
	var st := stock()
	var keys: Array = st.keys().filter(func(k): return typeof(st[k]) in [TYPE_INT, TYPE_FLOAT] and int(st[k]) > 0 and k != "t")
	keys.sort()
	box.add_child(ui._section("Vorräte", "Lagerhaus" if find_piece(19) else ("Truhe" if _stock_piece() else "dein Inventar")))
	var g := HFlowContainer.new(); g.add_theme_constant_override("h_separation", 6); g.add_theme_constant_override("v_separation", 6); box.add_child(g)
	if keys.is_empty(): g.add_child(ui.lbl("leer", 15, UT.TEXT_DIM))
	for k in keys: g.add_child(ui.item_slot(k, int(st[k]), 60.0))
	# Siedler als Karten
	box.add_child(ui._section("Siedler", "Beruf wählen: Klick auf das Feld"))
	if settlers().is_empty():
		box.add_child(ui.lbl("Noch keine Siedler. Wanderer findest du in der Wildnis – sprich sie an (E) und wirb sie mit 3 Essen an.", 16, UT.TEXT_DIM))
	var grid := GridContainer.new(); grid.columns = 2; grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 10); box.add_child(grid)
	for sp in settlers():
		var pc := PanelContainer.new(); pc.theme_type_variation = "Card"; pc.custom_minimum_size.x = 490; grid.add_child(pc)
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 12); pc.add_child(h)
		h.add_child(ui.icon_rect(JOB_IC[sp.job], 48))
		var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 3); h.add_child(v)
		var nl = ui.lbl(sp.nm, 18); nl.add_theme_font_override("font", UT.font_bold()); v.add_child(nl)
		var bars := HBoxContainer.new(); bars.add_theme_constant_override("separation", 14); v.add_child(bars)
		bars.add_child(ui.mini_bar("_hun", sp.hun, "hun", 90.0)); bars.add_child(ui.mini_bar("_person", sp.mood, "gold", 90.0))
		var tl: Label = ui.lbl("★".repeat(sp.talent()) + "☆".repeat(5 - sp.talent()), 15, ui.UT.GOLD); tl.tooltip_text = tr("Talent für diesen Beruf"); bars.add_child(tl)
		var dl = ui.lbl(JOB_DS[sp.job], 14, UT.TEXT_DIM); v.add_child(dl)
		if NEED.has(sp.job):
			var tk: String = NEED[sp.job]
			if sp.has_tool(): v.add_child(ui.lbl("%s %d %%" % [tr(TNM[tk]), int(sp.tl * 100.0)], 14, UT.GREEN if sp.tl > 0.3 else UT.GOLD))
			else: v.add_child(ui.lbl(tr("Ohne %s – halbes Tempo") % tr(TNM[tk]), 14, Color(1.0, 0.45, 0.35)))
		var ob := OptionButton.new(); ob.custom_minimum_size = Vector2(170, 42); ob.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for j in JOBS.size(): ob.add_icon_item(UT.icon(JOB_IC[j]), JOBS[j], j)
		ob.add_theme_constant_override("icon_max_width", 22)
		ob.selected = sp.job
		ob.item_selected.connect(func(j): sp.set_job(j); world.toast("%s: %s – %s" % [sp.nm, JOBS[j], JOB_DS[j]]); fill(box))
		h.add_child(ob)
	_plan_ui(box)
	_tools_ui(box)
	world.realm.ring_ui(box, func(): fill(box))

func _tools_ui(box: VBoxContainer) -> void:
	var ui = world.ui; var UT = ui.UT
	box.add_child(ui._section("Werkzeug-Vorrat", "Ein Schmied stellt es aus dem Lager her – oder du selbst"))
	var g := HFlowContainer.new(); g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); box.add_child(g)
	for k in TNM:
		var pc := PanelContainer.new(); pc.theme_type_variation = "Card"; g.add_child(pc)
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); pc.add_child(h)
		h.add_child(ui.icon_rect(TIC[k], 34))
		h.add_child(ui.lbl("%s  ×%d" % [tr(TNM[k]), int(tstock.get(k, 0))], 16))
		var parts: Array = []
		for r in TCOST[k]: parts.append("%d %s" % [TCOST[k][r], tr(String(world.surv.NM.get(r, r)))])
		var b: Button = UT.icon_button(tr("Herstellen"), "ham")
		b.tooltip_text = ", ".join(parts); b.disabled = not world.surv.has_cost(TCOST[k])
		b.pressed.connect(func():
			if not world.surv.has_cost(TCOST[k]): return
			world.surv.pay(TCOST[k]); give_tool(k); world.surv.changed.emit()
			for sp in settlers(): sp.check_tool()
			fill(box))
		h.add_child(b)

func _avg_mood() -> float:
	var ss := settlers()
	if ss.is_empty(): return mood_target()
	var m := 0.0
	for s in ss: m += s.mood
	return m / ss.size()

# ---------------- Speichern ----------------
func save_state() -> Dictionary:
	return {"stage": stage, "s": settlers().map(func(s): return s.save()), "ts": tstock, "fp": fpl, "cp": cpl}

func load_state(d: Dictionary) -> void:
	stage = int(d.get("stage", 0)); world.build.stage = stage
	tstock = d.get("ts", {})
	fpl = String(d.get("fp", "auto")); cpl = String(d.get("cp", "auto"))
	for e in d.get("s", []):
		var p: Vector3 = base() + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		if e.has("pos"): p = Vector3(e["pos"][0], 0, e["pos"][1])
		var s = spawn(e, p)
		s.recruited = true; s.set_job(int(e.get("job", 0)))


## Ketten-Hinweise (Web v2.05): Rohstoffe liegen herum, aber niemand verarbeitet sie
func chain_hints() -> Array:
	var out: Array = []
	var st := stock()
	var jobs: Array = settlers().map(func(q): return q.job)
	var chk := [["wheat", 6, 8, 21, "Mühle"], ["meat", 3, 4, 2, "Lagerfeuer"], ["ore", 2, 10, 16, "Schmelzofen"], ["wool", 2, 11, 31, "Weberei"],
		["hide", 2, 12, 32, "Gerberei"], ["cloth", 2, 13, 33, "Schneiderei"]]
	for c in chk:
		if int(st.get(c[0], 0)) < int(c[1]) or int(c[2]) in jobs: continue
		var nm: String = tr(String(world.surv.NM.get(c[0], c[0])))
		if find_piece(int(c[3])) == null: out.append(tr("%d %s im Lager – bau eine %s und gib einem Siedler den Beruf %s") % [int(st[c[0]]), nm, tr(String(c[4])), tr(JOBS[int(c[2])])])
		else: out.append(tr("%d %s im Lager – niemand arbeitet als %s") % [int(st[c[0]]), nm, tr(JOBS[int(c[2])])])
	return out


# ---------- Anbau- und Kochplan (Web v2.00) ----------
var fpl := "auto"   # Bauern säen: auto (was da ist) oder eine feste Frucht
var cpl := "auto"   # Köche kochen: auto oder strikt ein Gericht
const FPL := ["auto", "wheat", "carrot", "potato", "pumpkin"]
const COOK := {"cmeat": {"meat": 1}, "cfish": {"fish": 1}, "bpot": {"potato": 1}, "bread": {"flour": 2},
	"soup": {"carrot": 2, "potato": 2}, "roast": {"meat": 3, "potato": 2}, "omelet": {"egg": 3, "milk": 1}, "cake": {"pumpkin": 1, "flour": 2, "egg": 2, "milk": 1}}

## Was kocht der Koch jetzt? (leer = nichts möglich)
func cook_pick() -> String:
	if cpl != "auto": return cpl if can_pay_stock(COOK[cpl]) else ""
	for k in ["cmeat", "cfish", "bread", "soup", "bpot"]:   # Reihenfolge wie bisher, plus Suppe
		if k == "bpot" and int(stock().get("potato", 0)) <= 2: continue
		if can_pay_stock(COOK[k]): return k
	return ""

func _plan_ui(box: VBoxContainer) -> void:
	var ui = world.ui; var UT = ui.UT
	box.add_child(ui._section("Anbau- und Kochplan", "Was Bauern säen und was Köche am Feuer kochen"))
	for row in [["Bauern säen", FPL, true], ["Köche kochen", ["auto"] + COOK.keys(), false]]:
		var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 6); h.add_theme_constant_override("v_separation", 6); box.add_child(h)
		var l: Label = ui.lbl(tr(String(row[0])) + ":", 15, UT.TEXT_DIM); l.custom_minimum_size.x = 130; h.add_child(l)
		for k in row[1]:
			var b := Button.new(); b.toggle_mode = true; b.theme_type_variation = "TabButton"; b.custom_minimum_size = Vector2(0, 40)
			b.text = tr("Automatisch") if k == "auto" else tr(String(world.surv.NM.get(k, k)))
			b.button_pressed = (fpl if row[2] else cpl) == k
			if not row[2] and k != "auto":
				var parts: Array = []
				for r in COOK[k]: parts.append("%d %s" % [COOK[k][r], tr(String(world.surv.NM.get(r, r)))])
				b.tooltip_text = ", ".join(parts)
			var is_f: bool = row[2]
			b.pressed.connect(func():
				if is_f: fpl = k
				else: cpl = k
				fill(box))
			h.add_child(b)
	if cpl != "auto" and not can_pay_stock(COOK[cpl]):
		box.add_child(ui.lbl(tr("Für %s fehlen Zutaten im Lager – die Köche warten.") % tr(String(world.surv.NM.get(cpl, cpl))), 14, UT.GOLD))


## Siedler ansprechen (Web: Wachen-Menü / Aufgabe wählen / wegschicken)
func settler_menu(s) -> void:
	var ui = world.ui
	var body: VBoxContainer = ui.window("%s · %s" % [s.nm, JOBS[s.job]] + (" · Rang %d %s" % [s.rank(), "★".repeat(s.rank() - 1)] if s.job == 5 else ""), "_settle", 700.0, "Wachen kannst du einzeln führen, alle anderen bekommen eine Aufgabe")
	if s.job == 5:
		for m in [[1, "Folge mir", "begleitet dich und kämpft an deiner Seite"], [2, "Hier halten", "bleibt an dieser Stelle und verteidigt sie"], [0, "Zurück auf Posten", "bewacht wieder die Siedlung"]]:
			var mm: int = m[0]
			ui_row(body, ("✔ " if s.gmode == mm else "") + m[1], (m[2] + " – kostenlos, nimmt sie aber aus der Siedlung (Gefolge %d/%d)" % [world.realm.follow_n(), world.realm.army_cap()]) if mm == 1 else m[2], func():
				if mm == 1 and s.gmode != 1 and world.realm.follow_n() >= world.realm.army_cap():
					world.toast("Gefolge voll (%d). Mit mehr eroberten Burgen führst du mehr Truppen." % world.realm.army_cap()); return
				s.gmode = mm; s.hold_pos = world.player.global_position
				world.toast("%s: %s." % [s.nm, m[1]]); ui.close_window())
	body.add_child(ui._section("Beruf ändern", "Jeder Beruf braucht sein Werkzeug im Lager"))
	var fl := HFlowContainer.new(); fl.add_theme_constant_override("h_separation", 8); fl.add_theme_constant_override("v_separation", 6); body.add_child(fl)
	for j in JOBS.size():
		var b := Button.new(); b.text = JOBS[j]; b.toggle_mode = true; b.button_pressed = s.job == j; b.theme_type_variation = "TabButton"; b.custom_minimum_size = Vector2(150, 44)
		var jj := j
		b.pressed.connect(func(): s.set_job(jj); world.toast("%s arbeitet jetzt als %s." % [s.nm, JOBS[jj]]); ui.close_window()); fl.add_child(b)
	ui_row(body, "Wegschicken", "%s verlässt deine Siedlung für immer" % s.nm, func():
		ui.close_window()
		var cb: VBoxContainer = ui.window("%s wegschicken?" % s.nm, "_demolish", 520.0, "")
		ui_row(cb, "Ja, wegschicken", "Werkzeug und Ausrüstung bleiben im Lager. Wird wieder zum Wanderer und kann später neu angeworben werden.", func():
			ui.close_window(); s.set_job(0)
			if s.tk != "" and s.tl > 0.3: give_tool(s.tk)
			s.tk = ""; s.tl = 0.0; s.gmode = 0; s.recruited = false; s.wander_home = s.position
			world.toast("%s zieht wieder als Wanderer los." % s.nm))
		ui_row(cb, "Nein", "", func(): ui.close_window()))

func ui_row(body: VBoxContainer, title: String, sub: String, f: Callable) -> void:
	body.add_child(world.ui.card_row("_settle", title, sub, {}, "Wählen", true, f))

# ---------------- Wachen-Posten (Web towG/wlG): Wachturm im Umkreis 45 m, sonst Wehrgang der Steinmauer ----------------
func _posts() -> Array:
	var out := []
	var b := base()
	for p in world.build.placed:
		if int(p["id"]) != 4: continue
		var pos: Vector3 = p["pos"]
		if pos.distance_to(b) > 45.0: continue
		var ft := pos + Vector3(1.6, 0, 0); ft.y = world.h(ft.x, ft.z)
		out.append({"k": "t%d_%d" % [int(pos.x), int(pos.z)], "top": pos + Vector3(0, 5.2, 0), "foot": ft, "out": Vector3.ZERO})
	if world.realm:
		for w in world.realm.ring_walk:
			out.append({"k": "w%d_%d" % [int(w[0].x), int(w[0].z)], "top": w[0], "foot": w[2], "out": w[1]})
	return out

func free_post(s):
	var taken := list.filter(func(q): return q != s and is_instance_valid(q) and q.post != null).map(func(q): return q.post["k"])
	var best = null; var bd := 1e9
	for p in _posts():
		if p["k"] in taken: continue
		var d: float = s.position.distance_to(p["foot"])
		if String(p["k"]).begins_with("t"): d -= 1000.0   # Web: erst Türme, dann Mauer
		if d < bd: bd = d; best = p
	return best

func post_ok(p: Dictionary) -> bool:
	return _posts().any(func(q): return q["k"] == p["k"])

## Wanderer ansprechen: erst seine Stärken sehen, dann anwerben (Web recPick/talLine)
const TAL_NM := {"kraft": "Kraft", "natur": "Natur", "handwerk": "Handwerk", "versorgung": "Versorgung", "kampf": "Kampf"}
func recruit_pick(s) -> void:
	var ui = world.ui
	var body: VBoxContainer = ui.window("%s – Stärken" % s.nm, "_settle", 600.0, "Jeder kann eine Sache richtig gut")
	var best := ""
	for k in TAL_NM:
		var v := int(s.tal.get(k, 3))
		if best == "" or v > int(s.tal.get(best, 0)): best = k
		body.add_child(ui.lbl("%s  %s%s" % [TAL_NM[k], "★".repeat(v), "☆".repeat(5 - v)], 16))
	var jobs: Array = s.TAL_OF.keys().filter(func(j): return s.TAL_OF[j] == best).map(func(j): return JOBS[j])
	body.add_child(ui.lbl("💡 Am besten als: %s (%s)" % [TAL_NM[best], ", ".join(jobs.slice(0, 3))], 15))
	var why := recruit_cost_ok()
	ui_row(body, "Anwerben (3 Essen)" + (("  – " + why) if why != "" else ""), "Kommt in deine Siedlung, danach gibst du einen Beruf", func(): ui.close_window(); recruit(s))
	ui_row(body, "Nicht jetzt", "", func(): ui.close_window())

