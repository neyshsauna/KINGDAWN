extends SceneTree
## Übersicht der Würfelhäuser: godot --path . -s tools/voxel/hausbogen.gd -- <ausgabe.png>
const House := preload("res://scripts/house.gd")
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/haus.png"
	var w := Node3D.new(); root.add_child(w)
	var list := [[4, 4, "plaster", 0], [4, 6, "plaster", 1], [6, 6, "brick", 0], [4, 6, "plaster", 2], [6, 6, "plaster", 1], [4, 4, "brick", 0]]
	var x := -18.0
	for i in list.size():
		var e: Array = list[i]
		var h: Node3D = House.make(e[0], e[1], e[2], "wohnen", e[3])
		h.position = Vector3(x + i * 1.37, 0, (i % 2) * 2.0); w.add_child(h); x += 6.5
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 40); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.42, 0.55, 0.3); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.75, 0.6, 0); sun.shadow_enabled = true; sun.light_energy = 1.3; w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.62, 0.76, 0.9)
	env.environment.ambient_light_color = Color(0.7, 0.74, 0.85); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_energy = 0.8; env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; w.add_child(env)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 40
	cam.look_at_from_position(Vector3(3, 14, 34), Vector3(3, 2.5, 0))
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out)
	cam.look_at_from_position(Vector3(-8, 3.5, 12), Vector3(-10, 3.0, 0))
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_nah.png"))
	quit()
