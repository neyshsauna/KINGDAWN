extends Node3D
## Testbild für Blender-Ausrüstung: --gear=res://...glb  (4 Ansichten + Gehen)
func _ready() -> void:
	var gear := "res://assets/gear/Cape_Male.glb"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gear="): gear = a.substr(7)
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.45, 0.08, 0.1); mat.roughness = 0.9; mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rots := [180, 135, 90, 0]
	for i in 5:
		var c := Character.make({"male": true, "outfit": "Ranger", "hide": ["Hood"], "hair": "SimpleParted"})
		c.attach_gear(gear, mat)
		c.position = Vector3((i - 2) * 1.3, 0, 0); c.rotation_degrees.y = rots[i] if i < 4 else 150; add_child(c)
		if i == 4: c.play("Jog_Fwd", 0.0); c.anim.seek(0.3, true)
		else: c.play("Idle", 0.0); c.anim.seek(0.5, true)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.2, 6.2); cam.fov = 40; add_child(cam); cam.look_at(Vector3(0, 0.95, 0))
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 30, 0); l.shadow_enabled = true; add_child(l)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.62, 0.68, 0.74); e.environment.ambient_light_color = Color(0.55, 0.58, 0.75); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; add_child(e)
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/godot/gear.png")
	get_tree().quit()
