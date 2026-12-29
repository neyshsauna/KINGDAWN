extends Node
## Aufstände (28.12., mit dem Besitzer besprochen): eroberte Burgen sind anfangs untreu, am weitesten von der Hauptstadt zuerst.
## Volk-Modus: Gerücht (Treue < 30) → Rebellen übernehmen die Burg (< 12) → dein Reich ruft zum Feldzug (feldzug.gd). Ab Legat entscheidest du: hart oder verhandeln.
## Eigene Siedlung: realm._loyalty_tick ruft rebell(), dann stehen bewaffnete Rebellen im Ort (HTML rebel()).
## pl["er"] erobert · pl["reb"] in Rebellenhand · pl["kurs"] Folge deiner Entscheidung aufs Ziel · pl["ger"] Gerücht gemeldet

const FARBE := Color(0.17, 0.15, 0.14)
const HART := -14.0
const REDEN := 25.0
const PREIS := 40
var world
var _t := 60.0

func setup(w) -> void: world = w

func burgen() -> Array:   # eigene Burgen des Volks, die abfallen können
	var L = world.laufbahn
	return world.realm.places.filter(func(q): return q["t"] == "f" and L.eigener_ort(q) and not q["own"] and (q.get("er", false) or not q.get("cap", false)))   # eroberte Hauptburgen schon: kleine Welten haben je Reich nur diese eine, sonst wäre nach einem Sieg Schluss

func _process(dt: float) -> void:
	var L = world.laufbahn
	if L == null or not L.an() or L.herrscher(): return   # als Herrscher gehören dir alle Orte: realm._loyalty_tick
	_t -= dt
	if _t <= 0.0: _t = 60.0; takt()

func treue_ziel(pl: Dictionary) -> float:
	if not pl.get("er", false): return 70.0
	var c: Vector3 = world.realm.realms_cap_pos(world.laufbahn.reich)
	return 46.0 - 34.0 * clampf(c.distance_to(pl["pos"]) / (world.SIZE * 1.1), 0.0, 1.0) + float(pl.get("kurs", 0.0))

## jede Minute: Treue wandert zum Ziel. Gibt es keinen Gegner mehr, gärt es in der fernsten eroberten Burg (sonst wäre nach dem letzten Sieg Schluss)
func takt() -> void:
	var L = world.laufbahn; var alle := burgen(); var ruhig: bool = L.feldzug.ziele(world.player.global_position).is_empty()
	var unruhe = null
	if ruhig:
		var er := alle.filter(func(q): return q.get("er", false) and float(q.get("kurs", 0.0)) < REDEN)
		if er.is_empty(): er = alle.filter(func(q): return q.get("er", false))
		if er.is_empty(): er = alle
		var c: Vector3 = world.realm.realms_cap_pos(L.reich)
		er.sort_custom(func(a, b): return (a["pos"] as Vector3).distance_squared_to(c) > (b["pos"] as Vector3).distance_squared_to(c))
		if not er.is_empty(): unruhe = er[0]
	for pl in alle:
		var z := 0.0 if pl == unruhe else treue_ziel(pl)
		var loy := move_toward(float(pl.get("loy", 60)), z, 6.0 if pl == unruhe else 4.0); pl["loy"] = int(loy)
		if loy >= 34.0: pl["ger"] = false
		if loy < 30.0 and not pl.get("ger", false):
			pl["ger"] = true
			world.ui.banner(tr("Gerüchte aus %s") % pl["nm"], tr("In der Schenke schmieden sie Pläne gegen das Reich. Treue: %d.") % int(loy) + (" " + tr("Entscheide auf der Reich-Seite.") if L.rang >= L.feldzug.PLANER else ""), "_realm", Color(0.85, 0.6, 0.25))
		if loy < 12.0 and not rebellen_da() and world.realm.battle.is_empty() and not L.feldzug.an(): rebell(pl)

func rebellen_da() -> bool: return world.realm.places.any(func(q): return q.get("reb", false))

## Der Ort sagt sich los: Rebellen als Besatzung, feindlich
func rebell(pl: Dictionary) -> void:
	var R = world.realm; var i: int = R.places.find(pl); var D = world.diplomacy; var meiner: bool = pl["own"]
	pl["own"] = false; pl["loy"] = 60; pl["ger"] = false; pl["kurs"] = 0.0; pl["vogt"] = 0
	R._set_realm(pl, -1, true)   # löscht "reb"
	pl["reb"] = true; besetzen(pl)
	D.allied.erase(i); D.truce.erase(i); D.war[i] = true; D.rel[i] = -60
	if meiner: world.ui.banner(tr("Aufstand!"), tr("%s hat sich losgesagt. Besiege die Rebellen, um den Ort zurückzuholen.") % pl["nm"], "_swords", Color(0.85, 0.3, 0.25))
	else:
		world.ui.banner(tr("Aufstand!"), tr("Rebellen halten jetzt %s. Dein Reich ruft bald zum Feldzug.") % pl["nm"], "_swords", Color(0.85, 0.3, 0.25))
		world.laufbahn.feldzug._t = minf(world.laufbahn.feldzug._t, 40.0)

## Rebellen aufstellen (auch nach dem Laden)
func besetzen(pl: Dictionary) -> void:
	var R = world.realm; R._set_flag(pl, FARBE)
	if pl["t"] == "f": return R._fort_garrison(pl)
	pl["guards"] = []   # Dorf: ein Trupp am Platz; fallen sie, gehört es wieder dir (realm.guard_died)
	for k in 4:
		var c: Vector3 = pl["pos"]; var p: Vector3 = R._free_spot(func(): var q := c + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7)); q.y = world.h(q.x, q.z); return q)
		var g = world.creatures.spawn("soldat", p, truppe({})); g.home = c; g.fortress = R.places.find(pl); pl["guards"].append(g)

## Aussehen und Waffen der Rebellen: zusammengewürfelt, kein Wappenrock
static func truppe(sp: Dictionary) -> Dictionary:
	var o := sp.duplicate(); o.merge({"nm": "Rebell", "role": "bandit", "herald": Color(0.42, 0.31, 0.18), "volk": ""}, true)
	if not o.has("arms"): o["arms"] = ["spear", "sword", "baxe", "club", "spear"]; o["shields"] = ["round", "", "kite"]
	return o

## Folge deiner Entscheidung: hart (sofort ruhig, gärt aber weiter) oder verhandeln (kostet Münzen, hält)
func entscheiden(pl: Dictionary, hart: bool) -> void:
	if not hart:
		if world.surv.count("coin") < PREIS: return world.toast(tr("Dafür fehlen dir Münzen (%d).") % PREIS)
		world.surv.inv["coin"] -= PREIS; world.surv.changed.emit()
	pl["kurs"] = HART if hart else REDEN; pl["ger"] = false
	pl["loy"] = clampi(int(pl.get("loy", 60)) + (30 if hart else 12), 0, 100)
	world.toast((tr("%s gehorcht wieder, aber mit geballter Faust.") if hart else tr("In %s wird wieder gelacht. Die Abmachung hält.")) % pl["nm"])

## Reich-Seite: Lage in den eroberten Burgen; ab Legat mit Entscheidung
func karte(box: VBoxContainer) -> void:
	var L = world.laufbahn; var ui = world.ui
	var er := burgen().filter(func(q): return q.get("er", false)); var rb: Array = world.realm.places.filter(func(q): return q.get("reb", false))
	if er.is_empty() and rb.is_empty(): return
	box.add_child(ui._section("Lage in den eroberten Burgen", "Unter 12 Treue droht ein Aufstand, weit weg von der Hauptstadt zuerst"))
	for pl in rb: box.add_child(ui.card_row("_swords", pl["nm"], tr("In der Hand von Rebellen"), {}, "", true, func(): pass))
	for pl in er:
		box.add_child(ui.card_row("_realm", tr("%s  ·  Treue %d") % [pl["nm"], int(pl.get("loy", 60))], tr("ruhig") if int(pl.get("loy", 60)) >= 30 else tr("Es gärt unter den Leuten"), {}, "", true, func(): pass))
		if L.rang >= L.feldzug.PLANER and int(pl.get("loy", 60)) < 40:
			box.add_child(ui.card_row("_swords", tr("Hart durchgreifen"), tr("Sofort +30 Treue, danach gärt es weiter"), {}, "Befehlen", true, func(): ui.close_window(); entscheiden(pl, true)))
			box.add_child(ui.card_row("coin", tr("Verhandeln"), tr("+12 Treue und dauerhaft ruhiger"), {"coin": PREIS}, "Verhandeln", world.surv.count("coin") >= PREIS, func(): ui.close_window(); entscheiden(pl, false)))

func save_state() -> Array: return world.realm.places.map(func(q): return [int(q.get("er", false)), int(q.get("reb", false)), int(q.get("ger", false)), float(q.get("kurs", 0.0))])
func load_state(a: Array) -> void:
	for i in mini(a.size(), world.realm.places.size()):
		var pl: Dictionary = world.realm.places[i]
		pl["er"] = int(a[i][0]) == 1; pl["reb"] = int(a[i][1]) == 1; pl["ger"] = int(a[i][2]) == 1; pl["kurs"] = float(a[i][3])
		if pl["reb"]: besetzen(pl)
