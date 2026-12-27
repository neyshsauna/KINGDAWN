extends RefCounted
## Würfelstil (27.12.): wandelt fertige Modelle (gltf/glb-Requisiten: Bank, Fass, Tisch, Karren, Marktstand, Zaun, Möbel …)
## beim Einfügen in Würfel um. Die Oberfläche wird dicht abgetastet, jede getroffene Zelle bekommt die Farbe aus Textur/Material.
## Ergebnis je Netz + Größe zwischengespeichert. Ausgenommen: animierte (Skin), durchsichtige/leuchtende, Shader-Materialien
## und Netze ohne Datei (schon per Skript erzeugt, z. B. Würfel, Gelände, Wasser); Kisten-/Zylinder-/Prisma-Grundformen werden mit umgewandelt.

const S := 0.0625   # Zielgröße eines Würfels in der Welt
const VER := 3      # bei Änderungen am Umwandeln erhöhen → alter Platten-Zwischenspeicher wird nicht mehr benutzt
static var _cache := {}
static var _imgs := {}
static var _mtx := Mutex.new()

static func convert_tree(n: Node) -> void:
	for m in n.find_children("*", "MeshInstance3D", true, false): vox_one(m as MeshInstance3D, n)
	if n is MeshInstance3D: vox_one(n as MeshInstance3D, n)

static func vox_one(mi: MeshInstance3D, root: Node = null) -> void:
	if mi.has_meta("vox") or not ok(mi): return
	var up: Node = mi
	while up != null:   # Burgteile rastert voxelize.gd grob ins Weltraster
		if up.has_meta("novox"): return
		up = up.get_parent()
	mi.set_meta("vox", true)
	var sc := 1.0
	if mi.is_inside_tree(): sc = mi.global_transform.basis.get_scale().x
	elif root != null:
		var t := Transform3D.IDENTITY; var nd: Node = mi
		while nd != null and nd is Node3D:
			t = (nd as Node3D).transform * t
			if nd == root: break
			nd = nd.get_parent()
		sc = t.basis.get_scale().x
	sc = maxf(absf(sc), 0.001)
	if mi.mesh.get_aabb().get_longest_axis_size() * sc > (3.0 if mi.mesh is PrimitiveMesh else 8.0): return   # shortcut: große Flächen (Böden, Wände, Wasser) bleiben – sonst zu viele Würfel/Speicher; eigene Würfelfassung bauen, wenn sie stören
	var b := pow(2.0, round(log(sc) / log(2.0) * 2.0) / 2.0)   # Größen in √2-Stufen bündeln → mehr Wiederverwendung
	var mk: String = mi.mesh.resource_path
	var m := mi.mesh   # Grundformen nach Maß statt nach Objekt: tausende gleiche Bretter/Pfosten teilen sich ein Würfelnetz
	if m is BoxMesh: mk = "B%s" % (m as BoxMesh).size
	elif m is CylinderMesh: mk = "C%s/%s/%s" % [(m as CylinderMesh).top_radius, (m as CylinderMesh).bottom_radius, (m as CylinderMesh).height]
	elif m is PrismMesh: mk = "P%s/%s" % [(m as PrismMesh).size, (m as PrismMesh).left_to_right]
	var mat0: Material = mi.material_override if mi.material_override else m.surface_get_material(0)
	var key := "%s/%s/%s" % [mk, b, _msig(mat0)]
	_mtx.lock(); var hit = _cache.get(key); _mtx.unlock()
	# Platten-Zwischenspeicher: erster Start wandelt um (einige Sekunden), danach nur Laden
	var fk := "user://voxcache/v%d_%s.res" % [VER, key.md5_text()]
	if hit == null and ResourceLoader.exists(fk):
		hit = load(fk)
		_mtx.lock(); _cache[key] = hit; _mtx.unlock()
	if hit == null:
		var t0 := Time.get_ticks_msec()
		hit = _build(mi.mesh, _size(mi.mesh.get_aabb().get_longest_axis_size() * b) / b, mi.material_override)
		if OS.has_environment("VOXLOG"): print("VOXM ", mi.mesh.resource_path if mi.mesh.resource_path != "" else mi.mesh.get_class(), " sc=", b, " ms=", Time.get_ticks_msec() - t0, " n=", _cache.size(), " mem=", OS.get_static_memory_usage() / 1048576)
		_mtx.lock(); _cache[key] = hit; _mtx.unlock()
		if hit is Mesh:
			DirAccess.make_dir_recursive_absolute("user://voxcache"); ResourceSaver.save(hit, fk)
	if hit is Mesh:
		mi.mesh = hit; mi.material_override = null

## stabile Kennung eines Materials über Neustarts (Datei oder Farbe + Textur)
static func _msig(m: Material) -> String:
	if m == null: return "-"
	if m.resource_path != "": return m.resource_path
	if m is BaseMaterial3D:
		var bm := m as BaseMaterial3D
		return "%s|%s" % [bm.albedo_color.to_html(), bm.albedo_texture.resource_path if bm.albedo_texture else ""]
	return str(m.get_rid().get_id())

## Würfelgröße nach Größe des Teils: Kleinkram fein, große Teile gröber (spart Dreiecke/Speicher; Häuser/Burg sind 0,25 m)
static func _size(L: float) -> float:
	return S if L < 1.2 else (S * 2.0 if L < 3.0 else S * 4.0)

static func ok(mi: MeshInstance3D) -> bool:
	var m := mi.mesh
	if m == null or mi.skin != null or mi.get_parent() is Skeleton3D: return false
	var prim := m is BoxMesh or m is CylinderMesh or m is PrismMesh   # Grundformen aus Pieces/Castle (Bretter, Pfosten, Stoffe)
	if not prim and (m is PrimitiveMesh or m.resource_path == ""): return false
	if m.get_surface_count() == 0: return false
	for s in m.get_surface_count():
		var mat: Material = mi.material_override if mi.material_override else m.surface_get_material(s)
		if mat is ShaderMaterial: return false
		if mat is BaseMaterial3D:
			var bm := mat as BaseMaterial3D
			if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS or bm.emission_enabled: return false   # Ausschnitt-Alpha (Blätter, Bretterlücken) geht
	return true

static func _img(t: Texture2D) -> Image:
	if t == null: return null
	_mtx.lock(); var im = _imgs.get(t); _mtx.unlock()
	if im == null:
		im = t.get_image()
		if im:
			im = im.duplicate()
			if im.is_compressed(): im.decompress()
			if im.get_width() > 256: im.resize(256, maxi(1, im.get_height() * 256 / im.get_width()), Image.INTERPOLATE_BILINEAR)
		_mtx.lock(); _imgs[t] = im if im else false; _mtx.unlock()
	return im if im is Image else null

static func _build(mesh: Mesh, s: float, over: Material) -> Variant:
	var acc := {}   # Zelle → [r, g, b, n]
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var vt: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if vt.is_empty(): continue
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var vc: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var mat: Material = over if over else mesh.surface_get_material(si)
		var base := Color.WHITE; var im: Image = null
		if mat is BaseMaterial3D:
			base = (mat as BaseMaterial3D).albedo_color; im = _img((mat as BaseMaterial3D).albedo_texture)
		var tri := ix.size() / 3 if not ix.is_empty() else vt.size() / 3
		for t in tri:
			var i0 := ix[t * 3] if not ix.is_empty() else t * 3
			var i1 := ix[t * 3 + 1] if not ix.is_empty() else t * 3 + 1
			var i2 := ix[t * 3 + 2] if not ix.is_empty() else t * 3 + 2
			var a := vt[i0]; var b := vt[i1]; var c := vt[i2]
			var n := clampi(int(ceil(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / (s * 0.5))), 1, 160)
			if acc.size() > 20000: break
			for u in n + 1:
				for w in n + 1 - u:
					var fu := float(u) / n; var fw := float(w) / n
					var p := a + (b - a) * fu + (c - a) * fw
					var col := base
					if im and not uv.is_empty():
						var q := uv[i0] + (uv[i1] - uv[i0]) * fu + (uv[i2] - uv[i0]) * fw
						var px := im.get_pixel(posmod(int(q.x * im.get_width()), im.get_width()), posmod(int(q.y * im.get_height()), im.get_height()))
						if px.a < 0.5: continue   # ausgeschnittene Stelle
						col = Color(col.r * px.r, col.g * px.g, col.b * px.b)
					if not vc.is_empty():
						var cv := vc[i0].lerp(vc[i1], fu).lerp(vc[i2], fw)
						col = Color(col.r * cv.r, col.g * cv.g, col.b * cv.b)
					var k := Vector3i(floori(p.x / s), floori(p.y / s), floori(p.z / s))
					var e = acc.get(k)
					if e == null: acc[k] = [col.r, col.g, col.b, 1.0]
					else: e[0] += col.r; e[1] += col.g; e[2] += col.b; e[3] += 1.0
	if acc.is_empty() or acc.size() > 20000: return false
	var v := {}
	for k in acc:
		var e: Array = acc[k]
		v[k] = Color(e[0] / e[3], e[1] / e[3], e[2] / e[3])
	var out := Vox.mesh_from(v, s, Vox.mat())
	out.set_meta("vox", true)
	return out
