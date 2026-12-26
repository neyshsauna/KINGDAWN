extends SceneTree
const Wear := preload("res://scripts/wear.gd")
## Übersicht der Würfelfiguren: godot --path . -s tools/voxel/figurenbogen.gd -- <ausgabe.png> [anim]
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/figuren.png"
	var an: String = args[1] if args.size() > 1 else "Idle"
	var w := Node3D.new(); root.add_child(w)
	var list := [["Hunter", {}], ["Blacksmith", {}], ["Queen", {}], ["Hunter", {"hat": true, "boot": true}], ["Knight", {}], ["Knight_01", {}],
		["King", {}], ["Thug", {}], ["Army_Footman_Red", {}], ["Wizard", {}], ["Elf_Archer", {}], ["Dwarf_Warrior", {}], ["Hunter", {"arm": "arm2", "c1": Color(0.2, 0.35, 0.65), "c2": Color(0.95, 0.85, 0.3), "shb": "shield2"}], ["Necromancer", {}]]
	if "gegner" in args: list = [["Basic_Goblin", {}], ["Goblin_Warrior", {}], ["Goblin_Archer", {}], ["Skeleton", {}], ["Skeleton_Archer", {}], ["Skeleton_Lich", {}], ["Rock_Golem", {}]]   # … -- <png> Idle gegner
	var x := -float(list.size() - 1) * 0.55
	var chars := []
	for i in list.size():
		var e: Array = list[i]
		var c := PkChar.new(); w.add_child(c)
		c.build({"pk": e[0], "sc": 1.0, "hide": "", "seed": 11 + i * 7})
		c.position = Vector3(x, 0, 0); x += 1.1
		if not (e[1] as Dictionary).is_empty(): Wear.apply(c, e[1])
		c.play(an, 0.0); chars.append(c)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(40, 20); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.42, 0.55, 0.3); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.7, 0.5, 0); sun.shadow_enabled = true; sun.light_energy = 1.3; w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.62, 0.76, 0.9)
	env.environment.ambient_light_color = Color(0.7, 0.74, 0.85); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_energy = 0.8; env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; w.add_child(env)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 24
	cam.look_at_from_position(Vector3(0, 2.2, 22), Vector3(0, 0.9, 0))
	for i in 20: await process_frame
	for c in chars: (c as PkChar).anim.seek(0.35, true)
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out)
	cam.look_at_from_position(Vector3(-4.6, 1.6, 4.5), Vector3(-4.4, 0.95, 0))   # Nah: erste vier
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_nah.png"))
	cam.look_at_from_position(Vector3(0.0, 1.6, 4.5), Vector3(0.0, 0.95, 0))   # Nah: Mitte (Ritter, König, Bandit)
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_mitte.png"))
	cam.look_at_from_position(Vector3(4.6, 1.6, 4.5), Vector3(4.4, 0.95, 0))   # Nah: rechts
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_rechts.png"))
	quit()
