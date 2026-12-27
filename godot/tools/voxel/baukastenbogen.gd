extends SceneTree
## Würfel-Charakter-Baukasten: viele Aussehen nebeneinander (vorn und hinten)
## godot --path . -s tools/voxel/baukastenbogen.gd -- <ausgabe.png>
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/baukasten.png"
	var w := Node3D.new(); root.add_child(w)
	var looks := [
		{"male": true, "k_bau": 1, "k_haut": 0, "k_augen": 0, "k_frisur": "kurz", "k_bart": "", "k_kleid": 0, "hair_color": "braun"},
		{"male": true, "k_bau": 2, "k_haut": 2, "k_augen": 1, "k_frisur": "glatze", "k_bart": "voll", "k_kleid": 1, "hair_color": "schwarz"},
		{"male": true, "k_bau": 0, "k_haut": 1, "k_augen": 2, "k_frisur": "seite", "k_bart": "stoppeln", "k_kleid": 2, "hair_color": "blond"},
		{"male": true, "k_bau": 1, "k_haut": 3, "k_augen": 1, "k_frisur": "locken", "k_bart": "kinn", "k_kleid": 3, "hair_color": "schwarz"},
		{"male": true, "k_bau": 2, "k_haut": 1, "k_augen": 3, "k_frisur": "lang", "k_bart": "lang", "k_kleid": 6, "hair_color": "grau"},
		{"male": true, "k_bau": 1, "k_haut": 0, "k_augen": 0, "k_frisur": "irokese", "k_bart": "schnauz", "k_kleid": 4, "hair_color": "rot"},
		{"male": false, "k_bau": 1, "k_haut": 0, "k_augen": 2, "k_frisur": "zopf", "k_kleid": 1, "hair_color": "rot"},
		{"male": false, "k_bau": 0, "k_haut": 2, "k_augen": 1, "k_frisur": "dutt", "k_kleid": 7, "hair_color": "dunkelbraun"},
		{"male": false, "k_bau": 1, "k_haut": 4, "k_augen": 1, "k_frisur": "locken", "k_kleid": 5, "hair_color": "schwarz"},
		{"male": false, "k_bau": 2, "k_haut": 1, "k_augen": 0, "k_frisur": "lang", "k_kleid": 2, "hair_color": "blond"},
		{"male": false, "k_bau": 1, "k_haut": 3, "k_augen": 3, "k_frisur": "pferd", "k_kleid": 3, "hair_color": "braun"},
		{"male": false, "k_bau": 0, "k_haut": 1, "k_augen": 0, "k_frisur": "kurz", "k_kleid": 0, "hair_color": "grau"}]
	var x := -float(looks.size() - 1) * 0.55
	for i in looks.size():
		for back in 2:
			var c := PkChar.new(); w.add_child(c)
			var p: Dictionary = PkChar.from_look(looks[i])
			c.build(p)
			c.position = Vector3(x, 0, -1.6 * back); c.rotation.y = PI * back
			c.play("Idle", 0.0)
		x += 1.1
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(40, 20); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.42, 0.55, 0.3); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.7, 0.5, 0); sun.shadow_enabled = true; sun.light_energy = 1.3; w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.62, 0.76, 0.9)
	env.environment.ambient_light_color = Color(0.7, 0.74, 0.85); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_energy = 0.8; env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; w.add_child(env)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 22
	for part in 3:   # je vier Figuren nah, vorn
		var cx := -float(looks.size() - 1) * 0.55 + part * 4 * 1.1 + 1.65
		cam.look_at_from_position(Vector3(cx, 1.3, 7.5), Vector3(cx, 0.9, 0))
		for k in 12: await process_frame
		root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_%d.png" % part))
	cam.look_at_from_position(Vector3(0, 1.4, -14.0), Vector3(0, 0.9, -1.6))   # alle von hinten
	for k in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_hinten.png"))
	quit()
