extends SceneTree
## Übersicht aller Würfel-Naturmodelle: godot --path . -s tools/voxel/naturbogen.gd -- <ausgabe.png>
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/natur.png"
	var w := Node3D.new(); root.add_child(w)
	var names := ["CommonTree_1", "CommonTree_3", "CommonTree_5", "Pine_1", "Pine_4", "TwistedTree_2", "DeadTree_3", "Bush_Common", "Bush_Common_Flowers", "Rock_Medium_1", "Rock_Medium_2",
		"Pebble_Round_1", "Pebble_Square_2", "RockPath_Round_Wide", "Flower_3_Group", "Flower_4_Group", "Grass_Common_Tall", "Grass_Wispy_Short", "Fern_1", "Plant_1", "Plant_7_Big", "Clover_1", "Mushroom_Common", "Mushroom_Laetiporus"]
	var x := 0.0
	for n in names:
		var big: bool = n.contains("Tree") or n.begins_with("Pine")
		var sc := 1.0 if big or n.begins_with("Rock") or n.begins_with("Bush") else 4.0
		for p in Models.parts("res://assets/nature/%s.gltf" % n):
			var mi := MeshInstance3D.new(); mi.mesh = p[0]; mi.transform = p[1]; mi.scale = Vector3.ONE * sc; mi.position = Vector3(x, 0, 0); w.add_child(mi)
		x += 6.0 if big else 3.5
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(200, 40); g.mesh = pm; g.position.x = x * 0.5
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.45, 0.55, 0.35); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.6, 0); sun.shadow_enabled = true; w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.6, 0.75, 0.9)
	env.environment.ambient_light_color = Color(0.7, 0.75, 0.85); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; w.add_child(env)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 30
	cam.look_at_from_position(Vector3(x * 0.5 - 2, 14, 62), Vector3(x * 0.5 - 2, 3.0, 0))
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out)
	cam.look_at_from_position(Vector3(20, 6, 26), Vector3(20, 3.5, 0))   # Bäume nah
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_baeume.png"))
	cam.look_at_from_position(Vector3(68, 2.2, 13), Vector3(68, 0.4, 0))   # Kleinzeug nah
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_klein.png"))
	quit()
