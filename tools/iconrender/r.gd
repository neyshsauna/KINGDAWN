extends Node3D
# Rendert 3D-Modelle als Inventar-Icons (256x256, transparent). Liste: res://list.json
# Eintrag: {"m": "m/Datei.obj|gltf", "out": "name", "yaw": -30, "pitch": 15, "roll": 0, "col": {"Material": [r,g,b,metal,rough]}}

var cam: Camera3D
var holder: Node3D

func _ready() -> void:
	get_window().size = Vector2i(256, 256)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.62, 0.66, 0.75); env.ambient_light_energy = 0.75
	var sky := Sky.new(); var psm := ProceduralSkyMaterial.new(); psm.sky_top_color = Color(0.55, 0.65, 0.85); psm.ground_bottom_color = Color(0.25, 0.22, 0.2); sky.sky_material = psm; env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = 1.05
	env.ssao_enabled = true; env.ssao_radius = 0.6; env.ssao_intensity = 1.6
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var key := DirectionalLight3D.new(); key.rotation_degrees = Vector3(-42, -38, 0); key.light_energy = 1.6; key.light_color = Color(1.0, 0.96, 0.9); key.shadow_enabled = true; add_child(key)
	var rim := DirectionalLight3D.new(); rim.rotation_degrees = Vector3(-15, 160, 0); rim.light_energy = 1.4; rim.light_color = Color(0.75, 0.85, 1.0); add_child(rim)
	var fill := DirectionalLight3D.new(); fill.rotation_degrees = Vector3(-10, 60, 0); fill.light_energy = 0.35; add_child(fill)
	cam = Camera3D.new(); cam.fov = 22; add_child(cam); cam.current = true
	holder = Node3D.new(); add_child(holder)
	var out_dir := OS.get_environment("OUT")
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://list.json"))
	var only := OS.get_environment("ONLY")
	for e in list:
		if only != "" and not (e["out"] in only.split(",")): continue
		for c in holder.get_children(): c.free()
		var res = null if e["m"].begins_with("proc:") else load("res://" + e["m"])
		var node: Node3D
		if e["m"].begins_with("proc3:"): node = load("res://proc3.gd").build(e["m"].substr(6), e)
		elif e["m"].begins_with("proc2:"): node = load("res://proc2.gd").build(e["m"].substr(6), e)
		elif e["m"].begins_with("proc:"): node = load("res://proc.gd").build(e["m"].substr(5), e)
		elif res is PackedScene: node = res.instantiate()
		else:
			node = MeshInstance3D.new(); (node as MeshInstance3D).mesh = res
		holder.add_child(node)
		if res is Mesh: _srgb(node as MeshInstance3D)   # Blender-OBJ: Kd ist linear, Godot liest es als sRGB → zu dunkel
		for a in e.get("add", []):
			var an: Node3D
			var ar = null if a["m"].begins_with("proc") else load("res://" + a["m"])
			if a["m"].begins_with("proc2:"): an = load("res://proc2.gd").build(a["m"].substr(6), a)
			elif ar is PackedScene: an = ar.instantiate()
			else:
				an = MeshInstance3D.new(); (an as MeshInstance3D).mesh = ar; _srgb(an as MeshInstance3D)
			node.add_child(an); an.position = Vector3(a["pos"][0], a["pos"][1], a["pos"][2]); an.scale = Vector3.ONE * a.get("s", 1.0)
			an.rotation_degrees = Vector3(a.get("rx", 0), a.get("ry", 0), a.get("rz", 0))
			_recolor(an, a.get("col", {}))
		holder.rotation = Vector3.ZERO
		for hn in e.get("hide", []):   # Modell-Reste ohne Material (z. B. Hilfszylinder im Huhn) ausblenden
			var hnode := node.find_child(hn, true, false)
			if hnode: hnode.free()
		_recolor(node, e.get("col", {}))
		for ap in node.find_children("*", "AnimationPlayer", true, false):   # Tiere mit Skelett: Ruhepose statt Bindepose
			var names: PackedStringArray = (ap as AnimationPlayer).get_animation_list()
			var pick := ""
			for a in names:
				if a.to_lower().contains("idle") and pick == "": pick = a
			if pick == "" and names.size() > 0: pick = names[0]
			if pick != "": (ap as AnimationPlayer).play(pick); (ap as AnimationPlayer).seek(0.2, true); (ap as AnimationPlayer).pause()
			print("ANIM ", e["out"], " ", names)
		if e.has("ore"):
			var sh := ShaderMaterial.new(); sh.shader = load("res://ore.gdshader")
			sh.set_shader_parameter("metal", Color(e["ore"][0], e["ore"][1], e["ore"][2])); sh.set_shader_parameter("metallic_v", e.get("om", 0.9))
			if e.has("rock"): sh.set_shader_parameter("rock", Color(e["rock"][0], e["rock"][1], e["rock"][2]))
			sh.set_shader_parameter("glow", float(e.get("glow", 0)))
			if e.has("thr"): sh.set_shader_parameter("thr", float(e["thr"]))
			for mi in node.find_children("*", "MeshInstance3D", true, false):
				for si in (mi as MeshInstance3D).mesh.get_surface_count(): (mi as MeshInstance3D).set_surface_override_material(si, sh)
		if e.has("tint"):
			for mi in node.find_children("*", "MeshInstance3D", true, false):
				var mm := mi as MeshInstance3D
				for si in mm.mesh.get_surface_count():
					var mat = mm.get_active_material(si)
					if mat is StandardMaterial3D:
						var d: StandardMaterial3D = mat.duplicate(); d.albedo_color = Color(e["tint"][0], e["tint"][1], e["tint"][2]); mm.set_surface_override_material(si, d)
		if e.has("bright"):
			for mi in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
				var mm := mi as MeshInstance3D
				for si in mm.mesh.get_surface_count():
					var mat = mm.get_active_material(si)
					if mat is StandardMaterial3D:
						var d: StandardMaterial3D = mat.duplicate(); d.albedo_color = (d.albedo_color * float(e["bright"])).clamp(); mm.set_surface_override_material(si, d)
		node.rotation_degrees = Vector3(e.get("pitch", 15), e.get("yaw", -30), e.get("roll", 0))
		# Einpassen: AABB über alle Meshes in Weltkoordinaten
		await get_tree().process_frame
		var ab := AABB(); var first := true
		for mi in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
			var m := mi as MeshInstance3D
			var wa: AABB = m.global_transform * m.get_aabb()
			if first: ab = wa; first = false
			else: ab = ab.merge(wa)
		node.position -= ab.get_center()
		var r: float = maxf(ab.size.x, ab.size.y) * 0.5 * e.get("zoom", 1.0)
		cam.position = Vector3(0, 0, r / tan(deg_to_rad(cam.fov * 0.5)) * 1.02 + ab.size.z)
		cam.look_at(Vector3.ZERO)
		for i in 4: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir + "/" + e["out"] + ".png")
		print("ICON ", e["out"])
	get_tree().quit()

func _flat(col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.metallic = metal; m.roughness = rough; return m

func _pick() -> Node3D:   # Spitzhacke aus Grundformen, Low-Poly wie die Quaternius-Werkzeuge
	var n := Node3D.new()
	var h := MeshInstance3D.new(); var hc := CylinderMesh.new(); hc.top_radius = 0.045; hc.bottom_radius = 0.055; hc.height = 1.6; hc.radial_segments = 6
	h.mesh = hc; h.material_override = _flat(Color(0.52, 0.34, 0.2), 0.0, 0.8); n.add_child(h)
	var band := MeshInstance3D.new(); var bc := CylinderMesh.new(); bc.top_radius = 0.075; bc.bottom_radius = 0.075; bc.height = 0.16; bc.radial_segments = 6
	band.mesh = bc; band.position.y = 0.62; band.material_override = _flat(Color(0.35, 0.36, 0.4), 0.8, 0.4); n.add_child(band)
	for sd in [-1.0, 1.0]:
		var arm := MeshInstance3D.new(); var ac := CylinderMesh.new(); ac.top_radius = 0.0; ac.bottom_radius = 0.095; ac.height = 0.55; ac.radial_segments = 5
		arm.mesh = ac; arm.material_override = _flat(Color(0.66, 0.68, 0.72), 0.85, 0.32)
		arm.position = Vector3(sd * 0.26, 0.57, 0); arm.rotation_degrees = Vector3(0, 0, -sd * 102.0); n.add_child(arm)
	return n

func _srgb(m: MeshInstance3D) -> void:
	for s in m.mesh.get_surface_count():
		var mat = m.mesh.surface_get_material(s)
		if mat is StandardMaterial3D:
			var d: StandardMaterial3D = mat.duplicate(); d.albedo_color = d.albedo_color.linear_to_srgb(); m.set_surface_override_material(s, d)

func _recolor(node: Node, col: Dictionary) -> void:
	if col.is_empty(): return
	for mi in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var mat = m.mesh.surface_get_material(s)
			var nm: String = mat.resource_name if mat else ""
			var c = col.get(nm, col.get("*", null))
			if c == null: continue
			var sm := StandardMaterial3D.new(); sm.albedo_color = Color(c[0], c[1], c[2]); sm.metallic = c[3]; sm.roughness = c[4]
			m.set_surface_override_material(s, sm)
