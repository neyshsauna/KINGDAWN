extends SceneTree
## Werkzeug in Bewegung: eine Figur, 8 Phasen über die ganze Animation, oben von vorn, unten von der Seite
## godot --path . -s tools/voxel/griffbogen.gd -- <ausgabe.png> <werkzeug> <animation> [rolle]
const Wear := preload("res://scripts/wear.gd")
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]; var k: String = a[1]; var an: String = a[2]; var rolle: String = a[3] if a.size() > 3 else "Hunter"
	var w := Node3D.new(); root.add_child(w)
	var W := load("res://scripts/weapons.gd")
	var figs := []
	for i in 16:
		var c := PkChar.new(); w.add_child(c)
		var p: Dictionary = PkChar.from_look({"male": true, "k_bau": 1, "k_haut": 1, "k_frisur": "kurz", "k_bart": "kinn", "k_kleid": 2, "hair_color": "braun"}) if rolle == "Spieler" else {"pk": rolle, "sc": 1.0, "hide": "", "seed": 5}
		c.build(p); c.set_meta("pk_p", p)
		if a.size() > 4: Wear.apply(c, {"z": int(a[4]), "k": a[4]})
		var ba := BoneAttachment3D.new(); ba.bone_name = "hand_r"; c.skel.add_child(ba)
		if k != "":
			var t: Node3D = load("res://scripts/settler.gd").tool_node(k) if k in ["axe", "pick", "ham", "hoe"] else W.hold(W.make(k), k)
			if OS.get_environment("KD_POSE") != "":   # Lage für diese Animation ausprobieren
				var q := OS.get_environment("KD_POSE").split(","); var ps: Dictionary = t.get_meta("poses", {"_": t.rotation_degrees})
				ps["spear_stoss"] = Vector3(float(q[0]), float(q[1]), float(q[2])); t.set_meta("poses", ps)
			ba.add_child(t)
		c.position = Vector3((i % 8) * 1.6, 0, -40.0 * (i / 8)); c.rotation.y = 0.0 if i < 8 else PI / 2
		load("res://scripts/pk_anim.gd").install(c)
		c.play(an, 0.0); figs.append(c)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 120); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.42, 0.55, 0.3); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.7, 0.5, 0); sun.shadow_enabled = true; sun.light_energy = 1.3; w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.62, 0.76, 0.9)
	env.environment.ambient_light_color = Color(0.7, 0.74, 0.85); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_energy = 0.8; w.add_child(env)
	for i in 10: await process_frame
	var ln: float = (figs[0] as PkChar).anim.current_animation_length
	for i in 16: (figs[i] as PkChar).anim.seek(ln * float(i % 8) / 8.0, true); (figs[i] as PkChar).anim.pause()
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 30
	for row in 2:
		cam.look_at_from_position(Vector3(5.6, 1.4, -40.0 * row + 9.0), Vector3(5.6, 0.9, -40.0 * row))
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_%d.png" % row))
	print("Länge ", ln)
	quit()
