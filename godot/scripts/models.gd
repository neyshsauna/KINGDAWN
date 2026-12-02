extends RefCounted
class_name Models
## Lädt glTF-Modelle (Quaternius) als Liste aus [Mesh, lokale Transform]; Blätter bekommen den Wind-Shader,
## Vertexfarben (Winddaten) werden nicht mehr als Farbe benutzt.
static var cache := {}
static var leaf_shader: Shader = preload("res://shaders/leaves.gdshader")
static var paint_shader: Shader = preload("res://shaders/paint.gdshader")

static func parts(path: String) -> Array:
	if cache.has(path): return cache[path]
	var root: Node3D = load(path).instantiate()
	var out := []
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (m as MeshInstance3D).mesh.duplicate()
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s)
			if mat is BaseMaterial3D:
				var bm: BaseMaterial3D = mat
				var n := String(bm.resource_name).to_lower()
				var real := path.contains("nature_real") or path.contains("/trees/")   # Fotomodelle/Fotobäume: keine Comic-Farbverschiebung
				var tree_real := path.contains("/trees/")
				if (real and n.begins_with("leaf_")) or (not real and (n.contains("lea") or n.contains("grass") or n.contains("flower") or n.contains("fern") or n.contains("plant") or n.contains("clover") or n.contains("petal"))):
					var sm := ShaderMaterial.new(); sm.shader = leaf_shader
					var tx: Texture2D = bm.albedo_texture
					if tx and tx.resource_path.ends_with("Leaves_TwistedTree_C.png"):
						# Pack liefert TwistedTree-Blätter rot (Herbst) – weiße Maske + Grün-Tint
						tx = load("res://assets/nature/Leaves_TwistedTree.png")
						sm.set_shader_parameter("tint", Color(0.42, 0.62, 0.24))
					sm.set_shader_parameter("tex", tx)
					sm.set_shader_parameter("sway", 0.05 if n.contains("lea") else 0.12)
					sm.set_shader_parameter("transl", 0.55)
					sm.set_shader_parameter("lift", 1.0 if n.contains("lea") and not real else 0.0)
					if real and not tree_real: sm.set_shader_parameter("hwind", 1.0); sm.set_shader_parameter("sway", 0.035)
					if tree_real:   # Zweig-Karten: Wind über Vertexfarbe, Blattgrün etwas kühler als das Foto
						sm.set_shader_parameter("sway", 0.06)
						sm.set_shader_parameter("tint", Color(0.72, 0.86, 0.62) if path.contains("oak") else Color(0.78, 0.9, 0.86))
					sm.set_shader_parameter("autumn_ok", 0.0 if path.contains("Pine") else (0.5 if (n.contains("grass") or n.contains("clover")) else 1.0))
					mesh.surface_set_material(s, sm)
				else:
					var pm := ShaderMaterial.new(); pm.shader = paint_shader
					pm.set_shader_parameter("col", bm.albedo_color)
					if bm.albedo_texture: pm.set_shader_parameter("tex", bm.albedo_texture); pm.set_shader_parameter("has_tex", true)
					if bm.normal_enabled and bm.normal_texture: pm.set_shader_parameter("nmap", bm.normal_texture); pm.set_shader_parameter("has_n", true)
					var rocky := n.contains("rock") or n.contains("stone") or n.contains("pebble") or path.contains("Rock")
					pm.set_shader_parameter("moss", 0.85 if rocky and not path.contains("Pebble") and not real else 0.0)
					if real: pm.set_shader_parameter("photo", true); pm.set_shader_parameter("sat", 1.0); pm.set_shader_parameter("col", Color.WHITE if bm.albedo_texture else bm.albedo_color)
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
