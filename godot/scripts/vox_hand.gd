extends RefCounted
class_name VoxHand
## Ego-Hand und Arm aus feinen Würfeln (12,5 mm): Faust mit vier Fingern, Knöcheln, Daumen und Nägeln um den Griff (Griff läuft entlang +Y durch den Ursprung).
## Rechte Hand, Blick des Spielers nach −Z: Handrücken rechts, Fingerkuppen und Daumen links.
const Vox := preload("res://scripts/vox.gd")
const C := 0.0125
static var _netz := {}

static func _j(c: Color, r: RandomNumberGenerator, a := 0.025) -> Color:
	var k := 1.0 + r.randf_range(-a, a); return Color(c.r * k, c.g * k, c.b * k)

static func faust(haut: Color) -> MeshInstance3D:
	var key := "f" + haut.to_html()
	if not _netz.has(key):
		var r := RandomNumberGenerator.new(); r.seed = 3; var v := {}
		var rot := haut.lerp(Color(0.80, 0.36, 0.30), 0.22); var tief := haut.darkened(0.24); var nagel := haut.lerp(Color(0.98, 0.86, 0.80), 0.55)
		# Handteller und Handrücken (rechts und hinten), Ecken abgerundet
		for y in range(-4, 5):
			for x in range(1, 5):
				for z in range(-3, 5):
					if x == 4 and (z in [-3, 4] or y in [-4, 4]): continue
					if z == 4 and y in [-4, 4]: continue
					v[Vector3i(x, y, z)] = _j(haut, r)
			for x in range(-2, 1):
				for z in range(2, 5):
					if z == 4 and (y in [-4, 4] or x == -2): continue
					v[Vector3i(x, y, z)] = _j(haut.darkened(0.03), r)
		# Vier Finger: vom Handrücken vorn um den Griff herum, Kuppen links hinten
		for f in 4:
			var y0 := 3 - f * 2; var vorn := -5 if f in [1, 2] else -4; var ende := [1, 2, 1, 0][f] as int
			for y in [y0, y0 - 1]:
				var c: Color = tief if y == y0 - 1 else haut   # Furche zwischen den Fingern
				for x in range(-4, 5):
					for z in range(vorn, vorn + 2): if not (x in [-4, 4] and z == vorn): v[Vector3i(x, y, z)] = _j(rot if x >= 2 and y == y0 else c, r)   # Knöchel rötlicher
				for z in range(vorn + 1, ende + 1):
					for x in [-5, -4, -3]: if not (x == -5 and z in [vorn + 1, ende]): v[Vector3i(x, y, z)] = _j(c, r)
			v[Vector3i(-5, y0, ende - 1)] = nagel
		# Daumen: vom Ballen hinten über die Zeigefingerkuppe nach vorn links
		for z in range(-3, 5):
			for x in range(-5, -1):
				for y in [4, 5]:
					if (x == -5 and (y == 5 or z > 1)) or (z == -3 and (x == -5 or y == 5)) or (x == -2 and z < 0): continue
					v[Vector3i(x, y, z)] = _j(haut.lightened(0.03) if z != 1 else tief.lerp(haut, 0.5), r)
		v[Vector3i(-3, 5, -2)] = nagel; v[Vector3i(-4, 5, -2)] = nagel
		for y in range(-3, 4):   # Daumenballen
			for z in range(2, 5): if not (z == 4 and y in [-3, 3]): v[Vector3i(-3, y, z)] = _j(haut.darkened(0.02), r)
		_netz[key] = Vox.mesh_from(v, C, Vox.mat(0.0, 0.0, 0.0, 0.0))
	return _mi(_netz[key], Vector3(-C * 0.5, -C * 0.5, -C * 0.5))

static func _mi(m: Mesh, p := Vector3.ZERO) -> MeshInstance3D:
	var o := MeshInstance3D.new(); o.mesh = m; o.position = p; o.set_meta("vox", true); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return o

## Arm bzw. Ärmel, Länge 1 entlang +Y (wird je Bild gestreckt). b = Dicke in Würfeln; Ärmel mit Falten, Naht und Bündchen am Ende
static func arm(c: Color, b: int, aermel: bool, metall := false) -> MeshInstance3D:
	var key := "a%s%d%s%s" % [c.to_html(), b, aermel, metall]
	if not _netz.has(key):
		var r := RandomNumberGenerator.new(); r.seed = 11; var v := {}; var n := 28
		for y in n:
			var bund := aermel and y >= n - 3; var e := 1 if bund else 0
			var c1 := c.darkened(0.22) if aermel and (y == n - 4 or (y % 7 == 3 and not metall)) else c
			if metall and y % 4 == 0: c1 = c.darkened(0.35)   # Schienen
			if bund: c1 = c.lightened(0.12) if y != n - 3 else c.darkened(0.12)
			for x in range(-e, b + e):
				for z in range(-e, b + e):
					if (x in [-e, b + e - 1]) and (z in [-e, b + e - 1]): continue   # Kanten gebrochen
					if x > -e and x < b + e - 1 and z > -e and z < b + e - 1 and y > 0 and y < n - 1: continue
					v[Vector3i(x, y, z)] = _j(c1, r, 0.05 if aermel else 0.025)
		var roh: ArrayMesh = Vox.mesh_from(v, C, Vox.mat(0.0, 0.0, 0.0, 0.0)); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(roh, 0, Transform3D(Basis.from_scale(Vector3(1, 1.0 / (n * C), 1)), Vector3(-b * C * 0.5, -0.5, -b * C * 0.5)))
		var m := st.commit(); m.surface_set_material(0, Vox.mat(0.0, 0.0, 0.0, 0.0)); _netz[key] = m
	return _mi(_netz[key])

## Jagdmesser (10-mm-Würfel): Holzgriff mit Nieten, Messingparier, breite Klinge mit Hohlspitze und Sägerücken; flache Seite in ±Z
static func messer() -> Node3D:
	if not _netz.has("m"):
		var v := {}; var holz := Color(0.42, 0.25, 0.13); var stahl := Color(0.74, 0.77, 0.81); var messing := Color(0.80, 0.62, 0.26); var r := RandomNumberGenerator.new(); r.seed = 7
		for y in range(-13, 0):
			for x in range(-2, 2 if y % 4 != 0 or y < -10 else 1):   # Fingermulden vorn
				for z in range(-1, 2): v[Vector3i(x, y, z)] = _j(holz.darkened(0.18) if y % 3 == 0 else holz, r, 0.06)
		for y in [-10, -6, -2]: for z in [-1, 1]: v[Vector3i(-1, y, z)] = messing
		for x in range(-3, 3): for z in range(-1, 2): v[Vector3i(x, -14, z)] = messing.darkened(0.15)
		for x in range(-4, 5): for z in range(-1, 2): v[Vector3i(x, 0, z)] = messing; if absi(x) < 4: v[Vector3i(x, 1, z)] = messing.darkened(0.12)
		for y in range(2, 27):
			var l := -3; var rr := 2   # l = Rücken, rr = Schneide
			if y > 18: l = -3 + (y - 18) * 5 / 9   # Hohlspitze: Rücken fällt zur Spitze ab
			if y > 22: rr = 2 - (y - 22) / 3
			if y in [5, 7, 9, 11, 13]: l += 1       # Sägezähne
			for x in range(l, rr + 1):
				var c := stahl.lightened(0.28) if x >= rr - 0 else (stahl.darkened(0.22) if x == -1 and y < 18 else (stahl.darkened(0.1) if x == l else stahl))   # helle Schneide, Hohlkehle
				v[Vector3i(x, y, 0)] = _j(c, r, 0.015)
		_netz["m"] = Vox.mesh_from(v, 0.01, Vox.mat(0.0, 0.0, 0.0, 0.0))
	var n := Node3D.new(); n.add_child(_mi(_netz["m"], Vector3(0.0, 0.0, -0.005))); return n
