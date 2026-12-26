extends RefCounted
## Würfelstil (26.12.): wandelt Bauteile aus Grundformen (BoxMesh/CylinderMesh – Mauern, Türme, Torhäuser, Bergfried, Palisaden)
## in Würfel um. Gerastert wird im Raster des Eltern-Knotens (ungedreht → Weltraster, 0,25 m), schräge Mauern werden dadurch
## zu Treppenkanten wie in Minecraft. Teile, die sich bewegen oder umgefärbt werden (Namen in KEEP), bleiben unverändert.
## Würfel tief unter dem Gelände werden weggelassen.

const S := 0.25
const KEEP := ["Tor", "Tuch", "Fluegel", "Rauch"]
static var _cols := {}

static func run(world, root: Node3D, nodes: Array) -> void:
	var v := {}
	var gx: Transform3D = root.global_transform
	var hcache := {}
	for n in nodes:
		if not (n is Node3D) or not is_instance_valid(n): continue
		_walk(n as Node3D, (n as Node3D).transform, v)
	if v.is_empty(): return
	for k in v.keys():   # unter dem Boden weg (nur unsichtbare Füllung)
		var col := Vector2i(k.x, k.z)
		if not hcache.has(col):
			var wp := gx * Vector3((k.x + 0.5) * S, 0, (k.z + 0.5) * S)
			hcache[col] = world.h(wp.x, wp.z) - gx.origin.y
		if (k.y + 1) * S < float(hcache[col]) - 0.75: v.erase(k)
	var mi := MeshInstance3D.new(); mi.name = "Wuerfel"; mi.mesh = Vox.mesh_from(v, S, Vox.mat()); mi.set_meta("nomerge", true)
	root.add_child(mi)

static func _walk(n: Node3D, t: Transform3D, v: Dictionary) -> void:
	if String(n.name) in KEEP: return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		if mi.mesh is BoxMesh or mi.mesh is CylinderMesh:
			_raster(mi, t, v)
			mi.mesh = null
	for c in n.get_children():
		if c is Node3D: _walk(c as Node3D, t * (c as Node3D).transform, v)

static func _color(mi: MeshInstance3D) -> Array:
	var m: Material = mi.material_override if mi.material_override else mi.mesh.surface_get_material(0)
	if m == null: return [Color(0.6, 0.6, 0.6), false]
	if _cols.has(m): return _cols[m]
	var c := Color(0.6, 0.6, 0.6); var stone := false
	if m is BaseMaterial3D:
		var bm := m as BaseMaterial3D
		c = bm.albedo_color
		if bm.albedo_texture:
			var im := bm.albedo_texture.get_image()
			if im:
				im = im.duplicate(); im.decompress(); im.resize(1, 1, Image.INTERPOLATE_LANCZOS)
				var a := im.get_pixel(0, 0); c = Color(c.r * a.r, c.g * a.g, c.b * a.b)
			var p := bm.albedo_texture.resource_path
			stone = p.contains("Brick") or p.contains("Rock") or p.contains("Stone") or p.contains("masonry")
	elif m is ShaderMaterial:
		var sc = (m as ShaderMaterial).get_shader_parameter("col")
		if sc is Color: c = sc
	if stone: c = c.lerp(Color(c.v, c.v, c.v) * Color(0.98, 0.97, 0.94), 0.55)   # Bruchstein eher grau als sandfarben
	_cols[m] = [c, stone]
	return _cols[m]

static func _raster(mi: MeshInstance3D, t: Transform3D, v: Dictionary) -> void:
	var ce: Array = _color(mi); var col: Color = ce[0]; var stone: bool = ce[1]
	var inv := t.affine_inverse()
	var box := mi.mesh is BoxMesh
	var half: Vector3; var rb := 0.0; var rt := 0.0; var hh := 0.0
	var sc := t.basis.get_scale()
	if box:
		half = (mi.mesh as BoxMesh).size * 0.5
	else:
		var cm := mi.mesh as CylinderMesh
		rb = cm.bottom_radius; rt = cm.top_radius; hh = cm.height * 0.5
		half = Vector3(maxf(rb, rt), hh, maxf(rb, rt))
	# dünne Teile (Schießscharten, Gitterstäbe) mindestens einen Würfel dick
	var mn := Vector3(S * 0.51 / maxf(sc.x, 0.001), S * 0.51 / maxf(sc.y, 0.001), S * 0.51 / maxf(sc.z, 0.001))
	half = Vector3(maxf(half.x, mn.x), maxf(half.y, mn.y), maxf(half.z, mn.z))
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
					if Vector2(q.x, q.z).length() > maxf(r, mn.x): continue
				var c := col
				var hsh := absi((i * 73856093) ^ (j * 19349663) ^ (k * 83492791))
				var jt := 1.0 + (float(hsh % 1000) / 1000.0 - 0.5) * 0.12
				if stone and ((i + k + (j % 2) * 2) / 2 + j) % 4 == 0: jt *= 0.86   # Steinfugen
				v[Vector3i(i, j, k)] = Color(c.r * jt, c.g * jt, c.b * jt)
