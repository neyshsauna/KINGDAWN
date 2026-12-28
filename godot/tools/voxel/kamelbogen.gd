extends SceneTree
## Kamel ansehen: Stand, Gangbilder, Sattel, Tod: godot --path . -s tools/voxel/kamelbogen.gd -- <ausgabe.png>
func _initialize() -> void:
	var w := Node3D.new(); root.add_child(w)
	var i := 0
	for e in [["Idle", 0.0, 90, false], ["Idle", 0.0, 0, false], ["Idle", 0.0, 125, true], ["Idle", 0.0, 0, true], ["Walk", 0.2, 90, false], ["Walk", 0.6, 90, false], ["Run", 0.15, 90, true], ["Run", 0.45, 90, false], ["Death", 1.1, 60, false]]:
		var n: Node3D = (load("res://assets/animals/Camel.scn") as PackedScene).instantiate(); w.add_child(n)
		n.position = Vector3((i % 4) * 3.4, 0, -(i / 4) * -4.0); n.rotation_degrees.y = e[2]; n.get_node("Koerper/Sattel").visible = e[3]
		var ap: AnimationPlayer = n.get_node("AnimationPlayer"); ap.play(e[0]); ap.seek(e[1], true); ap.pause(); i += 1
	var m := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.5, 1.8, 0.3); m.mesh = bm; m.position = Vector3(-2, 0.9, 0); w.add_child(m)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 40); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.85, 0.72, 0.5); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.5, 0); sun.shadow_enabled = true; w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.62, 0.76, 0.9)
	env.environment.ambient_light_color = Color(0.7, 0.74, 0.85); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; w.add_child(env)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.look_at_from_position(Vector3(4.6, 6.0, 18.5), Vector3(4.6, 0.6, 3.0))
	for k in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]); quit()
