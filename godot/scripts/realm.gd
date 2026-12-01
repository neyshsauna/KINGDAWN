extends Node3D
## Reich: Nachbardörfer (Händler, Schutzbrief), Festungen (erobern), Titel (Thron), Bittsteller, Belagerungen, Einkommen, Ruhm.
## Regeln und Texte nach Kingdawn 1.43 (TTL/TTQ, EVS, TR-Preise).

const House := preload("res://scripts/house.gd")
const Pieces := preload("res://scripts/pieces.gd")

const TTL := ["Anführer", "Häuptling", "Freiherr", "Graf", "Herzog", "König"]
## Händlerpreise (Original TR) in Münzen pro Stück
const TR := {"fish": 3, "cfish": 7, "cloth": 14, "leather": 16, "milk": 3, "wool": 5, "egg": 2, "wheat": 2, "flour": 4, "bread": 6, "carrot": 2,
	"potato": 2, "pumpkin": 6, "soup": 9, "roast": 12, "bone": 3, "wood": 2, "stone": 3, "ore": 6, "coal": 3, "ibar": 14, "gold": 12, "gbar": 35,
	"hide": 8, "honey": 4, "met": 7, "meat": 3, "cmeat": 5, "arw": 1, "berry": 1}
## Wappenfarben der Festungen (Wappenröcke, Schilde): Krapprot, Waidblau, Grün, Schwarz-Gold
const HERALD := [Color(0.55, 0.12, 0.1), Color(0.18, 0.28, 0.55), Color(0.2, 0.38, 0.2), Color(0.14, 0.13, 0.12)]
const VNAMES := ["Sonnfeld", "Kaltenbach", "Eichenau", "Lindhof", "Birkenried", "Mühlbach", "Tannwald", "Hohenau", "Wiesental", "Erlenbrunn", "Steinfurt", "Moosbach"]
const FNAMES := ["Burg Rabenstein", "Feste Grauwall", "Burg Wolfseck", "Burg Falkenhorst", "Feste Eisenhang", "Burg Drachenfels", "Feste Schwarzwasser"]

var world
var places: Array = []      # {t:"v"|"f", nm, pos, own, node, guards[], ...}
var rank := 0
var fame := 0
var EVS: Array = []
var _inc_t := 0.0
var _pet_t := 120.0
var _siege_t := 0.0
var _warn: Dictionary = {}
var petitioner = null

func setup(w) -> void:
	world = w
	EVS = JSON.parse_string(FileAccess.get_file_as_string("res://data/original_forschung.json"))["EVS"]
	var rng := RandomNumberGenerator.new(); rng.seed = 90210 + world.world_seed
	var spots := []
	for k in 4:
		var p := Vector3.INF
		for i in 800:
			var a := rng.randf() * TAU; var r := rng.randf_range(95.0 if i < 400 else 70.0, world.SIZE * 0.44 if i < 400 else world.SIZE * 0.6)
			var q: Vector3 = world.HUT_POS + Vector3(cos(a) * r, 0, sin(a) * r)
			if absf(q.x) > world.SIZE * 0.44 or absf(q.z) > world.SIZE * 0.44: continue
			if world.in_lake(q, 25.0) or not _flat_ok(q, 16.0): continue
			var far := true
			for o in spots:
				if o.distance_to(q) < 75.0: far = false
			for c in world.creatures.camps:
				if c["pos"].distance_to(q) < 50.0: far = false
			if far: p = q; break
		if p == Vector3.INF: continue
		p.y = world.h(p.x, p.z)
		spots.append(p)
		# alte Welt: feste Namen; Zufallswelt: Namen gemischt
		var vi: int = k if world.world_seed == 0 else (k * 5 + world.world_seed) % VNAMES.size()
		var fi: int = k - 2 if world.world_seed == 0 else ((k - 2) * 3 + world.world_seed) % FNAMES.size()
		if k < 2: _make_village(p, VNAMES[vi])
		else: _make_fortress(p, FNAMES[fi])
	# Zusammenfassen + Sichtweite: ferne Orte nicht zeichnen (Leistung, v. a. Handy/Tablet)
	for pl in places:
		pl["flag"].set_meta("nomerge", true)
		load("res://scripts/merge.gd").merge(pl["node"])
		for m in pl["node"].find_children("*", "GeometryInstance3D", true, false):
			(m as GeometryInstance3D).visibility_range_end = 210.0
			(m as GeometryInstance3D).visibility_range_end_margin = 10.0

func set_view(r: float) -> void:
	for pl in places:
		for m in pl["node"].find_children("*", "GeometryInstance3D", true, false):
			(m as GeometryInstance3D).visibility_range_end = r

func _flat_ok(p: Vector3, r: float) -> bool:
	var hs := []
	for a in 8:
		var q := p + Vector3(cos(a * TAU / 8.0), 0, sin(a * TAU / 8.0)) * r
		var hy: float = world.h(q.x, q.z)
		if hy < world.WATER_H + 0.4: return false
		hs.append(hy)
	return hs.max() - hs.min() < 4.5

# ---------------- Dörfer ----------------
func _make_village(c: Vector3, nm: String) -> void:
	world.clear_area(c, 20.0)
	var root := Node3D.new(); add_child(root); root.position = c
	var pl := {"t": "v", "nm": nm, "pos": c, "own": false, "node": root, "npcs": [], "rel": 50}
	var houses := [[Vector3(-9, 0, -6), 0.6, 4, 4], [Vector3(8, 0, -8), -0.5, 4, 6], [Vector3(-10, 0, 7), 2.4, 4, 4], [Vector3(10, 0, 6), -2.2, 6, 6]]
	for hd in houses:
		var lp: Vector3 = hd[0]
		var gp := c + lp
		var h: Node3D = House.make(hd[2], hd[3], "plaster" if hd[2] == 4 else "brick", "wohnen")
		var top := -1e9
		for o in [Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2)]:
			top = maxf(top, world.h(gp.x + o.x, gp.z + o.y))
		h.position = Vector3(lp.x, top + 0.08 - c.y, lp.z); h.rotation.y = hd[1]
		root.add_child(h)
		var dc := Vector3(-hd[2] * 0.5 + 1.3, 0, hd[3] * 0.5 + 1.0).rotated(Vector3.UP, hd[1])
		h.add_ramp(top + 0.08 - world.h(gp.x + dc.x, gp.z + dc.z))
		world.add_obstacle(gp, maxf(hd[2], hd[3]) * 0.55 + 0.4)
		world.no_grass(gp, Vector2(hd[2] * 0.5 + 0.5, hd[3] * 0.5 + 0.5), hd[1])
	var well: Node3D = Pieces.well(); well.position = Vector3(0, world.h(c.x, c.z) - c.y, 0); root.add_child(well)
	world.add_obstacle(c, 1.1)
	var stall: Node3D = Pieces.fit(Pieces.PR + "Stall_Empty.gltf", 1.84, 0.93)
	var sp := c + Vector3(3.5, 0, 3.0); stall.position = Vector3(3.5, world.h(sp.x, sp.z) - c.y, 3.0); stall.rotation.y = -0.6; root.add_child(stall)
	for fz in [-14.0, 14.0]:
		var fp := c + Vector3(0, 0, fz)
		var f: Node3D = Pieces.field(); f.position = Vector3(0, world.h(fp.x, fp.z) - c.y + 0.02, fz); root.add_child(f)
		Pieces.field_crops(f, ["wheat", "carrot"][int(fz > 0)], 3)
	# Fahne
	var flag := _flag(Color(0.2, 0.35, 0.7)); flag.position = Vector3(-2.5, world.h(c.x - 2.5, c.z) - c.y, -1.5); root.add_child(flag); pl["flag"] = flag
	# Bewohner + Händler
	for i in 5:
		var male := randf() < 0.5
		var s = world.settlers.spawn({"nm": (world.settlers.NAMES_M if male else world.settlers.NAMES_F).pick_random(), "male": male, "rec": false}, c + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)))
		s.villager = nm; s.wander_home = c
		pl["npcs"].append(s)
	var tr = world.settlers.spawn({"nm": "Händler " + ["Jakob", "Fugger", "Hanse"].pick_random(), "male": true, "rec": false, "look": {"male": true, "hair": "SimpleParted", "hair_color": "grau", "role": "gelehrter"}}, sp + Vector3(0.0, 0, 1.4))
	tr.villager = nm; tr.trader = true; tr.wander_home = sp + Vector3(0.6, 0, 1.4)
	pl["npcs"].append(tr)
	places.append(pl)

func _flag(col: Color) -> Node3D:
	var n := Node3D.new()
	var pole := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.05; c.bottom_radius = 0.06; c.height = 5.0
	var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.4, 0.3, 0.2); c.material = wm; pole.mesh = c; pole.position.y = 2.5; n.add_child(pole)
	var cloth := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(1.2, 0.8, 0.03)
	var cm := StandardMaterial3D.new(); cm.albedo_color = col; b.material = cm; cloth.mesh = b; cloth.name = "Tuch"
	cloth.position = Vector3(0.62, 4.5, 0); n.add_child(cloth)
	return n

func _set_flag(pl: Dictionary, col: Color) -> void:
	var t: MeshInstance3D = pl["flag"].get_node("Tuch")
	var m := StandardMaterial3D.new(); m.albedo_color = col; t.material_override = m

# ---------------- Festungen ----------------
func _make_fortress(c: Vector3, nm: String) -> void:
	world.clear_area(c, 20.0)
	var root := Node3D.new(); add_child(root); root.position = c
	var pl := {"t": "f", "nm": nm, "pos": c, "own": false, "node": root, "guards": []}
	var R := 15.0
	var n := 24
	for i in n:
		if i == 0: continue   # Toröffnung nach Süden
		var a := TAU * i / n + PI * 0.5
		var lp := Vector3(cos(a) * R, 0, sin(a) * R)
		var gp := c + lp
		var seg: Node3D = Pieces.palisade(); seg.position = Vector3(lp.x, world.h(gp.x, gp.z) - c.y - 0.1, lp.z); seg.rotation.y = -a + PI * 0.5
		root.add_child(seg)
		var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(4.0, 3.0, 0.5); cs.shape = bs; cs.position.y = 1.5
		sb.add_child(cs); seg.add_child(sb)
		world.add_obstacle(gp, 1.9)
	var keep: Node3D = House.make(6, 6, "brick", "taverne")
	var top := -1e9
	for o in [Vector2(-3, -3), Vector2(3, -3), Vector2(-3, 3), Vector2(3, 3)]:
		top = maxf(top, world.h(c.x + o.x, c.z - 5 + o.y))
	keep.position = Vector3(0, top + 0.08 - c.y, -5.0); keep.rotation.y = PI; root.add_child(keep)
	world.add_obstacle(c + Vector3(0, 0, -5), 3.9)
	world.no_grass(c + Vector3(0, 0, -5), Vector2(4.2, 4.2))
	for tx in [-9.0, 9.0]:
		var t: Node3D = Pieces.tower(); t.position = Vector3(tx, world.h(c.x + tx, c.z + 6) - c.y, 6.0); root.add_child(t)
		world.add_obstacle(c + Vector3(tx, 0, 6), 1.8)
	var flag := _flag(Color(0.7, 0.1, 0.1)); flag.position = Vector3(4, world.h(c.x + 4, c.z) - c.y, 2); root.add_child(flag); pl["flag"] = flag
	for i in 5:
		var g = world.creatures.spawn("soldat", c + Vector3(randf_range(-7, 7), 0, randf_range(-2, 9)), {"herald": HERALD[places.size() % HERALD.size()]})
		g.home = c; g.fortress = places.size()
		pl["guards"].append(g)
	var lord = world.creatures.spawn("ritter", c + Vector3(0, 0, 1.0), {"herald": HERALD[places.size() % HERALD.size()]})
	# Ritter zu Pferd reitet Streife um die Festung
	var rp: Vector3 = c + Vector3(0, 0, 22); rp.y = world.h(rp.x, rp.z)
	var rider = world.creatures.spawn("berittener", rp, {"herald": HERALD[places.size() % HERALD.size()]})
	rider.home = c; rider.fortress = places.size()
	pl["guards"].append(rider)
	lord.home = c; lord.fortress = places.size()
	pl["guards"].append(lord)
	places.append(pl)

## Festungswache gefallen → erobert, wenn keine mehr steht
func guard_died(c) -> void:
	if c.fortress < 0 or c.fortress >= places.size(): return
	var pl: Dictionary = places[c.fortress]
	if pl["own"]: return
	for g in pl["guards"]:
		if is_instance_valid(g) and g.alive(): return
	_conquer(pl)

func _conquer(pl: Dictionary) -> void:
	pl["own"] = true
	_set_flag(pl, Color(0.15, 0.35, 0.75))
	fame += 20
	world.surv.add("coin", 60)
	world.toast("+20 Ruhm, +60 Münzen. Die Festung zahlt dir jetzt Abgaben.")
	world.ui.banner("%s erobert" % pl["nm"], "Die Festung gehört jetzt dir.", "_swords")

# ---------------- Handel ----------------
func trade_open(trader, extra := {}, sell_mult := 1.0) -> void:
	var ui = world.ui; var UT = ui.UT
	var pl = _place_of(trader)
	var f: float = 1.0 if pl == null or not pl["own"] else 0.85
	f /= sell_mult
	var body: VBoxContainer = ui.window(String(trader.nm), "_anchor" if not extra.is_empty() else "_scales", 980.0, "", 470.0)
	var fill := func(): pass
	var row := func(k: String, note: String, acts: Array) -> void:
		var pc := PanelContainer.new(); pc.theme_type_variation = "Card"; body.add_child(pc)
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 14); pc.add_child(h)
		h.add_child(ui.item_slot(k, 1, 54.0))
		var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 0); v.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(v)
		var nl = ui.lbl(world.surv.NM.get(k, k), 17); nl.add_theme_font_override("font", UT.font_bold()); v.add_child(nl)
		v.add_child(ui.lbl(("Im Besitz: %d" % world.surv.count(k)) + ("   ·   " + note if note != "" else ""), 14, UT.TEXT_DIM))
		for a in acts:
			var bt := Button.new(); bt.text = a[0]; bt.icon = UT.icon("_coin"); bt.add_theme_constant_override("icon_max_width", 20)
			bt.custom_minimum_size = Vector2(178, 42); bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER; bt.disabled = not a[1]
			if a.size() > 3 and a[3]: bt.theme_type_variation = "PrimaryButton"
			bt.pressed.connect(func():
				a[2].call()
				if world.sound: world.sound.play("coin")
				fill.call())
			h.add_child(bt)
	fill = func():
		ui.set_window_sub("Deine Münzen: %d" % world.surv.count("coin"))
		for ch in body.get_children(): ch.queue_free()
		var coins: int = world.surv.count("coin")
		if not extra.is_empty():
			body.add_child(ui._section("Waren von weit her", "nur auf dem Handelsschiff"))
			for k in extra:
				var pr: int = int(extra[k])
				var cb := func():
					world.surv.inv["coin"] -= pr
					if k in ["saddle", "boat"]: world.surv.give_tool(k)
					else: world.surv.add(k, 1, false)
				row.call(k, "", [["1 kaufen · %d" % pr, coins >= pr, cb, true]])
		body.add_child(ui._section("Nutztiere", "kommen ins Gehege"))
		for kd in world.farm.KIND:
			var ik: String = world.farm.item(kd)
			var pr: int = int(round(world.farm.KIND[kd]["price"] * f))
			row.call(ik, "", [["1 kaufen · %d" % pr, coins >= pr, func(): world.surv.inv["coin"] -= pr; world.surv.add(ik, 1, false)]])
		body.add_child(ui._section("Waren", "je 5 Stück" + ("  ·  Rabatt in deinem Dorf" if f < 1.0 else "")))
		for k in TR:
			var buy: int = maxi(1, int(round(TR[k] * 1.2 * f)))
			var sell: int = maxi(1, int(round(TR[k] * 0.85 / f)))
			row.call(k, "", [["Kaufen · %d" % (buy * 5), coins >= buy * 5, func(): world.surv.inv["coin"] -= buy * 5; world.surv.add(k, 5, false)],
				["Verkaufen · %d" % (sell * 5), world.surv.count(k) >= 5, func(): world.surv.inv[k] -= 5; world.surv.add("coin", sell * 5, false)]])
		world.surv.changed.emit()
	fill.call()

func _place_of(npc) -> Variant:
	for pl in places:
		if pl["t"] == "v" and pl["nm"] == npc.villager: return pl
	return null

## Dorfbewohner ansprechen: Schutzbrief anbieten (Dorf schließt sich dir an)
func villager_talk(npc) -> void:
	var pl = _place_of(npc)
	if pl == null: return
	if pl["own"]: return world.toast("%s: „Gott schütze unseren Herrn!“" % npc.nm)
	if rank < 2: return world.toast("%s: „Wir zahlen nur einem Freiherrn Abgaben.“ (Titel am Thron erlangen)" % npc.nm)
	if world.surv.count("coin") < 100: return world.toast("%s: „Ein Schutzbrief kostet 100 Münzen, Herr.“" % npc.nm)
	world.surv.inv["coin"] -= 100; world.surv.changed.emit()
	pl["own"] = true; _set_flag(pl, Color(0.15, 0.35, 0.75)); fame += 10
	world.toast("%s steht jetzt unter deinem Schutz! +10 Ruhm, Abgaben jede Minute." % pl["nm"])

# ---------------- Titel & Hof ----------------
func pop() -> int:
	var n: int = world.settlers.settlers().size()
	for pl in places:
		if pl["own"] and pl["t"] == "v": n += pl["npcs"].size()
	return n

func own_n() -> int: return places.filter(func(p): return p["own"]).size()
func own_f() -> int: return places.filter(func(p): return p["own"] and p["t"] == "f").size()

func need(r: int) -> Array:
	var st: int = world.settlers.stage
	match r:
		1: return [["3 Siedler", world.settlers.settlers().size() >= 3], ["Thron", world.build.find_any(35)]]
		2: return [["Stufe Dorf", st >= 2], ["8 Einwohner", pop() >= 8], ["15 Ruhm", fame >= 15]]
		3: return [["eroberte Siedlung", own_n() >= 1], ["15 Einwohner", pop() >= 15], ["45 Ruhm", fame >= 45]]
		4: return [["eigene Festung", own_f() >= 1], ["Stufe Kleinstadt", st >= 3], ["25 Einwohner", pop() >= 25], ["90 Ruhm", fame >= 90]]
		5: return [["2 Festungen", own_f() >= 2], ["Stufe Stadt", st >= 4], ["35 Einwohner", pop() >= 35], ["160 Ruhm", fame >= 160]]
	return []

func court() -> void:
	var ui = world.ui; var UT = ui.UT
	var body: VBoxContainer = ui.window("Hof halten", "_crown", 780.0, "Titel: %s   ·   Ruhm %d" % [TTL[rank], fame])
	var stats := HBoxContainer.new(); stats.add_theme_constant_override("separation", 10); body.add_child(stats)
	for st in [["_person", "Einwohner", str(pop())], ["_realm", "Besitz", "%d Orte" % own_n()], ["_trophy", "Ruhm", str(fame)]]:
		var pc := PanelContainer.new(); pc.theme_type_variation = "Card"; pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; stats.add_child(pc)
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); pc.add_child(h)
		h.add_child(ui.icon_rect(st[0], 34))
		var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 0); h.add_child(v)
		v.add_child(ui.lbl(st[1], 13, UT.TEXT_DIM)); var n = ui.lbl(st[2], 20); n.add_theme_font_override("font", UT.font_bold()); v.add_child(n)
	body.add_child(ui.lbl("Jeder Titel bringt +2 Siedlerplätze und +10 % Abgaben.", 15, UT.TEXT_DIM))
	if rank >= 5:
		body.add_child(UT.title_label("Du trägst die höchste Krone des Tals.", 22)); return
	var nd := need(rank + 1)
	var ok := true
	for r in nd: ok = ok and r[1]
	body.add_child(ui._section("Nächster Titel: %s" % TTL[rank + 1], ""))
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 8); body.add_child(g)
	for r in nd:
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); h.custom_minimum_size.x = 340; g.add_child(h)
		h.add_child(ui.icon_rect("_check" if r[1] else "_lock", 24))
		h.add_child(ui.lbl(r[0], 16, UT.TEXT if r[1] else UT.TEXT_DIM))
	var b: Button = UT.icon_button("Krönung: %s werden" % TTL[rank + 1], "_crown", true); b.custom_minimum_size = Vector2(0, 54); b.disabled = not ok
	b.pressed.connect(func():
		rank += 1; fame += 5
		ui.close_window()
		ui.banner(TTL[rank], "Fanfaren erklingen – das Tal huldigt dir.", "_crown"))
	body.add_child(b)

## Bittsteller vor dem Thron (Original EVS)
func petition(npc) -> void:
	var ui = world.ui; var UT = ui.UT
	var ev: Dictionary = npc.get_meta("ev")
	var body: VBoxContainer = ui.window(String(ev["t"]), "_scroll", 780.0, "Ein Bittsteller tritt vor deinen Thron", 0.0, false)
	var d = ui.lbl(String(ev["d"]), 18); d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.custom_minimum_size.x = 700; body.add_child(d)
	body.add_child(ui._section("Dein Urteil", ""))
	for o in ev["o"]:
		var b := Button.new(); b.text = String(o[0]); b.custom_minimum_size = Vector2(0, 48)
		b.disabled = not _can_effect(o[1])
		b.pressed.connect(func():
			_effect(o[1]); world.toast(String(o[2]))
			ui.close_window()
			world.settlers.list.erase(npc); npc.queue_free(); petitioner = null)
		body.add_child(b)

const EFF_KEY := {"coin": "coin", "wood": "wood", "stone": "stone"}
func _can_effect(e: Dictionary) -> bool:
	for k in e:
		var v := int(e[k])
		if v >= 0: continue
		if k == "food" and world.research.can_pay({"food": -v}) == false: return false
		if EFF_KEY.has(k) and world.surv.count(EFF_KEY[k]) < -v: return false
	return true

func _effect(e: Dictionary) -> void:
	for k in e:
		var v := int(e[k])
		match k:
			"food":
				if v < 0: world.research.pay({"food": -v})
				else: world.surv.add("ration", v)
			"coin", "wood", "stone":
				if v < 0: world.surv.inv[k] = world.surv.count(k) + v
				else: world.surv.add(k, v)
			"fm": fame = maxi(0, fame + v)
			"md": world.settlers.court_mood += v
	world.surv.changed.emit()

# ---------------- Laufzeit ----------------
func _process(dt: float) -> void:
	_inc_t += dt
	if _inc_t >= 60.0:
		_inc_t = 0.0
		var inc := 0
		for pl in places:
			if pl["own"]: inc += 12 if pl["t"] == "f" else 5
		inc = int(inc * (1.0 + rank * 0.1) * (2.0 if world.research.has("gov") else 1.0))
		if inc > 0: world.surv.add("coin", inc)
	# Bittsteller (mit Thron, ab 2 Siedlern)
	_pet_t -= dt
	if _pet_t <= 0.0:
		_pet_t = randf_range(90.0, 270.0)
		var thr = world.settlers.find_piece(35)
		if thr and petitioner == null and world.settlers.settlers().size() >= 2:
			var ev: Dictionary = EVS.pick_random()
			var p: Vector3 = thr["pos"] + Vector3(0, 0, 2.2).rotated(Vector3.UP, thr["rot"])
			petitioner = world.settlers.spawn({"nm": "Bittsteller", "male": randf() < 0.6, "rec": false}, p)
			petitioner.villager = "_pet"; petitioner.wander_home = p
			petitioner.set_meta("ev", ev)
			world.toast("Ein Bittsteller wartet vor deinem Thron: „%s“" % String(ev["t"]))
	_sieges(dt)

## Belagerung: ab Tag 7, mit ≥4 Siedlern und ≥8 Bauteilen; 60 s Vorwarnung (Original Anfängerschutz)
func _sieges(dt: float) -> void:
	_siege_t += dt
	if not _warn.is_empty():
		_warn["t"] -= dt
		if _warn["t"] <= 0.0:
			var pl: Dictionary = _warn["pl"]
			var n: int = mini(3 + world.creatures.day / 3, 8)
			for i in n:
				var g = world.creatures.spawn("soldat", pl["pos"] + Vector3(randf_range(-4, 4), 0, 16 + randf_range(0, 4)), {"herald": HERALD[places.find(pl) % HERALD.size()]})
				g.raid = true
			# ab Tag 10: Katapult vor der Siedlung, dazu ein Ritter zu Pferd
			var base: Vector3 = world.settlers.base()
			var dir: Vector3 = (pl["pos"] - base); dir.y = 0; dir = dir.normalized()
			if world.creatures.day >= 10:
				var cp: Vector3 = base + dir * 42.0
				for k in 8:
					if world.walkable(cp): break
					cp = base + dir.rotated(Vector3.UP, (k + 1) * 0.4 * (1 if k % 2 == 0 else -1)) * 42.0
				cp.y = world.h(cp.x, cp.z)
				var cat = world.creatures.spawn("katapult", cp)
				cat.yaw = atan2(base.x - cp.x, base.z - cp.z) + PI; cat.rotation.y = cat.yaw
				world.toast("Ein Katapult wird vor deiner Siedlung aufgebaut – zerstöre es!")
			var rider = world.creatures.spawn("berittener", pl["pos"] + Vector3(0, 0, 20), {"herald": HERALD[places.find(pl) % HERALD.size()]})
			rider.raid = true
			world.toast("Die Truppen von %s greifen an!" % pl["nm"])
			if world.diplomacy: world.diplomacy.siege_help()
			_warn = {}
		return
	if _siege_t < 600.0: return
	_siege_t = 0.0
	if world.creatures.day < 7 or world.settlers.settlers().size() < 4 or world.build.placed.size() < 8: return
	var enemies := places.filter(func(p): return p["t"] == "f" and not p["own"] and (world.diplomacy == null or world.diplomacy.hostile(places.find(p))))
	if enemies.is_empty(): return
	warn_attack(enemies.pick_random())

func warn_attack(pl: Dictionary) -> void:
	if not _warn.is_empty(): return
	_warn = {"pl": pl, "t": 60.0}
	world.toast("Späher melden: %s schickt Truppen gegen dich! Angriff in 60 Sekunden – stell Wachen auf!" % pl["nm"])

# ---------------- Speichern ----------------
func save_state() -> Dictionary:
	return {"rank": rank, "fame": fame, "own": places.map(func(p): return p["own"])}

func load_state(d: Dictionary) -> void:
	rank = int(d.get("rank", 0)); fame = int(d.get("fame", 0))
	var o: Array = d.get("own", [])
	for i in mini(o.size(), places.size()):
		if o[i]:
			places[i]["own"] = true; _set_flag(places[i], Color(0.15, 0.35, 0.75))
			for g in places[i].get("guards", []):
				if is_instance_valid(g): world.creatures.remove(g)
