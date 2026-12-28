extends SkeletonModifier3D
## Schilddach (Schildkröte): 1 = erste Reihe hält den Schild vor sich, 2 = dahinter über dem Kopf. 0 = aus (Schild wieder am Unterarm).
var art := 0
var schild: Node3D          # hängt sonst am Unterarm (weapons.strap)
var figur: Node3D           # Blick nach +Z
var _heim := Transform3D()
var _k := 0.0               # 0…1: weich heben und senken

static func an_figur(u, a: int) -> void:
	var m = u.get_meta("schildmod") if u.has_meta("schildmod") else null
	if m == null:
		if a == 0 or u.human == null: return
		var s: Node3D = null
		for b in u.human.skel.get_children():
			if b is BoneAttachment3D and (b as BoneAttachment3D).bone_name == "lowerarm_l" and b.get_child_count() > 0: s = b.get_child(0)
		if s == null: return
		m = load("res://scripts/schild_mod.gd").new(); m.schild = s; m.figur = u; m._heim = s.transform; u.human.skel.add_child(m); u.set_meta("schildmod", m)
	if a > 0: m.art = a; m.active = true
	m.set_meta("ziel", 1.0 if a > 0 else 0.0)

func _richten(sk: Skeleton3D, nm: String, kind: String, hin: Vector3) -> void:
	var i := sk.find_bone(nm); var c := sk.find_bone(kind)
	if i < 0 or c < 0: return
	var g := sk.get_bone_global_pose(i); var ist := sk.get_bone_global_pose(c).origin - g.origin
	var soll := (sk.global_basis.inverse() * hin).normalized(); if ist.length() < 0.001: return
	g.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(ist.normalized(), soll), _k)) * g.basis
	sk.set_bone_global_pose(i, g)

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or not is_instance_valid(schild) or not is_instance_valid(figur): return
	_k = move_toward(_k, float(get_meta("ziel", 0.0)), get_process_delta_time() * 3.0)
	if _k <= 0.0:
		schild.top_level = false; schild.transform = _heim; active = false; return
	var f := figur.global_basis.orthonormalized(); var vor := f.z; var links := f.x
	if art == 2: _richten(sk, "upper_armL", "forearmL", Vector3.UP * 0.75 + vor * 0.15 + links * 0.75); _richten(sk, "forearmL", "handL", Vector3.UP + links * 0.02 + vor * 0.08)
	else: _richten(sk, "upper_armL", "forearmL", vor * 0.85 - Vector3.UP * 0.45 + links * 0.1); _richten(sk, "forearmL", "handL", vor * 0.45 - links * 0.85 + Vector3.UP * 0.15)
	var hand := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("handL"))).origin
	var b: Basis; var p: Vector3
	if art == 2:
		b = Basis(links, vor, -links.cross(vor)); if b.z.y < 0.0: b = Basis(-links, vor, Vector3.UP)   # Vorderseite nach oben
		b = b * Basis(Vector3.RIGHT, 0.12); p = Vector3(figur.global_position.x, maxf(hand.y + 0.08, figur.global_position.y + 1.66), figur.global_position.z) + vor * 0.12   # über Helm und Busch
	else: b = Basis(links, Vector3.UP, vor); p = figur.global_position + Vector3.UP * 1.0 + vor * (0.50 if art == 1 else 0.4)
	schild.top_level = true
	schild.global_transform = ((schild.get_parent() as Node3D).global_transform * _heim).orthonormalized().interpolate_with(Transform3D(b, p), _k)
