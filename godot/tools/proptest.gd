extends Node3D
## Testbild: Requisiten nebeneinander (Argument --props=a,b,c) + Spielerfigur als Größenvergleich
func _ready() -> void:
	var names: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--props="): names = a.substr(8).split(",")
	var c := Character.make({"male": true, "outfit": "Peasant", "hair": "SimpleParted", "hair_color": "braun"})
	c.position = Vector3(-1.2, 0, 0); add_child(c)
	var x := 0.0
	for n in names:
		var s: Node3D = preload("res://scripts/axe.gd").make() if n == "axe" else (load("res://assets/props/" + n) as PackedScene).instantiate()
		add_child(s); var aabb := AABB(); var first := true
		for mi in s.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			aabb = b if first else aabb.merge(b); first = false
			print(n, " Teil ", mi.name, " Dreiecke ", _tris((mi as MeshInstance3D).mesh))
		print(n, " Größe ", aabb.size)
		s.position = Vector3(x - aabb.position.x, -aabb.position.y, 0); x += aabb.size.x + 0.4
	var cam := Camera3D.new(); cam.position = Vector3(x * 0.4, 1.1, 3.2); cam.fov = 45; add_child(cam); cam.look_at(Vector3(x * 0.4, 0.7, 0))
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 30, 0); add_child(l)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.55, 0.7, 0.85); e.environment.ambient_light_color = Color(0.55, 0.58, 0.8); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; add_child(e)
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/godot/props.png")
	get_tree().quit()

func _tris(m: Mesh) -> int:
	var t := 0
	for i in m.get_surface_count():
		var ix = m.surface_get_arrays(i)[Mesh.ARRAY_INDEX]
		t += (ix.size() if ix != null else (m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t
