extends SceneTree
## Ego-Kampf ansehen: je Hieb acht Phasen mit Klingenspur, Gegner in Kampfabstand, dazu Schild gesenkt/gehoben/getroffen.
## godot --path . -s tools/voxel/hiebbogen.gd -- <ausgabe.png> [waffe] [schild] [abstand]
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var wf: String = a[1] if a.size() > 1 else "sword"; var sk: String = a[2] if a.size() > 2 else "shield"; var ab := float(a[3]) if a.size() > 3 else 1.95
	var P = load("res://scripts/player.gd"); var EK = load("res://scripts/ego_kampf.gd"); var VH = load("res://scripts/vox_hand.gd"); var W = load("res://scripts/weapons.gd")
	var w := Node3D.new(); root.add_child(w)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); g.mesh = pm; var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.36, 0.5, 0.22); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.7, 0); sun.light_color = Color(1, 0.94, 0.84); sun.shadow_enabled = true; w.add_child(sun)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.6, 0.76, 0.92); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.72, 0.76, 0.86); e.ambient_light_energy = 0.55; e.tonemap_mode = Environment.TONE_MAPPER_ACES; we.environment = e; w.add_child(we)
	var gg: Node3D = load("res://scripts/character.gd").make(load("res://scripts/outfits.gd").role("bandit", {"male": true, "hair": "Buzzed", "skin": "Light", "hair_color": "braun"})); w.add_child(gg); gg.position = Vector3(0, 0, -ab)
	if gg.get("anim"): gg.play("Idle")
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 70; cam.position = Vector3(0, 1.62, -0.12); cam.rotation.x = -0.08; cam.current = true
	var haut := Color(0.78, 0.56, 0.4); var h: Node3D = P.vm_hand(wf, W.make(wf), haut); cam.add_child(h)
	var rr: Array = P.vm_arm_meshes([Color(0.27, 0.47, 0.24), 0.0, 0.85], haut); var rl: Array = P.vm_arm_meshes([Color(0.27, 0.47, 0.24), 0.0, 0.85], haut)
	for n in rr + rl: cam.add_child(n)
	var sl: Node3D = EK.schild(sk); cam.add_child(sl); var fl: Node3D = VH.faust(haut); fl.scale = Vector3(-1, 1, 1); fl.rotation.z = PI * 0.5; fl.position = Vector3(0, 0, 0.02); sl.add_child(fl)
	var sp: MeshInstance3D = EK.spur(); cam.add_child(sp); var H := 0.43; var ruhe: Transform3D = EK.lage(EK.RUHE); var von := ruhe
	var ph := [0.0, 0.16, 0.25, 0.34, 0.43, 0.50, 0.60, 0.80]; var bilder := []
	for z in 4:
		for i in 8:
			var p: float = ph[i]; var s := 0.0; var b := 0.0; var st := 0.0
			if z < 3:
				h.transform = EK.hieb(z, p, H, von, false); s = smoothstep(0.0, H, p) if p < H else 1.0 - smoothstep(H, 1.0, p); EK.spur_zeichnen(sp, z, p, H, von, 0.62, Color(1, 1, 1, 0.42))
				cam.rotation = Vector3(-0.08, 0, 0) + (EK.KAMERA[z] as Vector3) * EK.schwung(p, H)
			else:
				EK.spur_zeichnen(sp, 0, -1.0, H, von, 0.62, Color.WHITE); cam.rotation = Vector3(-0.08, 0, 0); b = smoothstep(0.0, 1.0, minf(i / 3.0, 1.0)); st = [0, 0, 0, 0, 1.0, 0.6, 0.3, 0][i]
				h.transform = ruhe; h.position += Vector3(0.10, -0.08, 0.06) * b
			sl.transform = EK.schild_lage(b, s, st)
			P._vm_rod(rr[0], P.VM_SHOULDER, h.transform * Vector3(0.012, 0.03, 0.02), 1.0); P._vm_rod(rr[1], P.VM_SHOULDER, h.transform * Vector3(0.012, 0.03, 0.02), 0.85)
			P._vm_rod(rl[0], P.VM_SCHULTER_L, sl.transform * Vector3(0, 0, 0.05), 1.0); P._vm_rod(rl[1], P.VM_SCHULTER_L, sl.transform * Vector3(0, 0, 0.05), 0.85)
			for k in 3: await process_frame
			await RenderingServer.frame_post_draw; bilder.append(root.get_viewport().get_texture().get_image())
	var bw: int = bilder[0].get_width(); var bh: int = bilder[0].get_height(); var o := Image.create(bw * 8, bh * 4, false, Image.FORMAT_RGB8)
	for i in 32: bilder[i].convert(Image.FORMAT_RGB8); o.blit_rect(bilder[i], Rect2i(0, 0, bw, bh), Vector2i((i % 8) * bw, int(i / 8.0) * bh))
	o.save_png(a[0]); quit()
