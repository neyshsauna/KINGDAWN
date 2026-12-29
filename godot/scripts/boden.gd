extends Node
## Abgelegtes (Besitzer 28.12.): Gegenstände aus dem Inventar auf den Boden legen und wieder aufheben.
## Jedes Teil liegt als flaches Würfelmodell da, erzeugt aus seinem Symbol. Gleiches in der Nähe wird ein Haufen.
## Gespeichert unter world.save_state()["bo"] (fehlt in alten Ständen → nichts liegt herum).

const RASTER := 16     # Würfel je Seite
const MASS := 0.036    # Kantenlänge
const NAH := 2.2
const WEIT := 45.0

var world
var items := []   # {k, n, p, node, h Haltbarkeit (−1 = Ware), st Stufe, sp Schlucke}
static var _netz := {}

func setup(w) -> void: world = w

## n Stück bzw. das Werkzeug k vor die Füße legen. false = geht hier nicht
func ablegen(k: String, n := 1) -> bool:
	var s = world.surv
	if world.boat and world.boat.on: world.toast("Hier würde es ins Wasser fallen."); return false
	var p := _platz(); var o := {"k": k, "n": 1, "p": p, "h": -1, "st": 0, "sp": 0}
	if p == Vector3.INF: world.toast("Hier würde es ins Wasser fallen."); return false
	if s.tools.has(k):
		if k == "hand": return false
		o["h"] = int(s.tools[k]); o["st"] = int(s.tier.get(k, 0)); o["sp"] = int(s.sips.get(k, 0))
		var war: bool = s.equipped() == k
		s.tools.erase(k); s.tier.erase(k)
		var i: int = s.hotbar.find(k)
		if i >= 0: s.hotbar[i] = ""
		if war: s.select(0)
	else:
		o["n"] = mini(n, s.count(k))
		if o["n"] <= 0: return false
		s.inv[k] = s.count(k) - int(o["n"])
		for it in items:   # gleiche Ware liegt schon da: dazulegen
			if it["k"] == k and int(it["h"]) < 0 and (it["p"] as Vector3).distance_to(p) < 1.6:
				it["n"] = int(it["n"]) + int(o["n"]); s.changed.emit(); world.sound.play("drop"); return true
	_hinlegen(o, true); s.changed.emit(); world.sound.play("drop")
	return true

## Freie Stelle vor dem Spieler, auf dem, was dort Boden ist (Gelände, Hausboden, Höhle); vor einer Wand an die Füße
func _platz() -> Vector3:
	var pl = world.player; var o: Vector3 = pl.global_position + Vector3(0, 0.9, 0); var a: float = pl.model_yaw if not pl.first_person else pl.yaw + PI
	var v := Vector3(sin(a), 0, cos(a)) * 1.1; var sp: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	for vv in [v, v.rotated(Vector3.UP, 0.7), v.rotated(Vector3.UP, -0.7), Vector3.ZERO]:
		if vv != Vector3.ZERO and not sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + vv * 1.25, 1, [pl.get_rid()])).is_empty(): continue
		var t := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o + vv, o + vv - Vector3(0, 3.0, 0), 1, [pl.get_rid()]))
		if t.is_empty(): continue
		var q: Vector3 = t["position"]
		q.y = maxf(q.y, _pflaster(q))
		if (world.caves == null or world.caves.current < 0) and q.y < world.WATER_H + 0.05: continue
		if vv != Vector3.ZERO and items.any(func(it): return (it["p"] as Vector3).distance_to(q) < 0.45): continue   # nicht auf anderes drauf
		return q
	return Vector3.INF

## Oberkante des Dorfplatz-Pflasters unter dem Teil (es hat keinen Körper; Form wie realm._plaza_netz), sonst −INF
func _pflaster(q: Vector3) -> float:
	for o in world.realm.places:
		var c: Vector3 = o["pos"]
		if o["t"] != "v" or o.has("work") or Vector2(q.x - c.x, q.z - c.z).length() > 7.0: continue
		var drin := func(x: float, z: float) -> bool:
			var m := Vector2((floorf(x / 0.5) + 0.5) * 0.5 - c.x, (floorf(z / 0.5) + 0.5) * 0.5 - c.z); var a := atan2(m.y, m.x)
			return m.length() <= 5.0 * (1.0 + 0.1 * sin(a * 3.0 + c.x) + 0.06 * sin(a * 5.0 + c.z))
		var y := -INF
		for e in [Vector2.ZERO, Vector2(0.25, 0.25), Vector2(-0.25, 0.25), Vector2(0.25, -0.25), Vector2(-0.25, -0.25)]:
			var x: float = q.x + e.x; var z: float = q.z + e.y
			if not drin.call(x, z): continue
			var rand: bool = not (drin.call(x + 0.5, z) and drin.call(x - 0.5, z) and drin.call(x, z + 0.5) and drin.call(x, z - 0.5))   # Randsteine sind einen Würfel höher
			y = maxf(y, world.vq(floori(x / 0.5), floori(z / 0.5)) + (0.26 if rand else 0.135))
		return y
	return -INF

func _hinlegen(o: Dictionary, wurf := false) -> void:
	var n := Node3D.new(); add_child(n); o["node"] = n
	var m := MeshInstance3D.new(); m.mesh = _modell(o["k"]); m.visibility_range_end = WEIT; m.rotation.y = fmod(float(o["p"].x) * 7.3 + float(o["p"].z) * 3.1, TAU); n.add_child(m)
	n.global_position = o["p"]; items.append(o)
	if wurf:
		var von: Vector3 = world.player.global_position + Vector3(0, 1.0, 0); var nach: Vector3 = o["p"]
		var tw := n.create_tween(); tw.tween_method(func(t: float): n.global_position = von.lerp(nach, t) + Vector3(0, sin(t * PI) * 0.35, 0), 0.0, 1.0, 0.28)

## Symbol → flaches Würfelmodell, 1 Würfel dick
static func _modell(k: String) -> ArrayMesh:
	if _netz.has(k): return _netz[k]
	var v := {}; var tex: Texture2D = load("res://scripts/ui_theme.gd").icon(k); var im: Image = tex.get_image() if tex else null
	if im:
		im = im.duplicate()
		if im.is_compressed(): im.decompress()
		im.convert(Image.FORMAT_RGBA8); im.premultiply_alpha(); im.resize(RASTER, RASTER, Image.INTERPOLATE_TRILINEAR)
		for x in RASTER:
			for y in RASTER:
				var c := im.get_pixel(x, y)
				if c.a > 0.45: v[Vector3i(x - RASTER / 2, 0, y - RASTER / 2)] = Color(c.r / c.a, c.g / c.a, c.b / c.a)
	if v.is_empty():
		for x in range(-3, 3): for z in range(-3, 3): v[Vector3i(x, 0, z)] = Color(0.55, 0.4, 0.26)
	_netz[k] = Vox.mesh_from(v, MASS, Vox.mat())
	return _netz[k]

func near(pos: Vector3, fwd: Vector3) -> int:
	var best := -1; var bw := 9.0; var f := Vector2(fwd.x, fwd.z).normalized()
	for i in items.size():
		var d: Vector3 = items[i]["p"] - pos
		if absf(d.y) > 1.8: continue
		var e := Vector2(d.x, d.z); var blick := e.normalized().dot(f)
		if e.length() < NAH and (e.length() < 0.8 or blick > 0.3) and e.length() + (1.0 - blick) < bw: bw = e.length() + (1.0 - blick); best = i
	return best

func prompt(i: int) -> String:
	var it: Dictionary = items[i]; var nm: String = tr(String(world.surv.NM.get(it["k"], it["k"])))
	return tr("E  %s aufheben") % (nm + (" ×%d" % it["n"] if int(it["n"]) > 1 else ""))

func aufheben(i: int) -> void:
	var it: Dictionary = items[i]; var s = world.surv; var k: String = it["k"]
	if int(it["h"]) >= 0:
		if s.owns(k): world.toast(tr("Du hast schon: %s") % tr(String(s.NM.get(k, k)))); return
		s.give_tool(k); s.tools[k] = int(it["h"])
		if int(it["st"]) > 0: s.tier[k] = int(it["st"])
		if s.SIPS.has(k): s.sips[k] = int(it["sp"])
		s.changed.emit()
	else: s.add(k, int(it["n"]))
	if is_instance_valid(it["node"]): (it["node"] as Node3D).queue_free()
	items.remove_at(i); world.sound.play("drop")

func save_state() -> Array: return items.map(func(it): return [it["k"], it["n"], it["p"].x, it["p"].y, it["p"].z, it["h"], it["st"], it["sp"]])
func load_state(a: Array) -> void:
	for it in items: if is_instance_valid(it["node"]): (it["node"] as Node3D).queue_free()
	items.clear()
	for e in a: _hinlegen({"k": String(e[0]), "n": int(e[1]), "p": Vector3(e[2], e[3], e[4]), "h": int(e[5]), "st": int(e[6]), "sp": int(e[7])})
