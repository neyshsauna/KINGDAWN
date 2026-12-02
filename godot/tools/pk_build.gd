extends SceneTree
## Web-Figuren (aus web.html exportiert, tools_py/pk_extract.py → JSON) als Godot-Szenen bauen:
## godot --headless --path . -s res://tools/pk_build.gd -- /tmp/kdw/pk
## Ergebnis: res://assets/pk/<Name>.scn mit Skeleton3D, Teil-Meshes (body/hair), AnimationPlayer (Clips aus dem Web-Spiel).
const ONCE := ["death", "hit", "bow"]

func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json"): _build(dir + "/" + f)
	quit()

func _q(a: Array, o: int) -> Quaternion: return Quaternion(a[o], a[o + 1], a[o + 2], a[o + 3]).normalized()
func _v(a: Array, o: int) -> Vector3: return Vector3(a[o], a[o + 1], a[o + 2])

func _build(path: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var name: String = d["name"]
	var root := Node3D.new(); root.name = name
	var sk := Skeleton3D.new(); sk.name = "Skeleton3D"; root.add_child(sk); sk.owner = root
	var bones: Array = d["bones"]
	var bw: Array = []   # Bind-Pose in Weltkoordinaten
	for i in bones.size():
		bw.append(Transform3D(Basis(_q(d["bindQ"][i], 0)), _v(d["bindP"][i], 0)))
	for i in bones.size():
		sk.add_bone(bones[i][0])
	for i in bones.size():
		var p: int = bones[i][1]
		if p >= 0: sk.set_bone_parent(i, p)
		var rest: Transform3D = bw[i] if p < 0 else (bw[p] as Transform3D).affine_inverse() * bw[i]
		sk.set_bone_rest(i, rest); sk.set_bone_pose(i, rest)
	var skin := Skin.new()
	for i in bones.size(): skin.add_named_bind(bones[i][0], (bw[i] as Transform3D).affine_inverse())
	var tex: Texture2D = load("res://assets/pk/tex_%s.png" % d["pk"])
	var mat := StandardMaterial3D.new(); mat.albedo_texture = tex; mat.roughness = 0.85
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for part in d["parts"]:
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _v3(part["pos"]); arr[Mesh.ARRAY_NORMAL] = _v3(part["nrm"])
		var uv := PackedVector2Array(); var u: Array = part["uv"]
		for k in range(0, u.size(), 2): uv.append(Vector2(u[k], 1.0 - u[k + 1]))
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_BONES] = PackedInt32Array(part["j"])
		# Gewichte kommen als Bytes (0–255) → je Ecke auf Summe 1 bringen
		var w: Array = part["w"]; var wf := PackedFloat32Array(); wf.resize(w.size())
		for k in range(0, w.size(), 4):
			var sum: float = float(w[k]) + float(w[k + 1]) + float(w[k + 2]) + float(w[k + 3])
			for q in 4: wf[k + q] = float(w[k + q]) / maxf(sum, 1.0) if sum > 0.0 else (1.0 if q == 0 else 0.0)
		arr[Mesh.ARRAY_WEIGHTS] = wf
		# three.js: Dreiecke gegen den Uhrzeigersinn, Godot: im Uhrzeigersinn → Reihenfolge je Dreieck tauschen
		for key in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV]: arr[key] = _flip(arr[key], 1)
		arr[Mesh.ARRAY_BONES] = _flip(arr[Mesh.ARRAY_BONES], 4); arr[Mesh.ARRAY_WEIGHTS] = _flip(arr[Mesh.ARRAY_WEIGHTS], 4)
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); m.surface_set_material(0, mat)
		var mi := MeshInstance3D.new(); mi.name = String(part["n"]).validate_node_name(); mi.mesh = m; mi.skin = skin
		mi.set_meta("kind", part["k"])
		sk.add_child(mi); mi.owner = root; mi.skeleton = NodePath("..")
	var ap := AnimationPlayer.new(); ap.name = "AnimationPlayer"; root.add_child(ap); ap.owner = root
	var lib := AnimationLibrary.new()
	for cname in d["clips"]:
		var c: Dictionary = d["clips"][cname]
		var an := Animation.new(); an.length = float(c["d"])
		an.loop_mode = Animation.LOOP_NONE if ONCE.has(cname) else Animation.LOOP_LINEAR
		var n: int = int(c["n"]); var fr: Array = c["f"]
		for i in bones.size():
			var p: int = bones[i][1]
			var tr := an.add_track(Animation.TYPE_ROTATION_3D); an.track_set_path(tr, NodePath("Skeleton3D:" + String(bones[i][0])))
			# Lage für alle Knochen mitschreiben: das Web-Spiel setzt Kinder über eigene Versätze (G.LT), nicht über die Bind-Pose
			var tp := an.add_track(Animation.TYPE_POSITION_3D); an.track_set_path(tp, NodePath("Skeleton3D:" + String(bones[i][0])))
			for f in n:
				var t := float(c["d"]) * f / maxf(n - 1, 1)
				var row: Array = fr[f]
				var wq := _q(row, i * 7 + 3); var wp := _v(row, i * 7)
				if p < 0:
					an.rotation_track_insert_key(tr, t, wq); an.position_track_insert_key(tp, t, wp)
				else:
					var pq := _q(row, p * 7 + 3); var pp := _v(row, p * 7)
					an.rotation_track_insert_key(tr, t, (pq.inverse() * wq).normalized())
					an.position_track_insert_key(tp, t, pq.inverse() * (wp - pp))
		lib.add_animation(cname, an)
	ap.add_animation_library("", lib)
	var ps := PackedScene.new(); ps.pack(root)
	ResourceSaver.save(ps, "res://assets/pk/%s.scn" % name)
	print("ok ", name)

func _v3(a: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in range(0, a.size(), 3): out.append(Vector3(a[k], a[k + 1], a[k + 2]))
	return out

func _flip(a, stride: int):
	var out = a.duplicate()
	var tri := 3 * stride
	for t in range(0, a.size(), tri):
		for k in stride:
			out[t + stride + k] = a[t + 2 * stride + k]; out[t + 2 * stride + k] = a[t + stride + k]
	return out
