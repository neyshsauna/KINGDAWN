extends RefCounted
## Statische Meshes zusammenfassen (wie „Static Batching“ in großen Spielen):
## alle festen MeshInstance3D unter einem Knoten werden je Material zu EINEM Mesh vereint.
## Bewegliche Teile (Namen in KEEP oder Meta "nomerge") bleiben einzeln.

const KEEP := ["Fluegel", "Tor", "Pflanzen", "Licht", "Tuch", "Rohr", "Schuessel", "L", "R", "Tuer", "Door", "Arm", "Balken", "Leiter"]

static func merge(root: Node3D) -> int:
	var groups := {}          # Schlüssel → [Material, Format, [[Mesh, Fläche, Transform]]]
	var old: Array = []
	_collect(root, root, Transform3D.IDENTITY, groups, old)
	if old.size() < 2: return 0
	for key in groups:
		var g: Array = groups[key]
		var st := SurfaceTool.new()
		for e in g[2]:
			st.append_from(e[0], e[1], e[2])
		var am: ArrayMesh = st.commit()
		if am.get_surface_count() == 0: continue
		am.surface_set_material(0, g[0])
		var mi := MeshInstance3D.new(); mi.mesh = am; mi.name = "Merged"
		mi.cast_shadow = g[3]
		root.add_child(mi)
	for m in old:
		(m as MeshInstance3D).mesh = null      # Knoten bleibt (Kinder, Transform), zeichnet aber nichts mehr
	return old.size()

static func _collect(n: Node, root: Node3D, xf: Transform3D, groups: Dictionary, old: Array) -> void:
	for c in n.get_children():
		if String(c.name) in KEEP or c.has_meta("nomerge"): continue
		if c is CollisionObject3D or c is Light3D or c is GPUParticles3D or c is CPUParticles3D: continue
		var t: Transform3D = xf
		if c is Node3D:
			if not (c as Node3D).visible: continue
			t = xf * (c as Node3D).transform
		if c is MeshInstance3D and c.mesh and (c as MeshInstance3D).skin == null:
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
	if mat is StandardMaterial3D and mat.next_pass == null:
		var m := mat as StandardMaterial3D
		var tp := func(t: Texture2D) -> String: return t.resource_path if t and t.resource_path != "" else (str(t.get_instance_id()) if t else "")
		k = "S|%s|%s|%s|%s|%d|%d|%.2f|%.2f|%s|%s|%s|%d|%d|%s" % [tp.call(m.albedo_texture), m.albedo_color.to_html(), tp.call(m.normal_texture), tp.call(m.roughness_texture),
			m.transparency, m.cull_mode, m.roughness, m.metallic, m.emission.to_html() if m.emission_enabled else "-", str(m.uv1_scale), str(m.uv1_offset), int(m.uv1_triplanar), m.shading_mode, str(m.vertex_color_use_as_albedo)]
	_sig_cache[id] = k
	return k
