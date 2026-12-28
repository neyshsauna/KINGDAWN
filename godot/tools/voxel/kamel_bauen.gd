extends SceneTree
## Baut das Würfel-Kamel (Dromedar) mit Sattel und Animationen → assets/animals/Camel.scn (eigene Arbeit, CC0)
## Aufruf: godot --headless --path . -s res://tools/voxel/kamel_bauen.gd · 1 Würfel = 1/16 m, Blick nach +Z

const S := 1.0 / 16.0
const FELL := Color(0.67, 0.46, 0.26); const DUNKEL := Color(0.43, 0.28, 0.16); const HELL := Color(0.76, 0.58, 0.37)
var r := RandomNumberGenerator.new()
var mat := StandardMaterial3D.new()
var wurzel := Node3D.new()

func j(c: Color, a := 0.05) -> Color: var k := 1.0 if r.randf() < 0.72 else 1.0 + a * (1 if r.randf() < 0.5 else -1); return Color(c.r * k, c.g * k, c.b * k)
func ei(v: Dictionary, m: Vector3, h: Vector3, c: Color) -> void:   # Ellipsoid
	for x in range(floori(m.x - h.x), ceili(m.x + h.x) + 1):
		for y in range(floori(m.y - h.y), ceili(m.y + h.y) + 1):
			for z in range(floori(m.z - h.z), ceili(m.z + h.z) + 1):
				if ((Vector3(x, y, z) - m) / h).length() <= 1.0: v[Vector3i(x, y, z)] = j(c)
func kasten(v: Dictionary, a: Vector3i, b: Vector3i, c: Color) -> void:
	for x in range(a.x, b.x + 1): for y in range(a.y, b.y + 1): for z in range(a.z, b.z + 1): v[Vector3i(x, y, z)] = j(c)

## Teil mit Drehpunkt (in Würfeln, Welt des Kamels); v in denselben Koordinaten
func teil(nm: String, eltern: Node3D, dreh: Vector3, v: Dictionary) -> Node3D:
	var n := Node3D.new(); n.name = nm; eltern.add_child(n); n.owner = wurzel
	var p := Vector3.ZERO; var e: Node = eltern
	while e != wurzel: p += (e as Node3D).position; e = e.get_parent()
	n.position = dreh * S - p
	var m := MeshInstance3D.new(); m.name = "Netz"; m.mesh = Vox.mesh_from(v, S, mat); m.position = -dreh * S - Vector3(S * 0.5, 0, 0)
	m.mesh.set_meta("vox", true); m.set_meta("vox", true); n.add_child(m); m.owner = wurzel
	return n

func _init() -> void:
	r.seed = 5; mat.vertex_color_use_as_albedo = true; mat.vertex_color_is_srgb = true; mat.roughness = 0.9
	wurzel.name = "Camel"
	# Rumpf mit Höcker
	var b := {}
	ei(b, Vector3(0, 22.5, 0), Vector3(4.7, 5.6, 14.3), FELL)
	ei(b, Vector3(0, 23, 9), Vector3(4.6, 5.4, 5.3), FELL)
	ei(b, Vector3(0, 23, -9), Vector3(4.6, 5.6, 5.3), FELL)
	ei(b, Vector3(0, 27, -1), Vector3(3.8, 7.6, 7.0), FELL)
	for q in b.keys():
		if q.y >= 32: b[q] = j(DUNKEL)
		elif q.y == 31 and r.randf() < 0.5: b[q] = j(DUNKEL.lerp(FELL, 0.4))
		elif q.y <= 18: b[q] = j(HELL)
	var k := teil("Koerper", wurzel, Vector3(0, 18, 0), b)
	# Hals: geschwungen, erst nach vorn unten, dann hoch
	var h := {}
	for i in 25:
		var t := i / 24.0
		var m := Vector3(0, 22.0, 11.0).bezier_interpolate(Vector3(0, 17.0, 20.0), Vector3(0, 27.0, 23.0), Vector3(0, 37.0, 20.5), t)
		var d := lerpf(3.4, 2.1, t); ei(h, m, Vector3(d * 0.82, d, d), FELL)
	for q in h.keys():
		if absi(q.x) <= 1 and not h.has(q + Vector3i(0, 0, 1)) and q.z > 15 and q.y < 33: h[q] = j(DUNKEL)   # Halsmähne vorn
	var hals := teil("Hals", k, Vector3(0, 22, 11), h)
	# Kopf
	var c := {}
	ei(c, Vector3(0, 38.5, 21), Vector3(2.6, 2.7, 3.4), FELL)
	kasten(c, Vector3i(-1, 36, 23), Vector3i(1, 39, 27), FELL); kasten(c, Vector3i(-1, 36, 26), Vector3i(1, 37, 28), HELL)
	c[Vector3i(-1, 38, 28)] = Color(0.25, 0.17, 0.12); c[Vector3i(1, 38, 28)] = Color(0.25, 0.17, 0.12)   # Nüstern
	c[Vector3i(0, 38, 28)] = j(HELL)
	for x in [-1, 0, 1]: c[Vector3i(x, 36, 28)] = Color(0.42, 0.28, 0.19)   # Maul
	kasten(c, Vector3i(-1, 41, 18), Vector3i(1, 41, 21), DUNKEL)   # Schopf
	for sx in [-1, 1]:
		c[Vector3i(sx * 2, 39, 23)] = Color(0.08, 0.06, 0.05); c[Vector3i(sx * 2, 40, 23)] = j(DUNKEL)   # Auge mit Wimpern
		c[Vector3i(sx * 3, 40, 18)] = j(FELL); c[Vector3i(sx * 3, 41, 18)] = j(FELL); c[Vector3i(sx * 3, 42, 18)] = j(DUNKEL)   # Ohren
	teil("Kopf", hals, Vector3(0, 37, 20), c)
	# Beine: Oberschenkel, Unterschenkel mit Knieschwiele und breitem Fuß
	for e in [["VL", 3, 9], ["VR", -3, 9], ["HL", 3, -10], ["HR", -3, -10]]:
		var x: int = e[1]; var z: int = e[2]; var o := {}; var u := {}
		ei(o, Vector3(x, 18, z), Vector3(1.6, 5.4, 3.7 if z < 0 else 2.7), FELL); kasten(o, Vector3i(x - 1, 9, z - 1), Vector3i(x + 1, 15, z + 1), FELL)
		kasten(u, Vector3i(x - 1, 8, z - 1), Vector3i(x + 1, 9, z + 1), DUNKEL.lerp(FELL, 0.35)); kasten(u, Vector3i(x - 1, 2, z - 1), Vector3i(x + 1, 7, z), HELL.lerp(FELL, 0.5))
		kasten(u, Vector3i(x - 1, 1, z - 1), Vector3i(x + 1, 1, z + 1), FELL); kasten(u, Vector3i(x - 1, 0, z - 1), Vector3i(x + 1, 0, z + 2), Color(0.38, 0.27, 0.18))
		var ob := teil("Bein" + String(e[0]), k, Vector3(x, 18, z), o); teil("Unter" + String(e[0]), ob, Vector3(x, 9, z), u)
	# Schwanz mit Quaste
	var sw := {}; kasten(sw, Vector3i(0, 15, -15), Vector3i(0, 25, -15), FELL); kasten(sw, Vector3i(-1, 13, -16), Vector3i(1, 16, -15), DUNKEL)
	teil("Schwanz", k, Vector3(0, 25, -15), sw)
	# Sattel: Decke mit Streifen und Quasten, darauf Sitz mit Knauf (nur beim Reiten und bei Karawanen sichtbar)
	var s := {}; var rot := Color(0.66, 0.17, 0.14); var gold := Color(0.90, 0.70, 0.28); var tuerkis := Color(0.10, 0.46, 0.47)
	for q in b.keys():
		if q.z < -8 or q.z > 6 or q.y < 20: continue
		for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			if b.has(q + d): continue
			var rand: bool = q.z in [-8, 6] or q.y == 20
			s[q + d] = j(gold if rand else (tuerkis if q.y in [23, 24] else (gold if q.y == 25 and q.z % 2 == 0 else rot)), 0.03)
			if q.y == 20 and q.z % 3 == 0 and d.y == 0 and d.z == 0: s[q + d + Vector3i(0, -1, 0)] = gold; s[q + d + Vector3i(0, -2, 0)] = rot   # Quasten
	kasten(s, Vector3i(-3, 35, -6), Vector3i(3, 35, 4), DUNKEL.darkened(0.25)); kasten(s, Vector3i(-2, 36, -5), Vector3i(2, 36, 3), rot)
	kasten(s, Vector3i(-2, 36, -7), Vector3i(2, 38, -6), DUNKEL.darkened(0.2)); kasten(s, Vector3i(0, 36, 4), Vector3i(0, 39, 4), DUNKEL.darkened(0.2)); s[Vector3i(0, 40, 4)] = gold
	teil("Sattel", k, Vector3(0, 30, 0), s).visible = false
	# Animationen: Kamele gehen im Pass (beide Beine einer Seite zusammen)
	var ap := AnimationPlayer.new(); ap.name = "AnimationPlayer"; wurzel.add_child(ap); ap.owner = wurzel
	var lib := AnimationLibrary.new()
	lib.add_animation("Idle", bewegung(3.6, 0.0, 0.0, 0.0, 0.05)); lib.add_animation("Walk", bewegung(1.25, 0.42, 0.55, 0.035, 0.07))
	lib.add_animation("WalkSlow", bewegung(1.8, 0.34, 0.45, 0.025, 0.06)); lib.add_animation("Run", bewegung(0.62, 0.72, 1.1, 0.10, 0.12)); lib.add_animation("Death", tod())
	ap.add_animation_library("", lib)
	var ps := PackedScene.new(); assert(ps.pack(wurzel) == OK)
	print("KAMEL gespeichert: ", ResourceSaver.save(ps, "res://assets/animals/Camel.scn", ResourceSaver.FLAG_COMPRESS), " Teile ", wurzel.find_children("Netz", "MeshInstance3D", true, false).size(), " Dreiecke ", wurzel.find_children("Netz", "MeshInstance3D", true, false).reduce(func(a, m): return a + m.mesh.get_faces().size() / 3, 0))
	wurzel.free(); quit()

func spur(a: Animation, pfad: String, f: Callable, n := 12) -> void:
	var t := a.add_track(Animation.TYPE_VALUE); a.track_set_path(t, NodePath(pfad)); a.track_set_interpolation_type(t, Animation.INTERPOLATION_LINEAR)
	for i in n + 1: a.track_insert_key(t, a.length * i / n, f.call(float(i) / n * TAU))

func bewegung(dauer: float, schwung: float, knie: float, wippen: float, kopf: float) -> Animation:
	var a := Animation.new(); a.length = dauer; a.loop_mode = Animation.LOOP_LINEAR
	for e in [["VL", 0.0], ["HL", 0.5], ["VR", PI], ["HR", PI + 0.5]]:
		var ph: float = e[1]; var o := "Koerper/Bein" + String(e[0])
		spur(a, o + ":rotation:x", func(w): return -sin(w + ph) * schwung)
		spur(a, o + "/Unter" + String(e[0]) + ":rotation:x", func(w): return maxf(0.0, cos(w + ph)) * knie)   # beim Vorschwingen anwinkeln
	spur(a, "Koerper:position:y", func(w): return 18 * S + absf(sin(w)) * wippen + (sin(w) * 0.006 if schwung == 0.0 else 0.0))
	spur(a, "Koerper:rotation:z", func(w): return sin(w) * (0.035 if schwung > 0.0 else 0.0))
	spur(a, "Koerper:rotation:y", func(_w): return 0.0); spur(a, "Koerper:position:x", func(_w): return 0.0)
	spur(a, "Koerper/Hals:rotation:x", func(w): return sin(w * 2.0 if schwung > 0.0 else w) * kopf)
	spur(a, "Koerper/Hals/Kopf:rotation:x", func(w): return -sin(w * 2.0 if schwung > 0.0 else w) * kopf * 0.8)
	spur(a, "Koerper/Schwanz:rotation:z", func(w): return sin(w) * 0.25)
	return a

func tod() -> Animation:   # fällt auf die Seite, Beine gestreckt
	var a := Animation.new(); a.length = 1.1
	var e := func(w: float) -> float: var t := w / TAU; return t * t * (3.0 - 2.0 * t)
	spur(a, "Koerper:rotation:z", func(w): return e.call(w) * 1.5); spur(a, "Koerper:position:y", func(w): return lerpf(18 * S, 5.5 * S, e.call(w)))
	spur(a, "Koerper/Hals:rotation:x", func(w): return e.call(w) * 0.5)
	for b in ["VL", "VR", "HL", "HR"]: spur(a, "Koerper/Bein%s:rotation:x" % b, func(w): return e.call(w) * (0.25 if b[0] == "V" else -0.25)); spur(a, "Koerper/Bein%s/Unter%s:rotation:x" % [b, b], func(_w): return 0.0)
	return a
