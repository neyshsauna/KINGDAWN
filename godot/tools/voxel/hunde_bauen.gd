extends SceneTree
## Baut die Würfel-Hundeartigen (Fuchs, Polarfuchs, Kitfuchs, Wolf, Polarwolf) mit Animationen → assets/animals/<Name>.scn (eigene Arbeit, CC0)
## Dazu der streunende Hund (Dog). Aufruf: godot --headless --path . -s res://tools/voxel/hunde_bauen.gd · 1 Würfel = 1/16 m, Blick nach +Z, Boden bei y = 0
## Teile wie beim Kamel: Koerper → Kopf → Kiefer, Bein?? → Unter??, Schwanz. Animationen: Idle, Walk (Trab), Run (Galopp), Attack (Biss), Death.

var S := 1.0 / 16.0   # je Tier: Füchse feiner (1/24 m), Wölfe 1/16 m
var r := RandomNumberGenerator.new()
var mat := StandardMaterial3D.new()
var wurzel: Node3D

## Maße in Würfeln: L/H/W halbe Rumpflänge/-höhe/-breite, bein Beinlänge, bd Beindicke, kh Kopfgröße, sn Schnauzenlänge, oh/ob Ohrhöhe/-breite,
## sl/sr Schwanzlänge/-dicke, sh Schwanz hängt (0 waagrecht … 1 steil), Farben: fell, bauch, dunkel (Pfoten/Ohrspitzen), ruecken (Sattel), spitze (Schwanzspitze), auge
## Gangzeiten passen zu creatures.gd (walk/run m/s), damit die Pfoten nicht rutschen: Tw Trab-, Tr Galopp-Dauer in s
const TIERE := {
	"Fox": {"n": 24, "L": 7.2, "H": 3.0, "W": 2.7, "bein": 6, "bd": 1, "kh": 3.0, "sn": 5, "oh": 5, "ob": 3, "sl": 12, "sr": 2.5, "sh": 0.35,
		"fell": Color(0.74, 0.37, 0.15), "bauch": Color(0.93, 0.9, 0.84), "dunkel": Color(0.16, 0.11, 0.09), "ruecken": Color(0.66, 0.32, 0.13), "spitze": Color(0.95, 0.93, 0.88), "auge": Color(0.85, 0.55, 0.12), "Tw": 0.42, "Tr": 0.28},
	"ArcticFox": {"n": 24, "L": 6.5, "H": 3.2, "W": 3.1, "bein": 4, "bd": 2, "kh": 3.0, "sn": 3, "oh": 3, "ob": 3, "sl": 10, "sr": 2.9, "sh": 0.3,
		"fell": Color(0.9, 0.91, 0.92), "bauch": Color(0.95, 0.95, 0.95), "dunkel": Color(0.8, 0.8, 0.82), "ruecken": Color(0.86, 0.87, 0.89), "spitze": Color(0.96, 0.96, 0.97), "auge": Color(0.12, 0.1, 0.09), "Tw": 0.4, "Tr": 0.27},
	"KitFox": {"n": 24, "L": 6.0, "H": 2.5, "W": 2.3, "bein": 6, "bd": 1, "kh": 2.7, "sn": 4, "oh": 7, "ob": 4, "sl": 11, "sr": 2.0, "sh": 0.4,
		"fell": Color(0.77, 0.65, 0.47), "bauch": Color(0.92, 0.87, 0.76), "dunkel": Color(0.45, 0.36, 0.27), "ruecken": Color(0.62, 0.55, 0.45), "spitze": Color(0.13, 0.1, 0.08), "auge": Color(0.15, 0.1, 0.07), "Tw": 0.38, "Tr": 0.26},
	"Wolf": {"n": 24, "L": 12.7, "H": 4.8, "W": 4.0, "bein": 10, "bd": 2, "kh": 4.4, "sn": 6, "oh": 5, "ob": 3, "sl": 14, "sr": 2.5, "sh": 0.7,
		"fell": Color(0.5, 0.48, 0.45), "bauch": Color(0.78, 0.75, 0.69), "dunkel": Color(0.27, 0.25, 0.24), "ruecken": Color(0.3, 0.29, 0.28), "spitze": Color(0.17, 0.16, 0.15), "auge": Color(0.86, 0.68, 0.2), "Tw": 0.5, "Tr": 0.36},
	"ArcticWolf": {"n": 24, "L": 12.7, "H": 5.1, "W": 4.3, "bein": 10, "bd": 2, "kh": 4.6, "sn": 6, "oh": 4, "ob": 3, "sl": 14, "sr": 2.9, "sh": 0.7,
		"fell": Color(0.88, 0.86, 0.8), "bauch": Color(0.94, 0.93, 0.9), "dunkel": Color(0.7, 0.68, 0.63), "ruecken": Color(0.8, 0.78, 0.73), "spitze": Color(0.76, 0.74, 0.69), "auge": Color(0.85, 0.7, 0.3), "Tw": 0.5, "Tr": 0.36},
	"Dog": {"n": 24, "L": 9.5, "H": 4.0, "W": 3.4, "bein": 8, "bd": 2, "kh": 4.0, "sn": 4, "oh": 5, "ob": 2, "sl": 9, "sr": 1.5, "sh": -0.55, "haengohr": true,
		"fell": Color(0.62, 0.45, 0.26), "bauch": Color(0.88, 0.84, 0.76), "dunkel": Color(0.3, 0.2, 0.13), "ruecken": Color(0.4, 0.27, 0.16), "spitze": Color(0.86, 0.82, 0.74), "auge": Color(0.35, 0.2, 0.1), "Tw": 0.46, "Tr": 0.34},
	"CaveWolf": {"n": 24, "L": 12.7, "H": 5.0, "W": 4.2, "bein": 10, "bd": 2, "kh": 4.6, "sn": 6, "oh": 4, "ob": 3, "sl": 13, "sr": 2.3, "sh": 0.8,
		"fell": Color(0.27, 0.24, 0.22), "bauch": Color(0.42, 0.38, 0.34), "dunkel": Color(0.14, 0.12, 0.11), "ruecken": Color(0.17, 0.15, 0.14), "spitze": Color(0.1, 0.09, 0.08), "auge": Color(0.9, 0.3, 0.12), "Tw": 0.5, "Tr": 0.36},
}

func j(c: Color, a := 0.05) -> Color: var k := 1.0 if r.randf() < 0.7 else 1.0 + a * (1 if r.randf() < 0.5 else -1); return Color(c.r * k, c.g * k, c.b * k)
func ei(v: Dictionary, m: Vector3, h: Vector3, c: Color) -> void:   # Ellipsoid
	for x in range(floori(m.x - h.x), ceili(m.x + h.x) + 1):
		for y in range(floori(m.y - h.y), ceili(m.y + h.y) + 1):
			for z in range(floori(m.z - h.z), ceili(m.z + h.z) + 1):
				if ((Vector3(x, y, z) - m) / h).length() <= 1.0: v[Vector3i(x, y, z)] = j(c)
func kasten(v: Dictionary, a: Vector3i, b: Vector3i, c: Color) -> void:
	for x in range(a.x, b.x + 1): for y in range(a.y, b.y + 1): for z in range(a.z, b.z + 1): v[Vector3i(x, y, z)] = j(c)

func teil(nm: String, eltern: Node3D, dreh: Vector3, v: Dictionary) -> Node3D:
	var n := Node3D.new(); n.name = nm; eltern.add_child(n); n.owner = wurzel
	var p := Vector3.ZERO; var e: Node = eltern
	while e != wurzel: p += (e as Node3D).position; e = e.get_parent()
	n.position = dreh * S - p
	var m := MeshInstance3D.new(); m.name = "Netz"; m.mesh = Vox.mesh_from(v, S, mat); m.position = -dreh * S - Vector3(S * 0.5, 0, 0)
	m.mesh.set_meta("vox", true); m.set_meta("vox", true); n.add_child(m); m.owner = wurzel
	return n

func _init() -> void:
	mat.vertex_color_use_as_albedo = true; mat.vertex_color_is_srgb = true; mat.roughness = 0.95
	var nur := OS.get_cmdline_user_args()
	for nm in TIERE:
		if nur.size() > 0 and not nm in nur: continue
		bau(nm, TIERE[nm])
	quit()

func bau(nm: String, p: Dictionary) -> void:
	r.seed = nm.hash(); wurzel = Node3D.new(); wurzel.name = nm; S = 1.0 / float(p.get("n", 16))
	var L: float = p["L"]; var H: float = p["H"]; var W: float = p["W"]; var lg: int = p["bein"]; var kh: float = p["kh"]
	var F: Color = p["fell"]; var B: Color = p["bauch"]; var D: Color = p["dunkel"]; var R: Color = p["ruecken"]
	var cy := lg + H * 0.6
	# Rumpf: Brust vorn höher und breiter, Lende hinten schmaler; oben Sattel, unten und an der Kehle hell
	var b := {}
	ei(b, Vector3(0, cy, -L * 0.15), Vector3(W * 0.9, H * 0.9, L * 0.75), F)
	ei(b, Vector3(0, cy + H * 0.15, L * 0.45), Vector3(W, H * 1.05, L * 0.5), F)
	for q in b.keys():
		if q.y >= cy + H * 0.55: b[q] = j(R.lerp(F, 0.25 if r.randf() < 0.3 else 0.0))
		elif q.y <= cy - H * 0.45 or (q.z > L * 0.55 and q.y < cy + H * 0.2): b[q] = j(B)
	var k := teil("Koerper", wurzel, Vector3(0, cy, 0), b)
	# Kopf mit Hals: Schädel, spitz zulaufende Schnauze, helle Wangen und Kehle, Nase, Augen, Ohren
	var hc := Vector3(0, cy + H + kh * 0.25, L + kh * 0.55)
	var c := {}
	ei(c, Vector3(0, cy + H * 0.55, L * 0.85), Vector3(W * 0.75, H * 0.8, kh * 0.9), F)   # Hals
	ei(c, hc, Vector3(kh * 0.95, kh * 0.85, kh * 0.95), F)
	for q in c.keys():
		if q.y < hc.y - kh * 0.35 and q.z > hc.z - kh * 0.3: c[q] = j(B)   # Kinn, Kehle hell
	# Schnauze aus Reihen: oben Fell, untere Oberreihe hell (Lefzen), ganz unten der Unterkiefer (eigenes Teil, bündig); vorn oben die Nase
	var sn: int = p["sn"]; var sy0 := int(round(hc.y - kh * 0.55)); var su := maxi(2, int(round(kh * 0.55)))
	var z0 := int(round(hc.z + kh * 0.45)); var zf := z0 + sn; var kf := {}
	for z in range(z0, zf + 1):
		var t := float(z - z0) / float(maxi(sn, 1)); var wx := int(round(lerpf(kh * 0.42, kh * 0.12, t)))
		var oben := sy0 + su - (1 if t > 0.55 and su > 1 else 0)   # Nasenrücken fällt vorn leicht ab
		for x in range(-wx, wx + 1):
			for y in range(sy0 + 1, oben + 1): c[Vector3i(x, y, z)] = j(B if y == sy0 + 1 else F)   # Oberlippe hell, Nasenrücken Fell
			if z < zf: kf[Vector3i(x, sy0, z)] = j(B)
		if z == zf:
			for x in range(-mini(wx, 1 if kh > 4.0 else 0), mini(wx, 1 if kh > 4.0 else 0) + 1): c[Vector3i(x, oben, z)] = Color(0.07, 0.06, 0.06)   # Nase
	var ey := int(round(hc.y + kh * 0.3)); var ez := int(round(hc.z + kh * 0.45))
	for sx in [-1, 1]:
		var ex := 0   # Auge auf die Oberfläche des Schädels setzen (äußerster Würfel in dieser Reihe), nicht auf die Schnauze
		for x in range(0, 8): if c.has(Vector3i(sx * x, ey, ez)): ex = x
		c[Vector3i(sx * ex, ey, ez)] = p["auge"] if kh > 2.5 else Color(0.06, 0.05, 0.05)
		if kh > 2.5: c[Vector3i(sx * ex, ey, ez + 1)] = Color(0.05, 0.04, 0.04) if c.has(Vector3i(sx * ex, ey, ez + 1)) else c.get(Vector3i(sx * ex, ey, ez + 1), F)   # Pupille vorn (nur beim großen Wolfskopf)
		if c.has(Vector3i(sx * ex, ey + 1, ez)): c[Vector3i(sx * ex, ey + 1, ez)] = j(F.darkened(0.15))   # Braue
		var oh: int = p["oh"]; var ob: int = p["ob"]
		if p.get("haengohr", false):   # Hund: Schlappohren hängen seitlich am Kopf herab
			var ox := 0
			for x in range(0, 10): if c.has(Vector3i(sx * x, int(round(hc.y + kh * 0.5)), int(round(hc.z - kh * 0.2)))): ox = x
			for y in oh:
				for dz in range(0, int(p["ob"]) + 1):
					c[Vector3i(sx * (ox + 1), int(round(hc.y + kh * 0.6)) - y, int(round(hc.z - kh * 0.35)) + dz)] = j(D)
			continue
		for y in oh:   # Ohr: dreieckige Platte, unten breit, Spitze dunkel; vorn innen hell
			var bw := ceili(float(ob) * (1.0 - float(y) / float(oh)))
			for dx in bw:
				var q := Vector3i(sx * (int(round(kh * 0.42)) + dx), int(round(hc.y + kh * 0.72)) + y, int(round(hc.z - kh * 0.1)))
				c[q] = j(D if y == oh - 1 else F)
				if dx == 0 and y < oh - 1 and y > 0: c[q + Vector3i(0, 0, 1)] = j(B.lerp(F, 0.3))
	var kopf := teil("Kopf", k, Vector3(0, cy + H * 0.6, L * 0.8), c)
	teil("Kiefer", kopf, Vector3(0, sy0 + 1.0, z0), kf)
	# Beine: vorn gerade, hinten mit kräftigem Oberschenkel; Pfoten dunkel (Socken) und einen Würfel länger nach vorn
	var bd: int = p["bd"]
	for e in [["VL", 1, L * 0.62], ["VR", -1, L * 0.62], ["HL", 1, -L * 0.62], ["HR", -1, -L * 0.62]]:
		var sx: int = e[1]; var z := int(round(e[2])); var x := sx * maxi(1, int(round(W - 1.0)))
		var x0 := x if sx > 0 else x - bd + 1; var x1 := x0 + bd - 1
		var o := {}; var u := {}; var hinten: bool = String(e[0])[0] == "H"
		ei(o, Vector3((x0 + x1) * 0.5, cy - H * 0.25, z + (-0.5 if hinten else 0.0)), Vector3(bd * 0.5 + 0.35, H * 0.7, (1.7 if hinten else 1.2) + bd * 0.25), F)
		kasten(o, Vector3i(x0, lg / 2, z), Vector3i(x1, int(cy - H * 0.3), z + bd - 1), F)
		kasten(u, Vector3i(x0, 1, z), Vector3i(x1, lg / 2 - 1, z + bd - 1), F.lerp(D, 0.55) if nm.ends_with("Fox") else F.lerp(B, 0.35))
		kasten(u, Vector3i(x0, 0, z), Vector3i(x1, 0, z + bd), D if nm == "Fox" else F.lerp(D, 0.45))
		var ob2 := teil("Bein" + String(e[0]), k, Vector3((x0 + x1) * 0.5 + 0.5, cy - H * 0.2, z + bd * 0.5), o)
		teil("Unter" + String(e[0]), ob2, Vector3((x0 + x1) * 0.5 + 0.5, lg / 2, z + bd * 0.5), u)
	# Schwanz: buschig, hängt leicht, Spitze farbig
	var sw := {}; var sl: int = p["sl"]; var sr: float = p["sr"]; var sh: float = p["sh"]
	var s0 := Vector3(0, cy + H * 0.45, -L * 0.85)
	for i in sl + 1:
		var t := float(i) / float(sl)
		var m := s0 + Vector3(0, -t * sl * sh - t * t * 1.5, -t * sl * (1.0 - sh * 0.5))
		var rr := sr * (0.55 + sin(t * PI * 0.85 + 0.25) * 0.55)
		ei(sw, m, Vector3(rr, rr, 1.0), p["spitze"] if t > 0.78 else (R if t < 0.25 else F))
	teil("Schwanz", k, s0, sw)
	# Animationen
	var ap := AnimationPlayer.new(); ap.name = "AnimationPlayer"; wurzel.add_child(ap); ap.owner = wurzel
	var lib := AnimationLibrary.new(); var by := cy * S
	lib.add_animation("Idle", ruhe(by)); lib.add_animation("Walk", trab(float(p["Tw"]), by)); lib.add_animation("Run", galopp(float(p["Tr"]), by))
	lib.add_animation("Attack", biss(by)); lib.add_animation("Death", tod(by, cy))
	ap.add_animation_library("", lib)
	var ps := PackedScene.new(); assert(ps.pack(wurzel) == OK)
	var netze := wurzel.find_children("Netz", "MeshInstance3D", true, false)
	print("TIER %s gespeichert: %s · Teile %d · Dreiecke %d · Höhe %.2f m" % [nm, ResourceSaver.save(ps, "res://assets/animals/%s.scn" % nm, ResourceSaver.FLAG_COMPRESS), netze.size(), netze.reduce(func(a, m): return a + m.mesh.get_faces().size() / 3, 0), (hc.y + kh * 0.7 + int(p["oh"])) * S])
	wurzel.free()

func spur(a: Animation, pfad: String, f: Callable, n := 16) -> void:
	var t := a.add_track(Animation.TYPE_VALUE); a.track_set_path(t, NodePath(pfad)); a.track_set_interpolation_type(t, Animation.INTERPOLATION_LINEAR)
	for i in n + 1: a.track_insert_key(t, a.length * i / n, f.call(float(i) / n * TAU))

func _grund(a: Animation, by: float) -> void:   # Spuren, die jede Animation setzt (sonst bleibt ein Rest der vorigen stehen)
	for nm in ["Koerper:rotation:x", "Koerper:rotation:z", "Koerper:position:z", "Koerper/Kopf:rotation:y", "Koerper/Kopf/Kiefer:rotation:x"]:
		if a.find_track(NodePath(nm), Animation.TYPE_VALUE) < 0: spur(a, nm, func(_w): return 0.0, 1)

func ruhe(by: float) -> Animation:   # atmen, Kopf schaut sich um, Schwanz pendelt sacht
	var a := Animation.new(); a.length = 4.0; a.loop_mode = Animation.LOOP_LINEAR
	spur(a, "Koerper:position:y", func(w): return by + sin(w * 2.0) * 0.004)
	spur(a, "Koerper/Kopf:rotation:y", func(w): return sin(w) * 0.35 * clampf(absf(sin(w)) * 1.6, 0.0, 1.0))
	spur(a, "Koerper/Kopf:rotation:x", func(w): return sin(w * 2.0) * 0.04)
	spur(a, "Koerper/Schwanz:rotation:y", func(w): return sin(w * 2.0) * 0.18); spur(a, "Koerper/Schwanz:rotation:x", func(_w): return 0.0)
	for e in ["VL", "VR", "HL", "HR"]: spur(a, "Koerper/Bein%s:rotation:x" % e, func(_w): return 0.0, 1); spur(a, "Koerper/Bein%s/Unter%s:rotation:x" % [e, e], func(_w): return 0.0, 1)
	_grund(a, by); return a

func trab(dauer: float, by: float) -> Animation:   # diagonale Paare gleichzeitig (vorn links + hinten rechts)
	var a := Animation.new(); a.length = dauer; a.loop_mode = Animation.LOOP_LINEAR
	for e in [["VL", 0.0], ["HR", 0.0], ["VR", PI], ["HL", PI]]:
		var ph: float = e[1]; var o := "Koerper/Bein" + String(e[0]); var vorn: bool = String(e[0])[0] == "V"
		spur(a, o + ":rotation:x", func(w): return -sin(w + ph) * 0.45)
		spur(a, o + "/Unter" + String(e[0]) + ":rotation:x", func(w): return maxf(0.0, cos(w + ph)) * (0.7 if vorn else -0.6))   # vorn Handgelenk nach hinten, hinten Sprunggelenk
	spur(a, "Koerper:position:y", func(w): return by + absf(sin(w)) * 0.012)
	spur(a, "Koerper/Kopf:rotation:x", func(w): return sin(w * 2.0) * 0.04); spur(a, "Koerper/Kopf:rotation:y", func(_w): return 0.0, 1)
	spur(a, "Koerper/Schwanz:rotation:y", func(w): return sin(w) * 0.12); spur(a, "Koerper/Schwanz:rotation:x", func(w): return sin(w * 2.0) * 0.05)
	_grund(a, by); return a

func galopp(dauer: float, by: float) -> Animation:   # vorn kurz versetzt, hinten zusammen; Rumpf schaukelt und streckt sich
	var a := Animation.new(); a.length = dauer; a.loop_mode = Animation.LOOP_LINEAR
	for e in [["VL", 0.0], ["VR", 0.45], ["HL", PI + 0.2], ["HR", PI + 0.5]]:
		var ph: float = e[1]; var o := "Koerper/Bein" + String(e[0]); var vorn: bool = String(e[0])[0] == "V"
		spur(a, o + ":rotation:x", func(w): return -sin(w + ph) * (0.85 if vorn else 0.75))
		spur(a, o + "/Unter" + String(e[0]) + ":rotation:x", func(w): return maxf(0.0, cos(w + ph)) * (0.8 if vorn else -0.6))
	spur(a, "Koerper:position:y", func(w): return by + maxf(0.0, sin(w + 1.2)) * 0.05)
	spur(a, "Koerper:rotation:x", func(w): return sin(w + 0.4) * 0.12)
	spur(a, "Koerper/Kopf:rotation:x", func(w): return -sin(w + 0.4) * 0.1 + 0.08); spur(a, "Koerper/Kopf:rotation:y", func(_w): return 0.0, 1)
	spur(a, "Koerper/Schwanz:rotation:x", func(w): return -0.35 + sin(w) * 0.1); spur(a, "Koerper/Schwanz:rotation:y", func(_w): return 0.0, 1)
	_grund(a, by); return a

func biss(by: float) -> Animation:   # duckt sich, schnellt vor, Maul auf und zu (Treffer bei ~40 %)
	var a := Animation.new(); a.length = 0.6
	var k := func(w: float, t0: float, t1: float) -> float: var t := w / TAU; return clampf((t - t0) / (t1 - t0), 0.0, 1.0)
	spur(a, "Koerper:position:z", func(w): return (k.call(w, 0.1, 0.38) - k.call(w, 0.55, 1.0)) * 0.12)
	spur(a, "Koerper:position:y", func(w): return by - (k.call(w, 0.0, 0.15) - k.call(w, 0.3, 0.6)) * 0.03)
	spur(a, "Koerper:rotation:x", func(w): return (k.call(w, 0.0, 0.2) - k.call(w, 0.35, 0.8)) * 0.12)
	spur(a, "Koerper/Kopf:rotation:x", func(w): return (k.call(w, 0.1, 0.35) - k.call(w, 0.5, 1.0)) * 0.3)
	spur(a, "Koerper/Kopf/Kiefer:rotation:x", func(w): return (k.call(w, 0.1, 0.3) - k.call(w, 0.36, 0.45)) * 0.7)
	spur(a, "Koerper/Schwanz:rotation:x", func(w): return -k.call(w, 0.0, 0.3) * 0.3 + k.call(w, 0.6, 1.0) * 0.3)
	for e in ["VL", "VR"]: spur(a, "Koerper/Bein%s:rotation:x" % e, func(w): return -(k.call(w, 0.1, 0.35) - k.call(w, 0.5, 1.0)) * 0.6)
	for e in ["HL", "HR"]: spur(a, "Koerper/Bein%s:rotation:x" % e, func(w): return (k.call(w, 0.1, 0.35) - k.call(w, 0.5, 1.0)) * 0.35)
	_grund(a, by); return a

func tod(by: float, cy: float) -> Animation:   # knickt ein und fällt auf die Seite
	var a := Animation.new(); a.length = 1.0
	var e := func(w: float) -> float: var t := w / TAU; return t * t * (3.0 - 2.0 * t)
	spur(a, "Koerper:rotation:z", func(w): return e.call(w) * 1.5)
	spur(a, "Koerper:position:y", func(w): return lerpf(by, by * 0.45, e.call(w)))
	spur(a, "Koerper/Kopf:rotation:x", func(w): return e.call(w) * 0.35)
	spur(a, "Koerper/Schwanz:rotation:x", func(w): return e.call(w) * 0.4)
	for b in ["VL", "VR", "HL", "HR"]: spur(a, "Koerper/Bein%s:rotation:x" % b, func(w): return e.call(w) * (0.4 if b[0] == "V" else -0.4)); spur(a, "Koerper/Bein%s/Unter%s:rotation:x" % [b, b], func(_w): return 0.0, 1)
	_grund(a, by); return a
