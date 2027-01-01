extends SceneTree
## Ziegelei (47) und Stahlwerk (48): Halle mit Ofen davor, je Gesamt und nah. godot --path . -s tools/voxel/werkofen.gd -- <ausgabe.png> [Tag 1/Nacht 0]
const Pieces := preload("res://scripts/pieces.gd")
const VoxMesh := preload("res://scripts/vox_mesh.gd")
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var out: String = a[0]; var tag := a.size() < 2 or a[1] != "0"
	var w := Node3D.new(); root.add_child(w)
	for i in 2:
		var n: Node3D = Pieces.works(["47", "48"][i]); n.position = Vector3(i * 12.0, 0, 0); w.add_child(n)
		for m in n.find_children("*", "MeshInstance3D", true, false): VoxMesh.vox_one(m)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 40); g.mesh = pm; g.position.y = -0.01
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.36, 0.42, 0.24); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.75, 0.6, 0); sun.shadow_enabled = true; sun.light_energy = 1.0 if tag else 0.05; sun.light_color = Color(1.0, 0.93, 0.82); w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.62, 0.76, 0.9) if tag else Color(0.03, 0.04, 0.08)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.7, 0.74, 0.85) if tag else Color(0.15, 0.18, 0.3); env.environment.ambient_light_energy = 0.5 if tag else 0.2; env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; w.add_child(env)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 50
	for k in 6: await process_frame
	var shots := [["ziegel", Vector3(9.5, 3.2, 6.0), Vector3(3.0, 1.0, 0.0)], ["stahl", Vector3(21.5, 3.6, 6.5), Vector3(15.0, 1.3, 0.2)]]
	for sh in shots:
		cam.look_at_from_position(sh[1], sh[2])
		for k in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_%s.png" % sh[0]))
	quit()
