extends SkeletonModifier3D
## Umhang-Knochen nach der Animation ausrichten: hängt nach unten (Schwerkraft), dreht mit dem Oberkörper,
## weicht nach hinten aus, sobald Knie/Fuß sonst durchs Tuch stoßen, und hebt sich beim Laufen etwas an.
## Arbeitet im Skelettraum; to_root bildet ihn auf Figurkoordinaten ab (Y oben, Figur blickt +Z).

var to_root := Transform3D()
var _ang := 0.0
var _last_pos := Vector3.ZERO
var _speed := 0.0
var _t := 0.0
var _ids := {}
var profile := []        # [links, rechts] × 12 Höhenstufen à 10 cm: Ruhewinkel des Tuchs (von Character)
var min_ang := 0.0       # Mindestausschlag, z. B. um den Saum einer Robe freizuhalten

const CLEAR := 0.10       # Abstand Knochen → Tuch (Wade, Ferse, Stiefel liegen hinter dem Knochen)

func _process_modification_with_delta(delta: float) -> void:
	_run(delta)

func _run(dt: float) -> void:
	var sk := get_skeleton()
	if sk == null: return
	if _ids.is_empty():
		for n in ["cape", "spine_03", "thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r"]: _ids[n] = sk.find_bone(n)
		_last_pos = sk.global_position
	var ci: int = _ids["cape"]; var si: int = _ids["spine_03"]
	if ci < 0 or si < 0: return
	dt = maxf(dt, 0.001)
	_t += dt
	var mv := sk.global_position - _last_pos; mv.y = 0.0
	_last_pos = sk.global_position
	_speed = lerpf(_speed, clampf(mv.length() / dt, 0.0, 12.0), 1.0 - exp(-dt * 4.0))
	var ib := to_root.basis.inverse()
	var down := (ib * Vector3.DOWN).normalized()
	var spine: Transform3D = sk.get_bone_global_pose(si)
	var spine_rest: Transform3D = sk.get_bone_global_rest(si)
	var rot := spine.basis.orthonormalized() * spine_rest.basis.orthonormalized().inverse()
	# Rückenrichtung folgt dem Oberkörper, bleibt aber waagerecht (Tuch hängt immer nach unten)
	var back := rot * (ib * Vector3.FORWARD)
	back = (back - down * back.dot(down)).normalized()
	var pivot: Vector3 = spine * (spine_rest.affine_inverse() * sk.get_bone_global_rest(ci).origin)
	# nötiger Winkel, damit Knie, Schienbein und Fuß hinter dem Tuch bleiben
	var need := min_ang
	for sd in 2:
		var side: String = ["_l", "_r"][sd]
		var knee: Vector3 = sk.get_bone_global_pose(_ids["calf" + side]).origin
		var foot: Vector3 = sk.get_bone_global_pose(_ids["foot" + side]).origin
		for q in [knee, knee.lerp(foot, 0.5), foot]:
			var r: Vector3 = q - pivot
			var ry := r.dot(down)
			if ry < 0.25 or profile.is_empty(): continue
			var a_c: float = profile[sd][clampi(int(ry / 0.1), 0, 11)]
			need = maxf(need, atan2(r.dot(back) + CLEAR, ry) - a_c)
	need = minf(need + 0.06 * clampf(_speed / 5.0, 0.0, 1.0) + 0.02 * sin(_t * 2.3) * clampf(_speed / 3.0, 0.0, 1.0), 1.0)
	# schnell ausweichen, langsam zurückfallen
	_ang = need if need > _ang else lerpf(_ang, need, 1.0 - exp(-dt * 5.0))
	var d0 := down
	var d1 := (down * cos(_ang) + back * sin(_ang)).normalized()
	var rest_back := (ib * Vector3.FORWARD); rest_back = (rest_back - down * rest_back.dot(down)).normalized()
	var yaw := Basis(Quaternion(rest_back, back))       # Drehung des Oberkörpers um die Hochachse
	var swing := Basis(Quaternion(d0, d1))               # Ausweichen nach hinten
	sk.set_bone_global_pose(ci, Transform3D(swing * yaw, pivot))
