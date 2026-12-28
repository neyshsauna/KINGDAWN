extends SceneTree
## Eigene Figur je Fortschrittsstufe (0 Gestrandet … 4 Königreich) und je Rang im Volk-Modus (Römer, Osmanen)
## godot --path . -s tools/voxel/stufenbogen.gd -- <ausgabe.png>   → _stufen.png, _hinten.png, _rom.png, _osm.png
const Wear := preload("res://scripts/wear.gd")
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/stufen.png"
	var w := Node3D.new(); root.add_child(w)
	var mann := {"male": true, "k_bau": 1, "k_haut": 1, "k_augen": 0, "k_frisur": "kurz", "k_bart": "kinn", "k_kleid": 2, "hair_color": "braun"}
	var frau := {"male": false, "k_bau": 1, "k_haut": 0, "k_augen": 2, "k_frisur": "zopf", "k_kleid": 1, "hair_color": "rot"}
	var reihen := []   # [Look, st, Volk-Daten, Zeile]
	for z in 5:
		reihen.append([mann, {"z": z, "c1": Color(0.6, 0.14, 0.12)}, {}, 0, z])
		reihen.append([frau, {"z": z, "c1": Color(0.2, 0.3, 0.6)}, {}, 1, z])
	var rollen := ["bauer", "wache", "wache", "ritter", "ritter", "ritter", "koenig"]
	for vk in ["rom", "osm"]:
		for rg in 7:
			var st := {"arm": "arm" if rg in [1, 2] else ("arm2" if rg in [3, 4, 5] else ""), "shb": "shield" if rg >= 1 and rg <= 5 else ""}
			reihen.append([mann, st, {"volk": vk, "rolle": rollen[rg], "rang": rg}, 2 if vk == "rom" else 3, rg])
	for r in reihen:
		for back in 1:
			var c := PkChar.new(); w.add_child(c)
			var p: Dictionary = PkChar.from_look(r[0])
			p.merge(r[2], true)
			c.build(p)
			c.set_meta("pk_p", p)
			var st: Dictionary = r[1].duplicate(); st["k"] = str(st) + str(r[2])
			Wear.apply(c, st)
			c.position = Vector3(r[4] * 1.1, 0, -20.0 * r[3])
			c.play("Idle", 0.0)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.42, 0.55, 0.3); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.7, 0.5, 0); sun.shadow_enabled = true; sun.light_energy = 1.3; w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.62, 0.76, 0.9)
	env.environment.ambient_light_color = Color(0.7, 0.74, 0.85); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_energy = 0.8; env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; w.add_child(env)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 22
	for back in 2:
		for ch in w.get_children(): if ch is PkChar: ch.rotation.y = PI * back
		for shot in [["_mann", 0.0, 2.2, 10.0], ["_frau", -20.0, 2.2, 10.0], ["_rom", -40.0, 3.3, 13.0], ["_osm", -60.0, 3.3, 13.0]]:
			cam.look_at_from_position(Vector3(shot[2], 1.3, shot[1] + shot[3]), Vector3(shot[2], 0.9, shot[1]))
			for k in 14: await process_frame
			root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "%s%s.png" % [shot[0], "_hinten" if back else ""]))
	quit()
