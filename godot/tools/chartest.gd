extends Node3D
## Testbild: zusammengebaute Figuren in verschiedenen Animationen
func _ready() -> void:
	var setups := [
		[{"male": true, "outfit": "Peasant", "hair": "SimpleParted", "beard": true, "hair_color": "dunkelbraun"}, "Idle"],
		[{"male": false, "outfit": "Peasant", "hair": "Buns", "hair_color": "rot"}, "Walk"],
		[{"male": true, "outfit": "Ranger", "hair": ""}, "Jog_Fwd"],
		[{"male": false, "outfit": "Ranger", "hair": "Long", "hair_color": "blond"}, "Sprint"],
		[{"male": true, "outfit": "Peasant", "hair": "Buzzed", "skin": "Dark", "hair_color": "schwarz"}, "TreeChopping"],
	]
	for i in setups.size():
		var c := Character.make(setups[i][0])
		c.position = Vector3((i - 2) * 1.15, 0, 0); add_child(c)
		c.play(setups[i][1], 0.0)
		c.anim.seek(0.35, true)
		if i == 0: print("Animationen: ", c.anim_names())
		print(setups[i][1], " -> ", c.cur)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.3, 4.6); cam.fov = 50; add_child(cam); cam.look_at(Vector3(0, 0.95, 0))
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-35, 25, 0); l.light_energy = 1.3; add_child(l)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.55, 0.7, 0.85); e.environment.ambient_light_color = Color(0.55, 0.58, 0.8); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; add_child(e)
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/godot/chars.png")
	get_tree().quit()
