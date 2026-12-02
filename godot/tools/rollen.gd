extends Node3D
## Testbild: alle Rollen-Outfits nebeneinander (Argument --view=front|back|walk)
const Outfits := preload("res://scripts/outfits.gd")
func _ready() -> void:
	var view := "front"
	var part := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--view="): view = a.substr(7)
		if a.begins_with("--set="): part = int(a.substr(6))
	var names: Array = Outfits.ROLES.keys().slice(part * 5, part * 5 + 5)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--roles="): names = Array(a.substr(8).split(","))
	var n := names.size()
	for i in n:
		var male := (i + part) % 3 != 1
		if Array(OS.get_cmdline_user_args()).any(func(x): return String(x).begins_with("--roles=")): male = true
		var o := Outfits.role(names[i], {"male": male, "hair": "SimpleParted" if male else "Buns", "hair_color": ["braun", "blond", "schwarz", "rot"][i % 4]})
		var c := Character.make(o)
		c.position = Vector3((i - (n - 1) / 2.0) * 0.95, 0, 0)
		if view == "back": c.rotation_degrees.y = 180
		if view == "side": c.rotation_degrees.y = 90
		add_child(c)
		c.play("Walk" if view in ["walk", "side"] else "Idle")
		if view == "walk": c.anim.seek(0.3 + i * 0.07, true)
		var lb := Label3D.new(); lb.text = names[i]; lb.position = c.position + Vector3(0, 2.05, 0); lb.font_size = 40; lb.pixel_size = 0.004; add_child(lb)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.25, 6.0); cam.fov = 40; add_child(cam); cam.look_at(Vector3(0, 1.0, 0))
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-35, 25, 0); l.shadow_enabled = true; add_child(l)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.55, 0.7, 0.85); e.environment.ambient_light_color = Color(0.55, 0.58, 0.8); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; add_child(e)
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/godot/rollen_%s%d.png" % [view, part])
	get_tree().quit()
