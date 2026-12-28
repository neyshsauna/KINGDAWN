extends SceneTree
## Misst Tannen: unterste Nadeln (m, bei kleinster Größe 0,85) und größter Radius. godot --headless --path . -s tools/voxel/tannenmass.gd
func _initialize() -> void:
	var schlecht := 0
	for n in ["Pine_1", "Pine_2", "Pine_3", "Pine_4", "Pine_5", "SnowPine_1", "SnowPine_2", "SnowPine_3"]:
		var path := "res://assets/nature/%s.gltf" % n
		var ps: Array = Biome.teile(path) if n.begins_with("Snow") else Models.parts(path)
		var lo := 1e9; var rad := 0.0
		for p in [ps[ps.size() - 1]]:   # letztes Teil = Nadeln (erstes = Stamm)
			var m: Mesh = p[0]
			if m.get_surface_count() == 0: continue
			var a: Array = m.surface_get_arrays(0); var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if vs.size() == 0: continue
			var top := -1e9
			for v in vs: top = maxf(top, v.y)
			for v in vs: lo = minf(lo, v.y); rad = maxf(rad, Vector2(v.x, v.z).length())
		var lo_m := lo * 0.85
		if lo_m < 2.2: schlecht += 1
		print("TANNE %s unterste Nadeln %.2f m (klein) / %.2f m, Radius %.2f m %s" % [n, lo_m, lo, rad, "OK" if lo_m >= 2.2 else "FEHLER"])
	print("TANNE Ergebnis: ", "OK" if schlecht == 0 else "%d FEHLER" % schlecht)
	quit()
