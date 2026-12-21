extends Node3D
## Test-Szene: alle Archetypen nebeneinander, je 4 Seeds hintereinander.
## In Godot: neue Szene → Node3D → dieses Skript anhängen → F6.
## Tasten: R = neue Seeds, 1–4 = nur Reihe zeigen, D = Debug-Ausgabe (Teile, Cache, Draw-Calls)
## Kommandozeile (Bild speichern): godot --path . res://characters/test/character_lineup.tscn -- --shot=/tmp/lineup.png

@export var per_type := 4
@export var spacing := Vector2(1.4, 1.8)

var _seed_base := 1
var _cam: Camera3D

func _ready() -> void:
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.17, 0.18, 0.23)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.62, 0.66, 0.8); e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.ssao_enabled = true; e.ssao_radius = 0.6; e.ssao_intensity = 1.6   # weiche Kontaktschatten wie im Konzeptbild
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-42, -35, 0); sun.shadow_enabled = true
	sun.light_energy = 1.5; sun.light_color = Color(1.0, 0.92, 0.82)                # warmes Hauptlicht
	add_child(sun)
	var fill := DirectionalLight3D.new(); fill.rotation_degrees = Vector3(-20, 150, 0)
	fill.light_energy = 0.55; fill.light_color = Color(0.6, 0.7, 1.0)              # kühles Gegenlicht → Kantenlicht
	add_child(fill)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 30); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.2, 0.21, 0.25); g.material_override = gm; add_child(g)
	_cam = Camera3D.new(); add_child(_cam)
	if "--selbsttest" in OS.get_cmdline_user_args(): _selftest()
	if "--konzept" in OS.get_cmdline_user_args(): _konzept()
	else: _build()
	var shot := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shot="): shot = a.substr(7)
	if shot != "":
		for _i in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
		print("LINEUP Bild: ", shot, "  ", CharacterAssembler.cache_info(), "  Draw-Calls: ",
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		get_tree().quit()

func _build() -> void:
	for c in get_children(): if c is CharacterAssembler or c is Label3D: c.queue_free()
	var types := CharacterGenerator.archetypes()
	for arg in OS.get_cmdline_user_args():   # --nur=bauer,stadtwache  (nur diese Archetypen)
		if arg.begins_with("--nur="): types = PackedStringArray(arg.substr(6).split(","))
	var w := (types.size() - 1) * spacing.x
	for i in types.size():
		var lbl := Label3D.new(); lbl.text = types[i]; lbl.font_size = 28; lbl.pixel_size = 0.004
		lbl.position = Vector3(i * spacing.x - w * 0.5, 0.05, 0.9); lbl.rotation_degrees.x = -70; add_child(lbl)
		for k in per_type:
			var ch := CharacterAssembler.new()
			ch.position = Vector3(i * spacing.x - w * 0.5, 0, -k * spacing.y)
			add_child(ch)
			ch.appearance = CharacterGenerator.generate(types[i], _seed_base + k)
			ch.build()
			if "--pose" in OS.get_cmdline_user_args(): _pose(ch)
	_cam.position = Vector3(0, 4.2, 7.5); _cam.fov = 70
	_cam.look_at(Vector3(0, 0.6, -2.4))
	for a in OS.get_cmdline_user_args():   # --cam=x,y,z,zielx,ziely,zielz  (Nahaufnahme für Tests)
		if a.begins_with("--cam="):
			var v := a.substr(6).split_floats(",")
			_cam.position = Vector3(v[0], v[1], v[2]); _cam.fov = 40; _cam.look_at(Vector3(v[3], v[4], v[5]))

## Skinning-Test: Arme runter, linkes Knie gebeugt, Kopf gedreht – alle Teile müssen mitgehen (nichts bleibt in der A-Pose hängen)
func _pose(ch: Node) -> void:
	var sk: Skeleton3D = ch.find_children("*", "Skeleton3D", true, false)[0]
	for b in [["LeftUpperArm", Vector3(0, 0, 1), 0.55], ["RightUpperArm", Vector3(0, 0, 1), -0.55],
			["LeftLowerLeg", Vector3(1, 0, 0), 0.9], ["Head", Vector3(0, 1, 0), 0.6]]:
		var i := sk.find_bone(b[0])
		if i >= 0: sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(b[1], b[2]))

## Selbsttest (--selbsttest): gleicher Seed = gleiche Figur, anderer Seed = andere; Serialisierung verlustfrei
func _selftest() -> void:
	var ok := true
	for t in CharacterGenerator.archetypes():
		var a := CharacterGenerator.generate(t, 7); var b := CharacterGenerator.generate(t, 7)
		if a.to_dict() != b.to_dict(): ok = false; print("FEHLER nicht deterministisch: ", t)
		var c := CharacterAppearance.from_dict(a.to_dict())
		if c.to_dict() != a.to_dict(): ok = false; print("FEHLER Speichern/Laden: ", t)
		var diff := 0
		for s in 20: if CharacterGenerator.generate(t, s).to_dict() != a.to_dict(): diff += 1
		if diff < 15: ok = false; print("FEHLER zu wenig Vielfalt: ", t, " ", diff, "/20")
		if a.items.is_empty(): ok = false; print("FEHLER keine Teile: ", t)
	print("SELBSTTEST ", "OK" if ok else "FEHLER")

## Feste Aufstellung wie im Konzeptbild (Bauer + Wache von vorn) – für den direkten Vergleich
func _konzept() -> void:
	var bauer := CharacterGenerator.player_default("m")
	bauer.items = {"FACE": "face_01", "HAIR": "short_01", "BEARD": "full_01", "TORSO": "vest_01", "LEGS": "trousers_01",
		"FEET": "boots_01", "BELT": "belt_01"}
	bauer.colors.merge({"CLOTH_A": Color(0.78, 0.74, 0.68), "LEATHER": Color(0.3, 0.18, 0.1), "CLOTH_B": Color(0.24, 0.24, 0.17),
		"HAIR": Color(0.33, 0.19, 0.09), "SKIN": Color(0.82, 0.56, 0.4), "TRIM": Color(0.65, 0.5, 0.28)}, true)
	var wache := CharacterGenerator.player_default("m")
	wache.items = {"FACE": "face_02", "HAIR": "short_01", "HEADGEAR": "helm_open_01", "TORSO": "chain_01", "TABARD": "tabard_01",
		"SHOULDER_L": "pauldron_01", "SHOULDER_R": "pauldron_01", "ARMS": "vambrace_01", "HANDS": "gauntlets_01",
		"LEGS": "plate_01", "FEET": "boots_01", "BELT": "belt_01"}
	wache.colors.merge(CharacterGenerator.FACTIONS["krone"], true)
	wache.colors.merge({"HERALD_A": Color(0.15, 0.22, 0.5), "HERALD_B": Color(0.92, 0.9, 0.82), "SKIN": Color(0.8, 0.55, 0.4),
		"METAL": Color(0.55, 0.57, 0.6), "METAL_DARK": Color(0.26, 0.27, 0.3), "LEATHER": Color(0.3, 0.18, 0.1),
		"CLOTH_B": Color(0.22, 0.2, 0.19)}, true)
	var i := 0
	for ap in [bauer, wache]:
		var ch := CharacterAssembler.new()
		ch.position = Vector3(-0.55 + i * 1.1, 0, 0); ch.rotation_degrees.y = 0.0
		add_child(ch); ch.appearance = ap; ch.build()
		var sk: Skeleton3D = ch.find_children("*", "Skeleton3D", true, false)[0]
		for b in [["LeftUpperArm", 0.55], ["RightUpperArm", -0.55]]:   # nur Arme senken (Ruhehaltung wie im Bild)
			var bi := sk.find_bone(b[0])
			sk.set_bone_pose_rotation(bi, sk.get_bone_rest(bi).basis.get_rotation_quaternion() * Quaternion(Vector3(0, 0, 1), b[1]))
		i += 1
	for l in get_children():   # Licht von vorn links wie im Konzeptbild, weniger Grundhelligkeit → mehr Form
		if l is DirectionalLight3D and l.shadow_enabled: l.rotation_degrees = Vector3(-35, -25, 0); l.light_energy = 1.25
		if l is WorldEnvironment: l.environment.ambient_light_energy = 0.38
	_cam.position = Vector3(0, 1.15, 3.4); _cam.fov = 40; _cam.look_at(Vector3(0, 0.92, 0))

func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed): return
	match ev.keycode:
		KEY_R: _seed_base += per_type; _build()
		KEY_D:
			for c in get_children():
				if c is CharacterAssembler: print(c.appearance.archetype, " #", c.appearance.gen_seed, " ", c.visible_parts)
			print(CharacterAssembler.cache_info())
