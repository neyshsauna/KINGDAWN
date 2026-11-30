extends Node3D
## Bauen (Original-Bauteile aus PD): Vorschau vor dem Spieler, R drehen, Linksklick setzen, Rechtsklick/Esc abbrechen.
## Bauteile mit Funktion: Lagerfeuer (Kochen), Werkbank, Schmelzofen (Rezepte freischalten), Truhe (Lager).

const Pieces := preload("res://scripts/pieces.gd")
const ALLOWED := [2, 5, 14, 16, 18]  # Lagerfeuer, Werkbank, Truhe, Schmelzofen, Bett
const USE_R := 3.2                   # so nah muss man an Werkbank/Ofen/Feuer stehen

var PD: Array = []
var placed: Array = []               # {id, pos, rot, node, store, start}
var world
var ghost: Node3D
var ghost_id := -1
var ghost_rot := 0.0
var ghost_ok := false
var _gm_ok: StandardMaterial3D
var _gm_bad: StandardMaterial3D

func _ready() -> void:
	PD = JSON.parse_string(FileAccess.get_file_as_string("res://data/original_bauteile.json"))
	_gm_ok = _ghost_mat(Color(0.35, 1.0, 0.45, 0.45)); _gm_bad = _ghost_mat(Color(1.0, 0.3, 0.25, 0.45))

static func _ghost_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.no_depth_test = false
	return m

func pname(id: int) -> String: return String(PD[id]["nm"])
func cost(id: int) -> Dictionary: return PD[id]["c"]

# ---------- Bauen ----------
func start(id: int) -> void:
	if not world.surv.owns("ham"): return world.toast("Zum Bauen brauchst du einen Hammer.")
	world.surv.auto_tool("ham")
	cancel()
	ghost_id = id
	ghost = Pieces.make(id)
	for c in ghost.find_children("*", "", true, false):
		if c is CPUParticles3D or c is Light3D: c.queue_free()
	add_child(ghost)
	world.toast("%s bauen: Linksklick setzen · R drehen · Rechtsklick abbrechen" % pname(id))

func cancel() -> void:
	if ghost: ghost.queue_free()
	ghost = null; ghost_id = -1

func _process(dt: float) -> void:
	# Feuer flackern lassen
	var t := Time.get_ticks_msec() / 1000.0
	for p in placed:
		var l: OmniLight3D = p["node"].get_node_or_null("Licht")
		if l: l.light_energy = (2.0 if p["id"] == 2 else 1.1) + 0.35 * sin(t * 13.0 + p["pos"].x) + 0.25 * sin(t * 7.3 + p["pos"].z)
	if ghost == null: return
	var pl = world.player
	var fwd := Basis(Vector3.UP, pl.yaw) * Vector3(0, 0, -1)
	var dd: float = PD[ghost_id]["d"]
	var pos: Vector3 = pl.global_position + fwd * (maxf(dd, PD[ghost_id]["w"]) * 0.5 + 1.3)
	pos.y = world.h(pos.x, pos.z)
	ghost.position = pos; ghost.rotation.y = pl.yaw + ghost_rot
	var why := _check(ghost_id, pos)
	ghost_ok = why == ""
	for mi in ghost.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).material_override = _gm_ok if ghost_ok else _gm_bad
	world.ui.set_prompt(("Linksklick: %s setzen (%s)" % [pname(ghost_id), _cost_txt(cost(ghost_id))]) if ghost_ok else ("Hier nicht: " + why))

func _cost_txt(c: Dictionary) -> String:
	return ", ".join(c.keys().map(func(k): return "%d %s" % [int(c[k]), world.surv.NM.get(k, k)]))

## Darf hier gebaut werden? Leerer Text = ja
func _check(id: int, pos: Vector3) -> String:
	var r: float = maxf(PD[id]["w"], PD[id]["d"]) * 0.5
	if world.h(pos.x, pos.z) < world.WATER_H + 0.15: return "im Wasser"
	var hs := []
	for o in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]: hs.append(world.h(pos.x + o.x, pos.z + o.y))
	if hs.max() - hs.min() > 0.55: return "zu steil"
	var hp: Vector3 = world.HUT_POS; hp.y = pos.y
	if Vector2(pos.x - hp.x, pos.z - hp.z).length() < 4.2 + r: return "zu nah an der Hütte"
	for p in placed:
		var pr: float = maxf(PD[p["id"]]["w"], PD[p["id"]]["d"]) * 0.5
		if Vector2(pos.x - p["pos"].x, pos.z - p["pos"].z).length() < r + pr + 0.2: return "zu nah an " + pname(p["id"])
	for tr in world.trees:
		if tr["alive"] and Vector2(pos.x - tr["t"].origin.x, pos.z - tr["t"].origin.z).length() < r + 0.7: return "Baum im Weg"
	var g := Vector2i(floori(pos.x / 4.0), floori(pos.z / 4.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for i in world.res_grid.get(g + Vector2i(dx, dz), []):
				var rr: Dictionary = world.res[i]
				if rr["alive"] and rr["kind"] == "fels" and Vector2(pos.x - rr["t"].origin.x, pos.z - rr["t"].origin.z).length() < r + 1.0: return "Felsen im Weg"
	if not world.surv.has_cost(cost(id)): return "es fehlt " + _cost_txt(cost(id))
	return ""

func try_place() -> void:
	if ghost == null: return
	if not ghost_ok: return world.toast(_check(ghost_id, ghost.position))
	world.surv.pay(cost(ghost_id)); world.surv.changed.emit()
	add(ghost_id, ghost.position, ghost.rotation.y)
	world.toast(pname(ghost_id) + " gebaut.")
	world.surv.save_game()
	if not world.surv.has_cost(cost(ghost_id)): cancel()

func add(id: int, pos: Vector3, rot: float, store := {}, start := 0) -> Dictionary:
	var n := Pieces.make(id); n.position = pos; n.rotation.y = rot; add_child(n)
	var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	var w: float = PD[id]["w"]; var hh: float = PD[id]["h"]; var d: float = PD[id]["d"]
	bs.size = Vector3(w * 0.9, maxf(hh, 0.4), d * 0.9); cs.shape = bs; cs.position.y = maxf(hh, 0.4) * 0.5
	body.add_child(cs); n.add_child(body)
	var p := {"id": id, "pos": pos, "rot": rot, "node": n, "store": store, "start": start}
	placed.append(p)
	return p

func demolish(i: int) -> void:
	var p: Dictionary = placed[i]
	if p["start"] == 1: return world.toast("Öffne die Truhe zuerst.")
	for k in p["store"]: world.surv.add(k, int(p["store"][k]), false)
	var c := cost(p["id"])
	for k in c: world.surv.add(k, int(c[k]) / 2, false)
	(p["node"] as Node3D).queue_free(); placed.remove_at(i)
	world.toast("%s abgerissen – die Hälfte des Materials zurück." % pname(p["id"]))
	world.surv.changed.emit()

## Steht an dieser Stelle ein Bauteil, das man nicht durchlaufen kann? (für Lebewesen)
const WALK_ON := [0, 3, 23, 43]
func blocked(p: Vector3) -> bool:
	for q in placed:
		if int(q["id"]) in WALK_ON: continue
		var r: float = maxf(PD[q["id"]]["w"], PD[q["id"]]["d"]) * 0.5 + 0.3
		if Vector2(p.x - q["pos"].x, p.z - q["pos"].z).length() < r: return true
	return false

## Steht der Spieler nah genug an einem Bauteil dieser Art?
func near(id: int, from: Vector3) -> bool:
	for p in placed:
		if p["id"] == id and Vector2(from.x - p["pos"].x, from.z - p["pos"].z).length() < USE_R + maxf(PD[id]["w"], PD[id]["d"]) * 0.5: return true
	return false

func in_front(pos: Vector3, fwd: Vector3) -> int:
	var best := -1; var bd := 1e9
	for i in placed.size():
		var p: Dictionary = placed[i]
		var d := Vector2(p["pos"].x - pos.x, p["pos"].z - pos.z)
		var reach: float = maxf(PD[p["id"]]["w"], PD[p["id"]]["d"]) * 0.5 + 1.4
		if d.length() < reach and d.length() < bd and (d.length() < 0.9 or d.normalized().dot(Vector2(fwd.x, fwd.z).normalized()) > 0.2):
			bd = d.length(); best = i
	return best

## Start-Truhen wie im Original: 1 = Axt, Spitzhacke, Holzschwert · 2 = Hammer, Dörrfleisch, Holz
func open_start(p: Dictionary, which: int) -> void:
	var s = world.surv
	if which == 0:
		s.give_tool("axe"); s.give_tool("pick"); s.give_tool("wsword")
		world.toast("Gefunden: Axt, Spitzhacke und ein Holzschwert! Wähle sie unten in der Leiste (1–9).")
	else:
		s.give_tool("ham"); s.add("ration", 4); s.add("wood", 8)
		world.toast("Gefunden: Hammer, Dörrfleisch und Holz!")
	p["start"] = 0
	s.save_game()

# ---------- Speichern ----------
func save_state() -> Array:
	var out := []
	for p in placed: out.append([p["id"], p["pos"].x, p["pos"].y, p["pos"].z, p["rot"], p["store"], p["start"], p.get("tag", -1)])
	return out

func load_state(a: Array) -> void:
	for p in placed: (p["node"] as Node3D).queue_free()
	placed.clear()
	for e in a:
		var st: Dictionary = e[5]
		for k in st: st[k] = int(st[k])
		var p := add(int(e[0]), Vector3(e[1], e[2], e[3]), float(e[4]), st, int(e[6]))
		p["tag"] = int(e[7]) if e.size() > 7 else -1
