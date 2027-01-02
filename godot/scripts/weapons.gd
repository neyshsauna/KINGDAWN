extends RefCounted
## Waffen und Schilde aus Grundformen: jede Waffe hat ihre eigene Form (nicht mehr ein umgefärbtes Schwert).
## Achse wie Sword_Bronze: Klinge/Schaft entlang +Y, Griff bei y = 0.

static var _m := {}
const SHIELD_COLS := [Color(0.58, 0.12, 0.08), Color(0.78, 0.6, 0.2), Color(0.2, 0.3, 0.45), Color(0.15, 0.15, 0.14), Color(0.25, 0.4, 0.22), Color(0.42, 0.2, 0.4)]

static func mat(k: String) -> StandardMaterial3D:
	if _m.has(k): return _m[k]
	var s := StandardMaterial3D.new()
	match k:
		"steel": s.albedo_color = Color(0.74, 0.76, 0.8); s.metallic = 0.85; s.roughness = 0.28
		"iron": s.albedo_color = Color(0.36, 0.36, 0.38); s.metallic = 0.75; s.roughness = 0.45
		"bronze": s.albedo_color = Color(0.72, 0.5, 0.26); s.metallic = 0.8; s.roughness = 0.35
		"gold": s.albedo_color = Color(0.92, 0.72, 0.3); s.metallic = 0.9; s.roughness = 0.3
		"obsid": s.albedo_color = Color(0.08, 0.06, 0.1); s.metallic = 0.3; s.roughness = 0.12
		"star": s.albedo_color = Color(0.45, 0.7, 1.0); s.metallic = 0.6; s.roughness = 0.2; s.emission_enabled = true; s.emission = Color(0.3, 0.6, 1.0); s.emission_energy_multiplier = 1.6
		"leather": s.albedo_color = Color(0.32, 0.2, 0.12); s.roughness = 0.75
		"wood": s.albedo_color = Color(0.5, 0.34, 0.2); s.roughness = 0.8
		"darkwood": s.albedo_color = Color(0.3, 0.2, 0.13); s.roughness = 0.85
		_: s.albedo_color = Color.from_string(k, Color.GRAY); s.roughness = 0.75
	_m[k] = s
	return s

static func _p(n: Node3D, mesh: PrimitiveMesh, m: String, pos: Vector3, rot := Vector3.ZERO, sc := Vector3.ONE) -> MeshInstance3D:
	mesh.material = mat(m)
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.position = pos; mi.rotation = rot; mi.scale = sc
	n.add_child(mi); return mi

static func _box(n: Node3D, sz: Vector3, m: String, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new(); b.size = sz; return _p(n, b, m, pos, rot)

static func _cyl(n: Node3D, r0: float, r1: float, h: float, m: String, pos: Vector3, rot := Vector3.ZERO, seg := 8) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.bottom_radius = r0; c.top_radius = r1; c.height = h; c.radial_segments = seg; c.rings = 1
	return _p(n, c, m, pos, rot)

static func _tip(n: Node3D, w: float, h: float, d: float, m: String, y: float) -> void:
	var pm := PrismMesh.new(); pm.size = Vector3(w, h, d); _p(n, pm, m, Vector3(0, y + h * 0.5, 0))

## Griff für ALLE Figuren (Spieler, Siedler, NPCs, Feinde) am Knochen „hand_r“:
## Stielwaffen/-werkzeuge werden umgedreht (+Y des Gegenstands zeigt dann aus der Daumenseite der Faust)
## und so verschoben, dass die Faust an der Griffstelle sitzt. Wert = Höhe der Griffstelle im Gegenstand.
const HOLD := {"sword": -0.09, "gsword": -0.145, "sword2": -0.095, "sword3": -0.1, "bsword": -0.08, "wsword": -0.085,
	"saebel": -0.09, "knife": -0.095, "spear": 0.0, "ham": -0.04, "whammer": -0.08, "spade": 0.42, "hoe": 0.0, "club": -0.04, "mace": -0.07, "baxe": -0.08, "axe": 0.09, "pick": 0.09, "torch": 0.08}
static func hold(n: Node3D, k: String) -> Node3D:
	if Models.vox: load("res://scripts/vox_items.gd").convert(n)   # Würfelstil: fein gerastert, dünne Teile einen Würfel dick
	if HOLD.has(k):
		n.rotation_degrees = Vector3(180, 0, 0); n.position = Vector3(0, float(HOLD[k]), 0.02)
		if k in ["sword", "gsword", "sword2", "sword3", "bsword", "wsword", "saebel", "knife", "whammer", "club", "mace", "baxe", "axe", "pick"]: _posen(n, k)
		elif k == "torch": n.rotation_degrees = Vector3(200, 0, -38)   # seitlich vom Körper weg schräg nach oben: von vorn und hinten sichtbar (ausgemessen; 260 lehnte hinter den Rücken, aufrecht verschwand sie im Arm)
		elif k == "spear":   # je Bewegung eigener Winkel, Spitze nach vorn: Schaft berührt weder Kopf, Rumpf noch Boden (durchgerechnet mit --bugtest=speer)
			n.rotation_degrees = Vector3(180, 0, -10); n.set_meta("poses", {"_": Vector3(180, 0, -10), "idle": _lage("hand_r", "idle", Vector3(-0.36, 0.92, 0.18), Vector3.DOWN, Vector3.ZERO, Vector3(0, 0, 0.02)), "walk": _lage("hand_r", "walk", Vector3(-0.58, 0.62, 0.52), Vector3.DOWN, Vector3.ZERO, Vector3(0, 0, 0.02)), "run": Vector3(110, 0, -30), "sword": Vector3(170, 0, 40), "hit": Vector3(150, 0, 0), "spear_stoss": Vector3(90, 0, 0)})
		elif k == "spade":   # aufrecht getragen, Blatt über der Schulter (180 ragte wie ein Speer nach vorn); beim Graben Blatt nach unten
			n.rotation_degrees.x = 300.0; n.set_meta("poses", {"_": Vector3(300, 0, 0), "farm": Vector3(160, 0, 0)})
		elif k == "hoe":   # lange Hacke: aufrecht über der Schulter getragen (180 ragte waagrecht nach hinten), beim Hacken Blatt vorn am Boden
			n.rotation_degrees.x = 300.0; n.set_meta("poses", {"_": Vector3(300, 0, 0), "farm": Vector3(180, 0, 0)})
		elif k == "ham":   # Hammer aufrecht in der Faust, beim Knien Kopf nach unten auf den Nagel (ausgemessen mit tools/tooltest.gd)
			n.rotation_degrees.x = 300.0; n.set_meta("poses", {"_": Vector3(300, 0, 0), "fix": Vector3(90, 0, 0)})
	elif k == "rod": n.rotation_degrees = Vector3(150, 0, 0); n.position = Vector3(0, -0.09, 0.02)
	else: _posen(n, k)   # Bogen, Armbrust, Gewehre
	if n.get_meta("poses", {}).get("idle") is Transform3D: n.transform = n.get_meta("poses")["idle"]
	return n

## Haltung je Bewegung (Besitzer 02.01.: Waffen gingen quer durchs Gesicht). Gemessene Lage der Faust je Clip [x, y im Figurenraum]
## (+Z vorn, +Y oben, rechte Hand bei −X; tools/voxel/haltung.gd „messen“) und die gewünschte Richtung der Waffe; daraus entsteht die Drehung am Knochen.
const FAUST := {
	"hand_r": {"idle": [Vector3(-0.99, 0.16, -0.02), Vector3(-0.07, -0.51, -0.86)], "walk": [Vector3(-0.99, 0.14, 0.0), Vector3(-0.09, -0.61, -0.79)],
		"run": [Vector3(-0.87, 0.42, 0.24), Vector3(-0.48, -0.82, -0.3)], "hit": [Vector3(-0.99, 0.15, -0.06), Vector3(-0.08, -0.76, -0.65)],
		"sneak_walk": [Vector3(-0.84, 0.42, 0.34), Vector3(-0.36, -0.91, 0.23)], "sneak_idle": [Vector3(-0.77, 0.52, 0.38), Vector3(-0.45, -0.86, 0.25)],
		"block": [Vector3(-0.96, 0.22, -0.15), Vector3(0.07, -0.36, -0.93)],
		"interact": [Vector3(-0.99, 0.16, -0.01), Vector3(-0.07, -0.48, -0.87)], "bow": [Vector3(-0.04, 1.0, 0.0), Vector3(-1.0, -0.04, 0.08)]},
	"lowerarm_l": {"block": [Vector3(-0.37, -0.93, 0.05), Vector3(-0.58, 0.27, 0.77)], "idle": [Vector3(-0.88, -0.28, -0.37), Vector3(0.17, -0.93, 0.31)], "walk": [Vector3(-0.99, -0.14, -0.02), Vector3(0.11, -0.9, 0.42)],
		"run": [Vector3(-0.69, -0.62, -0.37), Vector3(0.18, -0.65, 0.74)], "hit": [Vector3(-0.88, -0.41, -0.25), Vector3(0.19, -0.77, 0.61)],
		"sneak_walk": [Vector3(-0.71, -0.7, 0.12), Vector3(0.28, -0.12, 0.95)], "sneak_idle": [Vector3(-0.35, -0.93, 0.05), Vector3(0.3, -0.06, 0.95)],
		"interact": [Vector3(-0.92, -0.31, -0.24), Vector3(-0.05, -0.51, 0.86)], "bow": [Vector3(-0.03, -0.99, 0.12), Vector3(-0.07, 0.12, 0.99)]}}
## Eigene Hiebe (pk_anim.gd): Faust genau beim Treffer [x, y], dann Richtung der Waffe und ihrer Schneide in diesem Moment
const HIEB := {"hieb0": [Vector3(-0.9, 0.08, 0.44), Vector3(-0.1, -0.99, -0.01), Vector3(0.05, 0.3, 0.95), Vector3(1, 0, 0)], "hieb1": [Vector3(-0.91, -0.31, 0.26), Vector3(0.31, -0.95, -0.05), Vector3(0.05, 0.3, 0.95), Vector3(-1, 0, 0)], "hieb2": [Vector3(-0.91, -0.25, 0.32), Vector3(0.2, -0.96, -0.19), Vector3(0.05, 0.3, 0.95), Vector3(0, -1, 0)],
	"zwei0": [Vector3(-0.86, 0.0, 0.52), Vector3(-0.03, -1.0, -0.06), Vector3(0.0, 0.25, 0.97), Vector3(1, 0, 0)], "zwei1": [Vector3(-0.83, -0.26, 0.49), Vector3(0.25, -0.96, -0.1), Vector3(0.0, 0.25, 0.97), Vector3(-1, 0, 0)],
	"zwei2": [Vector3(-0.86, -0.16, 0.49), Vector3(0.08, -0.98, -0.17), Vector3(0.0, 0.25, 0.97), Vector3(0, -1, 0)]}
static func knochen(k: String) -> String: return "lowerarm_l" if k in ["bow", "lbow"] else "hand_r"   # den Bogen hält die linke Hand, die rechte zieht die Sehne

## Lage am Knochen: +Y des Gegenstands zeigt nach y, +X möglichst nach x; der Griffpunkt g sitzt in der Faust (o = Faustmitte am Knochen)
static func _lage(kn: String, clip: String, y: Vector3, x: Vector3, g: Vector3, o: Vector3) -> Transform3D: return _lage_f(FAUST[kn][clip], y, x, g, o)
static func _lage_f(f: Array, y: Vector3, x: Vector3, g: Vector3, o: Vector3) -> Transform3D:
	var fy: Vector3 = (f[1] as Vector3).normalized(); var fx: Vector3 = (f[0] - fy * fy.dot(f[0])).normalized()
	y = y.normalized(); x = (x - y * y.dot(x)).normalized()
	var b := Basis(fx, fy, fx.cross(fy)).transposed() * Basis(x, y, x.cross(y))
	return Transform3D(b, o - b * g)

static func _posen(n: Node3D, k: String) -> void:
	var ps := {}; var o := Vector3(0, 0, 0.02)
	if k in ["bow", "lbow"]:   # seitlich getragen (Sehne oben), beim Schießen aufrecht vor dem Körper
		o = Vector3(0, 0.2, 0.0)
		for c in FAUST["lowerarm_l"]: ps[c] = _lage("lowerarm_l", c, Vector3(0.12, 0.3, 0.95), Vector3(1, 0, 0), Vector3.ZERO, o)
		ps["bow"] = _lage("lowerarm_l", "bow", Vector3.UP, Vector3.RIGHT, Vector3.ZERO, o)
	elif k in ["xbow", "musket", "rifle", "repeat"]:   # Lauf (−Z) nach vorn unten, beim Schuss waagrecht im Anschlag
		var g := Vector3(0, -0.02, 0.16 if k == "xbow" else 0.1)
		for c in FAUST["hand_r"]:
			var v := Vector3(0.12, 0.02, 1.0) if c == "bow" else Vector3(-0.12, -0.3, 0.95); var auf := Vector3.UP; v = v.normalized(); auf = (auf - v * v.dot(auf)).normalized()
			ps[c] = _lage("hand_r", c, auf, auf.cross(-v), g, o)
	else:   # Klingen, Äxte, Hämmer, Keulen: kampfbereit schräg nach vorn außen, Schneide nach unten
		var lang: bool = k in ["gsword", "whammer"]
		for c in FAUST["hand_r"]:
			if c in ["bow", "interact"]: continue
			var v := Vector3(-0.3, (0.1 if lang else 0.2) - (0.22 if c == "walk" else 0.0), 0.93)
			if c == "run": v = Vector3(-0.5, 0.05, 0.86)
			ps[c] = _lage("hand_r", c, v, Vector3.DOWN, Vector3(0, float(HOLD[k]), 0), o)
		for c in HIEB: ps[c] = _lage_f(HIEB[c], HIEB[c][2], HIEB[c][3], Vector3(0, float(HOLD[k]), 0), o)
		ps["_"] = Transform3D(Basis.from_euler(Vector3(PI, 0, 0)), Vector3(0, float(HOLD[k]), 0.02))   # Schlagen, Fällen: wie bisher aus der Daumenseite heraus
	if not ps.has("_"): ps["_"] = ps["idle"]
	n.set_meta("poses", ps); n.transform = ps["idle"]

## Klingenwaffe: Knauf, Griff, Parierstange, Klinge mit Hohlkehle, Spitze
static func _blade(blade: float, w: float, guard: float, grip: float, bm: String, gm: String, hm: String) -> Node3D:
	var n := Node3D.new()
	var sp := SphereMesh.new(); sp.radius = 0.028; sp.height = 0.05; _p(n, sp, gm, Vector3(0, -grip - 0.02, 0))
	_cyl(n, 0.019, 0.017, grip, hm, Vector3(0, -grip * 0.5, 0))
	_box(n, Vector3(guard, 0.03, 0.04), gm, Vector3(0, 0.015, 0))
	_box(n, Vector3(w, blade, 0.008), bm, Vector3(0, 0.03 + blade * 0.5, 0))
	_box(n, Vector3(w * 0.28, blade * 0.85, 0.01), "iron" if bm != "obsid" else "obsid", Vector3(0, 0.03 + blade * 0.45, 0))
	_tip(n, w, w * 1.6, 0.008, bm, 0.03 + blade)
	return n

static func make(k: String) -> Node3D:
	match k:
		"sword": return _blade(0.72, 0.05, 0.2, 0.15, "steel", "iron", "leather")
		"gsword": return _blade(0.98, 0.055, 0.3, 0.26, "steel", "gold", "leather")
		"sword2": return _blade(0.78, 0.055, 0.22, 0.16, "obsid", "iron", "leather")
		"sword3": return _blade(0.84, 0.056, 0.26, 0.17, "star", "gold", "leather")
		"saebel":   # Krummsäbel: die Klinge biegt sich nach hinten und wird vorn breiter
			var n := Node3D.new(); var p := Vector3(0, 0.03, 0); var a := 0.10
			_cyl(n, 0.019, 0.017, 0.14, "leather", Vector3(0, -0.07, 0)); _box(n, Vector3(0.06, 0.035, 0.035), "gold", Vector3(-0.015, -0.155, 0)); _box(n, Vector3(0.19, 0.03, 0.04), "gold", Vector3(0, 0.015, 0))
			for i in 8:
				var l := 0.095; var d := Vector3(-sin(a), cos(a), 0)
				_box(n, Vector3(0.046 + (0.012 if i in [5, 6] else 0.0) - (0.02 if i == 7 else 0.0), l + 0.015, 0.008), "steel", p + d * l * 0.5, Vector3(0, 0, a)); p += d * l; a += 0.0 if i < 2 else -0.13
			return n
		"bsword": return _blade(0.6, 0.05, 0.16, 0.13, "bronze", "bronze", "leather")
		"wsword":
			var w := _blade(0.62, 0.05, 0.17, 0.14, "wood", "darkwood", "leather"); return w
		"knife": return VoxHand.messer()
		"spear":
			var n := Node3D.new()
			_cyl(n, 0.02, 0.018, 1.9, "wood", Vector3(0, 0.25, 0))
			_cyl(n, 0.024, 0.022, 0.12, "iron", Vector3(0, 1.22, 0))
			var pm := PrismMesh.new(); pm.size = Vector3(0.07, 0.3, 0.012); _p(n, pm, "steel", Vector3(0, 1.43, 0))
			var pm2 := PrismMesh.new(); pm2.size = Vector3(0.07, 0.08, 0.012); _p(n, pm2, "steel", Vector3(0, 1.26, 0), Vector3(0, 0, PI))
			return n
		"club":
			var n := Node3D.new()
			_cyl(n, 0.022, 0.07, 0.68, "darkwood", Vector3(0, 0.22, 0), Vector3.ZERO, 7)
			for i in 6:
				var a := i * TAU / 6.0
				_box(n, Vector3(0.03, 0.03, 0.03), "iron", Vector3(cos(a) * 0.065, 0.48 + (i % 2) * 0.06, sin(a) * 0.065))
			return n
		"ham":   # Bauhammer: kurzer Stiel, Eisenkopf quer
			var n := Node3D.new()
			_cyl(n, 0.017, 0.019, 0.42, "darkwood", Vector3(0, 0.1, 0))
			_box(n, Vector3(0.15, 0.055, 0.055), "iron", Vector3(0.015, 0.33, 0))
			_box(n, Vector3(0.03, 0.065, 0.065), "steel", Vector3(0.1, 0.33, 0))
			return n
		"whammer":   # Kriegshammer: langer Stiel, schwerer Kopf mit Dorn
			var n := Node3D.new()
			_cyl(n, 0.02, 0.022, 0.95, "darkwood", Vector3(0, 0.3, 0))
			_cyl(n, 0.026, 0.026, 0.1, "leather", Vector3(0, -0.08, 0))
			_box(n, Vector3(0.16, 0.09, 0.09), "iron", Vector3(0.04, 0.76, 0))
			_box(n, Vector3(0.03, 0.1, 0.1), "steel", Vector3(0.13, 0.76, 0))
			var pm := PrismMesh.new(); pm.size = Vector3(0.07, 0.13, 0.04); _p(n, pm, "steel", Vector3(-0.1, 0.76, 0), Vector3(0, 0, PI / 2))
			var pt := PrismMesh.new(); pt.size = Vector3(0.05, 0.08, 0.05); _p(n, pt, "steel", Vector3(0, 0.84, 0))
			return n
		"hoe":   # Feldhacke: langer Stiel, Eisenblatt quer nach vorn
			var n := Node3D.new()
			_cyl(n, 0.017, 0.019, 1.05, "wood", Vector3(0, 0.36, 0))
			_box(n, Vector3(0.05, 0.05, 0.05), "iron", Vector3(0, 0.9, 0))
			_box(n, Vector3(0.12, 0.012, 0.15), "iron", Vector3(0, 0.89, 0.09), Vector3(0.35, 0, 0))
			return n
		"spade":   # Spaten: Stiel mit Quergriff unten (in der Faust), Blatt oben
			var n := Node3D.new()
			_cyl(n, 0.017, 0.019, 1.0, "wood", Vector3(0, 0.33, 0))
			_box(n, Vector3(0.14, 0.03, 0.03), "darkwood", Vector3(0, -0.18, 0))
			_box(n, Vector3(0.18, 0.24, 0.014), "iron", Vector3(0, 0.95, 0))
			_cyl(n, 0.024, 0.02, 0.08, "iron", Vector3(0, 0.81, 0))
			return n
		"mace":
			var n := Node3D.new()
			_cyl(n, 0.017, 0.017, 0.62, "darkwood", Vector3(0, 0.16, 0))
			_cyl(n, 0.035, 0.035, 0.16, "iron", Vector3(0, 0.52, 0), Vector3.ZERO, 6)
			for i in 6:
				var a := i * TAU / 6.0
				_box(n, Vector3(0.06, 0.15, 0.012), "iron", Vector3(cos(a) * 0.045, 0.52, sin(a) * 0.045), Vector3(0, -a, 0))
			var sp := SphereMesh.new(); sp.radius = 0.022; sp.height = 0.04; _p(n, sp, "iron", Vector3(0, 0.62, 0))
			return n
		"baxe":
			var n := Node3D.new()
			_cyl(n, 0.02, 0.018, 0.82, "wood", Vector3(0, 0.25, 0))
			_box(n, Vector3(0.05, 0.08, 0.035), "iron", Vector3(0, 0.6, 0))
			var pm := PrismMesh.new(); pm.size = Vector3(0.22, 0.2, 0.012); pm.left_to_right = 1.0
			_p(n, pm, "steel", Vector3(0.12, 0.56, 0), Vector3(0, 0, -PI / 2))
			return n
	return _blade(0.72, 0.05, 0.2, 0.15, "steel", "iron", "leather")

## Schilde; Vorderseite zeigt nach +Z
## Schild am linken Unterarm (Knochen lowerarm_l): eine Stelle für Spieler, Soldaten und Tests
static func strap(sh: Node3D) -> Node3D:
	var e := OS.get_environment("SHTEST").split(",")   # Test: x,y,z,rx,ry,rz
	if e.size() == 6:
		sh.position = Vector3(float(e[0]), float(e[1]), float(e[2])); sh.rotation_degrees = Vector3(float(e[3]), float(e[4]), float(e[5]))
	else:
		# außen am Unterarm (Arm verschwindet dahinter), Spitze des Wappenschilds nach unten
		sh.rotation_degrees = Vector3(0, -90, 180); sh.position = Vector3(-0.08, 0.12, 0.0)
		var bl := _lage("lowerarm_l", "block", Vector3(0.05, 1.0, -0.12), Vector3.RIGHT, Vector3.ZERO, Vector3(0, 0.12, 0)); var vorn := bl.basis * Vector3(0, 0, 0.09)
		sh.set_meta("poses", {"_": sh.transform, "block": Transform3D(bl.basis, bl.origin + vorn)})   # beim Blocken zeigt die Vorderseite zum Gegner
	return sh

static func shield(k: String, col: Color) -> Node3D:
	if k == "round": return load("res://scripts/norse.gd").shield(col)
	var n := Node3D.new()
	var cm := mat(col.to_html())
	if k == "kalkan":   # runder Reiterschild: Stahlbuckel, Goldring, Farbe des Reichs
		for e in [[0.33, 0.04, Color(0.80, 0.60, 0.38), 0.0], [0.33, 0.02, Color(0.86, 0.70, 0.28), 0.03], [0.29, 0.02, col, 0.05], [0.17, 0.02, Color(0.86, 0.70, 0.28), 0.07], [0.13, 0.02, col.darkened(0.2), 0.09]]: _cyl(n, e[0], e[0], e[1], (e[2] as Color).to_html(), Vector3(0, 0, e[3]), Vector3(PI / 2, 0, 0), 16)
		_cyl(n, 0.07, 0.03, 0.12, "steel", Vector3(0, 0, 0.12), Vector3(PI / 2, 0, 0), 10)
		return n
	if k == "scutum":   # großer, gewölbter Schild der Legion
		_box(n, Vector3(0.36, 1.0, 0.05), col.to_html(), Vector3(0, 0.02, 0.03))
		for s in [-1.0, 1.0]:
			_box(n, Vector3(0.16, 1.0, 0.05), col.darkened(0.08).to_html(), Vector3(s * 0.25, 0.02, -0.02))
			_box(n, Vector3(0.34, 0.04, 0.06), Color(0.86, 0.70, 0.28).to_html(), Vector3(0, 0.02 + s * 0.48, 0.035))
		_box(n, Vector3(0.05, 0.8, 0.06), Color(0.86, 0.70, 0.28).to_html(), Vector3(0, 0.02, 0.036))
		_box(n, Vector3(0.16, 0.16, 0.12), "iron", Vector3(0, 0.02, 0.07))
		return n
	# Wappenschild (Dreieckschild): oberer Kasten + unten zulaufende Spitze, Rand aus Eisen, Querbalken in Hellfarbe
	var b := BoxMesh.new(); b.size = Vector3(0.56, 0.42, 0.04); b.material = cm
	var top := MeshInstance3D.new(); top.mesh = b; top.position.y = 0.12; n.add_child(top)
	var pm := PrismMesh.new(); pm.size = Vector3(0.56, 0.38, 0.04); pm.material = cm
	var tip := MeshInstance3D.new(); tip.mesh = pm; tip.rotation.z = PI; tip.position.y = -0.28; n.add_child(tip)
	var lt := col.lightened(0.55) if col.get_luminance() < 0.5 else col.darkened(0.6)
	_box(n, Vector3(0.56, 0.08, 0.05), lt.to_html(), Vector3(0, 0.12, 0.005))
	_box(n, Vector3(0.08, 0.62, 0.05), lt.to_html(), Vector3(0, -0.02, 0.006))
	_box(n, Vector3(0.6, 0.03, 0.05), "iron", Vector3(0, 0.34, 0))
	return n
