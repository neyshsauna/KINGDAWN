extends Node3D
## Aufträge (Web QT/qAct/qReward): Der Dorfälteste bietet zwei Aufträge an, einer läuft gleichzeitig. Lohn = Münzen, Vorräte, Beziehung zu seinem Dorf.
## Dazu die Gefangenen in den Banditenlagern (Web bcs/openCage): Wachen besiegen, Käfig öffnen, er schließt sich dir an.
## Gespeichert unter world.save_state()["qu"] (fehlt in alten Ständen → Standard).

const Pieces := preload("res://scripts/pieces.gd")
const UT := preload("res://scripts/ui_theme.gd")
const COIN := {"bring": 20, "hunt": 30, "band": 35, "free": 40, "exp": 25, "cap": 80, "gob": 40, "dieb": 25}
## Ab welcher Stufe es den Auftrag gibt (28.12., Wunsch des Besitzers): erst Waffe und leichte Aufträge, Lager später. Siehe stufe()
const AB := {"bring": 0, "exp": 0, "hunt": 1, "dieb": 1, "band": 2, "free": 3, "gob": 3, "cap": 3}
const WAFFEN := ["spear", "sword", "sword2", "sword3", "club", "gsword", "whammer", "bow", "xbow", "musket", "rifle", "repeat"]
const BRING := {"wood": 15, "stone": 12, "hide": 4, "food": 12}
const CRAFT := {"ibar": [3, [8, 16]], "cloth": [3, [31]], "leather": [3, [32]], "brick": [8, [47]], "steel": [2, [48]]}   # Ware → [Menge, Werkstätten]: nur wenn du sie herstellen kannst
const CRAFT_COIN := 45
const REL := {"bring": 5, "exp": 5, "hunt": 8, "band": 8, "free": 10, "cap": 15, "gob": 10, "dieb": 6}   # Beziehung zum Dorf des Auftraggebers
const GOODS := {"wood": 15, "stone": 12, "ore": 6, "ration": 12, "hide": 4}
const BEASTS := ["wolf", "hoehlenwolf", "polarwolf"]
const FOES := ["bandit", "dieb", "soldat", "ritter", "berittener", "soeldner", "nordmann", "kraehe", "jarl", "herzog"]

var world
var q := {}            # laufender Auftrag: ty, p (Ort des Auftraggebers), dazu k/n (bringen), n/b (besiegen), id (Ziel)
var off := {}          # Ort → [Tag, zwei Angebote]; nicht gespeichert
var done_n := 0
var kampf_n := 0       # erledigte Kampfaufträge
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
	if not q.is_empty() and q["ty"] == "dieb" and dieb(Vector3(q["x"], 0, q["z"]), "auftrag"): q["tot"] = true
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

## 0 ohne richtige Waffe · 1 Waffe: Wölfe, einzelner Dieb · 2 dazu Schild oder Rüstung und ein Kampfauftrag: Banditen · 3 Rüstung und drei Kampfaufträge: Lager, Festung
## Im Volk-Modus zählt die Waffe erst nach der Übung beim Waffenmeister.
func stufe() -> int:
	var s = world.surv; var W = world.laufbahn.weg
	if not WAFFEN.any(func(t): return s.owns(t)) or (W.laeuft() and W.st < W.MELDEN): return 0
	var ruest: bool = s.owns("arm") or s.owns("arm2")
	if kampf_n < 1 or not (ruest or s.owns("shield") or s.owns("shield2")): return 1
	return 3 if ruest and kampf_n >= 3 else 2

const HINWEIS := ["Gefährliche Aufträge bekommst du erst mit einer richtigen Waffe, zum Beispiel einem Speer.",
	"Gegen Banditen schicke ich dich erst mit Schild oder Rüstung und nach dem ersten Kampfauftrag.",
	"Lager und Festungen kommen später: mit Rüstung und drei erledigten Kampfaufträgen."]

func _new(ty: String) -> Dictionary:
	match ty:
		"bring":
			var goods := BRING.keys() + CRAFT.keys().filter(func(c): return CRAFT[c][1].any(func(b): return world.build.find_any(b)))
			if stufe() < 1: goods.erase("hide")   # Felle gibt es nur für Jäger
			var k: String = goods.pick_random()
			return {"ty": ty, "k": k, "n": BRING[k] if BRING.has(k) else CRAFT[k][0]}
		"hunt": return {"ty": ty, "n": 2, "b": _kills(BEASTS)}
		"dieb": return {"ty": ty}   # Versteck kommt bei der Annahme dazu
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
		"dieb": return e.get("tot", false)
	return false

## Zwei verschiedene Aufträge, einen Tag lang dieselben (sonst könnte man durch Neuansprechen würfeln)
func offers(i: int) -> Array:
	var o: Array = off.get(i, [-1, [], 0])
	if int(o[0]) != world.creatures.day or int(o[2]) != stufe() or o[1].any(_reached):
		var l := []; var sf := stufe(); var tys := COIN.keys().filter(func(t): return int(AB[t]) <= sf); tys.shuffle()
		for ty in tys:
			var e := _new(ty)
			if e.is_empty(): continue
			e["p"] = i; l.append(e)
			if l.size() == 2: break
		if l.size() == 1:   # nichts mehr zu erkunden: zweimal bringen, verschiedene Waren
			for k in 12:
				var e := _new("bring")
				if e["k"] != l[0].get("k", ""): e["p"] = i; l.append(e); break
		o = [world.creatures.day, l, sf]; off[i] = o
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
		"dieb": return tr("Stell einen einzelnen Dieb vor dem Dorf")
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
		"dieb": return Vector3(q["x"], world.h(q["x"], q["z"]), q["z"])
	return Vector3.INF

func accept(npc, e: Dictionary) -> void:
	q = e; off.erase(int(e["p"]))
	if q["ty"] == "dieb": var dp := dieb_ort(world.realm.places[int(q["p"])]); q["x"] = dp.x; q["z"] = dp.z
	if q.has("b"): q["b"] = _kills(BEASTS if q["ty"] == "hunt" else FOES)   # erst ab jetzt zählen
	world.sound.ui("ok")
	world.toast("%s: „%s.“ – Belohnung wartet!" % [npc.nm, text()])
	world.surv.save_game()

## Abbrechen kostet nichts, auch keine Beziehung
func cancel() -> void:
	q = {}; _dieb_weg("auftrag"); world.sound.ui("ok"); world.toast("Auftrag abgebrochen."); world.surv.save_game()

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
		world.laufbahn.auftrag(world.realm.places[pi])
		r += " · " + tr("Beziehung zu %s: %d") % [world.realm.places[pi]["nm"], D.rel[pi]]
	if int(AB[q["ty"]]) > 0: kampf_n += 1
	q = {}; done_n += 1
	world.skills.gain("quest", 30)
	world.sound.ui("ok")
	world.toast(tr("Auftrag erfüllt! %s") % r)
	s.save_game()

# ---------------- Einzelner Dieb ----------------
var _lager := {}       # wer → {"c": Dieb, "node": Beute am Boden}

## Versteck 45 bis 80 m vor dem Dorf (Stadt: bis 105 m): eben, trocken, nicht bei Lagern oder anderen Orten
func dieb_ort(pl: Dictionary) -> Vector3:
	var c: Vector3 = pl["pos"]; var best := c + Vector3(50, 0, 0); var bw := 1e9
	for k in 160:
		var q := c + Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * (maxf(45.0, float(pl.get("rad", 0.0)) + 24.0) + float(k % 36))
		var ok: bool = world.walkable(q)
		for j in 8: ok = ok and world.walkable(q + Vector3(cos(j * TAU / 8.0), 0, sin(j * TAU / 8.0)) * 2.0)
		if not ok: continue
		var w: float = absf(world.h(q.x, q.z) - c.y) * 2.0 + randf() * 4.0
		var g: Vector2 = world.ground_span(q.x - 1.6, q.z - 1.6, q.x + 1.6, q.z + 1.6); w += (g.y - g.x) * 10.0
		for dx in [-1, 0, 1]:   # Lichtung statt dichter Wald: man soll ihn sehen
			for dz in [-1, 0, 1]:
				for ti in world._tree_grid.get(Vector2i(floori(q.x / 8.0) + dx, floori(q.z / 8.0) + dz), []):
					if world.trees[ti]["alive"] and (world.trees[ti]["t"].origin as Vector3).distance_to(q) < 9.0: w += 4.0
		for cp in world.creatures.camps: if (cp["pos"] as Vector3).distance_to(q) < 45.0: w += 200.0
		for cp in world.goblins.camps: if (cp["pos"] as Vector3).distance_to(q) < 45.0: w += 200.0
		for o in world.realm.places: if o != pl and (o["pos"] as Vector3).distance_to(q) < 45.0: w += 200.0
		if w < bw: bw = w; best = q
	return best

## Stellt den Dieb hin, sobald man näher kommt (wird nicht gespeichert). true = besiegt
func dieb(p: Vector3, wer: String) -> bool:
	var d: float = Vector2(world.player.global_position.x - p.x, world.player.global_position.z - p.z).length()
	var e: Dictionary = _lager.get(wer, {})
	if not e.is_empty() and Vector2(e["p"].x - p.x, e["p"].z - p.z).length() > 1.0: _dieb_weg(wer); e = {}
	if e.is_empty():
		if d > 75.0: return false
		p.y = world.h(p.x, p.z)
		var n := Node3D.new(); add_child(n)
		for b in [["Bag", Vector3(1.3, 0, 0.2), 0.5], ["Bag", Vector3(1.0, 0, 0.9), 0.5], ["Crate_Wooden", Vector3(1.9, 0, 0.9), 0.7]]:   # gestohlenes Korn
			var fp: Vector3 = world.flacher_fleck(p + b[1], float(b[2]) * 0.5)
			if fp == Vector3.INF: continue
			var m: Node3D = Pieces.fit(Pieces.PR + String(b[0]) + ".gltf", b[2], b[2]); m.position = fp; n.add_child(m)
		var c = world.creatures.spawn("dieb", p); c.home = p
		_lager[wer] = {"c": c, "node": n, "p": p}
		return false
	var c = e["c"]
	if is_instance_valid(c) and c.alive(): return false
	if is_instance_valid(c) or d < 60.0:   # gefallen
		var alt: Node3D = e["node"]; get_tree().create_timer(60.0).timeout.connect(func(): if is_instance_valid(alt): alt.queue_free())
		_lager.erase(wer); return true
	_dieb_weg(wer); return false   # aus der Ferne aufgeräumt: kommt wieder

func _dieb_weg(wer: String) -> void:
	var e: Dictionary = _lager.get(wer, {}); _lager.erase(wer)
	if e.is_empty(): return
	if is_instance_valid(e["c"]): world.creatures.remove(e["c"])
	if is_instance_valid(e["node"]): e["node"].queue_free()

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
		if stufe() < 3: body.add_child(ui.lbl(HINWEIS[stufe()], 14, UT.TEXT_DIM))
	else:
		var st := state_text()
		body.add_child(ui.card_row("_scroll", st, text(), {}, "Abgeben" if st == "Auftrag abgeben" else "", true, func(): ui.close_window(); hand_in()))
		body.add_child(ui.card_row("_cancel", "Auftrag abbrechen", "Kostet nichts, danach kannst du einen anderen annehmen.", {}, "Abbrechen", true, func(): ui.close_window(); cancel()))
	world.arbeit.zeile(body, npc, pl)
	if world.laufbahn.eigener_ort(pl) and not pl["own"]: return   # im eigenen Reich gibt es nichts abzuwerben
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
	var spot: Vector3 = world.creatures.CAGE_SPOT
	var p := cp + spot
	for k in 8:
		if world.walkable(p): break
		p = cp + spot.rotated(Vector3.UP, TAU * k / 8.0)
	p.y = world.h(p.x, p.z)
	var n := Node3D.new(); n.position = p; add_child(n)
	n.rotation.y = snappedf(atan2(cp.x - p.x, cp.z - p.z), PI * 0.5)   # Tür zeigt zum Feuer
	var cm: Array = preload("res://scripts/vox_camp.gd").cage()
	var fix := MeshInstance3D.new(); fix.mesh = cm[0]; n.add_child(fix)
	var door := Node3D.new(); door.name = "Tuer"; door.position = Vector3(-1.0, 0, 1.05); n.add_child(door)
	var dm := MeshInstance3D.new(); dm.mesh = cm[1]; door.add_child(dm)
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
func save_state() -> Dictionary: return {"q": q, "n": done_n, "kf": kampf_n, "vis": vis.keys(), "fr": freed.keys()}

func load_state(d: Dictionary) -> void:
	q = d.get("q", {}); done_n = int(d.get("n", 0)); kampf_n = int(d.get("kf", done_n))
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
			"dieb": bad = not q.has("x")
			"free": bad = int(q["id"]) >= cages.size()
			"cap": bad = int(q["id"]) >= world.realm.places.size()
			"exp": bad = _poi(String(q["id"])).is_empty()
		if bad: q = {}
