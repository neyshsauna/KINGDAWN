extends Node3D
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args(): if "=" in a: args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.62, 0.74, 0.86)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.78, 0.85); e.ambient_light_energy = 0.6
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, -35, 0); sun.light_energy = 1.2; sun.shadow_enabled = true; add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.4, 0.33, 0.24); g.material_override = gm; add_child(g)
	var P = load("res://scripts/pieces.gd"); var r := RandomNumberGenerator.new(); r.seed = 3
	var cam := Camera3D.new(); add_child(cam); cam.fov = 40
	var i := 0
	for t in String(args.get("teile", "bedroll")).split(","):
		var p: Node3D = P.tent(r) if t == "tent" else P.call(t)
		add_child(p)
		var d := 2.4 if t == "bedroll" else 6.0
		for v in [Vector3(1, 0.7, 1), Vector3(-1, 0.5, 0.4)]:
			cam.position = v.normalized() * d + Vector3(0, 0.3, 0); cam.look_at(Vector3(0, 0.3 if t == "bedroll" else 0.9, 0))
			await get_tree().process_frame; await get_tree().process_frame; await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%d.png" % [args.get("out", "/tmp/pv"), i]); i += 1
		p.queue_free()
	get_tree().quit()
