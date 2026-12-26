extends SceneTree
## Inventar-Symbole im Stil der übrigen (beleuchtetes 3D-Modell, freigestellt, 128 px):
## boot = Quaternius Ranger-Stiefel (CC0), amu = Glücksamulett aus Grundformen (Goldkette, Anhänger mit Kleeblatt).
## Aufruf: godot --path . -s tools/iconrender.gd -- out=assets/ui/icons
const Armor := preload("res://scripts/armor.gd")

func _initialize() -> void:
	var out := "assets/ui/icons"
	for a in OS.get_cmdline_user_args(): if a.begins_with("out="): out = a.substr(4)
	var vp := SubViewport.new(); vp.size = Vector2i(256, 256); vp.transparent_bg = true; vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp)
	var env := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.72, 0.68); e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.environment = e; vp.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-42, -35, 0); sun.light_energy = 1.35; vp.add_child(sun)
	var fill := DirectionalLight3D.new(); fill.rotation_degrees = Vector3(-10, 140, 0); fill.light_energy = 0.35; vp.add_child(fill)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; vp.add_child(cam)
	for k in ["boot", "amu"]:
		var n: Node3D = _boot() if k == "boot" else _amulet()
		vp.add_child(n)
		var bb := _aabb(n)
		var c := bb.get_center()
		cam.size = maxf(bb.size.x, bb.size.y) * 1.18
		cam.position = c + Vector3(0, 0, 5); cam.look_at(c)
		for i in 6: await process_frame
		var img := vp.get_texture().get_image()
		img.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		img.save_png(out + "/" + k + ".png")
		print("ICON ", k)
		n.queue_free(); await process_frame
	quit()

func _aabb(n: Node3D) -> AABB:
	var r := AABB(); var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		r = b if first else r.merge(b); first = false
	return r

func _boot() -> Node3D:
	var g := Node3D.new()
	var sc: Node3D = (load("res://assets/characters/Male_Ranger_Feet_Boots.gltf") as PackedScene).instantiate()
	g.add_child(sc)
	# nur den rechten Stiefel zeigen (Modell enthält beide), leicht gedreht wie ein Gegenstand
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.skeleton = NodePath()   # Ruhepose ohne Skelett
	g.rotation_degrees = Vector3(6, -100, 0)   # von der Seite: beide Stiefel decken sich, wirkt wie einer
	return g

func _amulet() -> Node3D:
	var g := Node3D.new()
	var gold: Material = Armor.gold()
	# Kette: kleine Glieder auf einem Bogen
	for i in 34:
		var a := lerpf(-2.55, 2.55, i / 33.0)
		var p := Vector3(sin(a) * 0.62, 0.35 + cos(a) * 0.55, 0)
		var l := MeshInstance3D.new(); var t := TorusMesh.new(); t.inner_radius = 0.03; t.outer_radius = 0.062; t.rings = 10; t.ring_segments = 6
		l.mesh = t; l.material_override = gold; l.position = p
		l.rotation = Vector3(PI / 2 if i % 2 == 0 else 0.0, 0, -a)
		g.add_child(l)
	# Fassung (Goldscheibe mit Rand) und grüner Stein mit Kleeblatt
	var disc := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 0.3; cy.bottom_radius = 0.3; cy.height = 0.08; cy.radial_segments = 32
	disc.mesh = cy; disc.material_override = gold; disc.rotation.x = PI / 2; disc.position = Vector3(0, -0.28, 0); g.add_child(disc)
	var rim := MeshInstance3D.new(); var tr := TorusMesh.new(); tr.inner_radius = 0.27; tr.outer_radius = 0.33; tr.rings = 32; tr.ring_segments = 8
	rim.mesh = tr; rim.material_override = gold; rim.rotation.x = PI / 2; rim.position = Vector3(0, -0.28, 0.02); g.add_child(rim)
	var loop := MeshInstance3D.new(); var tl := TorusMesh.new(); tl.inner_radius = 0.035; tl.outer_radius = 0.075; loop.mesh = tl; loop.material_override = gold
	loop.position = Vector3(0, 0.06, 0); g.add_child(loop)
	var gem := StandardMaterial3D.new(); gem.albedo_color = Color(0.22, 0.62, 0.28); gem.roughness = 0.15; gem.metallic = 0.1
	gem.emission_enabled = true; gem.emission = Color(0.05, 0.2, 0.06)
	for i in 4:   # vier Herzblätter im Kreuz: je zwei Kugeln nebeneinander
		var a := i * PI / 2 + PI / 4
		var dir := Vector2(cos(a), sin(a)); var side := Vector2(-dir.y, dir.x)
		for sd in [-1.0, 1.0]:
			var leaf := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.06; sp.height = 0.12; sp.radial_segments = 16; sp.rings = 8
			leaf.mesh = sp; leaf.material_override = gem; leaf.scale = Vector3(1, 1, 0.5)
			var q: Vector2 = dir * 0.1 + side * 0.035 * float(sd)
			leaf.position = Vector3(q.x, -0.28 + q.y, 0.06); g.add_child(leaf)
	var stem := MeshInstance3D.new(); var sb := BoxMesh.new(); sb.size = Vector3(0.03, 0.14, 0.03); stem.mesh = sb; stem.material_override = gem
	stem.position = Vector3(0.04, -0.44, 0.06); stem.rotation.z = 0.5; g.add_child(stem)
	g.rotation_degrees = Vector3(-12, 18, 0)
	return g
