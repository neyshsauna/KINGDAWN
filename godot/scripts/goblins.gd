extends Node
## Goblin-Lager (Web GCS/gcSpawn/gcDone/gcTick): Häuptling und Bande mit Truhe, weit weg von Start und Orten.
## Nächtliche Überfälle kommen aus dem nächsten besetzten Lager. Alle leer = Ruhe, nach 10 Tagen zieht eine neue Bande ein.
## Gespeichert unter world.save_state()["gob"] (fehlt in alten Ständen → alle Lager besetzt).

const BACK := 10          # Tage, bis eine neue Bande kommt
const COINS := 40

var world
var camps := []           # je Lager: pos, node, chest (Lage), cl (Tag des Aushebens, −1 = besetzt), open (Truhe geleert), up (Bande steht)
var _t := 0.0

func setup(w) -> void:
	world = w
	var C = world.creatures
	C.rng_fixed.seed = 911 + world.world_seed   # feste Lage je Welt
	var want := roundi(2.0 * sqrt(world.area_f()))   # normal 3, riesig 5
	var old: Array = world.gob_pos   # gespeicherte Lage: sonst verschieben sich Lager, wenn der Spieler inzwischen Boden geebnet hat
	for q in old: _add(C, Vector3(float(q[0]), 0, float(q[1])))
	for i in (0 if not old.is_empty() else 1500):
		if camps.size() >= want: break
		var p: Vector3 = C._rand_spot(90.0, world.SIZE * 0.46, world.HUT_POS, 1, true)
		if p == Vector3.INF or not _ok(p): continue
		_add(C, p)

func _add(C, p: Vector3) -> void:
	p = C.level_camp(p)
	var node: Node3D = C._camp_props(p, true)
	camps.append({"pos": p, "node": node, "chest": node.get_meta("chest"), "cl": -1, "open": false, "up": false})

func _ok(p: Vector3) -> bool:
	var near := func(q: Vector3, d: float) -> bool: return Vector2(q.x - p.x, q.z - p.z).length() < d
	return world.realm._flat_ok(p, 9.0, 3.5) \
		and not world.realm.places.any(func(o): return near.call(o["pos"], 85.0 if o["t"] == "f" else 60.0)) \
		and not world.creatures.camps.any(func(o): return near.call(o["pos"], 45.0)) \
		and not world.caves.caves.any(func(o): return near.call(o["door"], 30.0)) \
		and not near.call(world.story.ruin, 35.0) \
		and not camps.any(func(o): return near.call(o["pos"], 90.0))

func _process(dt: float) -> void:
	_t += dt
	if _t < 2.0 or (world.title and world.title.mode != ""): return
	_t = 0.0
	for i in camps.size():
		var c: Dictionary = camps[i]
		if c["up"]: continue
		if c["cl"] >= 0:
			if world.creatures.day - c["cl"] < BACK or not world.is_day(): continue
			var pp: Vector3 = world.player.global_position
			if pp.distance_to(c["pos"]) < 60.0 or _built(c["pos"]): continue   # nicht vor deiner Nase, nicht in deiner Siedlung
			c["cl"] = -1; c["open"] = false
			world.toast("Goblins haben ein verlassenes Lager neu besetzt!")
		_spawn(i)

func _built(p: Vector3) -> bool:
	return world.build.placed.any(func(b): return Vector2(b["pos"].x - p.x, b["pos"].z - p.z).length() < 25.0)

func _spawn(i: int) -> void:
	var c: Dictionary = camps[i]; c["up"] = true
	var n: int = 4 + mini(3, world.creatures.day / 8)
	for k in n + 1:
		var a := k * 1.3; var r := 1.8 if k == 0 else 3.0 + (k % 2) * 2.5
		var q: Vector3 = c["pos"] + Vector3(cos(a) * r, 0, sin(a) * r)
		if not world.walkable(q): q = c["pos"] + Vector3(1.8, 0, 0)
		q.y = world.h(q.x, q.z)
		var o := {"aggro_r": 16.0, "leash": 30.0, "roam": 5.0}
		if k == 0: o.merge({"nm": "Goblin-Häuptling", "pk": ["Goblin_Warrior"], "scale": 1.14, "height": 1.9, "hp": 100, "dmg": 12, "roam": 2.0, "loot": {"coin": [10, 18], "ibar": 1}}, true)
		world.creatures.spawn("goblin", q, o).set_meta("gob", i)

func any() -> bool: return camps.any(func(c): return c["cl"] < 0)

func alive(i: int) -> int:
	return world.creatures.list.filter(func(o): return o.alive() and int(o.get_meta("gob", -1)) == i).size()

## Ein Goblin aus einem Lager ist gefallen (creatures.died)
func died(i: int) -> void:
	var c: Dictionary = camps[i]
	if c["cl"] >= 0 or alive(i) > 0: return
	c["cl"] = world.creatures.day; c["up"] = false
	world.surv.add("coin", COINS, false); world.skills.gain("quest", 60); world.sound.ui("ok")
	world.toast(tr("Goblin-Lager ausgehoben! +%d Münzen.") % COINS + " " + tr("Ein anderes Lager plant noch Überfälle." if any() else "Vorerst keine Goblin-Überfälle mehr – in etwa 10 Tagen kommen sie zurück."))
	world.surv.save_game()

## Startpunkt eines Überfalls: aus der Richtung des nächsten besetzten Lagers, INF = es gibt keins
func raid_from(base: Vector3) -> Vector3:
	var best = null; var bd := INF
	for c in camps:
		var d: float = base.distance_to(c["pos"])
		if c["cl"] < 0 and d < bd: bd = d; best = c
	if best == null: return Vector3.INF
	var to: Vector3 = best["pos"] - base; to.y = 0
	for k in 12:   # erst genau die Richtung, dann immer weiter daneben (See, Fels)
		var p := base + to.normalized().rotated(Vector3.UP, k * 0.15 * (1 if k % 2 else -1)) * minf(bd, 65.0)
		if world.walkable(p) and not world.in_lake(p, 4.0): p.y = world.h(p.x, p.z); return p
	return Vector3.INF

# ---------------- Truhe (Web lootAt) ----------------
func chest_at(pos: Vector3) -> int:
	for i in camps.size():
		if not camps[i]["open"] and camps[i]["chest"].distance_to(pos) < 2.2: return i
	return -1

func open_chest(i: int) -> void:
	camps[i]["open"] = true
	var s = world.surv; var t := []
	for g in [["wood", randi_range(10, 21)], ["stone", randi_range(8, 17)], ["ore", randi_range(3, 8)], ["ration", randi_range(4, 9)], ["coin", randi_range(10, 34)]]:
		if randf() < 0.75 or g[0] == "coin": s.add(g[0], g[1], false); t.append("+%d %s" % [g[1], tr(String(s.NM[g[0]]))])
	var gear := ["bow", "sword"].filter(func(k): return not s.owns(k))
	if not gear.is_empty() and randf() < 0.35: s.give_tool(gear[0]); t.append(tr(String(s.NM[gear[0]])) + "!")
	world.sound.play("coin")
	world.toast(tr("Goblin-Truhe: %s") % ", ".join(t)); s.save_game()

func save_state() -> Dictionary: return {"pos": camps.map(func(c): return [c["pos"].x, c["pos"].z]), "cl": camps.map(func(c): return c["cl"]), "op": camps.map(func(c): return c["open"])}

func load_state(d: Dictionary) -> void:
	var cl: Array = d.get("cl", []); var op: Array = d.get("op", [])
	for i in mini(cl.size(), camps.size()): camps[i]["cl"] = int(cl[i]); camps[i]["open"] = bool(op[i])
