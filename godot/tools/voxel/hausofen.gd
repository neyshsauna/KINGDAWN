extends SceneTree
## Vorher/Nachher: ein Wohnhaus und der Schmelzofen nah. godot --path . -s tools/voxel/hausofen.gd -- <ausgabe.png>
const House := preload("res://scripts/house.gd")
const VoxMesh := preload("res://scripts/vox_mesh.gd")
const Pieces := preload("res://scripts/pieces.gd")
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var w := Node3D.new(); root.add_child(w)
	var h: Node3D = House.make(4, 6, "plaster", "wohnen", 1); w.add_child(h)
	var f: Node3D = Pieces.furnace(); f.position = Vector3(6.5, 0, 1.5); w.add_child(f)
	if not f.has_meta("voxfertig"):
		for m in f.find_children("*", "MeshInstance3D", true, false): VoxMesh.vox_one(m)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 40); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.42, 0.55, 0.3); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.75, 0.6, 0); sun.shadow_enabled = true; sun.light_energy = 1.0; sun.light_color = Color(1.0, 0.93, 0.82); w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.62, 0.76, 0.9)
	env.environment.ambient_light_color = Color(0.7, 0.74, 0.85); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_energy = 0.5; env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; w.add_child(env)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 40
	cam.look_at_from_position(Vector3(9, 5.5, 11), Vector3(1.5, 2.2, 0))
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_haus.png"))
	cam.look_at_from_position(Vector3(8.6, 1.8, 4.6), Vector3(6.5, 0.9, 1.5))
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_ofen.png"))
	quit()
