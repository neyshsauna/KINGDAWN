extends Node3D
## Bauen (Original-Bauteile aus PD): Vorschau vor dem Spieler, R drehen, Linksklick setzen, Rechtsklick/Esc abbrechen.
## Bauteile mit Funktion: Lagerfeuer (Kochen), Werkbank, Schmelzofen (Rezepte freischalten), Truhe (Lager).

const Pieces := preload("res://scripts/pieces.gd")
## Baumenü-Kategorien (IDs wie im Original-PD; 54–56 = Wohnhäuser)
const CATS := [
	["Grundlagen", [2, 5, 14, 16, 18, 13, 17, 22]],
	["Bauernhof", [3, 20, 21, 26, 68, 69, 70]],
	["Gebäude", [67, 54, 55, 56, 19, 24, 30, 31, 32, 33, 9, 34]],
	["Verteidigung", [27, 28, 29, 4, 65, 66]],
	["Möbel & Hof", [40, 41, 42, 43, 44, 45, 35, 57, 61]],
	["Burg", [10, 11, 12, 15]],
	["Industrie", [8, 46, 47, 48, 49, 6, 7, 50, 51, 52, 53]],
	["Belagerung", [59, 58, 60, 62, 63, 64]],
]
## Bauteile, die eine Forschung brauchen (wie im Original)
const PIECE_NEED := {65: "mason", 58: "iron", 60: "mason", 62: "belag", 63: "belag", 64: "cannon", 56: "iron", 4: "iron", 10: "mason", 11: "mason", 12: "mason", 15: "mason", 8: "steam", 46: "saw", 47: "brickw",
	48: "steel", 49: "cannon", 6: "elec", 7: "elec", 50: "pump", 51: "efence", 52: "radar", 53: "solar"}
## Werke: alle 12 s aus dem Siedlungslager (Original indM/FWK)
const WORKS := {8: [{"ore": 2, "coal": 1}, {"ibar": 2}], 46: [{"wood": 2}, {"plank": 3}], 47: [{"stone": 2, "coal": 1}, {"brick": 4}],
	48: [{"ibar": 2, "coal": 2}, {"steel": 1}], 6: [{"coal": 1}, {}]}
var ALLOWED: Array = []
const DESC := {2: "Kochen, Licht, Wärme", 5: "schaltet Werkbank-Rezepte frei", 14: "Lager für Vorräte", 16: "Erz und Kohle schmelzen (12 s je Stück)",
	18: "Schlafen, hier wachst du auf", 13: "Licht", 17: "helles Licht", 22: "Trinkwasser (E)", 3: "Weizen, Karotten, Rüben, Kürbis anbauen",
	20: "Nutztiere halten", 21: "Weizen zu Mehl mahlen", 26: "Bienen machen alle 2 Minuten 1 Honig (höchstens 5) – E zum Ernten", 54: "kleines Wohnhaus, 2 Schlafplätze", 55: "Wohnhaus, 3 Schlafplätze",
	56: "Steinhaus, 4 Schlafplätze", 19: "großes Lager für die Siedlung", 24: "Treffpunkt, macht Siedler froh", 30: "hier schmiedest du wie an der Werkbank und reparierst zum Viertelpreis · dein Schmied macht hier doppelt so schnell Werkzeug für die Siedler",
	31: "Weber: Wolle → Tuch", 32: "Gerber: Fell → Leder", 33: "Schneider: Kleidung", 9: "E: Handel (kaufen und verkaufen in 5er-Bündeln)",
	27: "Wehrzaun 4 m", 28: "Tor im Zaun (E öffnet)", 29: "verletzt Gegner", 4: "schießt auf Feinde bis 26 m (Forschung Bogenschützen: 36 m, schneller), solange du einen Siedler als Wache hast",
	35: "Hof halten, Titel erlangen", 61: "Fundstücke ausstellen: Ruhm, Münzen, zufriedene Siedler – und jedes Stück erzählt etwas aus der Geschichte", 58: "rollt zum Burgtor und rammt es – mit einer Mannschaft (ab 2 Soldaten) oder wenn du dabei bist (≤ 9 m)",
	65: "direkt an dein Tor bauen: wirft Steine und heißes Wasser auf alles, was vor dem Tor steht – auch auf einen Rammbock",
	68: "pflanzt einen Apfelbaum: wächst in ~15 min heran, im Herbst reife Äpfel (E)",
	69: "pflanzt einen Birnbaum: wächst in ~15 min heran, im Herbst reife Birnen (E)",
	70: "pflanzt einen Kirschbaum: wächst in ~15 min heran, im Sommer reife Kirschen (E)",
	67: "dein eigenes Haus mit Bett (Aufwachpunkt) und Stellplätzen für Werkbank, Ofen, Truhe … – E öffnet: Ausbau über 8 Zeitalter",
	66: "1,3 m tiefe Grube (Spaten nötig): Angreifer werden langsamer, ein Rammbock kommt nicht hinüber",
	62: "rollt mit einer Mannschaft (ab 3) an die Mauer, lässt die Brücke herab – dein Trupp stürmt den Wehrgang",
	63: "Gegengewicht-Schleuder: wirft alle 12 s schwere Steine aufs Tor (−40), Reichweite 115 m, braucht Mannschaft oder dich",
	64: "schießt alle 9 s eine Kugel aufs Tor (−50), Reichweite 100 m · 1 Schwarzpulver pro Schuss",
	59: "an eine feindliche Burgmauer lehnen – hinauf auf den Wehrgang", 60: "wirft alle 7 s einen Stein aufs Tor (−24) oder auf die Wachen – mit Mannschaft oder wenn du dabei bist", 57: "begehbare Halle mit Thron, Wappenbannern und Feuerschalen – am Thron Hof halten", 34: "ein Ende ans Ufer, das andere ins Wasser – mit Marktstand kommt ein Handelsschiff"}
## Beschreibungen, die im Original fehlten (v3.31) – nur, was der Code auch tut
const DESC2 := {8: "Werk: alle 12 s aus dem Siedlungslager 2 Erz + 1 Kohle → 2 Eisenbarren", 46: "Werk: alle 12 s 2 Holz → 3 Bretter (aus dem Siedlungslager)",
	47: "Werk: alle 12 s 2 Stein + 1 Kohle → 4 Ziegel (aus dem Siedlungslager)", 48: "Werk: alle 12 s 2 Eisenbarren + 2 Kohle → 1 Stahl (aus dem Siedlungslager)",
	6: "verbrennt Kohle aus dem Lager und liefert Strom im Umkreis von 22 m", 7: "Straßenlampe: leuchtet nachts, macht Siedler zufriedener (braucht Strom)",
	49: "schießt von selbst auf Feinde bis 32 m", 50: "mit Strom wachsen Felder im Umkreis von 25 m deutlich schneller",
	51: "mit Strom bekommen Feinde am Draht Stromstöße · Zäune leiten den Strom weiter", 52: "markiert Feinde bis 120 m und meldet Angriffe früher (braucht Strom)",
	53: "Strom ohne Kohle, aber nur bei Tag (22 m Umkreis)", 10: "4 m hohe Steinmauer, oben begehbar (Burgtreppe), hält 5 Treffer",
	11: "Tor in der Burgmauer – E öffnet und schließt", 12: "massiver Rundturm, hält 5 Treffer", 15: "führt auf den Wehrgang der Burgmauer",
	40: "Einrichtung: macht Siedler zufriedener", 41: "Einrichtung: macht Siedler zufriedener", 42: "Einrichtung: macht Siedler zufriedener",
	43: "Einrichtung: macht Siedler zufriedener", 44: "Einrichtung: macht Siedler zufriedener", 45: "Einrichtung: macht Siedler zufriedener"}

## Freischaltung nach Siedlungsstufe (Original STGU vereinfacht) – wird von settlers.gd gesetzt
var stage := 0
const NEED_STAGE := {24: 2, 30: 2, 31: 1, 32: 1, 33: 2, 9: 1, 21: 1, 4: 1, 35: 1, 56: 2, 19: 0, 57: 3, 58: 1, 60: 2, 61: 1, 62: 2, 63: 2, 64: 2}
const USE_R := 3.2                   # so nah muss man an Werkbank/Ofen/Feuer stehen

var PD: Array = []
var placed: Array = []               # {id, pos, rot, node, store, start}
var world
var ghost: Node3D
var ghost_id := -1
var ghost_rot := 0.0
var ghost_ok := false
var _gm_ok: StandardMaterial3D
var _gm_bad: StandardMaterial3D

func _ready() -> void:
	PD = JSON.parse_string(FileAccess.get_file_as_string("res://data/original_bauteile.json"))
	# Wohnhäuser (im Original eigenes Häuser-Menü) als Bauteile 54–56
	PD.append({"id": 54, "nm": "Hütte", "c": {"wood": 20, "stone": 6}, "w": 4.6, "h": 4, "d": 4.6})
	PD.append({"id": 55, "nm": "Wohnhaus", "c": {"wood": 32, "stone": 12}, "w": 4.6, "h": 4, "d": 6.6})
	PD.append({"id": 56, "nm": "Steinhaus", "c": {"stone": 45, "wood": 18}, "w": 6.6, "h": 5, "d": 6.6})
	PD.append({"id": 57, "nm": "Thronsaal", "c": {"stone": 120, "wood": 40, "cloth": 6, "ibar": 4}, "w": 6.6, "h": 6, "d": 12.6})
	# Belagerungsgeräte (nur vor feindlichen Burgen, siegeworks.gd)
	PD.append({"id": 58, "nm": "Rammbock", "c": {"wood": 30, "ibar": 2}, "w": 2.4, "h": 3, "d": 4.4})
	PD.append({"id": 59, "nm": "Sturmleiter", "c": {"wood": 10}, "w": 1.0, "h": 1, "d": 1.0})
	PD.append({"id": 60, "nm": "Katapult", "c": {"wood": 40, "stone": 10, "fiber": 8}, "w": 2.4, "h": 3, "d": 3.4})
	PD.append({"id": 61, "nm": "Museum", "c": {"stone": 60, "wood": 30, "glass": 4}, "w": 6.6, "h": 6, "d": 8.6})
	PD.append({"id": 62, "nm": "Belagerungsturm", "c": {"wood": 70, "hide": 8, "ibar": 4}, "w": 3.4, "h": 9, "d": 3.4})
	PD.append({"id": 63, "nm": "Blide", "c": {"wood": 80, "stone": 30, "fiber": 12}, "w": 3.2, "h": 6, "d": 5.6})
	PD.append({"id": 64, "nm": "Feldkanone", "c": {"ibar": 14, "wood": 20}, "w": 1.8, "h": 2, "d": 3.2})
	PD.append({"id": 65, "nm": "Pechnase", "c": {"wood": 20, "stone": 15, "ibar": 2}, "w": 2.6, "h": 4, "d": 1.6})
	PD.append({"id": 66, "nm": "Graben", "c": {"wood": 4}, "w": 4.0, "h": 0, "d": 2.7})
	PD.append({"id": 67, "nm": "Eigenheim", "c": {"wood": 15, "fiber": 6}, "w": 4.6, "h": 4, "d": 4.6})
	PD.append({"id": 68, "nm": "Apfelbaum", "c": {"apple": 2, "wood": 1}, "w": 1.2, "h": 3, "d": 1.2})
	PD.append({"id": 69, "nm": "Birnbaum", "c": {"pear": 2, "wood": 1}, "w": 1.2, "h": 3, "d": 1.2})
	PD.append({"id": 70, "nm": "Kirschbaum", "c": {"cherry": 4, "wood": 1}, "w": 1.2, "h": 3, "d": 1.2})
	for i in PD.size(): assert(int(PD[i]["id"]) == i, "Bauteil-Liste: Index muss der Nummer entsprechen")
	# Maße an die Kit-Häuser anpassen
	for id in [30, 31, 32, 33]: PD[id]["w"] = 4.6; PD[id]["d"] = 4.6
	PD[19]["w"] = 4.6; PD[19]["d"] = 6.6
	PD[24]["w"] = 6.6; PD[24]["d"] = 6.6
	PD[3]["c"] = {"wood": 2}
	PD[15]["h"] = 4.0   # Burgtreppe reicht bis auf den Wehrgang
	for c in CATS: ALLOWED.append_array(c[1])
	_gm_ok = _ghost_mat(Color(0.35, 1.0, 0.45, 0.45)); _gm_bad = _ghost_mat(Color(1.0, 0.3, 0.25, 0.45))

static func _ghost_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.no_depth_test = false
	return m

func pname(id: int) -> String: return String(PD[id]["nm"])
func desc(id: int) -> String: return DESC.get(id, DESC2.get(id, ""))
func _gate_near(pos: Vector3, r: float) -> Dictionary:
	for q in placed: if int(q["id"]) in [28, 11] and (q["pos"] as Vector3).distance_to(pos) < r: return q
	return {}

func locked(id: int) -> String:
	if PIECE_NEED.has(id) and world.research and not world.research.has(PIECE_NEED[id]):
		var t: Array = world.research.TECH.filter(func(x): return String(x[3]) == PIECE_NEED[id])
		return "braucht Forschung „%s“" % (String(t[0][0]) if not t.is_empty() else PIECE_NEED[id])
	if int(NEED_STAGE.get(id, 0)) > stage: return "ab Siedlungsstufe %d" % int(NEED_STAGE[id])
	return ""
func cost(id: int) -> Dictionary: return PD[id]["c"]

# ---------- Bauen ----------
func start(id: int) -> void:
	if not world.surv.owns("ham"): return world.toast("Zum Bauen brauchst du einen Hammer.")
	world.surv.auto_tool("ham")
	cancel()
	ghost_id = id
	ghost = Pieces.make(id)
	for c in ghost.find_children("*", "", true, false):
		if c is CPUParticles3D or c is Light3D: c.queue_free()
	add_child(ghost)
	world.toast("%s bauen: Linksklick setzen · R drehen · Rechtsklick abbrechen" % pname(id))

func cancel() -> void:
	if ghost: ghost.queue_free()
	ghost = null; ghost_id = -1

var _slow := 0.0
func _process(dt: float) -> void:
	_smelt(dt)
	_works(dt)
	_slow += dt
	if _slow > 1.0:
		_slow = 0.0
		for p in placed:
			if int(p["id"]) == 3: _field_show(p)
		_era_tick()
	for p in placed:
		if int(p["id"]) == 21:
			var f: Node3D = p["node"].get_node_or_null("Fluegel")
			if f: f.rotation.z += dt * 0.6
		elif int(p["id"]) == 52:
			var sd: Node3D = p["node"].get_node_or_null("Schuessel")
			if sd: sd.rotation.y += dt * 0.5
		elif int(p["id"]) == 8:
			var g: Node3D = p["node"].get_node_or_null("Zahnrad")
			if g: g.rotation.x += dt * 0.8
	# Feuer flackern lassen
	var t := Time.get_ticks_msec() / 1000.0
	for p in placed:
		var l: OmniLight3D = p["node"].get_node_or_null("Licht")
		if l: l.light_energy = (2.0 if p["id"] == 2 else 1.1) + 0.35 * sin(t * 13.0 + p["pos"].x) + 0.25 * sin(t * 7.3 + p["pos"].z)
	if ghost == null: return
	var pl = world.player
	var fwd := Basis(Vector3.UP, pl.yaw) * Vector3(0, 0, -1)
	var dd: float = PD[ghost_id]["d"]
	var pos: Vector3 = pl.global_position + fwd * (maxf(dd, PD[ghost_id]["w"]) * 0.5 + 1.3)
	pos.y = world.h(pos.x, pos.z) if ghost_id != 34 else world.WATER_H + 0.25
	ghost.position = pos; ghost.rotation.y = pl.yaw + ghost_rot
	var why := _check(ghost_id, pos)
	ghost_ok = why == ""
	for mi in ghost.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).material_override = _gm_ok if ghost_ok else _gm_bad
	world.ui.set_prompt(("Linksklick: %s setzen (%s)" % [pname(ghost_id), _cost_txt(cost(ghost_id))]) if ghost_ok else ("Hier nicht: " + why))

func _cost_txt(c: Dictionary) -> String:
	return ", ".join(c.keys().map(func(k): return "%d %s" % [int(c[k]), world.surv.NM.get(k, k)]))

## Darf hier gebaut werden? Leerer Text = ja
func _check(id: int, pos: Vector3) -> String:
	if id == 65 and _gate_near(pos, 3.5).is_empty(): return "nur direkt an einem Tor"
	if id == 66 and not world.surv.owns("spade"): return "dafür brauchst du einen Spaten"
	if id == 67 and placed.any(func(q): return int(q["id"]) == 67): return "du hast schon ein Eigenheim"
	if id in [58, 59, 60, 62, 63, 64] and world.siegeworks:
		var sw: String = world.siegeworks.check(id, pos)
		if sw != "": return sw
		if id == 59: return "" if world.surv.has_cost(cost(id)) else "es fehlt " + _cost_txt(cost(id))
	if id == 34:
		var fwd := Basis(Vector3.UP, world.player.yaw + ghost_rot) * Vector3(0, 0, -1)
		var near_end := pos - fwd * 3.5; var far_end := pos + fwd * 3.5
		if world.h(near_end.x, near_end.z) < world.WATER_H - 0.1: return "das Ufer-Ende muss an Land liegen"
		if world.h(far_end.x, far_end.z) > world.WATER_H - 0.5: return "das andere Ende muss ins tiefe Wasser"
		if not world.surv.has_cost(cost(id)): return "es fehlt " + _cost_txt(cost(id))
		return ""
	var r: float = maxf(PD[id]["w"], PD[id]["d"]) * 0.5
	if world.h(pos.x, pos.z) < world.WATER_H + 0.15: return "im Wasser"
	for o in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:   # auch die Ecken an Land (vorher nur die Mitte → Häuser bis ins Wasser)
		var q := Vector3(o.x * PD[id]["w"] * 0.5, 0, o.y * PD[id]["d"] * 0.5).rotated(Vector3.UP, world.player.yaw + ghost_rot)
		if world.h(pos.x + q.x, pos.z + q.z) < world.WATER_H + 0.05: return "zu nah am Wasser"
	var hs := []
	for o in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]: hs.append(world.h(pos.x + o.x, pos.z + o.y))
	var lim := 1.6 if (id in Pieces.OWN_COL or id in [58, 60, 62, 63, 64]) else (0.8 if id in [3, 20, 21, 22, 27, 28, 4] else 0.55)
	if hs.max() - hs.min() > lim: return "zu steil"
	var hp: Vector3 = world.HUT_POS; hp.y = pos.y
	if Vector2(pos.x - hp.x, pos.z - hp.z).length() < 4.2 + r: return "zu nah an der Hütte"
	for p in placed:
		if id == 65 and int(p["id"]) in [28, 11, 27, 10]: continue   # Pechnase sitzt direkt über dem Tor
		var pr: float = maxf(PD[p["id"]]["w"], PD[p["id"]]["d"]) * 0.5
		if Vector2(pos.x - p["pos"].x, pos.z - p["pos"].z).length() < r + pr + 0.2: return "zu nah an " + pname(p["id"])
	for tr in world.trees:
		if tr["alive"] and Vector2(pos.x - tr["t"].origin.x, pos.z - tr["t"].origin.z).length() < r + 0.7: return "Baum im Weg"
	var g := Vector2i(floori(pos.x / 4.0), floori(pos.z / 4.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for i in world.res_grid.get(g + Vector2i(dx, dz), []):
				var rr: Dictionary = world.res[i]
				if rr["alive"] and rr["kind"] == "fels" and Vector2(pos.x - rr["t"].origin.x, pos.z - rr["t"].origin.z).length() < r + 1.0: return "Felsen im Weg"
	if not world.surv.has_cost(cost(id)): return "es fehlt " + _cost_txt(cost(id))
	return ""

func try_place() -> void:
	if ghost == null: return
	if not ghost_ok: return world.toast(_check(ghost_id, ghost.position))
	var free: bool = world.skills.roll("bau")
	if not free: world.surv.pay(cost(ghost_id))
	world.surv.changed.emit()
	world.skills.gain("build")
	if levels(ghost_id): _level_site(ghost_id, ghost.position, ghost.rotation.y)
	if ghost_id == 66:   # Graben ausheben
		var gp: Vector3 = ghost.position
		world.apply_pad([gp.x, gp.z, 2.0, world.h(gp.x, gp.z) - 1.3, 1.4])
		ghost.position.y = world.h(gp.x, gp.z)
	if ghost_id == 65:   # Pechnase richtet sich nach dem Tor aus
		var gq: Dictionary = _gate_near(ghost.position, 3.5)
		ghost.position = gq["pos"]; ghost.rotation.y = gq["rot"]
	add(ghost_id, ghost.position, ghost.rotation.y)
	world.toast((pname(ghost_id) + " gebaut – Baumeister: ohne Kosten!") if free else (pname(ghost_id) + " gebaut."))
	world.surv.save_game()
	if not world.surv.has_cost(cost(ghost_id)): cancel()

func add(id: int, pos: Vector3, rot: float, store := {}, start := 0) -> Dictionary:
	var n := Pieces.make(id) if not (id in [54, 55, 56] and (store.has("fl") or store.has("st"))) else _house_node(id, store)
	if id == 67: n.free(); n = _eigen_node(store)
	if id in [68, 69, 70]: n.free(); n = world.orchard.make_tree(id, store)
	if id == 18 and store.get("roll", 0): n.free(); n = Pieces.bedroll()   # Schlafrolle im Wrack-Lager
	n.position = pos; n.rotation.y = rot; add_child(n)
	if world.vox and not (id in Pieces.OWN_COL): world.settle_parts(n)   # Würfelstil: kein Teil schwebt über einer tieferen Stufe
	if not (id in Pieces.OWN_COL): load("res://scripts/merge.gd").merge(n)
	if id in Pieces.OWN_COL:
		# Häuser: Boden auf die höchste Ecke heben, Fundament reicht in den Hang
		var top := pos.y
		var fw: float = PD[id]["w"]; var fd: float = PD[id]["d"]
		if id == 67: var e: Array = EIGEN_H.EIGEN[int(store.get("lv", 1)) - 1]; fw = e[0] + 0.6; fd = e[1] + 0.6
		for o in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var q := Vector3(o.x * fw * 0.45, 0, o.y * fd * 0.45).rotated(Vector3.UP, rot)
			top = maxf(top, world.h(pos.x + q.x, pos.z + q.z))
		n.position.y = top + 0.08
		world.clear_veg_rect(pos, rot, fw * 0.5 + 0.2, fd * 0.5 + 0.2)
		world.no_grass(pos, Vector2(fw * 0.5 + 0.3, fd * 0.5 + 0.3), rot)   # sonst wächst Gras durch den Hausboden (beim Abriss wieder frei)
		var dc := Vector3(-fw * 0.5 + 1.3, 0, fd * 0.5 + 1.0).rotated(Vector3.UP, rot)
		n.add_ramp(n.position.y - world.h(pos.x + dc.x, pos.z + dc.z))
		if world.vox:   # Bank, Fass, Holz vor dem Haus auf ebenen Boden (sonst schweben sie auf Höhe des Hausbodens)
			for c in n.get_children(): if c is Node3D and c.has_meta("aussen"): world.settle_aussen(c)
	elif not (id in Pieces.NO_COL):
		var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
		var w: float = PD[id]["w"]; var hh: float = PD[id]["h"]; var d: float = PD[id]["d"]
		bs.size = Vector3(w * 0.9, maxf(hh, 0.4), d * 0.9); cs.shape = bs; cs.position.y = maxf(hh, 0.4) * 0.5
		if id == 34: bs.size = Vector3(2.0, 0.2, 8.0); cs.position.y = 0.3
		if id == 10: bs.size = Vector3(w + 0.05, hh, d)   # Wehrgang ohne Lücken zwischen den Mauerstücken
		if id == 15:   # Treppe als Rampe (45°, Spieler schafft bis 50°) statt Klotz
			bs.size = Vector3(1.6, 0.3, 5.66); cs.position = Vector3(0, 2.0, 0); cs.rotation.x = PI / 4.0
		if id == 11:   # Burgtor: Pfeiler + Sturz fest, Torflügel als eigener Körper (öffnet mit E)
			bs.size = Vector3(4.0, 0.6, 1.4); cs.position.y = 4.3
			for x in [-1.55, 1.55]:
				var pc := CollisionShape3D.new(); var pb := BoxShape3D.new(); pb.size = Vector3(0.9, 4.6, 1.4); pc.shape = pb; pc.position = Vector3(x, 2.3, 0); body.add_child(pc)
			var tb := StaticBody3D.new(); tb.name = "TorKoerper"; var tc := CollisionShape3D.new(); var tbx := BoxShape3D.new()
			tbx.size = Vector3(2.2, 3.3, 0.3); tc.shape = tbx; tc.position.y = 1.65; tb.add_child(tc); n.add_child(tb)
		body.add_child(cs); n.add_child(body)
		if id == 28: body.name = "TorKoerper"
	if id == 34: n.position.y = world.WATER_H + 0.25
	if id == 57 and world.realm: world.realm.call_deferred("arms_banners")
	var p := {"id": id, "pos": pos, "rot": rot, "node": n, "store": store, "start": start, "grass_off": id in Pieces.OWN_COL}
	placed.append(p)
	if id == 3: _field_show(p)
	if id in [28, 11] and store.get("open", 0): _gate_set(p, true, true)
	if id in [58, 59, 60, 62, 63, 64] and world.siegeworks: world.siegeworks.placed(p)
	if id == 28 and store.get("fg", false): n.add_child(Pieces.portcullis())
	if id in SHOPS and shop_lv(p) > 0: _shop_deco(p)
	return p

# ---------- Felder ----------
const GROW := {"wheat": 300.0, "carrot": 240.0, "potato": 270.0, "pumpkin": 420.0}
const YIELD := {"wheat": {"wheat": 4, "fiber": 2}, "carrot": {"carrot": 4}, "potato": {"potato": 4}, "pumpkin": {"pumpkin": 2}}
const SEED_ORDER := ["wheat", "carrot", "potato", "pumpkin"]

func grow_time(c: String, pos = null) -> float:
	var g: float = GROW[c]
	if pos != null and world.defense and world.defense.pump_near(pos): g *= 0.6   # Pumpenhaus bewässert
	if world.seasons: g *= world.seasons.grow_factor()                            # Frühling schneller, Winter fast Stillstand
	if world.research.has("agri"): g *= 0.75
	if world.research.has("irrig"): g *= 0.7
	return g

func field_stage(p: Dictionary) -> int:
	var c: String = p["store"].get("c", "")
	if c == "": return 0
	var el: float = world.clock - float(p["store"].get("t", 0.0))
	return clampi(1 + int(3.0 * el / grow_time(c, p["pos"])), 1, 4)

func field_ripe(p: Dictionary) -> bool:
	var c: String = p["store"].get("c", "")
	return c != "" and world.clock - float(p["store"].get("t", 0.0)) >= grow_time(c, p["pos"])

## Ertrag bei der Ernte. Herbst +25 % auf die Frucht (Web); season = false: Vorschau beim Säen
func field_yield(c: String, season := true) -> Dictionary:
	var y: Dictionary = YIELD[c].duplicate()
	if world.research.has("agri"):
		for k in y: y[k] = int(y[k]) * 2
	if season and world.seasons and world.seasons.index() == 2: y[c] = roundi(int(y[c]) * 1.25)
	return y

func _field_show(p: Dictionary) -> void:
	var st := field_stage(p)
	if int(p.get("_st", -1)) == st: return
	p["_st"] = st
	Pieces.field_crops(p["node"], p["store"].get("c", ""), st)

## E am Feld: säen oder ernten
func field_use(p: Dictionary, who = null) -> String:
	var s = world.surv
	var c: String = p["store"].get("c", "")
	if c == "" and who == null and SEED_ORDER.filter(func(k): return s.count(k) > 0).size() > 1 or (c == "" and who == null and s.count("pumpkin") > 0 and not nw_ok()):
		sow_menu(p); return ""   # Web cropPick: Spieler wählt, was er sät
	if c == "":
		for k in SEED_ORDER:
			if s.count(k) > 0 and (k != "pumpkin" or nw_ok()):
				s.inv[k] = s.count(k) - 1
				p["store"] = {"c": k, "t": world.clock}
				_field_show(p); s.changed.emit()
				return "%s gesät – reif in %d Minuten." % [s.NM.get(k, k), int(GROW[k] / 60.0)]
		return "Du brauchst Saatgut: Weizen findest du beim Fasern-Rupfen im hohen Gras, Karotten und Rüben an Beerenbüschen."
	if not field_ripe(p):
		return "%s wächst noch (%d %%)." % [s.NM.get(c, c), int(100.0 * (world.clock - float(p["store"]["t"])) / grow_time(c, p["pos"]))]
	var y := field_yield(c)
	for k in y: s.add(k, int(y[k]))
	p["store"] = {}
	_field_show(p)
	return "Geerntet!"

func nw_ok() -> bool: return world.research == null or world.research.has("nw")

## Säen-Menü (Web cropPick): jede Saat mit Reifezeit und Ertrag
func sow_menu(p: Dictionary) -> void:
	var s = world.surv; var ui = world.ui
	var body: VBoxContainer = ui.window("Was willst du säen?", "_settle", 560.0, "Saat im Inventar")
	var use := {"wheat": "für Mehl & Brot (Mühle)", "pumpkin": "wertvoll, für Kuchen"}
	for k in SEED_ORDER:
		var kk: String = k
		var y := field_yield(k, false)
		var sub := "Reif in ca. %d Min · Ertrag %s · %s · %d Saat" % [int(grow_time(k, p["pos"]) / 60.0), ", ".join(y.keys().map(func(q): return "%d %s" % [y[q], s.NM.get(q, q)])), use.get(k, "für Suppe & Braten"), s.count(k)]
		var lock: bool = k == "pumpkin" and not nw_ok()
		if lock: sub = "🌎 Kürbisse stammen aus Amerika – erst nach der Forschung „Seeweg in die Neue Welt“"
		var row = ui.card_row("_settle", s.NM.get(k, k) + (" 🔒" if lock else ""), sub, {}, "Säen", s.count(k) > 0 and not lock, func():
			ui.close_window()
			if s.count(kk) <= 0 or p["store"].get("c", "") != "": return
			s.inv[kk] = s.count(kk) - 1
			p["store"] = {"c": kk, "t": world.clock}
			_field_show(p); s.changed.emit()
			world.toast("%s gesät – reif in %d Minuten." % [s.NM.get(kk, kk), int(grow_time(kk, p["pos"]) / 60.0)]))
		body.add_child(row)

## Welche Bauteile den Boden ebnen: alles mit Grundfläche (Häuser, Felder, Ställe, Mühle, Brunnen, Werkstätten …),
## nicht Zäune/Mauern (folgen dem Gelände), Belagerungsgeräte, Steg, Fallen, Pechnase, Graben und Kleinkram
const NO_LEVEL := [27, 28, 10, 11, 12, 15, 29, 34, 58, 59, 60, 62, 63, 64, 65, 66]
func levels(id: int) -> bool:
	if world.vox and id in [27, 28, 10, 11, 12, 15]: return true   # Würfelstil: auch Palisaden/Mauern je Stück eben, sonst stecken sie in den Stufen
	return id not in NO_LEVEL and float(PD[id]["w"]) * float(PD[id]["d"]) >= 3.0

## Bauen: Boden unter dem Grundriss auf eine Höhe ebnen (mit Nachbarhäusern abgestimmt) und sanft auslaufen lassen
func _level_site(id: int, pos: Vector3, rot: float) -> void:
	var sm := 0.0
	for o in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
		var q := Vector3(o.x * PD[id]["w"] * 0.45, 0, o.y * PD[id]["d"] * 0.45).rotated(Vector3.UP, rot)
		sm += world.h(pos.x + q.x, pos.z + q.z)
	var hh: float = snappedf(world.village_level(pos.x, pos.z, sm / 5.0), world.VX if world.vox else 0.05)   # Würfelstil: genau auf eine Blockoberkante
	if hh < world.WATER_H + 0.3: return
	var r: float = Vector2(PD[id]["w"], PD[id]["d"]).length() * 0.5 + (0.05 if world.vox and id in [27, 28, 10, 11] else 0.8)   # Mauerstücke: Kerne berühren sich nur an den Enden → am Hang Stufe je Stück
	world.apply_pad([pos.x, pos.z, r, hh, world.pad_edge_for(pos.x, pos.z, r, hh)])
	ghost.position.y = hh

# ---------- Tor ----------
func _gate_set(p: Dictionary, open: bool, instant := false) -> void:
	p["store"]["open"] = 1 if open else 0
	var g: Node3D = p["node"].get_node("Tor")
	for leaf in g.get_children():
		var target: float = (-100.0 if leaf.name == "L" else 100.0) if open else 0.0
		if instant: leaf.rotation_degrees.y = target
		else: create_tween().tween_property(leaf, "rotation_degrees:y", target, 0.5)
	var body: Node = p["node"].get_node_or_null("TorKoerper")
	if body: (body.get_child(body.get_child_count() - 1) as CollisionShape3D).set_deferred("disabled", open)

## Bienenstock: alle 2 Minuten 1 Honig (höchstens 5), im Winter ruhen die Bienen
const HONEY_T := 120.0
func honey(p: Dictionary) -> int:
	if not p["store"].has("t"): p["store"]["t"] = world.clock
	return mini(5, int((world.clock - float(p["store"]["t"])) / HONEY_T))
func honey_take(p: Dictionary) -> void:
	var n := honey(p)
	if n <= 0: return world.toast("Die Bienen sammeln noch Nektar – in %d s gibt es Honig." % int(HONEY_T - fmod(world.clock - float(p["store"]["t"]), HONEY_T)))
	world.surv.add("honey", n); p["store"]["t"] = world.clock
	world.sound.play("drop", p["pos"], 0.0, 1.3)

func gate_toggle(p: Dictionary) -> void: _gate_set(p, not int(p["store"].get("open", 0)))
func gate_close(p: Dictionary) -> void: _gate_set(p, false)

## Hammer am Zauntor: eisernes Fallgatter einbauen (hält 8 statt 5 Treffer, schließt bei Angriffen von selbst)
func add_portcullis(p: Dictionary) -> void:
	if world.research and not world.research.has("mason"): return world.toast("Fallgatter: braucht Forschung „Steinmetzkunst“")
	var c := {"ibar": 6, "wood": 4}
	if not world.surv.has_cost(c): return world.toast("Ein Fallgatter kostet 6 Eisenbarren und 4 Holz.")
	world.surv.pay(c); world.surv.changed.emit()
	p["store"]["fg"] = true
	var g: Node3D = Pieces.portcullis(); p["node"].add_child(g)
	g.position.y = 3.0; create_tween().tween_property(g, "position:y", 0.0, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	world.sound.play("metal", p["pos"] + Vector3(0, 1.5, 0), 4.0, 0.6)
	world.toast("Fallgatter eingebaut – bei Angriffen schließt das Tor von selbst.")

func demolish(i: int) -> void:
	var p: Dictionary = placed[i]
	if p["start"] == 1: return world.toast("Öffne die Truhe zuerst.")
	for k in p["store"]:
		if typeof(p["store"][k]) in [TYPE_INT, TYPE_FLOAT] and k != "t" and world.surv.NM.has(k): world.surv.add(k, int(p["store"][k]), false)
	for k in p["store"].get("fo", {}): world.surv.add(k, int(p["store"]["fo"][k]), false)
	var c := cost(p["id"])
	for k in c: world.surv.add(k, int(c[k]) / 2, false)
	if int(p["id"]) == 67:   # Stationen im Eigenheim mit abreißen
		for sl in p["store"].get("slots", []):
			var j := _eigen_station(p, sl)
			if j >= 0: demolish(j); i = placed.find(p)
	var gw: float = PD[p["id"]]["w"]; var gd: float = PD[p["id"]]["d"]
	if int(p["id"]) == 67: var e: Array = EIGEN_H.EIGEN[int(p["store"].get("lv", 1)) - 1]; gw = e[0] + 0.6; gd = e[1] + 0.6
	if p.get("grass_off", false): world.no_grass(p["pos"], Vector2(gw * 0.5 + 0.3, gd * 0.5 + 0.3), float(p["rot"]), Color.WHITE)   # Gras wächst nach
	(p["node"] as Node3D).queue_free(); placed.remove_at(i)
	world.toast("%s abgerissen – die Hälfte des Materials zurück." % pname(p["id"]))
	world.surv.changed.emit()

# ---------- Schmelzofen: 12 s pro Stück (wie im Original), Fertiges wird abgeholt ----------
const SMELT_T := 12.0
func queue_smelt(r: Dictionary) -> bool:
	var pp: Vector3 = world.player.global_position
	var best = null; var bd := 1e9
	for p in placed:
		if int(p["id"]) == 16:
			var d: float = pp.distance_to(p["pos"])
			if d < bd: bd = d; best = p
	if best == null: return false
	var q: Array = best["store"].get("q", [])
	q.append({"out": r["out"], "nm": r["nm"]}); best["store"]["q"] = q
	world.toast("%s kommt in den Ofen (%d in der Warteschlange, je %d s)." % [r["nm"], q.size(), int(SMELT_T)])
	return true

func _smelt(dt: float) -> void:
	for p in placed:
		if int(p["id"]) != 16: continue
		var q: Array = p["store"].get("q", [])
		if q.is_empty(): continue
		p["store"]["t"] = float(p["store"].get("t", 0.0)) + dt
		if float(p["store"]["t"]) >= SMELT_T:
			p["store"]["t"] = 0.0
			var job: Dictionary = q.pop_front()
			var fo: Dictionary = p["store"].get("fo", {})
			for k in job["out"]: fo[k] = int(fo.get(k, 0)) + int(job["out"][k]) * (2 if world.story and world.story.heart and k in ["ibar", "gbar"] else 1)
			p["store"]["fo"] = fo
			if world.player.global_position.distance_to(p["pos"]) < 25.0:
				world.toast("Fertig im Schmelzofen: %s – zum Abholen hingehen (E)." % job["nm"])

## Fertiges aus dem Ofen ins Inventar
func collect_smelt(p: Dictionary) -> bool:
	var fo: Dictionary = p["store"].get("fo", {})
	if fo.is_empty(): return false
	for k in fo: world.surv.add(String(k), int(fo[k]))
	p["store"]["fo"] = {}
	return true

func find_any(id: int) -> bool:
	for p in placed:
		if int(p["id"]) == id: return true
	return false

## Werke produzieren alle 12 s aus dem Lager der Siedlung (mit Strom doppelt, Elektromotor/Automatisierung)
func _powered(p: Dictionary) -> bool:
	if _near_power(p["pos"]): return true
	if int(p["id"]) != 51: return false
	# Elektrozaun: Strom läuft über aneinanderstoßende Zäune weiter (Elektro- und Holzzaun, ≤ 4,6 m)
	var seen := {p: true}; var todo := [p]
	while not todo.is_empty() and seen.size() < 80:
		var c: Dictionary = todo.pop_back()
		for q in placed:
			if seen.has(q) or int(q["id"]) not in [51, 27, 28] or (q["pos"] as Vector3).distance_to(c["pos"]) > 4.6: continue
			if _near_power(q["pos"]): return true
			seen[q] = true; todo.append(q)
	return false

func _near_power(pos: Vector3) -> bool:
	for q in placed:
		if (int(q["id"]) == 6 and float(q["store"].get("on", 0.0)) > 0.0) or (int(q["id"]) == 53 and world.is_day()):
			if q["pos"].distance_to(pos) < 22.0: return true
	return false

func _works(dt: float) -> void:
	for p in placed:
		var id := int(p["id"])
		if not WORKS.has(id): continue
		p["_wt"] = float(p.get("_wt", 0.0)) + dt * shop_mul(p)
		if float(p["_wt"]) < 12.0: continue
		p["_wt"] = 0.0
		var rounds := 1
		if id != 6 and _powered(p) and (world.research.has("emotor") or world.research.has("auto")): rounds = 3 if world.research.has("auto") else 2
		if id == 8 and world.research.has("comp"): rounds *= 2
		for r in rounds:
			var inp: Dictionary = WORKS[id][0]
			var ok := true
			for k in inp:
				if int(world.settlers.stock().get(k, 0)) < int(inp[k]): ok = false
			if not ok:
				if id == 6: p["store"]["on"] = 0.0
				break
			for k in inp: world.settlers.take(k, int(inp[k]))
			for k in WORKS[id][1]: world.settlers.put(k, int(WORKS[id][1][k]) * (2 if id == 8 and world.story and world.story.heart else 1))
			if id == 6: p["store"]["on"] = 1.0

## Steht an dieser Stelle ein Bauteil, das man nicht durchlaufen kann? (für Lebewesen)
const WALK_ON := [0, 3, 23, 43]
func blocked(p: Vector3) -> bool:
	for q in placed:
		if int(q["id"]) in WALK_ON or int(q["id"]) in [58, 60, 62, 63, 64]: continue   # Rammbock/Katapult: Mannschaft steht direkt daran
		if int(q["id"]) in [28, 11] and int(q["store"].get("open", 0)) == 1: continue
		var r: float = maxf(PD[q["id"]]["w"], PD[q["id"]]["d"]) * 0.5 + 0.3
		if Vector2(p.x - q["pos"].x, p.z - q["pos"].z).length() < r: return true
	return false

## Steht der Spieler nah genug an einem Bauteil dieser Art?
func near(id: int, from: Vector3) -> bool:
	if id == 2 and world.haus and world.haus.herd_nah(from): return true   # Herd im Haus = Kochstelle
	for p in placed:
		if p["id"] == id and Vector2(from.x - p["pos"].x, from.z - p["pos"].z).length() < USE_R + maxf(PD[id]["w"], PD[id]["d"]) * 0.5: return true
	return false

func in_front(pos: Vector3, fwd: Vector3) -> int:
	var best := -1; var bd := 1e9
	for i in placed.size():
		var p: Dictionary = placed[i]
		var d := Vector2(p["pos"].x - pos.x, p["pos"].z - pos.z)
		var reach: float = maxf(PD[p["id"]]["w"], PD[p["id"]]["d"]) * 0.5 + 1.4
		var inside: bool = int(p["id"]) == 57 and d.length() < 6.5   # im Thronsaal überall Hof halten
		if d.length() < reach and d.length() < bd and (inside or d.length() < 0.9 or d.normalized().dot(Vector2(fwd.x, fwd.z).normalized()) > 0.2):
			bd = d.length(); best = i
	return best

## Start-Truhen wie im Original: 1 = Axt, Spitzhacke, Holzschwert · 2 = Hammer, Dörrfleisch, Holz
func open_start(p: Dictionary, which: int) -> void:
	var s = world.surv
	if which == 0:
		s.give_tool("axe"); s.give_tool("pick"); s.give_tool("wsword")
		world.toast("Gefunden: Axt, Spitzhacke und ein Holzschwert! Wähle sie unten in der Leiste (1–9).")
	else:
		s.give_tool("ham"); s.add("ration", 4); s.add("wood", 8)
		world.toast("Gefunden: Hammer, Dörrfleisch und Holz!")
	p["start"] = 0
	s.save_game()

# ---------- Speichern ----------
# ---------- Häuser ausbauen (wie Web v1.6/v1.26): Stein statt Fachwerk, bis 2 Obergeschosse ----------
const HOUSE_DIM := {54: [4, 4, "plaster"], 55: [4, 6, "plaster"], 56: [6, 6, "brick"]}
func _house_node(id: int, st: Dictionary) -> Node3D:
	var dm: Array = HOUSE_DIM[id]
	var fl := int(st.get("fl", 0))
	var n: Node3D = load("res://scripts/house.gd").make(dm[0], dm[1], String(st.get("st", dm[2])), "wohnen", fl)
	load("res://scripts/castle.gd").smoke(n, Vector3(dm[0] * 0.25, 4.6 + 0.9 * float(dm[0] == 6) + fl * 3.12, -dm[1] * 0.22), 0.35)
	return n

func house_name(p: Dictionary) -> String:
	var st: Dictionary = p["store"]
	var nm := "Steinhaus" if String(st.get("st", HOUSE_DIM[int(p["id"])][2])) == "brick" else pname(int(p["id"]))
	var fl := int(st.get("fl", 0))
	return nm + ("" if fl == 0 else (" · %d Stockwerke" % (fl + 1)))

## Schlafplätze: Grundwert + 2 je Obergeschoss (6×6: 3)
func beds_of(p: Dictionary) -> int:
	var id := int(p["id"])
	var b := int({18: 1, 54: 2, 55: 3, 56: 4}.get(id, 0))
	if p["store"].get("roll", 0): return 0   # Schlafrollen sind die 2 Grundplätze (settlers.capacity)
	if id in [54, 55, 56]: b += int(p["store"].get("fl", 0)) * (3 if id == 56 else 2)
	return b

func house_menu(p: Dictionary) -> void:
	var ui = world.ui
	var body: VBoxContainer = ui.window(house_name(p), "_house", 720.0, "Ausbauen mit dem Hammer – Siedler ziehen ein, sobald Betten frei sind")
	var st: Dictionary = p["store"]
	var id := int(p["id"])
	var fl := int(st.get("fl", 0))
	var brick := String(st.get("st", HOUSE_DIM[id][2])) == "brick"
	var eras: int = world.research.era_unlocked() if world.research else 0
	var maxfl := mini(2, 1 + eras)
	if not brick:
		var c := {"stone": 30 + 10 * fl, "wood": 8}
		body.add_child(ui.card_row("_build", "Zum Steinhaus umbauen", "Bruchstein-Mauern statt Fachwerk – hält Katapulten besser stand (6 statt 3 Treffer)", c, "Umbauen", world.surv.has_cost(c), func():
			world.surv.pay(c); world.surv.changed.emit(); st["st"] = "brick"; _rebuild_house(p); ui.close_window(); world.toast("Das Haus ist jetzt ein Steinhaus.")))
	if fl < 2:
		var c := {"wood": int(24 * pow(1.5, fl)), "stone": int(16 * pow(1.5, fl)), "coin": 20 * (fl + 1)}
		var ok: bool = world.surv.has_cost(c) and fl < maxfl
		var why := "Mit Treppe und %d Betten oben" % (3 if id == 56 else 2)
		if fl >= maxfl: why = "Braucht ein neues Zeitalter (Forschung)"
		body.add_child(ui.card_row("_house", "Stockwerk aufsetzen (%d → %d)" % [fl + 1, fl + 2], why, c, "Aufsetzen", ok, func():
			world.surv.pay(c); world.surv.changed.emit(); st["fl"] = fl + 1; _rebuild_house(p); ui.close_window()
			world.ui.banner("Neues Stockwerk", "%d Schlafplätze im Haus" % beds_of(p), "_house")))
	else:
		body.add_child(ui.lbl("Höher geht es nicht – das Haus hat 3 Geschosse.", 16, ui.UT.TEXT_DIM))

func _rebuild_house(p: Dictionary) -> void:
	p.erase("era")
	var i := placed.find(p)
	var old: Node3D = p["node"]
	var np := add(int(p["id"]), p["pos"], float(p["rot"]), p["store"], int(p["start"]))
	placed.erase(np); placed[i]["node"] = np["node"]; old.queue_free()
	world.fx_hit(p["pos"] + Vector3(0, 2, 0), Color(0.6, 0.55, 0.5))

func save_state() -> Array:
	var out := []
	for p in placed:
		var st: Dictionary = p["store"].duplicate(true)
		if st.has("t") and int(p["id"]) in [3, 26]: st["t"] = float(st["t"]) - world.clock   # Feld/Bienenstock: Alter speichern
		if int(p.get("dmg", 0)) > 0: st["_dmg"] = int(p["dmg"])   # Schaden von Angriffen bleibt erhalten
		out.append([p["id"], p["pos"].x, p["pos"].y, p["pos"].z, p["rot"], st, p["start"], p.get("tag", -1)])
	return out

func load_state(a: Array) -> void:
	for p in placed: (p["node"] as Node3D).queue_free()
	placed.clear()
	for e in a:
		var st: Dictionary = e[5]
		for k in st:
			if typeof(st[k]) == TYPE_FLOAT and k != "t": st[k] = int(st[k])
		if st.has("t") and int(e[0]) in [3, 26]: st["t"] = float(st["t"]) + world.clock
		var dm: int = int(st.get("_dmg", 0)); st.erase("_dmg")
		var p := add(int(e[0]), Vector3(e[1], e[2], e[3]), float(e[4]), st, int(e[6]))
		if dm > 0: p["dmg"] = dm
		p["tag"] = int(e[7]) if e.size() > 7 else -1


# ---------- Zeitalter sichtbar an Häusern (Web v1.15/213): Elektrizität = Wandlampe + leuchtende Fenster, Elektronik = Antenne ----------
var _era_seen := -1
var _night_seen := -1
func _era_tick() -> void:
	if world.research == null: return
	var era: int = world.research.era_unlocked()
	var night := 0 if world.is_day() else 1
	for p in placed:
		if not (int(p["id"]) in [54, 55, 56]): continue
		if int(p.get("era", -1)) != era: _era_deco(p, era)
	if night != _night_seen or era != _era_seen:
		_night_seen = night; _era_seen = era
		for n in get_tree().get_nodes_in_group("era_licht"):
			if n is OmniLight3D: (n as OmniLight3D).visible = night == 1
			elif n is MeshInstance3D: ((n as MeshInstance3D).material_override as StandardMaterial3D).emission_energy_multiplier = 1.6 if night == 1 else 0.0

func _era_deco(p: Dictionary, era: int) -> void:
	p["era"] = era
	var n: Node3D = p["node"]
	var old := n.get_node_or_null("Zeitalter")
	if old: old.free()
	if era < 6: return
	var dm: Array = HOUSE_DIM[int(p["id"])]
	var w: float = dm[0]; var d: float = dm[1]
	var fl: int = int(p["store"].get("fl", 0))
	var z := Node3D.new(); z.name = "Zeitalter"; n.add_child(z)
	var N := load("res://scripts/norse.gd")
	# Wandlampe rechts neben der Tür
	var lp := Vector3(-w / 2.0 + 2.2, 2.35, d / 2.0 + 0.12)
	z.add_child(N._box(Vector3(0.08, 0.08, 0.3), "iron", lp + Vector3(0, 0, -0.05)))
	var bulb := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.11; sm.height = 0.22; bulb.mesh = sm
	var bm := StandardMaterial3D.new(); bm.albedo_color = Color(1.0, 0.95, 0.8); bm.emission_enabled = true; bm.emission = Color(1.0, 0.92, 0.75)
	bulb.material_override = bm; bulb.position = lp + Vector3(0, -0.12, 0.12); bulb.add_to_group("era_licht"); z.add_child(bulb)
	var li := OmniLight3D.new(); li.light_color = Color(1.0, 0.93, 0.8); li.light_energy = 1.2; li.omni_range = 7.0
	li.position = lp + Vector3(0, -0.2, 0.5); li.add_to_group("era_licht"); z.add_child(li)
	# leuchtende Seitenfenster (warmes Licht von innen)
	for lv in fl + 1:
		for sx in [-1.0, 1.0]:
			var off: float = -d / 2.0 + 1.0 + int(d / 4) * 2.0
			var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(1.2, 0.9); q.mesh = qm
			var qmat := StandardMaterial3D.new(); qmat.albedo_color = Color(0.25, 0.2, 0.12); qmat.emission_enabled = true; qmat.emission = Color(1.0, 0.78, 0.45)
			q.material_override = qmat; q.position = Vector3(sx * (w / 2.0 - 0.14), 1.55 + lv * 3.12, off); q.rotation.y = sx * PI / 2.0
			q.add_to_group("era_licht"); z.add_child(q)
	# Elektronik: Antenne auf dem Dach
	if era >= 7:
		var top: float = (fl + 1) * 3.12 + float(w) * 0.42
		z.add_child(N._cyl(0.04, 2.2, "iron", Vector3(w * 0.22, top + 1.1, -d * 0.2)))
		for i in 3: z.add_child(N._box(Vector3(0.9 - i * 0.2, 0.04, 0.04), "iron", Vector3(w * 0.22, top + 1.4 + i * 0.35, -d * 0.2)))
	_night_seen = -1


# ---------- Werkstätten modernisieren (Web v1.9/1.15): Stufe 1–4 je Zeitalter, +25 % Tempo je Stufe, +1 Stimmung ----------
const SHOPS := [8, 9, 16, 19, 21, 24, 30, 31, 32, 33, 46, 47, 48]
const SHOP_LV := [
	["Renaissance", 4, {"stone": 20, "wood": 10, "coin": 20}, "Steinsockel, Laterne, Zunftschild"],
	["Industrialisierung", 5, {"stone": 20, "ibar": 6, "coin": 40}, "Schornstein mit Rauch, Blumenkästen"],
	["Elektrizität", 6, {"ibar": 8, "coal": 10, "coin": 60}, "Strommast mit Leitung, elektrische Lampe"],
	["Elektronik", 7, {"ibar": 10, "gbar": 1, "coin": 90}, "Funkmast mit rotem Licht"]]

func shop_lv(p: Dictionary) -> int: return int(p["store"].get("lv", 0))
func shop_mul(p: Dictionary) -> float: return 1.0 + 0.25 * shop_lv(p)

## Stimmung durch modernisierte Werkstätten (max. +10)
func shop_mood() -> float:
	var m := 0
	for p in placed:
		if int(p["id"]) in SHOPS: m += shop_lv(p)
	return minf(10.0, m)

func shop_menu(p: Dictionary) -> void:
	var ui = world.ui
	var lv := shop_lv(p)
	var body: VBoxContainer = ui.window(pname(int(p["id"])), "_build", 720.0, tr("Stufe %d von 4 · Arbeitstempo +%d %%") % [lv, lv * 25])
	var era: int = world.research.era_unlocked() if world.research else 0
	if lv >= 4:
		body.add_child(ui.lbl("Ganz modernisiert.", 16)); return
	var L: Array = SHOP_LV[lv]
	var ok: bool = era >= int(L[1])
	var c: Dictionary = L[2]
	body.add_child(ui.card_row("_build", tr("Modernisieren auf Stufe %d (%s)") % [lv + 1, tr(String(L[0]))], (tr(String(L[3])) + (" · +25 % Tempo, +1 Stimmung" if int(p["id"]) not in [9, 19, 24] else " · +1 Stimmung")) if ok else tr("Braucht das Zeitalter %s (Forschung)") % tr(String(L[0])), c, "Modernisieren", ok and world.surv.has_cost(c), func():
		world.surv.pay(c); world.surv.changed.emit(); p["store"]["lv"] = lv + 1; _shop_deco(p)
		ui.close_window(); world.toast(tr("%s ist jetzt Stufe %d.") % [tr(pname(int(p["id"]))), lv + 1])))

func _shop_deco(p: Dictionary) -> void:
	var n: Node3D = p["node"]
	var old := n.get_node_or_null("Ausbau")
	if old: old.free()
	var lv := shop_lv(p)
	if lv <= 0: return
	var pd: Dictionary = PD[int(p["id"])]
	var w: float = float(pd["w"]); var d: float = float(pd["d"]); var hh: float = float(pd["h"])
	var z := Node3D.new(); z.name = "Ausbau"; n.add_child(z)
	var N := load("res://scripts/norse.gd")
	# Stufe 1: Steinsockel, Laterne, Zunftschild
	for s in [-1.0, 1.0]:
		z.add_child(N._box(Vector3(w + 0.2, 0.4, 0.22), "stone", Vector3(0, 0.12, s * (d * 0.5 + 0.05))))
		z.add_child(N._box(Vector3(0.22, 0.4, d + 0.2), "stone", Vector3(s * (w * 0.5 + 0.05), 0.12, 0)))
	z.add_child(N._box(Vector3(0.06, 0.06, 0.6), "iron", Vector3(w * 0.5 - 0.3, 2.3, d * 0.5 + 0.3)))
	var sign: Node3D = N._box(Vector3(0.8, 0.5, 0.05), "wood", Vector3(w * 0.5 - 0.3, 1.95, d * 0.5 + 0.58)); z.add_child(sign)
	var lamp := OmniLight3D.new(); lamp.light_color = Color(1.0, 0.7, 0.35) if lv < 3 else Color(1.0, 0.95, 0.85)
	lamp.light_energy = 1.0; lamp.omni_range = 6.0; lamp.position = Vector3(-w * 0.5 + 0.4, 2.2, d * 0.5 + 0.5); lamp.add_to_group("era_licht"); z.add_child(lamp)
	var lb := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.12; sm.height = 0.24; lb.mesh = sm
	var lm := StandardMaterial3D.new(); lm.albedo_color = Color(1, 0.85, 0.5); lm.emission_enabled = true; lm.emission = lamp.light_color; lb.material_override = lm
	lb.position = lamp.position - Vector3(0, 0.15, 0); lb.add_to_group("era_licht"); z.add_child(lb)
	if lv >= 2:   # Schornstein mit Rauch, Blumenkästen
		z.add_child(N._box(Vector3(0.6, 1.6, 0.6), "stone", Vector3(w * 0.3, hh + 0.4, -d * 0.25)))
		load("res://scripts/castle.gd").smoke(z, Vector3(w * 0.3, hh + 1.3, -d * 0.25), 0.4)
		for s in [-1.0, 1.0]: z.add_child(N._box(Vector3(0.9, 0.18, 0.22), "wood", Vector3(s * w * 0.25, 1.05, d * 0.5 + 0.12)))
	if lv >= 3:   # Strommast mit Leitung
		var mp := Vector3(w * 0.5 + 1.4, 0, d * 0.5 + 0.6)
		z.add_child(N._cyl(0.08, 4.5, "wood", mp + Vector3(0, 2.25, 0)))
		z.add_child(N._box(Vector3(0.9, 0.06, 0.06), "dark", mp + Vector3(0, 4.3, 0)))
		var top: Vector3 = mp + Vector3(0, 4.3, 0); var wall := Vector3(w * 0.5, hh - 0.4, d * 0.3)
		var cab := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.015; cm.bottom_radius = 0.015; cm.height = top.distance_to(wall)
		var cmm := StandardMaterial3D.new(); cmm.albedo_color = Color(0.08, 0.08, 0.08); cm.material = cmm; cab.mesh = cm
		z.add_child(cab); cab.position = (top + wall) * 0.5
		cab.basis = Basis.looking_at(wall - top, Vector3.UP if absf((wall - top).normalized().y) < 0.95 else Vector3.RIGHT) * Basis(Vector3.RIGHT, PI / 2)
	if lv >= 4:   # Funkmast mit rotem Licht
		var fm := Vector3(-w * 0.3, hh + 0.2, -d * 0.2)
		z.add_child(N._cyl(0.05, 3.2, "iron", fm + Vector3(0, 1.6, 0)))
		for i in 3: z.add_child(N._box(Vector3(0.7 - i * 0.15, 0.04, 0.04), "iron", fm + Vector3(0, 1.8 + i * 0.45, 0)))
		var red := MeshInstance3D.new(); var rs := SphereMesh.new(); rs.radius = 0.09; rs.height = 0.18; red.mesh = rs
		var rm := StandardMaterial3D.new(); rm.albedo_color = Color(1, 0.1, 0.1); rm.emission_enabled = true; rm.emission = Color(1, 0.1, 0.05); rm.emission_energy_multiplier = 2.5
		red.material_override = rm; red.position = fm + Vector3(0, 3.25, 0); z.add_child(red)

# ---------- Eigenheim: nur für den Spieler, eine Stufe pro Zeitalter ----------
const EIGEN_H := preload("res://scripts/house.gd")
const EIGEN_ST := [5, 16, 14, 42, 45, 7]   # Werkbank, Schmelzofen, Truhe, Regal, Fass, Lampe
func _eigen_node(st: Dictionary) -> Node3D:
	var lv := clampi(int(st.get("lv", 1)), 1, 8); var e: Array = EIGEN_H.EIGEN[lv - 1]
	EIGEN_H.eigen_lv = lv; EIGEN_H.eigen_used = st.get("slots", [])
	var n: Node3D = EIGEN_H.make(e[0], e[1], e[2], "eigen", e[3])
	load("res://scripts/castle.gd").smoke(n, Vector3(e[0] * 0.5 - 0.7, 4.6 + e[3] * 3.12, e[1] * 0.5 - 0.9), 0.3)
	return n

func eigen_of_player() -> Dictionary:
	for q in placed: if int(q["id"]) == 67: return q
	return {}

func _eigen_world(p: Dictionary, sl: Array) -> Vector3:
	var n: Node3D = p["node"]
	var k := int(sl[4]) if sl.size() > 4 else 0   # Geschoss
	return n.global_transform * Vector3(float(sl[0]), 0.02 + k * EIGEN_H.WALL_H + (0.08 if k > 0 else 0.0), float(sl[1]))

func _eigen_station(p: Dictionary, sl: Array) -> int:
	if sl.size() < 4: return -1
	var wp := _eigen_world(p, sl)
	for j in placed.size():
		if int(placed[j]["id"]) == int(sl[3]) and Vector2(placed[j]["pos"].x - wp.x, placed[j]["pos"].z - wp.z).length() < 0.3: return j
	return -1

## Prüft, ob die größere Stufe Platz hat (andere Gebäude im Weg?)
func _eigen_room(p: Dictionary, lv: int) -> bool:
	var e: Array = EIGEN_H.EIGEN[lv - 1]; var r := Vector2(e[0], e[1]).length() * 0.5
	for q in placed:
		if q == p or int(q["id"]) in EIGEN_ST: continue
		var loc: Vector3 = (q["pos"] - p["pos"]).rotated(Vector3.UP, -float(p["rot"]))
		if absf(loc.x) < e[0] * 0.5 + 0.8 and absf(loc.z) < e[1] * 0.5 + 0.8: return false
	return true

func eigen_menu(p: Dictionary) -> void:
	var ui = world.ui; var st: Dictionary = p["store"]
	var lv := int(st.get("lv", 1)); var e: Array = EIGEN_H.EIGEN[lv - 1]
	var body: VBoxContainer = ui.window("Eigenheim · %s (Stufe %d/8)" % [e[4], lv], "_house", 760.0, "Dein eigenes Haus – Siedler wohnen hier nicht")
	var bm: Vector3 = (p["node"] as Node3D).get_meta("bed", Vector3.ZERO)
	body.add_child(ui.card_row("_house", "Schlafen", "Im eigenen Bett: hier wachst du auf, Leben und Ausdauer voll; drinnen ist es warm", {}, "Schlafen", true, func():
		ui.close_window(); world.sleep_in_bed({"pos": (p["node"] as Node3D).global_transform * bm, "rot": float(p["rot"]), "eigen": true})))
	var slots: Array = (p["node"] as Node3D).get_meta("slots", [])
	var used: Array = st.get("slots", [])
	if used.size() < slots.size():
		var sl: Array = slots[used.size()]
		for sid in EIGEN_ST:
			if used.any(func(u): return int(u[3]) == sid) and sid != 14: continue
			var c := cost(sid)
			body.add_child(ui.card_row("_build", "%s aufstellen" % pname(sid), "Stellplatz %d von %d%s" % [used.size() + 1, slots.size(), " · Obergeschoss" if int(sl[3]) > 0 else ""], c, "Aufstellen", world.surv.has_cost(c), func():
				world.surv.pay(c); world.surv.changed.emit(); eigen_install(p, sid)
				ui.close_window(); world.toast("%s steht im Eigenheim." % pname(sid))))
	else:
		body.add_child(ui.lbl("Alle %d Stellplätze sind belegt – mehr Platz gibt die nächste Stufe." % slots.size(), 16, ui.UT.TEXT_DIM))
	if lv < 8:
		var ne: Array = EIGEN_H.EIGEN[lv]; var c: Dictionary = ne[5]
		var eras: int = world.research.era_unlocked() if world.research else 0
		var room := _eigen_room(p, lv + 1)
		var why := "%d×%d m · %d Stellplätze%s" % [ne[0], ne[1], ne[6], " · Obergeschoss" if ne[3] > int(e[3]) else ""]
		if eras < lv: why = "Braucht das Zeitalter %s (Forschung)" % world.research.ERA_PLAIN[lv]
		elif not room: why = "Zu wenig Platz – ein Gebäude steht im Weg"
		body.add_child(ui.card_row("_house", "Ausbauen zum %s" % ne[4], why, c, "Ausbauen", eras >= lv and room and world.surv.has_cost(c), func():
			world.surv.pay(c); world.surv.changed.emit(); eigen_upgrade(p); ui.close_window()
			world.ui.banner("Eigenheim ausgebaut", "%s – Stufe %d" % [ne[4], lv + 1], "_house")))
	else:
		body.add_child(ui.lbl("Höchste Stufe erreicht.", 16, ui.UT.TEXT_DIM))

## Station auf den nächsten freien Stellplatz (ohne Kosten – die zahlt das Menü)
func eigen_install(p: Dictionary, sid: int) -> bool:
	var slots: Array = (p["node"] as Node3D).get_meta("slots", []); var used: Array = p["store"].get("slots", [])
	if used.size() >= slots.size(): return false
	var sl: Array = slots[used.size()]
	var ns := [sl[0], sl[1], sl[2], sid, sl[3]]; used.append(ns); p["store"]["slots"] = used
	add(sid, _eigen_world(p, ns), float(p["rot"]) + deg_to_rad(float(sl[2])), {}, 0)
	_rebuild_house(p)   # goldener Rahmen des Platzes verschwindet
	return true

func eigen_upgrade(p: Dictionary) -> void:
	p["store"]["lv"] = int(p["store"].get("lv", 1)) + 1; _rebuild_house(p)

## Palisaden-Menü (wie Web palMenu): Hammer + E auf Palisade/Palisadentor → einzeln oder alle zur Burgmauer/zum Burgtor ausbauen.
## Bedingung wie im Web: Siedlungsstufe Kleinstadt + Forschung Steinmetzkunst. Kosten 12 Stein (Mauer) / 14 Stein (Tor).
const PUP := {27: 10, 28: 11}
func pal_ok() -> bool:
	return world.settlers.stage >= 3 and (world.research == null or world.research.has(PIECE_NEED[10]))

func _pal_cost(id: int) -> Dictionary: return {"stone": 12} if id == 27 else {"stone": 14}

func _pal_up(p: Dictionary) -> void:
	var pos: Vector3 = p["pos"]; var rot: float = p["rot"]; var st: Dictionary = p["store"].duplicate()
	(p["node"] as Node3D).queue_free(); placed.erase(p)
	add(PUP[int(p["id"])], pos, rot, {"open": st.get("open", 0)} if int(p["id"]) == 28 else {})

func pal_menu(p: Dictionary) -> void:
	var ui = world.ui; var id := int(p["id"]); var ok := pal_ok()
	var nm: String = pname(id); var to: String = pname(PUP[id])
	var body: VBoxContainer = ui.window(nm, "_build", 680.0, "" if ok else "Steinmauern gibt es ab der Stufe Kleinstadt mit der Forschung Steinmetzkunst.")
	var c := _pal_cost(id)
	var why := "Steinmauer mit Wehrgang"
	if not ok: why = "Ab Stufe Kleinstadt + Forschung Steinmetzkunst"
	elif not world.surv.has_cost(c): why = "Zu wenig Stein"
	body.add_child(ui.card_row("_build", "Zu %s ausbauen" % to, why, c, "Ausbauen", ok and world.surv.has_cost(c), func():
		world.surv.pay(c); _pal_up(p); world.surv.changed.emit(); ui.close_window(); world.toast("%s steht!" % to)))
	var all := placed.filter(func(q): return int(q["id"]) in PUP)
	var ac := {"stone": 0}
	for q in all: ac["stone"] += int(_pal_cost(int(q["id"]))["stone"])
	var why2 := "die ganze Siedlung wird zur Burg"
	if not ok: why2 = "Ab Stufe Kleinstadt + Forschung Steinmetzkunst"
	elif not world.surv.has_cost(ac): why2 = "Zu wenig Stein"
	body.add_child(ui.card_row("_build", "Alle Palisaden ausbauen (%d)" % all.size(), why2, ac, "Alle ausbauen", ok and world.surv.has_cost(ac), func():
		world.surv.pay(ac)
		for q in all: _pal_up(q)
		world.surv.changed.emit(); ui.close_window(); world.toast("%d Palisaden sind jetzt Burgmauern! Deine Siedlung wird zur Burg." % all.size())))
	if id == 28 and not p["store"].get("fg", false):
		var fc := {"ibar": 6, "wood": 4}
		body.add_child(ui.card_row("_build", "Fallgatter einbauen", "Eisengitter im Tor: hält Rammböcke länger auf", fc, "Einbauen", world.surv.has_cost(fc), func():
			ui.close_window(); add_portcullis(p)))
	body.add_child(ui.card_row("_demolish", "Abreißen", "50 % Material zurück", {}, "Abreißen", true, func():
		ui.close_window(); demolish(placed.find(p))))
