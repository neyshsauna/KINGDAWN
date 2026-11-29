extends Node3D
## Test Ausrüstungssystem: Ersetzen statt Stapeln, Verdecken, Haar-Regeln, Dreieckszahl
const Outfits := preload("res://scripts/outfits.gd")
func _tris(c: Character) -> int:
	var t := 0
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not m.is_visible_in_tree() or m.mesh == null: continue
		for s in m.mesh.get_surface_count():
			var a: Array = m.mesh.surface_get_arrays(s)
			t += ((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t
func _ready() -> void:
	var steps := ["Grundzustand", "2x Brustpanzer", "ohne Wappenrock", "Kapuze statt Helm", "+ Wollumhang"]
	var rot := 0.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rot="): rot = float(a.substr(6))
	for i in 5:
		var c := Character.make(Outfits.role("ritter", {"male": i != 3, "hair": "SimpleParted"}))
		if i >= 1: c.equip("brustpanzer"); c.equip("brustpanzer")
		if i >= 2: c.unequip("over")
		if i == 3: c.equip("kapuze")
		if i == 4: c.equip("umhang_wolle")
		c.position = Vector3((i - 2) * 1.2, 0, 0); c.rotation_degrees.y = rot; add_child(c)
		c.play("Idle", 0.0); c.anim.seek(0.5, true)
		var n := 0
		for b in c.skel.get_children():
			if b is BoneAttachment3D and b.bone_name == "spine_03": n += 1
		print("SCHRITT ", steps[i], " | Ausrüstung: ", c.equipment.values(), " | Panzerteile an der Brust: ", n, " | Dreiecke: ", _tris(c))
		var lb := Label3D.new(); lb.text = steps[i]; lb.position = c.position + Vector3(0, 2.1, 0); lb.font_size = 36; lb.pixel_size = 0.004; add_child(lb)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.25, 6.2); cam.fov = 40; add_child(cam); cam.look_at(Vector3(0, 1.0, 0))
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 30, 0); l.shadow_enabled = true; add_child(l)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.62, 0.68, 0.74); e.environment.ambient_light_color = Color(0.55, 0.58, 0.75); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; add_child(e)
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/godot/equip_%d.png" % int(rot))
	get_tree().quit()
