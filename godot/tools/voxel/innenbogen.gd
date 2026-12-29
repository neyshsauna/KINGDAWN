extends SceneTree
## Wohnhaus und Schmiede: von außen durchs Fenster, innen Herd/Kamin, innen Esse. godot --path . -s tools/voxel/innenbogen.gd -- <ausgabe.png> [Tag 1/Nacht 0]
const House := preload("res://scripts/house.gd")
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var out: String = a[0]; var tag := a.size() < 2 or a[1] != "0"
	var w := Node3D.new(); root.add_child(w)
	var h: Node3D = House.make(4, 6, "plaster", "wohnen", 1); w.add_child(h)
	var s: Node3D = House.make(4, 4, "brick", "schmiede"); s.position = Vector3(14, 0, 0); w.add_child(s)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 40); g.mesh = pm; g.position.y = -0.01
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.3, 0.45, 0.2); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.75, 0.6, 0); sun.shadow_enabled = true; sun.light_energy = 1.0 if tag else 0.05; sun.light_color = Color(1.0, 0.93, 0.82); w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.62, 0.76, 0.9) if tag else Color(0.03, 0.04, 0.08)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.7, 0.74, 0.85) if tag else Color(0.15, 0.18, 0.3); env.environment.ambient_light_energy = 0.5 if tag else 0.2; env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; w.add_child(env)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 60
	var shots := [["fenster", Vector3(4.2, 1.55, 0.6), Vector3(0, 1.2, 0.6)], ["fenster2", Vector3(0.4, 1.6, 6.5), Vector3(0.2, 1.3, 0)], ["herd", Vector3(0.7, 1.25, -0.2), Vector3(0.96, 0.6, -2.4)], ["esse", Vector3(14.9, 1.6, 1.3), Vector3(13.0, 0.9, -1.0)]]
	for k in 3: await process_frame
	var hd := _finde(h, "Herd")
	if hd: var f: Vector3 = hd.global_position; var vor: Vector3 = hd.global_transform.basis.z.normalized(); shots[2] = ["herd", f + vor * 1.6 + Vector3(0, 1.0, 0), f + Vector3(0, 0.45, 0)]
	for sh in shots:
		cam.look_at_from_position(sh[1], sh[2])
		for k in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_%s.png" % sh[0]))
	quit()

func _finde(n: Node, name: String) -> Node3D:
	if n is Node3D and String(n.name).contains(name): return n
	for c in n.get_children():
		var r := _finde(c, name)
		if r: return r
	return null
