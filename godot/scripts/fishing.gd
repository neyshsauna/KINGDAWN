extends Node3D
## Angeln: Mit der Angel aufs Wasser schauen, E = auswerfen. Wenn der Schwimmer zuckt („Biss!“), schnell E drücken.
## Zu früh oder zu spät → der Fisch ist weg. Wie im Original: lehrt Geduld und Reaktion.

var world
var state := ""          # "" | "wait" | "bite"
var t := 0.0
var spot := Vector3.ZERO
var from := Vector3.ZERO
var bob: MeshInstance3D
var line: MeshInstance3D
var im: ImmediateMesh

func setup(w) -> void:
	world = w
	bob = MeshInstance3D.new(); bob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := SphereMesh.new(); sm.radius = 0.09; sm.height = 0.18
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.95, 0.15, 0.1); sm.material = m
	bob.mesh = sm; bob.visible = false; add_child(bob)
	line = MeshInstance3D.new(); im = ImmediateMesh.new(); line.mesh = im
	var lm := StandardMaterial3D.new(); lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; lm.albedo_color = Color(0.9, 0.9, 0.85, 0.8)
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; lm.cull_mode = BaseMaterial3D.CULL_DISABLED; line.material_override = lm
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)

## Wasser vor dem Spieler (2–8 m)?
func _water_ahead() -> Variant:
	var pl = world.player
	var fwd := Vector3(-sin(pl.yaw), 0, -cos(pl.yaw))
	# Wurfweite 5–9 m (Schwimmer gut sichtbar, nicht hinter der Figur)
	for k in range(4, 19):
		var p: Vector3 = pl.global_position + fwd * (k * 0.5)
		if world.h(p.x, p.z) < world.WATER_H - 0.15:
			var far: Vector3 = p + fwd * 3.0
			if world.h(far.x, far.z) < world.WATER_H - 0.15: p = far
			return Vector3(p.x, world.WATER_H, p.z)
	return null

func prompt() -> String:
	match state:
		"wait": return "Warte auf einen Biss …  (E zu früh = Fisch weg)"
		"bite": return "BISS!  Jetzt  E  drücken!"
	return ""

func can_cast() -> bool: return state == "" and _water_ahead() != null

func act() -> void:
	match state:
		"":
			var w = _water_ahead()
			if w == null:
				world.toast("Stell dich ans Ufer und schau aufs Wasser, dann wirf die Angel aus.")
				return
			spot = w; from = world.player.global_position
			state = "wait"; t = randf_range(3.0, 8.0) * (0.7 if world.research.has("fish") else 1.0)
			bob.global_position = spot; bob.visible = true
			world.player.model.cur = ""; world.player.model.play("OverhandThrow", 0.1, 1.3)
			world.player.model_yaw = world.player.yaw
			world.sound.play("splash", spot, -8.0, 1.3)
		"wait":
			world.toast("Zu früh gezogen – der Fisch ist weg.")
			_end()
		"bite":
			var n := 2 if randf() < 0.15 else 1
			world.surv.add("fish", n)
			world.surv.wear("rod")
			world.sound.play("splash", spot, 0.0, 0.9)
			world.fx_hit(spot + Vector3(0, 0.1, 0), Color(0.6, 0.8, 1.0))
			world.toast("Gefangen: %d Fisch%s! Brate ihn am Lagerfeuer." % [n, "e" if n > 1 else ""])
			if world.goals and world.goals.has_method("note"): world.goals.note("fish")
			_end()

func _end() -> void:
	state = ""; bob.visible = false; im.clear_surfaces()

func _process(dt: float) -> void:
	if state == "": return
	var pl = world.player
	if pl.global_position.distance_to(from) > 1.5 or world.surv.equipped() != "rod" or world.player_dead:
		_end(); return
	t -= dt
	var clk: float = world.clock
	if state == "wait":
		bob.global_position = spot + Vector3(0, 0.12 + sin(clk * 3.0) * 0.02, 0)
		if t <= 0.0:
			state = "bite"; t = 1.3
			world.sound.play("splash", spot, -2.0, 1.1)
			if world.sound: world.sound.ui("select")
	elif state == "bite":
		bob.global_position = spot + Vector3(0, 0.02 + sin(clk * 25.0) * 0.06, 0)
		if t <= 0.0:
			world.toast("Zu spät – der Fisch hat den Köder geklaut.")
			_end(); return
	# Schnur von der Angelspitze zum Schwimmer
	var tip: Vector3 = pl.global_position + Vector3(0, 2.4, 0)
	if pl._tool_node and is_instance_valid(pl._tool_node) and pl._tool_node.has_meta("tip"):
		tip = pl._tool_node.global_transform * (pl._tool_node.get_meta("tip") as Vector3)
	# als schmales Band zur Kamera gedreht (1-Pixel-Linien sieht man auf dem Handy kaum)
	var cp: Vector3 = get_viewport().get_camera_3d().global_position
	im.clear_surfaces(); im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var b := bob.global_position
	for i in 13:
		var f := i / 12.0
		var p := tip.lerp(b, f) - Vector3(0, sin(f * PI) * 0.35, 0)
		var side := (b - tip).cross(cp - p).normalized() * 0.012
		im.surface_add_vertex(p - side); im.surface_add_vertex(p + side)
	im.surface_end()
