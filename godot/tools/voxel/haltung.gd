extends SceneTree
## Haltung der Waffen an der Figur (weapons.hold) je Bewegung: godot --path . -s tools/voxel/haltung.gd -- <ausgabe.png> [Waffen] [Bewegungen] [Blickwinkel]
## „messen“ statt Bild: mittlere Lage des Handknochens je Clip (für weapons.POSEN)
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var P = load("res://scripts/player.gd").new(); var W = load("res://scripts/weapons.gd"); var A = load("res://scripts/axe.gd"); var PA = load("res://scripts/pk_anim.gd")
	var wf: Array = Array((a[1] if a.size() > 1 else "sword,gsword,axe,pick,spear,club,whammer,bow,xbow,musket").split(",")); var bw: Array = Array((a[2] if a.size() > 2 else "Idle,Walk,Jog_Fwd,Sword_Block").split(",")); var wi := float(a[3]) if a.size() > 3 else 0.5
	var w := Node3D.new(); root.add_child(w)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); g.mesh = pm; var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.62, 0.5, 0.3); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.6, 0); sun.shadow_enabled = true; w.add_child(sun)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.66, 0.78, 0.9); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.78, 0.88); e.ambient_light_energy = 0.55; we.environment = e; w.add_child(we)
	var lk := {"male": true, "k_frisur": "kurz", "k_haut": 1, "k_kleid": 0, "hair_color": "schwarz", "name": "A"}
	var cam := Camera3D.new(); w.add_child(cam); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = bw.size() * 2.3
	var alle := []
	for z in bw.size(): for i in wf.size():
		var k: String = wf[i]; var ch = load("res://scripts/character.gd").make(lk.duplicate()); w.add_child(ch); PA.install(ch)
		ch.position = Vector3(i * 1.9, 0, 0) + Vector3(0, -z * 2.3, 0); ch.rotation.y = wi
		var b := StaticBody3D.new(); b.free()
		var n: Node3D
		match k:
			"axe": n = A.make()
			"pick": n = A.make_pick()
			"bow": n = P._bow()
			"xbow": n = P._xbow()
			"musket", "rifle": n = P._gun(k)
			_: n = W.make(k)
		var ba := BoneAttachment3D.new(); ba.bone_name = W.knochen(k); ch.skel.add_child(ba); W.hold(n, k); ba.add_child(n)
		if not k in P.TWO_HAND: var bl := BoneAttachment3D.new(); bl.bone_name = "lowerarm_l"; ch.skel.add_child(bl); bl.add_child(W.strap(W.shield("round", Color(0.5, 0.33, 0.18))))
		alle.append([ch, bw[z], i])
	for k in 3: await process_frame
	for q0 in alle:
		var ch = q0[0]; ch.play(q0[1], 0.0)
		if a[0] == "messen":
			if q0[2] > 0: continue
			ch.rotation = Vector3.ZERO
			var an: Animation = ch.anim.get_animation(ch.anim.current_animation)
			for bn in ["hand_r", "lowerarm_l"]:
				var bi: int = ch.skel.find_bone(bn); if bi < 0: print("M kein ", bn); continue
				var mx := Vector3.ZERO; var my := Vector3.ZERO; var ps := []; var ys := []
				for t in 12:
					ch.anim.seek(float(OS.get_environment("ZEIT")) if OS.has_environment("ZEIT") else an.length * t / 12.0, true); ch.skel.force_update_all_bone_transforms(); var tf: Transform3D = ch.global_transform.affine_inverse() * ch.skel.global_transform * ch.skel.get_bone_global_pose(bi); var o := tf.basis.orthonormalized()
					mx += o.x; my += o.y; ps.append(tf.origin.snappedf(0.01)); ys.append(o.y.snappedf(0.1))
				var y := my.normalized(); var x := (mx - y * mx.dot(y)).normalized()
				print("M ", q0[1], " ", ch.cur, " ", bn, " x ", x.snappedf(0.01), " y ", y.snappedf(0.01), " z ", x.cross(y).snappedf(0.01), " ort ", ps[0], ps[3], ps[6], ps[9], " y-Spanne ", ys[0], ys[3], ys[6], ys[9])
		ch.anim.seek(float(OS.get_environment("ZEIT")) if OS.has_environment("ZEIT") else 0.2, true); ch.anim.pause()
	if a[0] == "messen": quit(); return
	g.visible = false
	cam.look_at_from_position(Vector3((wf.size() - 1) * 0.95, 0.95 - (bw.size() - 1) * 1.15, 20), Vector3((wf.size() - 1) * 0.95, 0.95 - (bw.size() - 1) * 1.15, 0))
	for k in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png(a[0]); P.free(); quit()
