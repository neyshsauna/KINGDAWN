extends RefCounted
class_name Vox
## Würfelstil (26.12.): Natur-Modelle aus Würfeln, per Skript erzeugt (keine fremden Assets).
## Liefert für einen Quaternius-Pfad (assets/nature/<Name>.gltf) dieselbe Teile-Liste wie Models.parts:
## [[Mesh, Transform3D], …] – Stamm und Laub getrennt, damit Fällen, Ressourcen, Impostoren und Jahreszeiten weiterlaufen.

const DIRS := [Vector3i(1,0,0), Vector3i(-1,0,0), Vector3i(0,1,0), Vector3i(0,-1,0), Vector3i(0,0,1), Vector3i(0,0,-1)]
const SHADE := [0.86, 0.86, 1.0, 0.62, 0.93, 0.8]   # Seiten leicht abgedunkelt: Würfel lesbar auch im Schatten
const AO := [1.0, 0.88, 0.78, 0.69]   # wirkt nach sRGB→linear etwa wie 1 / 0,75 / 0,58 / 0,44
static var _sh: Shader = preload("res://shaders/vox_obj.gdshader")
static var _mats := {}

## Würfel (Vector3i → Farbe) zu einem Netz, nur sichtbare Seiten. s = Kantenlänge, Ursprung: Mitte unten bei x/z = 0
static func mesh_from(v: Dictionary, s: float, mat: Material) -> ArrayMesh:
	# 27.12. Leistung: gleiche Nachbarflächen (Farbe auf 1/40 gerundet + gleiche Ecken-AO) werden zu Rechtecken zusammengefasst
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := [{}, {}, {}, {}, {}, {}]
	for p in v:
		var c: Color = v[p]
		for d in 6:
			var dir: Vector3i = DIRS[d]
			if v.has(p + dir): continue
			var ai: Vector3i; var bi: Vector3i
			if d < 2: ai = Vector3i(0, 1, 0); bi = Vector3i(0, 0, 1)
			elif d < 4: ai = Vector3i(0, 0, 1); bi = Vector3i(1, 0, 0)
			else: ai = Vector3i(1, 0, 0); bi = Vector3i(0, 1, 0)
			var o: Vector3i = p + dir
			var ao := 0   # 4 Ecken × 2 Bit
			var ci := 0
			for cs in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
				var s1 := v.has(o + ai * cs.x); var s2 := v.has(o + bi * cs.y); var cc := v.has(o + ai * cs.x + bi * cs.y)
				ao |= (3 if (s1 and s2) else int(s1) + int(s2) + int(cc)) << (ci * 2); ci += 1
			var q := Color(roundf(c.r * 40.0) / 40.0, roundf(c.g * 40.0) / 40.0, roundf(c.b * 40.0) / 40.0)
			var sl: int = p.x if d < 2 else (p.y if d < 4 else p.z)
			var u: int = p.x * ai.x + p.y * ai.y + p.z * ai.z; var w: int = p.x * bi.x + p.y * bi.y + p.z * bi.z
			faces[d][Vector3i(sl, u, w)] = [q, ao]
	for d in 6:
		var fd: Dictionary = faces[d]
		if fd.is_empty(): continue
		var dir: Vector3i = DIRS[d]; var n := Vector3(dir)
		var av: Vector3; var bv: Vector3
		if d < 2: av = Vector3(0, 1, 0); bv = Vector3(0, 0, 1)
		elif d < 4: av = Vector3(0, 0, 1); bv = Vector3(1, 0, 0)
		else: av = Vector3(1, 0, 0); bv = Vector3(0, 1, 0)
		var nax := n.abs()
		var pos := 1 if (d % 2 == 0) else 0
		var used := {}
		var same := func(k: Vector3i, e: Array) -> bool:
			if used.has(k) or not fd.has(k): return false
			var f: Array = fd[k]; return f[1] == e[1] and f[0] == e[0]
		for k in fd:
			if used.has(k): continue
			var e: Array = fd[k]
			var W := 1
			while same.call(Vector3i(k.x, k.y + W, k.z), e): W += 1
			var H := 1; var ok := true
			while ok:
				for i in W:
					if not same.call(Vector3i(k.x, k.y + i, k.z + H), e): ok = false; break
				if ok: H += 1
			for j in H:
				for i in W: used[Vector3i(k.x, k.y + i, k.z + j)] = true
			var base := nax * float(k.x + pos) + av * float(k.y) + bv * float(k.z)
			var qd := [base * s, (base + av * W) * s, (base + av * W + bv * H) * s, (base + bv * H) * s]
			var aoi: int = e[1]
			var ao := [AO[aoi & 3], AO[(aoi >> 2) & 3], AO[(aoi >> 4) & 3], AO[(aoi >> 6) & 3]]
			if n.dot((qd[1] - qd[0]).cross(qd[2] - qd[0])) > 0: qd.reverse(); ao.reverse()
			var c: Color = e[0]; var sh: float = SHADE[d]
			st.set_normal(n)
			var idx := [0, 1, 2, 0, 2, 3] if ao[0] + ao[2] >= ao[1] + ao[3] else [1, 2, 3, 1, 3, 0]
			for i in idx:
				var kk: float = sh * ao[i]
				st.set_color(Color(c.r * kk, c.g * kk, c.b * kk)); st.add_vertex(qd[i])
	st.set_material(mat)
	return st.commit()

static func mat(leaf := 0.0, autumn_ok := 1.0, winter_hide := 0.0, sway := 0.04) -> ShaderMaterial:
	var k := "%s/%s/%s/%s" % [leaf, autumn_ok, winter_hide, sway]
	if not _mats.has(k):
		var m := ShaderMaterial.new(); m.shader = _sh
		m.set_shader_parameter("leaf", leaf); m.set_shader_parameter("autumn_ok", autumn_ok)
		m.set_shader_parameter("winter_hide", winter_hide); m.set_shader_parameter("sway", sway)
		_mats[k] = m
	return _mats[k]

static func _j(rng: RandomNumberGenerator, c: Color, a := 0.07) -> Color:
	var k := 1.0 + rng.randf_range(-a, a); return Color(c.r * k, c.g * k, c.b * k)

static func _part(v: Dictionary, s: float, m: Material) -> Array:
	return [mesh_from(v, s, m), Transform3D.IDENTITY] if not v.is_empty() else []

## Kugel/Ellipsoid aus Würfeln mit ausgefranstem Rand
static func _blob(v: Dictionary, rng: RandomNumberGenerator, c: Vector3, r: Vector3, col: Callable, fray := 0.6) -> void:
	for x in range(floori(c.x - r.x - 1), ceili(c.x + r.x + 1)):
		for y in range(floori(c.y - r.y - 1), ceili(c.y + r.y + 1)):
			for z in range(floori(c.z - r.z - 1), ceili(c.z + r.z + 1)):
				var q := (Vector3(x, y, z) + Vector3(0.5, 0.5, 0.5) - c) / r
				if q.length() < 1.0 + rng.randf_range(-fray, fray * 0.4) / maxf(r.x, 1.0): v[Vector3i(x, y, z)] = col.call(y, q)

static func _line(v: Dictionary, a: Vector3, b: Vector3, th: int, col: Color, rng: RandomNumberGenerator) -> void:
	var n := int(ceil(a.distance_to(b))) + 1
	for i in n + 1:
		var p := a.lerp(b, i / float(n))
		for dx in th:
			for dz in th:
				var k := Vector3i(floori(p.x) + dx, floori(p.y), floori(p.z) + dz)
				if not v.has(k): v[k] = _j(rng, col, 0.05)

## Teile für einen Natur-Pfad; leer, wenn es dafür (noch) kein Würfelmodell gibt
static func nature(path: String) -> Array:
	var name := path.get_file().get_basename()
	var rng := RandomNumberGenerator.new(); rng.seed = hash(name) + 7
	var num := int(name.get_slice("_", name.get_slice_count("_") - 1)) if name.get_slice("_", name.get_slice_count("_") - 1).is_valid_int() else 1
	var out := []
	if name.begins_with("CommonTree"): out = _common(rng, num)
	elif name.begins_with("Pine"): out = _pine(rng, num)
	elif name.begins_with("TwistedTree"): out = _twisted(rng, num)
	elif name.begins_with("DeadTree"): out = _dead(rng, num)
	elif name.begins_with("Bush"): out = _bush(rng, name.contains("Flowers"))
	elif name.begins_with("Rock_Medium"): out = _rock(rng, num)
	elif name.begins_with("Branch"): out = _ast(rng)
	elif name.begins_with("Pebble"): out = _pebble(rng, name.contains("Square"))
	elif name.begins_with("RockPath"): out = _slab(rng, name)
	elif name.begins_with("Flower"): out = _flowers(rng, name.begins_with("Flower_3"), name.contains("Group"))
	elif name.begins_with("Grass"): out = _grass(rng, name.contains("Tall"), name.contains("Wispy"))
	elif name.begins_with("Fern") or name.begins_with("Plant_1"): out = _fern(rng, name.contains("Big") or name.begins_with("Fern"))
	elif name.begins_with("Plant_7"): out = _lowleaf(rng, name.contains("Big"))
	elif name.begins_with("Clover"): out = _clover(rng)
	elif name.begins_with("Mushroom"): out = _mushroom(rng, name.contains("Laetiporus"))
	elif name.begins_with("Petal"): out = _petal(rng)
	return out.filter(func(p): return not p.is_empty())

# ---------- Bäume (Würfel 0,25 m) ----------
const T := 0.25
const BARK := Color(0.42, 0.29, 0.18)
static func _trunk(v: Dictionary, rng: RandomNumberGenerator, top: int, col := BARK) -> void:
	for y in range(-1, top):
		for x in 2:
			for z in 2: v[Vector3i(x - 1, y, z - 1)] = _j(rng, col, 0.06).darkened(0.08 if (x + z + y) % 3 == 0 else 0.0)
	for k in 4:   # Wurzelansatz
		if rng.randf() < 0.7: v[Vector3i([-2, 1, -1, 0][k], 0, [-1, 0, -2, 1][k])] = _j(rng, col.darkened(0.1))

static func _leafcol(rng: RandomNumberGenerator, base: Color, cy: float) -> Callable:
	return func(y: int, q: Vector3) -> Color:
		# feste Stufen statt Zufallsrauschen je Würfel: gleiche Nachbarn verschmelzen zu großen Flächen (Leistung)
		var lv := clampi(int(floor((q.y + 1.0) * 1.5)), 0, 2)   # unten dunkel, Mitte, oben Licht
		var c: Color = [base.darkened(0.16), base, base.lightened(0.07)][lv]
		var r := rng.randf()
		if r < 0.07: c = c.lightened(0.12)
		elif r < 0.12: c = c.darkened(0.14)
		return c

static func _common(rng: RandomNumberGenerator, num: int) -> Array:
	var wood := {}; var lf := {}
	var hgt: int = [0, 28, 29, 36, 36, 27][num]   # Höhe wie die bisherigen Modelle (7–9,4 m)
	var th := int(hgt * 0.32)
	_trunk(wood, rng, th + 6)
	var base: Color = [Color(0.30, 0.50, 0.19), Color(0.34, 0.53, 0.20), Color(0.28, 0.47, 0.18), Color(0.36, 0.55, 0.22), Color(0.31, 0.51, 0.21)][num - 1]
	var col := _leafcol(rng, base, 0)
	var top := float(hgt) - 1.0
	var cr := (top - th) * 0.5
	var cc := Vector3(rng.randf_range(-1, 1), th + cr * 1.05, rng.randf_range(-1, 1))
	_blob(lf, rng, cc, Vector3(cr * 0.6, cr * 0.55, cr * 0.6), col)   # kleiner Kern, die Form machen die Büschel
	var n := 9 + num % 4
	for k in n:   # Büschel auf einer unregelmäßigen Hülle: Beulen, Lücken, flachere Unterseite
		var a := k * TAU / n + rng.randf_range(-0.35, 0.35)
		var e := rng.randf_range(-0.35, 0.9)   # Höhe auf der Hülle (unten weniger)
		var rr := cr * rng.randf_range(0.6, 0.95) * sqrt(1.0 - e * e * 0.5)
		var c := cc + Vector3(cos(a) * rr, e * cr * 0.75, sin(a) * rr)
		var r := cr * rng.randf_range(0.34, 0.52)
		_blob(lf, rng, c, Vector3(r * 1.1, r * 0.8, r * 1.1), col, 0.9)
		if rng.randf() < 0.75: _line(wood, Vector3(0, th + 1, 0), Vector3(c.x * 0.7, c.y - r * 0.6, c.z * 0.7), 1, BARK, rng)
	var tp := cc + Vector3(rng.randf_range(-1.5, 1.5), cr * 0.8, rng.randf_range(-1.5, 1.5))
	_blob(lf, rng, tp, Vector3(cr * 0.42, cr * 0.35, cr * 0.42), col, 0.9)
	for k in lf.keys():   # vereinzelte Löcher am Rand: Licht fällt durch, Äste blitzen
		if rng.randf() < 0.03 and not (lf.has(k + Vector3i(1, 0, 0)) and lf.has(k - Vector3i(1, 0, 0)) and lf.has(k + Vector3i(0, 0, 1)) and lf.has(k - Vector3i(0, 0, 1))): lf.erase(k)
	for k in wood.keys(): lf.erase(k)
	return [_part(wood, T, mat()), _part(lf, T, mat(1.0, 1.0, 2.0))]

static func _pine(rng: RandomNumberGenerator, num: int) -> Array:
	var wood := {}; var lf := {}
	var hgt: int = [0, 29, 30, 30, 40, 34][num]
	_trunk(wood, rng, int(hgt * 0.75), Color(0.36, 0.25, 0.17))
	var base: Color = [Color(0.16, 0.34, 0.20), Color(0.18, 0.37, 0.22), Color(0.15, 0.32, 0.19), Color(0.19, 0.36, 0.21), Color(0.17, 0.35, 0.23)][num - 1]
	var r0: float = [0, 8.0, 9.0, 6.5, 9.0, 9.5][num]
	var y0 := maxi(11, int(hgt * 0.3))   # unterste Äste über Kopfhöhe: 11 × 0,25 m × kleinste Größe 0,85 = 2,3 m (man lief sonst mit dem Gesicht durch)
	for y in range(y0, hgt + 1):
		var t := float(y - y0) / float(hgt - y0)
		var tier := fmod(float(y - y0), 5.0) / 5.0   # Stufen: jede Etage unten breit, oben schmal
		var r: float = r0 * (1.0 - t) * (1.0 - tier * 0.45) + 0.8
		for x in range(-ceili(r), ceili(r) + 1):
			for z in range(-ceili(r), ceili(r) + 1):
				var d := Vector2(x + 0.5 - 0.5, z + 0.5 - 0.5).length()
				if d < r + rng.randf_range(-0.7, 0.3):
					var c := base.darkened(0.18 * tier).lightened(0.1 if rng.randf() < 0.08 else 0.0)
					lf[Vector3i(x, y, z)] = c
	for k in wood.keys(): lf.erase(k)
	return [_part(wood, T, mat()), _part(lf, T, mat(1.0, 0.0, 0.0, 0.025))]

static func _twisted(rng: RandomNumberGenerator, num: int) -> Array:
	var wood := {}; var lf := {}
	var hgt := 24 + num * 2
	var p := Vector3.ZERO; var dir := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
	var col := Color(0.38, 0.28, 0.2)
	while p.y < hgt * 0.6:   # geschwungener Stamm
		var q := p + Vector3(dir.x * 0.35, 1.0, dir.z * 0.35)
		_line(wood, p, q, 2, col, rng); p = q
		if rng.randf() < 0.15: dir = dir.rotated(Vector3.UP, rng.randf_range(-1.2, 1.2))
	var base := Color(0.40, 0.52, 0.22).lerp(Color(0.32, 0.48, 0.2), rng.randf())
	var lc := _leafcol(rng, base, 0)
	var tops := [p]
	for k in 3:   # Äste mit flachen Kronen
		var a := rng.randf() * TAU; var e := p + Vector3(cos(a) * 7.0, rng.randf_range(2.0, 5.0), sin(a) * 7.0)
		_line(wood, p, e, 1, col, rng); tops.append(e)
	for c in tops: _blob(lf, rng, c + Vector3(0, 1.5, 0), Vector3(7.0, 3.6, 7.0) * rng.randf_range(0.85, 1.1), lc)
	for k in wood.keys(): lf.erase(k)
	return [_part(wood, T, mat()), _part(lf, T, mat(1.0, 1.0, 2.0))]

static func _dead(rng: RandomNumberGenerator, num: int) -> Array:
	var wood := {}
	var col := Color(0.45, 0.40, 0.34)
	var hgt := 26 + num * 3
	_trunk(wood, rng, int(hgt * 0.7), col)
	for k in 4 + num % 3:
		var y := rng.randf_range(hgt * 0.3, hgt * 0.7); var a := rng.randf() * TAU
		var e := Vector3(cos(a) * rng.randf_range(3, 7), y + rng.randf_range(2, 6), sin(a) * rng.randf_range(3, 7))
		_line(wood, Vector3(0, y, 0), e, 1, col.darkened(0.05), rng)
		_line(wood, e, e + Vector3(cos(a + 0.8) * 2.0, 2.5, sin(a + 0.8) * 2.0), 1, col, rng)
	return [_part(wood, T, mat())]

static func _bush(rng: RandomNumberGenerator, flowers: bool) -> Array:
	var lf := {}
	var lc := _leafcol(rng, Color(0.29, 0.49, 0.2), 0)
	_blob(lf, rng, Vector3(0, 2.6, 0), Vector3(3.8, 2.8, 3.6), lc)
	_blob(lf, rng, Vector3(1.8, 2.0, 1.2), Vector3(2.4, 2.0, 2.4), lc)
	_blob(lf, rng, Vector3(-1.6, 1.8, -1.0), Vector3(2.2, 1.8, 2.2), lc)
	if flowers:
		var fc: Color = [Color(0.95, 0.92, 0.85), Color(0.92, 0.55, 0.7), Color(0.95, 0.82, 0.35)][rng.randi() % 3]
		for k in lf.keys():
			if not lf.has(k + Vector3i(0, 1, 0)) and rng.randf() < 0.22: lf[k] = _j(rng, fc, 0.05)
	return [_part(lf, T, mat(1.0, 1.0, 0.0, 0.02))]

# ---------- Steine (0,25 m / klein 0,125 m) ----------
static func _rock(rng: RandomNumberGenerator, num: int) -> Array:
	var v := {}
	var g: Color = [Color(0.52, 0.51, 0.49), Color(0.47, 0.47, 0.46), Color(0.55, 0.52, 0.47)][(num - 1) % 3]
	var col := func(y: int, q: Vector3) -> Color:
		var c: Color = g.darkened(clampf(-q.y * 0.15, 0.0, 0.15))
		if rng.randf() < 0.15: c = c.darkened(0.12)
		return _j(rng, c, 0.04)
	_blob(v, rng, Vector3(0, 1.5, 0), Vector3(3.2, 2.6, 2.8), col, 0.9)
	_blob(v, rng, Vector3(1.8 * (num % 2 * 2 - 1), 1.2, 1.0), Vector3(2.0, 1.8, 2.2), col, 0.9)
	_blob(v, rng, Vector3(-1.0, 2.6, -0.6), Vector3(1.8, 1.4, 1.6), col, 0.9)
	for k in v.keys():   # Moos oben
		if not v.has(k + Vector3i(0, 1, 0)) and k.y > 2 and rng.randf() < 0.45: v[k] = _j(rng, Color(0.36, 0.48, 0.22), 0.08)
		if k.y < 0: v.erase(k)
	return [_part(v, T, mat())]

## Abgebrochener Ast am Boden (HTML: Äste aufheben, erste Holzquelle ohne Axt)
static func _ast(rng: RandomNumberGenerator) -> Array:
	var v := {}; var c := Color(0.34, 0.26, 0.19)
	_line(v, Vector3(-7, 0, 0), Vector3(7, 0, 2), 1, c, rng); _line(v, Vector3(-6, 0, 1), Vector3(0, 0, 1), 1, c.darkened(0.12), rng)   # dickes Ende
	_line(v, Vector3(0, 0, 1), Vector3(4, 1, 6), 1, c.darkened(0.06), rng); _line(v, Vector3(3, 0, 1), Vector3(6, 1, -3), 1, c.lightened(0.05), rng)
	return [_part(v, 0.07, mat())]

static func _pebble(rng: RandomNumberGenerator, square: bool) -> Array:
	var v := {}
	var g := Color(0.55, 0.54, 0.52) if square else Color(0.6, 0.57, 0.52)
	for x in range(-1, 2):
		for z in range(-1, 2):
			if rng.randf() < 0.7: v[Vector3i(x, 0, z)] = _j(rng, g, 0.08)
	v[Vector3i(0, 0, 0)] = _j(rng, g); if square: v[Vector3i(0, 1, 0)] = _j(rng, g.lightened(0.05))
	return [_part(v, 0.125, mat())]

static func _slab(rng: RandomNumberGenerator, name: String) -> Array:
	var v := {}
	var w := 8 if name.contains("Wide") else (5 if name.contains("Thin") else 4)
	var d := 8 if name.contains("Wide") or name.contains("Thin") else 4
	for x in range(-w / 2, w - w / 2):
		for z in range(-d / 2, d - d / 2):
			if (absi(x) * 2 >= w - 1 and absi(z) * 2 >= d - 1) and not name.contains("Square"): continue   # runde Ecken
			v[Vector3i(x, 0, z)] = _j(rng, Color(0.58, 0.56, 0.52), 0.08)
	return [_part(v, 0.25, mat())]

# ---------- Kleinpflanzen (Würfel 0,0625 m) ----------
const F := 0.0625
static func _flower(v: Dictionary, rng: RandomNumberGenerator, o: Vector3i, hgt: int, petal: Color, heart: Color) -> void:
	for y in hgt: v[o + Vector3i(0, y, 0)] = _j(rng, Color(0.3, 0.5, 0.2))
	if hgt > 3: v[o + Vector3i(1, hgt / 2, 0)] = _j(rng, Color(0.34, 0.55, 0.22))
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]: v[o + Vector3i(0, hgt, 0) + d] = _j(rng, petal, 0.05)
	v[o + Vector3i(0, hgt, 0)] = heart

static func _flowers(rng: RandomNumberGenerator, daisy: bool, group: bool) -> Array:
	var v := {}
	var petal := Color(0.95, 0.94, 0.9) if daisy else Color(0.6, 0.42, 0.82)
	var heart := Color(0.95, 0.78, 0.25) if daisy else Color(0.95, 0.88, 0.6)
	for k in (5 if group else 1):
		var o := Vector3i(rng.randi_range(-5, 5), 0, rng.randi_range(-5, 5)) if k > 0 else Vector3i.ZERO
		_flower(v, rng, o, rng.randi_range(5, 8), petal, heart)
	for k in 6:   # Blätter am Boden
		v[Vector3i(rng.randi_range(-2, 2), 0, rng.randi_range(-2, 2))] = _j(rng, Color(0.32, 0.52, 0.21))
	return [_part(v, F, mat(1.0, 0.5, 1.0, 0.03))]

static func _grass(rng: RandomNumberGenerator, tall: bool, wispy: bool) -> Array:
	var v := {}
	var base := Color(0.4, 0.6, 0.24) if not wispy else Color(0.5, 0.62, 0.3)
	for k in (9 if wispy else 6):
		var o := Vector3i(rng.randi_range(-4, 4), 0, rng.randi_range(-4, 4))
		var hh := rng.randi_range(4, 7) * (2 if tall else 1)
		var dx := rng.randi_range(-1, 1)
		for y in hh: v[o + Vector3i(dx * (y * 2 / hh), y, 0)] = _j(rng, base.darkened(0.25 * (1.0 - float(y) / hh)), 0.05)
	return [_part(v, F, mat(1.0, 0.5, 1.0, 0.04))]   # im Schnee weg

static func _fern(rng: RandomNumberGenerator, big: bool) -> Array:
	var v := {}
	var L := 12 if big else 8
	for k in 7:
		var a := k * TAU / 7.0 + rng.randf_range(-0.2, 0.2)
		for i in L:
			var r := float(i)
			var y := int(r * 0.9 - r * r / float(L) * 0.9)   # Wedel bogen sich nach unten
			var p := Vector3i(roundi(cos(a) * r), y, roundi(sin(a) * r))
			v[p] = _j(rng, Color(0.27, 0.5, 0.2).lightened(0.15 * r / L), 0.06)
			if i % 2 == 0 and i > 1: v[p + Vector3i(roundi(-sin(a)), 0, roundi(cos(a)))] = _j(rng, Color(0.3, 0.54, 0.22), 0.06)
	return [_part(v, F, mat(1.0, 1.0, 0.0, 0.03))]

static func _lowleaf(rng: RandomNumberGenerator, big: bool) -> Array:
	var v := {}
	var r := 7 if big else 5
	for k in 5:
		var c := Vector2(rng.randf_range(-r, r), rng.randf_range(-r, r)) * 0.6
		for x in range(-3, 4):
			for z in range(-3, 4):
				if Vector2(x, z).length() < 3.2: v[Vector3i(int(c.x) + x, 0 if Vector2(x, z).length() > 1.5 else 1, int(c.y) + z)] = _j(rng, Color(0.33, 0.54, 0.22), 0.07)
	return [_part(v, F, mat(1.0, 1.0, 0.0, 0.01))]

static func _clover(rng: RandomNumberGenerator) -> Array:
	var v := {}
	for k in 30:
		var p := Vector3i(rng.randi_range(-5, 5), rng.randi_range(0, 1), rng.randi_range(-5, 5))
		v[p] = _j(rng, Color(0.3, 0.55, 0.22), 0.08)
	for k in 3: v[Vector3i(rng.randi_range(-4, 4), 2, rng.randi_range(-4, 4))] = Color(0.95, 0.93, 0.9)
	return [_part(v, F, mat(1.0, 0.5, 1.0, 0.01))]

static func _mushroom(rng: RandomNumberGenerator, shelf: bool) -> Array:
	var v := {}
	if shelf:   # Schwefelporling: orange Konsolen
		for k in 3:
			for x in range(-3, 4):
				for z in range(0, 4):
					if Vector2(x, z * 1.5).length() < 3.5: v[Vector3i(x, k * 3, z)] = _j(rng, Color(0.95, 0.6, 0.2).lerp(Color(0.98, 0.85, 0.35), z / 4.0), 0.05)
	else:
		for y in 4: v[Vector3i(0, y, 0)] = _j(rng, Color(0.92, 0.9, 0.84))
		for x in range(-2, 3):
			for z in range(-2, 3):
				if absi(x) + absi(z) < 4: v[Vector3i(x, 4, z)] = Color(0.95, 0.95, 0.92) if (x * 3 + z * 5) % 4 == 0 else _j(rng, Color(0.82, 0.2, 0.16), 0.05)
		for x in range(-1, 2):
			for z in range(-1, 2): v[Vector3i(x, 5, z)] = _j(rng, Color(0.85, 0.22, 0.17), 0.05)
	return [_part(v, F, mat())]

static func _petal(rng: RandomNumberGenerator) -> Array:
	var v := {}
	for k in 8: v[Vector3i(rng.randi_range(-3, 3), 0, rng.randi_range(-3, 3))] = _j(rng, Color(0.94, 0.62, 0.74), 0.06)
	return [_part(v, F, mat())]
