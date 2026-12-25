extends Node3D
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args(): if "=" in a: args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55, 0.68, 0.8)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.78, 0.85); e.ambient_light_energy = 0.6
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); sun.light_energy = 1.2; add_child(sun)
	var P = load("res://scripts/player.gd"); var pl = P.new()
	var cam := Camera3D.new(); cam.fov = float(args.get("fov", "70")); add_child(cam)
	var s := float(args.get("schlag", "0"))
	var i := 0
	for k in String(args.get("teile", "sword")).split(","):
		var src: Node3D
		if k == "axe": src = load("res://scripts/axe.gd").make()
		elif k == "pick": src = load("res://scripts/axe.gd").make_pick()
		elif k == "torch": src = pl._torch()
		else: src = load("res://scripts/weapons.gd").make(k)
		var h: Node3D = P.vm_hand(k, src); cam.add_child(h)
		var hr: Vector3 = h.get_meta("hr")
		h.position = Vector3(0.3, -0.36, -0.65 - s * 0.12); h.rotation = Vector3(hr.x - s * 1.4, hr.y, hr.z + (s * 0.55 if h.get_meta("mel") else 0.0))
		var rods: Array = P.vm_arm_meshes() if h.get_meta("arm") else []
		for r in rods: cam.add_child(r)
		if rods.size() == 2:
			var fist: Vector3 = h.transform * Vector3(0, 0.03, 0)
			P._vm_rod(rods[0], Vector3(0.42, -0.8, 0.02), fist, 1.0); P._vm_rod(rods[1], Vector3(0.42, -0.8, 0.02), fist, 0.5)
		await get_tree().process_frame; await get_tree().process_frame; await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [args.get("out", "/tmp/vm"), i]); i += 1
		h.queue_free(); for r in rods: r.queue_free()
	get_tree().quit()
