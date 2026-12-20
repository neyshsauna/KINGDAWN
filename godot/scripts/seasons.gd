extends Node3D
## Jahreszeiten: je 3 Tage Frühling → Sommer → Herbst → Winter.
## Herbst: buntes Laub, gelbe Wiesen. Winter: Schnee, Felder ruhen, keine Beeren, Kälte (Wollmantel oder Feuer hilft).
## Frühling: Felder wachsen schneller. Farben laufen über globale Shader-Werte (season_autumn, season_snow).

const NAMES := ["Frühling", "Sommer", "Herbst", "Winter"]
const DAYS := 3

var world
var autumn := 0.0
var snow := 0.0
var spring := 0.0   # Frühling: Blüten an Bäumen (season_spring)
var summer := 0.0   # Sommer: wärmeres Licht, trockeneres Gras (season_summer)
var _last := -1
var flakes: CPUParticles3D
var cold := false
var forced := -1          # Test: Jahreszeit erzwingen
var _roof_snow := false
var _roof_t := -99.0

func setup(w) -> void:
	world = w
	flakes = CPUParticles3D.new(); flakes.name = "Schnee"
	flakes.amount = 260; flakes.lifetime = 5.0; flakes.local_coords = false; flakes.emitting = false
	flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; flakes.emission_box_extents = Vector3(16, 1, 16)
	flakes.direction = Vector3(0.2, -1, 0.1); flakes.spread = 12; flakes.gravity = Vector3(0, -0.6, 0)
	flakes.initial_velocity_min = 1.2; flakes.initial_velocity_max = 2.0
	var q := QuadMesh.new(); q.size = Vector2(0.06, 0.06)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(1, 1, 1, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = m; flakes.mesh = q
	flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flakes)

func index() -> int:
	if forced >= 0: return forced
	return int((world.creatures.day - 1) / DAYS) % 4

func name_now() -> String: return NAMES[index()]

## Wachstums-Faktor für Felder (größer = langsamer)
func grow_factor() -> float:
	var wf: float = world.weather.grow_factor() if world and world.weather else 1.0
	match index():
		0: return 0.8 * wf
		3: return 4.0
	return wf

func berries_ok() -> bool: return index() != 3

func _process(dt: float) -> void:
	var s := index()
	var ta := 1.0 if s == 2 else 0.0
	var tsn := 1.0 if s == 3 else 0.0
	var k := clampf(dt * 0.05, 0.0, 1.0) if _last >= 0 else 1.0
	autumn = lerpf(autumn, ta, k); snow = lerpf(snow, tsn, k); summer = lerpf(summer, 1.0 if s == 1 else 0.0, k)
	spring = lerpf(spring, 1.0 if s == 0 else 0.0, k)
	if absf(autumn - ta) < 0.002: autumn = ta
	if absf(snow - tsn) < 0.002: snow = tsn
	RenderingServer.global_shader_parameter_set("season_autumn", autumn)
	RenderingServer.global_shader_parameter_set("season_snow", snow)
	RenderingServer.global_shader_parameter_set("season_summer", summer)
	RenderingServer.global_shader_parameter_set("season_spring", spring)
	if s != _last:
		if _last >= 0: _announce(s)
		_last = s
	var roofs := snow > 0.01
	if roofs != _roof_snow or (roofs and world.clock - _roof_t > 20.0):   # neu gebaute Häuser alle 20 s mitnehmen
		_roof_snow = roofs; _roof_t = world.clock
		load("res://scripts/house.gd").snow_roofs(get_tree(), roofs)
	# Schneefall folgt der Kamera (nachts und tags)
	flakes.emitting = s == 3
	var cam := get_viewport().get_camera_3d()
	if cam and s == 3: flakes.global_position = cam.global_position + Vector3(0, 7, 0) - cam.global_transform.basis.z * 6.0
	# Kälte im Winter: ohne Wollmantel und fern vom Feuer frierst du (mehr Hunger)
	cold = s == 3 and not world.surv.owns("coat") and not _near_fire()

func _near_fire() -> bool:
	var pp: Vector3 = world.player.global_position
	for p in world.build.placed:
		if int(p["id"]) in [2, 16, 17] and (p["pos"] as Vector3).distance_to(pp) < 7.0: return true
		if int(p["id"]) == 67:   # im Eigenheim ist es warm (Herd)
			var e: Array = load("res://scripts/house.gd").EIGEN[int(p["store"].get("lv", 1)) - 1]
			var loc: Vector3 = (pp - p["pos"]).rotated(Vector3.UP, -float(p["rot"]))
			if absf(loc.x) < e[0] * 0.5 + 0.3 and absf(loc.z) < e[1] * 0.5 + 0.3: return true
	if world.hut and pp.distance_to(world.HUT_POS) < 5.0: return true
	return false

func _announce(s: int) -> void:
	var txt: String = ["Der Frühling ist da – Felder wachsen jetzt schneller.",
		"Sommer! Lange warme Tage – gut zum Bauen und Ernten.",
		"Herbst: Die Blätter färben sich. Lege Vorräte für den Winter an!",
		"Winter! Felder ruhen, Beeren wachsen nicht. Ein Wollmantel oder ein Feuer hält dich warm."][s]
	world.toast(txt)
	if world.sound: world.sound.ui("open")
