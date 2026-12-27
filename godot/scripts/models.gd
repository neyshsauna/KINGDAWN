extends RefCounted
class_name Models
## Lädt glTF-Modelle (Quaternius) als Liste aus [Mesh, lokale Transform]; Blätter bekommen den Wind-Shader,
## Vertexfarben (Winddaten) werden nicht mehr als Farbe benutzt.
static var cache := {}
static var leaf_shader: Shader = preload("res://shaders/leaves.gdshader")
static var paint_shader: Shader = preload("res://shaders/paint.gdshader")

static var vox := true   # Würfelstil (26.12.): Natur kommt aus Vox statt aus den Quaternius-Dateien
static func parts(path: String) -> Array:
	if cache.has(path): return cache[path]
	if vox and path.begins_with("res://assets/nature/"):
		var vp := Vox.nature(path)
		if vp.is_empty(): vp = Biome.teile(path)   # Palmen, Schneetannen, Urwaldbäume
		if not vp.is_empty(): cache[path] = vp; return vp
	var root: Node3D = load(path).instantiate()
	var out := []
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (m as MeshInstance3D).mesh.duplicate()
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s)
			if mat is BaseMaterial3D:
				var bm: BaseMaterial3D = mat
				var n := String(bm.resource_name).to_lower()
				if n.contains("lea") or n.contains("grass") or n.contains("flower") or n.contains("fern") or n.contains("plant") or n.contains("clover") or n.contains("petal"):
					var sm := ShaderMaterial.new(); sm.shader = leaf_shader
					var tx: Texture2D = bm.albedo_texture
					if tx and tx.resource_path.ends_with("Leaves_TwistedTree_C.png"):
						# Pack liefert TwistedTree-Blätter rot (Herbst) – weiße Maske + Grün-Tint
						tx = load("res://assets/nature/Leaves_TwistedTree.png")
						sm.set_shader_parameter("tint", Color(0.33, 0.50, 0.17))
					sm.set_shader_parameter("tex", tx)
					sm.set_shader_parameter("sway", 0.05 if n.contains("lea") else 0.12)
					var bloom := n.contains("flower") or n.contains("petal") or (path.contains("Plant_7") and not n.contains("lea"))   # helle Blüten leuchten sonst im Gegenlicht
					sm.set_shader_parameter("transl", 0.2 if bloom else 0.55)
					if bloom: sm.set_shader_parameter("rim", 0.06); sm.set_shader_parameter("tint", Color(0.9, 0.86, 0.8) if path.contains("Plant_7") else Color(0.78, 0.76, 0.74))   # Stauden-Gelb kräftiger
					sm.set_shader_parameter("lift", 1.0 if n.contains("lea") else 0.0)
					var bare := n.contains("lea") and (path.contains("CommonTree") or path.contains("TwistedTree"))   # Laubbäume kahl, Nadelbäume bleiben
					sm.set_shader_parameter("winter_hide", 2.0 if bare else (1.0 if bloom or path.contains("Flower_") else 0.0))   # im Winter keine Blüten, kein Laub
					sm.set_shader_parameter("autumn_ok", 0.0 if path.contains("Pine") else (0.5 if (n.contains("grass") or n.contains("clover")) else 1.0))
					mesh.surface_set_material(s, sm)
				else:
					var pm := ShaderMaterial.new(); pm.shader = paint_shader
					pm.set_shader_parameter("col", bm.albedo_color)
					if bm.albedo_texture: pm.set_shader_parameter("tex", bm.albedo_texture); pm.set_shader_parameter("has_tex", true)
					if bm.normal_enabled and bm.normal_texture: pm.set_shader_parameter("nmap", bm.normal_texture); pm.set_shader_parameter("has_n", true)
					var rocky := n.contains("rock") or n.contains("stone") or n.contains("pebble") or path.contains("Rock")
					pm.set_shader_parameter("moss", 0.85 if rocky and not path.contains("Pebble") else 0.0)
					pm.set_shader_parameter("bark", 1.0 if n.contains("bark") else 0.0)
					pm.set_shader_parameter("wbark", 1.0 if n.contains("bark") and (path.contains("CommonTree") or path.contains("TwistedTree")) else 0.0)
					mesh.surface_set_material(s, pm)
		out.append([mesh, _global(m, root)])
	root.free()
	cache[path] = out
	return out

static func _global(n: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY; var c: Node = n
	while c != root and c != null:
		t = (c as Node3D).transform * t; c = c.get_parent()
	return t

static func aabb(path: String) -> AABB:
	var a := AABB(); var first := true
	for p in parts(path):
		var b: AABB = p[1] * (p[0] as Mesh).get_aabb()
		a = b if first else a.merge(b); first = false
	return a
