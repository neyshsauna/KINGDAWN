extends RefCounted
## Modelle für schwere Belagerungsgeräte: Belagerungsturm, Blide (Gegengewicht-Trebuchet), Kanone.
## Gleicher Stil wie siegeworks.ram_model / siege.catapult: einfache Kästen + Zylinder über norse.gd (Materialien geteilt).
## Vorne = -Z (wie der Kopf des Rammbocks). Animierbare Kinder: "Rad0".."RadN" (find_children("Rad*"), rotation.x rollt), "Bruecke", "Arm", "Rohr".

const LEDER := Color(0.55, 0.37, 0.22)     # nasse Tierhäute gegen Brandpfeile
const SEIL := Color(0.72, 0.62, 0.44)
const BRONZE := Color(0.74, 0.52, 0.26)

## Rad als eigener Knoten "Rad0", "Rad1", ... (Achse = X; Geschwister brauchen eindeutige Namen → find_children("Rad*")). Speichen etwas breiter als die Scheibe, damit man das Drehen sieht.
static func _rad(N, parent: Node3D, pos: Vector3, r: float, w: float) -> Node3D:
	var rad := Node3D.new(); rad.name = "Rad%d" % parent.get_children().filter(func(c): return String(c.name).begins_with("Rad")).size(); rad.position = pos; parent.add_child(rad)
	rad.add_child(N._cyl(r, w, "dark", Vector3.ZERO, Vector3(0, 0, PI / 2), 12))
	rad.add_child(N._cyl(r * 0.25, w + 0.12, "iron", Vector3.ZERO, Vector3(0, 0, PI / 2), 8))   # Nabe
	for k in 2: rad.add_child(N._box(Vector3(w + 0.06, r * 1.9, 0.1), "wood", Vector3.ZERO, Vector3(k * PI / 2, 0, 0)))
	return rad

static func _farbe(mi: MeshInstance3D, col: Color) -> MeshInstance3D:
	mi.material_override = load("res://scripts/norse.gd")._flat(col)
	return mi

## Belagerungsturm (~3,2 m breit, ~9 m hoch) auf 4 Rädern. Oben vorne Fallbrücke "Bruecke":
## Gelenk unten an der Vorderkante, steht senkrecht (rotation.x = 0); rotation.x = -PI/2 legt sie nach vorne (-Z) ab.
static func tower_model() -> Node3D:
	var N := load("res://scripts/norse.gd")
	var n := Node3D.new()
	var W := 3.2; var h := W * 0.5; var deck := 7.0; var top := 8.4
	# Fahrgestell + Räder
	for x in [-h + 0.2, h - 0.2]:
		n.add_child(N._box(Vector3(0.3, 0.3, W + 0.6), "dark", Vector3(x, 0.75, 0)))
		for z in [-1.1, 1.1]: _rad(N, n, Vector3(x * 1.13 + signf(x) * 0.2, 0.62, z), 0.62, 0.22)
	# Eckpfosten
	for x in [-h, h]:
		for z in [-h, h]: n.add_child(N._box(Vector3(0.3, top - 0.6, 0.3), "dark", Vector3(x, (top + 0.6) * 0.5, z)))
	# Bretterwände: Seiten + Rückseite bis oben, Front bis zum Kampfdeck (darüber die Brücke)
	var wh := top - 0.9
	for s in [-1.0, 1.0]: n.add_child(N._box(Vector3(0.14, wh, W), "wood", Vector3(s * h, 0.9 + wh * 0.5, 0)))
	n.add_child(N._box(Vector3(W, wh, 0.14), "wood", Vector3(0, 0.9 + wh * 0.5, h)))
	n.add_child(N._box(Vector3(W, deck - 0.9, 0.14), "wood", Vector3(0, 0.9 + (deck - 0.9) * 0.5, -h)))
	# Querbalken der Stockwerke (außen umlaufend, dunkel)
	for y in [3.0, 5.0, deck]:
		n.add_child(N._box(Vector3(W + 0.12, 0.22, 0.2), "dark", Vector3(0, y, -h - 0.06)))
		for s in [-1.0, 1.0]: n.add_child(N._box(Vector3(0.2, 0.22, W + 0.12), "dark", Vector3(s * (h + 0.06), y, 0)))
	# Häute vorne und seitlich
	n.add_child(_farbe(N._box(Vector3(2.5, 1.7, 0.06), "wood", Vector3(0, 4.0, -h - 0.12)), LEDER))
	n.add_child(_farbe(N._box(Vector3(2.5, 1.6, 0.06), "wood", Vector3(0, 2.0, -h - 0.12), Vector3(0, 0, 0.04)), LEDER.darkened(0.15)))
	for s in [-1.0, 1.0]: n.add_child(_farbe(N._box(Vector3(0.06, 1.7, 2.3), "wood", Vector3(s * (h + 0.12), 6.0, 0.1)), LEDER))
	# Schießscharten (dunkle Schlitze) seitlich
	for s in [-1.0, 1.0]: n.add_child(_farbe(N._box(Vector3(0.05, 0.7, 0.18), "wood", Vector3(s * (h + 0.1), 4.0, -0.6)), Color(0.08, 0.06, 0.05)))
	# Kampfdeck + Zinnen auf Seiten und Rückseite
	n.add_child(N._box(Vector3(W - 0.1, 0.18, W - 0.1), "dark", Vector3(0, deck + 0.1, 0)))
	for s in [-1.0, 1.0]:
		for z in [-1.1, 0.0, 1.1]: n.add_child(N._box(Vector3(0.3, 0.7, 0.6), "wood", Vector3(s * h, top + 0.35, z)))
	for x in [-1.1, 0.0, 1.1]: n.add_child(N._box(Vector3(0.6, 0.7, 0.3), "wood", Vector3(x, top + 0.35, h)))
	# Fallbrücke
	var br := Node3D.new(); br.name = "Bruecke"; br.position = Vector3(0, deck + 0.05, -h - 0.1); n.add_child(br)
	var BL := 2.6
	br.add_child(N._box(Vector3(W - 0.5, BL, 0.16), "wood", Vector3(0, BL * 0.5, 0)))
	for y in [0.4, BL - 0.4]: br.add_child(N._box(Vector3(W - 0.4, 0.16, 0.12), "dark", Vector3(0, y, -0.12)))
	for x in [-1.0, 1.0]: br.add_child(N._box(Vector3(0.12, BL - 0.3, 0.1), "iron", Vector3(x, BL * 0.5, -0.12)))   # Beschläge
	n.add_child(N._cyl(0.1, W, "iron", Vector3(0, deck + 0.05, -h - 0.1), Vector3(0, 0, PI / 2), 8))   # Scharnierachse
	return n

## Blide: A-Gestell ~5 m lang, Achse ~5 m hoch. "Arm" dreht um die Achse (rotation.x):
## 0.8 = gespannt (langes Ende hinten unten am Boden, Gewicht oben), ~-2.0 = abgeschossen (Wurf nach -Z).
## "Gewicht" und "Schlinge" hängen pendelnd am Arm; sie sind so gegengedreht, dass sie bei Ruhelage senkrecht hängen
## (beim Animieren rotation.x = -arm.rotation.x setzen, dann bleiben sie lotrecht).
static func trebuchet_model() -> Node3D:
	var N := load("res://scripts/norse.gd")
	var n := Node3D.new()
	var AY := 5.0; var fx := 0.95
	for s in [-1.0, 1.0]:
		var x: float = s * fx
		n.add_child(N._box(Vector3(0.3, 0.3, 5.2), "dark", Vector3(x, 0.15, 0)))
		for z in [-1.0, 1.0]:   # Beine des A
			n.add_child(N._box(Vector3(0.26, 5.25, 0.26), "wood", Vector3(x, AY * 0.5 + 0.05, z * 1.15), Vector3(-z * 0.45, 0, 0)))
		n.add_child(N._box(Vector3(0.2, 0.2, 2.6), "dark", Vector3(x, 2.2, 0)))   # Riegel im A
		n.add_child(N._box(Vector3(0.36, 0.4, 0.5), "dark", Vector3(x, AY, 0)))     # Lagerbock
	for z in [-2.4, 2.4]: n.add_child(N._box(Vector3(2.3, 0.26, 0.26), "dark", Vector3(0, 0.15, z)))
	n.add_child(N._cyl(0.1, 2.5, "iron", Vector3(0, AY, 0), Vector3(0, 0, PI / 2), 8))
	# Rinne für die Schlinge hinten am Boden
	n.add_child(N._box(Vector3(0.6, 0.1, 2.4), "wood", Vector3(0, 0.12, 4.0)))
	# Wurfarm: langes Ende +Z (6,6 m), kurzes Ende -Z (1,8 m)
	var arm := Node3D.new(); arm.name = "Arm"; arm.position = Vector3(0, AY, 0); n.add_child(arm)
	var L1 := 6.6; var L2 := 1.8
	arm.add_child(N._box(Vector3(0.34, 0.4, L2 + 1.0), "wood", Vector3(0, 0, -L2 * 0.5 + 0.5)))
	arm.add_child(N._box(Vector3(0.24, 0.28, L1), "wood", Vector3(0, 0, L1 * 0.5)))
	for z in [-0.4, 0.4, 2.0]: arm.add_child(N._box(Vector3(0.4, 0.46, 0.1), "iron", Vector3(0, 0, z)))
	arm.add_child(N._cyl(0.06, 0.4, "iron", Vector3(0, 0, L1 - 0.1), Vector3(0, 0, PI / 2), 6))   # Haken
	var rest := 0.8
	# Gegengewicht: Kiste voll Steine am kurzen Ende
	var gw := Node3D.new(); gw.name = "Gewicht"; gw.position = Vector3(0, 0, -L2); gw.rotation.x = -rest; arm.add_child(gw)
	for x in [-0.45, 0.45]: gw.add_child(N._box(Vector3(0.1, 0.9, 0.1), "iron", Vector3(x, -0.45, 0)))
	gw.add_child(N._box(Vector3(1.3, 1.1, 1.2), "dark", Vector3(0, -1.45, 0)))
	gw.add_child(N._box(Vector3(1.36, 0.12, 1.26), "iron", Vector3(0, -1.1, 0)))
	gw.add_child(N._box(Vector3(1.36, 0.12, 1.26), "iron", Vector3(0, -1.8, 0)))
	gw.add_child(N._box(Vector3(1.1, 0.25, 1.0), "stone", Vector3(0, -0.85, 0), Vector3(0.1, 0.3, 0)))
	n.add_child(N._cyl(0.08, 1.2, "iron", Vector3(0, AY, 0), Vector3(0, 0, PI / 2), 6))
	# Schlinge mit Stein am langen Ende
	var sl := Node3D.new(); sl.name = "Schlinge"; sl.position = Vector3(0, 0, L1); sl.rotation.x = -rest; arm.add_child(sl)
	sl.add_child(_farbe(N._box(Vector3(0.05, 0.05, 1.6), "wood", Vector3(0, -0.05, -0.8)), SEIL))
	var sp := SphereMesh.new(); sp.radius = 0.32; sp.height = 0.6; sp.radial_segments = 8; sp.rings = 5
	sl.add_child(N._mi(sp, "stone", Vector3(0, 0.0, -1.7)))
	sl.add_child(_farbe(N._box(Vector3(0.5, 0.1, 0.6), "wood", Vector3(0, -0.12, -1.7)), LEDER))   # Ledertasche
	arm.rotation.x = rest
	return n

## Bronzekanone (~1600) auf zweirädriger Lafette. "Rohr" dreht um die Schildzapfen (rotation.x hebt/senkt), Mündung nach -Z.
static func cannon_model() -> Node3D:
	var N := load("res://scripts/norse.gd")
	var n := Node3D.new()
	var AX := -0.4; var R := 0.68
	for s in [-1.0, 1.0]:
		_rad(N, n, Vector3(s * 0.78, R, AX), R, 0.14)
		# Lafettenwand: vorne an der Achse hoch, hinten (Lafettenschwanz) am Boden
		n.add_child(N._box(Vector3(0.14, 0.42, 2.9), "wood", Vector3(s * 0.32, 0.62, 0.75), Vector3(0.3, 0, 0)))
		n.add_child(N._box(Vector3(0.16, 0.1, 0.6), "iron", Vector3(s * 0.32, 0.95, -0.25), Vector3(0.3, 0, 0)))
	n.add_child(N._box(Vector3(1.7, 0.2, 0.22), "dark", Vector3(0, R, AX)))   # Achse
	for z in [0.3, 1.4]: n.add_child(N._box(Vector3(0.6, 0.16, 0.2), "dark", Vector3(0, 0.95 - (z - AX) * 0.3, z)))
	n.add_child(N._box(Vector3(0.5, 0.14, 0.4), "iron", Vector3(0, 0.12, 2.15)))   # Schwanzbeschlag
	var rohr := Node3D.new(); rohr.name = "Rohr"; rohr.position = Vector3(0, 1.08, -0.25); n.add_child(rohr)
	var bl: MeshInstance3D = N._cyl(0.2, 2.5, "wood", Vector3(0, 0, -0.75), Vector3(PI / 2, 0, 0), 12); rohr.add_child(_farbe(bl, BRONZE))
	(bl.mesh as CylinderMesh).top_radius = 0.24; (bl.mesh as CylinderMesh).bottom_radius = 0.17   # nach Drehung zeigt top nach +Z (Bodenstück)
	for z in [0.25, -0.6, -1.85]: rohr.add_child(_farbe(N._cyl(0.25, 0.1, "wood", Vector3(0, 0, z), Vector3(PI / 2, 0, 0), 12), BRONZE.darkened(0.15)))
	rohr.add_child(_farbe(N._cyl(0.22, 0.16, "wood", Vector3(0, 0, -2.0), Vector3(PI / 2, 0, 0), 12), BRONZE.darkened(0.1)))   # Mündungswulst
	rohr.add_child(_farbe(N._cyl(0.09, 0.03, "wood", Vector3(0, 0, -2.09), Vector3(PI / 2, 0, 0), 8), Color(0.05, 0.04, 0.03)))  # Bohrung
	var knauf := SphereMesh.new(); knauf.radius = 0.11; knauf.height = 0.22; knauf.radial_segments = 8; knauf.rings = 4
	rohr.add_child(_farbe(N._mi(knauf, "wood", Vector3(0, 0, 0.6)), BRONZE.darkened(0.15)))
	rohr.add_child(_farbe(N._cyl(0.07, 0.74, "wood", Vector3.ZERO, Vector3(0, 0, PI / 2), 8), BRONZE.darkened(0.15)))   # Schildzapfen
	rohr.rotation.x = 0.08
	return n
