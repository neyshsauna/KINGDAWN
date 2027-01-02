extends SceneTree
## Schläge von außen in acht Phasen, je Waffe eine Zeile: godot --path . -s tools/voxel/schlagbogen.gd -- <ausgabe.png> [Waffen] [Blickwinkel] [Bewegung statt Schlag]
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var P = load("res://scripts/player.gd").new(); var W = load("res://scripts/weapons.gd"); var PA = load("res://scripts/pk_anim.gd")
	var wf: Array = Array((a[1] if a.size() > 1 else "hand,sword,gsword,axe,spear,club,whammer,bow,xbow").split(",")); var wi := float(a[2]) if a.size() > 2 else 0.9; var fest: String = a[3] if a.size() > 3 else ""
	var w := Node3D.new(); root.add_child(w)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.6, 0); w.add_child(sun)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.66, 0.78, 0.9); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.78, 0.88); e.ambient_light_energy = 0.55; we.environment = e; w.add_child(we)
	var alle := []
	for z in wf.size(): for i in 8:
		var k: String = String(wf[z]).rstrip("012"); var hn := int(String(wf[z]).right(1)) if wf[z] != k else -1; var ch = load("res://scripts/character.gd").make({"male": true, "k_frisur": "kurz", "k_haut": 1, "k_kleid": 2, "hair_color": "schwarz", "name": "A"}); w.add_child(ch); PA.install(ch)
		ch.position = Vector3(i * 2.3, -z * 2.3, 0); ch.rotation.y = wi
		var n: Node3D = P._neu(k)
		if n: var ba := BoneAttachment3D.new(); ba.bone_name = W.knochen(k); ch.skel.add_child(ba); W.hold(n, k); ba.add_child(n)
		if not k in P.TWO_HAND and k != "hand": var bl := BoneAttachment3D.new(); bl.bone_name = "lowerarm_l"; ch.skel.add_child(bl); bl.add_child(W.strap(W.shield("round", Color(0.5, 0.33, 0.18))))
		alle.append([ch, k, i, hn])
	for k in 3: await process_frame
	for q in alle:
		var ch = q[0]; var k: String = q[1]; var an: String = fest if fest != "" else ("Bow_Shoot" if k == "bow" else "Pistol_Shoot" if k in P.RANGED else P.WPN[k][2]); ch.play(an, 0.0)
		var L: float = ch.anim.get_animation(ch.anim.current_animation).length; var t: float = L * q[2] / 8.0
		if q[3] >= 0:   # Kombo-Hiebe mit eigenen Clips
			var eg: String = "Zwei_%d" % q[3] if k == "gsword" else ("Punch_R" if k == "hand" else "Hieb_%d" % q[3]); ch.play(eg, 0.0)
			if ch.cur in ["sword", "punch"]: t = minf(float(P.WPN[k][4]) * q[2] / 7.0 * float(P.WPN[k][5]), 1.5)
			else: t = PA.TREFF / float(P.WPN[k][3]) * float(P.WPN[k][4]) * q[2] / 7.0
		elif fest == "" and P.WPN.has(k): t = minf(float(P.WPN[k][4]) * q[2] / 7.0 * float(P.WPN[k][5]), L - 0.01)   # so weit kommt der Clip, solange der Schlag dauert
		ch.anim.seek(t, true); ch.anim.pause()
	for k in 14: await process_frame   # Lagen überblenden
	var cam := Camera3D.new(); w.add_child(cam); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = wf.size() * 2.3
	var m := Vector3(8.05, 0.95 - (wf.size() - 1) * 1.15, 0); cam.look_at_from_position(m + Vector3(0, 0, 20), m)
	for k in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png(a[0]); P.free(); quit()
