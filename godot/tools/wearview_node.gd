extends Node3D
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args(): if "=" in a: args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.56, 0.68, 0.8)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.78, 0.8, 0.86); e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-42, -30, 0); sun.light_energy = 1.25; sun.shadow_enabled = true; add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.42, 0.5, 0.3); g.material_override = gm; add_child(g)
	var realm = load("res://scripts/realm.gd").new()
	var crest: Texture2D = realm.arms_tex()
	var cam := Camera3D.new(); cam.fov = 30; add_child(cam)
	var W = load("res://scripts/wear.gd")
	var i := 0
	for fig in String(args.get("figuren", "Hunter")).split(","):
		for sdef in String(args.get("sets", "arm2")).split(","):
			var c = load("res://scripts/pk_char.gd").new(); add_child(c); c.build({"pk": fig, "sc": 1.0, "hide": ""})
			c.play(String(args.get("anim", "Idle")), 0.0); c.anim.seek(float(args.get("t", "0.5")), true)
			var st := {"arm": "arm2" if "arm2" in sdef else ("arm" if sdef.begins_with("arm") and not "arm2" in sdef else ""), "hat": "hat" in sdef, "coat": "coat" in sdef, "boot": "boot" in sdef,
				"shb": "shield2" if "shb" in sdef else "", "c1": realm.my_col(), "c2": Color(0.9, 0.8, 0.4), "crest": crest}
			W.apply(c, st)
			for v in [Vector3(0.35, 0.18, 1), Vector3(-0.6, 0.2, -1)]:
				cam.position = Vector3(0, 0.95, 0) + v.normalized() * float(args.get("dist", "4.6")); cam.look_at(Vector3(0, 0.9, 0))
				await get_tree().process_frame; await get_tree().process_frame; await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s_%d.png" % [args.get("out", "/tmp/wv"), i]); i += 1
			c.queue_free()
	get_tree().quit()
