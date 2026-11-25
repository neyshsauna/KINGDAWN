extends Node3D
# Kontaktbogen: alle Naturmodelle in einem Raster rendern
func _ready():
	var files := []
	for f in DirAccess.get_files_at("res://assets/nature"):
		if f.ends_with(".gltf"): files.append(f)
	files.sort()
	var cols := 9
	for i in files.size():
		var s: Node3D = load("res://assets/nature/" + files[i]).instantiate()
		var aabb := AABB(); var first := true
		for m in s.find_children("*", "MeshInstance3D", true, false):
			var bb: AABB = m.get_aabb(); bb = m.transform * bb
			aabb = bb if first else aabb.merge(bb); first = false
		var sc: float = 2.0 / max(aabb.size.x, max(aabb.size.y, aabb.size.z), 0.01)
		s.scale = Vector3.ONE * sc
		s.position = Vector3((i % cols) * 2.6, -aabb.position.y * sc, (i / cols) * 2.8)
		add_child(s)
		var l := Label3D.new(); l.text = files[i].replace(".gltf", ""); l.font_size = 22; l.pixel_size = 0.004; l.position = s.position + Vector3(0, -0.15, 1.1); l.rotation_degrees.x = -50; add_child(l)
	var c := Camera3D.new(); add_child(c); c.position = Vector3(10.4, 20, 14); c.look_at(Vector3(10.4, 0, 9.5)); c.fov = 62
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-55, 30, 0); add_child(sun)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.85, 0.87, 0.9); e.environment.ambient_light_color = Color(0.7, 0.7, 0.75); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; add_child(e)
	for f in 6: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/godot/sheet.png"); get_tree().quit()
