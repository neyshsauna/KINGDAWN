extends SceneTree
## Strohpuppe (vorn, schräg, hinten) und Tiere aus Dateimodellen: godot --path . -s tools/voxel/puppenbogen.gd -- <ausgabe.png>
func _initialize() -> void:
	var w := Node3D.new(); root.add_child(w)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(40, 40); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.62, 0.5, 0.3); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.6, 0); sun.shadow_enabled = true; w.add_child(sun)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.66, 0.78, 0.9)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.78, 0.88); e.ambient_light_energy = 0.55; we.environment = e; w.add_child(we)
	var M = load("res://scripts/vox_moebel.gd"); load("res://scripts/models.gd").vox = true
	for i in 4: var p: Node3D = M.knoten("Strohpuppe", false); p.position.x = i * 2.0 - 3.0; p.rotation.y = [0.0, -0.8, 1.2, PI][i]; w.add_child(p)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 42; cam.look_at_from_position(Vector3(0, 1.7, 7.0), Vector3(0, 0.9, 0))
	for k in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]); quit()
