extends RefCounted
class_name Volk
## Völker (27.12., Wunsch des Besitzers): ein Volk = ein Datensatz + Bauteile (Häuser, Mauern, Tempel, Kleidung, Kämpfer, Namen, Laufbahn).
## "" = heutige Ritterreiche. Neues Volk: Eintrag in V, Zweige in haus(), mauer(), hauptbau(), tracht(). Alles Würfel per Skript, keine fremden Assets.

const V := {
	"rom": {
		"nm": "Römisches Reich", "leute": "Römer", "col": Color(0.60, 0.10, 0.09),
		"info": "Tempel, rote Ziegeldächer und Legionäre mit großem Schild.",
		"m": ["Marcus", "Lucius", "Gaius", "Quintus", "Titus", "Aulus", "Decimus", "Servius", "Publius", "Cassius", "Flavius", "Rufus"],
		"f": ["Livia", "Aurelia", "Claudia", "Julia", "Octavia", "Cornelia", "Flavia", "Drusilla", "Marcella", "Valeria"],
		"doerfer": ["Aquae Novae", "Vicus Marcianus", "Forum Livium", "Castra Vetera", "Villa Aurea", "Pons Longus", "Portus Magnus", "Colonia Flavia", "Mons Albanus", "Campus Martius", "Ripa Alta", "Silva Nigra"],
		"burgen": ["Castrum Maximum", "Castrum Leonis", "Castrum Aquilae", "Castrum Ferratum", "Castrum Album", "Castrum Novum"],
		"herrscher": "Kaiser Aurelius", "vorsteher": "Vorsteher",
		"kampf": {"soldat": "Legionär", "ritter": "Zenturio", "berittener": "Römischer Reiter", "verbuendeter": "Legionär", "speertraeger": "Speerträger", "bogenschuetze": "Bogenschütze"},
		# Laufbahn: [Rang, Verdienst dafür, Sold je Tag, Mann im Trupp]
		"raenge": [["Bürger", 0, 0, 0], ["Legionär", 40, 5, 0], ["Optio", 110, 9, 2], ["Zenturio", 220, 15, 5], ["Tribun", 380, 24, 8], ["Legat", 600, 40, 12], ["Kaiser", 900, 80, 16]],
	},
}

## Volk eines Bauteils: steht als Meta am Orts-Knoten
static func von(n: Node) -> String:
	while n != null:
		if n.has_meta("volk"): return String(n.get_meta("volk"))
		n = n.get_parent()
	return ""

static func leutename(v: String, nm: String, male: bool) -> String:
	if not V.has(v): return nm
	var n: String = (V[v]["m"] if male else V[v]["f"]).pick_random()
	for t in ["Vorsteher", "Händler", "Wache", "Vorarbeiter"]: if nm.begins_with(t): return t + " " + n
	return n

## Kämpfer eines Volks: Name, Schild und Waffen je Truppenart (creatures.spawn)
static func kampf(sp: Dictionary, kind: String) -> void:
	var v := String(sp.get("volk", ""))
	if not V.has(v): return
	if V[v]["kampf"].has(kind) and not String(sp.get("nm", "")) in ["Feldwache", "Karrenwache"]: sp["nm"] = V[v]["kampf"][kind]
	if v == "rom":
		if sp.get("shields", [""]) != [""] and not sp.get("horse", false): sp["shields"] = ["scutum"]
		if kind in ["soldat", "verbuendeter"] and sp.get("arms", []) != ["bow"] and sp.get("arms", []) != ["spear"]: sp["arms"] = ["sword", "sword", "spear"]
		elif kind == "ritter": sp["arms"] = ["sword"]

# ---------- Häuser (vox_house.gd fragt hier nach, läuft im Hintergrund-Faden: nur feste Daten) ----------
static func haus(v: String, r: RandomNumberGenerator) -> Dictionary:
	if v == "rom":
		return {"putz": [Color(0.90, 0.86, 0.77), Color(0.88, 0.80, 0.66), Color(0.86, 0.78, 0.70)][r.randi() % 3], "stein": Color(0.79, 0.75, 0.67), "holz": Color(0.82, 0.78, 0.70),
			"laden": [Color(0.50, 0.17, 0.13), Color(0.24, 0.34, 0.42), Color(0.38, 0.27, 0.17)][r.randi() % 3], "sockel": [Color(0.58, 0.19, 0.14), Color(0.66, 0.40, 0.18)][r.randi() % 2],
			"dach": ["ziegel", [Color(0.70, 0.33, 0.21), Color(0.66, 0.30, 0.20), Color(0.73, 0.38, 0.25)][r.randi() % 3], 0.14]}
	return {}

## Säulenvordach vor der Eingangsseite (nur Optik, 0,75 m tief)
static func vordach(v: String, wuerfel: Dictionary, r: RandomNumberGenerator, NX: int, NZ: int, dach: Color) -> void:
	if v != "rom": return
	var mar := Color(0.90, 0.88, 0.83)
	for i in range(-1, NX + 1):
		for k in range(NZ, NZ + 4): wuerfel[Vector3i(i, 11 if k < NZ + 2 else 10, k)] = Color(dach.r, dach.g, dach.b).darkened(0.12 if i % 2 == 0 else 0.0)
		wuerfel[Vector3i(i, 10, NZ + 1)] = mar.darkened(0.12); wuerfel[Vector3i(i, 9, NZ + 3)] = mar.darkened(0.08)
	for i in range(0, NX + 1, 8):
		var x := mini(i, NX - 1)
		for j in range(-7, 9): wuerfel[Vector3i(x, j, NZ + 3)] = mar if j % 4 != 0 else mar.darkened(0.06)
		for dx in [-1, 1]:
			wuerfel[Vector3i(x + dx, 0, NZ + 3)] = mar.darkened(0.1); wuerfel[Vector3i(x + dx, 8, NZ + 3)] = mar.darkened(0.05)

# ---------- Mauern (voxelize.gd): Stein- und Dachfarbe ----------
static func mauer(v: String, art: String, c: Color) -> Color:
	if v == "rom": return Color(0.80, 0.75, 0.64) if art == "stein" else Color(0.69, 0.33, 0.21)
	return c

# ---------- Hauptbau der Burg ----------
static func hauptbau(v: String, w: float, H: float, col: Color, door_y: float) -> Node3D:
	if v == "rom": return _tempel(w, col, door_y)
	return null

static func _farbe(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.9; return m

static func _tempel(w: float, col: Color, door_y: float) -> Node3D:
	var C := load("res://scripts/castle.gd"); var n := Node3D.new(); n.set_meta("novox", true)
	var mar := _farbe(Color(0.91, 0.89, 0.84)); var hell := _farbe(Color(0.84, 0.80, 0.71)); var zieg := _farbe(Color(0.70, 0.33, 0.21)); var rot := _farbe(Color(0.58, 0.16, 0.13))
	var box := func(sz: Vector3, m: Material, p: Vector3) -> void:
		var b: MeshInstance3D = C._box(sz, "wall", p); b.material_override = m; n.add_child(b)
	var saeule := func(p: Vector3, hh: float) -> void:
		var c: MeshInstance3D = C._cyl(0.42, hh, "wall", p + Vector3(0, hh * 0.5, 0)); c.material_override = mar; n.add_child(c)
		box.call(Vector3(1.0, 0.25, 1.0), hell, p + Vector3(0, 0.12, 0)); box.call(Vector3(1.0, 0.5, 1.0), mar, p + Vector3(0, hh - 0.25, 0))
	var y0 := door_y + 1.25; var hh := 6.0; var b := w + 1.0; var t := w + 2.0   # Podest, Säulenhöhe, Breite, Tiefe
	box.call(Vector3(b + 1.0, y0 + 4.0, t + 1.0), hell, Vector3(0, (y0 - 4.0) * 0.5, 0))
	for i in 5: box.call(Vector3(b * 0.6, 4.0, 0.5), mar, Vector3(0, y0 - 0.25 * (i + 1) - 2.0, t * 0.5 + 0.75 + i * 0.4))   # Freitreppe
	box.call(Vector3(b - 2.5, hh, t - 4.0), hell, Vector3(0, y0 + hh * 0.5, -1.0))
	box.call(Vector3(b - 2.3, 1.4, t - 3.8), rot, Vector3(0, y0 + 0.7, -1.0))
	box.call(Vector3(2.0, 3.6, 0.5), C.mat("dark"), Vector3(0, y0 + 1.8, t * 0.5 - 3.1))
	for i in 6: saeule.call(Vector3(-b * 0.5 + 0.5 + i * (b - 1.0) / 5.0, y0, t * 0.5 - 0.6), hh)
	for i in range(1, 5):
		for s in [-1.0, 1.0]: saeule.call(Vector3(s * (b * 0.5 - 0.5), y0, t * 0.5 - 0.6 - i * (t - 1.2) / 4.0), hh)
	box.call(Vector3(b + 0.5, 1.0, t + 0.5), mar, Vector3(0, y0 + hh + 0.5, 0))
	box.call(Vector3(b + 0.7, 0.25, t + 0.7), _farbe(col), Vector3(0, y0 + hh + 0.6, 0))
	var st := int(b)   # Giebeldach in halben Metern, vorn und hinten Marmor
	for i in st:
		var br := (b + 1.0) * (1.0 - float(i) / st); if br < 0.5: break
		var y := y0 + hh + 1.12 + i * 0.25
		box.call(Vector3(br, 0.25, t + 1.0), zieg, Vector3(0, y, 0))
		if br > 1.6: box.call(Vector3(br - 1.2, 0.25, t + 1.5 if i > 1 else t + 1.0), mar if (i % 6) != 3 else hell, Vector3(0, y, 0))
	for s in [-1.0, 1.0]:
		var ba: Node3D = C.banner(col, 1.2, 3.6); ba.position = Vector3(s * 1.9, y0 + 5.0, t * 0.5 - 2.75); n.add_child(ba)
	var f: Node3D = C.flag(col, 4.0); f.position = Vector3(0, y0 + hh + 1.1 + st * 0.25, 0); n.add_child(f)
	return n

# ---------- Kleidung der Würfelfiguren (vox_char.gd _outfit) ----------
static func tracht(o: Dictionary, p: Dictionary, st: Dictionary, r: RandomNumberGenerator) -> void:
	if String(p.get("volk", "")) != "rom": return
	var rolle := String(p.get("rolle", "bauer")); var frau := String(p.get("pk", "")) == "Queen"; var haut: Color = o["skin"]
	for k in ["vest", "apron", "skirt", "robe", "trim", "tabard", "mask", "cape"]: o[k] = null
	o["hat"] = "stroh" if st.get("hat", false) else ""; o["helm"] = ""; o["armor"] = ""; o["ears"] = false; o["boot"] = Color(0.42, 0.27, 0.15); o["pants"] = haut; o["sleeve"] = false
	var rot := Color(0.60, 0.12, 0.10)
	if not frau and r.randf() < 0.8: o["beard"] = false   # Römer meist glatt rasiert
	if rolle in ["wache", "ritter", "ritter_platte"]:
		o["shirt"] = rot; o["skirt"] = rot; o["skirt_y"] = 6; o["armor"] = "segment"; o["helm"] = "galea"; o["beard"] = false
		o["kamm"] = "quer" if rolle != "wache" else ("laengs" if r.randf() < 0.75 else "")
		if rolle != "wache": o["cape"] = Color(0.55, 0.09, 0.09)
	elif rolle == "koenig":   # Kaiser mit Lorbeer, Vorsteher in der Toga mit Purpursaum
		var kaiser: bool = not p.get("vorsteher", false)
		o["robe"] = Color(0.92, 0.90, 0.85); o["trim"] = Color(0.42, 0.12, 0.36); o["sleeve"] = true
		if kaiser: o["hat"] = "lorbeer"; o["cape"] = Color(0.45, 0.10, 0.36); o["beard"] = false
		else: o["hair"] = Color(0.66, 0.65, 0.63)
	elif frau: o["robe"] = [Color(0.88, 0.80, 0.62), Color(0.70, 0.36, 0.28), Color(0.42, 0.52, 0.58), Color(0.86, 0.84, 0.78)][r.randi() % 4]; o["trim"] = [Color(0.72, 0.55, 0.24), Color(0.55, 0.16, 0.13)][r.randi() % 2]; o["hairst"] = "zopf"
	else:
		var c: Color = [Color(0.88, 0.84, 0.74), Color(0.80, 0.66, 0.42), Color(0.62, 0.30, 0.22), Color(0.45, 0.50, 0.42), Color(0.84, 0.78, 0.66)][r.randi() % 5]
		o["shirt"] = c; o["skirt"] = c.darkened(0.04); o["skirt_y"] = 5
	if st.get("coat", false): o["vest"] = Color(0.38, 0.25, 0.16) if o["armor"] == "" else null
