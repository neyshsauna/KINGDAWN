extends Node3D
# Kontaktbogen: alle Naturmodelle in einem Raster rendern
func _ready():
	var dir: String = "nature"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="): dir = a.substr(6)
	var files := []
	for f in DirAccess.get_files_at("res://assets/" + dir):
		if f.ends_with(".gltf") or f.ends_with(".glb"): files.append(f)
	files.sort()
	var cols := 9
	for i in files.size():
		var s: Node3D = load("res://assets/" + dir + "/" + files[i]).instantiate()
		var aabb := AABB(); var first := true
		for m in s.find_children("*", "MeshInstance3D", true, false):
			var bb: AABB = m.get_aabb(); bb = m.transform * bb
			aabb = bb if first else aabb.merge(bb); first = false
		var sc: float = 2.0 / max(aabb.size.x, max(aabb.size.y, aabb.size.z), 0.01)
		s.scale = Vector3.ONE * sc
		s.position = Vector3((i % cols) * 2.6, -aabb.position.y * sc, (i / cols) * 2.8)
		add_child(s)
		var ap: AnimationPlayer = s.find_child("AnimationPlayer", true, false)
		if ap:
			var pick := ""
			for an in ap.get_animation_list():
				if pick == "" or (an.to_lower().contains("walk") and not an.to_lower().contains("carry")): pick = an
			if pick != "": ap.play(pick); ap.seek(0.3, true)
		var l := Label3D.new(); l.text = files[i].get_basename(); l.font_size = 22; l.pixel_size = 0.004; l.position = s.position + Vector3(0, -0.15, 1.1); l.rotation_degrees.x = -50; add_child(l)
	var c := Camera3D.new(); add_child(c); c.position = Vector3(10.4, 9, 22); c.look_at(Vector3(10.4, 0.5, 5.0)); c.fov = 62
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-55, 30, 0); add_child(sun)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.85, 0.87, 0.9); e.environment.ambient_light_color = Color(0.7, 0.7, 0.75); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; add_child(e)
	for f in 6: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/godot/sheet_" + dir + ".png"); get_tree().quit()
