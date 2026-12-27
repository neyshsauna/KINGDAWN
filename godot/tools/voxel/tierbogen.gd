extends SceneTree
## Übersicht der Würfel-Tiere: godot --path . -s tools/voxel/tierbogen.gd -- <ausgabe.png>
const VoxMesh := preload("res://scripts/vox_mesh.gd")
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/tiere.png"
	var w := Node3D.new(); root.add_child(w)
	var x := 0.0
	for f in DirAccess.get_files_at("res://assets/animals"):
		if not (f.ends_with(".glb") or f.ends_with(".gltf")): continue
		var n: Node3D = (load("res://assets/animals/" + f) as PackedScene).instantiate()
		w.add_child(n)
		var ab := AABB(); var first := true
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var t := Transform3D.IDENTITY; var nd: Node = m
			while nd != n: t = (nd as Node3D).transform * t; nd = nd.get_parent()
			var a: AABB = t * (m as MeshInstance3D).get_aabb()
			ab = a if first else ab.merge(a); first = false
		var sc := 1.4 / maxf(maxf(ab.size.y, ab.size.x * 0.5), 0.01)
		n.scale = Vector3.ONE * sc; n.position = Vector3(x, -ab.position.y * sc, 0); x += maxf(ab.size.x, ab.size.z) * sc + 0.6
		for m in n.find_children("*", "MeshInstance3D", true, false): VoxMesh.vox_one(m)   # mit Spielgröße umwandeln
		var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
		if ap and ap.get_animation_list().size() > 0:
			var nm := ""
			for a in ap.get_animation_list():
				if String(a).to_lower().contains("walk"): nm = a; break
			ap.play(nm if nm != "" else ap.get_animation_list()[0]); ap.seek(0.3, true)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 20); g.mesh = pm; g.position.x = x * 0.5
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.42, 0.55, 0.3); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.7, 0.5, 0); sun.shadow_enabled = true; w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.62, 0.76, 0.9)
	env.environment.ambient_light_color = Color(0.7, 0.74, 0.85); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; w.add_child(env)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 30
	for part in 2:   # zwei Hälften, nah
		var cx := x * (0.25 + part * 0.5)
		cam.look_at_from_position(Vector3(cx, 2.2, x * 0.42), Vector3(cx, 0.7, 0))
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_%d.png" % part))
	quit()
