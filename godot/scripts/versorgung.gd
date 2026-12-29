extends Node
## Versorgung im Dienst (29.12., Wunsch des Besitzers), für jedes Volk gleich: ab dem Eid (Rang 1) ernährt dich das Heer.
## Ration morgens und abends beim Hauptmann (verpasste bis zu zwei nachholbar). Vor dem Feldzug Proviant und voller Schlauch, unterwegs sichtbare Rast.
## Mittlere Ränge bekommen Nachschub-Aufgaben, ab feldzug.PLANER (Legat, Pascha) plant man den Proviant selbst: 2 Essen je Mann wie in HTML (cpEat).
## Ohne Proviant marschiert das Heer langsamer und kämpft schlechter; verhungern oder verdursten kann man im Dienst nicht.
## Gespeichert unter laufbahn.save_state()["vs"]; fehlt es, liegt eine Ration bereit.

const Pieces := preload("res://scripts/pieces.gd")
const MINDEST := 25.0        # tiefer fallen Hunger und Durst im Dienst nicht
const NACHHOLEN := 3         # die aktuelle Ration und zwei verpasste
const SATT := 45.0
const JE_MANN := 2           # Proviant je Mann und Feldzug (HTML)
const RAST_S := 14.0         # Dauer einer Rast
const HUNGER_S := 1.6 / 10.0; const DURST_S := 2.2 / 10.0   # Verbrauch je Sekunde beim Überspringen (wie survival._tick10)
const NACHSCHUB := [2, 4]    # Ränge mit Nachschub-Aufgaben
const LOHN_V := 12; const LOHN_M := 15
const HAUPTMANN := {"rom": ["Zenturio %s", "Marcus"], "osm": ["Yüzbaşı %s", "Orhan"]}   # neue Völker: sonst „Hauptmann Konrad“
const AUFGABEN := ["essen", "wasser", "karren"]
var world
var offen := 1               # Rationen, die beim Hauptmann bereitliegen
var _slot := -1              # letzter gezählter Ausgabe-Zeitpunkt (Tag × 2 + abends)
var hauptmann
var auf := {}                # Nachschub: k, tag, dazu ti (Ziel des Karrens)
var getan := {}              # Aufgabe → Tag, an dem sie zuletzt erledigt wurde
var karren; var _ueberfall := false; var _raeuber := []
var _deko: Node3D
var _t := 0.0

func setup(w) -> void: world = w
func im_dienst() -> bool: return world.laufbahn.an() and world.laufbahn.rang >= 1 and not world.laufbahn.herrscher()
## Auf dem Feldzug stellt das Heer Mäntel: niemand friert unterwegs (seasons.gd)
func warm() -> bool: return im_dienst() and world.laufbahn.feldzug.an() and world.laufbahn.feldzug.zug["dabei"]
func planer() -> bool: return world.laufbahn.rang >= world.laufbahn.feldzug.PLANER
func _heim() -> Dictionary: return world.realm.places[world.laufbahn.heim]

## Hauptmann am Übungsplatz (volk_weg.aufbauen)
func aufstellen(p: Vector3, yaw: float) -> void:
	if is_instance_valid(hauptmann): return
	var v: String = world.laufbahn.v; var nm: Array = HAUPTMANN.get(v, ["Hauptmann %s", "Konrad"])
	hauptmann = world.settlers.spawn({"nm": "Hauptmann", "male": true, "rec": false, "volk": v, "look": {"male": true, "role": "ritter"}}, p)
	hauptmann.nm = tr(nm[0]) % nm[1]; hauptmann.villager = _heim()["nm"]; hauptmann.wander_home = p; hauptmann.set_meta("steht", true); hauptmann.yaw = yaw
	_heim()["npcs"].append(hauptmann)

func _process(dt: float) -> void:
	_t += dt
	if _t < 0.5 or world == null or world.player == null: return
	_t = 0.0
	if not im_dienst(): return
	var s: int = int(world.creatures.day) * 2 + (1 if world.tod > 0.62 else 0)
	if world.tod > 0.24 and s != _slot:
		if _slot >= 0 and s > _slot:
			offen = mini(NACHHOLEN, offen + s - _slot)
			if not world.laufbahn.feldzug.an(): world.toast(tr("Rationsausgabe bei %s (%d bereit)") % [hauptmann.nm if is_instance_valid(hauptmann) else tr("Hauptmann"), offen])
		_slot = s
	if not auf.is_empty() and auf["k"] == "karren": _karren_tick()

## Nie verhungern oder verdursten, solange man dient (survival.gd)
func schutz(s) -> void:
	if not im_dienst(): return
	s.hun = maxf(s.hun, MINDEST); s.thr = maxf(s.thr, MINDEST)

func _satt(essen: float, trinken: float) -> void:
	var s = world.surv
	s.hun = minf(100.0, s.hun + essen); s.thr = minf(100.0, s.thr + trinken)
	for k in s.SIPS: if s.owns(k): s.sips[k] = s.SIPS[k]
	s.changed.emit()

func ration() -> void:
	if offen <= 0: return
	offen -= 1; _satt(SATT, 60.0); world.sound.ui("ok")
	world.toast(tr("Ration gegessen und getrunken, Schlauch gefüllt (noch %d bereit).") % offen); world.surv.save_game()

# ---------- Feldzug ----------
## Beim Antreten: das Reich gibt Proviant aus. Ab Legat/Pascha gilt, was man eingeplant hat
func ausgeben(zug: Dictionary) -> void:
	_satt(SATT, 60.0)
	if not zug.has("pv"): zug["pv"] = int(zug["n"]) * JE_MANN; zug["pv0"] = zug["pv"]

## Essen aus Inventar, eigenen Truhen und Lagern, in dieser Reihenfolge (HTML cpFd/cpEat)
func _vorrat() -> Array:
	return [world.surv.inv] + world.haus.truhen.values() + world.build.placed.filter(func(p): return int(p["id"]) in [14, 19] and p.get("store") is Dictionary).map(func(p): return p["store"])
func essen_da() -> int:
	var n := 0
	for v in _vorrat(): for f in world.research.FOODS: n += int(v.get(f, 0))
	return n
func hat_essen(n: int) -> bool: return essen_da() >= n
func nimm_essen(n: int) -> void:
	for v in _vorrat():
		for f in world.research.FOODS:
			var k := mini(n, int(v.get(f, 0)))
			if k > 0: v[f] = int(v[f]) - k; n -= k
	world.surv.changed.emit()

func kosten(n: int, teil: float) -> int: return ceili(n * JE_MANN * teil)

## Proviant planen (Legat/Pascha): voll, halb oder ohne
func planen(pl: Dictionary) -> void:
	var ui = world.ui; var F = world.laufbahn.feldzug; var n: int = F.mann()
	var body: VBoxContainer = ui.window(tr("Proviant für %d Mann") % n, "bread", 700.0, tr("Feldzug gegen %s") % pl["nm"])
	for e in [[1.0, "Voller Proviant", "Das Heer ist bei jeder Rast satt"], [0.5, "Halber Proviant", "Reicht nur für eine Rast"], [0.0, "Ohne Proviant", "Hungrig: ein Viertel langsamer und schlechter im Kampf"]]:
		var k := kosten(n, e[0]); var geht: bool = k == 0 or hat_essen(k)
		body.add_child(ui.card_row("bread", e[1], tr(e[2]) + ((" · " + tr("%d Essen aus Inventar und Lager") % k) if k > 0 else ""), {}, "Losziehen", geht, func(): ui.close_window(); losziehen(pl, k)))
	body.add_child(ui.card_row("coin", "Voller Proviant vom Händler", "Wenn dir das Essen fehlt", {"coin": kosten(n, 1.0) * 2}, "Kaufen", world.surv.count("coin") >= kosten(n, 1.0) * 2, func():
		ui.close_window(); world.surv.inv["coin"] = world.surv.count("coin") - kosten(n, 1.0) * 2; world.surv.changed.emit(); losziehen(pl, 0, kosten(n, 1.0))))

func losziehen(pl: Dictionary, essen: int, gekauft := 0) -> void:
	if essen > 0:
		if not hat_essen(essen): return world.toast("Dafür fehlt Essen.")
		nimm_essen(essen); world.surv.changed.emit()
	var F = world.laufbahn.feldzug
	if F.rufen(pl): F.zug["pv"] = essen + gekauft; F.zug["pv0"] = kosten(F.mann(), 1.0)

## Wie viele Rasten der Weg braucht: höchstens so viele, wie der volle Proviant hergibt
static func rasten(laenge: float) -> int: return clampi(int(laenge / 150.0), 1, JE_MANN)
func moral(zug: Dictionary) -> float: return clampf(1.0 - 0.25 * int(zug.get("hunger", 0)), 0.5, 1.0)
func tempo(zug: Dictionary) -> float: return 0.75 if int(zug.get("hunger", 0)) > 0 else 1.0

## Eine Mahlzeit fürs ganze Heer. false = Proviant ist alle
func mahlzeit(zug: Dictionary) -> bool:
	var n := int(zug["n"]); var hat := int(zug.get("pv", n))
	zug["rn"] = int(zug.get("rn", 0)) + 1
	if hat >= n: zug["pv"] = hat - n; zug["hunger"] = 0; _satt(SATT, 60.0); return true
	zug["pv"] = 0; zug["hunger"] = int(zug.get("hunger", 0)) + 1; _satt(0.0, 60.0)   # Wasser findet sich immer
	return false

## Marsch: true, solange gerastet wird
func rast(zug: Dictionary, us: Array, dt: float, rest: float) -> bool:
	if zug.has("rast"):
		zug["rast"] = float(zug["rast"]) - dt
		if zug["rast"] > 0.0: return true
		zug.erase("rast"); _abbauen(us); world.toast("Weiter geht's! Das Heer marschiert."); return false
	if not zug.has("lang"): zug["lang"] = rest; zug["rz"] = rasten(rest)
	var rn := int(zug.get("rn", 0))
	if rn >= int(zug["rz"]) or rest < 75.0 or rest > float(zug["lang"]) * (1.0 - float(rn + 1) / (int(zug["rz"]) + 1.0)): return false
	var p: Vector3 = zug["p"]; var g: Vector2 = world.ground_span(p.x - 4.0, p.z - 4.0, p.x + 4.0, p.z + 4.0)
	if (g.y - g.x > 1.1 or world.creatures.hostile_near(p, 30.0) or not range(8).all(func(k): return world.walkable(p + Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * 3.3))) and rest > float(zug["lang"]) * (1.0 - float(rn + 1) / (int(zug["rz"]) + 1.0)) - 60.0: return false   # lieber noch bis zu 60 m bis zu einem ebenen, freien Platz ohne Feinde
	zug["rast"] = RAST_S; var satt := mahlzeit(zug); _aufbauen(zug)
	world.toast(tr("Rast! Es gibt Brot und Wasser (Proviant %d/%d).") % [int(zug["pv"]), int(zug.get("pv0", 0))] if satt else tr("Rast ohne Proviant: Das Heer hungert, Tempo und Moral sinken."))
	return true

## Wo ein Mann bei der Rast sitzt: Kreis ums Feuer
func sitz(zug: Dictionary, i: int, n: int) -> Vector3:
	var a := TAU * i / maxi(n, 1); var q: Vector3 = zug["p"] + Vector3(cos(a), 0, sin(a)) * (2.5 + 0.09 * n)
	return Vector3(q.x, world.h(q.x, q.z), q.z)

func _aufbauen(zug: Dictionary) -> void:
	_deko = Node3D.new(); add_child(_deko); var p: Vector3 = zug["p"]
	var f: Node3D = Pieces.campfire(); f.position = Vector3(p.x, world.h(p.x, p.z), p.z); _deko.add_child(f)
	for e in [["Bag", Vector3(0.95, 0, 0.5), 0.5], ["Bucket_Wooden_1", Vector3(-0.9, 0, 0.6), 0.4]]:
		var q: Vector3 = p + e[1]; var m: Node3D = Pieces.fit(Pieces.PR + String(e[0]) + ".gltf", e[2], e[2]); q.y = world.ground_span(q.x - 0.3, q.z - 0.3, q.x + 0.3, q.z + 0.3).x; m.position = q; _deko.add_child(m)

func _abbauen(us: Array) -> void:
	if is_instance_valid(_deko): _deko.queue_free()
	for u in us: if is_instance_valid(u): sitzen(u, false)

## Hinsetzen: Waffen und Schild ablegen (ausgeblendet), beim Aufstehen wieder nehmen
func sitzen(u, an: bool) -> void:
	if u.has_meta("rast") == an: return
	if an: u.set_meta("rast", true)
	else: u.remove_meta("rast"); u.model.position.y = 0.0
	for b in u.model.find_children("*", "BoneAttachment3D", true, false):
		if String(b.bone_name).to_lower().contains("hand") or String(b.bone_name).to_lower().contains("arm"): b.visible = not an

## Marsch überspringen: Weg, Zeit, Hunger, Durst und Rasten werden verrechnet, als wäre man gelaufen
func ueberspringen() -> void:
	var F = world.laufbahn.feldzug; var zug: Dictionary = F.zug
	if not F.an() or int(zug["st"]) != F.MARSCH: return
	if world.creatures.hostile_near(world.player.global_position, 25.0): return world.toast("Jetzt nicht: Feinde sind in der Nähe!")
	var pl: Dictionary = F.ort(); var weg: Array = zug["weg"] if not (zug["weg"] as Array).is_empty() else world.roads.route(zug["p"], pl["pos"])
	var p: Vector3 = zug["p"]; var l := 0.0; var dir: Vector3 = zug["dir"]
	for q in weg:
		while p.distance_to(q) > 1.0 and Vector2(pl["pos"].x - p.x, pl["pos"].z - p.z).length() > 72.0:
			var s := minf(1.0, p.distance_to(q)); dir = ((q - p) * Vector3(1, 0, 1)).normalized()
			p = p.move_toward(q, s); l += s
		if Vector2(pl["pos"].x - p.x, pl["pos"].z - p.z).length() <= 72.0: break
	if l < 20.0: return world.toast("Ihr seid fast da.")
	if zug.has("rast"): zug.erase("rast"); _abbauen(zug["u"])
	if not zug.has("rz"): zug["rz"] = rasten(l)
	var s = world.surv; var zeit: float = 0.0; var fehlt := maxi(0, int(zug["rz"]) - int(zug.get("rn", 0)))
	for i in fehlt + 1:   # Teilstück laufen, dann essen
		var z: float = l / (fehlt + 1) / (F.TEMPO * tempo(zug)) + (RAST_S if i < fehlt else 0.0)
		zeit += z; s.hun -= z * HUNGER_S; s.thr -= z * DURST_S; schutz(s)
		if i < fehlt: mahlzeit(zug)
	world.tod = minf(world.tod + zeit * world.tod_speed, maxf(world.tod, 0.74)); world._apply_tod()
	p.y = world.h(p.x, p.z); zug["p"] = p; zug["dir"] = dir; zug["weg"] = []
	for i in F._truppe().size(): var q: Vector3 = F._reihe(i); zug["u"][i].position = Vector3(q.x, world.h(q.x, q.z), q.z); zug["u"][i].yaw = atan2(dir.x, dir.z)
	var ich: Vector3 = p - dir * 0.5; world.player.global_position = Vector3(ich.x, world.h(ich.x, ich.z) + 0.2, ich.z); world.player.velocity = Vector3.ZERO; world.player.yaw = atan2(-dir.x, -dir.z)
	s.changed.emit()
	world.toast((tr("Angekommen nach %d Minuten. Proviant %d/%d.") % [maxi(1, roundi(zeit / 60.0)), int(zug["pv"]), int(zug.get("pv0", 0))]) + ("" if moral(zug) >= 1.0 else " " + tr("Das Heer hungert (Moral %d %%).") % int(moral(zug) * 100.0)))

## Hunger drückt auf die Kampfkraft (feldzug._angriff)
func vor_der_schlacht(zug: Dictionary, us: Array) -> void:
	_abbauen(us); var m := moral(zug)
	if m >= 1.0: return
	for u in us: u.spec = u.spec.duplicate(); u.spec["dmg"] = float(u.spec.get("dmg", 8.0)) * m; u.hp *= m

func proviant_text(zug: Dictionary) -> String:
	if not zug.has("pv"): return ""
	return " · " + (tr("Rast (noch %d s)") % ceili(float(zug["rast"])) if zug.has("rast") else tr("Proviant %d/%d") % [int(zug["pv"]), int(zug.get("pv0", 0))]) + ("" if moral(zug) >= 1.0 else " · " + tr("Moral %d %%") % int(moral(zug) * 100.0))

# ---------- Hauptmann ----------
func reden(npc) -> void:
	var ui = world.ui; var L = world.laufbahn
	var body: VBoxContainer = ui.window(npc.nm, "_swords", 700.0, _heim()["nm"])
	if not im_dienst():
		body.add_child(ui.lbl(tr("„Leg erst den Eid ab, dann sorge ich für dich.“") if not L.herrscher() else tr("„Zu Befehl, Herr!“"), 17)); return
	body.add_child(ui.card_row("bread", "Ration", tr("%d bereit. Macht satt, löscht den Durst und füllt den Schlauch.") % offen, {}, "Abholen", offen > 0, func(): ui.close_window(); ration()))
	if L.rang < NACHSCHUB[0]: body.add_child(ui.lbl(tr("Ab dem Rang %s bekommst du Nachschub-Aufgaben.") % tr(String(L.raenge()[NACHSCHUB[0]][0])), 14, ui.UT.TEXT_DIM)); return
	if L.rang > NACHSCHUB[1]: body.add_child(ui.lbl(tr("Den Proviant für Feldzüge planst du jetzt selbst (Tab → Reich)."), 14, ui.UT.TEXT_DIM)); return
	if not auf.is_empty():
		var fertig: bool = auf["k"] == "essen" and hat_essen(10)
		body.add_child(ui.card_row("_quest", "Deine Aufgabe", text(), {}, "Abgeben" if fertig else "Abbrechen", true, func(): ui.close_window(); (abgeben() if fertig else abbrechen()))); return
	for k in AUFGABEN:
		if int(getan.get(k, -1)) == int(world.creatures.day): continue
		if k == "karren" and _karren_ziel() < 0: continue
		body.add_child(ui.card_row({"essen": "bread", "wasser": "wsk", "karren": "_anchor"}[k], {"essen": "Essen besorgen", "wasser": "Wasser für die Truppe", "karren": "Karren begleiten"}[k],
			tr({"essen": "Bring 10 Essen für die Truppe", "wasser": "Trag zwei Eimer vom Brunnen", "karren": "Bring den Nachschub sicher ans Ziel"}[k]) + " · " + tr("+%d Verdienst, %d Münzen") % [LOHN_V, LOHN_M], {}, "Annehmen", true, func(): ui.close_window(); annehmen(k)))

func _karren_ziel() -> int:   # nächster anderer Ort des eigenen Reichs
	var L = world.laufbahn; var bi := -1; var bd := 1e9; var c: Vector3 = _heim()["pos"]
	for i in world.realm.places.size():
		var pl: Dictionary = world.realm.places[i]
		if i == L.heim or not L.eigener_ort(pl): continue
		var d := c.distance_to(pl["pos"]); if d < bd: bd = d; bi = i
	return bi

func annehmen(k: String) -> void:
	auf = {"k": k, "tag": int(world.creatures.day)}
	if k == "wasser" and (world.arbeit.an() or not world.arbeit.beginnen(_heim(), "brunnen", ["coin", LOHN_M])):
		auf = {}; return world.toast("Mach erst deine andere Arbeit fertig.")
	if k == "karren": auf["ti"] = _karren_ziel(); _karren_los()
	world.sound.ui("ok"); world.toast(text())

func _karren_los() -> void:
	var pl := _heim(); var z: Dictionary = world.realm.places[int(auf["ti"])]; var a: Vector3 = pl.get("door", pl["pos"])
	if auf.has("x"): a = Vector3(auf["x"], 0, auf["z"])
	a.y = world.h(a.x, a.z); karren = world.creatures.karawane(a, {"nm": tr("Nachschub")}); karren.route = world.roads.route(a, z["pos"]); karren.home = z.get("door", z["pos"]); karren.spec = karren.spec.duplicate(); karren.set_meta("amb_chk", true); karren.set_meta("nachschub", true)
	auf["l"] = a.distance_to(z["pos"]); _ueberfall = auf.has("x"); _raeuber = []

func _karren_tick() -> void:
	if karren == null: return _karren_los()   # nach dem Laden
	if not is_instance_valid(karren) or not karren.alive(): world.toast("Der Karren ist verloren. Der Hauptmann schickt morgen einen neuen."); getan["karren"] = int(world.creatures.day); auf = {}; karren = null; return
	var z: Vector3 = world.realm.places[int(auf["ti"])]["pos"]; var d: float = karren.position.distance_to(z); var ich: float = karren.position.distance_to(world.player.global_position)
	auf["x"] = karren.position.x; auf["z"] = karren.position.z
	_raeuber = _raeuber.filter(func(b): return is_instance_valid(b) and b.alive())
	karren.spec["walk"] = 0.0 if ich > 28.0 or not _raeuber.is_empty() else 2.2   # wartet auf dich und solange Räuber da sind
	if not _ueberfall and d < float(auf["l"]) * 0.5 and ich < 28.0:
		_ueberfall = true
		for s in [-1.0, 1.0]:
			var q: Vector3 = karren.position + Vector3(cos(karren.yaw), 0, -sin(karren.yaw)) * 13.0 * s
			if world.walkable(q): q.y = world.h(q.x, q.z); var b = world.creatures.spawn("dieb", q); b.aggro = true; _raeuber.append(b)
		if not _raeuber.is_empty(): world.toast("⚔ Räuber wollen den Nachschub! Verteidige den Karren.")
	if d < maxf(16.0, float(world.realm.places[int(auf["ti"])].get("wallR", 24.0)) + 10.0) and _raeuber.is_empty(): var k = karren; karren = null; world.creatures.remove(k); _lohn("karren")

func abgeben() -> void:
	if auf.get("k", "") != "essen" or not hat_essen(10): return
	nimm_essen(10); _lohn("essen")

## Eimer getragen (arbeit._lohn): der Münzlohn kam schon von dort
func wasser_fertig() -> void: if auf.get("k", "") == "wasser": _lohn("wasser")

func _lohn(k: String) -> void:
	auf = {}; getan[k] = int(world.creatures.day)
	if k != "wasser": world.surv.add("coin", LOHN_M, false)
	world.sound.ui("ok"); world.laufbahn.verdienst(LOHN_V, "Nachschub gesichert"); world.surv.save_game()

func abbrechen() -> void:
	if auf.get("k", "") == "wasser" and world.arbeit.an(): world.arbeit.aufhoeren()
	if is_instance_valid(karren): world.creatures.remove(karren)
	karren = null; auf = {}

func text() -> String:
	match auf.get("k", ""):
		"essen": return tr("Nachschub: Bring %s 10 Essen") % (hauptmann.nm if is_instance_valid(hauptmann) else tr("Hauptmann"))
		"wasser": return tr("Nachschub: Trag Wasser für die Truppe")
		"karren": return tr("Nachschub: Begleite den Karren nach %s") % world.realm.places[int(auf["ti"])]["nm"]
	return ""

## Ziel fürs Marker-Dreieck
func ziel() -> Vector3:
	match auf.get("k", ""):
		"karren": if is_instance_valid(karren): return karren.global_position + Vector3(0, 2.6, 0)
		"essen": if is_instance_valid(hauptmann) and hat_essen(10): return hauptmann.global_position + Vector3(0, 2.4, 0)
	return Vector3.INF

func save_state() -> Dictionary: return {"o": offen, "s": _slot, "a": auf, "g": getan}
func load_state(d: Dictionary) -> void:
	if is_instance_valid(karren): world.creatures.remove(karren)
	karren = null; offen = int(d.get("o", 1)); _slot = int(d.get("s", -1)); getan = d.get("g", {}); auf = d.get("a", {})
	if auf.has("ti") and int(auf["ti"]) >= world.realm.places.size(): auf = {}
