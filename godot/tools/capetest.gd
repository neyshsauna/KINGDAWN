extends Node3D
const Outfits := preload("res://scripts/outfits.gd")
func _ready() -> void:
	var i := 0
	for male in [true, false]:
		for anim in ["", "Idle"]:
			var c := Character.make(Outfits.role("koenig", {"male": male, "hair": "Buns"}))
			c.position = Vector3((i - 1.5) * 1.6, 0, 0); c.rotation_degrees.y = 180; add_child(c)
			if anim == "": c.anim.stop(); c.skel.reset_bone_poses()
			i += 1
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.2, 6.5); cam.fov = 40; add_child(cam); cam.look_at(Vector3(0, 1.0, 0))
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-35, 25, 0); add_child(l)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.55, 0.7, 0.85); e.environment.ambient_light_color = Color(0.6, 0.6, 0.7); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; add_child(e)
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/godot/cape.png")
	get_tree().quit()
