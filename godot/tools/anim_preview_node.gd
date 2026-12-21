extends Node3D
var args := {}
func _ready() -> void:
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.62, 0.74, 0.86)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.78, 0.85); e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -35, 0); sun.shadow_enabled = true; sun.light_energy = 1.3; add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.38, 0.55, 0.28); g.material_override = gm; add_child(g)
	printerr("AP start"); var clip: String = args.get("clip", "td")
	var A := PkChar.new(); add_child(A); A.build({"pk": args.get("a", "Hunter"), "sc": 0.95, "hide": "Hat"})
	var V := PkChar.new(); add_child(V); V.build({"pk": args.get("v", "Thug"), "sc": 1.0, "hide": ""})
	var PA = load("res://scripts/pk_anim.gd"); PA.install(A); PA.install(V)
	A.position = Vector3(-float(args.get("lat", "0")), 0, -float(args.get("gap", "0.45"))); V.position = Vector3.ZERO
	var ba := BoneAttachment3D.new(); ba.bone_name = "hand_r"; A.skel.add_child(ba)
	var W = load("res://scripts/weapons.gd"); var kn: Node3D = W.make("knife"); W.hold(kn, "knife"); ba.add_child(kn)
	if args.has("rev"): kn.rotate_object_local(Vector3(1, 0, 0) if args["rev"].begins_with("x") else Vector3(0, 0, 1), float(args.get("ang", "180")) * PI / 180.0)
	printerr("AP gebaut"); var two := clip == "td"
	if not two: V.visible = false; A.position = Vector3.ZERO
	if args.get("solo", "") == "a": V.visible = false
	if args.get("solo", "") == "v": A.visible = false
	var cam := Camera3D.new(); add_child(cam); cam.fov = 40
	var side := float(args.get("side", "1"))
	var tgt := Vector3(0, 0.62, -0.2)
	cam.position = tgt + Vector3(4.6 * side, 0.5, 0.0 if side != 0 else 4.6) + Vector3(0, 0, float(args.get("cz", "0"))); cam.look_at(tgt)
	if args.has("dist"): cam.position = tgt + (cam.position - tgt).normalized() * float(args["dist"]); cam.look_at(tgt)
	var times: Array = []
	if two: times = [0.0, 0.2, 0.38, 0.52, 0.85, 1.25, 1.95, 2.3]
	if args.has("few"): times = [0.38, 0.52]
	else: times = [0.0, 0.33, 0.66, 1.0]
	var i := 0
	for t in times:
		if two:
			A.anim.play("td_att"); A.anim.pause(); A.anim.seek(t, true); V.anim.play("td_vic"); V.anim.pause(); V.anim.seek(t, true)
		else:
			A.anim.play(clip); A.anim.pause(); A.anim.seek(t, true)
		await get_tree().process_frame; await get_tree().process_frame
		await RenderingServer.frame_post_draw
		printerr("AP bild ", i); get_viewport().get_texture().get_image().save_png("%s_%d.png" % [args.get("out", "/tmp/ap"), i]); i += 1
	get_tree().quit()
