extends Node3D
## Prüfbild für EINE Rolle: Ganzkörper aus 4 Winkeln + Oberkörper-Nahaufnahmen (vorn/hinten/seitlich)
## + Animationen (Gehen, Rennen, Holz hacken, Schwertschlag, Hocken). Argumente: --role=ritter --male=1
const Outfits := preload("res://scripts/outfits.gd")
const W := 1800
const H := 1000

func _ready() -> void:
	var role := "bauer"; var male := true; var out := "/tmp/claude-0/godot/audit"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--role="): role = a.substr(7)
		if a.begins_with("--male="): male = a.substr(7) == "1"
		if a.begins_with("--out="): out = a.substr(6)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.62, 0.68, 0.74); e.environment.ambient_light_color = Color(0.55, 0.58, 0.75)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_energy = 0.8
	e.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; add_child(e)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 35, 0); l.shadow_enabled = true; add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-20, 200, 0); l2.light_energy = 0.4; add_child(l2)
	# Reihe 1: 5 Ansichten Ganzkörper (Idle) | Reihe 2: 5 Animationen
	var views := [0, 45, 90, 180, 270]
	var anims := [["Walk", 0.35], ["Jog_Fwd", 0.25], ["TreeChopping", 0.45], ["Sword_Attack", 0.4], ["Crouch_Idle", 0.5]]
	var o := Outfits.role(role, {"male": male, "hair": "SimpleParted" if male else "Buns", "hair_color": "braun"})
	for i in 5:
		var c := Character.make(o); c.position = Vector3((i - 2) * 1.25, 0, 1.6); c.rotation_degrees.y = views[i]; add_child(c)
		c.play("Idle"); c.anim.seek(0.6, true)
		var d := Character.make(o); d.position = Vector3((i - 2) * 1.25, 0, -1.6); d.rotation_degrees.y = 30; add_child(d)
		d.play(anims[i][0], 0.0)
		if d.cur == "": d.play("Idle", 0.0)
		d.anim.seek(d.anim.current_animation_length * anims[i][1], true)
	var cam := Camera3D.new(); add_child(cam); cam.fov = 34
	# Bild 1: Ganzkörper-Reihe
	cam.position = Vector3(0, 1.05, 1.6 + 7.2); cam.look_at(Vector3(0, 0.95, 1.6))
	await _shot(out + "_ansichten.png")
	cam.position = Vector3(2.0, 1.4, -1.6 + 7.0); cam.look_at(Vector3(0, 0.9, -1.6))
	await _shot(out + "_animationen.png")
	# Nahaufnahmen Oberkörper: vorn, schräg hinten, seitlich (Figur in Reihe 1, Mitte = 90°… wir nehmen Figur 0° und 180°)
	cam.fov = 30
	for k in [[Vector3(-2.5, 1.45, 1.6 + 1.6), Vector3(-2.5, 1.35, 1.6), "nah_vorn"], [Vector3(1.25, 1.45, 1.6 + 1.6), Vector3(1.25, 1.35, 1.6), "nah_hinten"], [Vector3(0.0, 1.45, 1.6 + 1.6), Vector3(0.0, 1.35, 1.6), "nah_seite"], [Vector3(-1.25, 1.45, 1.6 + 1.6), Vector3(-1.25, 1.35, 1.6), "nah_schraeg"]]:
		cam.position = k[0]; cam.look_at(k[1]); await _shot(out + "_" + k[2] + ".png")
	get_tree().quit()

func _shot(p: String) -> void:
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(p)
