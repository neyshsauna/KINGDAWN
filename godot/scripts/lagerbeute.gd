extends Node
## Beute in den Lagern: Truhen, Kisten und Säcke in den begehbaren Zelten und am Feuer, jede einmal durchsuchbar.
## Die Stellen legt creatures._camp_props an (Meta "loot": [Art, Knoten]). Kennung: b<Lager>_<Nr> Banditen, g<Lager>_<Nr> Goblins.
## Gespeichert unter world.save_state()["lb"] (Liste geleerter Kennungen, fehlt in alten Ständen → alles voll).

const Vc := preload("res://scripts/vox_camp.gd")
const NAMES := {"big": "Goblin-Truhe", "chest": "Truhe", "crate": "Kiste", "sack": "Sack"}

var world
var items := []   # {id, kind, node, open}

func setup(w) -> void:
	world = w
	for g in [["b", world.creatures.camps], ["g", world.goblins.camps]]:
		for i in g[1].size():
			var l: Array = g[1][i]["node"].get_meta("loot", [])
			for k in l.size(): items.append({"id": "%s%d_%d" % [g[0], i, k], "kind": l[k][0], "node": l[k][1], "open": false})

## Beute in Reichweite, −1 = keine. Nicht durch die Zeltwand hindurch.
func near(pos: Vector3) -> int:
	for i in items.size():
		var it: Dictionary = items[i]
		if it["open"]: continue
		var p: Vector3 = it["node"].global_position
		if p.distance_to(pos) > 2.1: continue
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 1.0, 0), p + Vector3(0, 0.5, 0), 1, [world.player.get_rid()])
		if world.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): return i
	return -1

func prompt(i: int) -> String: return tr("E  %s durchsuchen") % tr(NAMES[items[i]["kind"]])

func open(i: int) -> void:
	var it: Dictionary = items[i]; var s = world.surv
	_show(it, true)
	var g := []
	match it["kind"]:
		"big":   # Goblin-Truhe (Web lootAt)
			for e in [["wood", 10, 21], ["stone", 8, 17], ["ore", 3, 8], ["ration", 4, 9]]: if randf() < 0.75: g.append(e)
			g.append(["coin", 10, 34])
		"chest": g = [["coin", 5, 14], [["ore", 2, 4], ["ibar", 1, 1], ["cloth", 1, 2]].pick_random()]
		"crate": g = [["wood", 5, 10], ["stone", 4, 8], ["arw", 4, 8], ["hide", 1, 3]]; g.shuffle(); g = g.slice(0, 2)
		"sack": g = [["ration", 2, 5]]
	var t := []
	for e in g:
		var n := randi_range(e[1], e[2]); s.add(e[0], n, false); t.append("+%d %s" % [n, tr(String(s.NM[e[0]]))])
	if it["kind"] == "big":
		var gear := ["bow", "sword"].filter(func(k): return not s.owns(k))
		if not gear.is_empty() and randf() < 0.35: s.give_tool(gear[0]); t.append(tr(String(s.NM[gear[0]])) + "!")
	world.sound.play("coin")
	world.toast("%s: %s" % [tr(NAMES[it["kind"]]), ", ".join(t)]); s.save_game()

func _show(it: Dictionary, op: bool) -> void:
	it["open"] = op
	var k: String = "chest" if it["kind"] == "big" else it["kind"]
	(it["node"] as MeshInstance3D).mesh = Vc.piece(k + ("_auf" if op else "")).mesh

## Neue Bande bringt neue Beute mit
func refill(pre: String) -> void:
	for it in items: if it["id"].begins_with(pre + "_"): _show(it, false)

func save_state() -> Array: return items.filter(func(it): return it["open"]).map(func(it): return it["id"])

func load_state(a: Array) -> void:
	for it in items: if it["id"] in a: _show(it, true)
