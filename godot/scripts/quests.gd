extends Node3D
## Aufträge (Web QT/qAct/qReward): Der Dorfälteste bietet zwei Aufträge an, einer läuft gleichzeitig. Lohn = Münzen, Vorräte, Beziehung zu seinem Dorf.
## Dazu die Gefangenen in den Banditenlagern (Web bcs/openCage): Wachen besiegen, Käfig öffnen, er schließt sich dir an.
## Gespeichert unter world.save_state()["qu"] (fehlt in alten Ständen → Standard).

const Pieces := preload("res://scripts/pieces.gd")
const UT := preload("res://scripts/ui_theme.gd")
const COIN := {"bring": 20, "hunt": 30, "band": 35, "free": 40, "exp": 25, "cap": 80, "gob": 40}
const BRING := {"wood": 15, "stone": 12, "hide": 4, "food": 12}
const CRAFT := {"ibar": [3, [8, 16]], "cloth": [3, [31]], "leather": [3, [32]], "brick": [8, [47]], "steel": [2, [48]]}   # Ware → [Menge, Werkstätten]: nur wenn du sie herstellen kannst
const CRAFT_COIN := 45
const REL := {"bring": 5, "exp": 5, "hunt": 8, "band": 8, "free": 10, "cap": 15, "gob": 10}   # Beziehung zum Dorf des Auftraggebers
const GOODS := {"wood": 15, "stone": 12, "ore": 6, "ration": 12, "hide": 4}
const BEASTS := ["wolf", "hoehlenwolf"]
const FOES := ["bandit", "soldat", "ritter", "berittener", "soeldner", "nordmann", "kraehe", "jarl", "herzog"]

var world
var q := {}            # laufender Auftrag: ty, p (Ort des Auftraggebers), dazu k/n (bringen), n/b (besiegen), id (Ziel)
var off := {}          # Ort → [Tag, zwei Angebote]; nicht gespeichert
var done_n := 0
var vis := {}          # besuchte Orte (id → true), für „Erkunde …“
var freed := {}        # Lager-Index → true
var cages := []        # je Lager: {npc, node, pos}
var _t := 0.0

func setup(w) -> void:
	world = w
	for i in world.creatures.camps.size(): _make_cage(i)

func _process(dt: float) -> void:
	_t += dt
	if _t < 1.0 or (world.title and world.title.mode != ""): return
	_t = 0.0
	var pp: Vector3 = world.player.global_position
	for o in _pois():
		if not vis.has(o[0]) and Vector2(o[1].x - pp.x, o[1].z - pp.z).length() < 40.0: vis[o[0]] = true
	if not q.is_empty() and q["ty"] != "bring" and is_done(): _reward()
	_marks()

# ---------------- Auftrag ----------------
func _kills(kinds: Array) -> int:
	return kinds.reduce(func(a, k): return a + int(world.creatures.kills.get(k, 0)), 0)

## Orte zum Erkunden: [id, Lage, Name]
func _pois() -> Array:
	var out := []
	for i in world.realm.places.size(): out.append(["p%d" % i, world.realm.places[i]["pos"], world.realm.places[i]["nm"]])
	for i in world.caves.caves.size(): out.append(["c%d" % i, world.caves.caves[i]["door"], "Höhle"])
	for i in world.goblins.camps.size(): out.append(["g%d" % i, world.goblins.camps[i]["pos"], "Goblin-Lager"])
	out.append(["ruin", world.story.ruin, "Alte Ruine"])
	if world.surv.owns("boat"): out.append(["nord", world.story.island, "Nordmänner-Insel"])
	return out

func _poi(id: String) -> Array:
	for o in _pois():
		if o[0] == id: return o
	return []

func _new(ty: String) -> Dictionary:
	match ty:
		"bring":
			var goods := BRING.keys() + CRAFT.keys().filter(func(c): return CRAFT[c][1].any(func(b): return world.build.find_any(b)))
			var k: String = goods.pick_random()
			return {"ty": ty, "k": k, "n": BRING[k] if BRING.has(k) else CRAFT[k][0]}
		"hunt": return {"ty": ty, "n": 2, "b": _kills(BEASTS)}
		"band": return {"ty": ty, "n": 3, "b": _kills(FOES)}
		"free":
			for i in cages.size():
				if not freed.has(i): return {"ty": ty, "id": i}
		"exp":
			var own := func(id: String) -> bool: return id.begins_with("p") and world.realm.places[int(id.substr(1))]["own"]
			var c := _pois().filter(func(o): return not vis.has(o[0]) and not own.call(o[0]))
			if not c.is_empty(): return {"ty": ty, "id": c.pick_random()[0]}
		"gob":
			var gc: Array = world.goblins.camps
			var l := range(gc.size()).filter(func(i): return gc[i]["cl"] < 0)
			if not l.is_empty(): return {"ty": ty, "id": l.pick_random()}
		"cap":
			for i in world.realm.places.size():
				var pl: Dictionary = world.realm.places[i]
				if pl["t"] == "f" and not pl["own"] and world.diplomacy.hostile(i): return {"ty": ty, "id": i}
	return {}

func _have(k: String) -> int:
	if k != "food": return world.surv.count(k)
	return world.research.FOODS.reduce(func(a, f): return a + world.surv.count(f), 0)

func _progress() -> int:
	match q["ty"]:
		"bring": return _have(q["k"])
		"hunt": return _kills(BEASTS) - int(q["b"])
		"band": return _kills(FOES) - int(q["b"])
	return 0

func is_done() -> bool: return _progress() >= int(q["n"]) if q.has("n") else _reached(q)

func _reached(e: Dictionary) -> bool:
	match e["ty"]:
		"free": return freed.has(int(e["id"]))
		"exp": return vis.has(e["id"])
		"gob": return world.goblins.camps[int(e["id"])]["cl"] >= 0
		"cap": return world.realm.places[int(e["id"])]["own"]
	return false

## Zwei verschiedene Aufträge, einen Tag lang dieselben (sonst könnte man durch Neuansprechen würfeln)
func offers(i: int) -> Array:
	var o: Array = off.get(i, [-1, []])
	if int(o[0]) != world.creatures.day or o[1].any(_reached):
		var l := []; var tys := COIN.keys(); tys.shuffle()
		for ty in tys:
			var e := _new(ty)
			if e.is_empty(): continue
			e["p"] = i; l.append(e)
			if l.size() == 2: break
		o = [world.creatures.day, l]; off[i] = o
	return o[1]

func text() -> String:
	if q.is_empty(): return ""
	return describe(q) + (" (%d/%d)" % [clampi(_progress(), 0, int(q["n"])), int(q["n"])] if q.has("n") else "")

func describe(e: Dictionary) -> String:
	match e["ty"]:
		"bring": return tr("Bring %d %s zu einem Dorfältesten") % [int(e["n"]), tr("Nahrung" if e["k"] == "food" else String(world.surv.NM[e["k"]]))]
		"hunt": return tr("Erlege 2 Raubtiere (Wölfe)")
		"band": return tr("Besiege 3 Banditen oder feindliche Wachen")
		"free": return tr("Befreie den Gefangenen im Banditenlager")
		"exp": return tr("Erkunde: %s") % tr(String(_poi(e["id"])[2]))
		"gob": return tr("Hebe das Goblin-Lager aus")
		"cap": return tr("Nimm die Festung %s ein") % world.realm.places[int(e["id"])]["nm"]
	return ""

func _coins(e: Dictionary) -> int: return CRAFT_COIN if e["ty"] == "bring" and CRAFT.has(e["k"]) else int(COIN[e["ty"]])

## Zielpunkt für Karte und Kompass, INF = keiner
func target() -> Vector3:
	if q.is_empty() or is_done(): return Vector3.INF
	match q["ty"]:
		"free": return cages[int(q["id"])]["pos"]
		"exp": return _poi(q["id"])[1]
		"gob": return world.goblins.camps[int(q["id"])]["pos"]
		"cap": return world.realm.places[int(q["id"])]["pos"]
	return Vector3.INF

func accept(npc, e: Dictionary) -> void:
	q = e; off.erase(int(e["p"]))
	if q.has("b"): q["b"] = _kills(BEASTS if q["ty"] == "hunt" else FOES)   # erst ab jetzt zählen
	world.sound.ui("ok")
	world.toast("%s: „%s.“ – Belohnung wartet!" % [npc.nm, text()])
	world.surv.save_game()

## Abbrechen kostet nichts, auch keine Beziehung
func cancel() -> void:
	q = {}; world.sound.ui("ok"); world.toast("Auftrag abgebrochen."); world.surv.save_game()

func hand_in() -> void:
	if q.is_empty() or q["ty"] != "bring" or not is_done(): return
	world.research.pay({q["k"]: int(q["n"])})
	_reward()

func _reward() -> void:
	var s = world.surv
	var c := _coins(q)
	var g: String = GOODS.keys().pick_random()
	s.add("coin", c, false); s.add(g, GOODS[g], false)
	var r := "+%d %s, +%d %s" % [c, tr("Münzen"), GOODS[g], tr(String(s.NM[g]))]
	var gear := ["bow", "sword", "arm", "torch"].filter(func(i): return not s.owns(i))
	if not gear.is_empty() and randf() < 0.3:
		s.give_tool(gear[0]); r += ", " + tr(String(s.NM.get(gear[0], gear[0]))) + "!"
	var pi := int(q.get("p", -1))   # Aufträge aus älteren Ständen kennen ihren Auftraggeber nicht
	if pi >= 0 and pi < world.realm.places.size() and not world.realm.places[pi]["own"]:
		var D = world.diplomacy
		D.rel[pi] = mini(100, int(D.rel.get(pi, 0)) + int(REL[q["ty"]]))
		r += " · " + tr("Beziehung zu %s: %d") % [world.realm.places[pi]["nm"], D.rel[pi]]
	q = {}; done_n += 1
	world.skills.gain("quest", 30)
	world.sound.ui("ok")
	world.toast(tr("Auftrag erfüllt! %s") % r)
	s.save_game()

# ---------------- Auftraggeber ----------------
## Dorfältester: der Vorsteher, in kleinen Welten der erste Bewohner. Arbeitsstädte und Festungen geben keine Aufträge.
func giver(pl: Dictionary) -> Variant:
	if pl["t"] != "v" or pl.has("work"): return null
	var ns: Array = pl["npcs"].filter(func(n): return is_instance_valid(n) and n.alive() and not n.trader and n.villager == pl["nm"])
	for n in ns:
		if String(n.nm).begins_with("Vorsteher"): return n
	return ns[0] if not ns.is_empty() else null

func is_giver(npc) -> bool:
	var pl = world.realm._place_of(npc)
	return pl != null and giver(pl) == npc

func state_text() -> String:
	if q.is_empty(): return "Auftrag annehmen"
	return "Auftrag abgeben" if q["ty"] == "bring" and is_done() else "Auftrag läuft"

func talk(npc, pl: Dictionary) -> void:
	var ui = world.ui
	var pi: int = world.realm.places.find(pl)
	var body: VBoxContainer = ui.window(tr("%s aus %s") % [npc.nm, pl["nm"]], "_person", 760.0,
		tr("Dorfältester") + ("" if pl["own"] else "  ·  " + tr("Beziehung %d") % int(world.diplomacy.rel.get(pi, 0))))
	if q.is_empty():
		for e in offers(pi):
			body.add_child(ui.card_row("_scroll", describe(e), tr("Lohn: %d Münzen, Vorräte, Beziehung +%d") % [_coins(e), REL[e["ty"]]], {}, "Annehmen", true,
				func(): ui.close_window(); accept(npc, e)))
	else:
		var st := state_text()
		body.add_child(ui.card_row("_scroll", st, text(), {}, "Abgeben" if st == "Auftrag abgeben" else "", true, func(): ui.close_window(); hand_in()))
		body.add_child(ui.card_row("_cancel", "Auftrag abbrechen", "Kostet nichts, danach kannst du einen anderen annehmen.", {}, "Abbrechen", true, func(): ui.close_window(); cancel()))
	if not pl["own"]:
		world.settlers.ui_row(body, "Schutzbrief anbieten (100 Münzen)", "Das Dorf schließt sich dir an – ab Titel Freiherr", func(): ui.close_window(); world.realm._charter(npc, pl))
	if String(npc.nm).begins_with("Vorsteher"): return
	if pl["own"]: world.settlers.ui_row(body, "Arbeit einteilen", "", func(): ui.close_window(); world.realm.res_menu(npc, pl))
	else: world.settlers.ui_row(body, "Abwerben (25 Münzen, ungesehen!)", "Zieht heimlich zu dir – sieht dich eine Dorfwache, misslingt es", func(): ui.close_window(); world.realm.poach(npc, pl))

## Schriftrolle über dem Kopf der Auftraggeber (Web qMark)
func _marks() -> void:
	for pl in world.realm.places:
		var g = giver(pl)
		if g == null or g.has_node("Auftrag"): continue
		var s := Sprite3D.new(); s.name = "Auftrag"; s.texture = UT.icon("_scroll")
		s.pixel_size = 0.42 / s.texture.get_width(); s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.position.y = 2.25; s.visibility_range_end = 45.0
		g.add_child(s)

# ---------------- Gefangene ----------------
func _make_cage(i: int) -> void:
	var cp: Vector3 = world.creatures.camps[i]["pos"]
	# Web: 5 m links, 4 m vor dem Feuer; dort steht hier ein Zelt → gleiche Entfernung auf der freien Seite
	var p := cp + Vector3(-1.0, 0, -6.3)
	for k in 8:
		if world.walkable(p): break
		p = cp + Vector3(-1.0, 0, -6.3).rotated(Vector3.UP, TAU * k / 8.0)
	p.y = world.h(p.x, p.z)
	var n := Node3D.new(); n.position = p; add_child(n)
	n.rotation.y = atan2(cp.x - p.x, cp.z - p.z)   # Tür zeigt zum Feuer
	var fix := Node3D.new(); n.add_child(fix)
	var door := Node3D.new(); door.name = "Tuer"; door.position = Vector3(-1.0, 0, 1.05); n.add_child(door)
	for x in [-1.05, 1.05]:
		for z in [-1.05, 1.05]: fix.add_child(Pieces._cyl(0.09, 3.1, "bark", Vector3(x, 0.85, z)))   # Pfosten 70 cm tief, damit am Hang nichts schwebt
	for y in [0.35, 2.2]:
		fix.add_child(Pieces._box(Vector3(2.1, 0.1, 0.1), "plank", Vector3(0, y, -1.05)))
		for x in [-1.05, 1.05]: fix.add_child(Pieces._box(Vector3(0.1, 0.1, 2.1), "plank", Vector3(x, y, 0)))
		door.add_child(Pieces._box(Vector3(1.9, 0.1, 0.08), "plank", Vector3(1.0, y, 0)))
	fix.add_child(Pieces._box(Vector3(2.1, 0.1, 0.1), "plank", Vector3(0, 2.36, 1.05)))
	for k in 5:
		var o := -0.7 + k * 0.35
		fix.add_child(Pieces._cyl(0.045, 2.2, "bark", Vector3(o, 1.2, -1.05)))
		for x in [-1.05, 1.05]: fix.add_child(Pieces._cyl(0.045, 2.2, "bark", Vector3(x, 1.2, o)))
		fix.add_child(Pieces._box(Vector3(0.12, 0.06, 2.3), "plank", Vector3(o, 2.42, 0)))
		door.add_child(Pieces._cyl(0.045, 2.1, "bark", Vector3(1.0 + o, 1.2, 0)))
	var Merge = load("res://scripts/merge.gd")
	Merge.merge(fix); Merge.merge(door)
	for m in n.find_children("*", "GeometryInstance3D", true, false): (m as GeometryInstance3D).visibility_range_end = 180.0
	var sb := StaticBody3D.new(); sb.name = "Koll"; n.add_child(sb)
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(2.2, 2.4, 2.2); cs.shape = bx; cs.position.y = 1.2; sb.add_child(cs)
	var S = world.settlers
	var male := randf() < 0.5
	var npc = S.spawn({"nm": (S.NAMES_M if male else S.NAMES_F).pick_random(), "male": male, "rec": false}, p)
	npc.villager = "_cap"; npc.wander_home = p; npc.yaw = n.rotation.y; npc.set_meta("cage", i)
	cages.append({"npc": npc, "node": n, "pos": p})

func _open_cage(i: int) -> void:
	var n: Node3D = cages[i]["node"]
	n.get_node("Tuer").rotation.y = -1.9
	n.get_node("Koll/" + String(n.get_node("Koll").get_child(0).name)).set_deferred("disabled", true)

func free_captive(npc) -> void:
	var i: int = npc.get_meta("cage")
	for c in world.creatures.list:
		if is_instance_valid(c) and c.alive() and c.spec.get("ai", "") == "hostile" and c.kind in FOES and c.position.distance_to(npc.position) < 16.0:
			return world.toast("Besiege zuerst die Banditen-Wachen!")
	freed[i] = true; _open_cage(i)
	npc.villager = ""; npc.wander_home = npc.position + (world.creatures.camps[i]["pos"] - npc.position) * 0.5
	if world.settlers.settlers().size() < world.settlers.capacity():
		npc.recruited = true; npc.set_job(0); npc.wander_home = world.settlers.base()
		world.toast("%s ist frei und schließt sich dir an!" % npc.nm)
	else: world.toast("%s ist frei! Baue mehr Unterkünfte, um ihn aufzunehmen." % npc.nm)
	world.sound.ui("ok")
	if not q.is_empty() and q["ty"] == "free" and is_done(): _reward()   # speichert mit
	else: world.surv.save_game()

# ---------------- Speichern ----------------
func save_state() -> Dictionary: return {"q": q, "n": done_n, "vis": vis.keys(), "fr": freed.keys()}

func load_state(d: Dictionary) -> void:
	q = d.get("q", {}); done_n = int(d.get("n", 0))
	for k in d.get("vis", []): vis[String(k)] = true
	for k in d.get("fr", []):
		var i := int(k)
		if i >= cages.size(): continue
		freed[i] = true; _open_cage(i)
		var npc = cages[i]["npc"]
		world.settlers.list.erase(npc); npc.queue_free()
	# Ziel gibt es in dieser Welt nicht (mehr) → Auftrag verfällt statt abzustürzen
	if not q.is_empty():
		var bad: bool = not COIN.has(q.get("ty", ""))
		match q.get("ty", ""):
			"free": bad = int(q["id"]) >= cages.size()
			"cap": bad = int(q["id"]) >= world.realm.places.size()
			"exp": bad = _poi(String(q["id"])).is_empty()
		if bad: q = {}
