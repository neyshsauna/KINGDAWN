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
		[Vector3(0.05, -0.38, -0.66), Vector3(-0.22, -0.40, -0.90), Vector3(0.97, -0.1, -0.1)]],
	# --- Kopfwaffen (Axt, Hammer, Keule …): +X = Schneide bzw. Hammerbahn läuft voraus, beide Seitenhiebe mit der Vorhand ---
	[   # 3: schräg von rechts oben
		[Vector3(0.38, -0.12, -0.54), Vector3(0.50, 0.84, 0.20), Vector3(0.60, -0.50, 0.60)],
		[Vector3(0.12, -0.20, -0.72), Vector3(-0.42, 0.50, -0.76), Vector3(-0.45, -0.80, -0.30)],
		[Vector3(-0.20, -0.36, -0.60), Vector3(-0.90, -0.14, -0.40), Vector3(-0.05, -0.99, -0.10)]],
	[   # 4: flach von rechts
		[Vector3(0.42, -0.26, -0.52), Vector3(0.90, 0.38, 0.05), Vector3(0.30, -0.90, 0.30)],
		[Vector3(0.14, -0.24, -0.74), Vector3(-0.30, 0.34, -0.89), Vector3(-0.15, -0.95, -0.30)],
		[Vector3(-0.22, -0.28, -0.58), Vector3(-0.96, 0.10, -0.25), Vector3(0.0, -1.0, -0.1)]],
	[   # 5: von oben
		[Vector3(0.24, 0.02, -0.54), Vector3(0.12, 0.90, 0.42), Vector3(0.99, 0.0, -0.1)],
		[Vector3(0.12, -0.14, -0.76), Vector3(-0.16, 0.52, -0.84), Vector3(0.96, 0.2, 0.0)],
		[Vector3(0.05, -0.38, -0.66), Vector3(-0.22, -0.40, -0.90), Vector3(0.97, -0.1, -0.1)]],
	# --- Speer: zurückziehen, gerade zustoßen, kurz stehen lassen ---
	[   # 6: unten
		[Vector3(0.40, -0.34, -0.26), Vector3(-0.20, 0.16, -0.97), Vector3(0.1, 1.0, 0.1)],
		[Vector3(0.17, -0.24, -0.86), Vector3(-0.14, 0.12, -0.98), Vector3(0.1, 1.0, 0.1)],
		[Vector3(0.15, -0.23, -0.92), Vector3(-0.13, 0.11, -0.98), Vector3(0.1, 1.0, 0.1)]],
	[   # 7: etwas höher
		[Vector3(0.38, -0.24, -0.26), Vector3(-0.22, 0.08, -0.97), Vector3(0.1, 1.0, 0.1)],
		[Vector3(0.18, -0.18, -0.86), Vector3(-0.15, 0.06, -0.98), Vector3(0.1, 1.0, 0.1)],
		[Vector3(0.16, -0.17, -0.92), Vector3(-0.14, 0.05, -0.98), Vector3(0.1, 1.0, 0.1)]],
	[   # 8: Volltreffer, mit dem ganzen Körper
		[Vector3(0.44, -0.30, -0.12), Vector3(-0.24, 0.14, -0.96), Vector3(0.1, 1.0, 0.1)],
		[Vector3(0.12, -0.20, -1.00), Vector3(-0.10, 0.09, -0.99), Vector3(0.1, 1.0, 0.1)],
		[Vector3(0.10, -0.19, -1.08), Vector3(-0.09, 0.08, -0.99), Vector3(0.1, 1.0, 0.1)]]]
## Ruhelage je Waffenart
const RUHEN := {"klinge": RUHE, "kopf": [Vector3(0.31, -0.37, -0.62), Vector3(-0.16, 0.92, -0.36), Vector3(0.74, -0.09, -0.55)],
	"speer": [Vector3(0.36, -0.36, -0.44), Vector3(-0.20, 0.26, -0.95), Vector3(0.1, 1.0, 0.1)],
	"zwei": [Vector3(0.15, -0.27, -0.60), Vector3(-0.10, 0.92, -0.38), Vector3(0.1, 0.35, 1.0)]}
const ART := {"sword": "klinge", "sword2": "klinge", "sword3": "klinge", "wsword": "klinge", "knife": "klinge", "gsword": "zwei", "spear": "speer",
	"axe": "kopf", "pick": "kopf", "club": "kopf", "mace": "kopf", "baxe": "kopf", "whammer": "kopf", "ham": "kopf"}
static func nr(art: String, n: int) -> int: return n + {"kopf": 3, "speer": 6}.get(art, 0)   # Hieb 0–2 → Zeile in HIEBE
## Kamera beim Hieb: (Nicken, Drehen, Rollen) in rad
const KAMERA := [Vector3(-0.008, 0.022, 0.035), Vector3(-0.008, -0.022, -0.035), Vector3(-0.045, 0.0, 0.0),
	Vector3(-0.014, 0.024, 0.038), Vector3(-0.004, 0.034, 0.02), Vector3(-0.055, 0.0, 0.0), Vector3(-0.012, 0.012, 0.0), Vector3(-0.012, 0.012, 0.0), Vector3(-0.03, 0.014, 0.0)]

static func lage(k: Array) -> Transform3D:
	var y: Vector3 = (k[1] as Vector3).normalized(); var x: Vector3 = y.cross(k[2]).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), k[0])

static func _misch(a: Transform3D, b: Transform3D, t: float) -> Transform3D:
	return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), t)), a.origin.lerp(b.origin, t))

## p = Fortschritt 0…1, h = Treffer-Zeitpunkt (Anteil), von = Lage beim Beginn, weiter = nächster Hieb ist schon gemerkt
static func hieb(n: int, p: float, h: float, von: Transform3D, weiter: bool, ruhe := RUHE) -> Transform3D:
	var k: Array = HIEBE[n]; var aus := lage(k[0]); var tr := lage(k[1]); var nach := lage(k[2])
	var a := h * 0.56; var n1 := minf(h + 0.15, 0.9); var n2 := minf(h + 0.32, 0.95)
	if p < a: return _misch(von, aus, 1.0 - pow(1.0 - p / a, 2.6))
	if p < h: return _misch(aus, tr, pow((p - a) / (h - a), 1.9))
	if p < n1: return _misch(tr, nach, 1.0 - pow(1.0 - (p - h) / (n1 - h), 1.8))
	if weiter or p < n2:   # ausklingen: die Hand sinkt noch ein Stück
		var u := clampf((p - n1) / (1.0 - n1), 0.0, 1.0); var t := nach; t.origin += Vector3(0, -0.05, 0.03) * u; return t
	var v := (p - n2) / (1.0 - n2); var s := nach; s.origin += Vector3(0, -0.05, 0.03) * ((n2 - n1) / (1.0 - n1))
	return _misch(s, lage(ruhe), smoothstep(0.0, 1.0, v))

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

# ---------- Bogen ----------
const B_H := 0.46        # halbe Höhe (Nocke bis Griff)
const B_SEHNE := 0.11    # Sehne liegt so weit hinter dem Griff
const B_NOCK := 0.27     # Pfeil liegt leicht gespannt auf
## Bogen aufrecht, Griff im Ursprung, Sehnenseite +Z (zum Spieler), ohne Sehne: die zeichnet sehne()
static func bogen() -> Node3D:
	var n := Node3D.new(); var c := 0.0125
	if not _netz.has("bogen"):
		var r := RandomNumberGenerator.new(); r.seed = 9; var v := {}
		var holz := Color(0.50, 0.31, 0.16); var horn := Color(0.86, 0.80, 0.68); var leder := Color(0.27, 0.16, 0.10)
		for y in range(-37, 38):
			var a := absf(y) / 37.0; var z := roundi((a * a * 1.25 - smoothstep(0.82, 1.0, a) * 0.42) * B_SEHNE / c)   # Arme nach hinten, Enden schwingen wieder vor
			var b := 2 if a < 0.55 else 1; var f := leder if absi(y) < 6 else horn if a > 0.95 or absi(y) == 9 or absi(y) == 24 else holz.darkened(0.12 * float(posmod(y, 7) == 0))
			for x in range(-b, b + (1 if b == 1 else 0)):
				for dz in range(-1, 2 if a < 0.3 else 1):
					var m := 1.0 + r.randf_range(-0.07, 0.07); v[Vector3i(x, y, z + dz)] = Color(f.r * m, f.g * m, f.b * m)
		_netz["bogen"] = Vox.mesh_from(v, c, Vox.mat(0.0, 0.0, 0.0, 0.0))
	var mi := _mi("bogen"); mi.position = Vector3(0, -c * 0.5, 0); n.add_child(mi); return n
static func _mi(k: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = _netz[k]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.set_meta("vox", true); return mi
## Pfeil entlang −Z, Nocke im Ursprung
static func pfeil() -> Node3D:
	if not _netz.has("pfeil"):
		var v := {}; var c := Color(0.66, 0.48, 0.28)
		for z in 56:
			if z >= 51:   # Eisenspitze
				var b := 1 if z < 54 else 0
				for x in range(-b, b + 1): v[Vector3i(x, 0, -z)] = Color(0.66, 0.69, 0.74)
				continue
			v[Vector3i(0, 0, -z)] = c.darkened(0.08 * (z % 3))
			if z > 2 and z < 11:   # Federn
				var h := 2 if z < 9 else 1
				for k in range(1, h + 1): v[Vector3i(k, 0, -z)] = Color(0.88, 0.86, 0.80); v[Vector3i(-k, 0, -z)] = Color(0.88, 0.86, 0.80); v[Vector3i(0, k, -z)] = Color(0.70, 0.20, 0.16)
		_netz["pfeil"] = Vox.mesh_from(v, 0.0125, Vox.mat(0.0, 0.0, 0.0, 0.0))
	var n := Node3D.new(); var mi := _mi("pfeil"); mi.position = Vector3(-0.00625, -0.00625, 0); n.add_child(mi); return n
static func faden() -> MeshInstance3D:   # halbe Sehne, Länge 1 entlang +Y
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.006, 1.0, 0.006); mi.mesh = b
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.90, 0.87, 0.78); m.roughness = 0.9; mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.set_meta("vox", true); return mi
const BOGEN := [Vector3(-0.07, -0.20, -0.70), Vector3(0.80, 0.60, 0.0), Vector3(0.06, -0.10, 1.0)]   # schräg gekantet: man schaut von oben auf Bogen, Sehne und Pfeil, die Mitte bleibt frei
## Ablauf nach dem Schuss (t = Sekunden seit dem Schuss, ab 0,9 s wieder bereit): [Spannung 0…1, Pfeil da, Ort der rechten Hand im Bogenraum]
static func bogen_ablauf(t: float) -> Array:
	var nock := Vector3(0, 0, B_NOCK)
	if t >= 0.86: return [1.0, true, nock]
	if t < 0.10: return [0.0, false, nock + Vector3(0.05, -0.02, 0.10) * smoothstep(0.0, 0.10, t)]          # losgelassen: Hand schnellt zurück
	var koecher := Vector3(0.34, -0.42, 0.42); var sehne := Vector3(0, 0, B_SEHNE)
	if t < 0.36: return [0.0, false, (nock + Vector3(0.05, -0.02, 0.10)).lerp(koecher, smoothstep(0.10, 0.36, t))]   # zum Köcher
	if t < 0.64: return [0.0, true, koecher.lerp(sehne, smoothstep(0.36, 0.64, t))]                             # neuen Pfeil auflegen
	var s := smoothstep(0.64, 0.86, t); return [s, true, sehne.lerp(nock, s)]

# ---------- Klingenspur ----------
static func spur() -> MeshInstance3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.disable_fog = true
	var mi := MeshInstance3D.new(); mi.mesh = ImmediateMesh.new(); mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func spur_zeichnen(mi: MeshInstance3D, n: int, p: float, h: float, von: Transform3D, spitze: float, farbe: Color, ruhe := RUHE) -> void:
	var im := mi.mesh as ImmediateMesh; im.clear_surfaces()
	if p < h * 0.62 or p > h + 0.24: return
	var ende := minf(p, h + 0.15); var anf := maxf(h * 0.60, ende - 0.16); var aus := 1.0 - smoothstep(h + 0.10, h + 0.24, p)
	if ende - anf < 0.005 or aus <= 0.01: return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 15:
		var t := i / 14.0; var l := hieb(n, lerpf(anf, ende, t), h, von, true, ruhe); var al := farbe.a * t * t * aus
		im.surface_set_color(Color(farbe.r, farbe.g, farbe.b, 0.0)); im.surface_add_vertex(l * Vector3(0, spitze * 0.45, 0))
		im.surface_set_color(Color(farbe.r, farbe.g, farbe.b, al)); im.surface_add_vertex(l * Vector3(0, spitze, 0))
	im.surface_end()
