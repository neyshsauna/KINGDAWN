extends RefCounted
## Statische Meshes zusammenfassen (wie „Static Batching“ in großen Spielen):
## alle festen MeshInstance3D unter einem Knoten werden je Material zu EINEM Mesh vereint.
## Bewegliche Teile (Namen in KEEP oder Meta "nomerge") bleiben einzeln.

const KEEP := ["Fluegel", "Tor", "Pflanzen", "Licht", "Tuch", "Rohr", "Schuessel", "L", "R", "Tuer", "Door", "Arm", "Balken", "Leiter"]

const KLEIN := 10000   # Eckpunkte: darunter lohnt sich eine Kopie, darüber wird das geteilte Netz mehrfach gezeichnet
static var _fc := {}
## Eckpunkte gepackt aufheben (roh waren es 318 MB in der 1024-m-Welt); entpackt wird erst im Hintergrund-Faden
static func _felder(m: Mesh) -> Array:
	var id := m.get_instance_id()
	if not _fc.has(id):
		var a := m.surface_get_arrays(0)
		var roh := var_to_bytes([a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_COLOR], a[Mesh.ARRAY_INDEX]])
		_fc[id] = [roh.compress(FileAccess.COMPRESSION_ZSTD), roh.size()]
	return _fc[id]

## Läuft im Hintergrund-Faden (nah.gd): nur feste Daten, keine Knoten
static func _klein(teile: Array, mat: Material) -> Array:
	var vs := PackedVector3Array(); var ns := PackedVector3Array(); var cs := PackedColorArray()
	for e in teile:
		var a: Array = bytes_to_var((e[0][0] as PackedByteArray).decompress(e[0][1], FileAccess.COMPRESSION_ZSTD)); var ix = a[3]
		var av: PackedVector3Array = a[0]; var an: PackedVector3Array = a[1]; var ac: PackedColorArray = a[2]
		for t: Transform3D in e[1]:
			var dreh := t.basis.inverse().transposed()
			for i in (ix if ix != null and not ix.is_empty() else range(av.size())):
				vs.append(t * av[i]); ns.append((dreh * an[i]).normalized()); cs.append(ac[i])
	var out := []; out.resize(Mesh.ARRAY_MAX); out[Mesh.ARRAY_VERTEX] = vs; out[Mesh.ARRAY_NORMAL] = ns; out[Mesh.ARRAY_COLOR] = cs
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out); am.surface_set_material(0, mat)
	return [am]

static func merge(root: Node3D) -> int:
	if Models.vox: load("res://scripts/vox_mesh.gd").convert_tree(root)   # Würfelstil: Requisiten vor dem Zusammenfassen in Würfel
	var groups := {}          # Schlüssel → [Material, Format, [[Mesh, Fläche, Transform]]]
	var old: Array = []
	_collect(root, root, Transform3D.IDENTITY, groups, old)
	if old.size() < 2: return 0
	var klein := {}   # Schatten → [[Feld-Daten, Lagen]]
	for key in groups:
		var g: Array = groups[key]
		if key is Array and key[0].surface_get_array_len(0) * g[2].size() < KLEIN:
			var km := [g[3], key[0].surface_get_material(0)]   # je Material: Einrichtung behält ihr Innen-Material (sonst Schnee auf Möbeln)
			if not klein.has(km): klein[km] = []
			klein[km].append([_felder(key[0]), g[2]]); continue
		if key is Array:   # geteiltes Würfelnetz: einmal im Speicher, mehrfach gezeichnet (Kopien kosteten 770 MB)
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = key[0]; mm.instance_count = g[2].size()
			for i in g[2].size(): mm.set_instance_transform(i, g[2][i])
			var gi := MultiMeshInstance3D.new(); gi.set_meta("gleich", true); gi.multimesh = mm; gi.cast_shadow = g[3]; root.add_child(gi)
			continue
		var st := SurfaceTool.new()
		for e in g[2]:
			st.append_from(e[0], e[1], e[2])
		var am: ArrayMesh = st.commit()
		if am.get_surface_count() == 0: continue
		am.surface_set_material(0, g[0])
		var mi := MeshInstance3D.new(); mi.mesh = am; mi.name = "Merged"
		mi.cast_shadow = g[3]
		root.add_child(mi)
	for km in klein:   # Kleinkram: ein Netz je Haus/Ort und Material = ein Zeichenaufruf, gebaut erst in der Nähe
		var sh = km[0]; var kmat: Material = km[1] if km[1] else Vox.mat()
		var ki := MeshInstance3D.new(); ki.name = "Klein"; ki.cast_shadow = sh; ki.set_meta("nomerge", true); root.add_child(ki)
		if OS.has_feature("mobile") or OS.get_environment("WEBSIM") == "1": ki.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # Handy: Kleinkram ohne Schatten (zweiter Durchgang, kaum sichtbar)
		var r := 0.0
		for e in klein[km]: for t in e[1]: r = maxf(r, Vector2(t.origin.x, t.origin.z).length())
		Nah.add([ki], _klein.bind(klein[km], kmat), r)
	for m in old:
		if m is MultiMeshInstance3D: m.queue_free(); continue
		(m as MeshInstance3D).mesh = null
		# leere, namenlose Hüllen ohne Kinder weg (20.000 Knoten in der 1024-m-Welt); alles mit Namen, Meta oder Kindern bleibt
		if m.get_child_count() == 0 and String(m.name).begins_with("@") and m.get_script() == null and m.get_meta_list().all(func(k): return k == "vox"): m.free()
	return old.size()

static func _collect(n: Node, root: Node3D, xf: Transform3D, groups: Dictionary, old: Array) -> void:
	for c in n.get_children():
		if String(c.name) in KEEP or c.has_meta("nomerge"): continue
		if c is CollisionObject3D or c is Light3D or c is GPUParticles3D or c is CPUParticles3D: continue
		var t: Transform3D = xf
		if c is Node3D:
			if not (c as Node3D).visible: continue
			t = xf * (c as Node3D).transform
			if (c as Node3D).top_level:   # liegt in Weltkoordinaten (Acker-Erde): sonst landet es hunderte Meter daneben in der Luft
				if not root.is_inside_tree(): continue
				t = root.global_transform.affine_inverse() * (c as Node3D).transform
		if c is MultiMeshInstance3D and c.has_meta("gleich"):   # schon gebündelt (Haus in der Burg) → weiterreichen
			var mm: MultiMesh = c.multimesh; var key := [mm.mesh, c.cast_shadow]
			if not groups.has(key): groups[key] = [null, 0, [], c.cast_shadow]
			for i in mm.instance_count: groups[key][2].append(t * mm.get_instance_transform(i))
			old.append(c); continue
		if c is MeshInstance3D and c.mesh and c.mesh.has_meta("vox"):
			var key := [c.mesh, c.cast_shadow]
			if not groups.has(key): groups[key] = [null, 0, [], c.cast_shadow]
			groups[key][2].append(t); old.append(c)
		elif c is MeshInstance3D and c.mesh and (c as MeshInstance3D).skin == null:
			var mi := c as MeshInstance3D
			if mi.mesh is PrimitiveMesh:      # Grundformen in ArrayMesh umwandeln
				var pm := mi.mesh as PrimitiveMesh
				var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pm.get_mesh_arrays())
				am.surface_set_material(0, pm.material)
				mi.mesh = am
			if mi.mesh is ArrayMesh:
				var ok := true
				if true:
					for s in mi.mesh.get_surface_count():
						if (mi.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: ok = false
				if ok and mi.mesh.get_surface_count() > 0:
					for s in mi.mesh.get_surface_count():
						var mat: Material = mi.get_surface_override_material(s)
						if mat == null: mat = mi.material_override
						if mat == null: mat = mi.mesh.surface_get_material(s)
						var fmt: int = mi.mesh.surface_get_format(s) & (Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2 | Mesh.ARRAY_FORMAT_COLOR)
						var sh: int = mi.cast_shadow
						var key := "%s_%d_%d" % [_sig(mat), fmt, sh]
						if not groups.has(key): groups[key] = [mat, fmt, [], sh]
						groups[key][2].append([mi.mesh, s, t])
					old.append(mi)
		_collect(c, root, t, groups, old)

## Material-„Fingerabdruck“: jede importierte Datei bringt eigene, aber gleich aussehende Materialien mit
## (z. B. 10× „WoodTrim“ an einem Haus). Gleich aussehende werden zusammengefasst → viel weniger Zeichenaufrufe.
static var _sig_cache := {}
static func _sig(mat: Material) -> String:
	if mat == null: return "0"
	var id := mat.get_instance_id()
	if _sig_cache.has(id): return _sig_cache[id]
	var k := str(id)
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader:   # gleiche Shader + gleiche Werte = gleiches Material
		var sm := mat as ShaderMaterial
		var vals := []
		for pr in RenderingServer.get_shader_parameter_list(sm.shader.get_rid()):
			var v = sm.get_shader_parameter(pr["name"])
			vals.append(v.resource_path if v is Resource and v.resource_path != "" else (str(v.get_instance_id()) if v is Object else str(v)))
		k = "SH|%d|%s|%s" % [sm.shader.get_instance_id(), "|".join(vals), _sig(sm.next_pass) if sm.next_pass else "-"]
	elif mat is StandardMaterial3D:
		var m := mat as StandardMaterial3D
		var tp := func(t: Texture2D) -> String: return t.resource_path if t and t.resource_path != "" else (str(t.get_instance_id()) if t else "")
		k = "S|%s|%s|%s|%s|%d|%d|%.2f|%.2f|%s|%s|%s|%d|%d|%s" % [tp.call(m.albedo_texture), m.albedo_color.to_html(), tp.call(m.normal_texture), tp.call(m.roughness_texture),
			m.transparency, m.cull_mode, m.roughness, m.metallic, m.emission.to_html() if m.emission_enabled else "-", str(m.uv1_scale), str(m.uv1_offset), int(m.uv1_triplanar), m.shading_mode, str(m.vertex_color_use_as_albedo)]
		if m.next_pass: k += "|np:" + _sig(m.next_pass)   # z. B. Schnee-/Jahreszeiten-Schicht
	_sig_cache[id] = k
	return k

## HLOD (wie in großen Open-World-Spielen): ein Haus wird ab Entfernung `dist` durch EIN Mesh mit Vertex-Farben
## ersetzt (Farbe = Materialfarbe × Durchschnitt der Textur). Spart aus der Ferne ~40 Zeichenaufrufe je Haus.
## Bewegliche/ausgeschlossene Teile (KEEP, "nomerge") und die Inneneinrichtung bleiben außen vor.
static var _tex_avg := {}
static var _hlod_mat: StandardMaterial3D

static func hlod(root: Node3D, dist: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	var geos: Array = []
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.skin != null or not mi.visible or mi.name == "HLOD": continue
		if _excluded(mi, root): continue
		var xf := root.global_transform.affine_inverse() * mi.global_transform if root.is_inside_tree() else _rel(mi, root)
		for si in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES: continue
			var mat: Material = mi.get_surface_override_material(si)
			if mat == null: mat = mi.material_override
			if mat == null: mat = mi.mesh.surface_get_material(si)
			if mat is StandardMaterial3D and (mat as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue   # Glas weglassen
			var col := _mat_color(mat)
			var timg: Image = null      # Atlas-Texturen: Farbe an der UV-Stelle jedes Punkts holen (Durchschnitt wäre falsch)
			if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture:
				timg = _small(( mat as StandardMaterial3D).albedo_texture)
				col = (mat as StandardMaterial3D).albedo_color
			var arr := mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns = arr[Mesh.ARRAY_NORMAL]
			var idx = arr[Mesh.ARRAY_INDEX]
			var cs = arr[Mesh.ARRAY_COLOR]
			var uvs = arr[Mesh.ARRAY_TEX_UV]
			var uvsc := (mat as StandardMaterial3D).uv1_scale if mat is StandardMaterial3D else Vector3.ONE
			var uvof := (mat as StandardMaterial3D).uv1_offset if mat is StandardMaterial3D else Vector3.ZERO
			var nb := xf.basis.inverse().transposed()
			var order: PackedInt32Array = idx if idx != null and idx.size() > 0 else PackedInt32Array(range(vs.size()))
			for i in order:
				var c := col
				if timg and uvs != null and uvs.size() == vs.size():
					var uv: Vector2 = uvs[i] * Vector2(uvsc.x, uvsc.y) + Vector2(uvof.x, uvof.y)
					c *= timg.get_pixel(int(fposmod(uv.x, 1.0) * 63.99), int(fposmod(uv.y, 1.0) * 63.99))
				elif timg: c *= _avg((mat as StandardMaterial3D).albedo_texture)
				if cs != null and cs.size() == vs.size(): c *= cs[i]
				st.set_color(c)
				if ns != null and ns.size() == vs.size(): st.set_normal((nb * ns[i]).normalized())
				st.add_vertex(xf * vs[i])
			any = true
		geos.append(mi)
	if not any: return null
	if _hlod_mat == null:
		_hlod_mat = StandardMaterial3D.new(); _hlod_mat.vertex_color_use_as_albedo = true; _hlod_mat.vertex_color_is_srgb = true; _hlod_mat.roughness = 0.95
	var am := st.commit()
	am.surface_set_material(0, _hlod_mat)
	var h := MeshInstance3D.new(); h.name = "HLOD"; h.mesh = am
	h.visibility_range_begin = dist; h.visibility_range_begin_margin = 4.0
	h.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	root.add_child(h)
	for g in geos:   # Originale nur bis dist (vorhandenes Ende bleibt, falls kleiner)
		var gi := g as GeometryInstance3D
		gi.visibility_range_end = dist + 4.0 if gi.visibility_range_end <= 0.0 else minf(gi.visibility_range_end, dist + 4.0)
		gi.visibility_range_end_margin = 4.0
		gi.set_meta("vr", gi.visibility_range_end)
	return h

static func _excluded(n: Node, root: Node) -> bool:
	var p: Node = n
	while p != null and p != root:
		if String(p.name) in KEEP or String(p.name) == "Innen" or (p != n and p.has_meta("nomerge")): return true
		p = p.get_parent()
	return false

static func _rel(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY; var p: Node = n
	while p != root and p is Node3D: xf = (p as Node3D).transform * xf; p = p.get_parent()
	return xf

static func _mat_color(mat: Material) -> Color:
	if mat is StandardMaterial3D:
		var m := mat as StandardMaterial3D
		var c := m.albedo_color
		if m.albedo_texture: c *= _avg(m.albedo_texture)
		return c
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
		# eigene Shader (Jahreszeiten, Varianten …): Farb- und Textur-Parameter mit passendem Namen verrechnen
		var sm := mat as ShaderMaterial
		var c := Color(1, 1, 1); var hit := false
		for pr in RenderingServer.get_shader_parameter_list(sm.shader.get_rid()):
			var nm := String(pr["name"]).to_lower()
			var v = sm.get_shader_parameter(pr["name"])
			if v is Color and (nm.contains("albedo") or nm.contains("color") or nm.contains("tint")) and not nm.contains("emis") and not nm.contains("snow"):
				c *= v; hit = true
			elif v is Texture2D and (nm.contains("albedo") or nm.contains("diffuse") or nm == "tex" or nm.contains("base")) and not nm.contains("normal"):
				c *= _avg(v); hit = true
		return c if hit else Color(0.6, 0.6, 0.6)
	return Color(0.6, 0.6, 0.6)

static var _small_img := {}
static func _small(t: Texture2D) -> Image:
	var id := t.get_instance_id()
	if _small_img.has(id): return _small_img[id]
	var img := t.get_image()
	if img:
		if img.is_compressed(): img.decompress()
		img = img.duplicate(); img.convert(Image.FORMAT_RGBA8); img.resize(64, 64, Image.INTERPOLATE_BILINEAR)
	_small_img[id] = img
	return img

static func _avg(t: Texture2D) -> Color:
	var id := t.get_instance_id()
	if _tex_avg.has(id): return _tex_avg[id]
	var c := Color(0.7, 0.7, 0.7)
	var img := t.get_image()
	if img:
		if img.is_compressed(): img.decompress()
		img = img.duplicate(); img.resize(4, 4, Image.INTERPOLATE_BILINEAR)
		var acc := Color(0, 0, 0, 0)
		for y in 4:
			for x in 4: acc += img.get_pixel(x, y)
		c = Color(acc.r / 16.0, acc.g / 16.0, acc.b / 16.0)
	_tex_avg[id] = c
	return c
