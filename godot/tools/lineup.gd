extends Node3D
# Testbild: alle Outfits + Basisfiguren nebeneinander, mit Animation aus der UAL (falls Knochen passen)
func _ready() -> void:
	var files := ["Male_Peasant", "Female_Peasant", "Male_Ranger", "Female_Ranger", "Superhero_Male_FullBody", "Superhero_Female_FullBody"]
	var lib: AnimationLibrary = null
	var ual: Node = (load("res://assets/anim/UAL1_Standard.glb") as PackedScene).instantiate()
	var ap0: AnimationPlayer = ual.find_child("AnimationPlayer", true, false)
	var names: PackedStringArray = ap0.get_animation_list()
	print("UAL1 Animationen: ", names.size(), " z.B. ", names.slice(0, 12))
	for i in files.size():
		var s: Node3D = (load("res://assets/characters/%s.gltf" % files[i]) as PackedScene).instantiate()
		s.position = Vector3((i - 2.5) * 1.1, 0, 0); add_child(s)
		var sk: Skeleton3D = s.find_child("Skeleton3D", true, false)
		print(files[i], " Knochen: ", sk.get_bone_count() if sk else -1)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.2, 5.2); cam.fov = 50; add_child(cam); cam.look_at(Vector3(0, 0.95, 0))
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 30, 0); add_child(l)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.55, 0.7, 0.85); e.environment.ambient_light_color = Color(0.6, 0.62, 0.75); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; add_child(e)
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/godot/lineup.png")
	get_tree().quit()
