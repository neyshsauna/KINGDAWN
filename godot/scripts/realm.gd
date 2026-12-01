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
const VNAMES := ["Sonnfeld", "Kaltenbach", "Eichenau", "Lindhof", "Birkenried"]
const FNAMES := ["Burg Rabenstein", "Feste Grauwall", "Burg Wolfseck"]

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
	var rng := RandomNumberGenerator.new(); rng.seed = 90210
	var spots := []
	for k in 4:
		var p := Vector3.INF
		for i in 200:
			var a := rng.randf() * TAU; var r := rng.randf_range(95.0, world.SIZE * 0.44)
			var q: Vector3 = world.HUT_POS + Vector3(cos(a) * r, 0, sin(a) * r)
			if absf(q.x) > world.SIZE * 0.44 or absf(q.z) > world.SIZE * 0.44: continue
			if not _flat_ok(q, 16.0): continue
			var far := true
			for o in spots:
				if o.distance_to(q) < 75.0: far = false
			for c in world.creatures.camps:
				if c["pos"].distance_to(q) < 50.0: far = false
			if far: p = q; break
		if p == Vector3.INF: continue
		p.y = world.h(p.x, p.z)
		spots.append(p)
		if k < 2: _make_village(p, VNAMES[k])
		else: _make_fortress(p, FNAMES[k - 2])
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
	for tx in [-9.0, 9.0]:
		var t: Node3D = Pieces.tower(); t.position = Vector3(tx, world.h(c.x + tx, c.z + 6) - c.y, 6.0); root.add_child(t)
		world.add_obstacle(c + Vector3(tx, 0, 6), 1.8)
	var flag := _flag(Color(0.7, 0.1, 0.1)); flag.position = Vector3(4, world.h(c.x + 4, c.z) - c.y, 2); root.add_child(flag); pl["flag"] = flag
	for i in 5:
		var g = world.creatures.spawn("soldat", c + Vector3(randf_range(-7, 7), 0, randf_range(-2, 9)))
		g.home = c; g.fortress = places.size()
		pl["guards"].append(g)
	var lord = world.creatures.spawn("ritter", c + Vector3(0, 0, 1.0))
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
	world.toast("%s ist erobert! +20 Ruhm, +60 Münzen. Die Festung zahlt dir jetzt Abgaben." % pl["nm"])

# ---------------- Handel ----------------
func trade_open(trader, extra := {}, sell_mult := 1.0) -> void:
	var ui = world.ui
	var pl = _place_of(trader)
	var f: float = 1.0 if pl == null or not pl["own"] else 0.85
	f /= sell_mult
	var panel := PanelContainer.new(); panel.add_theme_stylebox_override("panel", ui.box(Color(0.12, 0.085, 0.05, 0.96), ui.EDGE, 12, 3))
	panel.custom_minimum_size = Vector2(900, 560); ui.add_child(panel)
	var v := VBoxContainer.new(); panel.add_child(v)
	var head = ui.lbl("", 22, Color(1, 0.86, 0.55)); v.add_child(head)
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(870, 440); v.add_child(sc)
	var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 12); sc.add_child(g)
	var close := Button.new(); close.text = "Schließen"; close.custom_minimum_size = Vector2(200, 44); v.add_child(close)
	var fill := func(): pass
	fill = func():
		head.text = "%s  ·  Münzen: %d" % [trader.nm, world.surv.count("coin")]
		for ch in g.get_children(): ch.queue_free()
		# Sonderwaren (Handelsschiff)
		for k in extra:
			var pr: int = int(extra[k])
			g.add_child(ui.lbl("%s  (du hast %d)" % [world.surv.NM.get(k, k), world.surv.count(k)], 15, Color(0.7, 0.85, 1.0)))
			var xb := Button.new(); xb.text = "1 kaufen: %d M" % pr; xb.custom_minimum_size = Vector2(170, 36)
			xb.disabled = world.surv.count("coin") < pr
			xb.pressed.connect(func():
				world.surv.inv["coin"] -= pr
				if k in ["saddle", "boat"]: world.surv.give_tool(k)
				else: world.surv.add(k, 1, false)
				fill.call())
			g.add_child(xb); g.add_child(ui.lbl("Ware von weit her", 13, Color(0.7, 0.7, 0.6))); g.add_child(Control.new())
		# Nutztiere (für das Gehege)
		for kd in world.farm.KIND:
			var ik: String = world.farm.item(kd)
			var pr: int = int(round(world.farm.KIND[kd]["price"] * f))
			g.add_child(ui.lbl("%s  (du hast %d)" % [world.surv.NM.get(ik, ik), world.surv.count(ik)], 15, Color(0.75, 1.0, 0.7)))
			var ab := Button.new(); ab.text = "1 kaufen: %d M" % pr; ab.custom_minimum_size = Vector2(170, 36)
			ab.disabled = world.surv.count("coin") < pr
			ab.pressed.connect(func(): world.surv.inv["coin"] -= pr; world.surv.add(ik, 1, false); fill.call())
			g.add_child(ab)
			var hint = ui.lbl("→ ins Gehege setzen", 13, Color(0.7, 0.7, 0.6)); g.add_child(hint)
			g.add_child(Control.new())
		for k in TR:
			var buy: int = maxi(1, int(round(TR[k] * 1.2 * f)))
			var sell: int = maxi(1, int(round(TR[k] * 0.85 / f)))
			g.add_child(ui.lbl("%s  (du hast %d)" % [world.surv.NM.get(k, k), world.surv.count(k)], 15))
			var bb := Button.new(); bb.text = "5 kaufen: %d M" % (buy * 5); bb.custom_minimum_size = Vector2(170, 36)
			bb.disabled = world.surv.count("coin") < buy * 5
			bb.pressed.connect(func(): world.surv.inv["coin"] -= buy * 5; world.surv.add(k, 5, false); fill.call())
			g.add_child(bb)
			var sb := Button.new(); sb.text = "5 verkaufen: %d M" % (sell * 5); sb.custom_minimum_size = Vector2(170, 36)
			sb.disabled = world.surv.count(k) < 5
			sb.pressed.connect(func(): world.surv.inv[k] -= 5; world.surv.add("coin", sell * 5, false); fill.call())
			g.add_child(sb)
			g.add_child(Control.new())
		world.surv.changed.emit()
	fill.call()
	ui.open = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	panel.position = (ui.get_viewport().get_visible_rect().size - panel.custom_minimum_size) / 2.0
	close.pressed.connect(func(): panel.queue_free(); ui.open = false; ui._cap(true))
	ui.modal = panel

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
	var ui = world.ui
	var panel := PanelContainer.new(); panel.add_theme_stylebox_override("panel", ui.box(Color(0.14, 0.08, 0.06, 0.97), Color(0.9, 0.7, 0.3), 14, 3))
	panel.custom_minimum_size = Vector2(760, 0); ui.add_child(panel)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10); panel.add_child(v)
	v.add_child(ui.lbl("Hof halten  ·  Titel: %s  ·  Ruhm %d" % [TTL[rank], fame], 24, Color(1, 0.85, 0.45)))
	v.add_child(ui.lbl("Jeder Titel: +2 Siedlerplätze, +10 % Abgaben.  Einwohner: %d  ·  Besitz: %d Orte" % [pop(), own_n()], 15))
	if rank < 5:
		var nd := need(rank + 1)
		var ok := true
		for r in nd: ok = ok and r[1]
		v.add_child(ui.lbl("Nächster Titel – %s: %s" % [TTL[rank + 1], ", ".join(nd.map(func(r): return ("✓ " if r[1] else "✗ ") + r[0]))], 16))
		var b := Button.new(); b.text = "Krönung: %s werden" % TTL[rank + 1]; b.custom_minimum_size = Vector2(400, 48); b.disabled = not ok
		b.pressed.connect(func():
			rank += 1; fame += 5
			world.toast("Du bist jetzt %s! Fanfaren erklingen." % TTL[rank])
			panel.queue_free(); ui.open = false; ui._cap(true))
		v.add_child(b)
	var c := Button.new(); c.text = "Schließen"; c.custom_minimum_size = Vector2(200, 44)
	c.pressed.connect(func(): panel.queue_free(); ui.open = false; ui._cap(true)); v.add_child(c)
	ui.open = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; ui.modal = panel
	await get_tree().process_frame
	panel.position = (ui.get_viewport().get_visible_rect().size - panel.size) / 2.0

## Bittsteller vor dem Thron (Original EVS)
func petition(npc) -> void:
	var ui = world.ui
	var ev: Dictionary = npc.get_meta("ev")
	var panel := PanelContainer.new(); panel.add_theme_stylebox_override("panel", ui.box(Color(0.14, 0.1, 0.06, 0.97), Color(0.9, 0.75, 0.4), 14, 3))
	panel.custom_minimum_size = Vector2(760, 0); ui.add_child(panel)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10); panel.add_child(v)
	v.add_child(ui.lbl("Bittsteller: " + String(ev["t"]), 22, Color(1, 0.86, 0.5)))
	var d = ui.lbl(String(ev["d"]), 17); d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.custom_minimum_size.x = 720; v.add_child(d)
	for o in ev["o"]:
		var b := Button.new(); b.text = String(o[0]); b.custom_minimum_size = Vector2(700, 44)
		b.disabled = not _can_effect(o[1])
		b.pressed.connect(func():
			_effect(o[1]); world.toast(String(o[2]))
			panel.queue_free(); ui.open = false; ui._cap(true)
			world.settlers.list.erase(npc); npc.queue_free(); petitioner = null)
		v.add_child(b)
	ui.open = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; ui.modal = panel
	await get_tree().process_frame
	panel.position = (ui.get_viewport().get_visible_rect().size - panel.size) / 2.0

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
				var g = world.creatures.spawn("soldat", pl["pos"] + Vector3(randf_range(-4, 4), 0, 16 + randf_range(0, 4)))
				g.raid = true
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
