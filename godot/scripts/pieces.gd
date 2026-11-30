extends RefCounted
## Modelle der Bauteile (Etappe 1). Lagerfeuer und Schmelzofen selbst gebaut; Werkbank/Truhe vorläufig,
## bis das Fantasy Props MegaKit da ist. Alle Teile: Ursprung am Boden, Vorderseite +Z.

const V := "res://assets/village/"
static var _m := {}

static func _mat(key: String) -> Material:
	if _m.has(key): return _m[key]
	var m := StandardMaterial3D.new()
	match key:
		"stone":
			m.albedo_texture = load(V + "T_RockTrim_BaseColor.png"); m.normal_enabled = true; m.normal_texture = load(V + "T_RockTrim_Normal.png")
			m.uv1_triplanar = true; m.uv1_scale = Vector3(1.6, 1.6, 1.6); m.roughness = 0.9
		"bark":
			m.albedo_color = Color(0.36, 0.25, 0.16); m.roughness = 0.95
			m.normal_enabled = true; m.normal_texture = load("res://assets/materials/D_Leder_Normal.png"); m.uv1_scale = Vector3(2, 4, 1)
		"woodcut": m.albedo_color = Color(0.78, 0.6, 0.38); m.roughness = 0.9
		"plank":
			m.albedo_texture = load(V + "T_WoodTrim_BaseColor.png"); m.normal_enabled = true; m.normal_texture = load(V + "T_WoodTrim_Normal.png")
			m.uv1_triplanar = true; m.uv1_scale = Vector3(0.8, 0.8, 0.8); m.roughness = 0.85
		"ash": m.albedo_color = Color(0.12, 0.1, 0.09); m.roughness = 1.0
		"ember":
			m.albedo_color = Color(0.2, 0.05, 0.0); m.emission_enabled = true; m.emission = Color(1.0, 0.35, 0.05); m.emission_energy_multiplier = 2.5
		"flame":
			m = StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true
			m.albedo_texture = _soft_tex()
		"smoke":
			m = StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.vertex_color_use_as_albedo = true; m.albedo_texture = _soft_tex()
	_m[key] = m
	return m

static var _soft: Texture2D
static func _soft_tex() -> Texture2D:
	if _soft: return _soft
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new(); t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(0.5, 0.0); t.width = 64; t.height = 64
	_soft = t; return t

static func _mesh(m: Mesh, mat: String, pos: Vector3, rot := Vector3.ZERO, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = _mat(mat)
	mi.position = pos; mi.rotation = rot; mi.scale = sc
	return mi

## Lagerfeuer: Steinring, Holzscheite als Zelt, Glut, Flammen, Rauch, flackerndes Licht
static func campfire(with_fire := true) -> Node3D:
	var n := Node3D.new()
	var sp := SphereMesh.new(); sp.radius = 0.5; sp.height = 1.0; sp.radial_segments = 8; sp.rings = 5
	for k in 9:
		var a := TAU * k / 9.0 + 0.2
		var s := 0.15 + 0.04 * sin(k * 2.3)
		n.add_child(_mesh(sp, "stone", Vector3(cos(a) * 0.5, 0.06, sin(a) * 0.5), Vector3(0, a, 0.2 * sin(k)), Vector3(s * 1.4, s * 0.9, s * 1.1)))
	var ash := CylinderMesh.new(); ash.top_radius = 0.42; ash.bottom_radius = 0.42; ash.height = 0.03
	n.add_child(_mesh(ash, "ash", Vector3(0, 0.015, 0)))
	var lg := CylinderMesh.new(); lg.top_radius = 0.05; lg.bottom_radius = 0.06; lg.height = 0.75; lg.radial_segments = 8
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		var log := _mesh(lg, "bark", Vector3(cos(a) * 0.17, 0.27, sin(a) * 0.17))
		log.rotation = Vector3(0, -a, 0); log.rotate_object_local(Vector3(0, 0, 1), 0.62)
		n.add_child(log)
	var em := SphereMesh.new(); em.radius = 0.18; em.height = 0.12
	n.add_child(_mesh(em, "ember", Vector3(0, 0.05, 0)))
	if not with_fire: return n
	var fl := CPUParticles3D.new(); fl.name = "Flammen"
	fl.amount = 22; fl.lifetime = 0.75; fl.local_coords = false
	var q := QuadMesh.new(); q.size = Vector2(0.32, 0.42); q.material = _mat("flame"); fl.mesh = q
	fl.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; fl.emission_sphere_radius = 0.12
	fl.direction = Vector3.UP; fl.spread = 12; fl.gravity = Vector3(0, 1.2, 0); fl.initial_velocity_min = 0.3; fl.initial_velocity_max = 0.7
	fl.scale_amount_min = 0.7; fl.scale_amount_max = 1.2
	var sc := Curve.new(); sc.add_point(Vector2(0, 0.6)); sc.add_point(Vector2(0.3, 1.0)); sc.add_point(Vector2(1, 0.1)); fl.scale_amount_curve = sc
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.85, 0.4, 0.9)); gr.set_color(1, Color(0.8, 0.12, 0.02, 0.0))
	gr.add_point(0.4, Color(1.0, 0.45, 0.08, 0.75))
	fl.color_ramp = gr; fl.position = Vector3(0, 0.12, 0); n.add_child(fl)
	var sm := CPUParticles3D.new(); sm.name = "Rauch"
	sm.amount = 10; sm.lifetime = 3.0; sm.local_coords = false
	var q2 := QuadMesh.new(); q2.size = Vector2(0.5, 0.5); q2.material = _mat("smoke"); sm.mesh = q2
	sm.direction = Vector3.UP; sm.spread = 8; sm.gravity = Vector3(0.15, 0.35, 0); sm.initial_velocity_min = 0.4; sm.initial_velocity_max = 0.6
	sm.scale_amount_min = 0.8; sm.scale_amount_max = 1.6
	var sc2 := Curve.new(); sc2.add_point(Vector2(0, 0.5)); sc2.add_point(Vector2(1, 2.4)); sm.scale_amount_curve = sc2
	var g2 := Gradient.new(); g2.set_color(0, Color(0.35, 0.33, 0.32, 0.35)); g2.set_color(1, Color(0.6, 0.6, 0.62, 0.0)); sm.color_ramp = g2
	sm.position = Vector3(0, 0.7, 0); n.add_child(sm)
	var l := OmniLight3D.new(); l.name = "Licht"; l.light_color = Color(1.0, 0.6, 0.28); l.light_energy = 2.2; l.omni_range = 7.0
	l.shadow_enabled = false; l.position = Vector3(0, 0.6, 0); n.add_child(l)
	return n

## Schmelzofen: gemauerter Kuppelofen mit glühender Öffnung und kurzem Schlot
static func furnace() -> Node3D:
	var n := Node3D.new()
	var base := CylinderMesh.new(); base.top_radius = 0.72; base.bottom_radius = 0.8; base.height = 1.1; base.radial_segments = 14
	n.add_child(_mesh(base, "stone", Vector3(0, 0.55, 0)))
	var dome := SphereMesh.new(); dome.radius = 0.72; dome.height = 1.1; dome.radial_segments = 14; dome.rings = 7; dome.is_hemisphere = true
	n.add_child(_mesh(dome, "stone", Vector3(0, 1.1, 0), Vector3.ZERO, Vector3(1, 0.9, 1)))
	var ch := CylinderMesh.new(); ch.top_radius = 0.16; ch.bottom_radius = 0.2; ch.height = 0.6; ch.radial_segments = 8
	n.add_child(_mesh(ch, "stone", Vector3(0, 1.85, -0.1)))
	var mouth := BoxMesh.new(); mouth.size = Vector3(0.5, 0.42, 0.12)
	n.add_child(_mesh(mouth, "ember", Vector3(0, 0.42, 0.74)))
	var l := OmniLight3D.new(); l.name = "Licht"; l.light_color = Color(1, 0.5, 0.2); l.light_energy = 1.2; l.omni_range = 4.0; l.position = Vector3(0, 0.5, 1.0); n.add_child(l)
	return n

## Werkbank (vorläufig): Bretter-Tischplatte, Beine, Schraubstock-Klotz
static func workbench() -> Node3D:
	var n := Node3D.new()
	var top := BoxMesh.new(); top.size = Vector3(1.7, 0.1, 0.85)
	n.add_child(_mesh(top, "plank", Vector3(0, 0.88, 0)))
	var leg := BoxMesh.new(); leg.size = Vector3(0.1, 0.84, 0.1)
	for x in [-0.75, 0.75]:
		for z in [-0.34, 0.34]:
			n.add_child(_mesh(leg, "plank", Vector3(x, 0.42, z)))
	var shelf := BoxMesh.new(); shelf.size = Vector3(1.5, 0.05, 0.7)
	n.add_child(_mesh(shelf, "plank", Vector3(0, 0.22, 0)))
	var blk := BoxMesh.new(); blk.size = Vector3(0.25, 0.18, 0.2)
	n.add_child(_mesh(blk, "woodcut", Vector3(0.55, 1.02, 0.15)))
	return n

const PR := "res://assets/props/"
const FU := "res://assets/furniture/"

## Modell laden und auf die Grundfläche w×d (Meter) einpassen, Ursprung unten mittig
static func fit(path: String, w: float, d: float, keep_h := true) -> Node3D:
	var s: Node3D = (load(path) as PackedScene).instantiate()
	var n := Node3D.new(); n.add_child(s)
	var bb := AABB(); var first := true
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var t := _rel(m, s)
		var b: AABB = t * m.get_aabb()
		bb = b if first else bb.merge(b); first = false
	if first: return n
	var sc := minf(w / maxf(bb.size.x, 0.01), d / maxf(bb.size.z, 0.01))
	if absf(bb.size.z - w) < absf(bb.size.x - w) * 0.5 and w != d: sc = minf(w / maxf(bb.size.z, 0.01), d / maxf(bb.size.x, 0.01))
	s.scale = Vector3.ONE * sc
	s.position = Vector3(-(bb.position.x + bb.size.x * 0.5) * sc, -bb.position.y * sc, -(bb.position.z + bb.size.z * 0.5) * sc)
	return n

static func _rel(n: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c: Node = n
	while c and c != root:
		if c is Node3D: t = (c as Node3D).transform * t
		c = c.get_parent()
	return t

static func chest() -> Node3D: return fit(PR + "Chest_Wood.gltf", 1.1, 0.75)

static func workbench_kit() -> Node3D: return fit(PR + "Workbench.gltf", 1.8, 1.0)

static func bed() -> Node3D: return fit(FU + "Bed.glb", 1.1, 2.1)

## Platzhalter für Bauteile ohne eigenes Modell: Holzkasten in Größe w×h×d
static func box(w: float, h: float, d: float) -> Node3D:
	var n := Node3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(w, maxf(h, 0.1), d)
	n.add_child(_mesh(bm, "plank", Vector3(0, maxf(h, 0.1) * 0.5, 0)))
	return n

static func make(id: int) -> Node3D:
	match id:
		2: return campfire()
		5: return workbench_kit()
		14: return chest()
		16: return furnace()
		18: return bed()
	return Node3D.new()
