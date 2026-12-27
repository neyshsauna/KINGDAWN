extends Node3D
## Wetter wie in der Web-Version, nur leiser: klar → bewölkt → Regen → Gewitter, Nebel am Morgen.
## Regen fällt nicht unter Dächern; drinnen klingt er dumpf (Tiefpass auf dem Bus „Wetter“).
## Im Winter kein Regen (dort schneit es, seasons.gd). Regen lässt Felder schneller wachsen.

const NAMES := ["Klar", "Bewölkt", "Regen", "Gewitter", "Nebel"]
# [Bewölkung, Regen, Nebel] je Zustand
const LOOK := [[0.0, 0.0, 0.0], [0.6, 0.0, 0.1], [0.85, 0.7, 0.25], [1.0, 1.0, 0.3], [0.4, 0.0, 1.0]]

var world
var state := 0
var forced := -1             # Test/Erlass: Zustand festhalten
var cloud := 0.0; var wet := 0.0; var fog := 0.0
var indoors := false
var flash := 0.0             # Blitzhelligkeit 0..1
var _left := 240.0
var _roof_t := 0.0
var _bolt_t := 8.0
var rain: GPUParticles3D
var _rain_snd: AudioStreamPlayer
var _bus := -1
var _lp: AudioEffectLowPassFilter

func setup(w) -> void:
	world = w
	_bus = AudioServer.bus_count; AudioServer.add_bus(); AudioServer.set_bus_name(_bus, "Wetter")
	_lp = AudioEffectLowPassFilter.new(); _lp.cutoff_hz = 20000.0; AudioServer.add_bus_effect(_bus, _lp)
	_rain_snd = AudioStreamPlayer.new(); _rain_snd.bus = "Wetter"; _rain_snd.volume_db = -80.0
	_rain_snd.stream = load("res://assets/sound/amb_rain.ogg"); (_rain_snd.stream as AudioStreamOggVorbis).loop = true
	add_child(_rain_snd)
	rain = GPUParticles3D.new(); rain.name = "Regen"
	rain.amount = 700 if OS.has_feature("mobile") else 2000
	rain.lifetime = 1.1; rain.local_coords = false; rain.emitting = false; rain.amount_ratio = 0.0
	rain.visibility_aabb = AABB(Vector3(-16, -20, -16), Vector3(32, 24, 32))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(11, 0.5, 11)
	pm.direction = Vector3(0.08, -1, 0.04); pm.spread = 3.0; pm.gravity = Vector3(0, -9.8, 0)
	pm.initial_velocity_min = 11.0; pm.initial_velocity_max = 14.0
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	rain.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(0.018, 0.55)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.albedo_color = Color(0.8, 0.86, 0.96, 0.5)
	q.material = m; rain.draw_pass_1 = q
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)
	if not OS.has_feature("mobile"):   # Tropfen enden auf Dächern und Boden (Höhenbild um die Kamera)
		var hf := GPUParticlesCollisionHeightField3D.new(); hf.size = Vector3(34, 40, 34)
		hf.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_256; hf.follow_camera_enabled = true
		hf.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
		add_child(hf)

func name_now() -> String: return NAMES[state]
func raining() -> bool: return wet > 0.3 and not _winter()
func _winter() -> bool: return world.seasons != null and world.seasons.index() == 3
func _in_cave() -> bool: return world.caves != null and world.caves.current >= 0

## Nächster Zustand: meist klar/bewölkt, Regen öfter im Frühling/Herbst, Nebel nur morgens
func _pick() -> int:
	var s: int = world.seasons.index() if world.seasons else 0
	var r := randf()
	var morning: bool = world.tod > 0.2 and world.tod < 0.36
	if morning and r < 0.3: return 4
	if s == 3: return 1 if r < 0.55 else 0
	var p_rain := 0.3 if s != 1 else 0.18
	if r < p_rain * 0.35: return 3
	if r < p_rain: return 2
	if r < p_rain + 0.3: return 1
	return 0

func _process(dt: float) -> void:
	if world == null or world.player == null: return
	if forced >= 0: state = forced
	else:
		_left -= dt
		if _left <= 0.0:
			state = _pick(); _left = randf_range(150.0, 420.0)
			if state in [2, 3] and not _winter(): world.toast(tr({2: "Es fängt an zu regnen.", 3: "Ein Gewitter zieht auf!"}[state]))
	if _winter() and state in [2, 3]: state = 1
	var tgt: Array = LOOK[state]
	var k := clampf(dt * 0.12, 0.0, 1.0) if forced < 0 else 1.0
	cloud = lerpf(cloud, tgt[0], k); wet = lerpf(wet, tgt[1], k); fog = lerpf(fog, tgt[2], k)
	var cave := _in_cave()
	# Dach über dem Kopf? (alle 0,3 s ein Strahl nach oben)
	_roof_t -= dt
	if _roof_t <= 0.0:
		_roof_t = 0.3
		var cam := get_viewport().get_camera_3d()
		indoors = false
		if cam:
			var from: Vector3 = cam.global_position + Vector3(0, 0.3, 0)
			var qp := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 30, 0))
			qp.exclude = [world.player.get_rid()]
			indoors = not get_world_3d().direct_space_state.intersect_ray(qp).is_empty() or _under_roof(cam.global_position)
	var cam3 := get_viewport().get_camera_3d()
	if cam3: rain.global_position = cam3.global_position + Vector3(0, 9, 0) - cam3.global_transform.basis.z * 5.0
	var rain_on := wet > 0.02 and not cave and not (Biome.an and cam3 and Biome.bei(cam3.global_position) in [Biome.SCHNEE, Biome.WUESTE])   # dort schneit es bzw. bleibt trocken
	rain.emitting = rain_on
	rain.amount_ratio = clampf(wet, 0.0, 1.0)
	rain.visible = rain_on and not indoors
	if world.seasons and world.seasons.flakes: world.seasons.flakes.visible = not indoors
	# Klang: leise Schleife, drinnen dumpf und noch leiser; Höhle: nichts
	var vs: float = world.sound.vol_sfx if world.sound else 1.0
	var lin := 0.0 if cave else wet * 0.55 * vs * (0.5 if indoors else 1.0)
	var cur := db_to_linear(_rain_snd.volume_db)
	cur = move_toward(cur, lin, dt * 0.2)
	_rain_snd.volume_db = linear_to_db(maxf(cur, 0.0001))
	if cur > 0.002 and not _rain_snd.playing: _rain_snd.play()
	elif cur <= 0.002 and _rain_snd.playing: _rain_snd.stop()
	_lp.cutoff_hz = move_toward(_lp.cutoff_hz, 900.0 if indoors else 20000.0, dt * 40000.0)
	# Blitz und Donner
	flash = maxf(0.0, flash - dt * 6.0)
	if state == 3 and not cave and wet > 0.6:
		_bolt_t -= dt
		if _bolt_t <= 0.0:
			_bolt_t = randf_range(9.0, 24.0)
			_bolt()

## Häuser/Hütte haben keine Dach-Kollision → Grundriss prüfen (Gruppe „dach“, Meta half = halbe Breite, Höhe, halbe Tiefe)
func _under_roof(p: Vector3) -> bool:
	for n in get_tree().get_nodes_in_group("dach"):
		var hn := n as Node3D
		if hn.global_position.distance_squared_to(p) > 900.0: continue
		var hv: Vector3 = hn.get_meta("half")
		var l: Vector3 = hn.global_transform.affine_inverse() * p
		if absf(l.x) < hv.x and absf(l.z) < hv.z and l.y > -0.5 and l.y < hv.y: return true
	return false

func _bolt() -> void:
	var near := randf() < 0.4
	flash = 1.0 if near else 0.5
	get_tree().create_timer(0.14).timeout.connect(func(): flash = maxf(flash, 0.7 if near else 0.3))
	var delay := randf_range(0.3, 1.2) if near else randf_range(2.0, 4.5)
	get_tree().create_timer(delay).timeout.connect(func():
		var a := AudioStreamPlayer.new(); a.bus = "Wetter"
		a.stream = load("res://assets/sound/%s.ogg" % ("thunder1" if near else "thunder2"))
		var vs: float = world.sound.vol_sfx if world.sound else 1.0
		a.volume_db = linear_to_db(maxf(vs, 0.001)) + (-3.0 if near else -9.0)
		add_child(a); a.play(); a.finished.connect(a.queue_free))

## Licht/Nebel dämpfen (main._apply_tod ruft das nach der Tageszeit auf)
func apply(sun: DirectionalLight3D, env: Environment) -> void:
	sun.light_energy *= 1.0 - 0.72 * cloud
	sun.shadow_opacity = 1.0 - 0.8 * cloud
	env.ambient_light_energy *= 1.0 - 0.25 * cloud
	env.fog_density = minf(1.0, 0.7 + 0.3 * maxf(fog, wet))
	env.fog_depth_curve = lerpf(1.6, 0.9, fog)
	env.fog_depth_begin = lerpf(45.0, 6.0, maxf(fog, wet * 0.4))
	env.background_energy_multiplier = 1.0 - 0.45 * cloud
	if env.sky and env.sky.sky_material is ShaderMaterial: (env.sky.sky_material as ShaderMaterial).set_shader_parameter("coverage", 0.47 + 0.45 * cloud)
	env.fog_depth_end = lerpf(world.fog_end_base, minf(world.fog_end_base, 60.0), maxf(fog, wet * 0.5))
	env.adjustment_saturation = 1.05 - 0.3 * cloud
	env.adjustment_brightness = 1.04 - 0.08 * cloud + flash * 0.7
	if not has_meta("ap0"): set_meta("ap0", env.fog_aerial_perspective)
	env.fog_aerial_perspective = float(get_meta("ap0"))   # nach dem Kameraflug wieder der normale Wert
	if world.flying:   # Kameraflug (Startwahl): Dunst in der Ferne
		env.fog_depth_begin = 110.0; env.fog_depth_end = 780.0; env.fog_density = 0.7; env.fog_aerial_perspective = 0.4; env.fog_depth_curve = 1.5   # Dunst in der Ferne: Tiefe statt Spielzeuglandschaft

func grow_factor() -> float: return 0.8 if raining() else 1.0
