extends SceneTree
# Misst Knochenlagen (Ruhepose, Weltraum) und Körperquerschnitte der Outfits
func _init() -> void:
	for f in ["Male_Peasant", "Male_Ranger", "Female_Peasant"]:
		var s: Node3D = (load("res://assets/characters/%s.gltf" % f) as PackedScene).instantiate()
		var sk: Skeleton3D = s.find_child("Skeleton3D", true, false)
		var out: String = f + " | "
		for b in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r", "thigh_r", "calf_r", "foot_r"]:
			var i := sk.find_bone(b)
			var t: Transform3D = sk.get_bone_global_rest(i)
			out += "%s %s  " % [b, (_xf(sk, s) * t.origin).snapped(Vector3.ONE * 0.01)]
		print(out)
		# Querschnitte: Breite x / Tiefe z je Höhe
		var ys: Array = [0.9, 1.0, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 1.8]
		var mn := {}; var mx := {}
		for mi in s.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if not m.name.contains("Body") and not m.name.contains("Arms") and not m.name.contains("Legs"): continue
			var v: PackedVector3Array = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for p in v:
				for y in ys:
					if absf(p.y - y) < 0.02 and absf(p.x) < 0.3:
						if not mn.has(y): mn[y] = p; mx[y] = p
						mn[y] = Vector3(minf(mn[y].x, p.x), y, minf(mn[y].z, p.z)); mx[y] = Vector3(maxf(mx[y].x, p.x), y, maxf(mx[y].z, p.z))
		for y in ys:
			if mn.has(y): print("  y=%.1f x %.2f..%.2f  z %.2f..%.2f" % [y, mn[y].x, mx[y].x, mn[y].z, mx[y].z])
		s.free()
	quit()

func _xf(n: Node3D, top: Node3D) -> Transform3D:
	var t := Transform3D()
	var c: Node = n
	while c != null and c != top:
		if c is Node3D: t = (c as Node3D).transform * t
		c = c.get_parent()
	return t
