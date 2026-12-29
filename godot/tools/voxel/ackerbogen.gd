extends SceneTree
## Feldpflanzen im Würfelstil: Zeilen = Weizen, Karotte, Rübe, Kürbis; Spalten = Stufe 1–4. godot --path . -s tools/voxel/ackerbogen.gd -- <ausgabe.png>
const P := preload("res://scripts/pieces.gd")
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var w := Node3D.new(); root.add_child(w)
	var crops := ["wheat", "carrot", "potato", "pumpkin"]
	for ci in 4:
		for st in range(1, 5):
			var o := Vector3((st - 1) * 2.6, 0, ci * 2.6)
			var soil := {}
			for x in 16:
				for z in 16:
					var q := posmod(z, 4); var wall := q == 1 or q == 2
					soil[Vector3i(x, 0, z)] = Color(0.33, 0.25, 0.17) if wall else Color(0.21, 0.155, 0.11)
					if wall: soil[Vector3i(x, 1, z)] = Color(0.33, 0.25, 0.17)
			var sm := MeshInstance3D.new(); sm.mesh = Vox.mesh_from(soil, 0.125, Vox.mat()); sm.position = o; w.add_child(sm)
			var step := 3 if crops[ci] == "pumpkin" else (1 if crops[ci] == "wheat" else 2)
			var i := 0
			for z in range(1, 16, 4):
				for x in range(0, 16, 2):
					i += 1
					if i % step != 0: continue
					var mi := MeshInstance3D.new(); mi.mesh = Vox.mesh_from(P._crop_vox(crops[ci], st, (x + z) % 3), 0.0625, Vox.mat(1.0, 0.0, 1.0, 0.03))
					mi.position = o + Vector3((x + 0.5) * 0.125, 0.25, (z + 1.0) * 0.125); mi.rotation.y = float((x * 3 + z) % 4) * PI * 0.5; w.add_child(mi)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 40); g.mesh = pm; g.position = Vector3(5, -0.01, 5)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.3, 0.45, 0.2); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.6, 0); sun.shadow_enabled = true; sun.light_energy = 1.0; sun.light_color = Color(1.0, 0.93, 0.82); w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.62, 0.76, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.7, 0.74, 0.85); env.environment.ambient_light_energy = 0.5; env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; w.add_child(env)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 38
	cam.look_at_from_position(Vector3(5, 7.5, 17), Vector3(5, 0, 4.6))
	for k in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out)
	quit()
