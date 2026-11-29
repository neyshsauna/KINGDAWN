extends Node3D
## Zeigt die Farbgruppen der Outfit-Texturen auf den Figuren (Zuordnung Stoff/Leder/Metall/Haut)
func _ready() -> void:
	var labs := {"MI_Peasant": _tex("/tmp/claude-0/godot/peasant_lab.png"), "MI_Ranger": _tex("/tmp/claude-0/godot/ranger_lab.png")}
	var sets := [["Peasant", true], ["Peasant", false], ["Ranger", true], ["Ranger", false]]
	for i in 8:
		var s: Array = sets[i % 4]
		var c := Character.make({"male": s[1], "outfit": s[0], "hair": ""})
		c.position = Vector3((i % 4 - 1.5) * 1.3, 0, 0); c.rotation_degrees.y = 0 if i < 4 else 180
		if i >= 4: c.position.z = -3.0; c.position.x += 0.0
		add_child(c); c.play("Idle", 0.0); c.anim.seek(0.5, true)
		for mi in c.skel.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for k in m.mesh.get_surface_count():
				var mat := m.mesh.surface_get_material(k)
				if mat and labs.has(mat.resource_name):
					var u := StandardMaterial3D.new(); u.albedo_texture = labs[mat.resource_name]; u.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					u.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					m.set_surface_override_material(k, u)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.1, 5.2); cam.fov = 55; add_child(cam); cam.look_at(Vector3(0, 0.9, -1.0))
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.3, 0.3, 0.3); add_child(e)
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/godot/labels3d.png")
	get_tree().quit()
func _tex(p: String) -> Texture2D:
	return ImageTexture.create_from_image(Image.load_from_file(p))
