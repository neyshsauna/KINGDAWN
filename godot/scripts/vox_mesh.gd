extends RefCounted
## Würfelstil (27.12.): wandelt fertige Modelle (gltf/glb-Requisiten: Bank, Fass, Tisch, Karren, Marktstand, Zaun, Möbel …)
## beim Einfügen in Würfel um. Die Oberfläche wird dicht abgetastet, jede getroffene Zelle bekommt die Farbe aus Textur/Material.
## Ergebnis je Netz + Größe zwischengespeichert. Ausgenommen: animierte (Skin), durchsichtige/leuchtende, Shader-Materialien
## und Netze ohne Datei (schon per Skript erzeugt, z. B. Würfel, Gelände, Wasser); Kisten-/Zylinder-/Prisma-Grundformen werden mit umgewandelt.

const S := 0.0625   # Zielgröße eines Würfels in der Welt
const VER := 5      # bei Änderungen am Umwandeln erhöhen → alter Platten-Zwischenspeicher wird nicht mehr benutzt
static var _cache := {}
static var _imgs := {}
static var _mtx := Mutex.new()

## Nach dem Weltaufbau: Teile, die nur noch dieser Speicher hält, freigeben (kommen bei Bedarf schnell von der Platte zurück)
static func aufraeumen() -> void:
	_mtx.lock()
	for k in _cache.keys():
		if _cache[k] is Mesh and (_cache[k] as Mesh).get_reference_count() <= 1: _cache.erase(k)
	_imgs.clear(); _mtx.unlock()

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
	if mi.mesh.get_aabb().get_longest_axis_size() * sc > (3.0 if mi.mesh is PrimitiveMesh else (14.0 if _skinned(mi) else 8.0)): return   # shortcut: große Flächen (Böden, Wände, Wasser) bleiben – sonst zu viele Würfel/Speicher; eigene Würfelfassung bauen, wenn sie stören
	var b := pow(2.0, round(log(sc) / log(2.0) * 2.0) / 2.0)   # Größen in √2-Stufen bündeln → mehr Wiederverwendung
	var mk: String = mi.mesh.resource_path
	var m := mi.mesh   # Grundformen nach Maß statt nach Objekt: tausende gleiche Bretter/Pfosten teilen sich ein Würfelnetz
	if m is BoxMesh: mk = "B%s" % (m as BoxMesh).size
	elif m is CylinderMesh: mk = "C%s/%s/%s" % [(m as CylinderMesh).top_radius, (m as CylinderMesh).bottom_radius, (m as CylinderMesh).height]
	elif m is PrismMesh: mk = "P%s/%s" % [(m as PrismMesh).size, (m as PrismMesh).left_to_right]
	elif m is SphereMesh: mk = "S%s/%s/%s" % [(m as SphereMesh).radius, (m as SphereMesh).height, (m as SphereMesh).is_hemisphere]
	elif m is CapsuleMesh: mk = "K%s/%s" % [(m as CapsuleMesh).radius, (m as CapsuleMesh).height]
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
		var sz := _size(mi.mesh.get_aabb().get_longest_axis_size() * b)
		var sl := (minf(sz, S * 2.0) if _skinned(mi) else sz) / b
		for tries in 3:   # zu viele Würfel → gröber noch einmal
			hit = _build_skin(mi.mesh, sl, mi.material_override) if _skinned(mi) else _build(mi.mesh, sl, mi.material_override)
			if hit is Mesh: break
			sl *= 2.0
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

static func _skinned(mi: MeshInstance3D) -> bool:
	return mi.mesh is ArrayMesh and mi.mesh.get_surface_count() > 0 and ((mi.mesh as ArrayMesh).surface_get_format(0) & Mesh.ARRAY_FORMAT_BONES) != 0

## Würfelnetz für ein Netz, das in einer MultiMesh mit Größe sc steht (Feldpflanzen usw.); null = nicht umwandelbar
static func mesh_for(m: Mesh, sc: float) -> Mesh:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.scale = Vector3.ONE * sc
	var holder := Node3D.new(); holder.add_child(mi)
	vox_one(mi, holder)
	var out: Mesh = mi.mesh if mi.mesh != m else null
	holder.free()
	return out

static func ok(mi: MeshInstance3D) -> bool:
	var m := mi.mesh
	if m == null: return false
	if _skinned(mi): return m.resource_path != "" and not (m is PrimitiveMesh) and not m.resource_path.contains("assets/pk/")   # Tiere usw.: Würfel fest an ihren Knochen (Menschen macht vox_char.gd)
	var prim := m is BoxMesh or m is CylinderMesh or m is PrismMesh or m is SphereMesh or m is CapsuleMesh   # Grundformen aus Pieces/Castle (Bretter, Pfosten, Stoffe)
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
	out.set_meta("vox", true); out.resource_name = mesh.resource_path.get_file().get_basename() if mesh.resource_path != "" else mesh.get_class()
	return out

## Animierte Modelle (Tiere): jede Würfelzelle hängt fest am stärksten Knochen ihrer Stelle; Flächen zwischen
## verschiedenen Knochen bleiben stehen (keine Löcher an Gelenken). Die Skin-Zuordnung des Originals bleibt gültig.
static func _build_skin(mesh: Mesh, s: float, over: Material) -> Variant:
	var acc := {}   # Zelle → {bone: [r, g, b, n]}
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var vt: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if vt.is_empty() or arr[Mesh.ARRAY_BONES] == null: continue
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]; var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var nw := bo.size() / vt.size()
		var top := PackedInt32Array(); top.resize(vt.size())   # stärkster Knochen je Eckpunkt
		for vi in vt.size():
			var bi := 0; var bw := -1.0
			for j in nw:
				if we[vi * nw + j] > bw: bw = we[vi * nw + j]; bi = bo[vi * nw + j]
			top[vi] = bi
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
			for u in n + 1:
				for w in n + 1 - u:
					var fu := float(u) / n; var fw := float(w) / n
					var p := a + (b - a) * fu + (c - a) * fw
					var col := base
					if im and not uv.is_empty():
						var q := uv[i0] + (uv[i1] - uv[i0]) * fu + (uv[i2] - uv[i0]) * fw
						var px := im.get_pixel(posmod(int(q.x * im.get_width()), im.get_width()), posmod(int(q.y * im.get_height()), im.get_height()))
						col = Color(col.r * px.r, col.g * px.g, col.b * px.b)
					var fv := 1.0 - fu - fw
					var bone := top[i0] if (fv >= fu and fv >= fw) else (top[i1] if fu >= fw else top[i2])
					var k := Vector3i(floori(p.x / s), floori(p.y / s), floori(p.z / s))
					var cell: Dictionary = acc.get(k, {})
					var e: Array = cell.get(bone, [0.0, 0.0, 0.0, 0.0])
					e[0] += col.r; e[1] += col.g; e[2] += col.b; e[3] += 1.0
					cell[bone] = e; acc[k] = cell
	if acc.is_empty() or acc.size() > 20000: return false
	var v := {}
	for k in acc:
		var cell: Dictionary = acc[k]; var bb := -1; var bn := -1.0
		for bone in cell:
			if cell[bone][3] > bn: bn = cell[bone][3]; bb = bone
		var e: Array = cell[bb]
		v[k] = [Color(e[0] / e[3], e[1] / e[3], e[2] / e[3]), bb]
	const DIRS := [Vector3i(1,0,0), Vector3i(-1,0,0), Vector3i(0,1,0), Vector3i(0,-1,0), Vector3i(0,0,1), Vector3i(0,0,-1)]
	const SH := [0.9, 0.9, 1.0, 0.7, 0.96, 0.84]
	var st := SurfaceTool.new(); st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in v:
		var e: Array = v[p]; var c: Color = e[0]; var bn: int = e[1]
		for d in 6:
			var q: Vector3i = p + DIRS[d]
			if v.has(q) and v[q][1] == bn: continue
			var nn := Vector3(DIRS[d])
			var av: Vector3; var bv: Vector3
			if d < 2: av = Vector3(0, 1, 0); bv = Vector3(0, 0, 1)
			elif d < 4: av = Vector3(0, 0, 1); bv = Vector3(1, 0, 0)
			else: av = Vector3(1, 0, 0); bv = Vector3(0, 1, 0)
			var ctr := (Vector3(p) + Vector3(0.5, 0.5, 0.5) + nn * 0.5) * s
			var qs := [ctr + (-av - bv) * s * 0.5, ctr + (av - bv) * s * 0.5, ctr + (av + bv) * s * 0.5, ctr + (-av + bv) * s * 0.5]
			if nn.dot((qs[1] - qs[0]).cross(qs[2] - qs[0])) > 0: qs.reverse()
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(c.r * SH[d], c.g * SH[d], c.b * SH[d])); st.set_normal(nn)
				st.set_bones(PackedInt32Array([bn, 0, 0, 0])); st.set_weights(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
				st.add_vertex(qs[i])
	st.set_material(_skinmat())
	var out := st.commit(); out.set_meta("vox", true)
	return out

static var _sm: StandardMaterial3D
static func _skinmat() -> StandardMaterial3D:
	if _sm == null:
		_sm = StandardMaterial3D.new(); _sm.vertex_color_use_as_albedo = true; _sm.vertex_color_is_srgb = true; _sm.roughness = 0.9
	return _sm
