extends SceneTree
## Übersicht der Werkzeuge/Waffen in der Hand (Würfelstil, so wie im Spiel umgewandelt):
## godot --path . -s tools/voxel/waffenbogen.gd -- <ausgabe.png>
const VoxMesh := preload("res://scripts/vox_mesh.gd")
const KINDS := ["axe", "pick", "wsword", "sword", "sword2", "sword3", "gsword", "knife", "spear", "club", "ham", "whammer", "spade", "bow", "xbow", "musket", "torch", "rod"]
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/waffen.png"
	var P = load("res://scripts/player.gd").new()
	var W = load("res://scripts/weapons.gd"); var A = load("res://scripts/axe.gd")
	var w := Node3D.new(); root.add_child(w)
	var x := 0.0
	for k in KINDS:
		var n: Node3D
		if k == "axe": n = A.make()
		elif k == "pick": n = A.make_pick()
		elif k == "bow": n = P._bow()
		elif k == "xbow": n = P._xbow()
		elif k in ["musket"]: n = P._gun(k)
		elif k == "torch": n = P._torch()
		elif k == "rod": n = P._rod()
		else: n = W.make(k)
		var hold := Node3D.new(); hold.add_child(n); w.add_child(hold)
		hold.position = Vector3(x, 0.2, 0); x += 0.75
		load("res://scripts/vox_items.gd").convert(n)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.7, 0.5, 0); sun.shadow_enabled = true; w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.62, 0.76, 0.9)
	env.environment.ambient_light_color = Color(0.7, 0.74, 0.85); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; w.add_child(env)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 30
	for part in 2:
		var cx := x * (0.25 + part * 0.5) - 0.37
		cam.look_at_from_position(Vector3(cx, 0.9, 8.5), Vector3(cx, 0.7, 0))
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_%d.png" % part))
	P.free()
	quit()
