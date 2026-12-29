extends Node
const SchildMod := preload("res://scripts/schild_mod.gd")
## Feldzüge im Volk-Modus (27.12., Wunsch des Besitzers): ab Legionär ruft dein Reich dich zum Heer.
## Sammeln → gemeinsam marschieren (Straße) → Burg stürmen (am Tor als Schildkröte) → Verdienst und Beute. Wer nicht mitgeht, verliert nichts.
## Ab Legat wählst du das Ziel selbst (HTML „Feldzug planen“). Wird ein Ort deines Reichs angegriffen, wirst du dorthin gerufen.
## Die Schlacht selbst läuft über realm._battle_start/_battle_tick, ohne dich zieht das Heer als normaler Feldzug (realm.camps) weiter.

enum {SAMMELN, MARSCH, SCHLACHT, WEHR}
## Heergröße: wächst mit deinem Rang, begrenzt durch die Grafikstufe (jeder Mann kostet Leistung)
func mann() -> int: return mini([9, 9, 9, 12, 14, 16, 16][clampi(world.laufbahn.rang, 0, 6)], [9, 12, 16, 16][world.quality])
const TEMPO := 2.3          # m/s im Gleichschritt
const EILE := 4.0           # läufst du voraus, zieht die Legion nach
const LOHN := {"dabei": 10, "sieg": 25, "wehr": 20}
const PLANER := 5           # ab diesem Rang (Legat) wählst du das Ziel
var world
var zug := {}               # st, ti (Zielort), p (Sammel-/Marschpunkt), dir, t, n (Mann), u (Einheiten), dabei, weg
var _t := 150.0             # bis zum nächsten Ruf

func setup(w) -> void: world = w
func L_vs(): return world.laufbahn.vs
func an() -> bool: return not zug.is_empty()
func ort() -> Dictionary: return world.realm.places[int(zug["ti"])]
func _fern(p: Vector3) -> float:   # Abstand Spieler → Punkt (in der Höhle: unendlich)
	if world.caves and world.caves.current >= 0: return 1e9
	var pp: Vector3 = world.player.global_position; return Vector2(pp.x - p.x, pp.z - p.z).length()

# ---------- Rufen ----------
## Fremde Burgen, nächste zuerst; Königsburgen erst, wenn keine andere mehr steht
func ziele(von: Vector3) -> Array:
	var L = world.laufbahn
	var a: Array = world.realm.places.filter(func(q): return q["t"] == "f" and not q["own"] and not L.eigener_ort(q))
	if world.roads:   # nur Burgen, zu denen man trockenen Fußes kommt
		var da: Array = a.filter(func(q): return world.roads.erreichbar(von, q["pos"]))
		if not da.is_empty(): a = da
	var rb: Array = a.filter(func(q): return q.get("reb", false))
	if not rb.is_empty(): return rb   # Aufstände im eigenen Reich zuerst
	var b: Array = a.filter(func(q): return not q.get("cap", false))
	if not b.is_empty(): a = b
	a.sort_custom(func(x, y): return (x["pos"] as Vector3).distance_squared_to(von) < (y["pos"] as Vector3).distance_squared_to(von))
	return a

func rufen(pl = null) -> bool:
	var L = world.laufbahn; var pp: Vector3 = world.player.global_position
	var meine: Array = world.realm.places.filter(func(q): return L.eigener_ort(q))
	if meine.is_empty(): return false
	meine.sort_custom(func(x, y): return (x["pos"] as Vector3).distance_squared_to(pp) < (y["pos"] as Vector3).distance_squared_to(pp))
	var von: Vector3 = meine[0]["pos"]
	if pl == null:
		var z := ziele(von)
		if z.is_empty(): return false
		pl = z[0]
	var dir: Vector3 = pl["pos"] - von; dir.y = 0; dir = dir.normalized()
	var p := _platz_vor(von, dir)
	zug = {"st": SAMMELN, "ti": world.realm.places.find(pl), "p": p, "dir": dir, "t": 120.0 + _fern(p) / 3.0, "n": mann(), "u": [], "dabei": false, "weg": []}
	world.ui.banner((tr("Schlag den Aufstand in %s nieder") if pl.get("reb", false) else tr("Feldzug gegen %s")) % pl["nm"], tr("Das Heer sammelt sich bei %s (%d m). Tritt an, wenn du mitgehen willst.") % [meine[0]["nm"], int(_fern(p))], "_swords", L.farbe())
	return true

## Freier, ebener Platz vor dem Ort für den Sammelplatz
func _platz_vor(c: Vector3, dir: Vector3) -> Vector3:
	var aus := 32.0   # vor der Mauer, nicht in der Stadt
	for o in world.realm.places: if o["pos"] == c: aus = maxf(32.0, float(o.get("wallR", 0.0)) + 8.0)
	for r in [aus, aus + 6.0, aus + 12.0, aus + 20.0]:
		for a in [0.0, 0.4, -0.4, 0.8, -0.8, 1.3, -1.3, 2.0, -2.0]:
			var q: Vector3 = c + dir.rotated(Vector3.UP, a) * r; q.y = world.h(q.x, q.z)
			var frei := true
			for k in 8:
				var e: Vector3 = q + Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * 3.5
				frei = frei and world.walkable(e) and absf(world.h(e.x, e.z) - q.y) < 1.5
			if frei and world.walkable(q): return q
	return c + dir * aus

## Ein fremdes Heer zieht gegen einen Ort deines Reichs (realm._realm_wars)
func wehr(ti: int, n: int) -> void:
	var pl: Dictionary = world.realm.places[ti]
	if an(): return world.toast(tr("⚔ Feinde ziehen gegen %s!") % pl["nm"])
	zug = {"st": WEHR, "ti": ti, "p": pl["pos"], "dir": Vector3.FORWARD, "t": 0.0, "n": 0, "u": [], "dabei": false, "weg": []}
	world.ui.banner(tr("%s wird angegriffen!") % pl["nm"], tr("%d Feinde sind unterwegs. Hilf bei der Verteidigung (%d m), wenn du kannst.") % [n, int(_fern(pl["pos"]))], "_swords", Color(0.85, 0.3, 0.25))

# ---------- Ablauf ----------
func _process(dt: float) -> void:
	var L = world.laufbahn
	if L == null or not L.an() or world.player == null: return
	if not an():
		if L.rang < 1 or L.herrscher(): return
		_t -= dt
		if _t > 0.0 or world.player_dead or not world.is_day() or (world.caves and world.caves.current >= 0) or not world.realm.battle.is_empty() or (world.angriff and not world.angriff.wave.is_empty()): return
		var w = L.weg   # der erste Feldzug geht gegen die Burg aus dem Brief
		var erste = world.realm.places[w.fb] if w.laeuft() and w.fb >= 0 and not world.realm.places[w.fb]["own"] and not L.eigener_ort(world.realm.places[w.fb]) else null
		if not rufen(erste): _t = 120.0
		return
	match int(zug["st"]):
		SAMMELN: _sammeln(dt)
		MARSCH: _marsch(dt)
		SCHLACHT: _schlacht()
		WEHR: _wehr()

func _truppe() -> Array:
	zug["u"] = (zug["u"] as Array).filter(func(u): return is_instance_valid(u) and u.alive())
	return zug["u"]

func _aufstellen() -> void:
	var L = world.laufbahn
	for i in int(zug["n"]):
		var q := _reihe(i); q.y = world.h(q.x, q.z)
		var u = world.creatures.spawn("ritter" if i == 0 else "soldat", q, {"volk": L.v, "herald": L.farbe()})
		u.set_meta("fz", true); u.yaw = atan2(zug["dir"].x, zug["dir"].z); zug["u"].append(u)

func _sammeln(dt: float) -> void:
	var d := _fern(zug["p"])
	if (zug["u"] as Array).is_empty():
		if d < 140.0: _aufstellen()
	elif _truppe().is_empty(): return _ende()   # am Sammelplatz überfallen und gefallen
	if d < 12.0 and not zug["dabei"] and not world.player_dead:
		zug["dabei"] = true; zug["t"] = minf(zug["t"], 10.0); L_vs().ausgeben(zug)
		world.toast(tr("Du bist angetreten: gegessen, Schlauch voll. Abmarsch nach %s in 10 Sekunden.") % ort()["nm"])
	zug["t"] = float(zug["t"]) - dt
	if zug["t"] > 0.0: return
	if not zug["dabei"] or d > 60.0: return _ohne_dich()
	zug["st"] = MARSCH; zug["n"] = _truppe().size()
	world.sound.ui("ok", 0.0)
	world.toast(tr("Das Heer marschiert! Dein Platz ist in der ersten Reihe."))

func _marsch(dt: float) -> void:
	var p: Vector3 = zug["p"]; var d := _fern(p); var pl := ort()
	if d > 170.0 or world.player_dead: return _ohne_dich()
	if (zug["u"] as Array).is_empty(): _aufstellen()   # nach dem Laden
	var us := _truppe()
	if us.is_empty(): return _ende()
	zug["n"] = us.size()
	if world.laufbahn.eigener_ort(pl):
		world.toast(tr("%s gehört inzwischen uns. Das Heer rückt ab.") % pl["nm"]); return _ende()
	if (zug["weg"] as Array).is_empty(): zug["weg"] = world.roads.route(p, pl["pos"]) if world.roads else [pl["pos"]]; zug["lw"] = world.roads._len([p] + zug["weg"])
	var weg: Array = zug["weg"]
	# Abkürzen: Wegpunkte hinter uns überspringen
	while weg.size() > 1 and (Vector2(weg[0].x - p.x, weg[0].z - p.z).length() < 3.0 or p.distance_squared_to(weg[1]) < (weg[0] as Vector3).distance_squared_to(weg[1])): weg.pop_front()
	var ri: Vector3 = weg[0] - p; ri.y = 0
	var pp: Vector3 = world.player.global_position; var vor: float = Vector3(pp.x - p.x, 0, pp.z - p.z).dot(zug["dir"])
	var m := Vector3.ZERO
	for u in us: m += u.position
	m /= us.size()
	var halt: bool = (d > 30.0 and vor < 0.0) or Vector2(m.x - p.x, m.z - p.z).length() > 13.0   # auf dich bzw. auf Kämpfende warten
	if halt and world.h(p.x, p.z) < world.WATER_H: halt = false   # nie im Wasser stehen bleiben, die Männer rücken am Ufer nach
	var rl := maxf(float(zug.get("lw", 0.0)), Vector2(pl["pos"].x - p.x, pl["pos"].z - p.z).length())   # noch zu laufen
	if (zug.has("rast") or not halt) and L_vs().rast(zug, us, dt, rl): return   # Rast: essen und trinken (versorgung.gd)
	if not halt and ri.length() > 0.1:
		zug["dir"] = (zug["dir"] as Vector3).slerp(ri.normalized(), clampf(dt * 2.0, 0.0, 1.0)).normalized() if absf((zug["dir"] as Vector3).dot(ri.normalized())) < 0.999 else ri.normalized()
		var v: float = (EILE if vor > 9.0 else TEMPO) * L_vs().tempo(zug)
		if world.h(p.x, p.z) < world.WATER_H: v *= 3.0
		zug["lw"] = float(zug.get("lw", 0.0)) - minf(v * dt, ri.length()); p += ri.normalized() * minf(v * dt, ri.length()); p.y = world.h(p.x, p.z); zug["p"] = p
	var rest: Vector3 = pl["pos"] - p; rest.y = 0
	if rest.length() < 60.0 and world.realm.battle.is_empty(): _angriff(pl, us)

func _angriff(pl: Dictionary, us: Array) -> void:
	var D = world.diplomacy; var i: int = zug["ti"]
	zug["reb"] = pl.get("reb", false)
	D.allied.erase(i); D.truce.erase(i); D.war[i] = true; D.rel[i] = mini(-40, int(D.rel.get(i, 0)))
	zug["st"] = SCHLACHT; L_vs().vor_der_schlacht(zug, us)
	world.realm._battle_start(pl, world.laufbahn.reich, us)
	if pl.has("gate"): zug["p"] = us[0].get_meta("btgoal"); zug["dir"] = ((pl["gate"] - zug["p"]) * Vector3(1, 0, 1)).normalized()

func _schlacht() -> void:
	var B: Dictionary = world.realm.battle; var pl := ort()
	if not B.is_empty() and B["pl"] == pl: return
	if _fern(pl["pos"]) > 130.0: return _ende()
	var L = world.laufbahn
	if L.eigener_ort(pl):
		var geld := 20 + 10 * int(L.rang)
		for u in _truppe(): u.home = pl["pos"]
		world.surv.add("coin", geld, false)
		var auf: bool = zug.get("reb", false)
		world.ui.banner((tr("Der Aufstand in %s ist niedergeschlagen") if auf else tr("Sieg! %s gehört uns")) % pl["nm"], tr("+%d Verdienst  ·  Beute: %d Münzen") % [LOHN["dabei"] + LOHN["sieg"], geld], "_crown", L.farbe())
		_ende(); L.verdienst(LOHN["dabei"] + LOHN["sieg"])
	else:
		world.ui.banner(tr("Der Sturm auf %s ist gescheitert") % pl["nm"], tr("+%d Verdienst, weil du dabei warst") % LOHN["dabei"], "_swords", Color(0.8, 0.3, 0.25))
		_ende(); L.verdienst(LOHN["dabei"])

func _wehr() -> void:
	var R = world.realm; var pl := ort(); var ti: int = zug["ti"]; var L = world.laufbahn
	if not R.battle.is_empty() and R.battle["pl"] == pl:
		if _fern(pl["pos"]) < 90.0: zug["dabei"] = true
		return
	if L.eigener_ort(pl) and R.camps.any(func(c): return int(c["ti"]) == ti):
		for c in R.camps: if int(c["ti"]) == ti and not (c["units"] as Array).is_empty() and (_fern(c["p"]) < 40.0 or (_fern(pl["pos"]) < 90.0 and (c["p"] as Vector3).distance_to(pl["pos"]) < 90.0)): zug["dabei"] = true   # vor dem Ort abgefangen (am Lager oder im Ort dabei)
		return
	var da: bool = zug["dabei"]
	_ende()
	if da and L.eigener_ort(pl): L.verdienst(LOHN["wehr"], "Ort verteidigt")

## Du bist nicht dabei: die Legion zieht als normales Heer weiter (Ausgang wie jeder Reichskrieg)
func _ohne_dich() -> void:
	var R = world.realm; var us := _truppe()
	L_vs()._abbauen(us)
	for u in us: u.remove_meta("fz"); R._mark_unit(u, ort())
	R.camps.append({"k": world.laufbahn.reich, "ti": zug["ti"], "p": zug["p"], "units": us, "n": maxi(int(zug["n"]), 1)})
	world.toast(tr("Das Heer zieht ohne dich nach %s.") % ort()["nm"])
	zug["u"] = []; _ende()

func _ende() -> void:
	L_vs()._abbauen(zug["u"])
	for u in _truppe():
		u.remove_meta("fz"); u.raid = false; SchildMod.an_figur(u, 0)
		if int(zug["st"]) != SCHLACHT: get_tree().create_timer(40.0).timeout.connect(func(): if is_instance_valid(u): world.creatures.remove(u))   # nach einer Schlacht räumt realm auf
	var da: bool = zug.get("dabei", false); var gek: bool = int(zug["st"]) == SCHLACHT
	zug = {}; _t = randf_range(300.0, 480.0); world.laufbahn.weg.feldzug_ende(da, gek)

func zurueckrufen() -> void:
	if not an() or int(zug["st"]) > MARSCH: return
	world.toast(tr("Das Heer kehrt um.")); _ende()

# ---------- Ordnung ----------
func dicht() -> bool: return an() and int(zug["st"]) == SCHLACHT and world.realm.gate_closed(ort())
## Spieler steht im Block der Schildkröte
func geschuetzt() -> bool: return dicht() and _fern(zug["p"]) < 2.6

## Reihen des Heers: 3 Mann breit, große Heere 4
func _breit() -> int: return 4 if (zug["u"] as Array).size() > 9 else 3

func _reihe(i: int) -> Vector3:
	var fw: Vector3 = zug["dir"]; var sd := Vector3(-fw.z, 0, fw.x); var p: Vector3 = zug["p"]
	var w := _breit(); var mi := (w - 1) * 0.5
	if dicht(): return p - fw * float(i / w) * 1.05 + sd * (i % w - mi) * 1.0   # eng, aber ohne dass sich Schilde durchdringen
	if i == 0: return p + fw * 2.4   # Anführer
	var k := i if i >= 2 else 0      # Platz 1 (Mitte der ersten Reihe) bleibt für dich frei
	return p - fw * float(k / w) * 1.8 + sd * (k % w - mi) * 1.5

# ---------- Automatisch mitlaufen ----------
var auto := false
var _autofest := 0.0
func marsch() -> bool: return an() and int(zug["st"]) == MARSCH
func auto_an(ein: bool, warum := "") -> void:
	auto = ein and marsch(); _autofest = 0.0
	world.toast(warum if warum != "" else ("Du läufst automatisch mit. Selbst steuern beendet das." if auto else "Du läufst wieder selbst."))

## Laufrichtung des Spielers zu seinem Platz in der ersten Reihe (player._physics_process)
func mitlaufen(pl, dir: Vector3, dt: float) -> Vector3:
	if not marsch(): auto = false; return dir
	if dir.length() > 0.1: auto_an(false); return dir
	if world.creatures.nearest_hostile(pl.global_position, 12.0) != null: auto_an(false, "Feinde! Du übernimmst."); return dir
	var z: Vector3 = _reihe_spieler(); var d := Vector3(z.x - pl.global_position.x, 0, z.z - pl.global_position.z); var l := d.length()
	if world.touch == null or world.touch.look_id < 0: pl.yaw = lerp_angle(pl.yaw, atan2(-zug["dir"].x, -zug["dir"].z), clampf(dt * 1.2, 0.0, 1.0))   # rechter Daumen darf frei umsehen
	if l < 0.5: _autofest = 0.0; return Vector3.ZERO
	_autofest = _autofest + dt if l > 6.0 and Vector2(pl.velocity.x, pl.velocity.z).length() < 0.4 else 0.0
	if _autofest > 4.0: _autofest = 0.0; pl.global_position = Vector3(z.x, world.h(z.x, z.z) + 0.2, z.z)   # hängt fest: aufrücken wie die Männer (schritt)
	return d / l * clampf(l / 2.0, 0.25, 1.0)

func _reihe_spieler() -> Vector3:   # Platz 1, den _reihe frei lässt
	var fw: Vector3 = zug["dir"]; return zug["p"] + Vector3(-fw.z, 0, fw.x) * (1.0 - (_breit() - 1) * 0.5) * 1.5

## Verhalten eines Legionärs im Zug (creature._hostile)
func schritt(u) -> void:
	if not an(): u.remove_meta("fz"); return
	u.aware = 0.0; u.alert = false; var nr := maxi((zug["u"] as Array).find(u), 0)
	var p: Vector3 = zug["p"]; var f = world.creatures.nearest_hostile(u.position, 14.0 if not dicht() else (7.0 if nr >= (zug["u"] as Array).size() - 3 else 2.4))   # im Schildblock lösen sich nur die letzten drei, sonst löst eine Torwache den ganzen Block auf
	if f and dicht() and f.position.distance_to(ort()["pos"]) < float(ort().get("R", 20.0)) - 1.0: f = null   # hinter der Mauer
	if f and dicht() and nr < (zug["u"] as Array).size() - 3 and Vector2(_reihe(nr).x - u.position.x, _reihe(nr).z - u.position.z).length() > 1.5: f = null   # nicht aus dem Block locken lassen
	if f and f.position.distance_to(p) < 24.0:
		L_vs().sitzen(u, false)
		var fp: Vector3 = f.global_position; SchildMod.an_figur(u, 0); u._chase(f, Vector2(fp.x - u.position.x, fp.z - u.position.z).length(), fp); return
	u.foe = null
	var rast: bool = zug.has("rast")
	var z: Vector3 = _reihe(nr) if not rast else L_vs().sitz(zug, nr, (zug["u"] as Array).size()); var d := Vector2(z.x - u.position.x, z.z - u.position.z).length()
	SchildMod.an_figur(u, (1 if nr < _breit() else 2) if dicht() and d < 2.0 else 0)
	if d > (0.35 if dicht() else 0.7):
		u._steer_to(z, clampf(d * 1.6, 1.0, 4.8)); u.state = "wander"
		if d < float(u.get_meta("ad", 1e9)) - 0.5: u.set_meta("ad", d); u.set_meta("at", 0.0)
		else:   # hängt fest: nach 4 s ohne Fortschritt aufrücken
			u.set_meta("at", float(u.get_meta("at", 0.0)) + get_process_delta_time())
			if float(u.get_meta("at")) > 4.0 and d > 8.0 and world.h(z.x, z.z) > world.WATER_H: u.position = Vector3(z.x, world.h(z.x, z.z), z.z); u.set_meta("ad", 1e9)
	else:
		u.speed = 0.0; u.state = "idle"; u.set_meta("ad", 1e9); u.yaw = lerp_angle(u.yaw, atan2(zug["dir"].x, zug["dir"].z) if not rast else atan2(p.x - u.position.x, p.z - u.position.z), 0.15)
	L_vs().sitzen(u, rast and d <= 0.9)

# ---------- Anzeige ----------
func ziel() -> Vector3:   # Wegweiser
	if not an(): return Vector3.INF
	return (zug["p"] if int(zug["st"]) != SCHLACHT or dicht() else ort()["pos"]) + Vector3(0, 2.0, 0)

func text() -> String:
	if not an(): return ""
	var nm: String = ort()["nm"]
	match int(zug["st"]):
		SAMMELN: return tr("Feldzug gegen %s: Tritt beim Heer an (noch %d s)") % [nm, int(zug["t"])]
		MARSCH: return tr("Marschiere mit dem Heer nach %s") % nm + L_vs().proviant_text(zug) + ("" if world.touch and world.touch.on else "  ·  " + tr("G automatisch, N überspringen"))
		SCHLACHT: return (tr("Bleib im Schildblock, bis das Tor von %s bricht") if dicht() else tr("Stürme %s und besiege die Besatzung")) % nm
	return tr("Verteidige %s") % nm

## Reich-Seite: laufender Feldzug, ab Legat Zielwahl
func karte(box: VBoxContainer) -> void:
	var L = world.laufbahn; var ui = world.ui
	if L.rang < 1: box.add_child(ui.lbl(tr("Ab dem Rang %s ruft dich dein Reich zu Feldzügen.") % tr(String(L.raenge()[1][0])), 14, ui.UT.TEXT_DIM)); return
	box.add_child(ui._section("Feldzug", "Mitgehen +10 Verdienst, Sieg +25, einen Ort verteidigen +20"))
	if an():
		var weg: bool = L.rang >= PLANER and int(zug["st"]) <= MARSCH
		box.add_child(ui.card_row("_swords", ort()["nm"], text(), {}, "Zurückrufen" if weg else "", true, func(): zurueckrufen(); ui.close_window()))
		if int(zug["st"]) == MARSCH: box.add_child(ui.card_row("_map", "Marsch überspringen", "Rasten, Essen, Trinken und Zeit werden verrechnet", {}, "Überspringen", true, func(): ui.close_window(); if ui.open: ui.toggle(); L_vs().ueberspringen()))
		return
	if L.rang < PLANER: box.add_child(ui.lbl(tr("Gerade ruht das Heer. Ab dem Rang %s wählst du das Ziel selbst.") % tr(String(L.raenge()[PLANER][0])), 14, ui.UT.TEXT_DIM)); return
	var pp: Vector3 = world.player.global_position; var staerke: float = mann() + world.realm.army_alive().size()
	for pl in ziele(pp).slice(0, 5):
		var g: int = (pl.get("guards", []) as Array).filter(func(q): return is_instance_valid(q) and q.alive()).size()
		var q: float = staerke / maxf(1.0, g + 4.0)
		var ch: String = tr("gut") if q >= 1.5 else (tr("offen") if q >= 0.9 else tr("schlecht"))
		box.add_child(ui.card_row("_realm", pl["nm"], tr("%d m · Besatzung %d · Chance %s") % [int(_fern(pl["pos"])), g, ch], {}, "Angreifen", world.realm.battle.is_empty(), func(): ui.close_window(); L_vs().planen(pl)))

# ---------- Spielstand ----------
func save_state() -> Dictionary:
	if not an(): return {"t": _t}
	return {"t": _t, "st": mini(int(zug["st"]), MARSCH) if int(zug["st"]) != WEHR else WEHR, "ti": zug["ti"], "p": [zug["p"].x, zug["p"].z], "dir": [zug["dir"].x, zug["dir"].z], "zt": zug["t"], "n": _truppe().size() if not (zug["u"] as Array).is_empty() else zug["n"], "da": zug["dabei"], "pv": zug.get("pv", -1), "pv0": zug.get("pv0", 0), "hu": zug.get("hunger", 0), "rn": zug.get("rn", 0), "rz": zug.get("rz", 0), "lang": zug.get("lang", 0.0)}

func load_state(d: Dictionary) -> void:
	_t = float(d.get("t", 150.0)); zug = {}
	if not d.has("ti") or int(d["ti"]) >= world.realm.places.size(): return
	var p := Vector3(d["p"][0], 0, d["p"][1]); p.y = world.h(p.x, p.z)
	zug = {"st": int(d["st"]), "ti": int(d["ti"]), "p": p, "dir": Vector3(d["dir"][0], 0, d["dir"][1]), "t": float(d["zt"]), "n": int(d["n"]), "u": [], "dabei": bool(d["da"]), "weg": []}
	if int(d.get("pv", -1)) >= 0: zug.merge({"pv": int(d["pv"]), "pv0": int(d["pv0"]), "hunger": int(d["hu"]), "rn": int(d["rn"])})
	if int(d.get("rz", 0)) > 0: zug["rz"] = int(d["rz"]); zug["lang"] = float(d["lang"])
