extends RefCounted
## Lagerteile im Würfelstil (Goblin- und Banditenlager), per Skript erzeugt. Kantenlänge S, Ursprung Mitte unten, Vorderseite +z.
## Alle Teile teilen sich ein Material (Vox.mat) → merge.gd macht daraus je Lager einen Zeichenaufruf. Übersicht: tools/voxel/lagerbogen.gd

const S := 0.125
const WOOD := Color(0.46, 0.37, 0.27)
const PLANK := Color(0.60, 0.49, 0.35)
const IRON := Color(0.33, 0.34, 0.37)
const BONE := Color(0.72, 0.67, 0.54)
const HIDES := [Color(0.47, 0.50, 0.30), Color(0.39, 0.44, 0.27), Color(0.55, 0.46, 0.32), Color(0.45, 0.37, 0.27)]
const Pieces := preload("res://scripts/pieces.gd")
static var _cache := {}

static func _rng(k: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new(); r.seed = hash(k); return r

## Quader von a bis b (einschließlich)
static func _box(v: Dictionary, r: RandomNumberGenerator, a: Vector3i, b: Vector3i, c: Color, j := 0.06) -> void:
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1): v[Vector3i(x, y, z)] = Vox._j(r, c, j)

static func skull(v: Dictionary, r: RandomNumberGenerator, o: Vector3i, big := false) -> void:
	var w := 3 if big else 2
	_box(v, r, o + Vector3i(-w, 2, -2), o + Vector3i(w, 3 + w, 2), BONE)
	_box(v, r, o + Vector3i(-w + 1, 0, -1), o + Vector3i(w - 1, 1, 2), BONE.darkened(0.08))
	for x in ([-2, -1, 1, 2] if big else [-1, 1]):
		for y in ([3, 4] if big else [3]): v[o + Vector3i(x, y, 2)] = Color(0.08, 0.06, 0.05)
	v[o + Vector3i(0, 2, 2)] = Color(0.2, 0.15, 0.12)
	for x in range(-w + 2, w, 2): v[o + Vector3i(x, 0, 2)] = Color(0.3, 0.24, 0.18)   # Zahnlücken

const Z := 0.1875   # Zelte: gröbere Würfel (weniger Flächen, näher an den Blöcken)
## Fellzelt der Goblins, begehbar (4,5 m breit, 3,5 m hoch): Kegel aus geflickten Häuten, Stangen oben heraus, Schädel überm Eingang
static func _hut(r: RandomNumberGenerator) -> Dictionary:
	var v := {}; var turn := r.randf() * TAU
	for y in 19:
		var ro := 12.0 * (1.0 - y / 21.0) + 0.6
		for x in range(-13, 14):
			for z in range(-13, 14):
				var d := Vector2(x, z).length()
				if d > ro or d < ro - 1.7: continue
				if z > 0 and absi(x) <= (3 if y < 10 else 2) and y < 12: continue   # Eingang 1,3 m breit
				var a := fposmod(atan2(z, x) + turn, TAU) / TAU
				var row := y / 5; var c: Color = HIDES[hash(Vector2i(int(a * (9 - row * 2) + row * 0.5), row)) % 4]
				if y % 5 == 0 and y > 0 and (x + z) % 2 == 0: c = Color(0.16, 0.12, 0.09)   # Naht
				elif y < 1: c = c.darkened(0.25)
				v[Vector3i(x, y, z)] = Vox._j(r, c, 0.07)
	for k in 5:
		var a := k * TAU / 5.0 + 0.3
		Vox._line(v, Vector3(cos(a), 17, sin(a)), Vector3(cos(a) * 3.0, 23, sin(a) * 3.0), 1, WOOD, r)
	_box(v, r, Vector3i(-1, 13, 5), Vector3i(1, 15, 6), BONE); v.erase(Vector3i(-1, 13, 6)); v.erase(Vector3i(1, 13, 6))   # kleiner Schädel
	for x in [-1, 1]: v[Vector3i(x, 14, 6)] = Color(0.08, 0.06, 0.05)
	return v

## Firstzelt der Banditen, begehbar (4,5 m breit, 5 m lang, 3,2 m hoch): hinten zu, vorn weit offen
static func _tent(r: RandomNumberGenerator) -> Dictionary:
	var v := {}; var hh := 17; var l := 13
	var col: Color = [Color(0.72, 0.66, 0.54), Color(0.62, 0.56, 0.45), Color(0.60, 0.44, 0.36), Color(0.52, 0.54, 0.43)][r.randi() % 4]
	for y in hh:
		var hw := roundi(12.0 * (1.0 - y / float(hh)))
		for z in range(-l, l + 1):
			for x in range(-hw, hw + 1):
				if not (absi(x) >= hw - 1 or z == -l or (z == l and absi(x) > hw * 0.72)): continue
				var c := col.darkened(0.10) if posmod(z, 5) < 1 else col
				if y < 1: c = c.lerp(Color(0.30, 0.22, 0.14), 0.45)   # Matsch am Saum
				if hash(Vector3i(floori(x / 4.0), y / 4, floori(z / 4.0))) % 23 == 0: c = c.darkened(0.22)   # Flicken
				v[Vector3i(x, y, z)] = Vox._j(r, c, 0.04)
	for z in [-l - 1, l + 1]:   # Stangenkreuz an beiden Enden, die Mitte bleibt frei
		for sx in [-1, 1]: Vox._line(v, Vector3(sx * 12, 0, z), Vector3(-sx * 1.5, hh + 2, z), 1, WOOD, r)
	_box(v, r, Vector3i(0, hh, -l - 2), Vector3i(0, hh, l + 2), WOOD.lightened(0.06))
	return v

## Schräge Wände als Körper (Ebene 1: Spieler stößt an, Kamera schaltet auf Innenansicht). Eingang (+z) bleibt frei.
static func walls(k: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	var add := func(size: Vector3, t: Transform3D):
		var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = size; cs.shape = bx; cs.transform = t; b.add_child(cs)
	if k == "tent":
		var lean := atan2(2.25, 3.2); var ln := Vector2(2.25, 3.2).length()
		for sx in [-1.0, 1.0]: add.call(Vector3(0.3, ln, 5.0), Transform3D(Basis(Vector3.BACK, sx * lean), Vector3(sx * 1.05, 1.6, 0)))
		add.call(Vector3(4.2, 3.0, 0.25), Transform3D(Basis(), Vector3(0, 1.5, -2.45)))
	else:
		var lean := atan2(2.25, 3.9)
		for sx in [-1.0, 1.0]:   # Pfosten neben dem Eingang senkrecht, sonst ist er in Kopfhöhe zu eng
			add.call(Vector3(0.9, 2.0, 0.3), Transform3D(Basis(Vector3.UP, sx * TAU / 10.0), Vector3(sx * 1.2, 1.0, 1.55)))
		for i in range(2, 9):   # sieben schräge Seiten
			var a := i * TAU / 10.0
			add.call(Vector3(1.5, 4.4, 0.3), Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -lean), Vector3(sin(a), 0, cos(a)) * 1.05 + Vector3(0, 1.95, 0)))
	return b

static func _log(r: RandomNumberGenerator) -> Dictionary:
	var v := {}; var l := r.randi_range(6, 8)
	for x in range(-l, l):
		for y in 4:
			for z in 4:
				if (y in [0, 3]) and (z in [0, 3]): continue
				var ends := x == -l or x == l - 1
				var c := (Color(0.72, 0.60, 0.43) if y in [1, 2] and z in [1, 2] else Color(0.62, 0.50, 0.35)) if ends else WOOD
				if not ends and y == 3 and r.randf() < 0.18: c = Color(0.34, 0.44, 0.20)   # Moos
				v[Vector3i(x, y, z - 2)] = Vox._j(r, c, 0.08)
	return v

static func _chest(r: RandomNumberGenerator) -> Dictionary:
	var v := {}
	_box(v, r, Vector3i(-4, 0, -3), Vector3i(4, 5, 2), PLANK.darkened(0.12))
	for x in range(-4, 5): for z in range(-3, 3): if x in [-4, 4] and z in [-3, 2]: v.erase(Vector3i(x, 5, z))
	for y in 6:
		for z in range(-3, 3): for x in [-3, 3]: v[Vector3i(x, y, z)] = Vox._j(r, IRON, 0.04)
	for x in range(-4, 5): v[Vector3i(x, 3, 2)] = Vox._j(r, WOOD.darkened(0.35), 0.03)
	_box(v, r, Vector3i(0, 2, 3), Vector3i(0, 3, 3), Color(0.86, 0.66, 0.22), 0.03)
	return v

static func _chest_auf(r: RandomNumberGenerator) -> Dictionary:   # Deckel hochgeklappt, leer
	var v := {}
	for x in range(-4, 5): for y in 4: for z in range(-3, 3):
		if y > 0 and absi(x) < 4 and z in [-2, -1, 0, 1]: continue
		v[Vector3i(x, y, z)] = Vox._j(r, IRON if x in [-3, 3] else (Color(0.12, 0.09, 0.07) if y == 0 and absi(x) < 4 and z in [-2, -1, 0, 1] else PLANK.darkened(0.12)), 0.05)
	for x in range(-4, 5): for y in range(4, 9): v[Vector3i(x, y, -4)] = Vox._j(r, IRON if x in [-3, 3] else PLANK.darkened(0.12), 0.05)
	return v

static func _crate_auf(r: RandomNumberGenerator) -> Dictionary:
	var v := _crate(r)
	for x in range(1, 5): for z in range(1, 5): v.erase(Vector3i(x - 3, 5, z - 3)); v[Vector3i(x - 3, 0, z - 3)] = Color(0.12, 0.09, 0.07)
	_box(v, r, Vector3i(4, 0, -3), Vector3i(4, 5, 2), PLANK)   # Deckel lehnt daneben
	return v

static func _sack_auf(r: RandomNumberGenerator) -> Dictionary:
	var v := {}
	for x in range(-3, 4): for z in range(-2, 3):
		if Vector2(x, z * 1.3).length() < 3.4: v[Vector3i(x, 0, z)] = Vox._j(r, Color(0.60, 0.50, 0.33), 0.1)
	return v

static func _crate(r: RandomNumberGenerator) -> Dictionary:
	var v := {}
	for x in 6: for y in 6: for z in 6:
		var e := int(x in [0, 5]) + int(y in [0, 5]) + int(z in [0, 5])
		if e > 0: v[Vector3i(x - 3, y, z - 3)] = Vox._j(r, WOOD if e > 1 else (PLANK if (x + z) % 2 else PLANK.darkened(0.08)), 0.05)
	return v

static func _barrel(r: RandomNumberGenerator) -> Dictionary:
	var v := {}
	for y in 8:
		var rr := 2.7 if y in [0, 7] else 3.2
		for x in range(-4, 4): for z in range(-4, 4):
			if Vector2(x + 0.5, z + 0.5).length() > rr: continue
			v[Vector3i(x, y, z)] = Vox._j(r, IRON if y in [1, 6] else (PLANK.lightened(0.06) if y == 7 else PLANK.darkened(0.1 if (x * 3 + z) % 2 else 0.0)), 0.05)
	return v

static func _sack(r: RandomNumberGenerator) -> Dictionary:
	var v := {}; var c := Color(0.66, 0.55, 0.36)
	Vox._blob(v, r, Vector3(0, 2.0, 0), Vector3(2.8, 2.6, 2.6), func(_y, q): return Vox._j(r, c.darkened(clampf(-q.y * 0.2, 0, 0.2)), 0.05), 0.2)
	for k in v.keys(): if k.y < 0: v.erase(k)
	_box(v, r, Vector3i(-1, 4, -1), Vector3i(0, 4, 0), Color(0.40, 0.26, 0.15)); _box(v, r, Vector3i(-1, 5, -1), Vector3i(0, 5, 0), c)
	return v

static func _rack(r: RandomNumberGenerator) -> Dictionary:
	var v := {}
	for x in [-6, 6]: _box(v, r, Vector3i(x, 0, 0), Vector3i(x, 8, 0), WOOD); _box(v, r, Vector3i(x, 0, -2), Vector3i(x, 0, 2), WOOD)
	for y in [3, 7]: _box(v, r, Vector3i(-7, y, 0), Vector3i(7, y, 0), PLANK)
	for k in 4:
		var x: int = [-4, -1, 2, 4][k]
		_box(v, r, Vector3i(x, 0, 1), Vector3i(x, 10 + k % 2 * 2, 1), WOOD.lightened(0.1))
		var t := 10 + k % 2 * 2
		if k % 2: _box(v, r, Vector3i(x, t + 1, 1), Vector3i(x, t + 3, 1), Color(0.70, 0.72, 0.76), 0.03)   # Speer
		else: _box(v, r, Vector3i(x, t - 2, 1), Vector3i(x + 1, t, 1), Color(0.62, 0.64, 0.68), 0.03)   # Beil
	return v

static func _pile(r: RandomNumberGenerator) -> Dictionary:   # Holzstapel: Stirnseiten nach vorn
	var v := {}
	for x in [-9, 8]: _box(v, r, Vector3i(x, 0, -3), Vector3i(x, 8, -3), WOOD.darkened(0.1)); _box(v, r, Vector3i(x, 0, 3), Vector3i(x, 8, 3), WOOD.darkened(0.1))
	for row in 2:
		for k in (4 - row):
			var x0 := -8 + k * 4 + row * 2
			for x in 4: for y in 4: for z in range(-5, 5):
				if x in [0, 3] and y in [0, 3]: continue
				var end: bool = z in [-5, 4]
				v[Vector3i(x0 + x, row * 4 + y, z)] = Vox._j(r, (Color(0.72, 0.60, 0.43) if x in [1, 2] and y in [1, 2] else Color(0.62, 0.50, 0.35)) if end else WOOD, 0.07)
	return v

static func _floor(r: RandomNumberGenerator, round_: bool) -> Dictionary:   # Zeltboden aus Fellen und Stroh, wird flach gelegt
	var v := {}
	for x in range(-11, 12): for z in range(-12, 13):
		if round_ and Vector2(x, z).length() > 11.0: continue
		v[Vector3i(x, 0, z)] = Vox._j(r, Color(0.50, 0.41, 0.28) if hash(Vector2i(floori(x / 5.0), floori(z / 6.0))) % 3 else Color(0.40, 0.33, 0.24), 0.12)
	return v

static func _fur(r: RandomNumberGenerator) -> Dictionary:
	var v := {}; var c: Color = [Color(0.50, 0.41, 0.31), Color(0.42, 0.37, 0.32), Color(0.56, 0.51, 0.42)][r.randi() % 3]
	for x in range(-4, 4): for z in range(-8, 8):
		if not ((x in [-4, 3]) and r.randf() < 0.4): v[Vector3i(x, 0, z)] = Vox._j(r, c, 0.14)
	_box(v, r, Vector3i(-3, 1, -8), Vector3i(2, 2, -6), c.lightened(0.12), 0.08)
	return v

static func _stakes(r: RandomNumberGenerator) -> Dictionary:   # Palisade, 3 m breit
	var v := {}
	for k in 8:
		var x := -12 + k * 3; var t := r.randi_range(14, 18)
		_box(v, r, Vector3i(x, 0, 0), Vector3i(x + 1, t, 1), WOOD, 0.1); v[Vector3i(x, t + 1, 0)] = Vox._j(r, PLANK)
	for y in [4, 11]: _box(v, r, Vector3i(-12, y, -1), Vector3i(10, y, -1), PLANK.darkened(0.15))
	return v

static func _totem(r: RandomNumberGenerator) -> Dictionary:
	var v := {}
	_box(v, r, Vector3i(-1, 0, -1), Vector3i(0, 21, 0), WOOD, 0.1)
	_box(v, r, Vector3i(-7, 16, -1), Vector3i(6, 17, 0), WOOD.lightened(0.05))
	for x in [-6, -4, 3, 5]: _box(v, r, Vector3i(x, 9 + absi(x) % 3 * 2, 0), Vector3i(x, 15, 0), Color(0.62, 0.16, 0.12) if x % 2 == 0 else HIDES[2])   # Stoffstreifen
	skull(v, r, Vector3i(0, 20, 0), true)
	for sx in [-1, 1]:
		Vox._line(v, Vector3(sx * 4, 25, 0), Vector3(sx * 7, 27, 0), 1, BONE.darkened(0.15), r); Vox._line(v, Vector3(sx * 7, 27, 0), Vector3(sx * 7, 31, 0), 1, BONE.darkened(0.2), r)
	for k in 6:   # Steine am Fuß
		var a := k * TAU / 6.0; _box(v, r, Vector3i(roundi(cos(a) * 3) - 1, 0, roundi(sin(a) * 3) - 1), Vector3i(roundi(cos(a) * 3), 1, roundi(sin(a) * 3)), Color(0.47, 0.47, 0.46), 0.1)
	return v

static func _bones(r: RandomNumberGenerator) -> Dictionary:
	var v := {}
	for k in 6:
		var a := r.randf() * TAU; var o := Vector3(r.randf_range(-3, 3), k % 2, r.randf_range(-3, 3)); var d := Vector3(cos(a), 0, sin(a)) * 2.5
		Vox._line(v, o - d, o + d, 1, BONE, r)
	skull(v, r, Vector3i(1, 0, 1))
	return v

static func _spike(r: RandomNumberGenerator) -> Dictionary:   # Schädelpfahl am Zugang
	var v := {}; _box(v, r, Vector3i(0, 0, 0), Vector3i(0, 12, 0), WOOD, 0.1); skull(v, r, Vector3i(0, 13, 0))
	v[Vector3i(1, 10, 0)] = Color(0.62, 0.16, 0.12); v[Vector3i(1, 9, 0)] = Color(0.62, 0.16, 0.12); return v

static func _torch(r: RandomNumberGenerator) -> Dictionary:
	var v := {}; _box(v, r, Vector3i(0, 0, 0), Vector3i(0, 13, 0), WOOD, 0.1); _box(v, r, Vector3i(-1, 13, -1), Vector3i(1, 14, 1), Color(0.22, 0.17, 0.13)); return v

static func _firepit(r: RandomNumberGenerator) -> Dictionary:
	var v := {}
	for x in range(-6, 7): for z in range(-6, 7):
		var d := Vector2(x, z).length()
		if d < 4.2: v[Vector3i(x, 0, z)] = Vox._j(r, Color(0.16, 0.14, 0.13), 0.15)
		elif d < 6.2 and (x * 5 + z * 3) % 4 != 0:
			for y in (2 if r.randf() < 0.45 else 1): v[Vector3i(x, y, z)] = Vox._j(r, Color(0.50, 0.49, 0.47), 0.12)
	for k in 4:
		var a := k * PI * 0.5 + 0.4; Vox._line(v, Vector3(cos(a) * 3.5, 1, sin(a) * 3.5), Vector3(0, 4, 0), 1, WOOD.darkened(0.25), r)
	return v

static func _pot(r: RandomNumberGenerator) -> Dictionary:   # Dreibein mit Kessel über dem Feuer
	var v := {}
	for k in 3:
		var a := k * TAU / 3.0 + 0.5; Vox._line(v, Vector3(cos(a) * 7, 0, sin(a) * 7), Vector3(0, 14, 0), 1, WOOD, r)
	_box(v, r, Vector3i(0, 11, 0), Vector3i(0, 13, 0), IRON)
	for y in range(7, 11): for x in range(-3, 4): for z in range(-3, 4):
		var d := Vector2(x, z).length()
		if d < (2.4 if y == 7 else 3.3) and (y < 10 or d > 2.2): v[Vector3i(x, y, z)] = Vox._j(r, IRON.darkened(0.3) if d > 2.2 or y == 7 else Color(0.50, 0.36, 0.16), 0.06)
	return v

const MAKE := ["hut", "tent", "log", "chest", "chest_auf", "crate", "crate_auf", "sack_auf", "barrel", "sack", "rack", "pile", "fur", "stakes", "totem", "bones", "spike", "torch", "firepit", "pot"]
## Fertiges Teil: k aus MAKE, n = Variante (gleiche Variante = gleiches Netz)
static func piece(k: String, n := 0) -> MeshInstance3D:
	var key := "%s%d" % [k, n]
	if not _cache.has(key):
		var r := _rng(key); var v: Dictionary
		match k:
			"hut": v = _hut(r)
			"tent": v = _tent(r)
			"log": v = _log(r)
			"chest": v = _chest(r)
			"crate": v = _crate(r)
			"chest_auf": v = _chest_auf(r)
			"crate_auf": v = _crate_auf(r)
			"sack_auf": v = _sack_auf(r)
			"barrel": v = _barrel(r)
			"sack": v = _sack(r)
			"rack": v = _rack(r)
			"pile": v = _pile(r)
			"fur": v = _fur(r)
			"floor_hut": v = _floor(r, true)
			"floor_tent": v = _floor(r, false)
			"stakes": v = _stakes(r)
			"totem": v = _totem(r)
			"bones": v = _bones(r)
			"spike": v = _spike(r)
			"torch": v = _torch(r)
			"firepit": v = _firepit(r)
			"pot": v = _pot(r)
		_cache[key] = Vox.mesh_from(v, Z if k in ["hut", "tent", "floor_hut", "floor_tent"] else S, Vox.mat())
		_cache[key].set_meta("vox", true)   # geteiltes Netz (merge.gd bündelt es nur)
	var mi := MeshInstance3D.new(); mi.mesh = _cache[key]; return mi

static func _glow() -> StandardMaterial3D:
	if not _cache.has("glow"):
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _cache["glow"] = m
	return _cache["glow"]

## Lagerfeuer: Würfel-Feuerstelle, Flammen und Rauch als kleine Würfel (Licht und Bewegung vom bisherigen Feuer)
static func fire() -> Node3D:
	var n := Pieces.campfire()
	for c in n.get_children():
		if c is MeshInstance3D: n.remove_child(c); c.free()
	n.add_child(piece("firepit"))
	var b := BoxMesh.new(); b.size = Vector3.ONE * 0.13; b.material = _glow(); (n.get_node("Flammen") as CPUParticles3D).mesh = b
	var b2 := BoxMesh.new(); b2.size = Vector3.ONE * 0.16; b2.material = _glow(); (n.get_node("Rauch") as CPUParticles3D).mesh = b2
	return n

static func torch() -> Node3D:
	var n := Node3D.new(); n.add_child(piece("torch"))
	if not _cache.has("flame"):
		var v := {}
		for p in [[0, 0, 0], [1, 0, 0], [-1, 0, 0], [0, 0, 1], [0, 0, -1]]: v[Vector3i(p[0], 15, p[2])] = Color(1.0, 0.55, 0.12)
		v[Vector3i(0, 16, 0)] = Color(1.0, 0.75, 0.25); v[Vector3i(0, 17, 0)] = Color(1.0, 0.9, 0.5)
		_cache["flame"] = Vox.mesh_from(v, S, _glow())
	var f := MeshInstance3D.new(); f.mesh = _cache["flame"]; f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(f)
	return n

## Käfig: [fester Teil, Tür]. Tür-Ursprung = Angel vorn links (−1,0 / 1,05 m), damit sie aufschwingen kann
static func cage() -> Array:
	var r := _rng("cage"); var v := {}; var d := {}
	for x in [-9, 8]: for z in [-9, 8]: _box(v, r, Vector3i(x, 0, z), Vector3i(x, 19, z), WOOD, 0.08)
	for y in [2, 17]:
		_box(v, r, Vector3i(-8, y, -9), Vector3i(7, y, -9), PLANK)
		for x in [-9, 8]: _box(v, r, Vector3i(x, y, -8), Vector3i(x, y, 7), PLANK)
	_box(v, r, Vector3i(-8, 19, 8), Vector3i(7, 19, 8), PLANK)
	for k in range(-6, 7, 3):
		_box(v, r, Vector3i(k, 0, -9), Vector3i(k, 18, -9), WOOD.lightened(0.06))
		for x in [-9, 8]: _box(v, r, Vector3i(x, 0, k), Vector3i(x, 18, k), WOOD.lightened(0.06))
		_box(v, r, Vector3i(k, 20, -9), Vector3i(k, 20, 8), PLANK.darkened(0.1))
	for k in range(1, 16, 3): _box(d, r, Vector3i(k, 0, 0), Vector3i(k, 18, 0), WOOD.lightened(0.06))
	for y in [2, 17]: _box(d, r, Vector3i(0, y, 0), Vector3i(15, y, 0), PLANK)
	_box(d, r, Vector3i(13, 8, 1), Vector3i(15, 11, 1), IRON, 0.03); d[Vector3i(14, 9, 2)] = Color(0.86, 0.66, 0.22)
	return [Vox.mesh_from(v, S, Vox.mat()), Vox.mesh_from(d, S, Vox.mat())]
