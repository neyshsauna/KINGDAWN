extends RefCounted
## Würfelstil für Dinge in der Hand (Waffen, Werkzeuge, Fackel, Angel, Bogen): fein gerastert (2-cm-Würfel) aus der
## Oberfläche der Grundformen, alles in EIN Netz. Dünne Teile (Klinge, Sehne, Bogenarm) werden genau einen Würfel dick
## statt zu Brettern aufgebläht (vox_mesh.gd wählt die Würfelgröße nach der Länge → Speer wurde 12 cm breit).
## Gleiches Achsensystem wie das Original, damit weapons.gd/hold die Gegenstände unverändert greift.

const C := 0.02
const Vox := preload("res://scripts/vox.gd")
static var _cache := {}

## Alle einfachen Netze unter n ersetzen. Partikel, Lichter und Shader-Materialien (Flamme) bleiben wie sie sind.
static func convert(n: Node3D, cell := C) -> void:
	if n.has_meta("voxitem"): return
	n.set_meta("voxitem", true); n.set_meta("novox", true)
	var mis: Array = []
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.has_meta("vox"): continue
		var mt0 := _mat_of(mi, 0)
		if mt0 is ShaderMaterial and not ((mt0 as ShaderMaterial).get_shader_parameter("col") is Color): continue   # Flamme, Wasser …
		if mt0 is BaseMaterial3D and (mt0 as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue   # Rauch, Glas
		mis.append(mi)
	if mis.is_empty(): return
	var key := _key(n, mis) + str(cell)
	var mesh: ArrayMesh = _cache.get(key)
	if mesh == null:
		var v := {}
		for mi in mis: _raster(mi, _local(n, mi), v, cell)
		mesh = Vox.mesh_from(v, cell, Vox.mat(0.0, 0.0, 0.0, 0.0))
		mesh.set_meta("vox", true); _cache[key] = mesh
	for mi in mis:
		(mi as Node).get_parent().remove_child(mi); (mi as Node).queue_free()
	var out := MeshInstance3D.new(); out.name = "VoxItem"; out.mesh = mesh; out.set_meta("vox", true)
	n.add_child(out)
	if cell >= 0.04 and cell < 0.2:   # Bauwerke (nicht Handgeräte): fein nur nah, in der Ferne grobe 25-cm-Fassung (Langhaus, Schiff … zeichneten sonst aus dem Dorf über 1 Mio. Dreiecke)
		var gk := key + "_fern"; var grob: ArrayMesh = _cache.get(gk)
		if grob == null:
			var vg := {}
			for mi in mis: _raster(mi, _local(n, mi), vg, 0.25)
			grob = Vox.mesh_from(vg, 0.25, Vox.mat(0.0, 0.0, 0.0, 0.0)); grob.set_meta("vox", true); _cache[gk] = grob
		out.set_meta("nomerge", true)   # merge.gd würde Nah/Fern zu einem Netz zusammenwerfen
		out.visibility_range_end = 50.0; out.visibility_range_end_margin = 4.0; out.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		var fo := MeshInstance3D.new(); fo.name = "VoxItemFern"; fo.mesh = grob; fo.set_meta("vox", true); fo.set_meta("nomerge", true)
		fo.visibility_range_begin = 50.0; fo.visibility_range_begin_margin = 4.0; fo.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		n.add_child(fo)

static func _local(root: Node3D, mi: MeshInstance3D) -> Transform3D:
	var t := Transform3D.IDENTITY; var nd: Node = mi
	while nd != root and nd is Node3D:
		t = (nd as Node3D).transform * t; nd = nd.get_parent()
	return t

static func _key(root: Node3D, mis: Array) -> String:
	var s := ""
	for mi in mis:
		var m: Mesh = mi.mesh
		var sig := m.resource_path if m.resource_path != "" else (str(m.get_aabb()) + m.get_class())
		var mt = _mat_of(mi, 0)
		s += "%s|%s|%s;" % [sig, _local(root, mi), (mt as StandardMaterial3D).albedo_color if mt is StandardMaterial3D else ""]
	return s.md5_text()

static func _mat_of(mi: MeshInstance3D, s: int) -> Material:
	if mi.material_override: return mi.material_override
	if mi.get_surface_override_material(s): return mi.get_surface_override_material(s)
	if mi.mesh is PrimitiveMesh and (mi.mesh as PrimitiveMesh).material: return (mi.mesh as PrimitiveMesh).material
	return mi.mesh.surface_get_material(s) if s < mi.mesh.get_surface_count() else null

## Oberfläche dicht abtasten: jeder getroffene 2-cm-Würfel bekommt die Farbe (Material × Vertexfarbe)
static func _raster(mi: MeshInstance3D, t: Transform3D, v: Dictionary, C := 0.02) -> void:
	var m: Mesh = mi.mesh
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var cols: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var base := Color(0.5, 0.34, 0.2)
		var mt := _mat_of(mi, s)
		var use_vc := false
		var img: Image = null; var uvs := PackedVector2Array(); var uvsc := Vector2.ONE
		if mt is ShaderMaterial:   # gemalte Bretter/Rasen (paint.gdshader): Farbe × mittlere Texturfarbe
			var sh := mt as ShaderMaterial
			base = sh.get_shader_parameter("col")
			var tx = sh.get_shader_parameter("tex")
			if tx is Texture2D and sh.get_shader_parameter("has_tex"): base = base * _avg(tx)
		elif mt is StandardMaterial3D and (mt as StandardMaterial3D).albedo_texture and C >= 0.05:   # Bauten: echte Texturfarbe je Stelle (Segelstreifen, Holz)
			img = _img((mt as StandardMaterial3D).albedo_texture)
			uvs = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var u3: Vector3 = (mt as StandardMaterial3D).uv1_scale; uvsc = Vector2(u3.x, u3.y)
			base = (mt as StandardMaterial3D).albedo_color
		elif mt is StandardMaterial3D:
			var sm := mt as StandardMaterial3D
			base = sm.albedo_color if sm.albedo_texture == null else sm.albedo_color * Color(0.62, 0.43, 0.26)
			use_vc = sm.vertex_color_use_as_albedo or sm.albedo_texture != null
			if sm.emission_enabled: base = base.lerp(sm.emission, 0.5)
			elif sm.metallic > 0.5: base = base * 0.82   # Metall wirkt im Würfel-Licht sonst fast weiß
		var n := idx.size() if idx.size() > 0 else vs.size()
		for i in range(0, n - 2, 3):
			var i0 := idx[i] if idx.size() > 0 else i; var i1 := idx[i + 1] if idx.size() > 0 else i + 1; var i2 := idx[i + 2] if idx.size() > 0 else i + 2
			var p0 := t * vs[i0]; var p1 := t * vs[i1]; var p2 := t * vs[i2]
			var col := base
			if use_vc and cols.size() > 0:
				var vc: Color = (cols[i0] + cols[i1] + cols[i2]) / 3.0
				if (mt as StandardMaterial3D).albedo_texture == null: col = base * vc
				elif minf(vc.r, minf(vc.g, vc.b)) > 0.9: col = Color(0.5, 0.33, 0.19)   # Holz-Textur ohne Tönung: Stiel
				elif absf(vc.r - vc.b) < 0.06: col = vc * 0.78   # grau getönt: Eisen (Axt-/Hackenkopf)
				else: col = vc * Color(0.75, 0.62, 0.48)
			var steps := maxi(1, ceili(maxf(p0.distance_to(p1), maxf(p1.distance_to(p2), p2.distance_to(p0))) / (C * 0.45)))
			for u in steps + 1:
				for w in steps + 1 - u:
					var p := p0 + (p1 - p0) * (float(u) / steps) + (p2 - p0) * (float(w) / steps)
					var k := Vector3i(floori(p.x / C), floori(p.y / C), floori(p.z / C))
					if not v.has(k) and img != null and uvs.size() > 0:
						var uv := (uvs[i0] + (uvs[i1] - uvs[i0]) * (float(u) / steps) + (uvs[i2] - uvs[i0]) * (float(w) / steps)) * uvsc
						var px := img.get_pixel(posmod(int(uv.x * img.get_width()), img.get_width()), posmod(int(uv.y * img.get_height()), img.get_height()))
						v[k] = base * px; continue
					if not v.has(k):
						var j := (hash(k) % 1000) / 1000.0   # leichte Würfel-Maserung
						v[k] = Color(col.r * (0.95 + j * 0.1), col.g * (0.95 + j * 0.1), col.b * (0.95 + j * 0.1))

static var _imgs := {}
static func _img(t: Texture2D) -> Image:
	if not _imgs.has(t):
		var im := t.get_image()
		if im:
			im = im.duplicate(); im.decompress()
			if im.get_width() > 256: im.resize(256, maxi(1, int(256.0 * im.get_height() / im.get_width())), Image.INTERPOLATE_BILINEAR)
		_imgs[t] = im
	return _imgs[t]

static func _avg(t: Texture2D) -> Color:
	var im := _img(t)
	if im == null: return Color.WHITE
	var s := im.duplicate(); s.resize(1, 1, Image.INTERPOLATE_LANCZOS)
	return s.get_pixel(0, 0)
