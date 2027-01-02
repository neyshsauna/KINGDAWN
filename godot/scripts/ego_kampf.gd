extends RefCounted
class_name EgoKampf
## Kampf in der Ego-Sicht (02.01.): Schwerthiebe, Schild am linken Arm, Klingenspur. Alles im Kameraraum (x rechts, y oben, −z nach vorn).
## Ein Hieb = Ausholen → Durchziehen (Treffer) → Nachschwingen → zurück. Schlüssel: [Ort der Hand, Richtung der Klinge, Normale der Schlagebene]
const Vox := preload("res://scripts/vox.gd")
const RUHE := [Vector3(0.31, -0.37, -0.62), Vector3(-0.16, 0.92, -0.36), Vector3(0.1, 0.35, 1.0)]
const HIEBE := [
	[   # 0: von rechts oben nach links unten
		[Vector3(0.38, -0.13, -0.56), Vector3(0.52, 0.84, 0.12), Vector3(-0.60, 0.50, -0.60)],
		[Vector3(0.12, -0.20, -0.72), Vector3(-0.42, 0.50, -0.76), Vector3(0.45, 0.80, 0.30)],
		[Vector3(-0.20, -0.34, -0.60), Vector3(-0.92, -0.10, -0.38), Vector3(0.05, 0.99, 0.10)]],
	[   # 1: Rückhand von links nach rechts
		[Vector3(-0.14, -0.22, -0.56), Vector3(-0.72, 0.68, -0.08), Vector3(0.60, 0.66, 0.30)],
		[Vector3(0.14, -0.22, -0.72), Vector3(0.34, 0.50, -0.80), Vector3(-0.42, 0.80, 0.34)],
		[Vector3(0.42, -0.30, -0.58), Vector3(0.92, 0.16, -0.36), Vector3(0.0, 1.0, 0.1)]],
	[   # 2: Volltreffer von oben
		[Vector3(0.24, 0.02, -0.56), Vector3(0.10, 0.90, 0.42), Vector3(0.99, 0.0, -0.1)],
		[Vector3(0.12, -0.14, -0.76), Vector3(-0.16, 0.52, -0.84), Vector3(0.96, 0.2, 0.0)],
		[Vector3(0.05, -0.38, -0.66), Vector3(-0.22, -0.40, -0.90), Vector3(0.97, -0.1, -0.1)]]]
## Kamera beim Hieb: (Nicken, Drehen, Rollen) in rad
const KAMERA := [Vector3(-0.008, 0.022, 0.035), Vector3(-0.008, -0.022, -0.035), Vector3(-0.045, 0.0, 0.0)]

static func lage(k: Array) -> Transform3D:
	var y: Vector3 = (k[1] as Vector3).normalized(); var x: Vector3 = y.cross(k[2]).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), k[0])

static func _misch(a: Transform3D, b: Transform3D, t: float) -> Transform3D:
	return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), t)), a.origin.lerp(b.origin, t))

## p = Fortschritt 0…1, h = Treffer-Zeitpunkt (Anteil), von = Lage beim Beginn, weiter = nächster Hieb ist schon gemerkt
static func hieb(n: int, p: float, h: float, von: Transform3D, weiter: bool) -> Transform3D:
	var k: Array = HIEBE[n]; var aus := lage(k[0]); var tr := lage(k[1]); var nach := lage(k[2])
	var a := h * 0.56; var n1 := minf(h + 0.15, 0.9); var n2 := minf(h + 0.32, 0.95)
	if p < a: return _misch(von, aus, 1.0 - pow(1.0 - p / a, 2.6))
	if p < h: return _misch(aus, tr, pow((p - a) / (h - a), 1.9))
	if p < n1: return _misch(tr, nach, 1.0 - pow(1.0 - (p - h) / (n1 - h), 1.8))
	if weiter or p < n2:   # ausklingen: die Hand sinkt noch ein Stück
		var u := clampf((p - n1) / (1.0 - n1), 0.0, 1.0); var t := nach; t.origin += Vector3(0, -0.05, 0.03) * u; return t
	var v := (p - n2) / (1.0 - n2); var s := nach; s.origin += Vector3(0, -0.05, 0.03) * ((n2 - n1) / (1.0 - n1))
	return _misch(s, lage(RUHE), smoothstep(0.0, 1.0, v))

## Stärke der Kamerabewegung: beim Ausholen leicht dagegen, beim Schlag mit
static func schwung(p: float, h: float) -> float:
	if p < h * 0.56: return -0.35 * smoothstep(0.0, h * 0.56, p)
	if p < h: return lerpf(-0.35, 1.0, (p - h * 0.56) / (h * 0.44))
	return 1.0 - smoothstep(h, minf(h + 0.45, 1.0), p)

# ---------- Schild: Innenseite zeigt zum Spieler (+Z), Griff im Ursprung ----------
static var _netz := {}
static func schild(k: String) -> Node3D:
	var n := Node3D.new(); var c := 0.02
	if not _netz.has(k):
		var r := RandomNumberGenerator.new(); r.seed = 5; var v := {}
		var eisen := Color(0.50, 0.52, 0.56); var holz := Color(0.46, 0.29, 0.15); var leder := Color(0.30, 0.17, 0.09)
		var j := func(f: Color, a := 0.06) -> Color: var m := 1.0 + r.randf_range(-a, a); return Color(f.r * m, f.g * m, f.b * m)
		if k == "shield":   # Rundschild: Bretter, Eisenrand, Buckel
			for x in range(-13, 14): for y in range(-13, 14):
				var d := Vector2(x, y).length()
				if d > 13.3: continue
				var w: int = 1 if d < 8.0 else 0   # leicht gewölbt
				if d > 11.7:
					for z in 2: v[Vector3i(x, y, -z)] = j.call(eisen.darkened(0.1))
					continue
				var brett := posmod(x + 13, 5); var f := holz.darkened(0.34) if brett == 0 else holz.lightened(0.04 * float(posmod(int((x + 13) / 5.0), 3)))
				v[Vector3i(x, y, -w)] = j.call(f, 0.09)
				if d < 4.3: v[Vector3i(x, y, -3)] = j.call(eisen)
		else:   # Eisenschild: oben gerade, unten spitz
			for y in range(-17, 14):
				var b := 10 if y > -3 else int(round(10.0 * sqrt(maxf(0.0, 1.0 - pow((-3.0 - y) / 14.5, 2.0)))))
				for x in range(-b, b + 1):
					var rand := absi(x) >= b - 0 or y >= 13 or (y < -3 and absi(x) >= b - 1); var w := 1 if absi(x) < 5 else 0
					if rand:
						for z in 2: v[Vector3i(x, y, -z)] = j.call(eisen.lightened(0.18), 0.04)
					else: v[Vector3i(x, y, -w)] = j.call(eisen.darkened(0.25) if x == 0 else eisen, 0.05)
		for s in [-6, 5]:   # zwei Lederriemen innen
			for y in range(-5, 6): for x in [s, s + 1]: if not v.has(Vector3i(x, y, 1)): v[Vector3i(x, y, 1)] = j.call(leder)
		for x in range(-10, 11): if Vector2(x, 0).length() < 11.0: for y in [-7, 7]: v[Vector3i(x, y, 1)] = j.call(holz.darkened(0.42) if k == "shield" else eisen.darkened(0.3))   # Querleisten
		_netz[k] = Vox.mesh_from(v, c, Vox.mat(0.0, 0.0, 0.0, 0.0))
	var mi := MeshInstance3D.new(); mi.mesh = _netz[k]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.set_meta("vox", true); mi.position = Vector3(-c * 0.5, -c * 0.5, -0.05); n.add_child(mi)
	return n

## Lage des Schilds: b = 0 gesenkt … 1 Block, s = Schwung des Schlagarms, st = Stoß vom abgewehrten Treffer
static func schild_lage(b: float, s: float, st: float) -> Transform3D:
	var p := Vector3(-0.42, -0.45, -0.62).lerp(Vector3(-0.15, -0.25, -0.56), b) + Vector3(-0.05, -0.05, 0.05) * s * (1.0 - b) + Vector3(0.0, -0.02, 0.10) * st
	var w := Vector3(-0.10, 0.50, 0.16).lerp(Vector3(-0.10, 0.16, 0.06), b) + Vector3(0.16, 0.0, -0.05) * st
	return Transform3D(Basis.from_euler(w), p)

## Klinge für die Ego-Sicht: weniger spiegelnd, sonst wird sie flach gehalten schwarz (spiegelt nur den Boden)
static var _matt := {}
static func klinge(n: Node3D) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: Material = (mi as MeshInstance3D).get_active_material(0)
		if m is StandardMaterial3D and (m as StandardMaterial3D).metallic > 0.45:
			if not _matt.has(m): var k := m.duplicate() as StandardMaterial3D; k.metallic = 0.25; k.roughness = 0.38; k.albedo_color = k.albedo_color.lightened(0.18); _matt[m] = k
			(mi as MeshInstance3D).material_override = _matt[m]

# ---------- Klingenspur ----------
static func spur() -> MeshInstance3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.disable_fog = true
	var mi := MeshInstance3D.new(); mi.mesh = ImmediateMesh.new(); mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func spur_zeichnen(mi: MeshInstance3D, n: int, p: float, h: float, von: Transform3D, spitze: float, farbe: Color) -> void:
	var im := mi.mesh as ImmediateMesh; im.clear_surfaces()
	if p < h * 0.62 or p > h + 0.24: return
	var ende := minf(p, h + 0.15); var anf := maxf(h * 0.60, ende - 0.16); var aus := 1.0 - smoothstep(h + 0.10, h + 0.24, p)
	if ende - anf < 0.005 or aus <= 0.01: return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 15:
		var t := i / 14.0; var l := hieb(n, lerpf(anf, ende, t), h, von, true); var al := farbe.a * t * t * aus
		im.surface_set_color(Color(farbe.r, farbe.g, farbe.b, 0.0)); im.surface_add_vertex(l * Vector3(0, spitze * 0.45, 0))
		im.surface_set_color(Color(farbe.r, farbe.g, farbe.b, al)); im.surface_add_vertex(l * Vector3(0, spitze, 0))
	im.surface_end()
