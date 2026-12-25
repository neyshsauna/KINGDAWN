extends Node3D
## Werkzeughaltung prüfen: Figur mit Werkzeug in der rechten Hand (wie settler._show_tool), Clip zu 4 Zeitpunkten.
## Argumente: out=<präfix> sets=axe:TreeChopping:180,hoe:Farm_Harvest:90 (Werkzeug:Animation:Drehung X in Grad, „-“ = Standard)
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args(): if "=" in a: args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.62, 0.74, 0.86)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.78, 0.85); e.ambient_light_energy = 0.8
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -35, 0); sun.light_energy = 1.3; add_child(sun)
	var cam := Camera3D.new(); add_child(cam); cam.fov = 35
	var side := int(args.get("side", "0"))
	var row := 0
	for sdef in String(args.get("sets", "axe:TreeChopping:-")).split(","):
		var s := sdef.split(":")
		var c := Character.make({"male": true, "hair": "SimpleParted"}); add_child(c)
		var ba := BoneAttachment3D.new(); ba.bone_name = "hand_r"; ba.name = "Hand"; c.skel.add_child(ba)
		var tl: Node3D = load("res://scripts/settler.gd").tool_node(s[0]); ba.add_child(tl)
		c.play(s[1], 0.0)
		if s.size() > 2 and s[2] != "-":
			tl.remove_meta("poses") if tl.has_meta("poses") else null
			var r := s[2].split("/"); tl.rotation_degrees = Vector3(float(r[0]), float(r[1]) if r.size() > 1 else 0.0, float(r[2]) if r.size() > 2 else 0.0)
		var ln: float = c.anim.current_animation_length
		for i in 4:
			c.anim.seek(ln * i / 4.0, true)
			var tgt := Vector3(0, 0.8, 0)
			cam.position = tgt + ([Vector3(3.2, 0.3, 0), Vector3(0, 0.3, 3.2), Vector3(2.3, 0.6, 2.3)][side]); cam.look_at(tgt)
			await get_tree().process_frame; await get_tree().process_frame; await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%d_%d.png" % [args.get("out", "/tmp/tt"), row, i])
		c.queue_free(); row += 1
	get_tree().quit()
