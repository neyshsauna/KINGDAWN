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
		# Stärken/Schwächen des Spielers in diesem Volk (laufbahn.wert): Faktoren, 1.0 = normal
		"werte": {"schutz": 0.85, "schaden": 1.1, "tempo": 0.92, "ausdauer": 1.0},
		"plus": ["Schwere Rüstung: 15 % weniger Schaden", "Gladius: 10 % mehr Schaden im Nahkampf"],
		"minus": ["Schwer bepackt: 8 % langsamer"],
		"raenge": [["Bürger", 0, 0, 0], ["Legionär", 40, 5, 0], ["Optio", 120, 9, 2], ["Zenturio", 260, 15, 5], ["Tribun", 480, 24, 8], ["Legat", 850, 40, 12], ["Kaiser", 1500, 80, 16]],
	},
	"osm": {
		"nm": "Osmanisches Reich", "leute": "Osmanen", "col": Color(0.07, 0.56, 0.53),
		"info": "Kuppeln, Basar und Janitscharen mit Krummsäbel. Heimat ist die Wüste.",
		"m": ["Mehmet", "Ahmet", "Mustafa", "İbrahim", "Yusuf", "Hasan", "Hüseyin", "Osman", "Murat", "Emre", "Kerem", "Halil"],
		"f": ["Ayşe", "Fatma", "Zeynep", "Elif", "Emine", "Hatice", "Leyla", "Meryem", "Defne", "Nur"],
		"doerfer": ["Akpınar", "Karasu", "Yeşilova", "Gülbahçe", "Taşköprü", "Kızıltepe", "Altınkum", "Çınarlı", "Göktepe", "Bağlarbaşı", "Demirkapı", "Kuyubaşı"],
		"burgen": ["Topkale", "Karahisar", "Akhisar", "Demirhisar", "Yenihisar", "Taşhisar"],
		"herrscher": "Sultan Cihan", "vorsteher": "Vorsteher",
		"kampf": {"soldat": "Janitschar", "ritter": "Aga", "berittener": "Sipahi", "verbuendeter": "Janitschar", "speertraeger": "Speerträger", "bogenschuetze": "Bogenschütze"},
		"reiter": 2,   # Reiter je Heer (sonst 1)
		"werte": {"schutz": 1.1, "schaden": 1.0, "tempo": 1.1, "ausdauer": 0.75},
		"plus": ["Leicht und schnell: 10 % schneller", "Ausdauernd: Sprinten kostet 25 % weniger Kraft", "Doppelt so viele Reiter im Heer"],
		"minus": ["Leichte Rüstung: 10 % mehr Schaden"],
		"raenge": [["Bürger", 0, 0, 0], ["Janitschar", 40, 5, 0], ["Onbaşı", 120, 9, 2], ["Yüzbaşı", 260, 15, 5], ["Aga", 480, 24, 8], ["Pascha", 850, 40, 12], ["Sultan", 1500, 80, 16]],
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
	if not V.has(v) or kind == "waffenmeister": return   # übt mit Holzschwert
	if V[v]["kampf"].has(kind) and not String(sp.get("nm", "")) in ["Feldwache", "Karrenwache"]: sp["nm"] = V[v]["kampf"][kind]
	if v == "rom":
		if sp.get("shields", [""]) != [""] and not sp.get("horse", false): sp["shields"] = ["scutum"]
		if kind in ["soldat", "verbuendeter"] and sp.get("arms", []) != ["bow"] and sp.get("arms", []) != ["spear"]: sp["arms"] = ["sword", "sword", "spear"]
		elif kind == "ritter": sp["arms"] = ["sword"]
	elif v == "osm":
		if sp.get("shields", [""]) != [""]: sp["shields"] = ["kalkan"] if kind != "soldat" else ["kalkan", "kalkan", ""]
		if sp.get("arms", []) != ["bow"] and sp.get("arms", []) != ["spear"]: sp["arms"] = ["saebel", "saebel", "saebel", "spear"] if kind != "ritter" else ["saebel"]

# ---------- Häuser (vox_house.gd fragt hier nach, läuft im Hintergrund-Faden: nur feste Daten) ----------
static func haus(v: String, r: RandomNumberGenerator) -> Dictionary:
	if v == "rom":
		return {"putz": [Color(0.90, 0.86, 0.77), Color(0.88, 0.80, 0.66), Color(0.86, 0.78, 0.70)][r.randi() % 3], "stein": Color(0.79, 0.75, 0.67), "holz": Color(0.82, 0.78, 0.70),
			"laden": [Color(0.50, 0.17, 0.13), Color(0.24, 0.34, 0.42), Color(0.38, 0.27, 0.17)][r.randi() % 3], "sockel": [Color(0.58, 0.19, 0.14), Color(0.66, 0.40, 0.18)][r.randi() % 2],
			"dach": ["ziegel", [Color(0.70, 0.33, 0.21), Color(0.66, 0.30, 0.20), Color(0.73, 0.38, 0.25)][r.randi() % 3], 0.14]}
	if v == "osm":   # Lehmputz und Kalk, Flachdach mit Brüstung, viele mit Kuppel ("dach": Kuppelfarbe)
		return {"putz": [Color(0.93, 0.89, 0.80), Color(0.88, 0.76, 0.57), Color(0.83, 0.68, 0.49), Color(0.90, 0.82, 0.68)][r.randi() % 4], "stein": Color(0.78, 0.67, 0.49), "holz": Color(0.66, 0.47, 0.30),
			"laden": [Color(0.16, 0.58, 0.60), Color(0.24, 0.46, 0.66), Color(0.58, 0.40, 0.26)][r.randi() % 3], "sockel": [Color(0.74, 0.60, 0.42), Color(0.18, 0.56, 0.58)][int(r.randf() < 0.35)],
			"dach": ["kuppel", [Color(0.22, 0.66, 0.66), Color(0.56, 0.64, 0.68), Color(0.91, 0.88, 0.81)][r.randi() % 3], 0.0], "flach": true, "kuppel": r.randf() < 0.6}
	return {}

## Volk mit Flachdächern (keine Eiszapfen an der Traufe)
static func flach(v: String) -> bool: return v == "osm"

## Flachdach mit Brüstung und Zinnen, darauf die Kuppel mit goldener Spitze (vox_house.gd, statt Giebel und Satteldach)
static func flachdach(wuerfel: Dictionary, r: RandomNumberGenerator, NX: int, NZ: int, top: int, vh: Dictionary) -> void:
	var putz: Color = vh["putz"]; var kc: Color = vh["dach"][1]
	for i in range(-1, NX + 1):
		for k in range(-1, NZ + 1):
			var j1 := 1.0 + r.randf_range(-0.04, 0.04); var c := Color(putz.r * j1, putz.g * j1, putz.b * j1)
			var rand := i == -1 or k == -1 or i == NX or k == NZ
			wuerfel[Vector3i(i, top, k)] = (vh["holz"] as Color) if rand and (i + k) % 3 == 0 else c.darkened(0.06)   # Balkenköpfe
			if rand:
				wuerfel[Vector3i(i, top + 1, k)] = c; wuerfel[Vector3i(i, top + 2, k)] = c.darkened(0.08)
				if (i + k + 2) % 4 < 2: wuerfel[Vector3i(i, top + 3, k)] = c
	if not vh["kuppel"]: return
	var R := mini(NX, NZ) / 2.0 - 3.0; var m := Vector2(NX / 2.0, NZ / 2.0)
	for i in NX:
		for k in NZ:
			var d := Vector2(i + 0.5, k + 0.5).distance_to(m)
			if d > R + 0.6: continue
			for j in 3: wuerfel[Vector3i(i, top + 1 + j, k)] = putz.lightened(0.05) if j < 2 else kc.darkened(0.2)   # Trommel mit Farbband
			var hk := sqrt(maxf(0.0, R * R - d * d))
			for j in int(ceilf(hk)): wuerfel[Vector3i(i, top + 4 + j, k)] = kc.darkened(0.07 if j % 2 == 0 else 0.0)
	for a in 2:
		for b in 2:
			for j in 1 if R < 6.0 else 3: wuerfel[Vector3i(int(m.x) - 1 + a, top + 4 + int(R) + j, int(m.y) - 1 + b)] = Color(0.88, 0.70, 0.26)

## Säulenvordach vor der Eingangsseite (nur Optik, 0,75 m tief)
static func vordach(v: String, wuerfel: Dictionary, r: RandomNumberGenerator, NX: int, NZ: int, dach: Color, top := 13) -> void:
	if v == "osm":
		var tuch: Color = [Color(0.72, 0.16, 0.14), Color(0.10, 0.45, 0.47), Color(0.85, 0.58, 0.18)][r.randi() % 3]; var hz := Color(0.58, 0.39, 0.24)
		for i in range(0, 8):   # gestreiftes Sonnentuch über der Tür
			for k in range(NZ, NZ + 5): wuerfel[Vector3i(i, 11 if k < NZ + 2 else 10, k)] = tuch if (i / 2) % 2 == 0 else Color(0.93, 0.90, 0.82)
			if (i / 2) % 2 == 0: wuerfel[Vector3i(i, 9, NZ + 4)] = tuch.darkened(0.1)
		if top >= 26:   # Holzerker mit Gitterfenstern im Obergeschoss
			for i in range(NX - 8, NX):
				for k in range(NZ, NZ + 4):
					for j in range(13, 26):
						var rand := i == NX - 8 or i == NX - 1 or k == NZ + 3
						if not rand and j != 13 and j != 25: continue
						var c := hz.lightened(0.08) if j in [13, 17, 24, 25] or (k == NZ + 3 and (i == NX - 8 or i == NX - 1)) else (hz.lightened(0.22) if (i + j + k) % 2 == 0 else hz.darkened(0.45))
						wuerfel[Vector3i(i, j, k)] = c
			for i in [NX - 7, NX - 2]:   # Streben zur Wand
				for q in 3: wuerfel[Vector3i(i, 12 - q, NZ + 2 - q)] = hz
		return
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
	if v == "osm": return Color(0.84, 0.73, 0.54) if art == "stein" else Color(0.20, 0.62, 0.62)
	return c

# ---------- Hauptbau der Burg ----------
static func hauptbau(v: String, w: float, H: float, col: Color, door_y: float) -> Node3D:
	if v == "rom": return _tempel(w, col, door_y)
	if v == "osm": return _palast(w, col, door_y)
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

## Kuppel aus 0,25-m-Scheiben mit goldener Spitze
static func _kuppel(n: Node3D, p: Vector3, R: float, m: Material) -> void:
	var C := load("res://scripts/castle.gd"); var gold := _farbe(Color(0.88, 0.70, 0.26)); var dunkel := _farbe((m as StandardMaterial3D).albedo_color.darkened(0.08))
	for i in int(R / 0.25):
		var c: MeshInstance3D = C._cyl(sqrt(R * R - pow(i * 0.25, 2.0)), 0.25, "wall", p + Vector3(0, i * 0.25 + 0.125, 0)); c.material_override = m if i % 2 == 0 else dunkel; n.add_child(c)
	for e in [[0.5, 0.25, 0.1], [0.25, 0.75, 0.5]] if R > 2.0 else [[0.25, 0.5, 0.25]]:
		var b: MeshInstance3D = C._box(Vector3(e[0], e[1], e[0]), "wall", p + Vector3(0, R + e[2], 0)); b.material_override = gold; n.add_child(b)

## Palast des Sultans: Saal mit großer Kuppel, vier kleine Kuppeln, Bogengang mit Freitreppe, zwei gedrungene Türme
static func _palast(w: float, col: Color, door_y: float) -> Node3D:
	var C := load("res://scripts/castle.gd"); var n := Node3D.new(); n.set_meta("novox", true)
	var kalk := _farbe(Color(0.93, 0.90, 0.82)); var sand := _farbe(Color(0.84, 0.73, 0.54)); var tuerkis := _farbe(Color(0.22, 0.66, 0.66)); var gold := _farbe(Color(0.86, 0.68, 0.26)); var blau := _farbe(Color(0.16, 0.30, 0.50)); var dunkel := _farbe(Color(0.10, 0.13, 0.17))
	var box := func(sz: Vector3, m: Material, p: Vector3) -> void:
		var b: MeshInstance3D = C._box(sz, "wall", p); b.material_override = m; n.add_child(b)
	var rohr := func(r: float, hh: float, m: Material, p: Vector3, oben := -1.0) -> void:
		var c: MeshInstance3D = C._cyl(r, hh, "wall", p + Vector3(0, hh * 0.5, 0), oben); c.material_override = m; n.add_child(c)
	var y0 := door_y + 1.0; var hh := 6.5; var b := w + 1.0; var t := w + 2.0; var tz := t - 3.0; var mz := -1.5   # Podest, Saalhöhe, Breite, Tiefe, Saaltiefe, Saalmitte
	box.call(Vector3(b + 1.0, y0 + 4.0, t + 1.0), sand, Vector3(0, (y0 - 4.0) * 0.5, 0))
	for i in 4: box.call(Vector3(b * 0.55, 4.0, 0.5), kalk, Vector3(0, y0 - 0.25 * (i + 1) - 2.0, t * 0.5 + 0.75 + i * 0.4))
	box.call(Vector3(b - 1.0, hh, tz), kalk, Vector3(0, y0 + hh * 0.5, mz))
	for e in [[0.5, 1.0, sand], [1.25, 0.5, tuerkis], [hh - 1.0, 0.75, tuerkis], [hh - 0.5, 0.25, gold], [hh + 0.25, 0.5, sand]]:   # Sockel, Kachelbänder, Gesims
		box.call(Vector3(b - 0.7, e[1], tz + 0.3), e[2], Vector3(0, y0 + e[0], mz))
	for s in [-1.0, 1.0]:   # Fenster an den Seiten: türkiser Rahmen, dunkles Glas, Bogen
		for i in 3:
			var z: float = mz + (i - 1) * tz * 0.3
			box.call(Vector3(0.5, 2.75, 1.5), blau, Vector3(s * (b * 0.5 - 0.5), y0 + 3.4, z)); box.call(Vector3(0.6, 2.0, 1.0), dunkel, Vector3(s * (b * 0.5 - 0.5), y0 + 3.2, z)); box.call(Vector3(0.6, 0.25, 0.5), dunkel, Vector3(s * (b * 0.5 - 0.5), y0 + 4.3, z))
	var fz := mz + tz * 0.5   # Vorderwand
	box.call(Vector3(3.0, 4.5, 0.4), blau, Vector3(0, y0 + 2.25, fz + 0.1)); box.call(Vector3(2.0, 3.0, 0.6), dunkel, Vector3(0, y0 + 1.5, fz + 0.1)); box.call(Vector3(1.0, 0.75, 0.6), dunkel, Vector3(0, y0 + 3.35, fz + 0.1)); box.call(Vector3(3.0, 0.25, 0.6), gold, Vector3(0, y0 + 4.6, fz + 0.1))
	# Bogengang vor dem Saal: Säulen, gestufte Bögen, drei kleine Kuppeln
	var pz := t * 0.5 - 0.6; var br := (b - 3.0) / 4.0
	for i in 5:
		var x := -(b - 3.0) * 0.5 + i * br
		rohr.call(0.3, 3.75, kalk, Vector3(x, y0, pz)); box.call(Vector3(0.75, 0.25, 0.75), gold, Vector3(x, y0 + 3.6, pz))
		if i < 4:
			for s in [-1.0, 1.0]: box.call(Vector3(0.5, 0.5, 0.6), sand, Vector3(x + br * 0.5 + s * (br * 0.5 - 0.45), y0 + 3.75, pz))
	box.call(Vector3(b - 2.0, 1.0, 0.75), sand, Vector3(0, y0 + 4.4, pz)); box.call(Vector3(b - 2.0, 0.5, pz - fz + 0.5), kalk, Vector3(0, y0 + 4.75, (pz + fz) * 0.5)); box.call(Vector3(b - 1.9, 0.25, 0.85), tuerkis, Vector3(0, y0 + 4.5, pz))
	for i in 3: _kuppel(n, Vector3((i - 1) * (b - 3.0) * 0.33, y0 + 5.0, (pz + fz) * 0.5), 1.0, tuerkis)
	# Dach: Trommel mit Fenstern, große Kuppel, vier kleine an den Ecken
	var R := minf(b - 1.0, tz) * 0.36; var yd := y0 + hh + 0.5
	rohr.call(R + 0.25, 1.75, kalk, Vector3(0, yd, mz)); rohr.call(R + 0.35, 0.25, gold, Vector3(0, yd + 1.5, mz))
	for i in 12: box.call(Vector3(0.5, 0.75, 0.5), dunkel, Vector3(cos(i * TAU / 12.0) * (R + 0.15), yd + 0.8, mz + sin(i * TAU / 12.0) * (R + 0.15)))
	_kuppel(n, Vector3(0, yd + 1.75, mz), R, tuerkis)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var q := Vector3(sx * (b * 0.5 - 1.6), yd, mz + sz * (tz * 0.5 - 1.1)); rohr.call(1.0, 0.5, kalk, q); _kuppel(n, q + Vector3(0, 0.5, 0), 0.9, tuerkis)
		# Wachturm an der Vorderecke: Schaft, Umgang, spitzes Dach
		var tp := Vector3(sx * (b * 0.5 - 0.6), y0 - 1.0, fz + 0.3)
		rohr.call(1.3, 8.5, kalk, tp); rohr.call(1.35, 0.25, tuerkis, tp + Vector3(0, 6.75, 0)); rohr.call(1.6, 0.5, sand, tp + Vector3(0, 8.5, 0)); rohr.call(1.1, 1.75, kalk, tp + Vector3(0, 9.0, 0))
		for i in 4: box.call(Vector3(0.5, 0.75, 0.5), dunkel, tp + Vector3(cos(i * TAU / 4.0) * 1.0, 9.8, sin(i * TAU / 4.0) * 1.0))
		rohr.call(1.5, 0.25, gold, tp + Vector3(0, 10.75, 0)); rohr.call(1.45, 1.75, tuerkis, tp + Vector3(0, 11.0, 0), 0.2); box.call(Vector3(0.25, 0.5, 0.25), gold, tp + Vector3(0, 12.9, 0))
		var ba: Node3D = C.banner(col, 1.2, 3.0); ba.position = Vector3(sx * 2.6, y0 + 4.6, fz + 0.35); n.add_child(ba)
	var f: Node3D = C.flag(col, 3.5); f.position = Vector3(0, yd + 1.75 + R + 0.8, mz); n.add_child(f)
	return n

# ---------- Dorfplatz ----------
## Brunnenhaus über dem Dorfbrunnen (realm._make_village); null = Volk ohne
static func brunnenhaus(v: String) -> Node3D:
	if v != "osm": return null
	var C := load("res://scripts/castle.gd"); var n := Node3D.new(); n.set_meta("novox", true)
	var kalk := _farbe(Color(0.93, 0.90, 0.82)); var tuerkis := _farbe(Color(0.22, 0.66, 0.66)); var sand := _farbe(Color(0.84, 0.73, 0.54))
	var box := func(sz: Vector3, m: Material, p: Vector3) -> void:
		var b: MeshInstance3D = C._box(sz, "wall", p); b.material_override = m; n.add_child(b)
	for x in [-1.375, 1.375]:
		for z in [-1.375, 1.375]: box.call(Vector3(0.25, 3.75, 0.25), kalk, Vector3(x, 1.125, z)); box.call(Vector3(0.5, 0.25, 0.5), sand, Vector3(x, 2.875, z))
	box.call(Vector3(3.5, 0.25, 3.5), kalk, Vector3(0, 3.125, 0)); box.call(Vector3(3.75, 0.25, 3.75), tuerkis, Vector3(0, 3.375, 0))
	_kuppel(n, Vector3(0, 3.5, 0), 1.4, tuerkis)
	return n

## Basarstand mit gestreiftem Dach, Gewürzen und Teppich; null = Stand wie bisher
static func stand(v: String, r: RandomNumberGenerator) -> Node3D:
	if v != "osm": return null
	var C := load("res://scripts/castle.gd"); var n := Node3D.new(); n.set_meta("novox", true)
	var tuch: Color = [Color(0.74, 0.16, 0.14), Color(0.10, 0.46, 0.48), Color(0.86, 0.58, 0.16), Color(0.45, 0.18, 0.42)][r.randi() % 4]; var hz := Color(0.60, 0.42, 0.27)
	var box := func(sz: Vector3, c: Color, p: Vector3) -> void:
		var b: MeshInstance3D = C._box(sz, "wall", p); b.material_override = _farbe(c); n.add_child(b)
	for x in [-0.875, 0.875]:
		for z in [-0.375, 0.375]: box.call(Vector3(0.25, 2.75, 0.25), hz, Vector3(x, 0.875, z))
	box.call(Vector3(1.5, 0.75, 0.75), hz.lightened(0.1), Vector3(0, 0.375, 0)); box.call(Vector3(1.5, 0.5, 0.25), Color(0.60, 0.14, 0.13), Vector3(0, 0.375, 0.5)); box.call(Vector3(1.0, 0.25, 0.25), Color(0.86, 0.68, 0.26), Vector3(0, 0.375, 0.5))   # Tresen mit Teppich
	for i in 6: box.call(Vector3(0.25, 0.25, 0.5), [Color(0.86, 0.50, 0.10), Color(0.72, 0.18, 0.10), Color(0.90, 0.76, 0.22), Color(0.36, 0.50, 0.20), Color(0.52, 0.30, 0.16), Color(0.92, 0.88, 0.78)][i], Vector3(-0.625 + i * 0.25, 0.875, 0.125))   # Gewürze
	for i in 9:   # Tuchdach, vorn tiefer
		var c := tuch if i % 2 == 0 else Color(0.94, 0.91, 0.83); var x := -1.0 + i * 0.25
		box.call(Vector3(0.25, 0.25, 0.75), c, Vector3(x, 2.375, -0.375)); box.call(Vector3(0.25, 0.25, 0.75), c, Vector3(x, 2.125, 0.375))
		if i % 2 == 0: box.call(Vector3(0.25, 0.25, 0.25), c.darkened(0.1), Vector3(x, 1.875, 0.625))
	return n

# ---------- Kleidung der Würfelfiguren (vox_char.gd _outfit) ----------
static func tracht(o: Dictionary, p: Dictionary, st: Dictionary, r: RandomNumberGenerator) -> void:
	var vk := String(p.get("volk", ""))
	if vk == "osm": _tracht_osm(o, p, st, r); return
	if vk != "rom": return
	var rolle := String(p.get("rolle", "bauer")); var frau: bool = String(p.get("pk", "")) == "Queen" or o.get("female", false); var haut: Color = o["skin"]
	for k in ["vest", "apron", "skirt", "robe", "trim", "tabard", "mask", "cape"]: o[k] = null
	o["hat"] = "stroh" if st.get("hat", false) else ""; o["helm"] = ""; o["armor"] = ""; o["ears"] = false; o["boot"] = Color(0.42, 0.27, 0.15); o["pants"] = haut; o["sleeve"] = false
	var rot := Color(0.60, 0.12, 0.10)
	if not frau and r.randf() < 0.8: o["beard"] = false   # Römer meist glatt rasiert
	if rolle in ["wache", "ritter", "ritter_platte"]:
		o["shirt"] = rot; o["skirt"] = rot; o["skirt_y"] = 6; o["armor"] = "segment"; o["helm"] = "galea"; o["beard"] = false
		o["kamm"] = "quer" if rolle != "wache" else ("laengs" if r.randf() < 0.75 else "")
		if rolle != "wache": o["cape"] = Color(0.55, 0.09, 0.09)
		if p.has("rang"):   # eigene Laufbahn: Legionär ohne Busch, Optio Längsbusch, Zenturio Querbusch, Tribun + Umhang, Legat + Ehrenscheiben
			var rg := int(p["rang"])
			o["kamm"] = "" if rg <= 1 else ("laengs" if rg == 2 else "quer"); o["cape"] = Color(0.55, 0.09, 0.09) if rg >= 4 else null; o["orden"] = rg >= 5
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

static func _tracht_osm(o: Dictionary, p: Dictionary, st: Dictionary, r: RandomNumberGenerator) -> void:
	var rolle := String(p.get("rolle", "bauer")); var frau: bool = String(p.get("pk", "")) == "Queen" or o.get("female", false)
	for k in ["vest", "apron", "skirt", "robe", "trim", "tabard", "mask", "cape"]: o[k] = null
	o["hat"] = "stroh" if st.get("hat", false) else ""; o["helm"] = ""; o["armor"] = ""; o["ears"] = false; o["sleeve"] = true
	o["boot"] = Color(0.50, 0.20, 0.13); o["tallboot"] = false; o["skin"] = (o["skin"] as Color).lerp(Color(0.80, 0.58, 0.42), 0.4); o["hair"] = [Color(0.10, 0.08, 0.07), Color(0.20, 0.13, 0.09), Color(0.28, 0.18, 0.11)][r.randi() % 3]
	var weiss := Color(0.93, 0.90, 0.83); var tuerkis := Color(0.06, 0.42, 0.42); var gold := Color(0.86, 0.68, 0.26)
	if rolle == "wache":   # Janitschar: Rock, Schärpe, hohe weiße Filzmütze mit Nackentuch
		o["shirt"] = weiss; o["vest"] = tuerkis; o["coat"] = true; o["skirt"] = tuerkis.darkened(0.08); o["skirt_y"] = 4; o["pants"] = Color(0.66, 0.15, 0.13); o["belt"] = Color(0.74, 0.17, 0.14)
		o["helm"] = "boerk"; o["tallboot"] = true; o["beard"] = false; o["schnauz"] = r.randf() < 0.75
	elif rolle in ["ritter", "ritter_platte"]:   # Aga und Sipahi: Kettenhemd, roter Rock, Spitzhelm mit Turbanwulst
		o["shirt"] = Color(0.62, 0.13, 0.12); o["armor"] = "kette"; o["skirt"] = Color(0.62, 0.13, 0.12); o["skirt_y"] = 3; o["pants"] = weiss; o["belt"] = gold; o["helm"] = "spitzhelm"; o["tallboot"] = true
		o["beard"] = r.randf() < 0.5; o["schnauz"] = true; o["cape"] = tuerkis.darkened(0.1)
	elif rolle == "koenig":
		var sultan: bool = not p.get("vorsteher", false)
		o["robe"] = Color(0.55, 0.10, 0.12) if sultan else Color(0.22, 0.36, 0.30); o["trim"] = gold; o["hat"] = "turban_gross" if sultan else "turban"; o["beard"] = true
		if sultan: o["cape"] = tuerkis
		else: o["hair"] = Color(0.66, 0.65, 0.63)
	elif frau:
		o["robe"] = [Color(0.62, 0.20, 0.26), Color(0.12, 0.42, 0.46), Color(0.80, 0.55, 0.22), Color(0.36, 0.26, 0.48)][r.randi() % 4]; o["trim"] = gold; o["hairst"] = "zopf"
		if o["hat"] == "" and r.randf() < 0.6: o["hat"] = "kapuze"; o["hoodc"] = [weiss, Color(0.86, 0.62, 0.40), Color(0.60, 0.72, 0.72)][r.randi() % 3]
	else:   # Kaftan oder Weste, Turban oder Kappe
		var c: Color = [Color(0.72, 0.52, 0.28), Color(0.52, 0.20, 0.17), Color(0.16, 0.38, 0.42), Color(0.42, 0.46, 0.28), Color(0.40, 0.28, 0.44)][r.randi() % 5]
		o["shirt"] = weiss.darkened(0.04); o["vest"] = c; o["pants"] = [weiss.darkened(0.08), Color(0.46, 0.36, 0.26), Color(0.24, 0.30, 0.38)][r.randi() % 3]; o["belt"] = [Color(0.74, 0.17, 0.14), gold, Color(0.10, 0.45, 0.47)][r.randi() % 3]
		if r.randf() < 0.55: o["skirt"] = c.darkened(0.05); o["skirt_y"] = 4; o["coat"] = true
		if o["hat"] == "": o["hat"] = "turban" if r.randf() < 0.6 else "kappe"
		o["turbanc"] = [weiss, Color(0.86, 0.70, 0.42), Color(0.66, 0.20, 0.16)][r.randi() % 3]; o["schnauz"] = r.randf() < 0.5
	if p.has("rang") and rolle in ["wache", "ritter"]:   # eigene Laufbahn: Onbaşı goldene Schärpe, Yüzbaşı ohne Umhang, Aga mit, Pascha + Ehrenscheiben
		var rg := int(p["rang"])
		if rg >= 2: o["belt"] = gold
		if rolle == "ritter": o["cape"] = tuerkis.darkened(0.1) if rg >= 4 else null
		o["orden"] = rg >= 5

