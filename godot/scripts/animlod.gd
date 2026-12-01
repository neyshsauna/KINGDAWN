extends Node
## Animations-Detailstufen (wie in großen Open-World-Spielen):
## nahe Figuren jedes Bild, mittlere jedes 2./4. Bild, ferne gar nicht. Ferne Figuren werfen keinen Schatten.

var world
var list: Array = []      # [AnimationPlayer, Node3D, aufgelaufene Zeit, Stufe]
var frame := 0
const NEAR := [14.0, 18.0, 22.0, 28.0]     # je Grafikstufe: jedes Bild
const MID := [35.0, 45.0, 55.0, 70.0]      # jedes 2. Bild
const FAR := [70.0, 90.0, 110.0, 140.0]    # jedes 4. Bild, dahinter Pause
const SHADOW := [18.0, 28.0, 40.0, 60.0]   # Schatten nur bis hier

func register(ap: AnimationPlayer, n: Node3D) -> void:
	if ap == null: return
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	list.append([ap, n, 0.0, -1])

func _process(dt: float) -> void:
	frame += 1
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var cp := cam.global_position
	var q: int = world.quality
	var i := 0
	while i < list.size():
		var e: Array = list[i]
		if not is_instance_valid(e[0]) or not is_instance_valid(e[1]):
			list.remove_at(i); continue
		i += 1
		var n: Node3D = e[1]
		e[2] += dt
		if not n.is_visible_in_tree(): continue
		var d: float = cp.distance_to(n.global_position)
		var step := 1 if d < NEAR[q] else (2 if d < MID[q] else (4 if d < FAR[q] else 0))
		if step > 0 and (frame + i) % step == 0:
			(e[0] as AnimationPlayer).advance(e[2]); e[2] = 0.0
		elif step == 0: e[2] = minf(e[2], 0.5)
		var sh := 1 if d < SHADOW[q] else 0
		if sh != e[3]:
			e[3] = sh
			for m in n.find_children("*", "GeometryInstance3D", true, false):
				(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sh == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
