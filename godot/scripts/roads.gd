extends Node
## Straßen zwischen allen Orten (Dörfer, Festungen, Startplatz): Wegesuche über das Gelände (A*, meidet Wasser
## und steile Hänge), gemalt in eine Wege-Maske (Gelände zeigt festgetretene Erde, kein Gras darauf).
## Reisende laufen auf den Straßen hin und her; Karawanen bekommen ihre Route von hier.

var world
var nodes: Array = []        # Vector3 je Ort
var tore: Array = []         # je Ort alle Tore, an denen eine Straße ankommen darf
var edges: Array = []        # [a, b, Punkte(Array[Vector3]), Länge]
var mask: Image
var mask_tex: ImageTexture
const CELL := 4.0
var travelers: Array = []
var _spawn_t := 6.0

func setup(w) -> void:
	world = w
	var t0 := Time.get_ticks_msec()
	for pl in world.realm.places: nodes.append(pl.get("door", pl["pos"])); tore.append(pl.get("doors", [nodes[-1]]))   # ummauerte Orte: Straße endet vor dem Tor
	if world.hut: nodes.append(world.HUT_POS); tore.append([world.HUT_POS])   # Zufallswelt: Startpunkt steht erst nach dem Weltbau fest
	_plan()
	var S: float = world.SIZE
	mask = Image.create(int(S), int(S), false, Image.FORMAT_L8); mask.fill(Color.BLACK)
	for e in edges: _paint(e[2])
	for pl in world.realm.places:   # Dorfstraßen und Gassen (realm._village_layout)
		ortswege(pl)
		if pl.has("yard"): _disc(pl["yard"][0], float(pl["yard"][1]), 0.32)   # Burghof: festgetretener Boden statt Rasen
	for cp in world.creatures.camps + world.goblins.camps:   # festgetretener Boden in Banditen- und Goblinlagern
		var q: Vector3 = cp["pos"]
		_disc(q, 6.5, 0.75)   # Lagerplatz ums Feuer, dazu Pfade zu den Zelten (Zelte stehen bei ~8 m)
		var nd = cp.get("node")
		for tq in (nd.get_meta("tents", []) if is_instance_valid(nd) else []):   # Trampelpfad zu jedem Zelteingang, leicht geschwungen
			var tv: Vector3 = tq
			_paint([q, q.lerp(tv, 0.5) + (tv - q).cross(Vector3.UP).normalized() * 0.8, q.lerp(tv, 0.78)], 1.5, 0.5)
	mask_tex = ImageTexture.create_from_image(mask)
	world.clear_by_mask(mask, 0.35)   # keine Bäume/Steine mitten auf der Straße
	for e in edges:   # auf Straßen läuft es sich am leichtesten
		for q in e[2]: var c := _zelle(q); _ag.set_point_weight_scale(c, 7.0 if _ag.get_point_weight_scale(c) >= 7.0 else 1.0)
	print("Straßen: ", edges.size(), " in ", Time.get_ticks_msec() - t0, " ms")
	if world.terrain_mat:
		world.terrain_mat.set_shader_parameter("road_mask", mask_tex)
		world.terrain_mat.set_shader_parameter("world_size", world.SIZE)   # Maske: 1 px = 1 m über die ganze Welt (große Welt ≠ 320 m)

## Straßen und Türpfade eines Orts für seine jetzige Größe; Gassen für später kommen erst mit dem Wachsen (sonst liefen sie durch die Mauer)
func ortswege(pl: Dictionary, waechst := false) -> void:
	var c: Vector3 = pl["pos"]; var linien: Array = pl.get("streets", []); var pfade: Array = pl.get("lanes", [])
	if pl.has("mx"):
		var OP = load("res://scripts/ortsplan.gd"); var r: float = OP.RAD[int(pl["stage"])] - 1.0
		var hs: Array = pl["slots"].slice(0, int(pl["houses"])).map(func(s): return c + Vector3(cos(s[0]), 0, sin(s[0])) * float(s[1]))
		var kurz := []   # Nebenstraßen nur so weit, wie schon Häuser daran stehen
		for li in range(1, linien.size()):
			var ln: Array = linien[li].filter(func(q): return Vector2(q.x - c.x, q.z - c.z).length() <= r)
			var da: Array = range(ln.size()).filter(func(i): return hs.any(func(h): return Vector2(h.x - ln[i].x, h.z - ln[i].z).length() < 9.0))
			if not da.is_empty(): kurz.append(ln.slice(0 if li < 3 else da[0], da[-1] + 1))   # Querstraßen (1, 2) beginnen am Platz
		linien = linien.slice(0, 1) + kurz
		var nr := func(q: Vector3) -> int:   # zu welchem Haus gehört die Tür
			var best := 0; var bd := 1e9
			for i in pl["slots"].size():
				var d := q.distance_to(c + Vector3(cos(pl["slots"][i][0]), 0, sin(pl["slots"][i][0])) * float(pl["slots"][i][1]))
				if d < bd: bd = d; best = i
			return best
		pfade = pfade.filter(func(l): return nr.call(l[0]) < int(pl["houses"]))
	for l in linien: _paint(l)
	for l in pfade: _paint(l, 1.7, 0.8)   # schmale, hellere Trampelpfade zu den Haustüren
	if waechst:
		world.clear_by_mask(mask, 0.35, 1.0)
		mask_tex.update(mask); world.grass_commit()

## Wegenetz: minimaler Spannbaum + die kürzeste zusätzliche Verbindung (damit es eine Runde gibt)
var _hs := PackedFloat32Array()   # Höhen im A*-Raster, −99 = gesperrt; einmal für alle Straßen (vorher je Straße neu: 1024 m 20 s)
func _raster() -> void:
	var S: float = world.SIZE; var G := int(S / CELL); _hs.resize(G * G)
	for j in G:
		for i in G:
			var p := Vector3((i + 0.5) * CELL - S * 0.5, 0, (j + 0.5) * CELL - S * 0.5)
			_hs[j * G + i] = -99.0 if world.in_lake(p, 2.0) else world.h(p.x, p.z)
	for pl in world.realm.places:   # Äcker bleiben frei
		if not pl.has("mx"): continue
		for f in pl.get("fields", []):
			for j in range(-2, 3):
				for i in range(-2, 3):
					var zi := int((f.x + S * 0.5) / CELL) + i; var zj := int((f.z + S * 0.5) / CELL) + j
					if zi >= 0 and zj >= 0 and zi < G and zj < G and Vector2(i, j).length() * CELL < 7.0: _hs[zj * G + zi] = -99.0
	for pl in world.realm.places:   # in Burg- und Dorfmauern keine Straße (sie würde durch die Mauer laufen)
		if not pl.has("wallR"): continue
		var r: float = float(pl["wallR"]) + 2.0; var c: Vector3 = pl["pos"]
		for j in range(maxi(0, int((c.z - r + S * 0.5) / CELL)), mini(G, int((c.z + r + S * 0.5) / CELL) + 1)):
			for i in range(maxi(0, int((c.x - r + S * 0.5) / CELL)), mini(G, int((c.x + r + S * 0.5) / CELL) + 1)):
				if Vector2((i + 0.5) * CELL - S * 0.5 - c.x, (j + 0.5) * CELL - S * 0.5 - c.z).length() < r: _hs[j * G + i] = -99.0

func _plan() -> void:
	_raster(); _wegsuche()
	var n := nodes.size()
	var pairs := []
	for i in n:
		for j in range(i + 1, n): pairs.append([nodes[i].distance_to(nodes[j]), i, j])
	pairs.sort_custom(func(a, b): return a[0] < b[0])
	var grp := range(n)
	var extra := 1
	for pr in pairs:
		var a: int = pr[1]; var b: int = pr[2]
		var ga: int = grp[a]; var gb: int = grp[b]
		if ga == gb:
			if extra <= 0: continue
		var von: Vector3 = tore[a][0]; var nach: Vector3 = tore[b][0]
		for x in tore[a]:
			for y in tore[b]: if (x as Vector3).distance_to(y) < von.distance_to(nach): von = x; nach = y
		if _ag.get_id_path(_frei(von), _frei(nach)).is_empty(): continue   # kein trockener Weg: spart die lange Suche
		var pts := _astar(von, nach)
		if pts.size() < 2: continue
		edges.append([a, b, pts, _len(pts)])
		if ga == gb: extra -= 1
		else:
			for k in n:   # erst verbunden, wenn die Straße wirklich steht (sonst blieb ein Ort ohne Straße, wenn die erste am See scheiterte)
				if grp[k] == gb: grp[k] = ga

static func _len(pts: Array) -> float:
	var L := 0.0
	for i in range(1, pts.size()): L += (pts[i] as Vector3).distance_to(pts[i - 1])
	return L

## A* auf einem 4-m-Raster. Kosten: Länge × (1 + Steigung²·40); Wasser und See gesperrt.
func _astar(from: Vector3, to: Vector3) -> Array:
	var S: float = world.SIZE; var G := int(S / CELL)
	var c2w := func(c: Vector2i) -> Vector3: return Vector3((c.x + 0.5) * CELL - S * 0.5, 0, (c.y + 0.5) * CELL - S * 0.5)
	var w2c := func(p: Vector3) -> Vector2i: return Vector2i(clampi(int((p.x + S * 0.5) / CELL), 0, G - 1), clampi(int((p.z + S * 0.5) / CELL), 0, G - 1))
	var hs := _hs
	var s: Vector2i = w2c.call(from); var t: Vector2i = w2c.call(to)
	var gs := {s: 0.0}; var came := {}
	var heap := [[0.0, s]]
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var done := {}
	while not heap.is_empty():
		var cur: Vector2i = _pop(heap)[1]
		if done.has(cur): continue
		done[cur] = true
		if cur == t: break
		var h0: float = hs[cur.y * G + cur.x]
		for d in dirs:
			var nb: Vector2i = cur + d
			if nb.x < 1 or nb.y < 1 or nb.x >= G - 1 or nb.y >= G - 1 or done.has(nb): continue
			var h1: float = hs[nb.y * G + nb.x]
			if h1 < world.WATER_H + 0.4 and nb != t: continue
			var dl: float = CELL * (1.4142 if d.x != 0 and d.y != 0 else 1.0)
			var sl: float = absf(h1 - h0) / dl
			var g: float = gs[cur] + dl * (1.0 + sl * sl * 40.0)
			if g < gs.get(nb, 1e18):
				gs[nb] = g; came[nb] = cur
				_push(heap, [g + Vector2(nb - t).length() * CELL, nb])
	if not came.has(t): return []
	var cells := [t]
	while cells[0] != s: cells.push_front(came[cells[0]])
	var pts := [from]
	for c in cells.slice(1, cells.size() - 1): pts.append(c2w.call(c))
	pts.append(to)
	# Chaikin-Glättung: weiche Kurven statt Rasterzacken
	for it in 2:
		var q := [pts[0]]
		for i in range(pts.size() - 1):
			q.append(pts[i].lerp(pts[i + 1], 0.25)); q.append(pts[i].lerp(pts[i + 1], 0.75))
		q.append(pts[-1]); pts = q
	for i in pts.size(): pts[i].y = world.h(pts[i].x, pts[i].z)
	return pts

static func _push(hp: Array, it: Array) -> void:
	hp.append(it); var i := hp.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if hp[p][0] <= hp[i][0]: break
		var t = hp[p]; hp[p] = hp[i]; hp[i] = t; i = p

static func _pop(hp: Array) -> Array:
	var top: Array = hp[0]; var last: Array = hp.pop_back()
	if hp.is_empty(): return top
	hp[0] = last; var i := 0
	while true:
		var l := i * 2 + 1; var r := l + 1; var m := i
		if l < hp.size() and hp[l][0] < hp[m][0]: m = l
		if r < hp.size() and hp[r][0] < hp[m][0]: m = r
		if m == i: break
		var t = hp[m]; hp[m] = hp[i]; hp[i] = t; i = m
	return top

## Weg in die Maske malen (Mitte 1,4 m hart, Rand weich) und dort kein Gras
func _paint(pts: Array, w := 2.6, vmax := 1.0) -> void:
	var S: float = world.SIZE
	for i in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]; var b: Vector3 = pts[i]
		var steps := int(a.distance_to(b) / 0.7) + 1
		for k in steps:
			var p: Vector3 = a.lerp(b, float(k) / steps)
			for dz in range(-3, 4):
				for dx in range(-3, 4):
					var d := Vector2(dx, dz).length()
					var v := clampf((w - d) / 1.4, 0.0, vmax)
					if v <= 0.0: continue
					var px := int(p.x + S * 0.5) + dx; var pz := int(p.z + S * 0.5) + dz
					if px < 0 or pz < 0 or px >= int(S) or pz >= int(S): continue
					if mask.get_pixel(px, pz).r < v: mask.set_pixel(px, pz, Color(v, v, v))
			if k % 2 == 0: world.no_grass_px(p, 1.8 * w / 2.6)   # entlang der ganzen Strecke, nicht nur an den Knicken

## Fläche als Weg färben (weicher Rand, Stärke vmax), Gras dort weg
func _disc(q: Vector3, r: float, vmax: float) -> void:
	var S: float = world.SIZE
	var ri := int(ceil(r)) + 2
	for dz in range(-ri, ri + 1):
		for dx in range(-ri, ri + 1):
			var d := Vector2(dx, dz).length()
			var v := clampf((r - d) / 3.0, 0.0, 1.0) * vmax
			if v <= 0.0: continue
			var px := int(q.x + S * 0.5) + dx; var pz := int(q.z + S * 0.5) + dz
			if px < 0 or pz < 0 or px >= int(S) or pz >= int(S): continue
			if mask.get_pixel(px, pz).r < v: mask.set_pixel(px, pz, Color(v, v, v))

## Wegsuche für Heere, Karawanen und Karren: um Wasser, Mauern und Äcker herum, möglichst auf Straßen, mit Abstand zu fremden Orten und Lagern
var _ag := AStarGrid2D.new()
func _wegsuche() -> void:
	var S: float = world.SIZE; var G := int(S / CELL)
	_ag.region = Rect2i(0, 0, G, G); _ag.cell_size = Vector2(CELL, CELL); _ag.offset = Vector2.ONE * (CELL - S) * 0.5
	_ag.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; _ag.update()
	var last := {}   # Zelle → Zuschlag für Bäume und Felsen
	for t in world.trees: if t["alive"]: var k := _zelle(t["t"].origin); last[k] = last.get(k, 0.0) + 5.0
	for r in world.res: if r["alive"] and r["kind"] == "fels": var k := _zelle(r["t"].origin); last[k] = last.get(k, 0.0) + 1.5
	for j in range(1, G - 1):
		for i in range(1, G - 1):
			var h0 := _hs[j * G + i]; var c := Vector2i(i, j)
			if h0 < world.WATER_H + 0.4: _ag.set_point_solid(c); continue
			var sl := maxf(absf(_hs[j * G + i + 1] - h0), absf(_hs[(j + 1) * G + i] - h0)) / CELL if _hs[j * G + i + 1] > -90.0 and _hs[(j + 1) * G + i] > -90.0 else 0.0
			_ag.set_point_weight_scale(c, 1.6 + minf(sl * sl * 30.0, 12.0) + last.get(c, 0.0))
	for r in [Rect2i(0, 0, G, 1), Rect2i(0, G - 1, G, 1), Rect2i(0, 0, 1, G), Rect2i(G - 1, 0, 1, G)]: _ag.fill_solid_region(r)
	var meiden: Array = world.realm.places.map(func(pl): return [pl["pos"], _rand(pl) + 12.0])
	for cp in world.creatures.camps + world.goblins.camps: meiden.append([cp["pos"], 24.0])
	for m in meiden:
		var z := _zelle(m[0]); var n := ceili(m[1] / CELL)
		for j in range(-n, n + 1):
			for i in range(-n, n + 1):
				var c := z + Vector2i(i, j)
				if Vector2(i, j).length() * CELL <= m[1] and _ag.is_in_boundsv(c): _ag.set_point_weight_scale(c, _ag.get_point_weight_scale(c) + 6.0)

static func _rand(pl: Dictionary) -> float: return maxf(float(pl.get("wallR", 0.0)), float(pl.get("R", 16.0)))
func _zelle(p: Vector3) -> Vector2i:
	var G := int(world.SIZE / CELL)
	return Vector2i(clampi(int((p.x + world.SIZE * 0.5) / CELL), 0, G - 1), clampi(int((p.z + world.SIZE * 0.5) / CELL), 0, G - 1))

## Nächste freie Zelle (Start oder Ziel kann knapp am Ufer oder an einer Mauer liegen)
func _frei(p: Vector3) -> Vector2i:
	var z := _zelle(p); var best := z; var bd := 1e9
	if not _ag.is_point_solid(z): return z
	for j in range(-6, 7):
		for i in range(-6, 7):
			var c := z + Vector2i(i, j); var d := Vector2(i, j).length()
			if d < bd and _ag.is_in_boundsv(c) and not _ag.is_point_solid(c): bd = d; best = c
	return best

## Die Tore des Orts um q, das günstigste Richtung nach zuerst; ohne Ort drumherum q selbst
func _tore(q: Vector3, nach: Vector3) -> Array:
	for i in world.realm.places.size():
		var pl: Dictionary = world.realm.places[i]
		if not pl.has("wallR") or Vector2(pl["pos"].x - q.x, pl["pos"].z - q.z).length() > float(pl["wallR"]) + 2.0: continue
		var l: Array = tore[i].duplicate(); l.sort_custom(func(x, y): return q.distance_to(x) + x.distance_to(nach) < q.distance_to(y) + y.distance_to(nach))
		return l
	return [q]

func route(a: Vector3, b: Vector3) -> Array:   # nur [b], wenn es keinen trockenen Weg gibt
	var va := a; var vb := b; var ids: Array[Vector2i] = []
	for x in _tore(a, b):
		for y in _tore(b, a): if ids.is_empty(): va = x; vb = y; ids = _ag.get_id_path(_frei(x), _frei(y))
	if ids.is_empty(): return [b]
	var pts := [va]
	for c in ids.slice(1, -1): var q := _ag.get_point_position(c); pts.append(Vector3(q.x, 0, q.y))
	pts.append(vb)
	var out := []   # Ecken abrunden
	for i in pts.size() - 1: out.append(pts[i].lerp(pts[i + 1], 0.25)); out.append(pts[i].lerp(pts[i + 1], 0.75))
	out.append(vb)
	var eng := [out[0]]   # alle 1,5 m ein Punkt, sonst streift die Gerade zwischen zwei Punkten den Stamm
	for i in range(1, out.size()):
		var k := maxi(1, ceili(Vector2(out[i].x - out[i - 1].x, out[i].z - out[i - 1].z).length() / 1.5))
		for j in range(1, k + 1): eng.append(out[i - 1].lerp(out[i], float(j) / k))
	out = eng
	for i in range(1, out.size() - 1):   # abseits der Straße: Abstand zu Stämmen halten
		for t in world.staemme(out[i], 1.9):
			var o: Vector3 = world.trees[t]["t"].origin; var r := Vector3(out[i].x - o.x, 0, out[i].z - o.z)
			var q: Vector3 = Vector3(o.x, 0, o.z) + (r.normalized() if r.length() > 0.05 else Vector3.RIGHT) * 1.9
			if world.h(q.x, q.z) > world.WATER_H + 0.2: out[i] = q
	if vb != b: out.append(b)
	for i in out.size(): out[i].y = world.h(out[i].x, out[i].z)
	return out

var _da := {}
func erreichbar(a: Vector3, b: Vector3) -> bool:
	var k := [_zelle(a), _zelle(b)]
	if not _da.has(k): _da[k] = route(a, b).size() > 1
	return _da[k]

## Ein Heer d (mit "p") rückt s Meter Richtung nach vor
func voran(d: Dictionary, nach: Vector3, s: float) -> void:
	if not d.has("weg") or d.get("nach", nach) != nach: d["weg"] = route(d["p"], nach); d["nach"] = nach
	var weg: Array = d["weg"]; var p: Vector3 = d["p"]
	while weg.size() > 1 and Vector2(weg[0].x - p.x, weg[0].z - p.z).length() < 3.0: weg.pop_front()
	var r: Vector3 = weg[0] - p; r.y = 0
	d["p"] = p + r.normalized() * minf(s, r.length())

## Reisende: bis zu 3 Passanten wandern zwischen zwei Orten und verschwinden am Ziel
const ROLES := ["bauer", "baeuerin_rot", "gelehrter", "schmied", "waldlaeufer"]
func _process(dt: float) -> void:
	if edges.is_empty() or world.caves == null: return
	_spawn_t -= dt
	for t in travelers.duplicate():
		if not is_instance_valid(t) or not t.alive() or t.route.is_empty():
			if is_instance_valid(t) and t.alive(): world.creatures.list.erase(t); t.queue_free()
			travelers.erase(t)
	if _spawn_t > 0.0 or travelers.size() >= 3: return
	_spawn_t = randf_range(25.0, 50.0)
	var e: Array = edges.pick_random()
	var p: Array = (e[2] as Array).duplicate()
	if randf() < 0.5: p.reverse()
	if p.size() < 4 or (p[0] as Vector3).distance_to(world.player.global_position) < 25.0: return
	var t = world.creatures.spawn("reisender", p[0], {"role": ROLES.pick_random()})
	t.route = p.slice(1)
	travelers.append(t)
