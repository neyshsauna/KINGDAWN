extends RefCounted
class_name Biome
## Biome wie in der HTML-Fassung (BIO/bioK): grünes Startland in der Mitte, darum vier große Viertel –
## Grasland, Schneeland, Wüste, Dschungel. Hängt nur von Startzahl und Weltgröße ab, nie von geebneten Stellen.
## Nur neue Welten (Geländeversion 3); alte Spielstände und die feste Welt (Saatwert 0) haben keine Biome.

enum {GRAS, SCHNEE, WUESTE, DSCHUNGEL}
const NM := ["Grasland", "Schneeland", "Wüste", "Dschungel"]
static var an := false
static var _hw := 256.0
static var _ban: Array = []
static var _n := FastNoiseLite.new()

static func setup(startzahl: int, size: float, on: bool) -> void:
	an = on; _hw = size * 0.5
	if not on: return
	var r := RandomNumberGenerator.new(); r.seed = startzahl * 17 + 39
	var dreh := r.randf() * TAU
	var reihe: Array = [[0, 2, 1], [2, 0, 1]][r.randi() % 2]   # welche Seite Schnee, Wüste und Dschungel bekommen (HTML BPM)
	_ban = [PI + dreh]
	for i in reihe: _ban.append([-PI / 2, 0.0, PI / 2][i] + dreh)
	_n.seed = startzahl + 77; _n.frequency = 0.022 * 134.0 / _hw; _n.fractal_octaves = 3   # Grenzen wachsen mit der Welt mit

## Anteile [Gras, Schnee, Wüste, Dschungel], zusammen 1
static func anteile(x: float, z: float) -> Array:
	if not an: return [1.0, 0.0, 0.0, 0.0]
	var d := Vector2(x, z).length()
	var t := smoothstep(22.0 * _hw / 134.0, 64.0 * _hw / 134.0, d + _n.get_noise_2d(x + 700.0, z + 300.0) * 20.0 * _hw / 134.0)
	var a := atan2(z, x) + _n.get_noise_2d(x, z) * 0.9
	var w := []; var s := 0.0
	for b in _ban: w.append(pow(maxf(0.0, cos(a - b)), 3.0)); s += w[-1]
	for i in 4: w[i] = w[i] / maxf(s, 0.0001) * t
	w[0] += 1.0 - t
	return w

static func k(x: float, z: float) -> int:
	if not an: return GRAS
	var w := anteile(x, z); var b := 0
	for i in range(1, 4): if w[i] > w[b]: b = i
	return b
static func bei(p: Vector3) -> int: return k(p.x, p.z)
## Wüste und Dschungel: kein Schnee, kein Herbst
static func heiss(p: Vector3) -> bool: return an and k(p.x, p.z) >= WUESTE

## Boden-Shader um die Biome-Farben ergänzen (ohne die Datei zu ändern) und die Karte (1 Punkt = 4 m) mitgeben
static func boden(m: ShaderMaterial, size: float) -> bool:
	if not an: return true
	var c := m.shader.code
	var a := "void vertex(){"; var b := "	float snow = season_snow *"
	if not c.contains(a) or not c.contains(b):
		push_error("Biome: Boden-Shader hat sich geändert, Einhängestelle fehlt"); return false
	c = c.replace(a, "#include \"res://shaders/biome.gdshaderinc\"\n" + a)
	c = c.replace(b, "	vec3 bio = biome_w(cell.xz * VX + VX * 0.5, world_size, bj, n2);\n	base = biome_boden(base, bio, top, road > 0.5, sand > 0.5, steep > 0.5, !top && (info.x > 1.01 || info.y > 1.0), bj, pj, info.y, n);\n	float snow = max(max(bio.r, top && road < 0.5 ? biome_staub(cell.xz * VX + VX * 0.5, world_size, pj, n) : 0.0), season_snow * (1.0 - bio.g) * (1.0 - bio.b)) *")
	var sh := Shader.new(); sh.code = c; m.shader = sh
	var g := int(size / 4.0); var im := Image.create(g, g, false, Image.FORMAT_RGB8)
	for j in g:
		for i in g:
			var w := anteile((i + 0.5) * 4.0 - size * 0.5, (j + 0.5) * 4.0 - size * 0.5)
			im.set_pixel(i, j, Color(w[1], w[2], w[3]))
	m.set_shader_parameter("biome_map", ImageTexture.create_from_image(im)); m.set_shader_parameter("world_size", size)
	return true

# ---------- Pflanzen der Biome (Würfel 0,25 m, per Skript, keine fremden Assets) ----------
static var _warm := {}
## Laub/Holz ohne Jahreszeit (Wüste, Dschungel): derselbe Shader, aber Schnee/Herbst/Frühling fest auf 0
static func _mat(leaf: float, sway := 0.04) -> ShaderMaterial:
	if not _warm.has(leaf):
		var m: ShaderMaterial = Vox.mat(leaf, 0.0, 0.0, sway).duplicate(); var sh := Shader.new(); var c := m.shader.code
		for s in ["season_snow", "season_autumn", "season_spring"]: c = c.replace("global uniform float %s;" % s, "const float %s = 0.0;" % s)
		sh.code = c; m.shader = sh; _warm[leaf] = m
	return _warm[leaf]

static func teile(path: String) -> Array:
	var name := path.get_file().get_basename(); var num := int(name.get_slice("_", 1))
	var r := RandomNumberGenerator.new(); r.seed = hash(name) + 7
	if name.begins_with("SnowPine"): return _schneetanne(r, num)
	if name.begins_with("PalmTree"): return _palme(r, num)
	if name.begins_with("JungleTree"): return _urwald(r, num)
	if name.begins_with("Cactus"): return _kaktus(r, num)
	if name.contains("Rock_Medium"): return _fels(r, int(name.get_slice("_", 2)), name.begins_with("Snow"))
	return []

static func _schneetanne(r: RandomNumberGenerator, num: int) -> Array:
	var wood := {}; var lf := {}; var hgt: int = [0, 28, 34, 40][num]; var r0: float = [0, 7.5, 9.0, 9.5][num]
	Vox._trunk(wood, r, int(hgt * 0.75), Color(0.33, 0.24, 0.18))
	var y0 := maxi(11, int(hgt * 0.3))   # Äste über Kopfhöhe (wie Vox._pine)
	for y in range(y0, hgt + 1):
		var t := float(y - y0) / float(hgt - y0); var tier := fmod(float(y - y0), 5.0) / 5.0
		var rad: float = r0 * (1.0 - t) * (1.0 - tier * 0.45) + 0.8
		for x in range(-ceili(rad), ceili(rad) + 1):
			for z in range(-ceili(rad), ceili(rad) + 1):
				if Vector2(x, z).length() < rad + r.randf_range(-0.7, 0.3): lf[Vector3i(x, y, z)] = Color(0.21, 0.37, 0.28).darkened(0.12 * tier)
	for k in lf.keys():   # Schnee liegt auf allem, worüber keine Nadeln sind
		if not lf.has(k + Vector3i(0, 1, 0)): lf[k] = Color(0.82, 0.85, 0.89)
		elif not lf.has(k + Vector3i(0, 2, 0)) and r.randf() < 0.35: lf[k] = Color(0.72, 0.77, 0.82)
	for k in wood.keys(): lf.erase(k)
	return [Vox._part(wood, Vox.T, Vox.mat()), Vox._part(lf, Vox.T, Vox.mat(1.0, 0.0, 0.0, 0.025))]

## Felsen: Sandstein mit Schichten (Wüste) oder grau mit Schneehaube (Schneeland) – ohne Moos
static func _fels(r: RandomNumberGenerator, num: int, schnee: bool) -> Array:
	var v := {}
	var col := func(y: int, _q: Vector3) -> Color:
		if schnee: return Vox._j(r, Color(0.50, 0.52, 0.55), 0.05)
		return Vox._j(r, [Color(0.76, 0.57, 0.38), Color(0.68, 0.48, 0.32), Color(0.80, 0.64, 0.44)][absi(y + num) % 3], 0.03)
	Vox._blob(v, r, Vector3(0, 1.5, 0), Vector3(3.2, 2.6, 2.8), col, 0.9)
	Vox._blob(v, r, Vector3(1.8 * (num % 2 * 2 - 1), 1.2, 1.0), Vector3(2.0, 1.8, 2.2), col, 0.9)
	Vox._blob(v, r, Vector3(-1.0, 2.6, -0.6), Vector3(1.8, 1.4 + num * 0.3, 1.6), col, 0.9)
	for k in v.keys():
		if k.y < 0: v.erase(k)
		elif schnee and not v.has(k + Vector3i(0, 1, 0)): v[k] = Color(0.82, 0.85, 0.89)
	return [Vox._part(v, Vox.T, Vox.mat() if schnee else _mat(0.0))]

## Kakteen (Wüste, Besitzer 27.12.): 1–3 Säulenkaktus mit Armen, 4–5 kleiner Kugelkaktus. Rippen hell/dunkel, Stacheln, manchmal Blüte.
static func _kaktus(r: RandomNumberGenerator, num: int) -> Array:
	var v := {}
	var gr: Color = [Color(0.30, 0.47, 0.25), Color(0.25, 0.41, 0.21), Color(0.35, 0.52, 0.28)][num % 3]
	var rib := func(x: int, z: int, y: int) -> Color:
		var c: Color = gr.darkened(0.14) if (x + z) % 2 == 0 else gr
		return c.lerp(Color(0.78, 0.8, 0.55), 0.45) if (x * 7 + y * 5 + z * 3) % 13 == 0 else c   # Stacheln: nur leicht heller, sonst wirken sie wie weiße Flecken
	if num >= 4:   # Kugelkaktus
		var rad := 1.6 if num == 4 else 2.2
		for x in range(-3, 3):
			for z in range(-3, 3):
				for y in range(0, 5):
					if Vector3(x + 0.5, (y + 0.5) * 1.1, z + 0.5).length() < rad + 0.6 and y < rad * 1.6: v[Vector3i(x, y, z)] = rib.call(x, z, y)
		if r.randf() < 0.6:
			var ty := 0
			for k in v.keys(): ty = maxi(ty, k.y)
			for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]: v[Vector3i(d.x, ty + 1, d.y)] = Color(0.92, 0.45, 0.6) if num == 4 else Color(0.96, 0.82, 0.3)
		return [Vox._part(v, Vox.T, _mat(0.0, 0.0))]
	var hgt: int = [0, 11, 15, 19][num]
	for y in range(-1, hgt):   # Stamm 2×2, oben abgerundet
		for x in [-1, 0]:
			for z in [-1, 0]:
				if y == hgt - 1 and (x + z) != -1: continue
				v[Vector3i(x, y, z)] = rib.call(x, z, y)
	var arms: int = [0, 1, 2, 2][num]
	var used := []
	for i in arms:   # Arme: zur Seite, dann nach oben
		var side: int = r.randi() % 4
		while side in used: side = (side + 1) % 4
		used.append(side)
		var d: Vector2i = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][side]
		var y0 := r.randi_range(int(hgt * 0.35), int(hgt * 0.55)); var out := 2; var up := r.randi_range(3, int(hgt * 0.45))
		var base := Vector2i(0 if d.x > 0 else -1, 0 if d.y > 0 else -1)
		for k in range(1, out + 2):
			for t in [0, 1]:
				var q: Vector2i = base + d * k + (Vector2i(0, t) if d.x != 0 else Vector2i(t, 0))
				v[Vector3i(q.x, y0, q.y)] = rib.call(q.x, q.y, y0); v[Vector3i(q.x, y0 + 1, q.y)] = rib.call(q.x, q.y, y0 + 1)
		var tip := base + d * (out + 1)
		for y in range(y0 + 1, y0 + up):
			for t in [0, 1]:
				var q: Vector2i = tip - d * t
				if y == y0 + up - 1 and t == 1: continue
				v[Vector3i(q.x, y, q.y)] = rib.call(q.x, q.y, y)
	if r.randf() < 0.3:   # Blüte oben
		v[Vector3i(-1, hgt, -1)] = Color(0.95, 0.92, 0.85); v[Vector3i(0, hgt, 0)] = Color(0.95, 0.75, 0.3)
	return [Vox._part(v, Vox.T, _mat(0.0, 0.0))]

static func _palme(r: RandomNumberGenerator, num: int) -> Array:
	var wood := {}; var lf := {}; var hgt: int = [0, 20, 25, 30][num]; var a := r.randf() * TAU
	var p := Vector3.ZERO; var neig := r.randf_range(2.5, 5.5)
	for y in range(-1, hgt):   # leicht gebogener, geringelter Stamm
		var t := maxf(0.0, float(y) / hgt); p = Vector3(cos(a) * neig * t * t, y, sin(a) * neig * t * t)
		var c := Color(0.55, 0.42, 0.27) if y % 3 != 0 else Color(0.43, 0.32, 0.20)
		for dx in 2:
			for dz in 2: wood[Vector3i(roundi(p.x) + dx - 1, y, roundi(p.z) + dz - 1)] = c
	var kopf := Vector3(roundf(p.x), hgt, roundf(p.z)); var n := 9
	for k in n:   # Wedel: steigen kurz an und hängen dann über, außen schmal
		var b := k * TAU / n + r.randf_range(-0.12, 0.12); var dir := Vector3(cos(b), 0, sin(b)); var q := Vector3(-dir.z, 0, dir.x)
		var L := r.randf_range(9.5, 12.0); var hoch := r.randf_range(1.6, 3.0)
		var gr := Color(0.36, 0.55, 0.20) if k % 2 == 0 else Color(0.30, 0.48, 0.18)
		for i in int(L * 2.0):
			var s := i * 0.5; var t := s / L
			var m := kopf + dir * s + Vector3(0, hoch * sin(t * PI * 0.8) - t * t * 7.0, 0)
			var br := 1.6 * sin(clampf(t * 1.15 + 0.12, 0.0, 1.0) * PI)
			var w := -br
			while w <= br:
				var c := m + q * w - Vector3(0, absf(w) * 0.6, 0)
				lf[Vector3i(floori(c.x), floori(c.y), floori(c.z))] = gr.darkened(0.12) if absf(w) < 0.5 else gr
				w += 0.5
	for k in 4: wood[Vector3i(int(kopf.x) + [1, -2, 0, -1][k], hgt - 1, int(kopf.z) + [0, -1, 1, -2][k])] = Color(0.36, 0.22, 0.12)   # Kokosnüsse
	for k in wood.keys(): lf.erase(k)
	return [Vox._part(wood, Vox.T, _mat(0.0)), Vox._part(lf, Vox.T, _mat(1.0, 0.05))]

static func _urwald(r: RandomNumberGenerator, num: int) -> Array:
	var wood := {}; var lf := {}; var hgt: int = [0, 44, 50, 38][num]; var rinde := Color(0.38, 0.30, 0.22)
	for y in range(-1, hgt - 5):
		for x in 3:
			for z in 3: wood[Vector3i(x - 1, y, z - 1)] = Vox._j(r, rinde, 0.05)
	for k in 5:   # Brettwurzeln
		var b := k * TAU / 5 + r.randf_range(-0.3, 0.3)
		for i in 5:
			for y in range(-1, 6 - i): wood[Vector3i(roundi(cos(b) * (i + 1.5)), y, roundi(sin(b) * (i + 1.5)))] = rinde.darkened(0.1)
	var gr: Color = [Color(0.16, 0.36, 0.13), Color(0.19, 0.40, 0.14), Color(0.14, 0.33, 0.15)][num - 1]
	var lc := Vox._leafcol(r, gr, 0.0)
	Vox._blob(lf, r, Vector3(0, hgt - 4, 0), Vector3(11, 4.5, 11), lc, 0.9)
	for k in 5:   # Schirme in verschiedenen Höhen, an Ästen
		var b := k * TAU / 5 + r.randf_range(-0.4, 0.4); var e := Vector3(cos(b) * 8.0, hgt * r.randf_range(0.55, 0.85), sin(b) * 8.0)
		Vox._line(wood, Vector3(0, e.y - 4.0, 0), e, 1, rinde, r)
		Vox._blob(lf, r, e + Vector3(0, 1.5, 0), Vector3(5.5, 2.6, 5.5), lc, 0.9)
	for k in lf.keys():   # Lianen
		if not lf.has(k - Vector3i(0, 1, 0)) and r.randf() < 0.022:
			for i in r.randi_range(4, 12): lf[k - Vector3i(0, i + 1, 0)] = gr.darkened(0.2)
	for k in wood.keys(): lf.erase(k)
	return [Vox._part(wood, Vox.T, _mat(0.0)), Vox._part(lf, Vox.T, _mat(1.0, 0.03))]
