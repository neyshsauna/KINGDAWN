extends Node
## Wegsuche für Bewohner (27.12.): je Ort ein Raster (0,75 m) aus walkable(), A* darüber. Wird in Häppchen gebaut und
## laufend aufgefrischt (neue Häuser, Zäune), damit nichts ruckelt. Ohne fertiges Raster laufen Bewohner wie bisher geradeaus.

const Z := 0.75
const N := 224         # Zellen je Seite (168 m: Stadt samt Äckern davor)
const GENAU := 52.0    # so weit um die Ortsmitte wird mit Körperbreite geprüft, draußen reicht die Zellmitte
const RAND := [Vector3(0.28, 0, 0.28), Vector3(-0.28, 0, 0.28), Vector3(0.28, 0, -0.28), Vector3(-0.28, 0, -0.28)]
const JE_BILD := 140   # Prüfungen je Bild
const FRISCH := 60.0   # s, danach wird ein benutztes Raster neu geprüft
var world
var _vor := 0.0
var _g := {}           # Vector2i(Ortsmitte) → {c, a: AStarGrid2D, i, fertig, alt, zuletzt}

func setup(w) -> void: world = w

func gitter(c: Vector3) -> Dictionary:
	var k := Vector2i(roundi(c.x), roundi(c.z))
	if not _g.has(k):
		var a := AStarGrid2D.new(); a.region = Rect2i(0, 0, N, N); a.cell_size = Vector2.ONE
		a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE; a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE; a.update()
		_g[k] = {"c": Vector3(c.x - N * Z * 0.5, 0, c.z - N * Z * 0.5), "a": a, "i": 0, "fertig": false, "alt": 0.0, "zuletzt": world.clock}
	_g[k]["zuletzt"] = world.clock
	return _g[k]

func _process(dt: float) -> void:
	_vor -= dt
	if _vor <= 0.0 and world.player and world.realm:   # Orte in der Nähe schon vorbereiten, bevor man da ist
		_vor = 1.0; var pp: Vector3 = world.player.global_position
		for pl in world.realm.places: if pl["t"] == "v" and (pl["pos"] as Vector3).distance_to(pp) < 110.0: gitter(pl["pos"])
	var rest := JE_BILD if not _g.values().any(func(g): return not g["fertig"]) else JE_BILD * 2
	for k in _g.keys():
		var g: Dictionary = _g[k]
		if world.clock - float(g["zuletzt"]) > 120.0: _g.erase(k); continue
		g["alt"] = float(g["alt"]) + dt
		if int(g["i"]) >= N * N:
			if float(g["alt"]) < FRISCH: continue
			g["i"] = 0
		var a: AStarGrid2D = g["a"]
		while rest > 0 and int(g["i"]) < N * N:
			var i: int = g["i"]; var id := Vector2i(i % N, i / N); var p := punkt(g, id)
			var frei: bool = world.walkable(p); rest -= 1
			if frei and absf(id.x - N * 0.5) * Z < GENAU and absf(id.y - N * 0.5) * Z < GENAU:   # Ränder der Zelle mitprüfen, sonst führt der Weg um Ecken durch die Wand
				for e in RAND: if not world.walkable(p + e): frei = false; break
				rest -= 3
			a.set_point_solid(id, not frei); g["i"] = i + 1
		if int(g["i"]) >= N * N: g["fertig"] = true; g["alt"] = 0.0
		if rest <= 0: return

func punkt(g: Dictionary, id: Vector2i) -> Vector3: return Vector3(g["c"].x + (id.x + 0.5) * Z, 0, g["c"].z + (id.y + 0.5) * Z)
func zelle(g: Dictionary, p: Vector3) -> Vector2i:
	return Vector2i(clampi(floori((p.x - g["c"].x) / Z), 0, N - 1), clampi(floori((p.z - g["c"].z) / Z), 0, N - 1))

func _freie(g: Dictionary, id: Vector2i) -> Vector2i:   # nächste freie Zelle (Ziel steht oft dicht am Hindernis)
	var a: AStarGrid2D = g["a"]
	if not a.is_point_solid(id): return id
	for r in range(1, 6):
		var best := Vector2i(-1, -1); var bd := 1e9
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r: continue
				var q := id + Vector2i(x, y)
				if a.is_in_boundsv(q) and not a.is_point_solid(q) and Vector2(x, y).length() < bd: bd = Vector2(x, y).length(); best = q
		if best.x >= 0: return best
	return Vector2i(-1, -1)

## Kommt man vom Platz des Orts dorthin? Ohne fertiges Raster: ja
func frei(c: Vector3, p: Vector3) -> bool:
	var g := gitter(c)
	if not g["fertig"]: return true
	var a: AStarGrid2D = g["a"]; var z := _freie(g, zelle(g, p)); var m := _freie(g, zelle(g, c))
	return z.x >= 0 and m.x >= 0 and punkt(g, z).distance_to(Vector3(p.x, 0, p.z)) < 1.2 and not a.get_id_path(m, z).is_empty()

func linie_frei(g: Dictionary, von: Vector3, nach: Vector3) -> bool:
	# Körperbreite mitprüfen: Mitte und beide Schultern, sonst streift die Abkürzung die Ecke des Nachbarfelds
	var a: AStarGrid2D = g["a"]; var d := Vector2(nach.x - von.x, nach.z - von.z); var n := maxi(1, ceili(d.length() / (Z * 0.4)))
	var q := Vector3(-d.y, 0, d.x).normalized() * 0.3
	for i in range(1, n + 1):
		var m := von + (nach - von) * (float(i) / n)
		if a.is_point_solid(zelle(g, m)) or a.is_point_solid(zelle(g, m + q)) or a.is_point_solid(zelle(g, m - q)): return false
	return true

## Weg als Punktliste, ohne unnötige Ecken; leer = kein Raster oder kein Weg
## fein = Zelle für Zelle, ohne Abkürzung über Ecken (wenn jemand hängen geblieben ist)
func weg(c: Vector3, von: Vector3, nach: Vector3, fein := false) -> Array:
	var g := gitter(c)
	if not g["fertig"]: return []
	var s := _freie(g, zelle(g, von)); var z := _freie(g, zelle(g, nach))
	if s.x < 0 or z.x < 0: return []
	var ids: Array = (g["a"] as AStarGrid2D).get_id_path(s, z, true)
	if ids.is_empty(): return []
	var pts := ids.map(func(id): return punkt(g, id)); var out := []; var p := von; var i := 0
	while i < pts.size():
		var j := i if fein else mini(i + 14, pts.size() - 1)
		while j > i and not linie_frei(g, p, pts[j]): j -= 1
		out.append(pts[j]); p = pts[j]; i = j + 1
	if ids[-1] == z and Vector2(nach.x - p.x, nach.z - p.z).length() < 4.0 and world.walkable(nach) and linie_frei(g, p, nach): out.append(nach)   # Ziel verbaut (Brunnen, Baum): davor stehen bleiben
	return out
