extends Node3D
## Prüfbild der Web-Figuren: tools/pkview.tscn -- --names=King,Knight --anim=walk --t=0.4 --out=/tmp/x.png [--back]
func _ready() -> void:
	var names: Array = ["Hero", "Knight", "King", "Queen", "Blacksmith", "Army_Footman_Blue", "Skeleton", "Basic_Goblin", "Wizard"]
	var anim := "idle"; var t := 0.3; var out := "/tmp/look/pk.png"; var back := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--names="): names = Array(a.substr(8).split(","))
		if a.begins_with("--anim="): anim = a.substr(7)
		if a.begins_with("--t="): t = float(a.substr(4))
		if a.begins_with("--out="): out = a.substr(6)
		if a == "--back": back = true
	for i in names.size():
		var n: Node3D
		var ap: AnimationPlayer
		if String(names[i]).begins_with("role:"):   # wie im Spiel: Rolle → Figur, Waffe in hand_r, Schild an lowerarm_l
			var c: Character = Character.make(load("res://scripts/outfits.gd").role(String(names[i]).substr(5), {"male": true, "hair_color": "braun"}))
			n = c; ap = c.anim
			var ba := BoneAttachment3D.new(); ba.bone_name = "hand_r"; c.skel.add_child(ba)
			var wn: Node3D = load("res://scripts/weapons.gd").make("sword"); wn.rotation_degrees = Vector3(180, 0, 0); wn.position = Vector3(0, 0.02, 0.02)
			var pre := Node3D.new(); pre.rotation_degrees = [Vector3.ZERO, Vector3(90, 0, 0), Vector3(-90, 0, 0), Vector3(0, 0, 90), Vector3(0, 0, -90)][i % 5] if OS.get_environment("PRE") != "" else Vector3.ZERO
			ba.add_child(pre); pre.add_child(wn)
			var bl := BoneAttachment3D.new(); bl.bone_name = "lowerarm_l"; c.skel.add_child(bl)
			var sh: Node3D = load("res://scripts/weapons.gd").shield("kite", Color(0.2, 0.3, 0.6)); sh.rotation_degrees = Vector3(0, 90, 0); sh.position = Vector3(0, 0.13, 0); bl.add_child(sh)
		else:
			n = (load("res://assets/pk/%s.scn" % names[i]) as PackedScene).instantiate(); ap = n.get_node("AnimationPlayer")
		add_child(n); n.position = Vector3((i - (names.size() - 1) / 2.0) * 1.25, 0, 0)
		if back: n.rotation_degrees.y = 180
		if anim != "rest": ap.play(anim); ap.seek(t, true); ap.pause()
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.2, 2.5 + names.size() * 0.62); add_child(cam); cam.look_at(Vector3(0, 0.9, 0))
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-45, 30, 0); l.shadow_enabled = true; add_child(l)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); g.mesh = pm; add_child(g)
	var e := WorldEnvironment.new(); var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.55, 0.7, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.75, 0.78, 0.85); e.environment = env; add_child(e)
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out); get_tree().quit()
