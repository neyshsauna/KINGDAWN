extends SceneTree
## Übersicht aller Würfel-Lagerteile: godot --path . -s tools/voxel/lagerbogen.gd -- <ausgabe.png>
func _initialize() -> void:
	var C = load("res://scripts/vox_camp.gd"); var w := Node3D.new(); root.add_child(w)
	for k in ["look2", "gsat", "gbri"]: RenderingServer.global_shader_parameter_set(k, 1.0)
	RenderingServer.global_shader_parameter_set("gtint", Vector3.ONE)
	var x := 0.0; var row := 0
	for k in C.MAKE + ["feuer", "fackel", "kaefig"]:
		var big: bool = k in ["hut", "tent", "stakes", "kaefig", "pile"]
		var n: Node3D
		if k == "feuer": n = C.fire()
		elif k == "fackel": n = C.torch()
		elif k == "kaefig":
			n = Node3D.new()
			for i in 2:
				var mi := MeshInstance3D.new(); mi.mesh = C.cage()[i]; mi.position = Vector3(-1.0, 0, 1.05) if i else Vector3.ZERO; mi.rotation.y = -0.9 * i; n.add_child(mi)
		else: n = C.piece(k)
		x += 2.0 if big else 1.0; n.position = Vector3(x, 0, row * 5.0); n.rotation.y = 0.45; w.add_child(n); x += 2.2 if big else 1.1
		if x > 17.0: x = 0.0; row += 1
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.42, 0.5, 0.3); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.5, 0); sun.shadow_enabled = true; w.add_child(sun)
	var env := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.6, 0.75, 0.9)
	e.ambient_light_color = Color(0.7, 0.75, 0.85); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.tonemap_mode = Environment.TONE_MAPPER_ACES; env.environment = e; w.add_child(env)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.look_at_from_position(Vector3(9.5, 10, 28), Vector3(9.5, 0.5, 6.5))
	for i in 30: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]); quit()
