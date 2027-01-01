extends RefCounted
## Arbeitsstädte (Idee des Besitzers, 22.12.2026 – nicht aus der HTML-Fassung):
## Minenstadt, Holzfällerlager, Fischerdorf, Gutshof – je eine pro Typ und Reich.
## Sie produzieren 2,5× so viel wie ein normales Dorf, haben keine Mauer, aber viele Wachen.
## Feind-Stadt besiegt (alle Wachen tot) → beim Vorarbeiter: erobern, plündern oder niederbrennen.
## Eigene Stadt: Bewohner liefern die Spezialware ins Ortslager; eine Palisade kann gebaut werden (teuer, wird langsam errichtet).
## Technisch ist eine Arbeitsstadt ein Dorf ("t" = "v") mit Schlüssel "work" – Besitz, Bewohner, Lager, Karawane,
## Reichskriege, Karte und Speichern laufen dadurch über die vorhandene Dorf-Technik.

const KINDS := {
	"mine": {"nm": "Minenstadt", "goods": {"stone": 0.5, "ore": 0.35, "coal": 0.15},
		"names": ["Erzgrund", "Schwarzfels", "Kupferhang", "Tiefenstollen", "Eisenkuhle"]},
	"wood": {"nm": "Holzfällerlager", "goods": {"wood": 0.75, "plank": 0.25},
		"names": ["Tannenschlag", "Axtheim", "Harzbrunn", "Buchenhau", "Spanwald"]},
	"fish": {"nm": "Fischerdorf", "goods": {"fish": 1.0},
		"names": ["Netzwik", "Seeweiler", "Hechtufer", "Reusenbucht", "Möwenstrand"]},
	"farm": {"nm": "Gutshof", "goods": {"wheat": 0.55, "meat": 0.25, "wool": 0.2},
		"names": ["Kornhof", "Weidenau", "Ährenfeld", "Schafsgrund", "Lindenhof"]},
}
const RATE := 2.5            # je Bewohner gegenüber einem normalen Dorf (1 Stück/Minute)
const ENEMY_WORKERS := 4     # Feind-Städte arbeiten mit 4 Leuten in ihr eigenes Lager
const STOCK_CAP := 120       # mehr lagert eine Feind-Stadt nicht
const GUARDS := 6            # + 1 Hauptmann
const DAY := 1200.0          # ein Spieltag in Sekunden (main.gd tod_speed)
const RESPAWN := 2.0 * DAY   # neue Wachen 2 Tage nach dem Plündern
const PAL_COST := {"wood": 160, "stone": 40, "coin": 120}
const PAL_TIME := 900.0      # Sekunden Bauzeit (mit 1 Arbeiter ~10 Min, mit 4 ~7 Min) – bewusst aufwendig
const PAL_R := 15.0
const CART_MIN := 24         # ab so viel Ware schickt eine Feind-Stadt einen Lieferkarren in ihre Hauptstadt
const CART_CD := [900.0, 1500.0]   # Pause zwischen zwei Karren (s)
const CART_ESC := 2          # Begleitsoldaten

# ---------------------------------------------------------------- Erzeugen
static func generate(R, caps: Array, K: int) -> void:
	var world = R.world
	var rng := RandomNumberGenerator.new(); rng.seed = 424242 + world.world_seed   # eigener Zufall: alte Welten bleiben gleich
	if R.OP.neu(world):   # ab Fassung 6: nur wenige, weit auseinander, die Arten wechseln sich ab
		var arten: Array = KINDS.keys()
		for j in maxi(2, roundi(R.places.size() * 0.3)):
			var kd: String = arten[(j + world.world_seed) % arten.size()]; var q = _spot(R, caps[j % K], kd, rng)
			if q != null: _make(R, q, kd, j % K, rng)
		return
	for k in K:
		var cap: Vector3 = caps[k]
		for kind in KINDS:
			var q = _spot(R, cap, kind, rng)
			if q == null: continue
			_make(R, q, kind, k, rng)

static func _spot(R, cap: Vector3, kind: String, rng: RandomNumberGenerator):
	var world = R.world
	var best = null; var bs := -1e9
	var E: float = world.SIZE * 0.45
	var lc: Vector2 = world.lake_c()
	for i in 500:
		var a := rng.randf() * TAU; var r := rng.randf_range(70.0, 200.0) if not R.OP.neu(world) else rng.randf_range(110.0, 300.0)
		var q := cap + Vector3(cos(a), 0, sin(a)) * r
		if kind == "fish":   # Fischerdorf: rund um den See statt um die Hauptstadt
			q = Vector3(lc.x, 0, lc.y) + Vector3(cos(a), 0, sin(a)) * rng.randf_range(30.0, 90.0)
		if absf(q.x) > E or absf(q.z) > E: continue
		if Vector2(q.x - world.HUT_POS.x, q.z - world.HUT_POS.z).length() < 95.0: continue
		if kind != "fish" and world.in_lake(q, 13.0): continue
		if kind == "fish" and (world.h(q.x, q.z) < world.WATER_H + 0.8 or world.h(q.x, q.z) > world.WATER_H + (2.6 if i < 300 else 5.0)): continue   # flaches Ufer knapp über dem Wasser
		if not R._flat_ok(q, 12.0 if kind != "fish" else 9.0): continue
		if kind == "fish" and _shore(world, q) == null: continue         # Fischerdorf: Wasser in höchstens 26 m
		var ok := true
		for pl in R.places:
			if Vector2(pl["pos"].x - q.x, pl["pos"].z - q.z).length() < (62.0 if not R.OP.neu(world) else 110.0): ok = false; break
		if ok and world.creatures:
			for c in world.creatures.camps:
				if Vector2(c["pos"].x - q.x, c["pos"].z - q.z).length() < 45.0: ok = false; break
		if not ok: continue
		q.y = world.h(q.x, q.z)
		var score := rng.randf()
		if kind == "mine": score += q.y * 0.2                           # Minen am Berg
		elif kind == "farm" and R._flat_ok(q, 18.0): score += 3.0        # Höfe auf flachem Land
		elif kind == "wood": score += float(world.trees_near(q, 25.0)) * 0.1 if world.has_method("trees_near") else 0.0
		if score > bs: bs = score; best = q
	return best

## Erster Punkt Richtung Seemitte, an dem das Gelände unter dem Wasserspiegel liegt (null = kein Wasser nah genug)
static func _shore(world, c: Vector3):
	var lc: Vector2 = world.lake_c()
	var dir := Vector3(lc.x - c.x, 0, lc.y - c.z)
	if dir.length() < 1.0: return null
	dir = dir.normalized()
	for i in range(6, 27):
		var q := c + dir * float(i)
		if world.h(q.x, q.z) < world.WATER_H - 0.25: return q
	return null

static func _make(R, c: Vector3, kind: String, k: int, rng: RandomNumberGenerator) -> void:
	var world = R.world
	world.clear_area(c, 14.0)
	var root := Node3D.new(); R.add_child(root); root.position = c; root.set_meta("volk", R.volk_reich(k))
	var used: Array = R.places.map(func(p): return p["nm"])
	var nm: String = ""
	for n in KINDS[kind]["names"]:
		if not (n in used): nm = n; break
	if nm == "": nm = "%s %d" % [KINDS[kind]["names"][0], R.places.size()]
	nm = R._vname(k, "doerfer", nm)
	var pl := {"t": "v", "work": kind, "nm": nm, "pos": c, "own": false, "node": root, "npcs": [], "rel": 50, "realm": k,
		"stage": 0, "base": 0, "day0": world.creatures.day if world.creatures else 0, "slots": [], "houses": 0, "wall": null,
		"obs": [], "stock": {}, "guards": [], "a0": rng.randf() * TAU}
	var a0: float = pl["a0"]
	var flag = load("res://scripts/castle.gd").flag(R.realm_col(pl), 5.0)
	flag.position = Vector3(-2.0, world.h(c.x - 2.0, c.z - 1.5) - c.y, -1.5); root.add_child(flag); pl["flag"] = flag
	# zwei Wohnhäuser
	for i in 2:
		var a := a0 + PI * 0.65 + i * PI * 0.7
		_house(R, pl, c + Vector3(cos(a), 0, sin(a)) * 9.5, c)
	# Arbeitsplatz je Typ
	match kind:
		"mine": _mine(R, pl, c, a0)
		"wood": _wood(R, pl, c, a0, rng)
		"fish": _fish(R, pl, c)
		"farm": _farm(R, pl, c, a0)
	world.no_grass_px(c, 6.0)
	# Arbeiter + Vorarbeiter
	for i in 3:
		var male := rng.randf() < 0.7
		var s = world.settlers.spawn({"nm": (world.settlers.NAMES_M if male else world.settlers.NAMES_F).pick_random(), "male": male, "rec": false, "volk": R.volk_von(pl)},
			c + Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5)))
		s.villager = nm; s.wander_home = R._begehbar_bei(c)   # in der Mitte steht oft ein Stapel
		pl["npcs"].append(s)
	var fp: Vector3 = c + Vector3(2.5, 0, 1.5)
	var fm = world.settlers.spawn({"nm": "Vorarbeiter " + ["Gunther", "Barthel", "Lorenz", "Matthes", "Kaspar"].pick_random(), "male": true, "rec": false, "volk": R.volk_von(pl)}, fp)
	fm.villager = nm; fm.wander_home = fp; fm.set_meta("foreman", true)
	pl["npcs"].append(fm); pl["foreman"] = fm
	R.places.append(pl)
	garrison(R, pl)

static func _house(R, pl: Dictionary, gp: Vector3, c: Vector3) -> void:
	var world = R.world
	var hn: Node3D = load("res://scripts/house.gd").make(4, 4, "plaster", "wohnen", 0)
	var rot := atan2(c.x - gp.x, c.z - gp.z)
	var top: float = hn.ground_top(world, gp, rot, 4, 4)
	hn.position = Vector3(gp.x - c.x, top + 0.08 - c.y, gp.z - c.z); hn.rotation.y = rot
	(pl["node"] as Node3D).add_child(hn)
	var dc := Vector3(-0.7, 0, 3.0).rotated(Vector3.UP, rot)
	hn.add_ramp(top + 0.08 - world.h(gp.x + dc.x, gp.z + dc.z))
	world.clear_area(gp, 3.4); world.add_obstacle(gp, 2.6); world.no_grass(gp, Vector2(2.5, 2.5), rot)
	R._house_fx(hn, "wohnen", 4, 4, 0)
	pl["whouses"] = pl.get("whouses", []) + [hn]

static func _at(R, pl: Dictionary, n: Node3D, p: Vector3, rot := 0.0, obst := 0.0) -> Node3D:
	var c: Vector3 = pl["pos"]
	n.position = Vector3(p.x - c.x, R.world.h(p.x, p.z) - c.y, p.z - c.z); n.rotation.y = rot
	(pl["node"] as Node3D).add_child(n)
	if obst > 0.0: R.world.add_obstacle(p, obst, obst * 0.72 if obst < 1.5 else 0.0, 0.9)
	return n

static func _prop(R, pl: Dictionary, f: String, p: Vector3, size: float, rot := 0.0, obst := 0.0) -> Node3D:
	var P = load("res://scripts/pieces.gd")
	if size < 1.1:   # Fässer, Kisten: ebener Fleck, sonst versinken sie an der Stufe halb im Boden
		var q: Vector3 = R.world.flacher_fleck(p, size * 0.6)
		if q != Vector3.INF: p = q
	return _at(R, pl, P.fit(P.PR + f + ".gltf", size, size), p, rot, obst)

static func _mat(col: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = rough; return m

static func _boxm(sz: Vector3, col: Color, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = sz; b.material = _mat(col); mi.mesh = b
	mi.position = pos; mi.rotation = rot; return mi

static func _cylm(r: float, h: float, col: Color, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = r; cy.bottom_radius = r; cy.height = h
	cy.radial_segments = 8; cy.material = _mat(col); mi.mesh = cy; mi.position = pos; mi.rotation = rot; return mi

const WOOD := Color(0.42, 0.28, 0.16)
const DARKWOOD := Color(0.3, 0.2, 0.12)
const ROCK := Color(0.45, 0.43, 0.41)
const ORE := Color(0.32, 0.27, 0.25)

## Minenstadt: Stolleneingang mit Holzrahmen im Fels, Lore auf Schienen, Erzhaufen, Werkzeug
static func _mine(R, pl: Dictionary, c: Vector3, a0: float) -> void:
	var mp := c + Vector3(cos(a0), 0, sin(a0)) * 10.0
	var ent := Node3D.new(); ent.name = "Stollen"
	var rot := atan2(c.x - mp.x, c.z - mp.z)
	# Felsen hinter dem Eingang
	var P = load("res://scripts/pieces.gd")
	for i in 5:
		var rk: Node3D = P.fit("res://assets/nature/Rock_Medium_%d.gltf" % (i % 3 + 1), 5.0 + i * 0.5, 4.2, false)
		rk.position = Vector3(-3.6 + i * 1.8, -0.6, -2.6 - (i % 2) * 1.0); rk.rotation.y = i * 1.3; rk.scale = Vector3.ONE * (1.0 + (i % 2) * 0.35); ent.add_child(rk)
	ent.add_child(_boxm(Vector3(2.4, 2.4, 1.2), Color(0.06, 0.05, 0.05), Vector3(0, 1.2, -0.8)))   # dunkle Öffnung
	for x in [-1.3, 1.3]: ent.add_child(_boxm(Vector3(0.28, 2.8, 0.28), WOOD, Vector3(x, 1.4, -0.1)))
	ent.add_child(_boxm(Vector3(3.2, 0.32, 0.36), WOOD, Vector3(0, 2.86, -0.1)))
	for z in range(0, 7):   # Schienen aus dem Stollen
		ent.add_child(_boxm(Vector3(1.6, 0.08, 0.18), DARKWOOD, Vector3(0, 0.04, 0.2 + z * 0.8)))
	for x in [-0.45, 0.45]: ent.add_child(_boxm(Vector3(0.07, 0.08, 5.6), Color(0.35, 0.35, 0.38), Vector3(x, 0.1, 2.6)))
	# Lore mit Erz
	var cart := Node3D.new(); cart.position = Vector3(0, 0.2, 3.3)
	cart.add_child(_boxm(Vector3(1.1, 0.6, 1.4), Color(0.36, 0.33, 0.3), Vector3(0, 0.45, 0)))
	for i in 4: cart.add_child(_boxm(Vector3(0.35, 0.3, 0.35), ORE, Vector3(-0.25 + (i % 2) * 0.5, 0.82, -0.3 + (i / 2) * 0.6), Vector3(0.3 * i, 0.7 * i, 0)))
	for x in [-0.5, 0.5]:
		for z in [-0.45, 0.45]: cart.add_child(_cylm(0.16, 0.1, Color(0.2, 0.2, 0.22), Vector3(x, 0.15, z), Vector3(0, 0, PI / 2)))
	ent.add_child(cart)
	_at(R, pl, ent, mp, rot, 3.0)
	R.world.clear_area(mp, 4.5)
	# Erz- und Steinhaufen
	for j in 2:
		var hp := c + Vector3(cos(a0 + 0.9 + j * 0.5), 0, sin(a0 + 0.9 + j * 0.5)) * 7.0
		var pile := Node3D.new()
		for i in 7:
			pile.add_child(_boxm(Vector3(0.6, 0.45, 0.55), ORE if j == 0 else ROCK, Vector3(randf_range(-0.7, 0.7), 0.2 + (i / 4) * 0.35, randf_range(-0.6, 0.6)), Vector3(randf() * 0.6, randf() * TAU, 0)))
		_at(R, pl, pile, hp, 0.0, 1.1)
	_prop(R, pl, "Pickaxe_Bronze", c + Vector3(cos(a0 + 1.6), 0, sin(a0 + 1.6)) * 5.5, 1.0, a0)
	_prop(R, pl, "Crate_Wooden", c + Vector3(cos(a0 - 0.7), 0, sin(a0 - 0.7)) * 6.0, 0.9, a0, 0.6)
	_prop(R, pl, "Bucket_Metal", c + Vector3(cos(a0 - 0.9), 0, sin(a0 - 0.9)) * 6.6, 0.45, 0.0)

## Holzfällerlager: Stammstapel, Sägebock, Baumstümpfe, Hackklotz mit Axt
static func _wood(R, pl: Dictionary, c: Vector3, a0: float, rng: RandomNumberGenerator) -> void:
	for j in 2:
		var sp := c + Vector3(cos(a0 + j * 0.8), 0, sin(a0 + j * 0.8)) * 8.0
		var st := Node3D.new()
		for row in 3:
			for i in 4 - row:
				st.add_child(_cylm(0.26, 4.2, WOOD, Vector3(-0.8 + i * 0.54 + row * 0.27, 0.26 + row * 0.46, 0), Vector3(0, 0, PI / 2)))
		st.add_child(_boxm(Vector3(0.18, 1.2, 0.18), DARKWOOD, Vector3(-1.4, 0.6, 0.5)))
		st.add_child(_boxm(Vector3(0.18, 1.2, 0.18), DARKWOOD, Vector3(1.6, 0.6, 0.5)))
		_at(R, pl, st, sp, a0 + j * 0.8 + PI / 2, 2.2)
	# Sägebock mit Stamm
	var sb := Node3D.new()
	for x in [-0.9, 0.9]:
		sb.add_child(_boxm(Vector3(0.12, 1.0, 0.12), DARKWOOD, Vector3(x, 0.45, -0.25), Vector3(0.35, 0, 0)))
		sb.add_child(_boxm(Vector3(0.12, 1.0, 0.12), DARKWOOD, Vector3(x, 0.45, 0.25), Vector3(-0.35, 0, 0)))
	sb.add_child(_cylm(0.22, 2.8, WOOD, Vector3(0, 0.95, 0), Vector3(0, 0, PI / 2)))
	_at(R, pl, sb, c + Vector3(cos(a0 - 0.8), 0, sin(a0 - 0.8)) * 6.0, a0, 1.0)
	# Baumstümpfe rundherum (hier wurde schon geschlagen)
	for i in 6:
		var a := rng.randf() * TAU; var r := rng.randf_range(12.0, 17.0)
		_at(R, pl, _cylm(rng.randf_range(0.25, 0.4), 0.45, WOOD, Vector3(0, 0.2, 0)), c + Vector3(cos(a), 0, sin(a)) * r, 0.0, 0.4)
	var blk := Node3D.new(); blk.add_child(_cylm(0.35, 0.6, WOOD, Vector3(0, 0.3, 0)))
	_at(R, pl, blk, c + Vector3(cos(a0 - 1.4), 0, sin(a0 - 1.4)) * 5.0, 0.0, 0.5)
	_prop(R, pl, "Axe_Bronze", c + Vector3(cos(a0 - 1.4), 0, sin(a0 - 1.4)) * 5.0 + Vector3(0, 0.6, 0), 0.9, 0.4)

## Fischerdorf: Steg ins Wasser, Trockengestelle mit Fischen, Fässer, Netz
static func _fish(R, pl: Dictionary, c: Vector3) -> void:
	var world = R.world
	var wq = _shore(world, c)
	if wq == null: wq = c + Vector3.FORWARD * 12.0
	var dir: Vector3 = Vector3(wq.x - c.x, 0, wq.z - c.z).normalized()
	var P = load("res://scripts/pieces.gd")
	var sh: Vector3 = wq - dir * 1.2                       # Steg beginnt am Ufer und führt ins Wasser
	var j: Node3D = P.jetty()
	var jc: Vector3 = sh + dir * 3.6                         # Steg ist 8 m lang, Mitte 3,6 m im Wasser
	j.position = Vector3(jc.x - c.x, world.WATER_H - c.y, jc.z - c.z)
	j.rotation.y = atan2(dir.x, dir.z) + PI
	(pl["node"] as Node3D).add_child(j)
	pl["dock"] = sh
	var side := Vector3(-dir.z, 0, dir.x)
	for k in 2:   # Trockengestelle
		var rp := c + dir * 4.5 + side * (-3.0 + k * 6.0)
		var rack := Node3D.new()
		for x in [-1.2, 1.2]: rack.add_child(_boxm(Vector3(0.12, 1.7, 0.12), DARKWOOD, Vector3(x, 0.85, 0)))
		rack.add_child(_boxm(Vector3(2.6, 0.08, 0.08), DARKWOOD, Vector3(0, 1.62, 0)))
		for i in 6: rack.add_child(_boxm(Vector3(0.08, 0.42, 0.16), Color(0.55, 0.58, 0.6, 1), Vector3(-1.0 + i * 0.4, 1.32, 0), Vector3(0, 0, 0.08)))
		_at(R, pl, rack, rp, atan2(side.x, side.z), 0.9)
	_prop(R, pl, "Barrel", c + side * 5.0 - dir * 1.5, 0.95, 0.0, 0.5)
	_prop(R, pl, "Barrel", c + side * 5.8 - dir * 0.6, 0.95, 1.0, 0.5)
	_prop(R, pl, "Rope_2", c + side * -5.0 - dir * 1.0, 0.8, 0.3)

## Gutshof: drei Felder, Gehege, Kisten
static func _farm(R, pl: Dictionary, c: Vector3, a0: float) -> void:
	var P = load("res://scripts/pieces.gd")
	for k in 3:
		var fa := a0 - 0.5 + k * 0.62   # Felder vorn, Häuser hinten (a0+2,0 / a0+4,2)
		var fp := c + Vector3(cos(fa), 0, sin(fa)) * 13.0
		if R.world.in_lake(fp, 3.0): continue
		var hc: Array = [Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2)].map(func(o): return R.world.h(fp.x + o.x, fp.z + o.y))
		if hc.max() - hc.min() > 0.6: continue   # zu steil für einen Acker
		R.world.level_here(fp.x, fp.z, 3.2)   # Würfelstil: Acker liegt auf einer Blockhöhe
		var f: Node3D = P.field()
		_at(R, pl, f, fp, -fa)
		var hs: Array = [Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2), Vector2.ZERO].map(func(o): return R.world.h(fp.x + o.x, fp.z + o.y))
		f.position.y = hs.reduce(func(x, y): return x + y) / 5.0 - (pl["pos"] as Vector3).y + 0.02   # Mittel: Boden 0,3 m dick, schwebt nie und versinkt kaum
		P.field_crops(f, ["wheat", "carrot", "wheat"][k], 3)
		R.world.clear_area(fp, 3.8)
	var pp := c + Vector3(cos(a0 + 1.35), 0, sin(a0 + 1.35)) * 10.0
	R.world.level_here(pp.x, pp.z, 5.0)   # Würfelstil: Gehege steht eben, Zäune weder in der Luft noch in den Blöcken
	var pen: Node3D = P.pen()
	_at(R, pl, pen, pp, a0)
	R.world.clear_area(pp, 4.0)
	pl["penp"] = pp
	_prop(R, pl, "FarmCrate_Carrot", c + Vector3(cos(a0 + PI), 0, sin(a0 + PI)) * 5.0, 0.8, 0.2, 0.5)
	_prop(R, pl, "FarmCrate_Apple", c + Vector3(cos(a0 + PI + 0.3), 0, sin(a0 + PI + 0.3)) * 5.2, 0.8, 0.9, 0.5)

# ---------------------------------------------------------------- Wachen
static func garrison(R, pl: Dictionary) -> void:
	var world = R.world
	for g in pl.get("guards", []):
		if is_instance_valid(g): world.creatures.remove(g)
	pl["guards"] = []
	pl["open"] = false
	if pl["own"] or pl.get("burned", false) or world.creatures == null: return
	var fi: int = R.places.find(pl)
	var herald: Color = R.realm_col(pl)
	var c: Vector3 = pl["pos"]
	for i in GUARDS:
		var a := TAU * i / GUARDS
		var gp: Vector3 = c + Vector3(cos(a), 0, sin(a)) * 7.0; gp.y = world.h(gp.x, gp.z)
		var g = world.creatures.spawn("soldat", gp, {"volk": R.volk_von(pl), "herald": herald, "roam": 10.0, "leash": 34.0})
		g.home = c; g.fortress = fi
		pl["guards"].append(g)
	var cp: Vector3 = c + Vector3(-1.5, 0, 2.0); cp.y = world.h(cp.x, cp.z)
	var cap = world.creatures.spawn("ritter", cp, {"volk": R.volk_von(pl), "herald": herald})
	cap.home = c; cap.fortress = fi
	pl["guards"].append(cap)

## Alle Wachen tot: der Spieler entscheidet beim Vorarbeiter
static func defeated(R, pl: Dictionary) -> void:
	pl["open"] = true; pl["open_t"] = R.world.clock
	R.world.ui.banner("%s ist schutzlos" % pl["nm"], "Sprich mit dem Vorarbeiter: erobern, plündern oder niederbrennen.", "_swords")

# ---------------------------------------------------------------- Gespräch
static func talk(R, npc, pl: Dictionary) -> void:
	var world = R.world; var ui = world.ui
	var kn: String = KINDS[pl["work"]]["nm"]
	if pl.get("burned", false): return world.toast("%s liegt in Asche. Hier arbeitet niemand mehr." % pl["nm"])
	if pl["own"]:
		if npc in R.residents(pl) and npc != pl.get("foreman"): return R.res_menu(npc, pl)
		return own_menu(R, pl)
	if not pl.get("open", false):
		if npc == pl.get("foreman"):
			return world.toast("%s: „Das hier ist %s von %s. Fremde haben hier nichts verloren – die Wachen sehen dich.“" % [npc.nm, kn, R.tr(R.realm_name(pl))])
		return world.toast("%s: „Wir arbeiten hier für %s. Geh weiter.“" % [npc.nm, R.tr(R.realm_name(pl))])
	if npc != pl.get("foreman") and is_instance_valid(pl.get("foreman")):
		return world.toast("%s: „Sprich mit dem Vorarbeiter!“" % npc.nm)
	var body: VBoxContainer = ui.window("%s – %s" % [pl["nm"], kn], "_swords", 640.0, "Die Wachen sind besiegt. Was machst du mit der Stadt?")
	var st: String = _goods_txt(pl.get("stock", {}))
	world.settlers.ui_row(body, "Erobern", "Die Stadt arbeitet ab jetzt für dich (%s, 2,5× Ertrag) · +15 Ruhm" % _spec_txt(pl), func(): ui.close_window(); conquer(R, pl))
	world.settlers.ui_row(body, "Plündern", "Du nimmst das Lager mit (%s) + Münzen · Stadt bleibt beim Reich, liefert 3 Tage nichts · Ruf beim Reich sinkt" % (st if st != "" else "leer"), func(): ui.close_window(); plunder(R, pl))
	world.settlers.ui_row(body, "Niederbrennen", "Halbes Lager, Stadt für immer zerstört, das Reich wird geschwächt · −15 Ruhm, Ruf beim Reich sinkt stark", func(): ui.close_window(); burn(R, pl))

static func _spec_txt(pl: Dictionary) -> String:
	var NM: Dictionary = load("res://scripts/survival.gd").NM
	return ", ".join(KINDS[pl["work"]]["goods"].keys().map(func(k): return NM.get(k, k)))

static func _goods_txt(st: Dictionary) -> String:
	var NM: Dictionary = load("res://scripts/survival.gd").NM
	return ", ".join(st.keys().filter(func(k): return int(st[k]) > 0).map(func(k): return "%d %s" % [int(st[k]), NM.get(k, k)]))

static func conquer(R, pl: Dictionary) -> void:
	var world = R.world
	pl["own"] = true; pl["cq"] = world.clock; pl["open"] = false
	R._set_flag(pl, R.my_col())
	pl["wh"] = pl.get("stock", {}).duplicate(); pl["stock"] = {}   # das Lager gehört jetzt dir (Ortslager)
	R.fame += 15
	world.ui.banner("%s erobert" % pl["nm"], "Die %s arbeitet jetzt für dich – Ware landet im Ortslager." % KINDS[pl["work"]]["nm"], "_swords")
	world.toast("+15 Ruhm. Hol die Ware per Karawane (Tab → Siedlungen) oder lass dort eine Palisade bauen (Vorarbeiter).")

static func _rel_drop(R, pl: Dictionary, n: int) -> void:
	var d = R.world.diplomacy
	if d == null: return
	var k: int = int(pl.get("realm", -1))
	for i in R.places.size():   # Ruf bei allen Orten dieses Reichs
		if int(R.places[i].get("realm", -2)) == k: d.rel[i] = int(d.rel.get(i, 0)) - n

static func plunder(R, pl: Dictionary) -> void:
	var world = R.world
	var st: Dictionary = pl.get("stock", {})
	for k in st: if int(st[k]) > 0: world.surv.add(k, int(st[k]))
	var coins := 30 + randi() % 41
	world.surv.add("coin", coins)
	world.toast("💰 Geplündert: %s, %d Münzen." % [_goods_txt(st) if not st.is_empty() else "kein Lager", coins])
	pl["stock"] = {}; pl["pu"] = world.clock + 3.0 * DAY
	_rel_drop(R, pl, 15)
	R.fame = maxi(0, R.fame - 3)

static func burn(R, pl: Dictionary) -> void:
	var world = R.world
	var st: Dictionary = pl.get("stock", {})
	for k in st: if int(st[k]) / 2 > 0: world.surv.add(k, int(st[k]) / 2)
	pl["stock"] = {}; pl["burned"] = true; pl["open"] = false
	_rel_drop(R, pl, 35)
	R.fame = maxi(0, R.fame - 15)
	_ruin(R, pl, true)
	world.ui.banner("%s brennt" % pl["nm"], "Die Stadt ist zerstört – %s verliert eine wichtige Quelle." % R.tr(R.realm_name(pl)), "_swords", Color(0.85, 0.35, 0.2))

## Verbrannt: Häuser verkohlt, Rauch, Arbeiter fort, Flagge weg
static func _ruin(R, pl: Dictionary, live: bool) -> void:
	var world = R.world
	var char := _mat(Color(0.09, 0.075, 0.065), 1.0)
	for hn in pl.get("whouses", []):
		if not is_instance_valid(hn): continue
		for g in (hn as Node3D).find_children("*", "GeometryInstance3D", true, false): (g as GeometryInstance3D).material_override = char
		if live or randf() < 0.5: load("res://scripts/castle.gd").smoke(hn, Vector3(0, 3.0, 0), 1.4 if live else 0.6)
	for s in pl["npcs"]:
		if is_instance_valid(s):
			world.settlers.list.erase(s); s.queue_free()
	pl["npcs"] = []; pl["foreman"] = null
	if is_instance_valid(pl.get("flag")): (pl["flag"] as Node3D).visible = false

# ---------------------------------------------------------------- Eigene Stadt
static func own_menu(R, pl: Dictionary) -> void:
	var world = R.world; var ui = world.ui
	var kn: String = KINDS[pl["work"]]["nm"]
	var n: int = R.residents(pl).size()
	var body: VBoxContainer = ui.window("%s – %s" % [pl["nm"], kn], "_hammer", 640.0,
		"%d Arbeiter · liefern %s (je Arbeiter 2,5 Stück/Minute) ins Ortslager" % [n, _spec_txt(pl)])
	var wh: String = _goods_txt(pl.get("wh", {}))
	body.add_child(ui.lbl("Ortslager: " + (wh if wh != "" else "leer"), 15))
	world.settlers.ui_row(body, "Ware in die Hauptsiedlung schicken", "Eine Karawane bringt das Ortslager zu dir (Wegelagerer können sie überfallen)", func(): ui.close_window(); R.send_goods(pl))
	var pal: Dictionary = pl.get("pal", {})
	if pal.is_empty():
		var cost := "%d Holz, %d Stein, %d Münzen" % [PAL_COST["wood"], PAL_COST["stone"], PAL_COST["coin"]]
		world.settlers.ui_row(body, "Palisade bauen", "%s · wird von den Arbeitern Stück für Stück errichtet · Angriffe anderer Reiche halten deutlich öfter stand" % cost,
			func(): ui.close_window(); start_palisade(R, pl))
	elif not pal.get("done", false):
		body.add_child(ui.lbl("🔨 Palisade im Bau: %d %% (je mehr Arbeiter, desto schneller)" % int(float(pal.get("p", 0.0)) * 100.0), 15))
	else:
		body.add_child(ui.lbl("🛡 Palisade steht – Angriffe anderer Reiche halten deutlich öfter stand.", 15))

static func start_palisade(R, pl: Dictionary) -> void:
	var world = R.world; var s = world.surv
	for k in PAL_COST:
		if s.count(k) < int(PAL_COST[k]): return world.toast("Für die Palisade fehlt Material: %d Holz, %d Stein, %d Münzen." % [PAL_COST["wood"], PAL_COST["stone"], PAL_COST["coin"]])
	for k in PAL_COST: s.inv[k] = s.count(k) - int(PAL_COST[k])
	s.changed.emit()
	pl["pal"] = {"p": 0.0, "done": false}
	_pal_build(R, pl)
	world.toast("🔨 Palisade beauftragt – die Arbeiter von %s bauen sie jetzt auf." % pl["nm"])

## Palisade als Ring aus Pfählen; nur der gebaute Anteil ist sichtbar (und blockiert)
static func _pal_build(R, pl: Dictionary) -> void:
	var world = R.world
	var root: Node3D = pl["node"]
	if pl.has("paln") and is_instance_valid(pl["paln"]): (pl["paln"] as Node3D).queue_free()
	world.remove_obstacles(pl.get("palobs", []))
	var wn := Node3D.new(); wn.name = "Palisade"; root.add_child(wn); pl["paln"] = wn
	var p: float = float(pl["pal"].get("p", 0.0)) if not pl["pal"].get("done", false) else 1.0
	var c: Vector3 = pl["pos"]
	var n := 64; var gate_a: float = float(pl["a0"]) + PI   # Tor gegenüber dem Arbeitsplatz
	var built := int(n * p)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	var cy := CylinderMesh.new(); cy.top_radius = 0.13; cy.bottom_radius = 0.17; cy.height = 3.0; cy.radial_segments = 6
	cy.material = _mat(WOOD); mm.mesh = cy
	var xs: Array[Transform3D] = []
	var o0: int = world.obstacles.size()
	for i in built:
		var a := gate_a + 0.22 + (TAU - 0.44) * float(i) / float(n - 1)
		for s in 3:
			var aa := a + (s - 1) * (TAU - 0.44) / float(n - 1) / 3.0
			var q := c + Vector3(cos(aa), 0, sin(aa)) * PAL_R
			if world.in_lake(q, 0.2): continue
			xs.append(Transform3D(Basis(Vector3(0, 1, 0), aa).rotated(Vector3(cos(aa + PI / 2), 0, sin(aa + PI / 2)), randf_range(-0.04, 0.04)), Vector3(q.x - c.x, world.h(q.x, q.z) - c.y + 1.3, q.z - c.z)))
		var q2 := c + Vector3(cos(a), 0, sin(a)) * PAL_R
		if not world.in_lake(q2, 0.2): world.add_obstacle(q2, 0.55)
	pl["palobs"] = world.obstacles.slice(o0)
	mm.instance_count = xs.size()
	for i in xs.size(): mm.set_instance_transform(i, xs[i])
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; wn.add_child(mmi)

# ---------------------------------------------------------------- Takt (alle 14 s aus realm._process)
static func tick(R, dt: float) -> void:
	var world = R.world
	for pl in R.places:
		if not pl.has("work") or pl.get("burned", false): continue
		var goods: Dictionary = KINDS[pl["work"]]["goods"]
		if pl["own"]:
			var n: int = R.residents(pl).size()
			var acc: Dictionary = pl.get("wacc", {}); var wh: Dictionary = pl.get("wh", {})
			for k in goods:
				acc[k] = float(acc.get(k, 0.0)) + n * RATE * float(goods[k]) * dt / 60.0 * R._fac_mul(pl)
				var got := int(acc[k])
				if got > 0: acc[k] = float(acc[k]) - got; wh[k] = int(wh.get(k, 0)) + got
			pl["wacc"] = acc; pl["wh"] = wh
			# Palisade wächst mit den Arbeitern
			var pal: Dictionary = pl.get("pal", {})
			if not pal.is_empty() and not pal.get("done", false) and n > 0:
				var p0 := float(pal["p"])
				pal["p"] = minf(1.0, p0 + dt * (0.6 + 0.4 * n) / PAL_TIME)
				if int(p0 * 16) != int(float(pal["p"]) * 16) or float(pal["p"]) >= 1.0:   # in 16 Schritten sichtbar wachsen
					if float(pal["p"]) >= 1.0:
						pal["done"] = true
						world.toast("🛡 Die Palisade von %s ist fertig!" % pl["nm"])
					_pal_build(R, pl)
		else:
			if world.clock < float(pl.get("pu", -1.0)): continue          # geplündert: liefert nichts
			if pl.get("open", false):
				if world.clock > float(pl.get("open_t", 0.0)) + RESPAWN: garrison(R, pl)   # neue Wachen vom Reich
				continue
			var st: Dictionary = pl.get("stock", {}); var acc2: Dictionary = pl.get("wacc", {})
			for k in goods:
				acc2[k] = float(acc2.get(k, 0.0)) + ENEMY_WORKERS * RATE * float(goods[k]) * dt / 60.0
				var got2 := int(acc2[k])
				if got2 > 0: acc2[k] = float(acc2[k]) - got2; st[k] = mini(STOCK_CAP, int(st.get(k, 0)) + got2)
			pl["stock"] = st; pl["wacc"] = acc2
			if not pl.has("cart") and world.clock >= float(pl.get("cart_t", 300.0)) and st.values().reduce(func(a, b): return a + int(b), 0) >= CART_MIN:
				_send_cart(R, pl)

# ---------------------------------------------------------------- Lieferkarren (Feind-Städte → Hauptstadt ihres Reichs)
## Ziel: vor dem Tor der Hauptstadt. null, wenn das Reich keine Hauptstadt mehr hat (erobert)
static func _cart_goal(R, pl: Dictionary):
	var ci: int = int(R.realms[int(pl["realm"])].get("cap", -1)) if int(pl["realm"]) >= 0 and int(pl["realm"]) < R.realms.size() else -1
	if ci < 0 or R.places[ci]["own"]: return null
	var cp: Vector3 = R.places[ci]["pos"]; var tp: Vector3 = pl["pos"]
	var g := cp + Vector3(tp.x - cp.x, 0, tp.z - cp.z).normalized() * 31.0
	g.y = R.world.h(g.x, g.z)
	return g

static func _send_cart(R, pl: Dictionary) -> void:
	var world = R.world
	pl["cart_t"] = world.clock + randf_range(CART_CD[0], CART_CD[1])
	var goal = _cart_goal(R, pl)
	if goal == null or world.creatures == null: return
	var c: Vector3 = pl["pos"]
	var dg: Vector3 = (goal - c).normalized()
	var sp: Vector3 = c + dg * 9.0
	for t in 24:   # freien Startplatz suchen (nicht in Felsen, Häusern oder Wasser)
		var q: Vector3 = c + dg.rotated(Vector3.UP, (t % 6 - 2.5) * 0.35) * (9.0 + int(t / 6) * 3.0)
		if world.walkable(q) and world.walkable(q + dg * 1.0, q) and world.walkable(q + dg * 2.0, q + dg): sp = q; break
	sp.y = world.h(sp.x, sp.z)
	var cart = world.creatures.karawane(sp, {"nm": "Lieferkarren", "walk": 1.45, "run": 1.45})
	cart.home = goal
	if world.roads: cart.route = world.roads.route(sp, goal)
	cart.set_meta("wt_cart", true)
	var wag: Node3D = load("res://scripts/pieces.gd").fit("res://assets/village/Prop_Wagon.gltf", 2.0, 3.6)   # Wagen hinter dem Pferd, Deichsel nach vorn
	wag.position = Vector3(0, 0, -1.6); cart.add_child(wag)
	var esc := []
	var herald: Color = R.realm_col(pl)
	for i in CART_ESC:
		var ep: Vector3 = sp + Vector3(1.8 if i == 0 else -1.8, 0, -1.5); ep.y = world.h(ep.x, ep.z)
		var e = world.creatures.spawn("soldat", ep, {"volk": R.volk_von(pl), "herald": herald, "roam": 2.0, "leash": 26.0, "nm": "Karrenwache"})
		e.home = sp
		esc.append(e)
	pl["cart"] = {"c": cart, "esc": esc, "g": pl.get("stock", {}).duplicate(), "to": goal}
	pl["stock"] = {}
	if world.player.global_position.distance_to(c) < 140.0:
		world.toast("🛒 Ein Lieferkarren aus %s fährt mit %d Wachen zur Hauptstadt – Beute für Mutige!" % [pl["nm"], CART_ESC])

## Jeden Frame: Wachen laufen mit, Karren wartet auf Nachzügler, Ankunft oder Überfall auswerten
static func carts_tick(R) -> void:
	var world = R.world
	for pl in R.places:
		if not pl.has("cart"): continue
		var k: Dictionary = pl["cart"]
		var cart = k["c"]
		var esc: Array = (k["esc"] as Array).filter(func(e): return is_instance_valid(e) and e.alive())
		k["esc"] = esc
		if not is_instance_valid(cart) or not cart.alive():
			_cart_robbed(R, pl, k, cart); continue
		var cp: Vector3 = cart.global_position
		if Vector2(cp.x - k["to"].x, cp.z - k["to"].z).length() < 4.0:   # angekommen: Ware ist fürs Reich, Karren verschwindet
			for e in esc: world.creatures.remove(e)
			world.creatures.remove(cart); pl.erase("cart"); continue
		var wait := false
		for i in esc.size():
			var e = esc[i]
			var side := Vector3(1.8 if i == 0 else -1.8, 0, 0).rotated(Vector3.UP, cart.rotation.y)
			if not e.aggro: e.home = cp + side - (k["to"] - cp).normalized() * 1.5
			e.spec["leash"] = 26.0 if e.aggro else 4.0   # kurze Leine = läuft mit; im Kampf lang
			if e.aggro or e.global_position.distance_to(cp) > 7.0: wait = true   # kämpft oder hängt hinterher
		if wait and not cart.has_meta("stop"): cart.set_meta("stop", [cart.route, cart.home]); cart.route = []; cart.home = cp
		elif not wait and cart.has_meta("stop"):
			var st: Array = cart.get_meta("stop"); cart.route = st[0]; cart.home = st[1]; cart.remove_meta("stop")

static func _cart_robbed(R, pl: Dictionary, k: Dictionary, cart) -> void:
	var world = R.world
	var near: bool = is_instance_valid(cart) and world.player.global_position.distance_to(cart.global_position) < 25.0
	if cart != null and not is_instance_valid(cart): near = true   # schon entfernt: Spieler war dran
	for e in k["esc"]:
		e.home = pl["pos"]   # übrige Wachen kehren heim
	if near and not (k["g"] as Dictionary).is_empty():
		var g: Dictionary = k["g"]
		for it in g: world.surv.add(it, int(g[it]), false)
		world.surv.changed.emit()
		var NM: Dictionary = load("res://scripts/survival.gd").NM
		world.toast("💰 Lieferkarren aus %s überfallen: %s" % [pl["nm"], ", ".join(g.keys().map(func(x): return "%d %s" % [int(g[x]), NM.get(x, x)]))])
		_rel_drop(R, pl, 10)
		R.fame = maxi(0, int(R.fame) - 2)
	if is_instance_valid(cart): world.creatures.remove(cart)
	pl.erase("cart")

# ---------------------------------------------------------------- Speichern
static func save(R) -> Array:
	return R.places.map(func(p): return {} if not p.has("work") else {"st": _stock_with_cart(p), "o": p.get("open", false), "ot": p.get("open_t", 0.0),
		"pu": p.get("pu", -1.0), "b": p.get("burned", false), "pal": p.get("pal", {}), "wa": p.get("wacc", {})})

static func _stock_with_cart(p: Dictionary) -> Dictionary:
	var st: Dictionary = p.get("stock", {}).duplicate()
	if p.has("cart"):
		for k in p["cart"]["g"]: st[k] = int(st.get(k, 0)) + int(p["cart"]["g"][k])
	return st

static func load_state(R, arr: Array) -> void:
	for i in mini(arr.size(), R.places.size()):
		var p: Dictionary = R.places[i]
		var d = arr[i]
		if not p.has("work") or typeof(d) != TYPE_DICTIONARY or (d as Dictionary).is_empty(): continue
		p["stock"] = d.get("st", {}); p["pu"] = minf(float(d.get("pu", -1.0)), R.world.clock + 3.0 * DAY); p["wacc"] = d.get("wa", {})
		p["pal"] = d.get("pal", {})
		if not (p["pal"] as Dictionary).is_empty(): _pal_build(R, p)
		if bool(d.get("b", false)):
			p["burned"] = true; garrison(R, p); _ruin(R, p, false)
		elif bool(d.get("o", false)) and not p["own"]:
			for g in p.get("guards", []):
				if is_instance_valid(g): R.world.creatures.remove(g)
			p["guards"] = []; p["open"] = true; p["open_t"] = minf(float(d.get("ot", 0.0)), R.world.clock)   # alte Stände ohne gespeicherte Spieluhr
