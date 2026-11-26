extends Node3D
## Kingdawn 2.0 – Welt-Prototyp: Gelände, Gras, Bäume, Steine, See, Himmel, Tag/Nacht, Spieler

const SIZE := 320.0         # Weltbreite in m
const RES := 1.0            # Gitterabstand in m
const WATER_H := -1.2
const LAKE := Vector2(48, 36)

var noise := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var sun: DirectionalLight3D
var env: Environment
var player: CharacterBody3D
var cam: Camera3D
var tod := 0.31            # Tageszeit 0..1 (0.25 = Sonnenaufgang)
var tod_speed := 1.0 / 1200.0  # ein Tag = 20 min
var hud: Label
var patch_tex: NoiseTexture2D
var patch_img: Image

func dirt_at(x: float, z: float) -> bool:
	# gleiche Flecken wie im Gelände-Shader (patch_noise bei wp.xz*0.006)
	if patch_img == null: return false
	var u := fposmod(x * 0.006, 1.0) * 511.0; var v := fposmod(z * 0.006, 1.0) * 511.0
	return patch_img.get_pixel(int(u), int(v)).r > 0.66

func _ready() -> void:
	noise.seed = 7; noise.frequency = 0.008; noise.fractal_octaves = 4
	detail.seed = 3; detail.frequency = 0.05
	patch_tex = _noise_tex(0.004, 5, false)
	_build_env()
	_build_terrain()
	_build_water()
	await patch_tex.changed
	patch_img = patch_tex.get_image()
	_scatter()
	_build_player()
	_build_hud()
	var a := OS.get_cmdline_user_args()
	for s in a:
		if s.begins_with("--shot="):
			_shots(s.substr(7))

# ---------- Höhe ----------
func h(x: float, z: float) -> float:
	var v := noise.get_noise_2d(x, z) * 11.0 + detail.get_noise_2d(x, z) * 0.8
	v += smoothstep(60.0, 150.0, Vector2(x, z).length()) * 14.0 * (noise.get_noise_2d(x * 0.5 + 99.0, z * 0.5) * 0.5 + 0.7)
	var ld := Vector2(x, z).distance_to(LAKE)
	v = lerp(v, WATER_H - 3.0, smoothstep(30.0, 12.0, ld))
	v = lerp(v, 0.6, smoothstep(18.0, 6.0, Vector2(x, z).length()))  # flache Lichtung am Start
	return v

func _noise_tex(freq: float, oct: int, normal: bool) -> NoiseTexture2D:
	var t := NoiseTexture2D.new(); t.width = 512; t.height = 512; t.seamless = true; t.as_normal_map = normal
	var n := FastNoiseLite.new(); n.frequency = freq; n.fractal_octaves = oct; n.seed = randi() % 1000
	t.noise = n
	return t

# ---------- Umgebung ----------
func _build_env() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new(); var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sky.gdshader")
	sm.set_shader_parameter("cloud_noise", _noise_tex(0.01, 5, false)); sky.sky_material = sm; env.sky = sky
	# Schatten kühl lila-blau (Umgebungslicht), Sonne warm → gemalter Look
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.48, 0.52, 0.78); env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = 1.0; env.tonemap_white = 6.0
	env.glow_enabled = true; env.glow_intensity = 0.8; env.glow_bloom = 0.12; env.glow_hdr_threshold = 1.0; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_enabled = true; env.ssao_radius = 1.2; env.ssao_intensity = 1.6
	env.ssil_enabled = true
	env.fog_enabled = true; env.fog_density = 0.006; env.fog_light_color = Color(0.62, 0.74, 0.92); env.fog_aerial_perspective = 0.35; env.fog_sky_affect = 0.15
	env.fog_sun_scatter = 0.35
	# Nur Forward+ (PC): Volumen-Nebel → Lichtstrahlen durch die Bäume
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		env.volumetric_fog_enabled = true; env.volumetric_fog_density = 0.006; env.volumetric_fog_albedo = Color(0.9, 0.92, 1.0)
		env.volumetric_fog_anisotropy = 0.6; env.volumetric_fog_length = 80.0
	env.adjustment_enabled = true; env.adjustment_saturation = 1.22; env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun = DirectionalLight3D.new(); sun.shadow_enabled = true; sun.light_energy = 1.4
	sun.directional_shadow_max_distance = 90.0; sun.shadow_blur = 1.5
	add_child(sun)
	_apply_tod()

func _apply_tod() -> void:
	var ang := (tod - 0.25) * TAU          # 0.25 Aufgang, 0.5 Mittag, 0.75 Untergang
	sun.rotation = Vector3(-sin(ang) * 1.25 - 0.05, deg_to_rad(35.0), 0.0)
	var d: float = clamp(sin(ang) * 2.0 + 0.2, 0.0, 1.0)
	var warm: float = clamp(1.0 - abs(sin(ang)) * 1.6, 0.0, 1.0)
	sun.light_color = Color(1.0, 0.9, 0.74).lerp(Color(1.0, 0.6, 0.32), warm)
	sun.light_energy = 1.9 * d + 0.03
	env.ambient_light_color = Color(0.12, 0.14, 0.28).lerp(Color(0.5, 0.54, 0.8), d)
	env.ambient_light_energy = 0.35 + 0.6 * d
	env.fog_light_color = Color(0.1, 0.12, 0.2).lerp(Color(0.66, 0.74, 0.9).lerp(Color(0.95, 0.75, 0.55), warm * 0.5), d)

# ---------- Gelände ----------
func _build_terrain() -> void:
	var n := int(SIZE / RES) + 1
	var half := SIZE * 0.5
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n:
		for i in n:
			var x := -half + i * RES; var z := -half + j * RES
			st.set_uv(Vector2(x, z) / 3.0)
			st.add_vertex(Vector3(x, h(x, z), z))
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			st.add_index(a); st.add_index(a + 1); st.add_index(a + n)
			st.add_index(a + 1); st.add_index(a + n + 1); st.add_index(a + n)
	st.generate_normals(); st.generate_tangents()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit()
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/terrain.gdshader")
	for k in ["grass", "dirt", "rock"]:
		m.set_shader_parameter(k + "_d", load("res://tex/%s_d.jpg" % k))
		m.set_shader_parameter(k + "_n", load("res://tex/%s_n.jpg" % k))
	m.set_shader_parameter("patch_noise", patch_tex); m.set_shader_parameter("water_h", WATER_H)
	mi.material_override = m
	add_child(mi)
	# Kollision
	var hs := HeightMapShape3D.new(); hs.map_width = n; hs.map_depth = n
	var data := PackedFloat32Array(); data.resize(n * n)
	for j in n:
		for i in n:
			data[j * n + i] = h(-half + i * RES, -half + j * RES)
	hs.map_data = data
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); cs.shape = hs; sb.add_child(cs); add_child(sb)

func _build_water() -> void:
	var mi := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(SIZE, SIZE); pm.subdivide_width = 8; pm.subdivide_depth = 8
	mi.mesh = pm; mi.position.y = WATER_H
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/water.gdshader")
	m.set_shader_parameter("wave_noise", _noise_tex(0.02, 3, true)); mi.material_override = m
	add_child(mi)

# ---------- Pflanzen & Steine ----------
func _grassy(x: float, z: float) -> bool:
	var y := h(x, z)
	if y < WATER_H + 0.6: return false
	var nx := h(x + 1, z) - h(x - 1, z); var nz := h(x, z + 1) - h(x, z - 1)
	return abs(nx) + abs(nz) < 1.1

func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for b in 7:
		var a := rng.randf() * TAU; var r := rng.randf() * 0.12
		var o := Vector3(cos(a) * r, 0, sin(a) * r); var hh := rng.randf_range(0.3, 0.6); var w := 0.045
		var d := Vector3(cos(a + 1.57), 0, sin(a + 1.57)) * w; var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.15)
		st.set_color(Color(rng.randf(), 0, 0))
		st.add_vertex(o - d); st.add_vertex(o + d); st.add_vertex(o + lean + Vector3(0, hh, 0))
	return st.commit()

func _blob_crown(rng: RandomNumberGenerator, tall := 1.0) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cnt := rng.randi_range(5, 8)
	for k in cnt:
		var sm := SphereMesh.new(); sm.radial_segments = 12; sm.rings = 8
		var r := rng.randf_range(0.9, 1.6) * (1.0 - float(k) / cnt * 0.35); sm.radius = r; sm.height = r * 1.75
		var ang := rng.randf() * TAU; var rad := rng.randf_range(0.3, 1.3) * (1.0 - float(k) / cnt * 0.5)
		var off := Vector3(cos(ang) * rad, 3.0 + float(k) / cnt * 3.2 * tall + rng.randf_range(-0.3, 0.3), sin(ang) * rad)
		var arr := sm.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]; var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in idx:
			st.set_normal(nn[i]); st.add_vertex(v[i] + off)
	return st.commit()

func _pine_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 4:
		var cm := CylinderMesh.new(); cm.top_radius = 0.0; cm.bottom_radius = 2.0 - k * 0.38; cm.height = 2.6 - k * 0.2; cm.radial_segments = 10; cm.rings = 1
		var arr := cm.get_mesh_arrays(); var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]; var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in idx:
			st.set_normal(nn[i]); st.add_vertex(v[i] + Vector3(0, 2.6 + k * 1.35, 0))
	return st.commit()

func _rock_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	var sm := SphereMesh.new(); sm.radial_segments = 10; sm.rings = 6
	var arr := sm.get_mesh_arrays(); var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var sc := Vector3(rng.randf_range(0.8, 1.4), rng.randf_range(0.5, 0.8), rng.randf_range(0.8, 1.3))
	var nz := FastNoiseLite.new(); nz.seed = rng.randi(); nz.frequency = 1.2
	for i in v.size():
		v[i] = v[i] * sc * (1.0 + nz.get_noise_3dv(v[i] * 2.0) * 0.25)
	arr[Mesh.ARRAY_VERTEX] = v
	var st := SurfaceTool.new(); st.create_from_arrays(arr); st.generate_normals()
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays()); return am

func _mm(mesh: Mesh, xs: Array, mat: Material, shadow := true) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xs.size()
	for i in xs.size(): mm.set_instance_transform(i, xs[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
	if mat: mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _scatter() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 42
	_build_lawn()
	# Quaternius Stylized Nature MegaKit: Bäume, Büsche, Blumen, Farne, Pilze, Steine
	var placed := []
	var groups := {}  # Pfad -> Array[Transform3D]
	var add := func(path: String, t: Transform3D) -> void:
		if not groups.has(path): groups[path] = []
		groups[path].append(t)
	var N := "res://assets/nature/%s.gltf"
	for i in 3200:
		var x := rng.randf_range(-150, 150); var z := rng.randf_range(-150, 150)
		if Vector2(x, z).length() < 18.0 or not _grassy(x, z): continue
		var forest := noise.get_noise_2d(x * 1.7 + 31.0, z * 1.7)
		if forest < -0.12 and rng.randf() < 0.85: continue
		var ok := true
		for q in placed:
			if q.distance_to(Vector2(x, z)) < 4.0: ok = false; break
		if not ok: continue
		placed.append(Vector2(x, z))
		var y := h(x, z); var s := rng.randf_range(0.85, 1.35)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
		var kind := "Pine_%d" % rng.randi_range(1, 5) if (forest > 0.15 or y > 8.0) else ("CommonTree_%d" % rng.randi_range(1, 5) if rng.randf() < 0.8 else "TwistedTree_%d" % rng.randi_range(1, 5))
		if rng.randf() < 0.01: kind = "DeadTree_%d" % rng.randi_range(1, 5)
		add.call(N % kind, Transform3D(b, Vector3(x, y - 0.15, z)))
	# Unterholz: Büsche, Farne, Pflanzen, Blumen, Pilze
	var under := ["Bush_Common", "Bush_Common_Flowers", "Fern_1", "Plant_1", "Plant_7", "Plant_1_Big", "Plant_7_Big", "Flower_3_Group", "Flower_4_Group", "Flower_3_Single", "Flower_4_Single", "Clover_1", "Clover_2", "Mushroom_Common", "Mushroom_Laetiporus", "Grass_Wispy_Tall", "Grass_Common_Tall"]
	for i in 5000:
		var a := rng.randf() * TAU; var r := sqrt(rng.randf()) * 140.0
		var x := cos(a) * r; var z := sin(a) * r
		if Vector2(x, z).length() < 7.0 or not _grassy(x, z): continue
		var k: String = under[rng.randi() % under.size()]
		if k.begins_with("Mushroom") and noise.get_noise_2d(x * 1.7 + 31.0, z * 1.7) < 0.1: continue
		var s := rng.randf_range(0.8, 1.3)
		add.call(N % k, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, h(x, z) - 0.05, z)))
	# Steine und Kiesel
	for i in 900:
		var x := rng.randf_range(-150, 150); var z := rng.randf_range(-150, 150)
		if Vector2(x, z).length() < 10.0: continue
		var y := h(x, z); if y < WATER_H - 0.5: continue
		var big := rng.randf() < 0.35
		var k := ("Rock_Medium_%d" % rng.randi_range(1, 3)) if big else ("Pebble_Round_%d" % rng.randi_range(1, 5) if rng.randf() < 0.5 else "Pebble_Square_%d" % rng.randi_range(1, 6))
		var s := rng.randf_range(0.7, 1.6) * (2.2 if big and rng.randf() < 0.2 else 1.0)
		add.call(N % k, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, y - 0.1 * s, z)))
	for path in groups:
		for part in Models.parts(path):
			var xs := []
			for t in groups[path]: xs.append(t * (part[1] as Transform3D))
			_mm(part[0], xs, null, not (path.contains("Flower") or path.contains("Clover") or path.contains("Pebble") or path.contains("Grass")))

# ---------- Rasen (GPU, wandert mit der Kamera) ----------
var lawns := []  # [MultiMeshInstance3D, ShaderMaterial, snap]

func _blade_mesh() -> ArrayMesh:
	# 3 Halme je Büschel, je 2 Segmente (gebogen), Höhe 0.3 m (Shader skaliert)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	for b in 3:
		var a := rng.randf() * TAU; var o := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.05)
		var side := Vector3(cos(a + 1.57), 0, sin(a + 1.57)); var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.03, 0.09)
		var hb := rng.randf_range(0.75, 1.0) * 0.3; var w := 0.022
		var p0 := o - side * w; var p1 := o + side * w
		var m := o + lean * 0.35 + Vector3(0, hb * 0.55, 0)
		var p2 := m - side * w * 0.7; var p3 := m + side * w * 0.7
		var tip := o + lean + Vector3(0, hb, 0)
		for v in [p0, p1, p3, p0, p3, p2, p2, p3, tip]:
			st.set_normal(Vector3(0, 1, 0)); st.add_vertex(v)
	return st.commit()

func _build_lawn() -> void:
	var n := int(SIZE / RES) + 1; var half := SIZE * 0.5
	var img := Image.create(n, n, false, Image.FORMAT_RF)
	for j in n:
		for i in n:
			img.set_pixel(i, j, Color(h(-half + i * RES, -half + j * RES), 0, 0))
	var ht := ImageTexture.create_from_image(img)
	var mesh := _blade_mesh(); var sh: Shader = load("res://shaders/lawn.gdshader")
	# [Abstand, Radius, Parameter] – Nah-Ring dicht, Fern-Ring 1/4 Dichte mit breiteren Halmen
	for cfg in [[0.2, 30.0, {"thin0": 16.0, "thin1": 30.0, "thin_to": 0.25, "end0": 28.0, "end1": 30.0}],
			[0.4, 75.0, {"fade_in0": 28.0, "fade_in1": 30.0, "thin0": 60.0, "thin1": 75.0, "thin_to": 0.0, "end0": 72.0, "end1": 75.0, "wscale": 1.6}]]:
		var sp: float = cfg[0]; var r: float = cfg[1]; var k := int(r / sp)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh
		mm.instance_count = (2 * k) * (2 * k)
		var idx := 0
		for j in range(-k, k):
			for i in range(-k, k):
				mm.set_instance_transform(idx, Transform3D(Basis(), Vector3(i * sp, 0, j * sp))); idx += 1
		var m := ShaderMaterial.new(); m.shader = sh
		m.set_shader_parameter("hmap", ht); m.set_shader_parameter("patch_noise", patch_tex)
		m.set_shader_parameter("size", SIZE); m.set_shader_parameter("texn", float(n)); m.set_shader_parameter("water_h", WATER_H)
		m.set_shader_parameter("spacing", sp); m.set_shader_parameter("transl", 0.45)
		for key in cfg[2]: m.set_shader_parameter(key, cfg[2][key])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-r, -60, -r), Vector3(2 * r, 120, 2 * r))
		add_child(mi)
		lawns.append([mi, m, sp * 4.0])

func _lawn_follow() -> void:
	var c := get_viewport().get_camera_3d()
	if c == null: return
	var cp := c.global_position
	for l in lawns:
		var s: float = l[2]
		(l[0] as Node3D).global_position = Vector3(floor(cp.x / s) * s, 0, floor(cp.z / s) * s)
		(l[1] as ShaderMaterial).set_shader_parameter("cam_pos", cp)

# ---------- Spieler ----------
func _build_player() -> void:
	player = CharacterBody3D.new(); player.set_script(load("res://scripts/player.gd"))
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8; cs.shape = cap; cs.position.y = 0.9
	player.add_child(cs)
	cam = Camera3D.new(); cam.position.y = 1.65; cam.fov = 72.0; cam.far = 600.0; player.add_child(cam)
	player.position = Vector3(0, h(0, 0) + 0.2, 6)
	add_child(player)

func _build_hud() -> void:
	var cl := CanvasLayer.new(); add_child(cl)
	hud = Label.new(); hud.position = Vector2(16, 12)
	hud.add_theme_font_size_override("font_size", 18); hud.add_theme_color_override("font_outline_color", Color.BLACK); hud.add_theme_constant_override("outline_size", 6)
	cl.add_child(hud)

func _unhandled_input(e: InputEvent) -> void:
	# F12: Bildschirmfoto in den Bilder-Ordner (für Rückmeldungen an Claude)
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F12:
		var dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES) + "/Kingdawn"
		DirAccess.make_dir_recursive_absolute(dir)
		var f := dir + "/kingdawn_%d.png" % Time.get_unix_time_from_system()
		get_viewport().get_texture().get_image().save_png(f)
		hud.text = "Foto gespeichert: " + f

func _process(dt: float) -> void:
	_lawn_follow()
	tod = fmod(tod + dt * tod_speed * (60.0 if Input.is_key_pressed(KEY_T) else 1.0), 1.0)
	_apply_tod()
	if hud:
		var hh := int(tod * 24.0); var mn := int(fmod(tod * 1440.0, 60.0))
		hud.text = "Kingdawn 2.0 – Welt-Prototyp   %02d:%02d   %d FPS\nWASD laufen · Maus umsehen · Shift rennen · Leertaste springen · T Zeit vorspulen · F12 Foto · Esc Maus frei" % [hh, mn, Engine.get_frames_per_second()]

# ---------- Testbilder (nur für Claude) ----------
func _shots(path: String) -> void:
	hud.visible = false
	var views := [[Vector3(0, 2.2, 6), Vector3(10, 1.5, -20)], [Vector3(20, 8, 60), Vector3(48, -1, 36)], [Vector3(-30, 20, -40), Vector3(10, 0, 10)], [Vector3(6, 1.0, 2), Vector3(8, 0.6, -4)]]
	player.set_physics_process(false)
	for i in views.size():
		var v = views[i]
		var p: Vector3 = v[0]; p.y += h(p.x, p.z)
		cam.global_position = p; cam.look_at(v[1] + Vector3(0, h(v[1].x, v[1].z), 0))
		_lawn_follow()
		for f in 8: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [path, i])
	get_tree().quit()
