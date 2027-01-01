extends Node3D
## Reich: Nachbardörfer (Händler, Schutzbrief), Festungen (erobern), Titel (Thron), Bittsteller, Belagerungen, Einkommen, Ruhm.
## Regeln und Texte nach Kingdawn 1.43 (TTL/TTQ, EVS, TR-Preise).

const House := preload("res://scripts/house.gd")
const Pieces := preload("res://scripts/pieces.gd")
const Castle := preload("res://scripts/castle.gd")

const TTL := ["Anführer", "Häuptling", "Freiherr", "Graf", "Herzog", "König"]
## Händlerpreise (Original TR) in Münzen pro Stück
const TR := {"fish": 3, "cfish": 7, "cloth": 14, "leather": 16, "milk": 3, "wool": 5, "egg": 2, "wheat": 2, "flour": 4, "bread": 6, "carrot": 2,
	"potato": 2, "pumpkin": 6, "soup": 9, "roast": 12, "bone": 3, "wood": 2, "stone": 3, "ore": 6, "coal": 3, "ibar": 14, "gold": 12, "gbar": 35,
	"hide": 8, "honey": 4, "met": 7, "meat": 3, "cmeat": 5, "arw": 1, "berry": 1, "star": 45, "spice": 6}
## Wappenfarben der Festungen (Wappenröcke, Schilde): Krapprot, Waidblau, Grün, Schwarz-Gold
const HERALD := [Color(0.55, 0.12, 0.1), Color(0.18, 0.28, 0.55), Color(0.2, 0.38, 0.2), Color(0.14, 0.13, 0.12)]
const VNAMES := ["Sonnfeld", "Kaltenbach", "Eichenau", "Lindhof", "Birkenried", "Mühlbach", "Tannwald", "Hohenau", "Wiesental", "Erlenbrunn", "Steinfurt", "Moosbach"]
const VNAMES2 := ["Ahrenfeld", "Buchwald", "Dornbach", "Ebersgrund", "Falkenau", "Grünthal", "Haselried", "Immenhof", "Kirschau", "Lerchenfeld", "Marienbrunn", "Neuweiler", "Ottersbach", "Pappelhain", "Quellental", "Rehwinkel", "Silberbach", "Talheim", "Ulmenrode", "Weißdorn", "Zwölfeichen", "Amselgrund", "Brunnthal", "Distelfeld", "Espenau", "Fuchsried"]
const FNAMES2 := ["Burg Hohenfels", "Feste Sturmwacht", "Burg Adlerhorst", "Feste Dunkelstein", "Burg Löwenberg", "Burg Greifenau", "Feste Bärentor", "Burg Kronstein", "Feste Rotenfels", "Burg Nebelgrat", "Burg Silberzinne", "Feste Wehrheim"]
const FNAMES := ["Burg Rabenstein", "Feste Grauwall", "Burg Wolfseck", "Burg Falkenhorst", "Feste Eisenhang", "Burg Drachenfels", "Feste Schwarzwasser"]

var world
var places: Array = []      # {t:"v"|"f", nm, pos, own, node, guards[], ...}
var rank := 0
var fame := 0
var EVS: Array = []
var _inc_t := 0.0
var _pet_t := 120.0
var _siege_t := 0.0        # Spieltage seit der letzten Belagerung
var _siege_tod := -1.0
var _warn: Dictionary = {}
var petitioner = null
var _pet_last := ""      # letzter Bittsteller-Fall (Web S.ptL), kommt nicht zweimal nacheinander

## Reiche der großen Welt (Name, Wappenfarbe aus HERALD) – jedes hat eine Königsburg, Burgen und Dörfer
const REALM_NM := ["Königreich Aldmark", "Herzogtum Grauland", "Fürstentum Waldeck", "Mark Eisenhain"]
const REALM_COL := [1, 0, 2, 3]
var realms: Array = []      # {nm, col, cap}
var mills: Array = []       # Mühlenflügel in fremden Orten (drehen sich)
var _grow_t := 20.0

func setup(w) -> void:
	world = w
	if Engine.has_meta("new_fc"): arms["c"] = int(Engine.get_meta("new_fc")); Engine.remove_meta("new_fc")   # neue Welt: Fraktion aus der Charakter-Erstellung
	EVS = JSON.parse_string(FileAccess.get_file_as_string("res://data/original_forschung.json"))["EVS"]
	if world.SIZE > 320.0: _setup_big()
	else: _setup_small()
	# Zusammenfassen + Sichtweite: ferne Orte nicht zeichnen (Leistung, v. a. Handy/Tablet)
	for pl in places:
		pl["flag"].set_meta("nomerge", true)
		load("res://scripts/merge.gd").merge(pl["node"])
		for m in pl["node"].find_children("*", "GeometryInstance3D", true, false):
			view_range(m, 210.0)
			(m as GeometryInstance3D).visibility_range_end_margin = 10.0
	world.grass_commit()

## alte Welt (320 m, alte Spielstände): 2 Dörfer + 2 Festungen wie bisher, nur schöner gebaut
func _setup_small() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 90210 + world.world_seed
	var spots := []
	for k in 4:
		var p := Vector3.INF
		for i in 800:
			var a := rng.randf() * TAU; var r := rng.randf_range(95.0 if i < 400 else 70.0, world.SIZE * 0.44 if i < 400 else world.SIZE * 0.6)
			var q: Vector3 = world.HUT_POS + Vector3(cos(a) * r, 0, sin(a) * r)
			if absf(q.x) > world.SIZE * 0.44 or absf(q.z) > world.SIZE * 0.44: continue
			if world.in_lake(q, 25.0) or not _flat_ok(q, 16.0): continue
			var far := true
			for o in spots:
				if o.distance_to(q) < 75.0: far = false
			for c in world.creatures.camps:
				if c["pos"].distance_to(q) < 50.0: far = false
			if far: p = q; break
		if p == Vector3.INF: continue
		p.y = world.h(p.x, p.z)
		spots.append(p)
		# alte Welt: feste Namen; Zufallswelt: Namen gemischt
		var vi: int = k if world.world_seed == 0 else (k * 5 + world.world_seed) % VNAMES.size()
		var fi: int = k - 2 if world.world_seed == 0 else ((k - 2) * 3 + world.world_seed) % FNAMES.size()
		if k < 2: _make_village(p, VNAMES[vi], -1, 0 if world.world_seed == 0 else rng.randi_range(0, 2), rng)
		else: _make_fortress(p, FNAMES[fi], -1, "old")

## große Welt: 3 Reiche mit Königsburg, weitere Burgen, viele Dörfer (Mauern je nach Stufe)
const WT := preload("res://scripts/worktowns.gd")
const OP := preload("res://scripts/ortsplan.gd")
func _setup_big() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 90210 + world.world_seed
	var E: float = world.SIZE * 0.43
	# Orte wachsen mit der Welt, aber langsamer als die Fläche (1024 m: 10 Burgen, 17 Dörfer). Alte Welten: höchstens 16 Plätze wie bisher
	var gr: float = world.area_f() / 2.56; var neu: bool = world.terr >= 3
	var maxs := 16 if not neu else roundi(5.0 * sqrt(gr)) + roundi(6.0 * pow(gr, 0.75))
	var weit: bool = OP.neu(world)   # ab Fassung 6: wenige Orte, viel Abstand, drei Größen (ortsplan.gd)
	var spots: Array = OP.orte(self, rng) if weit else []
	for i in 0 if weit else (6000 if not neu else 20000):
		if spots.size() >= maxs: break
		var q := Vector3(rng.randf_range(-E, E), 0, rng.randf_range(-E, E))
		if Vector2(q.x - world.HUT_POS.x, q.z - world.HUT_POS.z).length() < 85.0: continue
		if world.in_lake(q, 32.0) or not _flat_ok(q, 20.0, 2.6 if world.terr >= 2 else 4.5): continue   # neue Welten haben genug Ebenen für Dörfer und Burgen
		var far := true
		for o in spots:
			if Vector2(o.x - q.x, o.z - q.z).length() < 74.0: far = false; break
		for c in world.creatures.camps:
			if Vector2(c["pos"].x - q.x, c["pos"].z - q.z).length() < 50.0: far = false
		if far: q.y = world.h(q.x, q.z); spots.append(q)
	var alle := spots.duplicate()
	var K := clampi(spots.size() / 4 if not weit else roundi(spots.size() / 3.4), 2 if weit and spots.size() >= 4 else 1, 4 if neu and gr > 3.0 else 3)
	var nf := maxi(K, roundi(2.0 * world.area_f()) if not neu else roundi(spots.size() * (0.37 if not weit else 0.45)))
	var nv := roundi(2.0 * world.area_f()) + 1 if not neu else maxs
	# Hauptstädte möglichst weit auseinander (und weg vom Start)
	var caps := []
	var mind := func(q: Vector3, arr: Array) -> float:
		var m := 1e9
		for o in arr: m = minf(m, Vector2(o.x - q.x, o.z - q.z).length())
		return m
	while caps.size() < nf and not spots.is_empty():
		var best: Vector3 = spots[0]; var bd := -1.0
		for q in spots:
			var d: float = mind.call(q, caps) if not caps.is_empty() else Vector2(q.x - world.HUT_POS.x, q.z - world.HUT_POS.z).length()
			if d > bd: bd = d; best = q
		caps.append(best); spots.erase(best)
	for k in K: realms.append({"nm": REALM_NM[(k + world.world_seed) % REALM_NM.size()], "col": HERALD[REALM_COL[(k + world.world_seed) % 4]], "cap": -1})
	if world.terr >= 4:   # Völker: das Reich mit der grünsten Hauptstadt ist römisch (nur neue Welten)
		var rk := 0; var bg := -1.0
		for k in K:
			var gras: float = Biome.anteile(caps[k].x, caps[k].z)[0]
			if gras > bg: bg = gras; rk = k
		realms[rk].merge({"nm": Volk.V["rom"]["nm"], "col": Volk.V["rom"]["col"], "volk": "rom"}, true)
		if world.terr >= 5 and K > 1:   # Osmanen: das Reich, dessen Hauptstadt der Wüste am nächsten liegt
			var ok := -1; var bw := -INF; var wr := Vector2(cos(Biome._ban[2]), sin(Biome._ban[2])) if Biome.an else Vector2.RIGHT
			for k in K:
				if k == rk: continue
				var w: float = Biome.anteile(caps[k].x, caps[k].z)[2] * 3.0 + Vector2(caps[k].x, caps[k].z).normalized().dot(wr)
				if w > bw: bw = w; ok = k
			realms[ok].merge({"nm": Volk.V["osm"]["nm"], "col": Volk.V["osm"]["col"], "volk": "osm"}, true)
	var near_realm := func(q: Vector3) -> int:
		var bi := 0; var bd := 1e9
		for k in K:
			var d := Vector2(caps[k].x - q.x, caps[k].z - q.z).length()
			if d < bd: bd = d; bi = k
		return bi
	for i in caps.size():
		var k: int = i if i < K else near_realm.call(caps[i])
		if i < K: realms[k]["cap"] = places.size()
		_make_fortress(caps[i], _vname(k, "burgen", _name(FNAMES, FNAMES2, i, i * 3 + world.world_seed)), k, "cap" if i < K else "fort")
	if weit:
		var dz: Array = OP.staffeln(self, spots, alle); var reich: Array = dz.map(func(e): return near_realm.call(e[0]))
		for k in K:   # jedes Reich hat mindestens ein Dorf (Heimat im Volk-Modus)
			if reich.has(k): continue
			var bi := -1; var bd := 1e9
			for i in dz.size():
				var d := Vector2(dz[i][0].x - caps[k].x, dz[i][0].z - caps[k].z).length()
				if reich.count(reich[i]) > 1 and d < bd: bd = d; bi = i
			if bi >= 0: reich[bi] = k
		for i in dz.size():
			_make_village(dz[i][0], _vname(reich[i], "doerfer", _name(VNAMES, VNAMES2, i, i * 5 + world.world_seed)), reich[i], dz[i][2], rng, dz[i][1], dz[i][3])
	for i in 0 if weit else mini(nv, spots.size()):
		var q: Vector3 = spots[i]
		_make_village(q, _vname(near_realm.call(q), "doerfer", _name(VNAMES, VNAMES2, i, i * 5 + world.world_seed)), near_realm.call(q), rng.randi_range(0, 2), rng)
	WT.generate(self, caps, K)   # Arbeitsstädte (je Typ und Reich) – eigener Zufall, ganz am Ende: alte Orte bleiben gleich
	print("Reiche: ", K, " Orte: ", places.size(), " (Burgen ", caps.size(), ", Dörfer ", mini(nv, spots.size()), ", Arbeitsstädte ", places.filter(func(p): return p.has("work")).size(), ")")

## Volk eines Ortes bzw. Reichs ("" = Ritterreich). Eroberte Orte behalten ihre Bauten, nur die Besatzung wechselt.
func volk_reich(k: int) -> String: return String(realms[k].get("volk", "")) if k >= 0 and k < realms.size() else ""
func volk_von(pl: Dictionary) -> String: return volk_reich(int(pl.get("realm", -1)))
func _vname(k: int, liste: String, sonst: String) -> String:
	var v := volk_reich(k)
	if v == "": return sonst
	for n in Volk.V[v][liste]: if place_by_name(n) == null: return n
	return sonst

## Ortsname: erst die bisherigen (gleiche Reihenfolge wie früher), danach die neuen – jeder nur einmal
static func _name(a: Array, b: Array, i: int, z: int) -> String:
	if i < a.size(): return a[z % a.size()]
	var j := i - a.size()
	return b[j % b.size()] if j < b.size() else "%s %d" % [b[j % b.size()], j / b.size() + 1]

func place_by_name(nm: String):
	for pl in places:
		if pl["nm"] == nm: return pl
	return null

func realm_col(pl: Dictionary) -> Color:
	if pl.get("reb", false): return world.aufstand.FARBE
	var k: int = int(pl.get("realm", -1))
	if k >= 0 and k < realms.size(): return realms[k]["col"]
	return Color(0.2, 0.35, 0.7) if pl["t"] == "v" else Color(0.7, 0.1, 0.1)

func realm_name(pl: Dictionary) -> String:
	if pl.get("reb", false): return tr("Rebellen")
	var k: int = int(pl.get("realm", -1))
	return String(realms[k]["nm"]) if k >= 0 and k < realms.size() else ""

func set_view(r: float) -> void:
	for pl in places:
		for m in pl["node"].find_children("*", "GeometryInstance3D", true, false):
			view_range(m, r)

## Sichtweite setzen, aber eigene kürzere Grenzen behalten (Meta "vr": Inneneinrichtung 24 m, Haus-Originale bis zum HLOD)
## – vorher überschrieb das alles mit 120/210 m, dadurch wurden Einrichtungen und Häuser in voller Qualität bis weit weg gezeichnet.
static func view_range(m: GeometryInstance3D, r: float) -> void:
	m.visibility_range_end = minf(float(m.get_meta("vr")), r) if m.has_meta("vr") else r

func _flat_ok(p: Vector3, r: float, dmax := 4.5) -> bool:
	var hs := []
	for a in 8:
		var q := p + Vector3(cos(a * TAU / 8.0), 0, sin(a * TAU / 8.0)) * r
		var hy: float = world.h(q.x, q.z)
		if hy < world.WATER_H + 0.4: return false
		hs.append(hy)
	return hs.max() - hs.min() < dmax

# ---------------- Dörfer ----------------
## Würfelstil: Pflaster aus 0,125-m-Steinen genau auf den Geländeblöcken, an Stufen Steinkanten nach unten, Randsteine eine Lage höher
func _plaza_vox(root: Node3D, c: Vector3, r: float) -> void:
	var hoehe := {}
	for ix in range(floori((c.x - r * 1.3) / 0.5) - 1, ceili((c.x + r * 1.3) / 0.5) + 1):
		for iz in range(floori((c.z - r * 1.3) / 0.5) - 1, ceili((c.z + r * 1.3) / 0.5) + 1): hoehe[Vector2i(ix, iz)] = world.vq(ix, iz)
	var mi := MeshInstance3D.new(); mi.position = -c; mi.set_meta("nomerge", true); root.add_child(mi)
	Nah.add([mi], _plaza_netz.bind(c, r, hoehe, Vox.mat()), r)

## Läuft im Hintergrund-Faden (nah.gd): nur feste Daten, keine Knoten
static func _plaza_netz(c: Vector3, r: float, hoehe: Dictionary, mat: Material) -> Array:
	var B := 0.125; var v := {}
	var rng := RandomNumberGenerator.new(); rng.seed = hash(c)
	var rad := func(q: Vector3) -> float:
		var a := atan2(q.z - c.z, q.x - c.x)
		return r * (1.0 + 0.1 * sin(a * 3.0 + c.x) + 0.06 * sin(a * 5.0 + c.z))
	var inside := func(ix: int, iz: int) -> bool:
		var q := Vector3((ix + 0.5) * 0.5, 0, (iz + 0.5) * 0.5)
		return Vector2(q.x - c.x, q.z - c.z).length() <= rad.call(q)
	var cols := [Color(0.6, 0.58, 0.54), Color(0.54, 0.52, 0.49), Color(0.66, 0.62, 0.56), Color(0.5, 0.49, 0.47)]
	for ix in range(floori((c.x - r * 1.3) / 0.5), ceili((c.x + r * 1.3) / 0.5)):
		for iz in range(floori((c.z - r * 1.3) / 0.5), ceili((c.z + r * 1.3) / 0.5)):
			if not inside.call(ix, iz): continue
			var top: float = hoehe[Vector2i(ix, iz)]; var ty := int(round(top / B))
			var edge: bool = not (inside.call(ix + 1, iz) and inside.call(ix - 1, iz) and inside.call(ix, iz + 1) and inside.call(ix, iz - 1))
			for sx in 4:
				for sz in 4:
					var stn := ((ix * 4 + sx) / 2 + (iz * 4 + sz) % 2 * 0) % 2   # versetzte Steine
					var col: Color = cols[(hash(Vector2i((ix * 4 + sx) / 2, (iz * 4 + sz + ((ix * 4 + sx) / 2) % 2) / 2)) & 0x7fffffff) % 4]
					if (sx + sz * 3 + stn) % 5 == 0: col = col.darkened(0.12)
					v[Vector3i(ix * 4 + sx, ty, iz * 4 + sz)] = col
					if edge: v[Vector3i(ix * 4 + sx, ty + 1, iz * 4 + sz)] = Color(0.7, 0.68, 0.63).darkened(rng.randf() * 0.08)
			for e in [[1, 0], [-1, 0], [0, 1], [0, -1]]:   # Stufe zum tieferen Nachbarn: Steinkante bis hinunter
				var nt: float = hoehe[Vector2i(ix + e[0], iz + e[1])]
				if nt >= top: continue
				for y in range(int(round(nt / B)) + 1, ty):
					for t in 4:
						var sx: int = (3 if e[0] == 1 else 0) if e[0] != 0 else t
						var sz: int = (3 if e[1] == 1 else 0) if e[1] != 0 else t
						v[Vector3i(ix * 4 + sx, y, iz * 4 + sz)] = cols[(y + t) % 4].darkened(0.08)
	return [Vox.mesh_from(v, B, mat)]

## Dorf: Häuser im Kreis um den Dorfplatz, Brunnen, Marktstand, ab Stufe 1 Schmiede (Rauch) und Mühle (dreht sich),
## ab Stufe 2 Taverne. Mauer: Stufe 1 Palisade, Stufe 2 Steinmauer mit Türmen. Dörfer wachsen mit den Tagen.
## mx/ga nur ab Geländefassung 6: größte Stufe und Richtung der Hauptstraße
func _make_village(c: Vector3, nm: String, realm_i: int, stage: int, rng: RandomNumberGenerator, mx := -1, ga := 0.0) -> void:
	world.clear_area(c, 30.0 if mx < 0 else OP.MAUER[mx] + 5.0)
	var root := Node3D.new(); add_child(root); root.position = c; root.set_meta("volk", volk_reich(realm_i))
	var pl := {"t": "v", "nm": nm, "pos": c, "own": false, "node": root, "npcs": [], "rel": 50, "realm": realm_i, "stage": -1,
		"base": stage, "day0": world.creatures.day if world.creatures else 0, "slots": [], "houses": 0, "wall": null, "obs": []}
	var a0 := rng.randf() * TAU
	if mx >= 0: a0 = ga - PI / 10.0; pl["mx"] = mx
	pl["a0"] = a0
	if mx >= 0: OP.plan(self, pl, c, ga, rng)
	else: _village_layout(pl, c, a0, rng)
	_plaza(root, c, 5.0)
	var well: Node3D = Pieces.well(); well.position = Vector3(0, world.h(c.x, c.z) - c.y + 0.12, 0); root.add_child(well)
	var bh: Node3D = Volk.brunnenhaus(volk_reich(realm_i))
	if bh: bh.position = Vector3(0, world.h(c.x, c.z) - c.y, 0); root.add_child(bh); load("res://scripts/voxelize.gd").run(world, root, [bh])
	world.add_obstacle(c, 1.4 if bh == null else 1.75, 1.0, 2.6)   # Kranz fest, man kommt noch an den Rand
	_market(pl)
	var sp: Vector3 = pl["msp"]
	world.no_grass_px(c, 7.0)
	# Felder draußen
	var fps: Array = OP.felder(world, pl, c, ga, [2, 3, 5][mx] + 1) if mx >= 0 else []
	if mx >= 0 and fps.size() > 1: pl["muehle"] = fps.pop_back()
	for k in 2 if mx < 0 else fps.size():
		var fa := a0 + PI * 0.5 + k * PI
		var fp := c + Vector3(cos(fa), 0, sin(fa)) * 33.0
		if mx >= 0: fp = fps[k]; fa = ga
		if world.in_lake(fp, 4.0): continue
		var f: Node3D = Pieces.field(); f.scale = Vector3(1.5, 1.0, 1.5) if mx < 1 else Vector3(2.0, 1.0, 2.0)   # 6 × 6 m (Besitzer 27.12.: Äcker zu klein)
		f.position = fp - c + Vector3(0, world.level_here(fp.x, fp.z, 4.6 if mx < 1 else 6.1) - c.y + 0.02, 0); f.rotation.y = -fa; root.add_child(f)   # Würfelwelt: Boden eben, sonst Stufen im Acker
		Pieces.field_crops(f, ["wheat", "carrot"][k % 2], 3)
		world.clear_area(fp, 5.0 if mx < 0 else 12.0)
		pl["fields"] = pl.get("fields", []) + [fp]
	var fq: Vector3 = pl.get("mflag", c - pl["mv"] * 4.4)
	var flag := Castle.flag(realm_col(pl), 6.0); flag.position = Vector3(fq.x - c.x, world.node_ground(flag, fq) - c.y, fq.z - c.z); root.add_child(flag); pl["flag"] = flag
	_grow_village(pl, stage, rng)
	_village_trees(pl)
	# Bewohner + Händler
	for i in 3 + pl["houses"] if mx < 0 else OP.LEUTE[stage]:
		var male := randf() < 0.5
		var s = world.settlers.spawn({"nm": (world.settlers.NAMES_M if male else world.settlers.NAMES_F).pick_random(), "male": male, "rec": false, "volk": volk_von(pl)}, c + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)))
		s.villager = nm; s.wander_home = c
		if mx >= 0 and i % 2 == 1 and not pl["lanes"].is_empty(): s.wander_home = pl["lanes"][i % mini(pl["lanes"].size(), int(pl["houses"]))][2]; s.position = s.wander_home   # die Hälfte lebt entlang der Wege statt am Platz
		pl["npcs"].append(s)
	var tr = world.settlers.spawn({"nm": "Händler " + ["Jakob", "Fugger", "Hanse"].pick_random(), "male": true, "rec": false, "volk": volk_von(pl), "look": {"male": true, "hair": "SimpleParted", "hair_color": "grau", "role": "gelehrter"}}, sp + (sp - c).normalized() * 1.1)
	tr.villager = nm; tr.trader = true; tr.wander_home = sp + (sp - c).normalized() * 1.1   # hinter seinem Stand
	pl["npcs"].append(tr)
	_village_guards(pl)
	if world.SIZE > 320.0:   # Dorfvorsteher (wie Web: Herrscher in befreundeten Dörfern)
		var lp: Vector3 = c + Vector3(-3.5, 0, -2.0)
		var lord = world.settlers.spawn({"nm": "Vorsteher " + ["Gerold", "Hartwig", "Bertram", "Wilhelm", "Ottokar"].pick_random(), "male": true, "rec": false, "volk": volk_von(pl),
			"look": {"male": true, "role": "koenig", "pk_hide": "Crown|Cape"}}, lp)
		lord.villager = nm; lord.wander_home = lp
		pl["npcs"].append(lord)
	places.append(pl)

## Markt am Dorfplatz: 2 Stände auf der Seite ohne Gasse, mit Waren davor (Kisten, Fässer, Säcke), je Dorf anders
func _market(pl: Dictionary) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = hash(String(pl["nm"]) + "markt")   # eigener Zufall: Weltaufbau bleibt gleich
	var root: Node3D = pl["node"]; var c: Vector3 = pl["pos"]
	var ga := float(pl["a0"]) + PI / 10.0
	var u := Vector3(cos(ga), 0, sin(ga)); var v := Vector3(-u.z, 0, u.x)
	pl["mv"] = v
	if not pl.has("spots"): pl["spots"] = []
	var goods := ["FarmCrate_Apple.gltf", "FarmCrate_Carrot.gltf", "Barrel_Apples.gltf", "Bag.gltf", "Crate_Wooden.gltf", "Barrel.gltf"]
	# Plätze am Platzrand prüfen: Abstand zu Hauswänden (auch noch nicht gebauten Häusern), Haustüren, Trampelpfaden und Gassen
	var clear := func(q: Vector3) -> float:
		var m := 99.0
		for sl in pl.get("slots", []):
			var hp: Vector3 = c + Vector3(cos(sl[0]), 0, sin(sl[0])) * float(sl[1])
			var fw2 := Vector3(sin(sl[3]), 0, cos(sl[3])); var rt2 := Vector3(fw2.z, 0, -fw2.x)
			var d := q - hp
			var ex := maxf(absf(d.dot(rt2)) - float(sl[2][0]) * 0.5, 0.0); var ez := maxf(absf(d.dot(fw2)) - float(sl[2][1]) * 0.5, 0.0)
			m = minf(m, Vector2(ex, ez).length() - 1.3)
		var lines: Array = pl.get("streets", []) + pl.get("lanes", [])
		for li in lines.size():
			var line: Array = lines[li]
			for i in range(1, line.size()):
				var a2: Vector3 = line[i - 1]; var b2: Vector3 = line[i]
				var t := clampf((q - a2).dot(b2 - a2) / maxf((b2 - a2).length_squared(), 0.01), 0.0, 1.0)
				var dd := Vector2(q.x - a2.x - (b2.x - a2.x) * t, q.z - a2.z - (b2.z - a2.z) * t).length()
				m = minf(m, dd - (3.2 if li < pl.get("streets", []).size() else 2.2))   # Stand + Gasse/Pfad frei lassen
		for ln in pl.get("lanes", []): m = minf(m, q.distance_to(ln[0]) - 3.5)   # vor Haustüren nie
		return m
	var opts := []
	for k in 32:
		var aa := TAU * k / 32.0
		for rr in [3.9, 4.6]:
			var q: Vector3 = c + Vector3(cos(aa), 0, sin(aa)) * float(rr)
			var gs: Vector2 = world.ground_span(q.x - 0.8, q.z - 0.8, q.x + 0.8, q.z + 0.8)
			if world.walkable(q) and not world.in_lake(q, 1.5): opts.append([float(clear.call(q)) - (3.0 if gs.y - gs.x > 0.05 else 0.0), q, aa])   # Stände lieber eben
	opts.sort_custom(func(x, y): return x[0] > y[0])
	var picks := []
	for o in opts:
		if float(o[0]) < 0.0 or picks.size() >= 3: break   # kein freier Platz → lieber weniger Stände
		var ok := true
		for pk in picks: ok = ok and (pk[1] as Vector3).distance_to(o[1]) > 3.4
		if ok: picks.append(o)
	pl["mflag"] = picks[2][1] if picks.size() > 2 else (c - v * 4.4)
	pl["msp"] = picks[0][1] if picks.size() > 0 else c + Vector3(2.5, 0, 2.5)
	for k in mini(picks.size(), 2):
		var sp: Vector3 = picks[k][1]
		var face := atan2(c.x - sp.x, c.z - sp.z) + rng.randf_range(-0.12, 0.12)
		var basar: Node3D = Volk.stand(volk_von(pl), rng)
		var stall: Node3D = basar if basar else Pieces.fit(Pieces.PR + "Stall_Empty.gltf", 1.84, 0.93)
		stall.position = Vector3(sp.x - c.x, world.node_ground(stall, sp) - c.y + 0.05, sp.z - c.z); stall.rotation.y = face; root.add_child(stall)
		if basar: basar.position.y = world.h(sp.x, sp.z) - c.y; load("res://scripts/voxelize.gd").run(world, root, [basar])
		world.add_obstacle(sp, 0.9, 0.75, 2.2)
		var fw := Vector3(sin(face), 0, cos(face)); var rt := Vector3(fw.z, 0, -fw.x)
		for j in 2:
			var g: String = goods[rng.randi() % goods.size()]
			var gp: Vector3 = sp + fw * 1.05 + rt * (j - 0.5) * 0.9
			var n: Node3D = Pieces.fit(Pieces.PR + g, 0.55, 0.5)
			var ff: Vector3 = world.flacher_fleck(gp, 0.35, func(p: Vector3) -> bool: return p.distance_to(gp) < 0.6)
			if ff == Vector3.INF: n.free(); continue
			gp = ff
			n.position = Vector3(gp.x - c.x, gp.y - c.y + 0.05, gp.z - c.z); n.rotation.y = face + rng.randf_range(-0.4, 0.4); root.add_child(n)
		var cp: Vector3 = sp + fw * 1.75
		if not pl.has("spots"): pl["spots"] = []
		pl["spots"].append({"k": "markt", "p": cp, "f": face + PI})
	for k in 3:   # am Brunnen Wasser schöpfen (Seite gegenüber dem Markt)
		var wa := atan2(v.z, v.x) + (k - 1) * 0.9
		var wq: Vector3 = c + Vector3(cos(wa), 0, sin(wa)) * 1.95
		pl["spots"].append({"k": "brunnen", "p": wq, "f": atan2(c.x - wq.x, c.z - wq.z)})

## Ein paar Bäume dürfen im Dorf stehen bleiben (zwischen Häusern, nicht auf Platz oder Gassen) – wirkt gewachsen statt gerodet
func _village_trees(pl: Dictionary) -> void:
	var c: Vector3 = pl["pos"]; var left := 3 + int(absf(c.x * 7.0 + c.z * 3.0)) % 3 + int(pl.get("mx", 0)) * 4
	for tr in world.trees:
		if left <= 0: break
		if tr["alive"] or tr.has("back"): continue
		var o: Vector3 = tr["t"].origin; var dc := Vector2(o.x - c.x, o.z - c.z).length()
		if dc < 8.5 or dc > (19.5 if not pl.has("mx") else float(pl["rad"]) - 1.0) or not world.walkable(o): continue
		var near_st := false
		for st in pl.get("streets", []):
			for i in range(1, st.size()):
				var a: Vector3 = st[i - 1]; var b: Vector3 = st[i]
				var t := clampf((o - a).dot(b - a) / maxf((b - a).length_squared(), 0.01), 0.0, 1.0)
				if Vector2(o.x - a.x - (b.x - a.x) * t, o.z - a.z - (b.z - a.z) * t).length() < 3.8: near_st = true
		if near_st: continue
		if pl.has("mx") and pl["slots"].any(func(sl): return (c + Vector3(cos(sl[0]), 0, sin(sl[0])) * float(sl[1])).distance_to(o) < 5.5): continue   # künftige Bauplätze frei lassen
		if pl.has("mx") and pl["lanes"].any(func(l): return l[0].distance_to(o) < 3.0): continue
		var ok := true
		for q in [Vector3(1.5, 0, 0), Vector3(-1.5, 0, 0), Vector3(0, 0, 1.5), Vector3(0, 0, -1.5)]: ok = ok and world.walkable(o + q)
		if not ok: continue
		tr["alive"] = true; world._baum_fest(tr, true)
		world._set_parts(tr, Transform3D.IDENTITY); world.add_obstacle(o, 0.6)
		left -= 1

## Dorfplatz: gepflasterte Scheibe, die dem Gelände folgt, mit Randsteinen und einem Steinsockel unter dem Brunnen
func _plaza(root: Node3D, c: Vector3, r: float) -> void:
	if world.vox: _plaza_vox(root, c, r); return
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/village/T_UnevenBrick_BaseColor.png"); mat.normal_enabled = true
	mat.normal_texture = load("res://assets/village/T_UnevenBrick_Normal.png"); mat.roughness = 0.95; mat.albedo_color = Color(0.78, 0.74, 0.68)
	var RS := 6; var SG := 32
	for far in [false, true]:   # Fern-Version liegt über den groben Geländestufen (2 m/4 m), sonst ragt Erde durchs Pflaster
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var vp := func(ri: int, si: int) -> Vector3:
			var a := TAU * float(si) / SG
			var rr := r * float(ri) / RS * (1.0 + 0.1 * sin(a * 3.0 + c.x) + 0.06 * sin(a * 5.0 + c.z))   # unregelmäßiger Rand, je Dorf anders
			var q := c + Vector3(cos(a) * rr, 0, sin(a) * rr)
			var y: float = world.h(q.x, q.z) + 0.05
			if far: y = maxf(y, maxf(world.h_lod(q.x, q.z, 2.0), world.h_lod(q.x, q.z, 4.0)) + 0.12)
			return Vector3(q.x - c.x, y - c.y, q.z - c.z)
		for ri in RS:
			for si in SG:
				var p := [vp.call(ri, si), vp.call(ri + 1, si), vp.call(ri + 1, si + 1), vp.call(ri, si + 1)]
				for idx in [0, 1, 2, 0, 2, 3]:
					var q: Vector3 = p[idx]; st.set_uv(Vector2(q.x, q.z) * 0.42); st.add_vertex(q)
		st.generate_normals(); st.generate_tangents()
		var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat; mi.set_meta("nomerge", true)
		if far: mi.visibility_range_begin = 32.0
		else: mi.set_meta("vr", 32.0); mi.visibility_range_end = 32.0
		root.add_child(mi)
	# Randsteine: ein schmaler, leicht erhöhter Steinring, der dem Gelände und dem unregelmäßigen Rand folgt
	var rim := StandardMaterial3D.new(); rim.albedo_texture = load("res://assets/village/T_RockTrim_BaseColor.png")
	rim.roughness = 0.95; rim.albedo_color = Color(0.7, 0.68, 0.63); rim.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rs := SurfaceTool.new(); rs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ep := func(si: int, dr: float, up: float) -> Vector3:
		var a := TAU * float(si) / SG
		var rr := r * (1.0 + 0.1 * sin(a * 3.0 + c.x) + 0.06 * sin(a * 5.0 + c.z)) + dr
		var q := c + Vector3(cos(a) * rr, 0, sin(a) * rr)
		return Vector3(q.x - c.x, world.h(q.x, q.z) - c.y + up, q.z - c.z)
	for si in SG:
		# Oberseite (innen 0,05 → außen 0,4 m) und Außenkante bis unter den Boden
		var quads := [[ep.call(si, -0.05, 0.11), ep.call(si, 0.4, 0.11), ep.call(si + 1, 0.4, 0.11), ep.call(si + 1, -0.05, 0.11)],
			[ep.call(si, 0.4, 0.11), ep.call(si, 0.4, -0.15), ep.call(si + 1, 0.4, -0.15), ep.call(si + 1, 0.4, 0.11)]]
		for qd in quads:
			for idx in [0, 1, 2, 0, 2, 3]:
				var q: Vector3 = qd[idx]; rs.set_uv(Vector2(float(si) * 0.55 + (0.3 if idx in [1, 2] else 0.0), q.y + float(idx in [2, 3]) * 0.0)); rs.add_vertex(q)
	rs.generate_normals()
	var rmi := MeshInstance3D.new(); rmi.mesh = rs.commit(); rmi.material_override = rim; root.add_child(rmi)
	# Sockel unter dem Brunnen: zwei Stufen
	for k in 2:
		var cy := CylinderMesh.new(); cy.top_radius = 1.55 - k * 0.3; cy.bottom_radius = cy.top_radius + 0.04; cy.height = 0.5; cy.radial_segments = 10; cy.material = rim
		var w := MeshInstance3D.new(); w.mesh = cy; w.position = Vector3(0, world.h(c.x, c.z) - c.y - 0.19 + k * 0.06, 0); root.add_child(w)

## Dorfanlage: je Dorf eine von drei Formen (fest aus dem Dorf-Zufall), Häuser frei verteilt statt im Ring.
## Straßendorf: Häuser beidseits der Hauptstraße von Tor zu Tor · Angerdorf: um einen länglichen Dorfanger ·
## Haufendorf: unregelmäßig mit Gassen. Plätze: [Winkel, Abstand, Größe, Drehung]; die ersten liegen nah am Platz (wachsen nach außen).
const VL_KINDS := ["strasse", "anger", "haufen"]
func _village_layout(pl: Dictionary, c: Vector3, a0: float, rng: RandomNumberGenerator) -> void:
	var kind: String = VL_KINDS[rng.randi() % VL_KINDS.size()]
	pl["layout"] = kind
	var ga := a0 + PI / 10.0                       # Tor 0 (Mauerkante 0), Tor 5 gegenüber
	var u := Vector3(cos(ga), 0, sin(ga)); var v := Vector3(-u.z, 0, u.x)
	var occ := [[c, 5.2]]                          # Brunnen und Platz
	for k in 2: occ.append([c - v * 3.7 + u * (2.7 if k == 0 else -2.7), 3.1])   # Marktstände (realm._market) samt Platz davor – keine Haustür dahinter
	var cand := []
	var nfb := 0
	var sizes := func(i: int) -> Array:
		if i == 4: return [4, 4]                   # Schmiede
		if i == 6: return [6, 6]                   # Taverne
		return [[4, 4], [4, 6], [6, 6], [4, 6]][rng.randi() % 4]
	var fits := func(p: Vector3, wd: int, dd: int, steep := 2.4) -> bool:
		var rr := maxf(wd, dd) * 0.55 + 0.9   # Abstand: Ecken berühren sich auch schräg gedreht nicht
		if Vector2(p.x - c.x, p.z - c.z).length() + maxf(wd, dd) * 0.71 > 21.3: return false
		if world.in_lake(p, 4.0): return false
		var hs := []
		for o in [Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2)]: hs.append(world.h(p.x + o.x, p.z + o.y))
		if hs.max() - hs.min() > steep: return false
		var t := (p - c).dot(u); var w := (p - c).dot(v)
		if absf(w) < 2.6 + maxf(wd, dd) * 0.5 and absf(t) > 4.0: return false   # Hauptstraße frei lassen
		for o in occ:
			if Vector2(p.x - o[0].x, p.z - o[0].z).length() < rr + float(o[1]): return false
		return true
	var face := func(p: Vector3, target: Vector3, jit: float) -> float:
		return atan2(target.x - p.x, target.z - p.z) + rng.randf_range(-jit, jit)
	for i in 10:
		var placed := false
		for tries in 160:
			var sz: Array = sizes.call(i)
			var wd: int = sz[0]; var dd: int = sz[1]
			var p: Vector3; var rot: float
			match kind:
				"strasse":
					var side := 1.0 if (i + tries) % 2 == 0 else -1.0
					var t := rng.randf_range(-16.0, 16.0) * (0.45 + 0.55 * minf(1.0, i / 6.0))
					var off := 3.0 + maxf(wd, dd) * 0.5 + rng.randf_range(0.0, 2.0 + i * 0.6)   # spätere Häuser auch in zweiter Reihe
					p = c + u * t + v * side * off
					rot = face.call(p, c + u * t, 0.14)
				"anger":
					var ang := rng.randf() * TAU
					var e := Vector2(cos(ang) * 12.0, sin(ang) * 8.0) * rng.randf_range(1.0, 1.15 + i * 0.03)
					p = c + u * e.x + v * e.y
					if absf(cos(ang)) > 0.93: continue        # vor den Toren nicht
					rot = face.call(p, c, 0.18)
				_:
					var ang2 := rng.randf() * TAU; var r := rng.randf_range(7.0, minf(17.5, 10.0 + i * 1.0))   # wächst von innen nach außen
					p = c + Vector3(cos(ang2), 0, sin(ang2)) * r
					var tt := (p - c).dot(u)
					rot = face.call(p, c + u * tt, 0.35) if absf(tt) > 6.0 else face.call(p, c, 0.35)
			p.y = world.h(p.x, p.z)
			if not fits.call(p, wd, dd): continue
			occ.append([p, maxf(wd, dd) * 0.55 + 0.9])
			var d := p - c
			cand.append([atan2(d.z, d.x), Vector2(d.x, d.z).length(), [wd, dd], rot, i])
			placed = true
			break
		if not placed:   # Notlösung: irgendein freier Platz im Ring (z. B. am See oder Hang), kleinstes Haus wo möglich
			var sz2: Array = [6, 6] if i == 6 else [4, 4]
			var best := []
			for k in 900:   # ab 300 Versuchen darf es steiler sein: lieber hoher Sockel als Haus im Haus
				var a := rng.randf() * TAU; var rr2 := rng.randf_range(8.0, 17.0)
				var q := c + Vector3(cos(a), 0, sin(a)) * rr2; q.y = world.h(q.x, q.z)
				if fits.call(q, sz2[0], sz2[1], 2.4 if k < 300 else 3.4): best = [a, rr2]; break
			if best.is_empty(): best = [a0 + TAU * (i + 0.5) / 10.0 + PI / 10.0, 11.0]
			var q2 := c + Vector3(cos(best[0]), 0, sin(best[0])) * float(best[1])
			occ.append([q2, 6.0 * 0.55 + 0.9])
			nfb += 1
			cand.append([best[0], best[1], sz2, atan2(c.x - q2.x, c.z - q2.z), i])
	pl["slots"] = cand
	pl["layout_fb"] = nfb
	# Gassen: Hauptstraße Tor zu Tor; im Haufendorf kurze Wege von den Haustüren zur Straße
	var st := [[c + u * 26.0, c + u * 6.0, c + v * 2.5, c - u * 6.0, c - u * 26.0]]
	if kind == "anger":
		var ring := []
		for k in 13: ring.append(c + u * cos(k * TAU / 12.0) * 10.0 + v * sin(k * TAU / 12.0) * 6.5)
		st.append(ring)
	pl["streets"] = st
	pl["lanes"] = _tuerpfade(cand, st, c)

func _tuerpfade(cand: Array, st: Array, c: Vector3) -> Array:
	# Trampelpfade: von jeder Haustür (Tür sitzt links vorn) zum nächsten Punkt einer Gasse oder des Platzes
	var lanes := []
	for sl in cand:
		var hp: Vector3 = c + Vector3(cos(sl[0]), 0, sin(sl[0])) * float(sl[1])
		var fw := Vector3(sin(sl[3]), 0, cos(sl[3])); var rt := Vector3(fw.z, 0, -fw.x)
		var door: Vector3 = hp + fw * (float(sl[2][1]) * 0.5 + 0.9) - rt * (float(sl[2][0]) * 0.5 - 1.0)
		var best: Vector3 = c + (door - c).normalized() * 4.5; var bd := door.distance_to(best)
		for line in st:
			for i in range(1, line.size()):
				var a2: Vector3 = line[i - 1]; var b2: Vector3 = line[i]
				var t := clampf((door - a2).dot(b2 - a2) / maxf((b2 - a2).length_squared(), 0.01), 0.0, 1.0)
				var q: Vector3 = a2.lerp(b2, t)
				if door.distance_to(q) < bd: bd = door.distance_to(q); best = q
		if bd > 0.8: lanes.append([door, door.lerp(best, 0.5) + rt * 0.6, best])
	return lanes

## Kleinkram am Haus (fest je Haus): Fässer, Kisten, Bank, Eimer, manchmal Karren oder Gemüsegarten hinterm Haus.
## Nie vor der Tür; Hindernisse für Figuren werden mit eingetragen.
func _yard(pl: Dictionary, hn: Node3D, gp: Vector3, rot: float, wd: int, dd: int, kind: String, idx: int) -> void:
	var r := RandomNumberGenerator.new(); r.seed = hash(String(pl["nm"]) + str(idx))
	var root: Node3D = pl["node"]; var c: Vector3 = pl["pos"]
	var xf := Transform3D(Basis(Vector3.UP, rot), gp); var hofR: float = float(pl["rad"]) + 1.0 if pl.has("mx") else 21.5
	var put := func(path: String, w: float, d: float, lp: Vector3, ry: float, obs: float) -> void:
		var wp: Vector3 = xf * lp
		if Vector2(wp.x - c.x, wp.z - c.z).length() > hofR or world.in_lake(wp, 1.0): return
		var hf := maxf(w, d) * 0.5
		if world.vox and hf < 1.1:   # Kleinkram: ebener Fleck neben dem Haus oder gar nicht (sonst halb versunken oder schwebend)
			var inv := xf.affine_inverse()
			wp = world.flacher_fleck(wp, hf * 1.25, func(p: Vector3) -> bool:
				var l: Vector3 = inv * p
				return absf(l.x) > wd * 0.5 + hf * 0.8 or absf(l.z) > dd * 0.5 + hf * 0.8)
			if wp == Vector3.INF: return
		if pl.has("mx") and pl["lanes"].any(func(l): return l[0].distance_to(wp) < 1.2 + hf): return   # keine Haustür zustellen, auch nicht beim Nachbarn
		var n: Node3D = Pieces.fit(path, w, d)
		n.position = Vector3(wp.x - c.x, (wp.y if world.vox and hf < 1.1 else world.node_ground(n, wp, rot + ry)) - c.y, wp.z - c.z); n.rotation.y = rot + ry
		root.add_child(n)
		if maxf(obs, hf * 0.8) > 0.2 and not path.contains("Fence"): world.add_obstacle(wp, maxf(obs, hf * 0.8), hf * 0.75, 0.8)   # niemand läuft durch Fässer und Bänke
	var spot := func(k: String, lp: Vector3, ldir: Vector3) -> void:   # Arbeitsplatz für Bewohner (settler._village_life)
		var wp: Vector3 = xf * lp; var dv: Vector3 = xf.basis * ldir
		if world.walkable(wp): pl["spots"].append({"k": k, "p": wp, "f": atan2(dv.x, dv.z)})
	if not pl.has("spots"): pl["spots"] = []
	var sx := 1.0 if r.randf() < 0.5 else -1.0
	var side := wd * 0.5 + 0.75
	match r.randi() % 4:
		0:
			put.call(Pieces.PR + "Barrel.gltf", 0.62, 0.62, Vector3(sx * side, 0, -dd * 0.25), r.randf() * TAU, 0.45)
			put.call(Pieces.PR + ("Barrel_Apples.gltf" if r.randf() < 0.5 else "Barrel.gltf"), 0.6, 0.6, Vector3(sx * side, 0, -dd * 0.25 - 0.75), r.randf() * TAU, 0.0)
		1:
			put.call(Pieces.PR + "Crate_Wooden.gltf", 0.75, 0.75, Vector3(sx * side, 0, dd * 0.1), r.randf_range(-0.3, 0.3), 0.5)
			put.call(Pieces.PR + ["FarmCrate_Carrot.gltf", "FarmCrate_Apple.gltf", "FarmCrate_Empty.gltf"][r.randi() % 3], 0.6, 0.45, Vector3(sx * side, 0, dd * 0.1 - 0.8), r.randf_range(-0.4, 0.4), 0.0)
		2:
			put.call(Pieces.PR + "Bench.gltf", 1.4, 0.45, Vector3(-sx * (wd * 0.5 - 1.4), 0, dd * 0.5 + 0.55), PI, 0.0)
			put.call(Pieces.PR + "Bucket_Wooden_1.gltf", 0.35, 0.35, Vector3(sx * side, 0, dd * 0.3), 0.0, 0.0)
		_:
			put.call(Pieces.PR + "Bucket_Wooden_1.gltf", 0.35, 0.35, Vector3(sx * side, 0, -dd * 0.3), 0.0, 0.0)
	if r.randf() < 0.6:   # Blumen/Strauch an der vorderen Ecke ohne Tür
		var fwp: Vector3 = xf * Vector3(wd * 0.5 + 0.35, 0, dd * 0.5 - 0.2)
		if world.walkable(fwp):
			var fl := Node3D.new(); fl.position = Vector3(fwp.x - c.x, world.node_ground(fl, fwp) - c.y - 0.03, fwp.z - c.z); fl.rotation.y = r.randf() * TAU
			fl.scale = Vector3.ONE * r.randf_range(0.5, 0.68)
			for part in Models.parts("res://assets/nature/" + ["Bush_Common_Flowers.gltf", "Flower_4_Group.gltf", "Flower_3_Group.gltf"][r.randi() % 3]):   # mit Blätter-Shader wie in der Welt
				var pm := MeshInstance3D.new(); pm.mesh = part[0]; pm.transform = part[1]; pm.visibility_range_end = 45.0; fl.add_child(pm)
			root.add_child(fl)
	if kind == "wohnen" and r.randf() < 0.65:   # Feuerholz an der Seitenwand
		var wl := Vector3(-sx * (wd * 0.5 + 0.6), 0, -dd * 0.15); var ww: Vector3 = xf * wl
		if Vector2(ww.x - c.x, ww.z - c.z).length() < hofR - 0.5 and world.walkable(ww):
			var wp: Node3D = Pieces.woodpile(r); wp.position = Vector3(ww.x - c.x, world.node_ground(wp, ww) - c.y, ww.z - c.z)
			wp.rotation.y = rot + PI * 0.5 * -sx; root.add_child(wp); world.add_obstacle(ww, 0.7, 0.45, 0.9)
			spot.call("holz", Vector3(-sx * (wd * 0.5 + 1.95), 0, -dd * 0.15 + 0.9), Vector3(sx, 0, -0.2))
	elif kind == "wohnen" and r.randf() < 0.5:   # Hofzaun an der hinteren Ecke
		for k in 2:
			put.call("res://assets/village/Prop_WoodenFence_Single.gltf", 1.5, 0.2, Vector3(sx * (wd * 0.5 + 0.2), 0, -dd * 0.5 + 0.4 + k * 1.5), PI * 0.5, 0.0)
		spot.call("flick", Vector3(sx * (wd * 0.5 + 0.95), 0, -dd * 0.5 + 1.1), Vector3(-sx, 0, 0))
	if kind == "wohnen" and r.randf() < 0.18:
		put.call(Pieces.PR + "Stall_Cart_Empty.gltf", 1.3, 2.0, Vector3(-sx * (side + 0.9), 0, -dd * 0.1), r.randf_range(-0.5, 0.5), 0.9)
	if kind == "wohnen" and r.randf() < 0.45:   # Gemüsegarten mit Zaun hinterm Haus, nur wenn Platz ist
		var gl := Vector3(0, 0, -dd * 0.5 - 3.0); var gw: Vector3 = xf * gl
		var free: bool = Vector2(gw.x - c.x, gw.z - c.z).length() < hofR - 2.0 and not world.in_lake(gw, 2.0)
		for o in [Vector3(2.1, 0, 1.7), Vector3(-2.1, 0, 1.7), Vector3(2.1, 0, -1.7), Vector3(-2.1, 0, -1.7), Vector3.ZERO]:
			free = free and world.walkable(xf * (gl + o))   # nichts anderes steht dort (Häuser, Kram)
		if free:
			var f: Node3D = Pieces.field(); f.scale = Vector3(1.0, 1.0, 0.8)   # 4 × 3,2 m (vorher 2,8 × 2,2 – zu klein, Besitzer 27.12.)
			f.position = Vector3(gw.x - c.x, (world.level_here(gw.x, gw.z, 2.7) if world.vox else world.node_ground(f, gw)) - c.y + 0.02, gw.z - c.z); f.rotation.y = rot
			root.add_child(f); Pieces.field_crops(f, ["carrot", "wheat"][r.randi() % 2], 3)
			world.no_grass(gw, Vector2(2.1, 1.7), rot)
			for k in 3:
				put.call("res://assets/village/Prop_WoodenFence_Single.gltf", 1.5, 0.2, gl + Vector3(-1.5 + k * 1.5, 0, -1.8), 0.0, 0.0)
			world.add_obstacle(gw, 2.0)
			spot.call("garten", gl + Vector3(r.randf_range(-1.2, 1.2), 0, 2.1), Vector3(0, 0, -1))

const HLOD_DIST := 45.0
func _house_fx(hn: Node3D, kind: String, wd: int, dd: int, fl: int) -> void:
	if hn.has_method("_vary"): hn._vary()   # Dach/Farben vor dem Zusammenfassen und der Fern-Version setzen
	if kind == "schmiede":   # Esse raucht, Funken am Amboss
		Castle.smoke(hn, Vector3(1.3, 5.2, -1.2), 1.0)
	else:
		Castle.smoke(hn, Vector3(wd * 0.25, (4.6 if wd == 4 else 5.6) + fl * 3.12, -dd * 0.2), 0.45)
	hn.set_meta("nomerge", true)   # jedes Haus für sich zusammenfassen → später aufstockbar
	if world.vox and hn.is_inside_tree():   # Bank, Fass, Kisten vor dem Haus auf das Gelände setzen (nicht auf Bodenhöhe des Hauses)
		for c in hn.get_children():
			if c is Node3D and c.has_meta("aussen"):
				world.settle_aussen(c)
				if c.visible: world.add_obstacle(c.global_position, 0.45 if String(c.name).contains("Barrel") else 0.6, 0.32, 0.8)
	load("res://scripts/merge.gd").merge(hn)
	for m in hn.find_children("*", "GeometryInstance3D", true, false):
		view_range(m, 210.0); (m as GeometryInstance3D).visibility_range_end_margin = 10.0
	var hd := float(OS.get_environment("KD_HLOD")) if OS.has_environment("KD_HLOD") else HLOD_DIST   # Test: Umschaltweite überschreiben
	if world.vox: return   # Würfelhülle ist schon ein einziges Netz bis 210 m, eine zweite Fern-Fassung wäre doppelt
	var hl: MeshInstance3D = load("res://scripts/merge.gd").hlod(hn, hd)   # ab 45 m: 1 Zeichenaufruf statt ~40
	if hl: hl.visibility_range_end = 210.0

## Dörfer stocken mit ihrem Zeitalter auf (Web v1.16: eigenes Tempo je Dorf, 1 Stockwerk je Zeitalter, max. 2)
func _village_era(pl: Dictionary) -> void:
	var c: Vector3 = pl["pos"]
	var rate: float = 0.6 + fposmod(c.x * 0.013 + c.z * 0.007, 1.0)
	var fe: int = mini(2, int(world.creatures.day * rate / 12.0))
	if fe <= int(pl.get("fl", 0)): return
	pl["fl"] = fe
	for e in pl.get("hl", []):
		if String(e[4]) != "wohnen" or not is_instance_valid(e[0]): continue
		var old: Node3D = e[0]
		var hn: Node3D = House.make(int(e[1]), int(e[2]), String(e[3]), "wohnen", fe)
		hn.transform = old.transform
		old.get_parent().add_child(hn); old.queue_free()
		hn.add_ramp(float(e[5]))
		_house_fx(hn, "wohnen", int(e[1]), int(e[2]), fe)
		e[0] = hn
	if world.player.global_position.distance_to(c) < 200.0:
		world.toast(tr("%s wächst in die Höhe: die Häuser haben jetzt %d Stockwerk(e).") % [pl["nm"], fe])

## Dorf auf Stufe bringen: fehlende Häuser + Werkstätten bauen, Mauer neu (Palisade → Stein)
func _grow_village(pl: Dictionary, stage: int, rng = null) -> void:
	if stage <= int(pl["stage"]): return
	var c: Vector3 = pl["pos"]; var root: Node3D = pl["node"]
	var want := mini(4 + stage * 2 if not pl.has("mx") else OP.HAEUSER[stage], pl["slots"].size())
	while int(pl["houses"]) < want:
		var sl: Array = pl["slots"][pl["houses"]]
		var a: float = sl[0]; var r: float = sl[1]; var wd: int = sl[2][0]; var dd: int = sl[2][1]
		var gp := c + Vector3(cos(a), 0, sin(a)) * r
		var kind := "wohnen"
		if int(pl["houses"]) == 4: kind = "schmiede"; wd = 4; dd = 4
		elif int(pl["houses"]) == 6: kind = "taverne"; wd = 6; dd = 6
		var sty := "plaster" if wd == 4 and kind != "schmiede" else "brick"
		var hn: Node3D = House.make(wd, dd, sty, kind, int(pl.get("fl", 0)) if kind == "wohnen" else 0)
		var rot: float = sl[3] if sl.size() > 3 else atan2(c.x - gp.x, c.z - gp.z)   # Tür (+Z) zur Straße bzw. zum Platz
		var top: float = House.ground_top(world, gp, rot, wd, dd)
		hn.position = Vector3(gp.x - c.x, top + 0.08 - c.y, gp.z - c.z); hn.rotation.y = rot
		root.add_child(hn)
		var dc := Vector3(-wd * 0.5 + 1.3, 0, dd * 0.5 + 1.0).rotated(Vector3.UP, rot)
		var drop: float = top + 0.08 - world.h(gp.x + dc.x, gp.z + dc.z)
		hn.add_ramp(drop)
		world.clear_area(gp, maxf(wd, dd) * 0.6 + 1.0)
		world.add_obstacle(gp, maxf(wd, dd) * 0.55 + 0.4)
		world.no_grass(gp, Vector2(wd * 0.5 + 0.5, dd * 0.5 + 0.5), rot)
		_house_fx(hn, kind, wd, dd, int(pl.get("fl", 0)) if kind == "wohnen" else 0)
		pl["hl"] = pl.get("hl", []) + [[hn, wd, dd, sty, kind, drop]]
		_yard(pl, hn, gp, rot, wd, dd, kind, int(pl["houses"]))
		pl["houses"] = int(pl["houses"]) + 1
	if stage >= 1 and not pl.has("mill"):
		var ma: float = float(pl["a0"]) + PI * 1.5
		var mp: Vector3 = pl.get("muehle", c + Vector3(cos(ma), 0, sin(ma)) * 31.0)
		if not world.in_lake(mp, 4.0):
			var mill: Node3D = Pieces.mill(); mill.position = mp - c + Vector3(0, world.h(mp.x, mp.z) - c.y - 0.1, 0); mill.rotation.y = atan2(c.x - mp.x, c.z - mp.z)
			root.add_child(mill); world.clear_area(mp, 3.5); world.add_obstacle(mp, 1.8, 1.45, 6.0)
			pl["mill"] = mill; mill.get_node("Fluegel").set_meta("nomerge", true); mills.append(mill.get_node("Fluegel"))
			load("res://scripts/merge.gd").merge(mill.get_node("Fluegel"))   # 4 Flügel × 11 Teile → je Material ein Netz, dreht sich als Ganzes weiter
	# Mauer neu
	if stage >= 1:
		if pl["wall"]: (pl["wall"] as Node3D).queue_free()
		world.remove_obstacles(pl["obs"])
		var wn := Node3D.new(); wn.name = "Mauer"; root.add_child(wn); pl["wall"] = wn
		var n0: int = world.obstacles.size()
		var stone := stage >= 2
		var seiten: int = OP.KANTEN[stage] if pl.has("mx") else 10; var ga0: float = float(pl["a0"]) + PI / 10.0
		var gates: Array = Castle.ring(world, wn, c, (24.0 if not stone else 25.0) if not pl.has("mx") else OP.MAUER[stage], seiten, "stone" if stone else "pal", [0, seiten / 2], realm_col(pl), 5.0, ga0 - PI / seiten)
		pl["obs"] = world.obstacles.slice(n0)
		wn.set_meta("nomerge", true)   # eigene Zusammenfassung, damit Umbau (Wachstum, Eroberung) sauber ersetzt
		load("res://scripts/merge.gd").merge(wn)
		for m in wn.find_children("*", "GeometryInstance3D", true, false):
			(m as GeometryInstance3D).visibility_range_end = 210.0; (m as GeometryInstance3D).visibility_range_end_margin = 10.0
		if not pl.has("mx"): pl["wallR"] = 26.0
		if not gates.is_empty() and not pl.has("mx"):
			var out: Vector3 = (gates[0] - c); out.y = 0
			pl["door"] = gates[0] + out.normalized() * 6.0
	pl["stage"] = stage
	if world.roads and pl.has("mx"): world.roads.ortswege(pl, true)
	if world.settlers: _village_guards(pl)
	if world.haus: world.haus.wirt(pl)

func _flag(col: Color) -> Node3D:
	var n := Node3D.new()
	var pole := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.05; c.bottom_radius = 0.06; c.height = 5.0
	var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.4, 0.3, 0.2); c.material = wm; pole.mesh = c; pole.position.y = 2.5; n.add_child(pole)
	var cloth := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(1.2, 0.8, 0.03)
	var cm := StandardMaterial3D.new(); cm.albedo_color = col; b.material = cm; cloth.mesh = b; cloth.name = "Tuch"
	cloth.position = Vector3(0.62, 4.5, 0); n.add_child(cloth)
	return n

func _set_flag(pl: Dictionary, col: Color) -> void:
	var t: MeshInstance3D = pl["flag"].get_node("Tuch")
	var m := StandardMaterial3D.new(); m.albedo_color = col; t.material_override = m

# ---------------- Festungen ----------------
## Burg: Steinmauer mit Rundtürmen, Torhaus zum Startplatz hin, Bergfried mit Fahne, Kaserne, Schmiede (Rauch),
## Stall, Brunnen; Königsburg größer, mit König. Wachen in der Reichsfarbe.
func _make_fortress(c: Vector3, nm: String, realm_i: int, kind: String) -> void:
	var R: float = {"cap": 27.0, "fort": 20.0, "old": 16.0}[kind]
	var sides: int = {"cap": 8, "fort": 7, "old": 6}[kind]
	world.clear_area(c, R + 6.0)
	var root := Node3D.new(); add_child(root); root.position = c; root.set_meta("volk", volk_reich(realm_i))
	var pl := {"t": "f", "nm": nm, "pos": c, "own": false, "node": root, "guards": [], "realm": realm_i, "cap": kind == "cap"}
	var col := realm_col(pl)
	# Tor zeigt zum Startplatz (alte Welt: nach Süden wie bisher)
	var ga := PI * 0.5 if kind == "old" else atan2(world.HUT_POS.z - c.z, world.HUT_POS.x - c.x)
	var a0 := ga - PI / sides
	var gates: Array = Castle.ring(world, root, c, R, sides, "stone", [0], col, 7.0 if kind == "cap" else 6.0, a0)
	pl["gate"] = gates[0]
	var walk: Array = Castle.walk.duplicate()
	pl["walk"] = walk.duplicate(); pl["R"] = R
	_gate_setup(pl, root, 7.0 if kind == "cap" else 6.0)
	var fwd := Vector3(cos(ga), 0, sin(ga))          # zum Tor
	var side := Vector3(-fwd.z, 0, fwd.x)
	var at := func(f: float, s_: float) -> Vector3: return c + fwd * f + side * s_
	var face := atan2(fwd.x, fwd.z)                  # +Z der Gebäude zum Tor
	# Bergfried hinten
	var kw: float = {"cap": 11.0, "fort": 8.5, "old": 8.0}[kind]
	var kp: Vector3 = at.call(-R * 0.42, 0.0)
	var ky: float = world.h(kp.x, kp.z)
	for o in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: ky = minf(ky, world.h(kp.x + o.x * kw * 0.5, kp.z + o.y * kw * 0.5))
	var kd := 0.0   # Tür auf Bodenhöhe davor, nicht auf Höhe des tiefsten Turmfußes (steckte in der Erde)
	for o in [0.0, 0.8, 1.6]:
		var q: Vector3 = kp + Vector3(sin(face), 0, cos(face)) * (kw * 0.5 + float(o)); kd = maxf(kd, world.h(q.x, q.z) - ky + 0.2)
	var keep: Node3D = Volk.hauptbau(volk_von(pl), kw, 13.0, col, kd)
	if keep == null: keep = Castle.keep(kw, 17.0 if kind == "cap" else 13.0, col, kd)
	keep.position = Vector3(kp.x, ky - 0.2, kp.z) - c; keep.rotation.y = face
	root.add_child(keep)
	if world.vox: load("res://scripts/voxelize.gd").run(world, root, [keep])   # Würfelstil
	var kb := BoxShape3D.new(); kb.size = Vector3(kw + 1.0, 18.0, kw + 1.0)
	Castle._body(root, kb, Vector3(kp.x, ky + 9.0, kp.z) - c, face)
	world.add_obstacle(kp, kw * 0.72)
	world.no_grass_px(c, R - 2.0)
	# Gebäude im Hof
	var bl: Array = [[R * 0.05, R * 0.55, 4, 6, "wohnen", "brick"], [R * 0.05, -R * 0.55, 4, 4, "schmiede", "brick"]]
	if kind == "cap": bl.append([-R * 0.1, R * 0.72 - 6.0, 4, 6, "lager", "plaster"]); bl.append([R * 0.35, -R * 0.35, 6, 6, "taverne", "brick"])
	for b in bl:
		var gp: Vector3 = at.call(b[0], b[1])
		var hn: Node3D = House.make(b[2], b[3], b[5], b[4])
		var rot: float = face + (PI * 0.5 if b[1] > 0 else -PI * 0.5)   # Türen zur Hofmitte
		var top: float = House.ground_top(world, gp, rot, b[2], b[3])
		hn.position = Vector3(gp.x - c.x, top + 0.08 - c.y, gp.z - c.z); hn.rotation.y = rot; root.add_child(hn)
		hn._vary()   # Dach/Farben sofort (vor dem späteren Zusammenfassen der Burg), sonst blieben die Ziegel orange
		var dc := Vector3(-b[2] * 0.5 + 1.3, 0, b[3] * 0.5 + 1.0).rotated(Vector3.UP, rot)
		hn.add_ramp(top + 0.08 - world.h(gp.x + dc.x, gp.z + dc.z))
		world.add_obstacle(gp, maxf(b[2], b[3]) * 0.55 + 0.4)
		Castle.smoke(hn, Vector3(1.3, 5.2, -1.2) if b[4] == "schmiede" else Vector3(b[2] * 0.25, 5.0, -b[3] * 0.2), 1.0 if b[4] == "schmiede" else 0.45)
	var wp: Vector3 = at.call(R * 0.3, R * 0.2)
	var well: Node3D = Pieces.well(); well.position = Vector3(wp.x - c.x, world.node_ground(well, wp) - c.y, wp.z - c.z); root.add_child(well); world.add_obstacle(wp, 1.1, 0.95, 2.4)
	var flag := Castle.flag(col, 7.0); var fp: Vector3 = at.call(R * 0.15, -R * 0.15)
	flag.position = Vector3(fp.x - c.x, world.node_ground(flag, fp) - c.y, fp.z - c.z); root.add_child(flag); pl["flag"] = flag
	_fort_yard(pl, root, c, R, kw, kp, fwd, side, face, gates[0], kind)
	# Felder vor der Burg
	for sx in [-1.0, 1.0]:
		var ffp: Vector3 = at.call(R + 12.0, sx * 11.0)
		if world.in_lake(ffp, 4.0): continue
		var f: Node3D = Pieces.field(); f.scale = Vector3(1.5, 1.0, 1.5)
		f.position = Vector3(ffp.x - c.x, world.level_here(ffp.x, ffp.z, 4.6) - c.y + 0.02, ffp.z - c.z); f.rotation.y = face; root.add_child(f)
		Pieces.field_crops(f, "wheat", 3); world.clear_area(ffp, 5.0)
	pl["wallR"] = R + 1.5
	pl["door"] = gates[0] + fwd * 7.0
	# Wachen in Reichsfarbe
	var fi := places.size()
	var herald: Color = col
	var ng := 8 if kind == "cap" else 5
	for i in ng:
		var gp2: Vector3 = _free_spot(func(): return at.call(randf_range(-R * 0.2, R * 0.5), randf_range(-R * 0.4, R * 0.4)))
		var g = world.creatures.spawn("soldat", gp2, {"volk": volk_von(pl), "herald": herald})
		g.home = c; g.fortress = fi
		pl["guards"].append(g)
	var lord = world.creatures.spawn("ritter", _free_spot(func(): return at.call(-R * 0.42 + kw * 0.5 + 2.0 + randf_range(0.0, 4.0), randf_range(-3.0, 3.0))), {"volk": volk_von(pl), "herald": herald})
	lord.home = c; lord.fortress = fi
	pl["guards"].append(lord)
	pl["fgp"] = at.call(R + 12.0, 0.0)   # Feldwache zwischen den Feldern (Web v1.42)
	_field_guard(pl, fi, herald)
	# Mauerschützen auf dem Wehrgang links und rechts vom Tor (schießen, solange die Burg feindlich ist)
	pl["archers"] = []
	walk.sort_custom(func(x, y): return (x[0] as Vector3).distance_to(gates[0]) < (y[0] as Vector3).distance_to(gates[0]))
	var used := []
	for w in walk:
		if used.size() >= (4 if kind == "cap" else 3): break
		var top: Vector3 = w[0]
		if top.distance_to(gates[0]) < 6.5: continue
		if used.any(func(u): return u.distance_to(top) < 7.0): continue
		used.append(top)
		var outw: Vector3 = Vector3(w[1].z, 0, -w[1].x)
		pl["apts"] = pl.get("apts", []) + [[top, outw]]
		pl["archers"].append(_archer(top, outw, fi, herald, volk_von(pl)))
	var rp: Vector3 = at.call(R + 7.0, 0.0); rp.y = world.h(rp.x, rp.z)
	var rider = world.creatures.spawn("berittener", rp, {"volk": volk_von(pl), "herald": herald})
	rider.home = c; rider.fortress = fi
	pl["guards"].append(rider)
	if kind == "cap":   # König vor dem Bergfried
		var kpos: Vector3 = at.call(-R * 0.42 + kw * 0.5 + 3.5, 1.5)
		var king = world.settlers.spawn({"nm": "König von " + realm_name(pl).split(" ")[-1], "male": true, "rec": false, "volk": volk_von(pl), "look": {"male": true, "role": "koenig"}}, kpos)
		if volk_von(pl) != "": king.nm = Volk.V[volk_von(pl)]["herrscher"]
		king.villager = nm; king.wander_home = kpos
		pl["king"] = king
	places.append(pl)

## Burghof belebt und je Burg anders (eigener Zufall aus dem Namen, Weltaufbau bleibt gleich):
## Weg vom Tor zum Bergfried, Übungsplatz mit Puppen und Waffenständer, Koppel, Vorräte, Amboss vor der Schmiede.
func _fort_yard(pl: Dictionary, root: Node3D, c: Vector3, R: float, kw: float, kp: Vector3, fwd: Vector3, side: Vector3, face: float, gate: Vector3, kind: String) -> void:
	var r := RandomNumberGenerator.new(); r.seed = hash(String(pl["nm"]) + "hof")
	var at := func(f: float, s_: float) -> Vector3: return c + fwd * f + side * s_
	var put := func(path: String, w: float, d: float, wp: Vector3, ry: float, obs: float) -> void:
		var n: Node3D = Pieces.fit(path, w, d)
		n.position = Vector3(wp.x - c.x, world.node_ground(n, wp, ry) - c.y, wp.z - c.z); n.rotation.y = ry; root.add_child(n)
		if obs > 0.0: world.add_obstacle(wp, obs, maxf(w, d) * 0.4, 1.0)
	var free := func(wp: Vector3, rr: float) -> bool:
		for o in [Vector3.ZERO, Vector3(rr, 0, 0), Vector3(-rr, 0, 0), Vector3(0, 0, rr), Vector3(0, 0, -rr)]:
			if not world.walkable(wp + o): return false
		return true
	# Hauptweg Tor → Bergfried, dazu ein Ring um den Brunnen
	var kdoor: Vector3 = kp + fwd * (kw * 0.5 + 1.2)
	var st := [[gate - fwd * 1.5, at.call(R * 0.3, 0.0), kdoor]]
	pl["streets"] = st
	pl["yard"] = [c, R - 3.0]
	var s := 1.0 if r.randf() < 0.5 else -1.0
	# Übungsplatz vorne seitlich: Sandfläche, 2–3 Puppen, Waffenständer, Schild
	var tp: Vector3 = at.call(R * 0.5, s * R * 0.42)
	if free.call(tp, 2.0):
		var ring := []
		for k in 9: ring.append(tp + Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * 1.6)
		st.append(ring); st.append([tp - side * 0.8, tp + side * 0.8])
		for k in 2 + r.randi() % 2:
			var dp: Vector3 = tp + side * s * (k - 1.0) * 1.5 + fwd * r.randf_range(-0.4, 0.4)
			put.call(Pieces.PR + "Dummy.gltf", 0.8, 0.5, dp, face + PI + r.randf_range(-0.3, 0.3), 0.4)
		put.call(Pieces.PR + "WeaponStand.gltf", 1.2, 0.5, tp - fwd * 2.4, face, 0.6)
		put.call(Pieces.PR + "Shield_Wooden.gltf", 0.6, 0.2, tp - fwd * 2.4 + side * 1.1, face + r.randf_range(-0.3, 0.3), 0.0)
		pl["drill"] = tp   # Übungsplatz (Wachen können hier üben)
	# Koppel an der hinteren Ecke gegenüber
	var pp: Vector3 = at.call(-R * 0.36, -s * R * 0.5)
	if free.call(pp, 2.9):
		world.level_here(pp.x, pp.z, 3.6)   # Würfelstil: Koppel eben
		var pen: Node3D = Pieces.pen(); pen.scale = Vector3(0.7, 1.0, 0.7)
		pen.position = Vector3(pp.x - c.x, world.node_ground(pen, pp) - c.y, pp.z - c.z); pen.rotation.y = face + (PI * 0.5 if s > 0 else -PI * 0.5); root.add_child(pen); world.settle_parts(pen)
		world.add_obstacle(pp, 2.6)
		put.call(Pieces.PR + "Stall_Cart_Empty.gltf", 1.3, 2.0, pp + fwd * 4.2, face + r.randf_range(-0.6, 0.6), 0.9)
	# Vorräte links und rechts vom Bergfried-Eingang
	for sx in [-1.0, 1.0]:
		var vp: Vector3 = kdoor + side * sx * (kw * 0.5 - 0.4) - fwd * 0.3
		if not free.call(vp, 0.7): continue
		var ks: Array = ["Barrel.gltf", "Crate_Wooden.gltf", "Barrel_Apples.gltf", "Bag.gltf"]
		for k in 2 + r.randi() % 2:
			put.call(Pieces.PR + ks[r.randi() % ks.size()], 0.65, 0.65, vp + side * sx * k * 0.7 + fwd * r.randf_range(-0.3, 0.3), r.randf() * TAU, 0.45 if k == 0 else 0.0)
	# Schmiede: Amboss und Feuerholz vor der Tür
	var sm: Vector3 = at.call(R * 0.05 + 3.2, -R * 0.55 + 2.4)
	if free.call(sm, 0.8):
		put.call(Pieces.PR + "Anvil_Log.gltf", 0.8, 0.6, sm, face + PI * 0.5, 0.5)
	var wp2: Vector3 = at.call(R * 0.05 - 3.4, -R * 0.55 + 2.0)
	if free.call(wp2, 0.9):
		var wpn: Node3D = Pieces.woodpile(r); wpn.position = Vector3(wp2.x - c.x, world.node_ground(wpn, wp2) - c.y, wp2.z - c.z); wpn.rotation.y = face; root.add_child(wpn)
		world.add_obstacle(wp2, 0.7, 0.45, 0.9)

## Zufallsstelle, an der eine Figur frei steht (nicht in Mauer, Turm oder Haus); sonst die letzte
func _free_spot(gen: Callable) -> Vector3:
	var p: Vector3 = gen.call()
	for i in 20:
		var ok: bool = world.walkable(p)
		for d in [Vector3(0.8, 0, 0), Vector3(-0.8, 0, 0), Vector3(0, 0, 0.8), Vector3(0, 0, -0.8)]:
			ok = ok and world.walkable(p + d, p)
		if ok: return p
		p = gen.call()
	return p

func _archer(top: Vector3, outw: Vector3, fi: int, herald: Color, vk := ""):
	var sp := {"volk": vk, "herald": herald, "arms": ["bow"], "shields": [""]}
	if fi < places.size() and places[fi].get("reb", false): sp = load("res://scripts/aufstand.gd").truppe(sp)
	var a = world.creatures.spawn("soldat", top - outw * 0.3, sp)   # Mauerschütze mit Bogen
	a.perch = top.y; a.yaw = atan2(outw.x, outw.z); a.fortress = fi; a.home = top
	a.spec = a.spec.duplicate(); a.spec["ai"] = "none"; a.spec["flee_r"] = 0.0
	a.set_meta("cd", randf() * 2.0)
	return a

## Neue Besatzung in der Farbe des neuen Reichs (nach einer Eroberung durch ein anderes Reich)
func _fort_garrison(pl: Dictionary) -> void:
	var fi := places.find(pl)
	var herald: Color = realm_col(pl)
	for g in pl.get("guards", []) + pl.get("archers", []):
		if is_instance_valid(g): world.creatures.remove(g)
	pl["guards"] = []; pl["archers"] = []
	pl["ghp"] = 100.0; pl["gbroken"] = false; _gate_apply(pl, true)
	if pl["own"]: return
	var c: Vector3 = pl["pos"]
	for i in (6 if pl.get("cap", false) else 4):
		var gp: Vector3 = _free_spot(func(): var q: Vector3 = c + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8)); q.y = world.h(q.x, q.z); return q)
		var g = world.creatures.spawn("soldat", gp, _besatzung(pl)); g.home = c; g.fortress = fi
		pl["guards"].append(g)
	var lp: Vector3 = _free_spot(func(): var q: Vector3 = c + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)); q.y = world.h(q.x, q.z); return q)
	var lord = world.creatures.spawn("ritter", lp, _besatzung(pl, {"nm": "Anführer der Rebellen"} if pl.get("reb", false) else {})); lord.home = c; lord.fortress = fi
	pl["guards"].append(lord)
	for ap in pl.get("apts", []): pl["archers"].append(_archer(ap[0], ap[1], fi, herald, volk_von(pl)))
	_field_guard(pl, fi, herald)

## Aussehen der Besatzung: Reichsfarbe und Volk, bei Rebellen zusammengewürfelt (aufstand.gd)
func _besatzung(pl: Dictionary, extra := {}) -> Dictionary:
	var o := {"volk": volk_von(pl), "herald": realm_col(pl)}; o.merge(extra, true)
	if pl.get("reb", false): o = load("res://scripts/aufstand.gd").truppe(o)
	if extra.has("nm"): o["nm"] = extra["nm"]
	return o

## Feldwache mit Speer: pendelt vor den Feldern auf und ab, verteidigt die Bauern
func _field_guard(pl: Dictionary, fi: int, herald: Color) -> void:
	if not pl.has("fgp") or world.in_lake(pl["fgp"], 3.0): return
	var gp: Vector3 = pl["fgp"]; gp.y = world.h(gp.x, gp.z)
	var g = world.creatures.spawn("soldat", gp, _besatzung(pl, {"arms": ["spear"], "roam": 8.0, "leash": 30.0, "nm": "Feldwache"}))
	g.home = gp; g.fortress = fi
	pl["guards"].append(g)

# ---------------- Burgtor (Web v1.55): zu, solange die Burg feindlich ist; Rammbock/Katapult brechen es ----------------
func _gate_setup(pl: Dictionary, root: Node3D, H: float) -> void:
	var g: Vector3 = pl["gate"]
	var best: Node3D = null; var bd := 1e9
	for ch in root.get_children():
		var tn = ch.get_node_or_null("Tor") if ch is Node3D else null
		if tn and (ch as Node3D).global_position.distance_to(g) < bd: bd = (ch as Node3D).global_position.distance_to(g); best = tn
	if best == null: return
	pl["gtor"] = best; pl["ghp"] = 100.0; pl["gbroken"] = false
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(4.2, H, 0.7)
	cs.shape = bs; cs.position = Vector3(0, H * 0.5, 0); sb.add_child(cs); best.add_child(sb)
	sb.position = Vector3(0, 0, best.get_child(0).position.z)
	pl["gbody"] = cs
	_gate_apply(pl, true)

func gate_closed(pl: Dictionary) -> bool:
	if not pl.has("gtor") or pl["own"] or bool(pl.get("gbroken", false)): return false
	var i := places.find(pl)
	var want: bool = (world.diplomacy != null and world.diplomacy.hostile(i)) or (not battle.is_empty() and battle["pl"] == pl)
	# bist du drinnen, bleibt das Tor offen, bis du draußen bist (sonst säßest du fest)
	if want and pl.get("gstate", false) == false and (world.player.global_position - pl["pos"]).length() < float(pl.get("R", 20.0)) - 1.0: return false
	return want

func _gate_apply(pl: Dictionary, instant := false) -> void:
	if not pl.has("gtor") or not is_instance_valid(pl["gtor"]): return
	var closed := gate_closed(pl)
	if pl.get("gstate", null) == closed and not instant: return
	pl["gstate"] = closed
	var tor: Node3D = pl["gtor"]
	(pl["gbody"] as CollisionShape3D).set_deferred("disabled", not closed)
	var broken := bool(pl.get("gbroken", false))
	for i in 2:
		var leaf: Node3D = tor.get_child(i); var side := -1.0 if i == 0 else 1.0
		var ry := 0.0 if closed or broken else side * -1.35
		var rx := (-1.25 if broken else 0.0)
		if instant: leaf.rotation = Vector3(rx, ry, 0)
		else: create_tween().tween_property(leaf, "rotation", Vector3(rx, ry, 0), 1.2 if broken else 2.0)

## Treffer aufs Tor (Rammbock, Katapult, Heere anderer Reiche)
func gate_hit(pl: Dictionary, dmg: float, by_player := true) -> void:
	if not gate_closed(pl): return
	pl["ghp"] = float(pl.get("ghp", 100.0)) - dmg
	var g: Vector3 = pl["gate"] + Vector3(0, 2.0, 0)
	world.fx_hit(g, Color(0.45, 0.32, 0.2)); world.sound.play("hit_wood", g, 2.0, 0.7)
	if float(pl["ghp"]) <= 0.0:
		pl["gbroken"] = true; _gate_apply(pl)
		world.fx_smoke(g)
		if by_player:
			fame += 3
			world.ui.banner(tr("Tor von %s gebrochen!") % pl["nm"], tr("Stürm die Burg – besiege alle Wachen."), "_swords", Color(0.85, 0.55, 0.25))

## Nächste feindliche Burg in Reichweite (für Belagerungsgeräte)
func hostile_fort_near(pos: Vector3, r: float) -> Variant:
	var best = null; var bd := r
	for i in places.size():
		var pl: Dictionary = places[i]
		if pl["t"] != "f" or pl["own"] or not pl.has("gate"): continue
		if world.diplomacy and not world.diplomacy.hostile(i): continue
		var d: float = (pl["pos"] as Vector3).distance_to(pos)
		if d < bd + 25.0 and (pl["gate"] as Vector3).distance_to(pos) < bd: bd = (pl["gate"] as Vector3).distance_to(pos); best = pl
	return best

## Festungswache gefallen → erobert, wenn keine mehr steht
func guard_died(c) -> void:
	if c.fortress < 0 or c.fortress >= places.size(): return
	var pl: Dictionary = places[c.fortress]
	if pl["own"]: return
	if not battle.is_empty() and battle["pl"] == pl: return   # Reichsschlacht: entscheidet _battle_tick
	for g in pl["guards"]:
		if is_instance_valid(g) and g.alive(): return
	if pl.has("work"): return WT.defeated(self, pl)
	_conquer(pl)

func _conquer(pl: Dictionary) -> void:
	pl.erase("reb"); pl["loy"] = 45
	if pl["t"] == "v": pl.erase("guards")   # Rebellen im Dorf besiegt
	pl["own"] = true; pl["cq"] = world.clock
	for a in pl.get("archers", []):   # Mauerschützen ergeben sich
		if is_instance_valid(a): world.creatures.remove(a)
	pl["archers"] = []
	_set_flag(pl, my_col())
	_gate_apply(pl)
	fame += 20
	world.surv.add("coin", 60)
	for i in 3: _spawn_res(pl)   # Web: die Bauern der Burg arbeiten jetzt für dich
	world.toast("+20 Ruhm, +60 Münzen. Die Festung zahlt dir jetzt Abgaben – ihre Bauern arbeiten jetzt für dich.")
	if world.laufbahn.an() and not world.laufbahn.herrscher():
		world.laufbahn.erobert(pl); return world.ui.banner("%s erobert" % pl["nm"], tr("Die Festung gehört jetzt deinem Volk."), "_swords")
	world.laufbahn.erobert(pl)
	world.ui.banner("%s erobert" % pl["nm"], "Die Festung gehört jetzt dir.", "_swords")

# ---------------- Handel ----------------
func trade_open(trader, extra := {}, sell_mult := 1.0, left := {}) -> void:   # left: Restmenge je Sonderware (leer = unbegrenzt)
	var ui = world.ui; var UT = ui.UT
	var pl = _place_of(trader)
	var f: float = 1.0 if pl == null or not pl["own"] else 0.85
	var fs: float = f / sell_mult   # sell_mult hebt nur den Verkaufspreis (Hafen, Jahrmarkt) – Kaufen bleibt gleich teuer
	var body: VBoxContainer = ui.window(String(trader.nm), "_anchor" if not extra.is_empty() else "_scales", 980.0, "", 470.0)
	var re := {}   # Behälter: eine Lambda merkt sich lokale Variablen als Kopie, das Fenster wurde nach dem Kauf nie neu gezeichnet (Münzen im Minus)
	var row := func(k: String, note: String, acts: Array) -> void:
		var pc := PanelContainer.new(); pc.theme_type_variation = "Card"; body.add_child(pc)
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 14); pc.add_child(h)
		h.add_child(ui.item_slot(k, 1, 54.0))
		var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 0); v.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(v)
		var nl = ui.lbl(world.surv.NM.get(k, k), 17); nl.add_theme_font_override("font", UT.font_bold()); v.add_child(nl)
		v.add_child(ui.lbl(("Im Besitz: %d" % world.surv.count(k)) + ("   ·   " + note if note != "" else ""), 14, UT.TEXT_DIM))
		for a in acts:
			var bt := Button.new(); bt.text = a[0]; bt.icon = UT.icon("_coin"); bt.add_theme_constant_override("icon_max_width", 20)
			bt.custom_minimum_size = Vector2(178, 42); bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER; bt.disabled = not a[1]
			if a.size() > 3 and a[3]: bt.theme_type_variation = "PrimaryButton"
			bt.pressed.connect(func():
				a[2].call()
				if world.sound: world.sound.play("coin")
				re["fill"].call())
			h.add_child(bt)
	re["fill"] = func():
		ui.set_window_sub("Deine Münzen: %d" % world.surv.count("coin"))
		for ch in body.get_children(): ch.queue_free()
		var coins: int = world.surv.count("coin")
		if not extra.is_empty():
			body.add_child(ui._section("Waren von weit her", "seltene Waren, die es sonst nicht gibt"))
			for k in extra:
				var pr: int = int(extra[k])
				var cb := func():
					world.surv.inv["coin"] -= pr
					if left.has(k): left[k] -= 1
					if k in ["saddle", "boat", "sword", "arm", "axe", "pick"]: world.surv.give_tool(k)
					else: world.surv.add(k, 1, false)
				var tool: bool = k in ["sword", "arm", "axe", "pick", "saddle"] and world.surv.owns(k)   # ein zweites brächte nichts
				row.call(k, (tr("noch %d") % left[k]) if left.has(k) else "", [["1 kaufen · %d" % pr, coins >= pr and int(left.get(k, 1)) > 0 and not (tool and not left.is_empty()), cb, true]])
		body.add_child(ui._section("Nutztiere", "kommen ins Gehege"))
		for kd in world.farm.KIND:
			if kd == "pute" and not world.research.has("nw"): continue   # Truthahn kommt aus der Neuen Welt
			var ik: String = world.farm.item(kd)
			var pr: int = int(round(world.farm.KIND[kd]["price"] * f))
			row.call(ik, "", [["1 kaufen · %d" % pr, coins >= pr, func(): world.surv.inv["coin"] -= pr; world.surv.add(ik, 1, false)]])
		body.add_child(ui._section("Waren", "je 5 Stück" + ("  ·  Rabatt in deinem Dorf" if f < 1.0 else "")))
		for k in TR:
			if k == "pumpkin" and not world.research.has("nw"): continue   # Kürbis kommt erst aus der Neuen Welt
			if k == "star" and world.surv.count("star") < 5: continue      # Sternenerz: nur Ankauf (Zeile erscheint, wenn du welches hast)
			var buy: int = maxi(2, int(round(TR[k] * 1.2 * f)))
			var sell: int = clampi(int(round(TR[k] * 0.85 / fs)), 0, buy - 1)   # nie teurer verkaufen als einkaufen (kein Geld aus dem Nichts)
			if extra.has(k): sell = mini(sell, int(int(extra[k]) * 0.8) / 1)   # Sonderwaren: Ankauf unter dem eigenen Verkaufspreis
			var acts: Array = []
			if k != "star": acts.append(["Kaufen · %d" % (buy * 5), coins >= buy * 5, func(): world.surv.inv["coin"] -= buy * 5; world.surv.add(k, 5, false)])   # Sternenerz kauft der Händler nur an
			if sell > 0: acts.append(["Verkaufen · %d" % (sell * 5), world.surv.count(k) >= 5, func(): world.surv.inv[k] -= 5; world.surv.add("coin", sell * 5, false)])
			row.call(k, "", acts)
		world.surv.changed.emit()
	re["fill"].call()

func _place_of(npc) -> Variant:
	for pl in places:
		if pl["nm"] == npc.villager: return pl
	return null

## Dorfbewohner ansprechen: Schutzbrief anbieten (Dorf schließt sich dir an)
func villager_talk(npc) -> void:
	var pl = _place_of(npc)
	if pl == null: return
	if pl.has("work"): return WT.talk(self, npc, pl)
	if npc.has_meta("wirt"): return world.haus.wirt_reden(npc, pl)
	if npc.has_meta("fuhr"): return world.fahrt.reden(npc, pl)
	if npc == world.laufbahn.vs.hauptmann: return world.laufbahn.vs.reden(npc)
	if world.laufbahn.weg.dran(npc): return world.laufbahn.weg.rede(npc)
	if world.laufbahn.an() and world.laufbahn.eigener_ort(pl) and npc == pl.get("king") and not world.laufbahn.herrscher(): return world.laufbahn.audienz(npc)
	if world.quests.giver(pl) == npc: return world.quests.talk(npc, pl)
	if pl["own"]:
		if npc in residents(pl): return res_menu(npc, pl)
		return world.toast("%s: „Gott schütze unseren Herrn!“" % npc.nm)
	if pl["t"] == "f": return world.toast("%s: „Wir dienen unserem Burgherrn.“" % npc.nm)
	if pl.has("work"): return WT.talk(self, npc, pl)
	if npc == pl.get("lord") or String(npc.nm).begins_with("Vorsteher"): return _charter(npc, pl)
	var ui = world.ui
	var body: VBoxContainer = ui.window("%s aus %s" % [npc.nm, pl["nm"]], "_person", 600.0, "Bewohner des Dorfs" if npc.male else "Bewohnerin des Dorfs")
	world.arbeit.zeile(body, npc, pl)
	if world.laufbahn.eigener_ort(pl):
		if body.get_child_count() == 0: body.add_child(ui.lbl(tr("„Schön, dich zu sehen!“"), 17))
		return
	world.settlers.ui_row(body, "Schutzbrief anbieten (100 Münzen)", "Das Dorf schließt sich dir an – ab Titel Freiherr", func(): ui.close_window(); _charter(npc, pl))
	world.settlers.ui_row(body, "Abwerben (25 Münzen, ungesehen!)", "Zieht heimlich zu dir – sieht dich eine Dorfwache, misslingt es", func(): ui.close_window(); poach(npc, pl))

## Bauern abwerben (Web poach): 25 Münzen, Platz in der Siedlung, keine Dorfwache darf dich sehen (18 m), nicht im Krieg
func poach(npc, pl: Dictionary) -> void:
	var i := places.find(pl)
	if world.diplomacy and world.diplomacy.war.has(i): return world.toast("%s: „Verschwinde! Im Krieg wirbst du niemanden ab – erobere das Dorf.“" % npc.nm)
	if world.surv.count("coin") < 25: return world.toast("Abwerben kostet 25 Münzen.")
	if world.settlers.settlers().size() >= world.settlers.capacity(): return world.toast("In deiner Siedlung ist kein Platz – bau erst mehr Häuser.")
	var pp: Vector3 = world.player.global_position
	# Web: eine Dorfwache in 18 m mit freier Sicht erwischt dich – jetzt mit Sichtkegel wie beim Schleichen
	var seen: Array = world.settlers.list.filter(func(q): return is_instance_valid(q) and q.has_meta("vguard") and q.villager == pl["nm"] and q.alive() and q.position.distance_to(pp) < 18.0 \
		and world.stealth.sees_player(q.position + Vector3(0, 1.6, 0), Vector3(sin(q.yaw), 0, cos(q.yaw)), world.stealth.vis_range(18.0) if world.stealth.sneak else 18.0, [] as Array[RID]) > 0.0)
	if not seen.is_empty():
		if world.diplomacy: world.diplomacy.rel[i] = int(world.diplomacy.rel.get(i, 0)) - 10
		var near: Array = world.settlers.list.filter(func(q): return is_instance_valid(q) and q.has_meta("vguard") and q.villager == pl["nm"] and q.alive() and q.position.distance_to(pp) < 35.0)
		near.sort_custom(func(a, b): return a.position.distance_to(pp) < b.position.distance_to(pp))
		for q in near.slice(0, 3): q.set_meta("chase", world.clock + 25.0)   # Web: Vorauskommando jagt dich 25 s
		return world.toast("⚠ %s hat dich beim Abwerben erwischt! Die Wachen greifen an – lauf weg oder kämpfe. Schleich dich ungesehen heran." % seen[0].nm)
	world.surv.inv["coin"] -= 25; world.surv.changed.emit()
	pl["npcs"].erase(npc); npc.villager = ""; npc.recruited = true; npc.set_job(0); npc.wander_home = world.settlers.base()
	world.toast("🤝 %s verlässt heimlich %s und zieht zu dir. Gib einen Beruf: Tab → Siedlung." % [npc.nm, pl["nm"]])

func _charter(npc, pl: Dictionary) -> void:
	if rank < 2: return world.toast("%s: „Wir zahlen nur einem Freiherrn Abgaben.“ (Titel am Thron erlangen)" % npc.nm)
	if world.surv.count("coin") < 100: return world.toast("%s: „Ein Schutzbrief kostet 100 Münzen, Herr.“" % npc.nm)
	world.surv.inv["coin"] -= 100; world.surv.changed.emit()
	pl["own"] = true; _set_flag(pl, my_col()); fame += 10
	world.toast("%s steht jetzt unter deinem Schutz! +10 Ruhm, Abgaben jede Minute." % pl["nm"])

# ---------------- Titel & Hof ----------------
func pop() -> int:
	var n: int = world.settlers.settlers().size()
	for pl in places:
		if pl["own"] and pl["t"] == "v": n += pl["npcs"].size()
	return n

func own_n() -> int: return places.filter(func(p): return p["own"]).size()
func own_f() -> int: return places.filter(func(p): return p["own"] and p["t"] == "f").size()

func need(r: int) -> Array:
	var st: int = world.settlers.stage
	match r:
		1: return [["3 Siedler", world.settlers.settlers().size() >= 3], ["Thron", world.build.find_any(35)]]
		2: return [["Stufe Dorf", st >= 2], ["8 Einwohner", pop() >= 8], ["15 Ruhm", fame >= 15]]
		3: return [["eroberte Siedlung", own_n() >= 1], ["15 Einwohner", pop() >= 15], ["45 Ruhm", fame >= 45]]
		4: return [["eigene Festung", own_f() >= 1], ["Stufe Kleinstadt", st >= 3], ["25 Einwohner", pop() >= 25], ["90 Ruhm", fame >= 90]]
		5: return [["2 Festungen", own_f() >= 2], ["Stufe Stadt", st >= 4], ["35 Einwohner", pop() >= 35], ["160 Ruhm", fame >= 160]]
	return []

func court() -> void:
	var ui = world.ui; var UT = ui.UT
	var body: VBoxContainer = ui.window("Hof halten", "_crown", 860.0, "Titel: %s   ·   Ruhm %d" % [TTL[rank], fame], 640.0)
	var stats := HBoxContainer.new(); stats.add_theme_constant_override("separation", 10); body.add_child(stats)
	for st in [["_person", "Einwohner", str(pop())], ["_realm", "Besitz", "%d Orte" % own_n()], ["_trophy", "Ruhm", str(fame)]]:
		var pc := PanelContainer.new(); pc.theme_type_variation = "Card"; pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; stats.add_child(pc)
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); pc.add_child(h)
		h.add_child(ui.icon_rect(st[0], 34))
		var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 0); h.add_child(v)
		v.add_child(ui.lbl(st[1], 13, UT.TEXT_DIM)); var n = ui.lbl(st[2], 20); n.add_theme_font_override("font", UT.font_bold()); v.add_child(n)
	body.add_child(ui.lbl("Jeder Titel bringt +2 Siedlerplätze und +10 % Abgaben.", 15, UT.TEXT_DIM))
	if rank >= 5:
		body.add_child(UT.title_label("Du trägst die höchste Krone des Tals.", 22)); _court_extra(body); return
	var nd := need(rank + 1)
	var ok := true
	for r in nd: ok = ok and r[1]
	body.add_child(ui._section("Nächster Titel: %s" % TTL[rank + 1], ""))
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 8); body.add_child(g)
	for r in nd:
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); h.custom_minimum_size.x = 340; g.add_child(h)
		h.add_child(ui.icon_rect("_check" if r[1] else "_lock", 24))
		h.add_child(ui.lbl(r[0], 16, UT.TEXT if r[1] else UT.TEXT_DIM))
	var b: Button = UT.icon_button("Krönung: %s werden" % TTL[rank + 1], "_crown", true); b.custom_minimum_size = Vector2(0, 54); b.disabled = not ok
	_court_extra(body)
	b.pressed.connect(func():
		rank += 1; fame += 5
		ui.close_window()
		ui.banner(TTL[rank], "Fanfaren erklingen – das Tal huldigt dir.", "_crown"))
	body.add_child(b)

## Mögliche Fälle (Web): Rang erreicht („r“), nicht derselbe wie zuletzt, Gesandter nur mit feindlichen Festungen
func _petitions() -> Array:
	return EVS.filter(func(e): return int(e.get("r", 0)) <= rank and String(e["t"]) != _pet_last \
		and (String(e["t"]) != "Ein Gesandter" or range(places.size()).any(func(i): return places[i]["t"] == "f" and not places[i]["own"] and world.diplomacy.hostile(i))))

## Bittsteller vor dem Thron (Original EVS)
func petition(npc) -> void:
	var ui = world.ui; var UT = ui.UT
	var ev: Dictionary = npc.get_meta("ev")
	var body: VBoxContainer = ui.window(String(ev["t"]), "_scroll", 780.0, "Ein Bittsteller tritt vor deinen Thron", 0.0, false)
	var d = ui.lbl(String(ev["d"]), 18); d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.custom_minimum_size.x = 700; body.add_child(d)
	body.add_child(ui._section("Dein Urteil", ""))
	for o in ev["o"]:
		var b := Button.new(); b.text = String(o[0]); b.custom_minimum_size = Vector2(0, 48)
		b.disabled = not _can_effect(o[1])
		b.pressed.connect(func():
			_effect(o[1]); world.toast(String(o[2]))
			ui.close_window()
			world.settlers.list.erase(npc); npc.queue_free(); petitioner = null)
		body.add_child(b)

const EFF_KEY := {"coin": "coin", "wood": "wood", "stone": "stone"}
func _can_effect(e: Dictionary) -> bool:
	if (e.has("set") or e.has("kn")) and world.settlers.settlers().size() >= world.settlers.capacity(): return false   # kein Bett frei
	for k in e:
		var v := int(e[k])
		if v >= 0: continue
		if k == "food" and world.research.can_pay({"food": -v}) == false: return false
		if EFF_KEY.has(k) and world.surv.count(EFF_KEY[k]) < -v: return false
	return true

func _effect(e: Dictionary) -> void:
	for k in e:
		var v := int(e[k])
		match k:
			"food":
				if v < 0: world.research.pay({"food": -v})
				else: world.surv.add("ration", v)
			"coin", "wood", "stone":
				if v < 0: world.surv.inv[k] = world.surv.count(k) + v
				else: world.surv.add(k, v)
			"fm": fame = maxi(0, fame + v)
			"md": world.settlers.court_mood += v
			"set", "kn":   # Web addSet: neuer Siedler mit Beruf (Ritter = Wache mit Rüstung)
				var b: Vector3 = world.settlers.base() + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
				var male: bool = randf() < 0.5 or k == "kn"
				var ns = world.settlers.spawn({"nm": (world.settlers.NAMES_M if male else world.settlers.NAMES_F).pick_random(), "male": male, "rec": true}, b)
				ns.set_job(5 if k == "kn" else v)
				if k == "kn": ns.ga = true; ns.hp = ns.max_hp()
			"pc":   # Waffenruhe: alle feindlichen Festungen halten einen Tag still
				if world.diplomacy:
					for i in places.size():
						if places[i]["t"] == "f" and not places[i]["own"]: world.diplomacy.truce[i] = maxi(int(world.diplomacy.truce.get(i, -1)), world.creatures.day + 1)
	world.surv.changed.emit()

# ---------------- Laufzeit ----------------
func _process(dt: float) -> void:
	for f in mills: (f as Node3D).rotation.z += dt * 0.55
	_wall_archers(dt)
	_garr_tick(dt)
	_gate_t -= dt
	if _gate_t <= 0.0:
		_gate_t = 0.5
		for pl in places: if pl["t"] == "f": _gate_apply(pl)
	_realm_wars(dt)
	_army_tick(dt)
	_pcamp_tick(dt)
	_camps_tick(dt)
	_battle_tick(dt)
	# Dörfer wachsen: alle ~10 Tage eine Stufe (Palisade → Steinmauer), mehr Häuser, Mühle, Schmiede
	_grow_t -= dt
	if _grow_t <= 0.0:
		_grow_t = 45.0
		for pl in places:
			if pl["t"] == "v" and not pl.has("work"): _village_era(pl)
		for pl in places:
			if pl["t"] != "v" or pl.has("work") or int(pl.get("stage", 2)) >= 2: continue
			var want := mini(int(pl.get("mx", 2)), int(pl["base"]) + (world.creatures.day - int(pl["day0"])) / 10)
			if want > int(pl["stage"]):
				_grow_village(pl, want)
				if world.player.global_position.distance_to(pl["pos"]) < 160.0:
					world.toast("%s wächst: %s" % [pl["nm"], "neue Steinmauer und Türme" if want >= 2 else "Palisade, Schmiede und Mühle"])
	_res_t -= dt
	if _res_t <= 0.0: _res_t = 14.0; _res_tick(); WT.tick(self, 14.0)
	if not goods_cars.is_empty(): _goods_tick()
	WT.carts_tick(self)
	_inc_t += dt
	if _inc_t >= 60.0:
		_inc_t = 0.0
		var inc := 0
		for pl in places:
			if pl["own"]: inc += 12 if pl["t"] == "f" else 5
		inc = int(inc * (1.0 + rank * 0.1) * (2.0 if world.research.has("gov") else 1.0))
		inc += int(ed.get("tax", 1)) * world.settlers.settlers().size()   # Steuern der eigenen Siedler
		if inc > 0: world.surv.add("coin", inc)
		_loyalty_tick()
	# Bittsteller (mit Thron, ab 2 Siedlern)
	_pet_t -= dt
	if _pet_t <= 0.0:
		_pet_t = randf_range(90.0, 270.0)
		var thr = world.settlers.find_piece(35)
		if thr and petitioner == null and world.settlers.settlers().size() >= 2:
			var ev: Dictionary = _petitions().pick_random()
			_pet_last = String(ev["t"])
			var p: Vector3 = thr["pos"] + Vector3(0, 0, 2.2).rotated(Vector3.UP, thr["rot"])
			petitioner = world.settlers.spawn({"nm": "Bittsteller", "male": randf() < 0.6, "rec": false}, p)
			petitioner.villager = "_pet"; petitioner.wander_home = p
			petitioner.set_meta("ev", ev)
			world.toast("Ein Bittsteller wartet vor deinem Thron: „%s“" % String(ev["t"]))
	_sieges(dt)

## Belagerung: ab Tag 7, mit ≥4 Siedlern und ≥8 Bauteilen; 60 s Vorwarnung (Original Anfängerschutz)
func _sieges(dt: float) -> void:
	if world.surv.dif() == 0: return   # Friedlich: keine Überfälle und Belagerungen
	# in Spieltagen gezählt (Schlafen zählt mit); Kriegsmodus wie bisher alle 600 s echte Spielzeit
	var war: bool = world.diplomacy != null and world.diplomacy.war_mode
	if war: _siege_t += dt / 600.0
	elif _siege_tod >= 0.0: _siege_t += fposmod(world.tod - _siege_tod, 1.0)
	_siege_tod = world.tod
	if not _warn.is_empty():
		_warn["t"] -= dt
		if _warn["t"] <= 0.0:
			world.angriff.start(_warn["pl"])   # Wellen, Rammbock, Leitern, Artillerie (angriff.gd)
			_warn = {}
		return
	if _siege_t < (1.0 if war or world.surv.dif() == 2 else 2.0): return   # Entscheid 25.12.: höchstens alle 2 Tage, auf „Hart“ täglich
	_siege_t = 0.0
	if world.creatures.day < 7 or world.settlers.settlers().size() < 4 or world.build.placed.size() < 8: return
	var enemies := places.filter(func(p): return p["t"] == "f" and not p["own"] and (world.diplomacy == null or world.diplomacy.hostile(places.find(p))))
	if enemies.is_empty(): return
	warn_attack(enemies.pick_random())

func warn_attack(pl: Dictionary) -> void:
	if not _warn.is_empty(): return
	var sec := 60.0 + (90.0 if world.research.has("tele") else 0.0) + (120.0 if world.defense and world.defense.has_radar() else 0.0)
	_warn = {"pl": pl, "t": sec}
	var who := "Der Telegraf meldet" if world.research.has("tele") else "Späher melden"
	world.toast(tr(who) + ": " + tr("%s schickt Truppen gegen dich! Angriff in %d Sekunden – stell Wachen auf!") % [pl["nm"], int(sec)])

# ---------------- Speichern ----------------
func save_state() -> Dictionary:
	return {"sg": _siege_t, "gc": goods_cars.filter(func(e): return is_instance_valid(e[0])).map(func(e): return [e[1], e[2], e[0].global_position.x, e[0].global_position.z]), "troop": troop, "garr": places.map(func(p): return p.get("garr", {})), "res": places.map(func(p): return {"r": residents(p).map(func(q): return [q.nm, q.male, String(q.get_meta("fk", ""))]), "wh": p.get("wh", {})} if p["own"] else {}), "rank": rank, "fame": fame, "own": places.map(func(p): return p["own"]), "ring": ring, "ed": ed, "arms": arms, "loy": places.map(func(p): return [int(p.get("loy", 60)), int(p.get("vogt", 0))]), "rk": places.map(func(p): return int(p.get("realm", -1))), "cp": camps.map(func(c): return [int(c["k"]), int(c["ti"]), c["p"].x, c["p"].z, int(c["n"])]), "gh": places.map(func(p): return [float(p.get("ghp", 100.0)), bool(p.get("gbroken", false))]), "ar": [army_alive().size(), army_mode, army_hold.x, army_hold.y, army_hold.z], "at": army_alive().map(func(u): return maxi(SQ.find(u.kind), 0)), "sf": squads.map(func(q): return int(q.get("form", 0))), "pc": [] if pcamp.is_empty() else [int(pcamp["ti"]), pcamp["p"].x, pcamp["p"].z], "wt": WT.save(self)}

func load_state(d: Dictionary) -> void:
	_siege_t = float(d.get("sg", 0.0)); _siege_tod = -1.0
	rank = int(d.get("rank", 0)); fame = int(d.get("fame", 0))
	troop = d.get("troop", {"d": 0, "h": 0})
	for e in goods_cars: if is_instance_valid(e[0]): world.creatures.remove(e[0])
	goods_cars = []
	for g in d.get("gc", []):   # Karawanen unterwegs weiterziehen lassen
		var c = world.creatures.karawane(Vector3(float(g[2]), world.h(float(g[2]), float(g[3])), float(g[3])))
		c.home = world.settlers.base()
		if world.roads: c.route = world.roads.route(c.global_position, c.home)
		c.set_meta("own_goods", true); c.set_meta("amb_chk", true)
		goods_cars.append([c, g[0], g[1]])
	ring = d.get("ring", {})
	ed = d.get("ed", {"tax": 1, "ra": 1, "wk": 1, "feast": -9999.0})
	ed["feast"] = minf(float(ed.get("feast", -9999.0)), world.clock)   # alte Stände ohne gespeicherte Spieluhr
	arms = d.get("arms", {"s": 0, "c": 0})
	var lo: Array = d.get("loy", [])
	for i in mini(lo.size(), places.size()): places[i]["loy"] = int(lo[i][0]); places[i]["vogt"] = int(lo[i][1])
	var rk: Array = d.get("rk", [])
	for i in mini(rk.size(), places.size()):
		if int(rk[i]) != int(places[i].get("realm", -1)): _set_realm(places[i], int(rk[i]), false)
	var ar: Array = d.get("ar", [])
	squads = [{}, {}, {}]
	for u in army: if is_instance_valid(u): world.creatures.remove(u)
	army = []
	var pc: Array = d.get("pc", [])
	pcamp = {} if pc.size() < 3 or int(pc[0]) >= places.size() else {"ti": int(pc[0]), "p": Vector3(pc[1], 0, pc[2])}
	if ar.size() >= 5:
		army_mode = int(ar[1]); army_hold = Vector3(ar[2], ar[3], ar[4])
		if army_mode == 3 and pcamp.is_empty(): army_mode = 0
		var at: Vector3 = world.player.global_position if army_mode == 0 else (army_hold if army_mode == 1 else (pcamp["p"] if army_mode == 3 else world.settlers.base()))
		var ty: Array = d.get("at", [])
		for i in int(ar[0]): _spawn_soldier(at + Vector3(randf_range(-3, 3), 0, randf_range(2, 5)), SQ[clampi(int(ty[i]) if i < ty.size() else 0, 0, SQ.size() - 1)])
		var sf: Array = d.get("sf", [])
		for i in squads.size(): squads[i] = {"o": army_mode if army_mode in [0, 1] else 0, "hold": army_hold, "form": int(sf[i]) if i < sf.size() else 0}
	var gh: Array = d.get("gh", [])
	for i in mini(gh.size(), places.size()):
		places[i]["ghp"] = float(gh[i][0]); places[i]["gbroken"] = bool(gh[i][1]); _gate_apply(places[i], true)
	camps = []
	for c in d.get("cp", []):
		if int(c[1]) < places.size() and int(c[0]) < realms.size(): camps.append({"k": int(c[0]), "ti": int(c[1]), "p": Vector3(c[2], 0, c[3]), "units": [], "n": int(c[4])})
	var o: Array = d.get("own", [])
	if not ring.is_empty(): _ring_build()
	for i in mini(o.size(), places.size()):
		if o[i]:
			places[i]["own"] = true; _set_flag(places[i], my_col())
			for g in places[i].get("guards", []) + places[i].get("archers", []):
				if is_instance_valid(g): world.creatures.remove(g)
			places[i]["archers"] = []
	if int(arms.get("s", 0)) != 0 or int(arms.get("c", 0)) != 0 or int(arms.get("p", 0)) != 0:
		var m := StandardMaterial3D.new(); m.albedo_texture = arms_tex(); m.cull_mode = BaseMaterial3D.CULL_DISABLED
		for pl in places:
			if pl["own"]: (pl["flag"].get_node("Tuch") as MeshInstance3D).material_override = m
	var ga: Array = d.get("garr", [])
	for i in mini(ga.size(), places.size()):
		if typeof(ga[i]) == TYPE_DICTIONARY and not (ga[i] as Dictionary).is_empty(): places[i]["garr"] = ga[i]
	WT.load_state(self, d.get("wt", []))   # Arbeitsstädte: Lager, geplündert/verbrannt, Palisade
	_garr_restore()
	var rs: Array = d.get("res", [])
	for i in mini(rs.size(), places.size()):
		if typeof(rs[i]) != TYPE_DICTIONARY or (rs[i] as Dictionary).is_empty() or not places[i]["own"]: continue
		var pl: Dictionary = places[i]
		for q in residents(pl):   # erzeugte Bewohner durch die gespeicherten ersetzen
			pl["npcs"].erase(q); world.settlers.list.erase(q); q.queue_free()
		for r in rs[i].get("r", []): _spawn_res(pl, {"nm": r[0], "male": r[1], "fk": r[2]})
		pl["wh"] = rs[i].get("wh", {})

## Mauerschützen: schießen Pfeile auf den Spieler, wenn die Burg feindlich ist und er näher als 36 m kommt
func _wall_archers(dt: float) -> void:
	if world.player_dead or world.diplomacy == null: return
	var pp: Vector3 = world.player.global_position
	for i in places.size():
		var pl: Dictionary = places[i]
		if pl["own"] or pl.get("archers", []).is_empty() or not world.diplomacy.hostile(i): continue
		if pl["pos"].distance_to(pp) > 70.0: continue
		for a in pl["archers"]:
			if not is_instance_valid(a) or not a.alive(): continue
			var tg = null; var tp: Vector3 = pp; var d: float = a.position.distance_to(pp)
			for u in army:   # deine Soldaten vor der Mauer sind auch Ziele
				if is_instance_valid(u) and u.alive() and u.position.distance_to(a.position) < d - 4.0: d = u.position.distance_to(a.position); tg = u; tp = u.position
			if d > 36.0: continue
			a.yaw = atan2(tp.x - a.position.x, tp.z - a.position.z); a.aim_t = 0.5
			var cd: float = float(a.get_meta("cd", 0.0)) - dt
			if cd <= 0.0:
				cd = randf_range(2.2, 3.2)
				if tg == null: _arrow_at(_bow_hand(a), pp + Vector3(0, 1.2, 0), not (world.laufbahn.feldzug.geschuetzt() and randf() < 0.6))   # Schildkröte fängt Pfeile ab
				elif int(squad(tg).get("o", 0)) == O_CREW and int((squad(tg).get("eng", {}) as Dictionary).get("id", 0)) == 58 and randf() < 0.75:
					_arrow_at(_bow_hand(a), tp + Vector3(0, 2.8, 0), false)   # prallt am Dach des Rammbocks ab
				else: world.defense._arrow(_bow_hand(a), tg, 6.0)
			a.set_meta("cd", cd)

## Pfeil startet an der Bogenhand des Schützen (vorher 1,5 m über den Füßen – sah aus wie aus dem Nichts)
func _bow_hand(a) -> Vector3:
	var hb = null
	for c in (a.human.skel.get_children() if a.human else []):
		if c is BoneAttachment3D and (c as BoneAttachment3D).bone_name == "hand_r": hb = c
	return (hb as Node3D).global_position if hb else a.position + Vector3(0, 1.5, 0)

func _arrow_at(from: Vector3, to: Vector3, hurt := true) -> void:
	var ar := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.015; cm.bottom_radius = 0.015; cm.height = 0.8
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.55, 0.4, 0.25); cm.material = m
	ar.mesh = cm; add_child(ar); ar.global_position = from
	ar.look_at(to, Vector3.UP); ar.rotate_object_local(Vector3.RIGHT, PI / 2)
	world.sound.play("cloth", from, -4.0, 1.6)
	var tw := create_tween(); tw.tween_property(ar, "global_position", to, from.distance_to(to) / 32.0)
	tw.tween_callback(func():
		# trifft, wenn der Spieler nicht ausgewichen ist (≤ 1,3 m vom Zielpunkt)
		if hurt and not world.player_dead and world.player.global_position.distance_to(to - Vector3(0, 1.2, 0)) < 1.3: world.damage_player(5.0, null)
		ar.queue_free())

# ---------------- Ringmauer der eigenen Siedlung (wie Web v1.20) ----------------
## Palisade (Radius 22/30/38 m, 2 Holz je Meter) → Ausbau zur Steinmauer mit Türmen, Torhäusern, Wehrgang
## und Treppen (3 Stein + 0,5 Holz je Meter). Abriss gibt die Hälfte zurück. Lücken an eigenen Gebäuden.
var ring := {}            # {"r": Radius, "lv": 1 Palisade / 2 Stein, "c": [x, z]}
var ring_walk: Array = [] # Wachen-Posten auf dem Wehrgang der Stein-Ringmauer: [oben, nach außen, Fuß innen]
var _ring_node: Node3D
var _ring_obs: Array = []
const RING_R := [22.0, 30.0, 38.0]

func _ring_cost(r: float, lv: int) -> Dictionary:
	var m := TAU * r
	return {"wood": int(m * 2.0)} if lv == 1 else {"stone": int(m * 3.0), "wood": int(m * 0.5)}

func ring_ui(box: VBoxContainer, refresh: Callable) -> void:
	var ui = world.ui
	box.add_child(ui._section("Ringmauer", "Schützt deine Siedlung – Banditen und Heere müssen durch die Tore"))
	if ring.is_empty():
		for r in RING_R:
			var c := _ring_cost(r, 1)
			box.add_child(ui.card_row("_build", "Palisade, Radius %d m" % int(r), "Holzpfähle rund um die Siedlungsmitte, 2 Tore", c, "Bauen", world.surv.has_cost(c), func():
				world.surv.pay(c); world.surv.changed.emit()
				var b: Vector3 = world.settlers.base()
				ring = {"r": r, "lv": 1, "c": [b.x, b.z]}; _ring_build()
				world.ui.banner("Palisade steht", "Radius %d m – Tore öffnen sich für deine Leute" % int(r), "_build"); refresh.call()))
		return
	var r: float = ring["r"]
	if int(ring["lv"]) == 1:
		var c := _ring_cost(r, 2)
		var ok: bool = world.surv.has_cost(c)
		box.add_child(ui.card_row("_build", "Zur Steinmauer ausbauen", "Mauer mit Zinnen, Rundtürmen, Torhäusern, Wehrgang und Treppen", c, "Ausbauen", ok, func():
			world.surv.pay(c); world.surv.changed.emit(); ring["lv"] = 2; _ring_build()
			world.ui.banner("Steinmauer fertig", "Steig über die Treppen auf den Wehrgang", "_build"); refresh.call()))
	var back := _ring_cost(r, int(ring["lv"]))
	for k in back: back[k] = int(back[k]) / 2
	box.add_child(ui.card_row("_demolish", "Ringmauer abreißen", "Du bekommst die Hälfte des Materials zurück", back, "Abreißen", true, func():
		for k in back: world.surv.add(k, int(back[k]), false)
		world.surv.changed.emit(); ring = {}; _ring_build(); refresh.call()))

func _ring_build() -> void:
	if _ring_node: _ring_node.queue_free(); _ring_node = null
	world.remove_obstacles(_ring_obs); _ring_obs = []; ring_walk = []
	if ring.is_empty(): return
	var c := Vector3(float(ring["c"][0]), 0, float(ring["c"][1])); c.y = world.h(c.x, c.z)
	var r: float = ring["r"]
	_ring_node = Node3D.new(); _ring_node.name = "Ringmauer"; add_child(_ring_node); _ring_node.position = c
	var n0: int = world.obstacles.size()
	var skip := func(m: Vector3) -> bool:
		for q in world.build.placed:
			if not int(q["id"]) in [27, 28] and Vector2(q["pos"].x - m.x, q["pos"].z - m.z).length() < 4.0: return true
		return false
	var sides := maxi(8, int(TAU * r / 9.0))
	var gp: Array = Castle.ring(world, _ring_node, c, r, sides, "stone" if int(ring["lv"]) == 2 else "pal", [0, sides / 2], my_col(), 5.5, 0.3, skip)
	ring_walk = []
	if int(ring["lv"]) == 2:   # Web wlG: Wachen stehen alle ~8 m auf dem Wehrgang, nicht direkt am Tor
		for w in Castle.walk:
			var top: Vector3 = w[0]
			if gp.any(func(g): return Vector2(g.x - top.x, g.z - top.z).length() < 6.5): continue
			if ring_walk.any(func(q): return q[0].distance_to(top) < 8.0): continue
			var out := Vector3(top.x - c.x, 0, top.z - c.z).normalized()
			var ft := c + out * (r - 2.6); ft.y = world.h(ft.x, ft.z)
			ring_walk.append([top, out, ft])
	_ring_obs = world.obstacles.slice(n0)
	load("res://scripts/merge.gd").merge(_ring_node)

# ---------------- Reiche führen Krieg untereinander ----------------
## Alle 5–8 Minuten greift ein Reich das nächste Dorf eines anderen Reichs an. Siegt es,
## wechseln Fahne, Mauerbanner und Kartenfarbe. Kriegsbericht als Meldung.
var _war_t := 360.0
func _realm_wars(dt: float) -> void:
	if realms.size() < 2: return
	_war_t -= dt
	if _war_t > 0.0: return
	_war_t = randf_range(300.0, 480.0)
	var k := randi() % realms.size()
	if world.laufbahn.an() and world.laufbahn.rang > 0 and k == world.laufbahn.reich: return   # dein Volk ruft dich selbst (feldzug.gd)
	var forts: Array = places.filter(func(q): return q["t"] == "f" and not q["own"] and int(q.get("realm", -1)) == k)
	if forts.is_empty(): return
	var best = null; var bd := 1e9; var src: Vector3 = Vector3.ZERO
	for q in places:
		if int(q.get("realm", -1)) == k or q.get("cap", false): continue   # Königsburgen fallen nicht
		# deine Orte: erst 15 Min nach der Eroberung, und nur bei jedem 2. Krieg ungefähr
		if q["own"] and (world.clock - float(q.get("cq", -1e9)) < 900.0 or randf() < 0.5): continue
		if camps.any(func(cp): return int(cp["ti"]) == places.find(q)): continue
		if q["own"] and world.diplomacy.realm_peace(k): continue   # verbündet oder Waffenstillstand mit einem Ort des Reichs: kein Zug gegen dich
		for f in forts:
			var d: float = (f["pos"] as Vector3).distance_to(q["pos"]) * (1.0 if q["t"] == "v" else 1.4)   # Dörfer sind leichtere Beute
			if d < bd: bd = d; best = q; src = f["pos"]
	if best == null: return
	# Feldzug: das Heer zieht sichtbar über die Karte (und durch die Welt, wenn du in der Nähe bist)
	var dir: Vector3 = (best["pos"] - src); dir.y = 0
	var n := mini(3 + places.filter(func(q): return int(q.get("realm", -1)) == k).size(), 7)
	camps.append({"k": k, "ti": places.find(best), "p": src + dir.normalized() * 30.0, "units": [], "n": n})
	if best["own"]:   # Vorwarnung mit Ankunftszeit (Web v1.35/2.18)
		var eta: int = int((dir.length() - 30.0) / CAMP_SPD)
		world.ui.banner(tr("Angriff auf %s!") % best["nm"], tr("%s schickt %d Mann – Ankunft in etwa %d Min. Verteidige deinen Ort (Karte: rote Linie).") % [tr(String(realms[k]["nm"])), n, maxi(1, eta / 60)], "_swords", Color(0.9, 0.3, 0.25))
		if world.sound: world.sound.ui("error", 2.0)
	elif world.laufbahn.eigener_ort(best): world.laufbahn.feldzug.wehr(places.find(best), n)
	else: world.toast(tr("⚔ %s zieht mit einem Heer (%d Mann) gegen %s.") % [tr(String(realms[k]["nm"])), n, best["nm"]])

## Ankunft eines Feldzugs fern vom Spieler: Ausgang wird ausgewürfelt
func _resolve(best: Dictionary, k: int) -> void:
	var size_k: int = places.filter(func(q): return int(q.get("realm", -1)) == k).size()
	var dk: int = int(best.get("realm", -1))
	var size_d: int = places.filter(func(q): return dk >= 0 and int(q.get("realm", -1)) == dk).size()
	var att := 2.0 + size_k; var dfn := 1.0 + size_d * 0.6 + int(best.get("stage", 0))
	if best["t"] == "f": dfn += 3.0   # Mauern
	if best.get("pal", {}).get("done", false): dfn += 2.5   # Palisade einer Arbeitsstadt
	if best["own"]: dfn = 1.0 + (3.0 if best["t"] == "f" else 1.0) + defenders_of(best).size() * 1.2 + int(best.get("stage", 0))
	var an: String = String(realms[k]["nm"])
	if randf() * att > randf() * dfn:
		_set_realm(best, k, true)
		world.toast("⚔ Kriegsbericht: %s hat %s erobert." % [tr(an), best["nm"]])
	else:
		world.toast("⚔ Kriegsbericht: %s wurde von %s angegriffen – die Verteidiger hielten stand." % [best["nm"], tr(an)])

var camps: Array = []          # laufende Feldzüge
var _gate_t := 0.0
const CAMP_SPD := 1.8          # m/s auf der Karte
func _camps_tick(dt: float) -> void:
	var pp: Vector3 = world.player.global_position
	for c in camps.duplicate():
		var pl: Dictionary = places[int(c["ti"])]
		var k: int = c["k"]
		var tgt: Vector3 = pl["pos"]
		if int(pl.get("realm", -1)) == k and not pl["own"]:
			_camp_despawn(c); camps.erase(c); continue
		if pl["own"] and world.diplomacy.realm_peace(k):   # unterwegs Frieden geschlossen → Heer kehrt um
			_camp_despawn(c); camps.erase(c)
			world.toast(tr("Das Heer von %s kehrt um – ihr habt Frieden geschlossen.") % tr(String(realms[k]["nm"]))); continue
		var units: Array = c["units"]
		if not units.is_empty():
			var al: Array = units.filter(func(u): return is_instance_valid(u) and u.alive())
			c["units"] = al
			if al.is_empty():
				world.toast(tr("⚔ Das Heer von %s wurde aufgerieben.") % tr(String(realms[k]["nm"]))); camps.erase(c); continue
			var m := Vector3.ZERO
			for u in al: m += u.position
			c["p"] = m / al.size()
			if pp.distance_to(c["p"]) > 230.0:
				c["n"] = al.size(); _camp_despawn(c)
			elif (c["p"] as Vector3).distance_to(tgt) < 60.0 and battle.is_empty():
				camps.erase(c); _battle_start(pl, k, al)
			continue
		var d: Vector3 = tgt - c["p"]; d.y = 0
		if world.roads: world.roads.voran(c, tgt, CAMP_SPD * dt)
		if pp.distance_to(c["p"]) < 150.0 and battle.is_empty():
			_camp_spawn(c)
		elif d.length() < 25.0:
			camps.erase(c); _resolve(pl, k)

## Nächster begehbarer Platz (Heere rücken in gerader Linie an und erschienen sonst in Felsen/Gebäuden, wo sie für immer feststeckten)
func _begehbar_bei(p: Vector3) -> Vector3:
	for r in range(0, 42, 2):
		for k in (1 if r == 0 else 12):
			var q := p + Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0)) * float(r)
			if world.walkable(q): q.y = world.h(q.x, q.z); return q
	p.y = world.h(p.x, p.z); return p

func _camp_spawn(c: Dictionary) -> void:
	var pl: Dictionary = places[int(c["ti"])]
	var dir: Vector3 = pl["pos"] - c["p"]; dir.y = 0; dir = dir.normalized()
	var units := []; var weg: Array = world.roads.route(c["p"], pl["pos"]) if world.roads else []; if not weg.is_empty(): weg.pop_back()   # das letzte Stück zum Tor steuert raid_goal
	for i in int(c["n"]):
		var sp: Vector3 = c["p"] + Vector3(-dir.z, 0, dir.x) * (i % 3 - 1) * 1.8 - dir * int(i / 3) * 2.2
		sp = _begehbar_bei(sp)
		if sp.y < world.WATER_H: continue
		var u = world.creatures.spawn("berittener" if i < int(Volk.V.get(volk_reich(int(c["k"])), {}).get("reiter", 1)) else "soldat", sp, {"volk": volk_reich(int(c["k"])), "herald": realms[int(c["k"])]["col"]})
		_mark_unit(u, pl); units.append(u); u.route = weg.duplicate()
	c["units"] = units

func _mark_unit(u, pl: Dictionary) -> void:
	u.raid = true; u.set_meta("bt", pl["nm"]); u.set_meta("btgoal", pl["pos"]); u.home = pl["pos"]
	if pl["own"] or (world.laufbahn.eigener_ort(pl) and not world.laufbahn.eigen(u)): u.set_meta("btown", true)   # greift deinen Ort an → dein Heer wehrt sich
	if pl["t"] == "f" and not pl["own"]:
		u.set_meta("btf", places.find(pl))
		if pl.has("gate"):   # erst zum Tor, dann in den Burghof (sonst rennen sie gegen die Mauer)
			var g: Vector3 = pl["gate"]; var out: Vector3 = (g - pl["pos"]); out.y = 0
			u.set_meta("btgoal", g + out.normalized() * 5.0)

func _camp_despawn(c: Dictionary) -> void:
	for u in c["units"]:
		if is_instance_valid(u): world.creatures.remove(u)
	c["units"] = []

## Deine Verteidiger eines Ortes: Soldaten deines Heers in der Nähe + Dorfwachen
func defenders_of(pl: Dictionary) -> Array:
	var out: Array = army_alive().filter(func(u): return u.position.distance_to(pl["pos"]) < 45.0)
	if pl["t"] == "v": out += world.settlers.list.filter(func(q): return is_instance_valid(q) and q.alive() and q.has_meta("vguard") and q.villager == pl["nm"])
	return out

func _set_realm(pl: Dictionary, k: int, _live: bool) -> void:
	pl.erase("reb")
	if pl["own"]:   # dein Ort ist gefallen
		pl["own"] = false
		world.ui.banner(tr("%s verloren!") % pl["nm"], tr("%s hat deinen Ort erobert. Hol ihn dir zurück.") % tr(String(realms[k]["nm"])), "_swords", Color(0.85, 0.3, 0.25))
		fame = maxi(0, fame - 10)
	var alt := int(pl.get("realm", -1)); pl["realm"] = k
	if world.laufbahn: world.laufbahn.ort_wechsel(pl, alt, k)
	_set_flag(pl, realm_col(pl))
	if pl["t"] == "f": _fort_garrison(pl)
	if pl.has("work"): WT.garrison(self, pl)
	var st := int(pl.get("stage", 0))
	if pl["t"] == "v" and st >= 1:   # Mauer mit neuen Bannern
		pl["stage"] = st - 1; _grow_village(pl, st)

# ---------------- Erlasse, Wappen, Treue (Herrschaft wie Web v1.47–1.50) ----------------
var ed := {"tax": 1, "ra": 1, "wk": 1, "feast": -9999.0}   # Steuern, Rationen, Arbeitszeit je 0/1/2; Feiertag-Abklingzeit
var arms := {"s": 0, "c": 0, "c2": 8, "p": 0}         # Wappen: Zeichen, Hauptfarbe, Zweitfarbe, Teilung
const ARMS_COL := [Color(0.15, 0.35, 0.75), Color(0.7, 0.12, 0.1), Color(0.12, 0.45, 0.2), Color(0.85, 0.65, 0.12), Color(0.35, 0.18, 0.5), Color(0.1, 0.1, 0.1),
	Color(0.88, 0.44, 0.16), Color(0.11, 0.54, 0.54), Color(0.91, 0.89, 0.82), Color(0.54, 0.35, 0.17)]
const ARMS_PAT := ["Einfarbig", "Gespalten", "Geteilt", "Dreispalt", "Dreiteilung", "Geviert", "Schräg"]
# Gleiche Farben sind erlaubt, wenn Teilung oder Zeichen anders sind (wie Frankreich/Russland).
# shortcut: KI-Reiche tragen einfarbige Fahnen ohne Zeichen, ein Spielerwappen hat immer ein Zeichen – im Einzelspiel kann es nie gleich sein; auf dem Server die genau gleiche Kombination sperren.
const ARMS_NM := ["Kreuz", "Andreaskreuz", "Sparren", "Stern", "Halbmond und Stern", "Kugel", "Turm", "Schrägbalken"]

func my_col() -> Color:
	if world.laufbahn and world.laufbahn.an(): return world.laufbahn.farbe()
	return ARMS_COL[int(arms.get("c", 0)) % ARMS_COL.size()]

## Stimmung aus den Erlassen (fließt in die Zufriedenheit der Siedler)
func edict_mood() -> float:
	var m: float = [5.0, 0.0, -10.0][int(ed.get("tax", 1))] + [-8.0, 0.0, 8.0][int(ed.get("ra", 1))] + [6.0, 0.0, -8.0][int(ed.get("wk", 1))]
	if world.clock - float(ed.get("feast", -9999.0)) < 600.0: m += 12.0
	if int(ed.get("wpf", 0)): m -= 6.0   # Wehrpflicht
	return m

## Wappenbild: Feld in Haupt- und Zweitfarbe (Teilung), Zeichen hell mit dunkler Kante, goldener Rand
func arms_tex() -> Texture2D:
	var W := 64; var H := 96
	var im := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var c1 := my_col(); var c2: Color = ARMS_COL[int(arms.get("c2", 8)) % ARMS_COL.size()]
	var pat := int(arms.get("p", 0)); var s := int(arms.get("s", 0))
	var light := c1.get_luminance() > 0.6 and (pat == 0 or c2.get_luminance() > 0.6)
	var fg := Color(0.16, 0.12, 0.08) if light else Color(0.97, 0.93, 0.82)
	var mask := PackedByteArray(); mask.resize(W * H)
	for y in H:
		for x in W:
			var u := (x - W * 0.5) / (W * 0.5); var v := (y - H * 0.45) / (H * 0.5)
			var on := false
			match s:
				0: on = absf(u) < 0.16 or absf(v) < 0.11
				1: on = absf(u * 1.5 - v) < 0.2 or absf(u * 1.5 + v) < 0.2
				2: on = absf(v + absf(u) * 0.9 - 0.1) < 0.14
				3:
					var a := atan2(v, u); var r := sqrt(u * u + v * v)
					on = r < 0.28 + 0.22 * pow(absf(cos(a * 2.5)), 6.0)
				4:
					var r1 := Vector2(u + 0.08, v).length(); var r2 := Vector2(u + 0.22, v).length()
					on = (r1 < 0.5 and r2 > 0.42) or Vector2(u - 0.42, v).length() < 0.12
				5: on = Vector2(u, v).length() < 0.42
				6: on = (absf(u) < 0.36 and v > -0.3 and v < 0.6) or (v > -0.48 and v < -0.3 and int((u + 1.0) * 5.0) % 2 == 0 and absf(u) < 0.42)
				7: on = absf(u - v * 0.7) < 0.2
			mask[y * W + x] = 1 if on else 0
			var sec := false
			match pat:
				1: sec = x >= W / 2
				2: sec = y >= H / 2
				3: sec = x >= W / 3 and x < W * 2 / 3
				4: sec = y >= H / 3 and y < H * 2 / 3
				5: sec = (x >= W / 2) != (y >= H / 2)
				6: sec = float(x) / W > float(y) / H
			im.set_pixel(x, y, c2 if sec else c1)
	for y in H:
		for x in W:
			if mask[y * W + x] == 1: im.set_pixel(x, y, fg)
			elif (x > 0 and mask[y * W + x - 1] == 1) or (x < W - 1 and mask[y * W + x + 1] == 1) or (y > 0 and mask[(y - 1) * W + x] == 1) or (y < H - 1 and mask[(y + 1) * W + x] == 1):
				im.set_pixel(x, y, fg.inverted().darkened(0.6) if not light else Color(0.95, 0.9, 0.8))
			if x < 3 or x > W - 4 or y < 3 or y > H - 4: im.set_pixel(x, y, Color(0.85, 0.66, 0.29))
	return ImageTexture.create_from_image(im)

## Thronsaal-Banner im Wappen (auch Standardwappen)
func arms_banners(m: Material = null) -> void:
	if m == null:
		m = StandardMaterial3D.new(); m.albedo_texture = arms_tex(); m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for b in get_tree().get_nodes_in_group("wappen"): (b as MeshInstance3D).material_override = m

func apply_arms() -> void:
	var m := StandardMaterial3D.new(); m.albedo_texture = arms_tex(); m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for pl in places:
		if pl["own"]: (pl["flag"].get_node("Tuch") as MeshInstance3D).material_override = m
	arms_banners(m)
	if not ring.is_empty(): _ring_build()

func _court_extra(body: VBoxContainer) -> void:
	var ui = world.ui; var UT = ui.UT
	body.add_child(ui._section("Erlasse", "Gelten für deine Siedler – Stimmung, Steuern und Fleiß"))
	var rows := [["tax", "Steuern", ["keine", "normal", "hoch"], ["+5 Stimmung", "1 Münze je Siedler/Min", "2 Münzen, −10 Stimmung"]],
		["ra", "Rationen", ["knapp", "normal", "üppig"], ["spart Essen, −8 Stimmung", "", "mehr Essen, +8 Stimmung"]],
		["wk", "Arbeitszeit", ["kurz", "normal", "lang"], ["−15 % Arbeit, +6 Stimmung", "", "+20 % Arbeit, −8 Stimmung"]]]
	for r in rows:
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); body.add_child(h)
		var l = ui.lbl(r[1], 17); l.custom_minimum_size.x = 150; h.add_child(l)
		var btns := []
		for i in 3:
			var b := Button.new(); b.toggle_mode = true; b.theme_type_variation = "TabButton"; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.text = tr(r[2][i]) + ("" if r[3][i] == "" else "\n" + tr(r[3][i])); b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			b.add_theme_font_size_override("font_size", 14); b.custom_minimum_size.y = 50
			b.button_pressed = int(ed.get(r[0], 1)) == i
			btns.append(b); h.add_child(b)
			b.pressed.connect(func():
				ed[r[0]] = i
				for o in btns: o.set_pressed_no_signal(o == b))
	var wpf := int(ed.get("wpf", 0))
	body.add_child(ui.card_row("_swords", "Wehrpflicht: " + ("An" if wpf else "Aus"), "2 Milizkämpfer bei jeder Belagerung · −6 Stimmung · −5 Treue", {}, "Ausschalten" if wpf else "Einschalten", true, func():
		ed["wpf"] = 0 if wpf else 1; world.ui.close_window(); world.toast("Wehrpflicht " + ("eingeführt: bei Belagerungen kämpfen 2 Milizkämpfer." if ed["wpf"] else "abgeschafft."))))
	var fc := {"bread": 0, "coin": 15}
	var food := 0
	for k in world.settlers.FOODS: food += world.surv.count(k)
	var cd: float = 600.0 - (world.clock - float(ed.get("feast", -9999.0)))
	body.add_child(ui.card_row("_crown", "Feiertag ausrufen", "20 Essen aus dem Lager + 15 Münzen: +12 Stimmung für 10 Minuten" if cd <= 0.0 else "Läuft noch %d Minuten" % ceili(cd / 60.0), {"coin": 15}, "Feiern", cd <= 0.0 and food >= 20 and world.surv.count("coin") >= 15, func():
		var left := 20
		for k in world.settlers.FOODS:
			var n := mini(left, world.surv.count(k))
			if n > 0: world.surv.inv[k] -= n; left -= n
		world.surv.inv["coin"] -= 15; world.surv.changed.emit(); ed["feast"] = world.clock; fame += 3
		world.ui.close_window(); world.ui.banner("Feiertag!", "Musik, Met und Braten – die Siedler jubeln", "_crown")))
	# Wappen
	body.add_child(ui._section("Wappen", "Erscheint auf deinen Fahnen und der Ringmauer"))
	var ah := HBoxContainer.new(); ah.add_theme_constant_override("separation", 14); body.add_child(ah)
	var prev := TextureRect.new(); prev.texture = arms_tex(); prev.custom_minimum_size = Vector2(64, 96); prev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; ah.add_child(prev)
	prev.custom_minimum_size = Vector2(96, 144); prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var av := VBoxContainer.new(); av.size_flags_horizontal = Control.SIZE_EXPAND_FILL; av.add_theme_constant_override("separation", 8); ah.add_child(av)
	var redo := func(): apply_arms(); world.ui.close_window(); court()
	var row := func(title: String, names: Array, key: String, cols: int) -> void:
		av.add_child(ui.lbl(tr(title).to_upper(), 13, UT.GOLD_DIM))
		var g := GridContainer.new(); g.columns = cols; g.add_theme_constant_override("h_separation", 6); g.add_theme_constant_override("v_separation", 6); av.add_child(g)
		for i in names.size():
			var b := Button.new(); b.text = names[i]; b.toggle_mode = true; b.theme_type_variation = "TabButton"; b.button_pressed = int(arms.get(key, 0)) == i
			b.custom_minimum_size = Vector2(128, 40); g.add_child(b)
			b.pressed.connect(func(): arms[key] = i; redo.call())
	row.call("Teilung", ARMS_PAT, "p", 4)
	for ck in [["Hauptfarbe", "c"], ["Zweitfarbe", "c2"]]:
		if ck[1] == "c2" and int(arms.get("p", 0)) == 0: continue
		av.add_child(ui.lbl(tr(ck[0]).to_upper(), 13, UT.GOLD_DIM))
		var cg := HBoxContainer.new(); cg.add_theme_constant_override("separation", 8); av.add_child(cg)
		for i in ARMS_COL.size():
			var b := Button.new(); b.custom_minimum_size = Vector2(40, 40)
			var sb := StyleBoxFlat.new(); sb.bg_color = ARMS_COL[i]; sb.set_corner_radius_all(20); sb.set_border_width_all(3)
			sb.border_color = UT.GOLD if int(arms.get(ck[1], 0 if ck[1] == "c" else 8)) == i else Color(1, 1, 1, 0.25)
			for stn in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(stn, sb)
			cg.add_child(b)
			var key: String = ck[1]
			b.pressed.connect(func(): arms[key] = i; redo.call())
	row.call("Zeichen", ARMS_NM, "s", 4)
	# Treue der eigenen Orte
	var mine: Array = places.filter(func(q): return q["own"])
	if not mine.is_empty():
		body.add_child(ui._section("Treue deiner Orte", "Unter 12 droht ein Aufstand – ein Vogt hält den Ort bei dir"))
		for pl in mine:
			var loy := int(pl.get("loy", 60))
			var vt := int(pl.get("vogt", 0)) == 1
			body.add_child(ui.card_row("_realm", "%s  ·  Treue %d → %d" % [pl["nm"], loy, int(_loy_target(pl))], "Vogt eingesetzt" if vt else "Kein Vogt", {} if vt else {"coin": 20}, "Vogt einsetzen" if not vt else "Vogt da", not vt and world.surv.count("coin") >= 20, func():
				world.surv.inv["coin"] -= 20; world.surv.changed.emit(); pl["vogt"] = 1; world.ui.close_window(); court()))

func _loy_target(pl: Dictionary) -> float:
	return -5.0 * int(ed.get("wpf", 0)) + 55.0 + (20.0 if int(pl.get("vogt", 0)) == 1 else 0.0) + rank * 3.0 - [0.0, 0.0, 10.0][int(ed.get("tax", 1))] + (5.0 if int(ed.get("tax", 1)) == 0 else 0.0)

## jede Minute: Treue bewegt sich zum Ziel; unter 30 Warnung, unter 12 Aufstand (Ort fällt ab)
func _loyalty_tick() -> void:
	for pl in places:
		if not pl["own"]: continue
		var loy := float(pl.get("loy", 60))
		loy = move_toward(loy, _loy_target(pl), 4.0)
		pl["loy"] = int(loy)
		if loy < 30.0 and loy >= 26.0: world.toast("%s murrt – die Treue sinkt (%d). Setz einen Vogt ein oder senk die Steuern." % [pl["nm"], int(loy)])
		if loy < 12.0:
			fame -= 15; world.aufstand.rebell(pl)   # HTML rebel(): feindlich, Rebellen stehen im Ort

## Dorfwachen: 2 Wachen mit Schwert (ab Stufe 1), stehen am Dorfplatz und kämpfen gegen Angreifer
func _village_guards(pl: Dictionary) -> void:
	if world.SIZE <= 320.0 or int(pl.get("stage", 0)) < 1: return
	var have: int = world.settlers.list.filter(func(q): return is_instance_valid(q) and q.has_meta("vguard") and q.villager == pl["nm"]).size()
	for i in range(have, 2 if not pl.has("mx") else 2 * int(pl["stage"])):
		var gp: Vector3 = pl["pos"] + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
		var g = world.settlers.spawn({"nm": "Wache " + ["Konrad", "Ulrich", "Dietmar", "Volker", "Hagen", "Ruprecht"].pick_random(), "male": true, "rec": false, "volk": volk_von(pl),
			"look": {"male": true, "role": "wache"}}, gp)
		g.villager = pl["nm"]; g.wander_home = pl["pos"]; g.set_meta("vguard", true); g.hp = 70.0
		g._show_tool("sword")

# ---------------- Sichtbare Schlachten ----------------
## Ist der Spieler in der Nähe (< 170 m), marschiert das Heer wirklich: Soldaten in Reichsfarbe gegen die Dorfwachen.
var battle := {}
func _battle_start(pl: Dictionary, k: int, given: Array = []) -> void:
	var units: Array = given.duplicate()
	if units.is_empty():
		var src: Vector3 = realms_cap_pos(k)
		var dir: Vector3 = (pl["pos"] - src); dir.y = 0; dir = dir.normalized() if dir.length() > 1.0 else Vector3.FORWARD
		var n := mini(3 + places.filter(func(q): return int(q.get("realm", -1)) == k).size(), 7)
		for i in n:
			var sp: Vector3 = pl["pos"] - dir * 48.0 + Vector3(-dir.z, 0, dir.x) * (i - n * 0.5) * 2.2
			sp.y = world.h(sp.x, sp.z)
			units.append(world.creatures.spawn("soldat", sp, {"volk": volk_reich(k), "herald": realms[k]["col"]}))
	for u in units: _mark_unit(u, pl)
	if pl["t"] == "v": _village_guards(pl)
	battle = {"pl": pl, "k": k, "units": units, "t": 150.0 if pl["t"] == "v" else 220.0}
	world.ui.banner(tr("Schlacht bei %s") % pl["nm"], (tr("%s greift an – die Dorfwachen verteidigen") if pl["t"] == "v" else tr("%s stürmt die Burg – die Besatzung verteidigt")) % tr(String(realms[k]["nm"])), "_swords", Color(0.85, 0.35, 0.25))

## Nächster Angreifer in der laufenden Schlacht um diesen Ort (auch Kämpfer deines Volks, die nearest_hostile auslässt)
func battle_foe(ort: String, p: Vector3, r: float) -> Variant:
	if battle.is_empty() or battle["pl"]["nm"] != ort: return null
	var best = null; var bd := r
	for u in battle["units"]:
		if is_instance_valid(u) and u.alive() and u.position.distance_to(p) < bd: bd = u.position.distance_to(p); best = u
	return best

## Burgschlacht: Mauerschützen schießen auf die Angreifer
func _fort_archers(pl: Dictionary, units: Array, dt: float) -> void:
	for a in pl.get("archers", []):
		if not is_instance_valid(a) or not a.alive(): continue
		var best = null; var bd := 38.0
		for u in units:
			var d: float = a.position.distance_to(u.position)
			if d < bd: bd = d; best = u
		if best == null: continue
		a.yaw = atan2(best.position.x - a.position.x, best.position.z - a.position.z); a.aim_t = 0.5
		var cd: float = float(a.get_meta("cd", 0.0)) - dt
		if cd <= 0.0:
			cd = randf_range(2.4, 3.4)
			var to: Vector3 = best.position + Vector3(0, 1.2, 0)
			_arrow_at(_bow_hand(a), to, false)
			var tgt = best
			if randf() < 0.45: get_tree().create_timer(bd / 32.0).timeout.connect(func(): if is_instance_valid(tgt) and tgt.alive(): tgt.take_damage(9.0, a))
		a.set_meta("cd", cd)

func realms_cap_pos(k: int) -> Vector3:
	var ci: int = int(realms[k].get("cap", -1))
	return places[ci]["pos"] if ci >= 0 else Vector3.ZERO

func _battle_tick(dt: float) -> void:
	if battle.is_empty(): return
	battle["t"] = float(battle["t"]) - dt
	var pl: Dictionary = battle["pl"]
	var alive_u: Array = (battle["units"] as Array).filter(func(u): return is_instance_valid(u) and u.alive())
	var guards: Array
	if pl["own"]:
		guards = defenders_of(pl)
	elif pl["t"] == "f":
		guards = pl.get("guards", []).filter(func(q): return is_instance_valid(q) and q.alive())
		_fort_archers(pl, alive_u, dt)
		var at_gate := 0
		for u in alive_u:
			if u.has_meta("btgoal") and u.position.distance_to(u.get_meta("btgoal")) < 4.5 and (u.get_meta("btgoal") as Vector3).distance_to(pl["pos"]) > 3.0:
				if gate_closed(pl): at_gate += 1   # Tor zu: erst einrennen
				else: u.set_meta("btgoal", pl["pos"])
		if at_gate > 0: gate_hit(pl, at_gate * dt * 1.2, false)
	else: guards = world.settlers.list.filter(func(q): return is_instance_valid(q) and q.alive() and q.has_meta("vguard") and q.villager == pl["nm"])
	if world.laufbahn.eigener_ort(pl) and not pl["own"]:   # du und dein Trupp verteidigen mit
		guards = guards + army_alive().filter(func(u): return u.position.distance_to(pl["pos"]) < 45.0)
		if not world.player_dead and world.player.global_position.distance_to(pl["pos"]) < 45.0: guards.append(world.player)
	var near_r: float = maxf(14.0, float(pl.get("rad", 0.0)) * 0.5) if pl["t"] == "v" else 36.0   # Burg: Mauerring
	var near: int = alive_u.filter(func(u): return u.position.distance_to(pl["pos"]) < near_r).size()
	var res := ""
	if alive_u.is_empty(): res = "hold"
	elif guards.is_empty() and near > 0: res = "win"
	elif float(battle["t"]) <= 0.0: res = "win" if alive_u.size() > guards.size() * 2 else "hold"
	if res == "": return
	var k: int = battle["k"]
	if res == "win":
		_set_realm(pl, k, true)
		world.toast("⚔ Kriegsbericht: %s hat %s erobert." % [tr(String(realms[k]["nm"])), pl["nm"]])
	else:
		world.toast("⚔ Kriegsbericht: %s wurde von %s angegriffen – die Verteidiger hielten stand." % [pl["nm"], tr(String(realms[k]["nm"]))])
	for u in alive_u:   # Überlebende ziehen ab
		u.raid = false; u.home = realms_cap_pos(k); u.remove_meta("btgoal")
		get_tree().create_timer(40.0).timeout.connect(func(): if is_instance_valid(u): world.creatures.remove(u))
	battle = {}
	if pl["t"] == "v": get_tree().create_timer(90.0).timeout.connect(func(): _village_guards(pl))
	elif res == "hold": get_tree().create_timer(90.0).timeout.connect(func(): if not pl["own"] and pl.get("guards", []).filter(func(q): return is_instance_valid(q) and q.alive()).size() < 3: _fort_garrison(pl))


# ---------------- Eigenes Heer (Web v1.76–1.94): Soldaten in eigenen Burgen anwerben, Formation, Befehle ----------------
var army: Array = []          # Soldaten (Kreaturen „verbuendeter“ mit Meta „army“)
var army_mode := 0            # 0 folgen, 1 hier halten, 2 heim
var army_hold := Vector3.ZERO
var _sold_t := 60.0
const ARMY_MODES := ["Folgen", "Hier halten", "Heimschicken", "Feldzug"]

# Trupps (v3.27): jede Truppenart ist ein eigener Trupp mit eigenem Befehl und eigener Formation
const SQ := ["verbuendeter", "speertraeger", "bogenschuetze"]
const SQ_NM := ["Fußvolk", "Speerträger", "Schützen"]
const SQ_IC := ["_swords", "spear", "bow"]
const SQ_COST := [{"coin": 30, "ibar": 1}, {"coin": 25, "ibar": 1}, {"coin": 30, "wood": 6, "fiber": 3}]
const SQ_ROLE := ["Allrounder mit Schwert und Schild", "Hält die Linie, stark gegen Reiter", "Bleibt hinten, schießt über die Linie"]
enum {O_FOLLOW, O_HOLD, O_ATK, O_STURM, O_BACK, O_FORM, O_CREW, O_CLIMB, O_SALLY}
const ORDER_NM := ["Folgen", "Halten", "Angreifen", "Sturm!", "Rückzug", "Formation", "Bemannen", "Klettern", "Ausfall!"]
const FORM_NM := ["Linie", "Keil", "Kreis", "Kolonne", "Schildkröte"]   # Web FRM: rei, kei, kre, kol, sch
var squads: Array = [{}, {}, {}]   # je Trupp: o (Befehl), hold, hyaw, form, tgt, t (Rückzug-Zeit)

func squad(u) -> Dictionary:
	var i := SQ.find(u.kind)
	return squads[maxi(i, 0)]
func squad_members(si: int) -> Array: return army_alive().filter(func(u): return SQ.find(u.kind) == maxi(si, 0) or (si == 0 and SQ.find(u.kind) < 0))
func squads_alive() -> Array: return range(SQ.size()).filter(func(i): return not squad_members(i).is_empty())
func _sq_center(si: int) -> Vector3:
	var m := squad_members(si); var c := Vector3.ZERO
	for u in m: c += u.position
	return c / maxf(1.0, m.size())

## Befehl an einen Trupp (aus dem Befehlsrad)
func order(si: int, o: int) -> void:
	var q: Dictionary = squads[si]
	if o == 5:   # Formation wechseln
		q["form"] = (int(q.get("form", 0)) + 1) % FORM_NM.size()
		world.toast(tr("%s: Formation %s") % [tr(SQ_NM[si]), tr(FORM_NM[q["form"]])]); return
	if o == O_ATK:
		var eng: Dictionary = aim_engine()
		if not eng.is_empty():   # Blick auf dein Belagerungsgerät: Trupp bemannt es (Leiter: hinaufklettern)
			o = O_CLIMB if int(eng["id"]) == 59 else O_CREW
			q["eng"] = eng
		else:
			var t = aim_target()
			if t == null: world.toast("Kein Feind im Blick – schau auf einen Gegner oder dein Belagerungsgerät."); return
			q["tgt"] = t
	if o == O_STURM and sally_ready():   # Siedlung wird belagert: Sturm wird zum Ausfall gegen die Geräte
		o = O_SALLY
	for u in squad_members(si): u.remove_meta("in")
	if o == O_HOLD: q["hold"] = _sq_center(si); q["hyaw"] = world.player.model_yaw
	if o == O_BACK: q["t"] = 8.0
	q["o"] = o
	if army_mode not in [0, 1]: army_mode = 0   # aus „Heim“: Trupp kommt wieder unter dein Kommando
	if o in [O_CREW, O_CLIMB]: world.toast(tr("%s: %s – %s") % [tr(SQ_NM[si]), tr(ORDER_NM[o]), tr(world.build.pname(int(q["eng"]["id"])))])
	else: world.toast(tr("%s: %s") % [tr(SQ_NM[si]), tr(ORDER_NM[o])])

## Eigenes Belagerungsgerät im Blick (Rammbock, Leiter, Katapult), bis 40 m
func aim_engine() -> Dictionary:
	var cam := get_viewport().get_camera_3d()
	if cam == null or world.build == null: return {}
	var o: Vector3 = cam.global_position; var f: Vector3 = -cam.global_transform.basis.z
	var best := {}; var bs := 0.95
	for p in world.build.placed:
		if int(p["id"]) not in [58, 59, 60, 62, 63, 64] or not is_instance_valid(p.get("node")): continue
		var pos: Vector3 = p["pos"]
		if pos.distance_to(world.player.global_position) > 40.0: continue
		var d: Vector3 = pos + Vector3(0, 1.2, 0) - o
		var sc: float = f.dot(d.normalized())
		if sc > bs: bs = sc; best = p
	return best

## Wie viele Soldaten eines Trupps gerade an diesem Gerät stehen (Rammbock/Katapult arbeiten ab 2)
func crew_at(p: Dictionary) -> int:
	var n := 0
	for si in squads.size():
		var q: Dictionary = squads[si]
		if int(q.get("o", 0)) != O_CREW or q.get("eng") != p or army_mode not in [0, 1]: continue
		for u in squad_members(si):
			if u.position.distance_to(_squad_slot(u)) < 2.2: n += 1
	return n

## Ausfall: feindliches Belagerungsgerät (Rammbock, Katapult, Blide, Kanone) bis 90 m um deine Siedlung
func sally_target(p: Vector3) -> Variant:
	var best = null; var bd := 1e9; var base: Vector3 = world.settlers.base()
	for c in world.creatures.list:
		if c.alive() and c.spec.get("ai", "") in ["siege", "ram"] and c.position.distance_to(base) < 90.0 and c.position.distance_to(p) < bd: bd = c.position.distance_to(p); best = c
	return best
func sally_ready() -> bool: return world.angriff != null and not world.angriff.wave.is_empty() and sally_target(world.player.global_position) != null

## Soldat ist über die Leiter in den Hof gestiegen: ist die Hälfte drin, stürmt der Trupp
func climbed(u) -> void:
	var si := maxi(SQ.find(u.kind), 0); var mem := squad_members(si)
	if mem.filter(func(m): return m.has_meta("in")).size() * 2 >= mem.size() and int(squads[si].get("o", 0)) == O_CLIMB:
		squads[si]["o"] = O_STURM; world.toast(tr("%s: %s") % [tr(SQ_NM[si]), tr(ORDER_NM[O_STURM])])

## Belagerungsturm an der Mauer: seine Mannschaft steigt hinüber
func tower_ready(p: Dictionary) -> void:
	for si in squads.size():
		var q: Dictionary = squads[si]
		if int(q.get("o", 0)) == O_CREW and q.get("eng") == p:
			q["o"] = O_CLIMB
			for u in squad_members(si): u.remove_meta("in")
			world.toast(tr("%s: %s") % [tr(SQ_NM[si]), tr(ORDER_NM[O_CLIMB])])

## Tor gebrochen: Mannschaft lässt den Bock stehen und stürmt
func crew_charge(p: Dictionary) -> void:
	for si in squads.size():
		var q: Dictionary = squads[si]
		if int(q.get("o", 0)) == O_CREW and q.get("eng") == p:
			q["o"] = O_STURM; world.toast(tr("%s: %s") % [tr(SQ_NM[si]), tr(ORDER_NM[O_STURM])])

## Mauerschütze einer feindlichen Burg in Reichweite (Ziel für deine Bogenschützen: Deckungsfeuer)
func wall_foe(p: Vector3, r: float) -> Variant:
	var best = null; var bd := r
	for i in places.size():
		var pl: Dictionary = places[i]
		if pl["own"] or pl.get("archers", []).is_empty() or (world.diplomacy and not world.diplomacy.hostile(i)): continue
		if (pl["pos"] as Vector3).distance_to(p) > r + 30.0: continue
		for a in pl["archers"]:
			if is_instance_valid(a) and a.alive() and a.position.distance_to(p) < bd: bd = a.position.distance_to(p); best = a
	return best

## Angriff/Sturm erledigt: Trupp hält dort, wo er steht
func squad_done(u) -> void:
	var si := maxi(SQ.find(u.kind), 0); var q: Dictionary = squads[si]
	if int(q.get("o", 0)) not in [O_ATK, O_STURM]: return
	q["o"] = O_HOLD; q["hold"] = _sq_center(si); q["hyaw"] = world.player.model_yaw; q["tgt"] = null

## Feind, auf den du schaust (für „Angreifen“): nah an der Blickrichtung der Kamera, bis 45 m
func aim_target() -> Variant:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return null
	var o: Vector3 = cam.global_position; var f: Vector3 = -cam.global_transform.basis.z
	var best = null; var bs := 0.0
	for c in world.creatures.list:
		if not c.alive() or c.spec.get("ai", "") not in ["hostile", "siege", "ram"]: continue
		if c.fortress >= 0 and world.diplomacy and not world.diplomacy.hostile(c.fortress): continue
		var d: Vector3 = c.position + Vector3(0, 1.0, 0) - o
		if d.length() > 45.0 or c.position.distance_to(world.player.global_position) > 45.0: continue
		var sc: float = f.dot(d.normalized()) - d.length() * 0.002
		if sc > bs and f.dot(d.normalized()) > 0.9: bs = sc; best = c
	return best

func _squad_tick(dt: float) -> void:
	for q in squads:
		if int(q.get("o", 0)) in [O_CREW, O_CLIMB] and not is_instance_valid((q.get("eng", {}) as Dictionary).get("node")): q["o"] = O_FOLLOW   # Gerät abgerissen
		if int(q.get("o", 0)) == O_BACK:
			q["t"] = float(q.get("t", 0.0)) - dt
			if q["t"] <= 0.0: q["o"] = O_FOLLOW

func own_forts() -> Array: return places.filter(func(q): return q["t"] == "f" and q["own"])
func army_cap() -> int: return mini(16, maxi(4 + 3 * own_forts().size(), world.laufbahn.trupp() if world.laufbahn else 0))
func army_alive() -> Array:
	army = army.filter(func(u): return is_instance_valid(u) and u.alive())
	return army

func recruit_soldier(si := 0) -> void:
	var fs := own_forts()
	if fs.is_empty(): return world.toast("Soldaten wirbst du in einer eigenen Burg an – erobere zuerst eine.")
	if army_alive().size() >= army_cap(): return world.toast(tr("Mehr Soldaten kannst du nicht versorgen (%d). Jede eroberte Burg gibt +3 Plätze.") % army_cap())
	if not world.surv.has_cost(SQ_COST[si]): return world.toast(tr("%s kostet %s.") % [tr(SQ_NM[si]), _cost_txt(SQ_COST[si])])
	world.surv.pay(SQ_COST[si]); world.surv.changed.emit()
	var pp: Vector3 = world.player.global_position
	var f: Dictionary = fs[0]
	for q in fs: if (q["pos"] as Vector3).distance_to(pp) < (f["pos"] as Vector3).distance_to(pp): f = q
	var out: Vector3 = (f.get("gate", f["pos"]) - f["pos"]); out.y = 0
	_spawn_soldier(f.get("gate", f["pos"]) + out.normalized() * 5.0 + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), SQ[si])   # vor dem Tor antreten
	world.toast(tr("Ein Soldat tritt in deinen Dienst (%d/%d). Sold: 1 Münze pro Minute.") % [army.size(), army_cap()])

func _cost_txt(c: Dictionary) -> String:
	return ", ".join(c.keys().map(func(k): return "%d %s" % [c[k], tr(world.surv.NM.get(k, k))]))

func _spawn_soldier(p: Vector3, kind := "verbuendeter"):
	p.y = world.h(p.x, p.z)
	var u = world.creatures.spawn(kind, p, {"herald": my_col(), "volk": world.laufbahn.v if world.laufbahn else ""})
	u.set_meta("army", true)
	army.append(u)
	return u

func set_army_mode(m: int) -> void:
	army_mode = m
	if m == 1: army_hold = world.player.global_position
	for i in squads.size():   # Folgen/Halten fürs ganze Heer gilt für alle Trupps
		if m in [0, 1]: squads[i]["o"] = m; squads[i]["hold"] = world.player.global_position; squads[i]["hyaw"] = world.player.model_yaw
	world.toast(tr("Heer: %s") % tr(ARMY_MODES[m]))

## Gegner fürs Heer: feindliche Kreaturen, aber keine Wachen neutraler/befreundeter Burgen und keine fremden Reichsheere
func army_foe(p: Vector3, r: float) -> Variant:
	var best = null; var bd := r
	for c in world.creatures.list:
		if not c.alive() or c.spec.get("ai", "") not in ["hostile", "siege", "ram"]: continue
		if c.fortress >= 0 and world.diplomacy and not world.diplomacy.hostile(c.fortress): continue
		if c.has_meta("bt") and not c.aggro and not c.has_meta("btown"): continue
		if world.laufbahn and world.laufbahn.eigen(c): continue   # Volk-Modus: Kameraden
		var d: float = c.position.distance_to(p)
		if d < bd: bd = d; best = c
	return best

## Gefolge (Web folCap): folgende Soldaten + folgende Wachen teilen sich eine Grenze
func _fol_guards() -> Array:
	return world.settlers.list.filter(func(q): return is_instance_valid(q) and q.recruited and q.job == 5 and q.hurt <= 0.0 and (q.gmode == 1 or (q.gmode == 0 and world.diplomacy and world.diplomacy.follow)))

func follow_n() -> int:
	return (army_alive().size() if army_mode == 0 else 0) + _fol_guards().size()

## Platz einer folgenden Wache: Reihen zu 4 hinter den Soldaten (Web frmPos nach folL)
func follower_slot(s) -> Vector3:
	var k := maxi(_fol_guards().find(s), 0)
	var r0 := ceili((army_alive().size() if army_mode == 0 else 0) / 4.0)
	var yaw: float = world.player.model_yaw
	var back := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1); var side := Basis(Vector3.UP, yaw) * Vector3(1, 0, 0)
	return world.player.global_position + back * (2.4 + (r0 + k / 4) * 1.9) + side * ((k % 4 - 1.5) * 1.7)

## Platz in der Formation: Reihen zu 4 hinter dem Spieler (dreht mit der Blickrichtung)
func army_slot(u) -> Vector3:
	var i: int = army.find(u)
	var yaw: float = world.player.model_yaw if army_mode == 0 else 0.0
	var back := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1); var side := Basis(Vector3.UP, yaw) * Vector3(1, 0, 0)
	var c: Vector3 = world.player.global_position if army_mode == 0 else army_hold
	if army_mode == 2: c = world.settlers.base(); back = Vector3(0, 0, 1); side = Vector3(1, 0, 0)
	if army_mode == 3 and not pcamp.is_empty():   # Feldzug: Formation um den Marschpunkt, Blick zum Ziel
		c = pcamp["p"]
		var to: Vector3 = places[int(pcamp["ti"])]["pos"] - c; to.y = 0
		if to.length() > 0.5:
			var fw := to.normalized(); back = -fw; side = Vector3(-fw.z, 0, fw.x)
	if army_mode in [0, 1]: return _squad_slot(u)
	var row := i / 4; var col := i % 4
	return c + back * (2.4 + row * 1.9) + side * ((col - 1.5) * 1.7)

## Platz im eigenen Trupp: Linie, Keil oder Kreis; Trupps stehen hintereinander (Schützen hinten)
func _squad_slot(u) -> Vector3:
	var si := maxi(SQ.find(u.kind), 0); var q: Dictionary = squads[si]
	var mem := squad_members(si); var i := maxi(mem.find(u), 0); var n := mem.size()
	if int(q.get("o", 0)) in [O_CREW, O_CLIMB] and is_instance_valid((q.get("eng", {}) as Dictionary).get("node")):
		var e: Dictionary = q["eng"]; var en: Node3D = e["node"]; var ep: Vector3 = e["pos"]
		if int(e["id"]) == 59 or int(q.get("o", 0)) == O_CLIMB: return ep   # alle zum Leiterfuß bzw. in den Turm (klettern nacheinander)
		var fw: Vector3 = en.global_transform.basis.z; fw.y = 0; fw = fw.normalized(); var sd := Vector3(fw.z, 0, -fw.x)
		if int(e["id"]) == 58: return ep + sd * (1.45 if i % 2 else -1.45) + fw * (1.3 - (i / 2) * 1.3)   # zu beiden Seiten unter dem Dach
		return ep + fw * 2.6 + sd * ((i % 4) - 1.5) * 1.2 + fw * (i / 4) * 1.3   # Katapult: dahinter
	var holdq: bool = int(q.get("o", 0)) in [O_HOLD, O_ATK, O_STURM]
	var yaw: float = float(q.get("hyaw", 0.0)) if holdq else world.player.model_yaw
	var back := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1); var side := Basis(Vector3.UP, yaw) * Vector3(1, 0, 0)
	var c: Vector3 = q.get("hold", world.player.global_position) if holdq else world.player.global_position
	var rank := squads_alive().find(si)   # Reihenfolge der Trupps hinter dir
	var f := int(q.get("form", 0))
	if f == 2:   # Kreis um dich bzw. den Haltepunkt (Schützen innen)
		var rad: float = maxf(2.6, n * 1.7 / TAU) + (0.0 if si == 2 else 1.5) + (0.0 if holdq else 1.0)
		var a := float(i) / maxf(1.0, n) * TAU + rank * 0.4
		return c + side * cos(a) * rad + back * sin(a) * rad
	var off: float = (0.0 if holdq else 2.4) + rank * 4.0
	if f == 3:   # Kolonne: zwei Reihen hinter dir – zum Marschieren
		return c + back * (off - 0.4 + (i / 2) * 1.5) + side * (0.9 if i % 2 else -0.9)
	if f == 4:   # Schildkröte: enger Block vor dir, −60 % Schaden, kämpft nur in der Nähe
		return c - back * (1.6 + (i / 3) * 0.95 + rank * 2.0) + side * ((i % 3 - 1) * 0.95)
	if f == 1:   # Keil: Spitze vorn
		var r := int(floor((sqrt(8.0 * i + 1.0) - 1.0) / 2.0)); var j := i - r * (r + 1) / 2
		return c + back * (off + r * 1.6) + side * ((j - r * 0.5) * 1.6)
	var w := mini(n, 6); var row := i / w; var col := i % w   # Linie: bis zu 6 nebeneinander
	return c + back * (off + row * 1.8) + side * ((col - (w - 1) * 0.5) * 1.7)

func _army_tick(dt: float) -> void:
	_squad_tick(dt)
	_sold_t -= dt
	if _sold_t > 0.0: return
	_sold_t = 60.0
	var n := army_alive().size() + garr_alive().size()   # Besatzungen kosten Sold wie das Heer (Web)
	if n == 0: return
	if world.surv.count("coin") >= n: world.surv.inv["coin"] -= n; world.surv.changed.emit()
	else:
		if army.is_empty() and not garr_units.is_empty(): _garr_lose(garr_units.back())
		else: var u = army.pop_back(); world.creatures.remove(u)
		world.toast("Kein Sold mehr – ein Soldat ist desertiert.")

func army_ui(box: VBoxContainer, refresh: Callable) -> void:
	var ui = world.ui; var UT = ui.UT
	box.add_child(ui._section("Heer", tr("%d / %d Soldaten · Sold 1 Münze pro Minute") % [army_alive().size(), army_cap()]))
	var tbx := HFlowContainer.new(); tbx.add_theme_constant_override("h_separation", 8); box.add_child(tbx)
	for k in ["d", "h"]:   # Web Truppenausbildung: Schaden / Leben, je Stufe +25 %, max 5
		var l := int(troop.get(k, 0)); var c := {"coin": int(round(50.0 * pow(l + 1, 1.5))), "ibar": 3 * (l + 1)}
		var nm: String = "Schaden" if k == "d" else "Leben"
		var b: Button = UT.icon_button(("%s 5/5 (max)" % nm) if l >= 5 else ("Ausbildung %s %d/5 → %d: %s" % [nm, l, l + 1, _cost_txt(c)]), "_swords" if k == "d" else "_hp")
		b.disabled = l >= 5 or not world.surv.has_cost(c)
		var kk: String = k
		b.pressed.connect(func():
			world.surv.pay(c); world.surv.changed.emit(); troop[kk] = l + 1
			world.toast("⚔ %s deiner Truppen: Stufe %d (+%d %%)" % [nm, l + 1, (l + 1) * 25]); refresh.call())
		tbx.add_child(b)
	# Anwerben je Truppenart: jede Art bildet ihren eigenen Trupp (Befehlsrad: F halten · Controller L1 halten · Touch Trupp antippen)
	var tf := HFlowContainer.new(); tf.add_theme_constant_override("h_separation", 8); tf.add_theme_constant_override("v_separation", 8); box.add_child(tf)
	for si in SQ.size():
		var card := VBoxContainer.new(); card.custom_minimum_size = Vector2(230, 0); tf.add_child(card)
		var hl: Label = ui.lbl(tr(SQ_NM[si]) + "  ·  " + tr("im Heer: %d") % squad_members(si).size(), 16, UT.TEXT); card.add_child(hl)
		card.add_child(ui.lbl(SQ_ROLE[si], 13, UT.TEXT_DIM))
		var rb: Button = UT.icon_button(tr("Anwerben (%s)") % _cost_txt(SQ_COST[si]), SQ_IC[si], si == 0)
		rb.disabled = own_forts().is_empty() or army.size() >= army_cap() or not world.surv.has_cost(SQ_COST[si])
		rb.pressed.connect(func(): recruit_soldier(si); refresh.call()); card.add_child(rb)
	box.add_child(ui.lbl("Befehle im Kampf: F halten (PC) · L1 halten (Controller) · Trupp-Abzeichen antippen (Touch). Q wechselt den Trupp.", 13, UT.TEXT_DIM))
	garr_ui(box, refresh)
	var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 8); h.add_theme_constant_override("v_separation", 8); box.add_child(h)
	for m in 3:
		var b := Button.new(); b.text = tr(ARMY_MODES[m]); b.toggle_mode = true; b.button_pressed = army_mode == m; b.theme_type_variation = "TabButton"
		b.custom_minimum_size = Vector2(150, 46); b.disabled = army.is_empty()
		b.pressed.connect(func(): set_army_mode(m); refresh.call()); h.add_child(b)
	if own_forts().is_empty(): box.add_child(ui.lbl("Erobere eine Burg – dort kannst du Soldaten anwerben.", 14, UT.TEXT_DIM))
	# Feldzug: Ziel wählen, Heer marschiert allein
	if not pcamp.is_empty():
		var tp: Dictionary = places[int(pcamp["ti"])]
		box.add_child(ui.lbl(tr("Feldzug gegen %s läuft – noch %d m") % [tp["nm"], int((pcamp["p"] as Vector3).distance_to(tp["pos"]))], 15, UT.GOLD))
		var sb := Button.new(); sb.text = tr("Feldzug abbrechen (Heer kehrt heim)"); sb.custom_minimum_size = Vector2(0, 44)
		sb.pressed.connect(func(): stop_campaign(); refresh.call()); box.add_child(sb)
	elif not army.is_empty():
		box.add_child(ui.lbl("Feldzug: Ziel wählen – dein Heer marschiert allein, rammt das Tor und stürmt.", 14, UT.TEXT_DIM))
		var n := army.size()
		for tp in campaign_targets():
			var gd: int = (tp.get("guards", []) as Array).filter(func(q): return is_instance_valid(q) and q.alive()).size()
			var ratio: float = float(n) / maxf(1.0, gd * 1.0 + 2.0)
			var chance: String = tr("gut") if ratio >= 1.5 else (tr("offen") if ratio >= 0.9 else tr("schlecht"))
			var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); box.add_child(row)
			var l: Label = ui.lbl(tr("%s · %d m · Besatzung %d · Chance %s") % [tp["nm"], int((tp["pos"] as Vector3).distance_to(world.player.global_position)), gd, chance], 15)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; row.add_child(l)
			var gb := Button.new(); gb.text = tr("Angreifen"); gb.custom_minimum_size = Vector2(140, 42)
			gb.pressed.connect(func(): start_campaign(tp); refresh.call()); row.add_child(gb)


# ---------------- Eigener Feldzug (Web v1.33): Heer marschiert allein zu einer Burg, rammt das Tor, stürmt ----------------
var pcamp := {}               # {"ti": Ort, "p": Marschpunkt}
const PCAMP_SPD := 2.2

func campaign_targets() -> Array:
	var pp: Vector3 = world.player.global_position
	var out: Array = places.filter(func(q): return q["t"] == "f" and not q["own"])
	out.sort_custom(func(a, b): return (a["pos"] as Vector3).distance_to(pp) < (b["pos"] as Vector3).distance_to(pp))
	return out.slice(0, 6)

func start_campaign(pl: Dictionary) -> void:
	var n := army_alive().size()
	if n == 0: return world.toast("Dein Heer ist leer – wirb zuerst Soldaten an.")
	var fi := places.find(pl)
	if world.diplomacy and not world.diplomacy.hostile(fi): world.diplomacy.declare_war(fi)
	var m := Vector3.ZERO
	for u in army: m += u.position
	pcamp = {"ti": fi, "p": m / n}
	army_mode = 3
	world.ui.banner(tr("Feldzug gegen %s") % pl["nm"], tr("%d Soldaten marschieren los. Du kannst mitgehen oder sie allein lassen.") % n, "_swords", my_col())

func stop_campaign() -> void:
	pcamp = {}
	set_army_mode(2)

func _pcamp_tick(dt: float) -> void:
	if pcamp.is_empty(): return
	var pl: Dictionary = places[int(pcamp["ti"])]
	var al := army_alive()
	if al.is_empty():
		world.ui.banner(tr("Feldzug gescheitert"), tr("Dein Heer vor %s wurde aufgerieben.") % pl["nm"], "_swords", Color(0.8, 0.3, 0.25))
		pcamp = {}; army_mode = 0; return
	if pl["own"]:   # erobert: Heer bleibt als Besatzung
		pcamp = {}; army_mode = 1; army_hold = pl["pos"]
		world.ui.banner(tr("%s erobert!") % pl["nm"], tr("Dein Heer hält jetzt die Burg."), "_swords", my_col())
		return
	var goal: Vector3 = pl["pos"]
	var gate_shut := pl.has("gate") and gate_closed(pl)
	if pl.has("gate"):
		var out: Vector3 = (pl["gate"] - pl["pos"]); out.y = 0
		if gate_shut: goal = pl["gate"] + out.normalized() * 4.0
	var p: Vector3 = pcamp["p"]
	var d: Vector3 = goal - p; d.y = 0
	var spd: float = PCAMP_SPD * (3.0 if world.h(p.x, p.z) < world.WATER_H else 1.0)   # über Wasser hinweg (Soldaten rücken am Ufer nach)
	if world.roads: world.roads.voran(pcamp, goal, spd * dt)
	# Burghof erreicht: wer nach 90 s noch übrig ist und deutlich unterlegen, ergibt sich (Wachen hängen sonst im Bergfried fest)
	if not gate_shut and d.length() < 3.0:
		pcamp["st"] = float(pcamp.get("st", 0.0)) + dt
		var left: Array = (pl.get("guards", []) as Array).filter(func(q): return is_instance_valid(q) and q.alive())
		if float(pcamp["st"]) > 90.0 and left.size() <= 2 and al.size() >= left.size() * 2:
			for g in left: world.creatures.remove(g)
			pl["guards"] = []
			world.toast(tr("Die letzten Verteidiger von %s ergeben sich.") % pl["nm"])
			_conquer(pl)
	if gate_shut and d.length() < 3.0:   # Tor einrennen
		var at := al.filter(func(u): return u.position.distance_to(goal) < 6.0).size()
		if at > 0: gate_hit(pl, at * dt * 1.2, false)

## Gegner-Anker fürs Heer im Feldzug: vor dem Ziel die Burgbesatzung
func campaign_anchor() -> Vector3:
	if pcamp.is_empty(): return world.player.global_position
	var pl: Dictionary = places[int(pcamp["ti"])]
	if (pcamp["p"] as Vector3).distance_to(pl["pos"]) < 45.0 and not gate_closed(pl): return pl["pos"]
	return pcamp["p"]


# ---------------- Besatzung eigener Orte (Web hireG / hireA / hireK / wlSet) ----------------
## Wachen, Bogenschützen und Ritter bleiben in ihrem Ort und verteidigen ihn. Bogenschützen können auf Mauern und Türme.
## Grenzen wie im Web: Wachen/Schützen je Stufe×2, Ritter ab Stufe 3 (höchstens 2). Sold 1 Münze pro Kopf und Minute.
const GARR_COST := {"gd": {}, "ar": {"coin": 30, "wood": 6, "fiber": 3}, "kn": {"coin": 60, "ibar": 4, "gbar": 1}}
const GARR_NM := {"gd": "Wache", "ar": "Bogenschütze", "kn": "Ritter"}
var garr_units := []   # [Einheit, Ortsindex, Art]

func garr(pl: Dictionary) -> Dictionary:
	if not pl.has("garr"): pl["garr"] = {"gd": 0, "ar": 0, "kn": 0, "wl": false}
	return pl["garr"]

func garr_lv(pl: Dictionary) -> int: return 3 if pl["t"] == "f" else clampi(int(pl.get("stage", 1)), 1, 3)

func garr_cap(pl: Dictionary, k: String) -> int:
	if k == "kn": return 2 if garr_lv(pl) >= 3 else 0
	return garr_lv(pl) * 2

func garr_alive() -> Array: return garr_units.filter(func(e): return is_instance_valid(e[0]) and e[0].alive())

func hire_garr(pl: Dictionary, k: String) -> void:
	var g := garr(pl)
	if k == "kn" and garr_lv(pl) < 3: world.toast("Ritter gibt es erst ab Stufe 3 des Orts."); return
	if int(g[k]) >= garr_cap(pl, k): world.toast("Mehr %s erst, wenn %s größer ist." % [GARR_NM[k] + ("" if k == "kn" else "n"), pl["nm"]]); return
	var c: Dictionary = GARR_COST[k]
	var res = null
	if k == "gd":   # Web hireG: ein Bewohner des Orts wird zur Wache ausgebildet
		var rr := residents(pl)
		rr.sort_custom(func(a, b): return a.get_meta("fk", "") == "" and b.get_meta("fk", "") != "")   # Web: zuerst Freie
		if not rr.is_empty(): res = rr[0]
		if res == null: world.toast("In %s gibt es keinen Bewohner, den du ausbilden kannst. Siedle erst neue Bewohner an." % pl["nm"]); return
	if not world.surv.has_cost(c): world.toast("Ein %s kostet %s." % [GARR_NM[k], _cost_txt(c)]); return
	world.surv.pay(c); world.surv.changed.emit()
	g[k] = int(g[k]) + 1
	_garr_spawn(places.find(pl), k)
	if res:
		garr_units.back()[0].spec = garr_units.back()[0].spec.duplicate(); garr_units.back()[0].spec["nm"] = res.nm
		pl["npcs"].erase(res); world.settlers.list.erase(res); res.queue_free()
		world.toast("%s wurde in %s zur Wache ausgebildet." % [res.nm, pl["nm"]]); return
	world.toast(["Eine Wache schützt jetzt %s.", "Ein Bogenschütze verstärkt %s. Er hält Abstand und schießt auf Angreifer.", "Ein Ritter schützt jetzt %s."][["gd", "ar", "kn"].find(k)] % pl["nm"])

func _garr_spawn(i: int, k: String) -> void:
	var pl: Dictionary = places[i]; var g := garr(pl)
	var kind: String = {"gd": "verbuendeter", "ar": "bogenschuetze", "kn": "verbuendeter"}[k]
	var a := randf() * TAU; var r := randf_range(4.0, 9.0)
	var q: Vector3 = pl["pos"] + Vector3(cos(a) * r, 0, sin(a) * r); q.y = world.h(q.x, q.z)
	var u = world.creatures.spawn(kind, q, {"herald": my_col(), "volk": world.laufbahn.v if world.laufbahn else ""})
	u.set_meta("home", pl["pos"]); u.set_meta("garr", k)
	if k == "kn":   # Ritter: doppelt so zäh, etwas größer
		u.spec = u.spec.duplicate(); u.spec["hp"] = float(u.spec.get("hp", 70)) * 2.0; u.hp = float(u.spec["hp"]); u.scale = Vector3.ONE * 1.08
	if k == "ar" and bool(g.get("wl", false)): _garr_perch(u, pl)
	garr_units.append([u, i, k])

## Bogenschütze auf Mauer/Turm: Plätze der Burgmauer (apts) – sonst bleibt er am Boden
func _garr_perch(u, pl: Dictionary) -> void:
	var taken := garr_units.filter(func(e): return e[0] != u and is_instance_valid(e[0]) and e[0].perch > -1e8).map(func(e): return e[0].position)
	for ap in pl.get("apts", []):
		var top: Vector3 = ap[0]; var outw: Vector3 = ap[1]
		if taken.any(func(t): return Vector2(t.x - top.x, t.z - top.z).length() < 1.0): continue
		u.position = top - outw * 0.3; u.perch = top.y; u.yaw = atan2(outw.x, outw.z)
		u.spec = u.spec.duplicate(); u.spec["ai"] = "none"; u.spec["flee_r"] = 0.0
		return

func wl_set(pl: Dictionary, on: bool) -> void:
	garr(pl)["wl"] = on
	var i := places.find(pl); var n := 0
	for e in garr_alive():
		if e[1] != i or e[2] != "ar": continue
		world.creatures.remove(e[0]); n += 1
	garr_units = garr_units.filter(func(e): return is_instance_valid(e[0]) and e[0].alive())
	for k in n: _garr_spawn(i, "ar")
	if on and pl.get("apts", []).is_empty(): world.toast("%s hat keine Mauer mit Wehrgang – die Bogenschützen bleiben unten." % pl["nm"])
	else: world.toast("%d Bogenschützen besetzen Mauern und Türme von %s." % [n, pl["nm"]] if on else "Die Bogenschützen steigen von den Mauern.")

func _garr_lose(e: Array) -> void:
	var pl: Dictionary = places[e[1]]; var g := garr(pl)
	g[e[2]] = maxi(0, int(g[e[2]]) - 1)
	if is_instance_valid(e[0]): world.creatures.remove(e[0])
	garr_units.erase(e)

## Jede Sekunde: Gefallene abziehen, Schützen auf der Mauer schießen auf Angreifer (bis 34 m)
var _garr_t := 0.0
func _garr_tick(dt: float) -> void:
	_garr_t -= dt
	for e in garr_units.duplicate():
		if not is_instance_valid(e[0]) or not e[0].alive():
			var g := garr(places[e[1]]); g[e[2]] = maxi(0, int(g[e[2]]) - 1); garr_units.erase(e); continue
		if not places[e[1]]["own"]: _garr_lose(e); continue   # Ort verloren: Besatzung weg
		var a = e[0]
		if a.perch < -1e8 or e[2] != "ar": continue
		var tg = army_foe(a.position, 34.0)
		if tg == null: continue
		a.yaw = atan2(tg.position.x - a.position.x, tg.position.z - a.position.z); a.aim_t = 0.5
		var cd: float = float(a.get_meta("cd", 0.0)) - dt
		if cd <= 0.0: cd = randf_range(2.0, 3.0); world.defense._arrow(_bow_hand(a), tg, 7.0)
		a.set_meta("cd", cd)

func _garr_restore() -> void:   # nach dem Laden: Besatzungen neu aufstellen
	for e in garr_units: if is_instance_valid(e[0]): world.creatures.remove(e[0])
	garr_units.clear()
	for i in places.size():
		if not places[i]["own"] or not places[i].has("garr"): continue
		var g: Dictionary = places[i]["garr"]
		for k in ["gd", "ar", "kn"]:
			for n in int(g.get(k, 0)): _garr_spawn(i, k)

func garr_ui(box: VBoxContainer, refresh: Callable) -> void:
	var ui = world.ui; var UT = ui.UT
	var mine: Array = places.filter(func(q): return q["own"])
	box.add_child(ui._section("Besatzung deiner Orte", "Bleiben im Ort und verteidigen ihn · Sold 1 Münze pro Kopf und Minute"))
	if mine.is_empty(): box.add_child(ui.lbl("Erobere eine Burg oder ein Dorf – dort kannst du Wachen, Bogenschützen und Ritter stationieren.", 14, UT.TEXT_DIM)); return
	for pl in mine:
		var g := garr(pl)
		box.add_child(ui.lbl("%s  ·  Stufe %d  ·  Wachen %d/%d · Schützen %d/%d · Ritter %d/%d" % [pl["nm"], garr_lv(pl), g["gd"], garr_cap(pl, "gd"), g["ar"], garr_cap(pl, "ar"), g["kn"], garr_cap(pl, "kn")], 15, UT.TEXT))
		var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 8); h.add_theme_constant_override("v_separation", 6); box.add_child(h)
		for k in ["gd", "ar", "kn"]:
			var b: Button = UT.icon_button(tr("%s (%s)") % ["Bewohner zur Wache ausbilden" if k == "gd" else GARR_NM[k], _cost_txt(GARR_COST[k]) if not GARR_COST[k].is_empty() else "kostenlos"], ["_swords", "bow", "_crown"][["gd", "ar", "kn"].find(k)], false)
			b.disabled = int(g[k]) >= garr_cap(pl, k) or not world.surv.has_cost(GARR_COST[k])
			b.pressed.connect(func(): hire_garr(pl, k); refresh.call()); h.add_child(b)
		var wh: Dictionary = pl.get("wh", {})
		var rr := residents(pl)
		var foc := FOC.keys().map(func(k): return "%s %d" % [tr(FOC[k][0]), rr.filter(func(q): return q.get_meta("fk", "") == k).size()])
		box.add_child(ui.lbl("Bewohner %d/%d (%s, frei %d) · Lager: %s" % [rr.size(), fac_cap(pl), ", ".join(foc), rr.filter(func(q): return q.get_meta("fk", "") == "").size(), _cost_txt(wh) if not wh.is_empty() else "leer"], 13, UT.TEXT_DIM))
		var sb: Button = UT.icon_button(tr("Waren zur Hauptsiedlung"), "_settle"); sb.disabled = wh.is_empty()
		sb.pressed.connect(func(): send_goods(pl); refresh.call()); h.add_child(sb)
		var wb := Button.new(); wb.toggle_mode = true; wb.button_pressed = bool(g["wl"]); wb.theme_type_variation = "TabButton"
		wb.text = tr("Schützen auf Mauern & Türme"); wb.custom_minimum_size = Vector2(0, 46); wb.disabled = int(g["ar"]) == 0
		wb.pressed.connect(func(): wl_set(pl, not bool(g["wl"])); refresh.call()); h.add_child(wb)

# ---------------- Bewohner eigener Orte (Web FOC/facSync/resPick/vWork/sendCar) ----------------
## Jeder Bewohner hat eine Aufgabe (Meta "fk"), liefert ins Lager seines Orts; von dort holst du die Waren in die Hauptsiedlung.
const FOC := {"food": ["Nahrung", 1.0], "wood": ["Holz", 1.0], "stone": ["Stein", 0.7], "coin": ["Münzen", 0.5]}
var _res_t := 14.0

func residents(pl: Dictionary) -> Array:
	return pl.get("npcs", []).filter(func(q): return is_instance_valid(q) and not q.recruited and not q.trader and not q.has_meta("vguard") and not q.has_meta("steht") and not String(q.nm).begins_with("Vorsteher") and q.villager == pl["nm"])

func _spawn_res(pl: Dictionary, d := {}):
	var male: bool = d.get("male", randf() < 0.5)
	var c: Vector3 = pl["pos"]; var a := randf() * TAU; var r := randf_range(3.0, 7.0)
	var s = world.settlers.spawn({"nm": d.get("nm", (world.settlers.NAMES_M if male else world.settlers.NAMES_F).pick_random()), "male": male, "rec": false}, c + Vector3(cos(a) * r, 0, sin(a) * r))
	s.villager = pl["nm"]; s.wander_home = c; s.set_meta("fk", d.get("fk", "food"))
	if not pl.has("npcs"): pl["npcs"] = []
	pl["npcs"].append(s)
	return s

## Web facCap: Burg 4, Dorf 3, +2 je Stufe, ab Stufe 3 +2 je Zeitalter (max 2)
func fac_cap(pl: Dictionary) -> int:
	var lv := garr_lv(pl)
	return (4 if pl["t"] == "f" else 3) + lv * 2 + (2 * mini(2, world.research.era_unlocked()) if lv >= 3 and world.research else 0)

## Web facMul: Verwaltung ×2, Burg ×1,5, Grundfaktor 1,5, +50 % je Stufe
func _fac_mul(pl: Dictionary) -> float:
	return (2.0 if world.research and world.research.has("gov") else 1.0) * (1.5 if pl["t"] == "f" else 1.0) * 1.5 * (1.0 + 0.5 * (garr_lv(pl) - 1))

func _res_tick() -> void:
	for pl in places:
		if not pl["own"] or pl.has("work"): continue
		var rr := residents(pl); var wh: Dictionary = pl.get("wh", {}); var acc: Dictionary = pl.get("acc", {})
		for q in rr: if not q.has_meta("fk"): q.set_meta("fk", "food")   # Web: wer noch keine Aufgabe hat, holt Nahrung
		for k in FOC:
			var n := rr.filter(func(q): return q.get_meta("fk", "") == k).size()
			if n == 0: continue
			acc[k] = float(acc.get(k, 0.0)) + n * float(FOC[k][1]) * _fac_mul(pl) * 14.0 / 60.0
			var got := int(acc[k])
			if got <= 0: continue
			acc[k] = float(acc[k]) - got
			if k == "food":   # Web: Nahrung kommt als Brot, Beeren, Braten, Bratfisch (im Winter kein Beerenobst)
				for i in got:
					var r := randf(); var it := ("bread" if r < 0.6 else ("cmeat" if r < 0.85 else "cfish")) if world.seasons and world.seasons.snow > 0.5 else ("bread" if r < 0.35 else ("berry" if r < 0.75 else ("cmeat" if r < 0.9 else "cfish")))
					wh[it] = int(wh.get(it, 0)) + 1
			else: wh[k] = int(wh.get(k, 0)) + got
		pl["wh"] = wh; pl["acc"] = acc
		# Web: Ort wächst mit 5 % Chance, wenn Platz ist und 8 Nahrung da sind (erst aus dem Ortslager, sonst von dir)
		if rr.size() < fac_cap(pl) and randf() < 0.05 and _take_food(wh, 8):
			_spawn_res(pl)
			if world.player.global_position.distance_to(pl["pos"]) < 160.0: world.toast("🏘 %s ist gewachsen: ein neuer Bewohner ist eingezogen (−8 Nahrung)." % pl["nm"])

func _take_food(wh: Dictionary, n: int) -> bool:
	var fs := ["bread", "berry", "cmeat", "cfish"]
	if fs.reduce(func(a, k): return a + int(wh.get(k, 0)), 0) >= 16:
		for k in fs:
			while n > 0 and int(wh.get(k, 0)) > 0: wh[k] = int(wh[k]) - 1; n -= 1
			if int(wh.get(k, 0)) <= 0: wh.erase(k)
		return true
	return false

## Waren aus dem Ortslager per Karawane in die Hauptsiedlung (Web sendCar/spawnCar): zieht über die Straße, Wegelagerer können sie überfallen
var goods_cars: Array = []   # [Karawane, Waren, Ortsname]
func send_goods(pl: Dictionary) -> void:
	if world.settlers._stock_piece() == null: return world.toast("Baue zuerst ein Lager in deiner Hauptsiedlung (Bauen → Lager).")
	var wh: Dictionary = pl.get("wh", {})
	if wh.is_empty(): return world.toast("Das Lager von %s ist leer." % pl["nm"])
	var p: Vector3 = pl["pos"] + Vector3(0, 0, 8)
	var c = world.creatures.karawane(Vector3(p.x, world.h(p.x, p.z), p.z))
	c.home = world.settlers.base()
	if world.roads: c.route = world.roads.route(c.global_position, c.home)
	c.set_meta("own_goods", true)
	goods_cars.append([c, wh.duplicate(), String(pl["nm"])])
	pl["wh"] = {}
	world.toast("🐫 Karawane von %s unterwegs: %s. Pass auf Wegelagerer auf!" % [pl["nm"], _cost_txt(wh)])

func _goods_tick() -> void:
	var b: Vector3 = world.settlers.base()
	for e in goods_cars.duplicate():
		var c = e[0]
		if not is_instance_valid(c) or not c.alive():
			goods_cars.erase(e); world.toast("💀 Die Karawane aus %s wurde ausgeraubt – die Waren sind verloren." % e[2]); continue
		if c.global_position.distance_to(b) < 7.0:
			for k in e[1]: world.settlers.put(k, int(e[1][k]))
			goods_cars.erase(e); world.creatures.remove(c)
			world.toast("🐫 Die Karawane aus %s ist angekommen: %s im Lager." % [e[2], _cost_txt(e[1])]); continue
		if not c.has_meta("amb_chk") and c.global_position.distance_to(b) < 90.0:   # einmal unterwegs: Überfall möglich
			c.set_meta("amb_chk", true)
			if randf() < 0.3:
				for k in 2:
					var a := randf() * TAU; var q: Vector3 = c.global_position + Vector3(cos(a), 0, sin(a)) * 9.0
					world.creatures.spawn("bandit", Vector3(q.x, world.h(q.x, q.z), q.z))
				world.toast("⚔ Wegelagerer überfallen deine Karawane aus %s – hilf ihr!" % e[2])

## Bewohner ansprechen: Arbeit einteilen, frei, in die Hauptsiedlung umziehen (Web resPick)
func res_menu(npc, pl: Dictionary) -> void:
	var ui = world.ui
	var body: VBoxContainer = ui.window("%s · Bewohner von %s" % [npc.nm, pl["nm"]], "_settle", 640.0, "Die Bewohner deiner Orte gehören schon zu dir – hier legst du fest, was sie arbeiten")
	var fk: String = npc.get_meta("fk", "")
	for k in FOC:
		var kk: String = k
		world.settlers.ui_row(body, ("✔ " if fk == k else "") + tr(FOC[k][0]), "Arbeitet in %s und liefert ins dortige Lager" % pl["nm"], func():
			npc.set_meta("fk", kk); world.toast("%s: %s." % [npc.nm, tr(FOC[kk][0])]); ui.close_window())
	world.settlers.ui_row(body, ("✔ " if fk == "" else "") + "Frei", "Arbeitet nicht", func(): npc.set_meta("fk", ""); ui.close_window())
	world.settlers.ui_row(body, "In die Hauptsiedlung umziehen", "Wird Siedler deiner Hauptsiedlung", func():
		if world.settlers.settlers().size() >= world.settlers.capacity(): world.toast("Kein Platz – baue mehr Unterkünfte."); return
		pl["npcs"].erase(npc); npc.villager = ""; npc.remove_meta("fk")
		npc.recruited = true; npc.set_job(0); npc.wander_home = world.settlers.base()
		world.toast("%s zieht in deine Hauptsiedlung." % npc.nm); ui.close_window())

# ---------------- Soldaten einzeln führen (Web solPick: Folge mir / Hier halten / Zurück / versetzen / Wache in der Hauptsiedlung) ----------------
func soldier_in_front(pos: Vector3, fwd: Vector3, reach: float):
	var best = null; var bs := -1e9
	for u in army_alive() + garr_alive().map(func(e): return e[0]):
		var d := Vector3(u.position.x - pos.x, 0, u.position.z - pos.z)
		if d.length() > reach or d.length() < 0.01: continue
		var sc := d.normalized().dot(fwd) - d.length() * 0.1
		if d.normalized().dot(fwd) > 0.5 and sc > bs: bs = sc; best = u
	return best

func _garr_entry(u) -> Array:
	for e in garr_units: if e[0] == u: return e
	return []

func sol_menu(u) -> void:
	var ui = world.ui
	var ge := _garr_entry(u)
	var home: Dictionary = places[int(ge[1])] if not ge.is_empty() else {}
	var body: VBoxContainer = ui.window("%s%s" % [String(u.spec.get("nm", "Soldat")), (" aus " + home["nm"]) if not home.is_empty() else " · dein Heer"], "_swords", 640.0, "Befehle für diesen Kämpfer")
	var s = world.settlers
	if not ge.is_empty():   # Besatzung: mitnehmen ins Gefolge
		s.ui_row(body, "Folge mir", "Gefolge %d/%d – verlässt die Besatzung" % [follow_n(), army_cap()], func():
			if follow_n() >= army_cap(): world.toast("Gefolge voll (%d)." % army_cap()); return
			_garr_out(ge); var nu = _spawn_soldier(u.position, "bogenschuetze" if ge[2] == "ar" else "verbuendeter"); nu.spec = nu.spec.duplicate(); nu.spec["nm"] = u.spec.get("nm", "Soldat")
			world.creatures.remove(u); set_army_mode(0); world.toast("%s folgt dir." % nu.spec["nm"]); ui.close_window())
	else:
		for m in [[0, "Folge mir", "dein Heer folgt dir"], [1, "Hier halten", "dein Heer hält diese Stelle"], [2, "Heim", "dein Heer geht zurück zur Siedlung"]]:
			var mm: int = m[0]
			s.ui_row(body, ("✔ " if army_mode == mm else "") + m[1], m[2], func(): set_army_mode(mm); ui.close_window())
	for i in places.size():
		var q: Dictionary = places[i]
		if not q["own"] or (not ge.is_empty() and int(ge[1]) == i): continue
		var k: String = "ar" if u.kind == "bogenschuetze" else "gd"
		var qi: int = i
		s.ui_row(body, "Nach %s versetzen" % q["nm"], "Wird dort Wache (%d m)" % int(u.position.distance_to(q["pos"])), func():
			if int(garr(q)[k]) >= garr_cap(q, k): world.toast("In %s ist kein Platz mehr für %s." % [q["nm"], GARR_NM[k]]); return
			if ge.is_empty(): army.erase(u)
			else: _garr_out(ge)
			world.creatures.remove(u)
			garr(q)[k] = int(garr(q)[k]) + 1; _garr_spawn(qi, k)
			garr_units.back()[0].spec = garr_units.back()[0].spec.duplicate(); garr_units.back()[0].spec["nm"] = u.spec.get("nm", "Soldat")
			world.toast("%s marschiert nach %s und bewacht es ab jetzt." % [u.spec.get("nm", "Der Soldat"), q["nm"]]); ui.close_window())
	s.ui_row(body, "Wache in deiner Hauptsiedlung", "Wird Siedler mit der Arbeit „Wache“", func():
		if s.settlers().size() >= s.capacity(): world.toast("Kein Bett frei – baue erst mehr Unterkünfte."); return
		if ge.is_empty(): army.erase(u)
		else: _garr_out(ge)
		world.creatures.remove(u)
		var nm: String = String(u.spec.get("nm", ""))
		if nm == "" or nm.begins_with("Verbündeter") or nm.begins_with("Bogen") or nm.begins_with("Speer"): nm = (s.NAMES_M).pick_random()
		var ns = s.spawn({"nm": nm, "male": true, "rec": true}, s.base() + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))
		ns.set_job(5); ns.tal["kampf"] = maxi(int(ns.tal.get("kampf", 3)), 3)
		world.toast("🏰 %s ist in deine Hauptsiedlung gezogen und dort ab jetzt Wache." % nm); ui.close_window())

func _garr_out(e: Array) -> void:
	var g := garr(places[int(e[1])]); g[e[2]] = maxi(0, int(g[e[2]]) - 1)
	garr_units.erase(e)

## Schildkröte (Web FORM=='sch'): folgende Kämpfer dieses Trupps nehmen 60 % weniger Schaden
func turtle(u) -> bool:
	if not army.has(u): return false
	var si := maxi(SQ.find(u.kind), 0)
	return si < squads.size() and int(squads[si].get("form", 0)) == 4 and int(squads[si].get("o", 0)) == O_FOLLOW

## Truppenausbildung (Web S.tr / trD / trH): gilt für Heer, Besatzung und Wachen
var troop := {"d": 0, "h": 0}
func tr_d() -> float: return 1.0 + 0.25 * int(troop.get("d", 0))
func tr_h() -> float: return 1.0 + 0.25 * int(troop.get("h", 0))
func is_mine(u) -> bool: return army.has(u) or garr_units.any(func(e): return e[0] == u)

