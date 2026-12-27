extends RefCounted
## Würfelstil (26.12.): wandelt Bauteile aus Grundformen (BoxMesh/CylinderMesh – Mauern, Türme, Torhäuser, Bergfried, Palisaden)
## in Würfel um. Gerastert wird im Raster des Eltern-Knotens (ungedreht → Weltraster, 0,25 m), schräge Mauern werden dadurch
## zu Treppenkanten wie in Minecraft. Teile, die sich bewegen oder umgefärbt werden (Namen in KEEP), bleiben unverändert.
## Würfel tief unter dem Gelände werden weggelassen.

const S := 0.25
const KEEP := ["Tor", "Tuch", "Fluegel", "Rauch"]
static var _cols := {}

static func run(world, root: Node3D, nodes: Array) -> void:
	var teile: Array = []   # [Quader?, halbe Maße, Radius unten/oben, halbe Höhe, Lage, Farbe, Stein?]
	for n in nodes:
		if n is Node3D and is_instance_valid(n): _walk(n as Node3D, (n as Node3D).transform, teile)
	if teile.is_empty(): return
	var vk := Volk.von(root)
	if vk != "":
		for t in teile: if t[8] != "": t[5] = Volk.mauer(vk, t[8], t[5])
	# Boden im 1-m-Raster festhalten (der Hintergrund-Faden darf die Welt nicht fragen)
	var gx: Transform3D = root.global_transform; var boden := {}; var r := 0.0
	for t in teile:
		var ab: AABB = t[4] * AABB(-t[1], t[1] * 2.0)
		r = maxf(r, Vector2(maxf(absf(ab.position.x), absf(ab.end.x)), maxf(absf(ab.position.z), absf(ab.end.z))).length())
		for i in range(floori(ab.position.x) - 1, ceili(ab.end.x) + 1):
			for k in range(floori(ab.position.z) - 1, ceili(ab.end.z) + 1):
				if boden.has(Vector2i(i, k)): continue
				var wp := gx * Vector3(i + 0.5, 0, k + 0.5)
				boden[Vector2i(i, k)] = world.h(wp.x, wp.z) - gx.origin.y
	# Schräg stehende Mauern bekommen ein eigenes, mitgedrehtes Raster (sonst Treppenkanten → senkrechte Streifen, sieht billig aus)
	var gruppen := {}   # Grad (0 = Weltraster) → Teile
	for t in teile:
		var g := 0
		if t[0]:
			var xa: Vector3 = (t[4] as Transform3D).basis.x
			var am := fposmod(atan2(-xa.z, xa.x), PI * 0.5)
			if am > 0.03 and am < PI * 0.5 - 0.03: g = roundi(rad_to_deg(am))
		if not gruppen.has(g): gruppen[g] = []
		var rot := Basis(Vector3.UP, deg_to_rad(g))
		var tt: Array = t.duplicate(); tt[4] = Transform3D(rot.inverse(), Vector3.ZERO) * (t[4] as Transform3D)
		gruppen[g].append(tt)
	var mis := []; var lst := []
	for g in gruppen:
		var mi := MeshInstance3D.new(); mi.name = "Wuerfel" if g == 0 else "Wuerfel%d" % g; mi.set_meta("nomerge", true)
		mi.rotation.y = deg_to_rad(g); root.add_child(mi); mis.append(mi); lst.append([g, gruppen[g]])
	Nah.add(mis, _netz.bind(lst, boden, Vox.mat()), r)

## Läuft im Hintergrund-Faden (nah.gd): nur feste Daten, keine Knoten
static func _netz(lst: Array, boden: Dictionary, mat: Material) -> Array:
	var out := []
	for e in lst: out.append(_netz1(e[1], deg_to_rad(e[0]), boden, mat))
	return out

static func _netz1(teile: Array, a: float, boden: Dictionary, mat: Material) -> Mesh:
	var v := {}; var tief := {}
	var rot := Basis(Vector3.UP, a)
	for t in teile: _raster(t, v)
	for k in v.keys():   # unter dem Boden weg (nur unsichtbare Füllung); tiefster Boden der Nachbarfelder, sonst Lücken am Hang
		var wp := rot * (Vector3(k) + Vector3(0.5, 0.5, 0.5))   # Lage im Raster des Orts (gedrehtes Raster zurückdrehen)
		var c := Vector2i(floori(wp.x * S), floori(wp.z * S))
		if not tief.has(c):
			var y := INF
			for dx in range(-1, 2):
				for dz in range(-1, 2): y = minf(y, float(boden.get(c + Vector2i(dx, dz), y)))
			tief[c] = y
		if (k.y + 1) * S < float(tief[c]) - 0.75: v.erase(k)
	return Vox.mesh_from(v, S, mat)

static func _walk(n: Node3D, t: Transform3D, teile: Array) -> void:
	if String(n.name) in KEEP: return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		if mi.mesh is BoxMesh or mi.mesh is CylinderMesh:
			var ce: Array = _color(mi); var half: Vector3; var rb := 0.0; var rt := 0.0; var hh := 0.0
			if mi.mesh is BoxMesh: half = (mi.mesh as BoxMesh).size * 0.5
			else:
				var cm := mi.mesh as CylinderMesh
				rb = cm.bottom_radius; rt = cm.top_radius; hh = cm.height * 0.5
				half = Vector3(maxf(rb, rt), hh, maxf(rb, rt))
			# dünne Teile (Schießscharten, Gitterstäbe) mindestens einen Würfel dick
			var sc := t.basis.get_scale()
			var mn := Vector3(S * 0.51 / maxf(sc.x, 0.001), S * 0.51 / maxf(sc.y, 0.001), S * 0.51 / maxf(sc.z, 0.001))
			half = Vector3(maxf(half.x, mn.x), maxf(half.y, mn.y), maxf(half.z, mn.z))
			teile.append([mi.mesh is BoxMesh, half, Vector2(rb, rt), hh, t, ce[0], ce[1], mn.x, ce[2]])
			mi.mesh = null
	for c in n.get_children():
		if c is Node3D: _walk(c as Node3D, t * (c as Node3D).transform, teile)

static func _color(mi: MeshInstance3D) -> Array:
	var m: Material = mi.material_override if mi.material_override else mi.mesh.surface_get_material(0)
	if m == null: return [Color(0.6, 0.6, 0.6), false, ""]
	if _cols.has(m): return _cols[m]
	var c := Color(0.6, 0.6, 0.6); var stone := false; var art := ""
	if m is BaseMaterial3D:
		var bm := m as BaseMaterial3D
		c = bm.albedo_color
		if bm.albedo_texture:
			var im := bm.albedo_texture.get_image()
			if im:
				im = im.duplicate(); im.decompress(); im.resize(1, 1, Image.INTERPOLATE_LANCZOS)
				var a := im.get_pixel(0, 0); c = Color(c.r * a.r, c.g * a.g, c.b * a.b)
			var p := bm.albedo_texture.resource_path
			if p.contains("roof"): art = "dach"
			stone = p.contains("Brick") or p.contains("Rock") or p.contains("Stone") or p.contains("masonry")
	elif m is ShaderMaterial:
		var sc = (m as ShaderMaterial).get_shader_parameter("col")
		if sc is Color: c = sc
	if stone: c = c.lerp(Color(c.v, c.v, c.v) * Color(0.97, 0.97, 0.96), 0.72)   # Bruchstein grau mit einem Hauch Wärme (vorher sandfarben, wirkte billig)
	_cols[m] = [c, stone, "stein" if stone else art]
	return _cols[m]

static func _raster(e: Array, v: Dictionary) -> void:
	var box: bool = e[0]; var half: Vector3 = e[1]; var rb: float = e[2].x; var rt: float = e[2].y; var hh: float = e[3]
	var t: Transform3D = e[4]; var col: Color = e[5]; var stone: bool = e[6]; var mnx: float = e[7]
	var inv := t.affine_inverse()
	var ab := t * AABB(-half, half * 2.0)
	for i in range(floori(ab.position.x / S), ceili(ab.end.x / S)):
		for k in range(floori(ab.position.z / S), ceili(ab.end.z / S)):
			for j in range(floori(ab.position.y / S), ceili(ab.end.y / S)):
				var q := inv * (Vector3(i + 0.5, j + 0.5, k + 0.5) * S)
				if box:
					if absf(q.x) > half.x or absf(q.y) > half.y or absf(q.z) > half.z: continue
				else:
					if absf(q.y) > half.y: continue
					var r := lerpf(rb, rt, clampf((q.y + hh) / maxf(hh * 2.0, 0.001), 0.0, 1.0))
					if Vector2(q.x, q.z).length() > maxf(r, mnx): continue
				var c := col
				var hsh := absi((i * 73856093) ^ (j * 19349663) ^ (k * 83492791))
				var jt := 1.0 + (float(hsh % 1000) / 1000.0 - 0.5) * 0.12
				if stone:   # Mauerwerk: Quader 2–3 Würfel lang im Verband, jeder Stein mit eigenem Ton, unten Sockel mit Moos
					v[Vector3i(i, j, k)] = _quader(c, i, j, k, q, box, j - floori(ab.position.y / S))
					continue
				v[Vector3i(i, j, k)] = Color(c.r * jt, c.g * jt, c.b * jt)

## Ein Würfel Mauerwerk: Quader 3–4 Würfel lang und 2 Würfel hoch (75–100 × 50 cm) im Verband. Jeder Quader hat einen
## eigenen, ruhigen Ton; Lager- und Stoßfuge (unterste Reihe, erste Spalte des Quaders) sind dunkler → Steine lesbar.
const TONE := [Color(1, 1, 1), Color(0.95, 0.95, 0.95), Color(1.05, 1.04, 1.02), Color(0.98, 0.96, 0.92), Color(0.94, 0.96, 0.99)]
static func _quader(c: Color, i: int, j: int, k: int, q: Vector3, box: bool, row_up: int) -> Color:
	var u: int = i + k if box else roundi(atan2(q.z, q.x) * maxf(Vector2(q.x, q.z).length(), 0.5) / S)
	var lage := floori(j / 2.0)
	var rh := absi(lage * 2654435761) % 997
	var L := 3 + rh % 2
	var off := rh % L
	var sid := floori(float(u + off) / L)
	var sh := absi((sid * 374761393) ^ (lage * 668265263)) % 1000
	var t: Color = TONE[sh % TONE.size()]
	var f := 1.0
	if posmod(j, 2) == 0: f *= 0.9           # Lagerfuge
	if posmod(u + off, L) == 0: f *= 0.87    # Stoßfuge
	var col := Color(c.r * t.r * f, c.g * t.g * f, c.b * t.b * f)
	if row_up < 3:                           # Sockel: dunkler, hier und da Moos
		col = col * 0.88
		if sh % 4 == 0: col = col.lerp(Color(0.33, 0.4, 0.22), 0.28 - row_up * 0.08)
	return Color(col.r, col.g, col.b)
