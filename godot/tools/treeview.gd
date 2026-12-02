extends Node3D
## Prüfbild für Pflanzen/Bäume: tools/treeview.tscn -- --paths=res://a.glb,res://b.glb [--dist=14] [--out=/tmp/x.png]
func _ready() -> void:
	var paths: Array = []; var dist := 14.0; var out := "/tmp/claude-0/godot/treeview.png"; var h := 4.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--paths="): paths = Array(a.substr(8).split(","))
		if a.begins_with("--dist="): dist = float(a.substr(7))
		if a.begins_with("--h="): h = float(a.substr(4))
		if a.begins_with("--out="): out = a.substr(6)
	var n := paths.size()
	var gap := dist * 0.55
	for i in n:
		for part in Models.parts(paths[i]):
			var mi := MeshInstance3D.new(); mi.mesh = part[0]; mi.transform = part[1]
			mi.position += Vector3((i - (n - 1) / 2.0) * gap, 0, 0)
			add_child(mi)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(200, 200); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.16, 0.22, 0.08); g.material_override = gm; add_child(g)
	var cam := Camera3D.new(); cam.position = Vector3(0, h, dist); cam.fov = 55; add_child(cam); cam.look_at(Vector3(0, h * 0.9, 0))
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 30, 0); l.shadow_enabled = true; l.light_energy = 2.0; l.light_color = Color(1, 0.94, 0.85); add_child(l)
	var e := WorldEnvironment.new(); var env := Environment.new(); e.environment = env
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.55, 0.68, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.62, 0.65, 0.76); env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.1; add_child(e)
	RenderingServer.global_shader_parameter_set("cloud_amt", 0.0)
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
