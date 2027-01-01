extends SceneTree
## Vorschau der Würfeltiere: alle nebeneinander (seitlich und schräg), dazu eine Animation in Einzelbildern.
## godot --path . -s tools/voxel/tierbogen.gd -- <ausgabe.png> [Animation=Walk] [Tier=Wolf]
const NAMEN := ["Fox", "ArcticFox", "KitFox", "Dog", "Wolf", "ArcticWolf", "CaveWolf"]
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var out: String = a[0]; var anim: String = a[1] if a.size() > 1 else "Walk"; var wer: String = a[2] if a.size() > 2 else "Wolf"
	var w := Node3D.new(); root.add_child(w)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(40, 40); g.mesh = pm; g.position.y = -0.001
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.42, 0.52, 0.3); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.7, 0); sun.shadow_enabled = true; sun.light_color = Color(1.0, 0.95, 0.85); w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.66, 0.78, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.75, 0.78, 0.88); env.environment.ambient_light_energy = 0.55; env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; w.add_child(env)
	var tiere := []
	for i in NAMEN.size():
		var t: Node3D = load("res://assets/animals/%s.scn" % NAMEN[i]).instantiate(); t.position = Vector3(i * 1.5 - 4.5, 0, 0); t.rotation.y = PI * 0.5; w.add_child(t); tiere.append(t)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 40
	for k in 4: await process_frame
	cam.look_at_from_position(Vector3(0, 1.2, 6.5), Vector3(0, 0.4, 0)); for k in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_seite.png"))
	for t in tiere: t.rotation.y = PI * 0.25
	cam.look_at_from_position(Vector3(0.5, 2.0, 5.5), Vector3(0, 0.35, 0)); for k in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_schraeg.png"))
	# Einzelbilder einer Animation, Tier seitlich nah
	var ti: Node3D = tiere[NAMEN.find(wer)]
	for t in tiere: t.visible = t == ti
	ti.rotation.y = PI * 0.5; ti.position = Vector3.ZERO
	var ap: AnimationPlayer = ti.get_node("AnimationPlayer"); ap.play(anim); ap.pause()
	var hgt := 1.0 if wer.contains("Wolf") or wer == "Dog" else 0.6
	cam.look_at_from_position(Vector3(0, hgt * 0.6, hgt * 2.6), Vector3(0, hgt * 0.4, 0))
	var len: float = ap.get_animation(anim).length
	for f in 6:
		ap.seek(len * f / 6.0, true); for k in 3: await process_frame
		root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_%s%d.png" % [anim, f]))
	quit()
