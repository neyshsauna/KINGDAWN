extends SceneTree
## Häuser von außen: Reihe mit allen Dacharten, nah Dach + Schornstein, Tür, Innenwand. godot --path . -s tools/voxel/aussenbogen.gd -- <ausgabe.png>
const House := preload("res://scripts/house.gd")
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var w := Node3D.new(); root.add_child(w)
	var maße := [[4, 6, 0], [6, 6, 1], [4, 4, 0], [6, 8, 0], [4, 6, 1], [6, 6, 0]]
	var hs: Array[Node3D] = []
	for i in maße.size():
		var m: Array = maße[i]
		var h: Node3D = House.make(m[0], m[1], "plaster" if i != 3 else "brick", "wohnen", m[2]); h.position = Vector3(i * 10.0, 0, 0); w.add_child(h); hs.append(h)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(140, 60); g.mesh = pm; g.position = Vector3(25, -0.01, 0)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.3, 0.45, 0.2); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.75, 0.6, 0); sun.shadow_enabled = true; sun.light_color = Color(1.0, 0.93, 0.82); w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.62, 0.76, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.7, 0.74, 0.85); env.environment.ambient_light_energy = 0.5; env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; w.add_child(env)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 55
	for k in 6: await process_frame
	var shots := [["reihe", Vector3(25, 9, 26), Vector3(25, 2.5, 0)], ["dach", Vector3(13, 9.5, -6), Vector3(10, 5.5, 0)], ["dach2", Vector3(48, 8, 7), Vector3(50, 4.5, 0)],
		["tuer", Vector3(0.2, 1.4, 5.6), Vector3(-1.4, 1.1, 3.0)], ["innen", Vector3(0.6, 1.5, 1.6), Vector3(-1.9, 1.3, -1.5)], ["schorn", Vector3(5.5, 8.0, -4.5), Vector3(1.0, 5.0, -2.4)]]
	for sh in shots:
		cam.look_at_from_position(sh[1], sh[2])
		for k in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_%s.png" % sh[0]))
	quit()
