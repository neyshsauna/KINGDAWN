extends RefCounted
## Siedlungen ab Geländefassung 6 (28.12., Wunsch des Besitzers): wenige Orte mit viel Abstand, je nach Entwicklung klein, groß oder riesig.
## Häuser stehen beidseits der Wege, Felder liegen auf Lichtungen neben den Toren. Ältere Welten behalten ihre Dörfer (realm._village_layout).
## pl["mx"] = wie groß der Ort werden kann, pl["stage"] = wie groß er gerade ist. Straßen, Tore und Felder richten sich von Anfang an nach mx.

const RAD := [21.0, 32.0, 46.0]      # bebauter Radius: Weiler, Dorf, Stadt
const MAUER := [21.0, 35.0, 49.0]    # Mauerring (Weiler ohne Mauer)
const KANTEN := [10, 12, 16]
const HAEUSER := [5, 11, 24]
const NM := ["Weiler", "Dorf", "Stadt"]
const LEUTE := [6, 10, 16]
const ABST := [200.0, 175.0, 150.0, 130.0]   # Abstand der Ortsmitten, der Reihe nach lockerer, bis genug Orte Platz haben (bis 3.97: 74 m)

static func neu(world) -> bool: return world.terr >= 6
## Burgen und Dörfer zusammen: 768 m 10, 1024 m 14, 1536 m 22 (vorher 19 / 27 / 46)
static func anzahl(world) -> int: return roundi(6.0 * pow(world.area_f() / 2.56, 0.6))
static func groesse(pl: Dictionary) -> String: return NM[clampi(int(pl.get("stage", 0)), 0, 2)]
static func umkreis(pl: Dictionary) -> float: return float(pl.get("rad", 24.0 if pl["t"] == "v" else 26.0))
static func _d(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()

static func orte(R, rng: RandomNumberGenerator) -> Array:
	var world = R.world; var E: float = world.SIZE * 0.42; var n := anzahl(world); var out := []
	for ab in ABST:
		for i in 6000:
			if out.size() >= n: return out
			var q := Vector3(rng.randf_range(-E, E), 0, rng.randf_range(-E, E))
			if _d(q, world.HUT_POS) < 115.0 or world.in_lake(q, 52.0): continue
			if out.any(func(o): return _d(o, q) < ab) or world.creatures.camps.any(func(c): return _d(c["pos"], q) < 80.0): continue
			if not R._flat_ok(q, 20.0, 2.6) or not R._flat_ok(q, 34.0, 5.5): continue
			q.y = world.h(q.x, q.z); out.append(q)
	return out

## Dorfplätze → [Platz, größte Stufe, Stufe jetzt, Richtung der Hauptstraße (zum nächsten Nachbarn)], flachste zuerst riesig
static func staffeln(R, spots: Array, alle: Array) -> Array:
	var w := []
	for q in spots:
		var hs := []
		for r in [24.0, 36.0, 46.0]:
			for k in 12: hs.append(R.world.h(q.x + cos(k * TAU / 12.0) * r, q.z + sin(k * TAU / 12.0) * r))
		w.append([hs.max() - hs.min() + (50.0 if hs.min() < R.world.WATER_H + 0.4 else 0.0), q])
	w.sort_custom(func(a, b): return a[0] < b[0])
	var riesig := maxi(1, roundi(w.size() * 0.25)); var gross := maxi(1, roundi(w.size() * 0.4)); var out := []
	for i in w.size():
		var q: Vector3 = w[i][1]; var platz: bool = w[i][0] < 9.0
		var mx := 2 if (i < riesig or i < riesig + gross) and platz else 1
		var st := 2 if i < riesig and platz else (1 if i < riesig + gross else 0)
		var nb := Vector3.ZERO; var bd := 1e9
		for o in alle: if o != q and _d(o, q) < bd: bd = _d(o, q); nb = o
		out.append([q, mx, st, atan2(nb.z - q.z, nb.x - q.x)])
	return out

# ---------------- Straßen und Häuser ----------------
static func plan(R, pl: Dictionary, c: Vector3, ga: float, rng: RandomNumberGenerator) -> void:
	var mx: int = pl["mx"]; var u := Vector3(cos(ga), 0, sin(ga)); var v := Vector3(-u.z, 0, u.x)
	var Rm: float = MAUER[mx]; var tor: float = Rm * cos(PI / KANTEN[mx])
	pl["layout"] = "wege"; pl["wallR"] = Rm + 1.5; pl["rad"] = RAD[mx]
	pl["doors"] = [c + u * (tor + 6.0), c - u * (tor + 6.0)]; pl["door"] = pl["doors"][0]
	# Hauptstraße von Tor zu Tor, leicht geschwungen, am Brunnen vorbei
	var ph := rng.randf() * TAU; var st := []; var hs := []; var L := tor + 6.0
	for i in 41:
		var t := lerpf(-L, L, i / 40.0)
		var aus := clampf((tor - 5.0 - absf(t)) / 9.0, 0.0, 1.0)
		hs.append(c + u * t + v * (2.5 * exp(-pow(t / 5.0, 2.0)) + 2.6 * sin(t * 0.13 + ph) * aus * clampf(absf(t) / 10.0, 0.0, 1.0)))
	st.append(hs)
	var quer: float = RAD[mx] - 5.0 if mx > 0 else 15.0
	for s in [1.0, -1.0]:   # Querstraße, beide Hälften
		var q := []; var p2 := rng.randf() * TAU
		for i in 13:
			var t := lerpf(4.0, quer, i / 12.0); q.append(c + v * s * t + u * 1.8 * sin(t * 0.15 + p2) * clampf((t - 4.0) / 8.0, 0.0, 1.0))
		st.append(q)
	if mx == 2:   # Stadt: je eine Gasse gleichlaufend zur Hauptstraße
		for s in [1.0, -1.0]:
			var q := []; var p3 := rng.randf() * TAU
			for i in 21:
				var t := lerpf(-34.0, 34.0, i / 20.0); q.append(c + v * s * (24.0 + 1.6 * sin(t * 0.14 + p3)) + u * t)
			st.append(q)
	pl["streets"] = st
	# Bauplätze: alle Meter beidseits jeder Straße, von innen nach außen vergeben → der Ort wächst entlang der Wege
	var dicht := []; var plaetze := []; var aussen := []
	for li in st.size():
		for i in range(1, st[li].size()):
			var a: Vector3 = st[li][i - 1]; var b: Vector3 = st[li][i]; var k := maxi(1, roundi(a.distance_to(b)))
			for j in k:
				var q: Vector3 = a.lerp(b, float(j) / k); dicht.append(q); var r := _d(q, c)
				if r < 6.0 or r > RAD[mx]: continue
				var n := Vector3(-(b - a).z, 0, (b - a).x).normalized()
				for s in [1.0, -1.0]: plaetze.append([r + rng.randf_range(0.0, 7.0), q, n * s])
				if r > 15.0: for s in [1.0, -1.0]: aussen.append([rng.randf(), q, n * s])   # Stadthäuser verteilen sich auf alle Gassen
	plaetze.sort_custom(func(x, y): return x[0] < y[0]); aussen.sort_custom(func(x, y): return x[0] < y[0])
	var occ := [[c, 5.2]]
	for k in 2: occ.append([c - v * 3.7 + u * (2.7 if k == 0 else -2.7), 3.1])   # Marktstände
	var cand := []; var not_ := 0
	while cand.size() < HAEUSER[mx]:
		var i := cand.size(); var stufe := 0 if i < HAEUSER[0] else (1 if i < HAEUSER[1] else 2)
		var sz: Array = [4, 4] if i == 4 else ([6, 6] if i == 6 else [[4, 6], [6, 6], [4, 6], [6, 6], [4, 4]][rng.randi() % 5])   # 4 Schmiede, 6 Taverne
		var best := []
		for steil in [2.2, 3.4]:
			for pz in (plaetze if stufe < 2 else aussen + plaetze):
				var p: Vector3 = pz[1] + pz[2] * (3.0 + float(sz[1]) * 0.5 + absf(sin(pz[0] * 7.0)) * 1.1); var rot := atan2(-pz[2].x, -pz[2].z) + sin(pz[0] * 13.0) * 0.07
				if _passt(R.world, c, p, rot, sz, RAD[stufe], occ, dicht, steil): best = [p, rot]; break
			if not best.is_empty(): break
			not_ += 1
		if best.is_empty(): break
		var d: Vector3 = best[0] - c; occ.append([best[0], maxf(sz[0], sz[1]) * 0.55 + 0.9])
		cand.append([atan2(d.z, d.x), Vector2(d.x, d.z).length(), sz, best[1], i])
	pl["slots"] = cand; pl["layout_fb"] = not_
	pl["lanes"] = R._tuerpfade(cand, st, c)

static func _passt(world, c: Vector3, p: Vector3, rot: float, sz: Array, rmax: float, occ: Array, dicht: Array, steil: float) -> bool:
	if _d(p, c) + maxf(sz[0], sz[1]) * 0.6 > rmax: return false
	var rr := maxf(sz[0], sz[1]) * 0.55 + 0.9
	for o in occ: if _d(p, o[0]) < rr + float(o[1]): return false
	if world.in_lake(p, 4.0): return false
	var fw := Vector3(sin(rot), 0, cos(rot)); var rt := Vector3(fw.z, 0, -fw.x)
	for q in dicht:   # keine Straße durchs Haus, vor der Tür bleibt Platz
		var d: Vector3 = q - p
		if absf(d.dot(rt)) < sz[0] * 0.5 + 1.3 and absf(d.dot(fw)) < sz[1] * 0.5 + 1.3: return false
	var hs := []
	for e in [[-1, -1], [1, -1], [-1, 1], [1, 1], [0, 0]]:
		var q: Vector3 = p + rt * (e[0] * sz[0] * 0.5) + fw * (e[1] * sz[1] * 0.5); hs.append(world.h(q.x, q.z))
	return hs.max() - hs.min() <= steil and hs.min() > world.WATER_H + 0.4

# ---------------- Felder und Mühle ----------------
static func baeume(world, p: Vector3, r: float) -> int:
	var n := 0
	for gz in range(floori((p.z - r) / 8.0), floori((p.z + r) / 8.0) + 1):
		for gx in range(floori((p.x - r) / 8.0), floori((p.x + r) / 8.0) + 1):
			for i in world._tree_grid.get(Vector2i(gx, gz), []):
				if world.trees[i]["alive"] and _d(world.trees[i]["t"].origin, p) < r: n += 1
	return n

## n Plätze neben den Wegen vor den Toren: eben, trocken und dort, wo am wenigsten Bäume stehen
static func felder(world, pl: Dictionary, c: Vector3, ga: float, n: int) -> Array:
	var Rm: float = MAUER[pl["mx"]]; var cand := []
	for s in [0.0, PI]:
		for k in range(-9, 10):
			for r in [Rm + 9.0, Rm + 17.0, Rm + 25.0]:
				var da := k * 0.075; var q: Vector3 = c + Vector3(cos(ga + s + da), 0, sin(ga + s + da)) * r
				if absf(sin(da) * r) < 7.0 or world.in_lake(q, 8.0) or world.h(q.x, q.z) < world.WATER_H + 0.6: continue
				if maxf(absf(q.x), absf(q.z)) > world.SIZE * 0.47: continue
				var g: Vector2 = world.ground_span(q.x - 4.0, q.z - 4.0, q.x + 4.0, q.z + 4.0)
				cand.append([baeume(world, q, 13.0) * 1.0 + (g.y - g.x) * 4.0 + absf(da) * 3.0 + (r - Rm) * 0.08, q])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	var out := []
	for e in cand:
		if out.size() >= n: break
		if out.all(func(o): return _d(o, e[1]) > (9.5 if pl["mx"] == 0 else 11.5)): out.append(e[1])
	return out
