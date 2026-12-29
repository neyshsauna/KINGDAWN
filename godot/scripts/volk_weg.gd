extends Node
## Leitfaden im Volk-Modus (28.12., Wunsch des Besitzers): kleine Geschichte Schritt für Schritt, vom Bürger bis zum ersten Feldzug.
## Der nächste Schritt steht in der Ziel-Karte, die Raute zeigt den Weg. Fenster gibt es nur, wenn man jemanden anspricht.
## Gespeichert in laufbahn.save_state()["weg"]; Stände ohne das Feld gelten als „Geschichte vorbei“.

enum {ANFANG, HELFEN, MEISTER, PUPPE, DUELL, MELDEN, DIEB, BRIEF, FELDZUG, FERTIG}
const TREFFER := 6
const NAMEN := {"rom": "Brutus", "osm": "Kemal"}
var world
var st := FERTIG
var n := 0                 # Treffer an der Puppe
var dz := []               # Versteck des Diebs [x, z]
var fb := -1               # feindliche Burg aus dem Brief = Ziel des ersten Feldzugs
var meister                # Waffenmeister (Bewohner der Heimat)
var platz := Vector3.INF   # Übungsplatz
var gegner: Node3D        # Waffenmeister im Übungskampf
var _t := 0.0

func setup(w) -> void: world = w
func laeuft() -> bool: return world.laufbahn.an() and st < FERTIG
func ort() -> Dictionary: return world.realm.places[world.laufbahn.heim]
func vorsteher() -> Variant: return world.quests.giver(ort())
func _nm(npc) -> String: return String(npc.nm) if is_instance_valid(npc) else tr("Vorsteher")

func beginnen() -> void: world.laufbahn.vs.load_state({}); st = ANFANG; n = 0; dz = []; fb = -1; aufbauen()

# ---------- Übungsplatz ----------
## Ebener, freier Platz am Dorfrand: zwei Strohpuppen, Waffenständer, Waffenmeister
func aufbauen() -> void:
	if platz != Vector3.INF or world.laufbahn.heim < 0: return
	var c: Vector3 = ort()["pos"]; var best := Vector3.INF; var bw := 1e9
	for r: float in [9.0, 11.0, 13.0, 15.5, 18.0, 21.0, 24.0, 27.0]:
		for k in 20:
			var q: Vector3 = c + Vector3(cos(k * TAU / 20.0), 0, sin(k * TAU / 20.0)) * r
			var g: Vector2 = world.ground_span(q.x - 3.0, q.z - 3.0, q.x + 3.0, q.z + 3.0)
			var frei: bool = world.walkable(q)
			for j in 16:
				if not frei: break
				for rr in [1.6, 3.2]: frei = frei and world.walkable(q + Vector3(cos(j * TAU / 16.0), 0, sin(j * TAU / 16.0)) * rr)
			for sl in ort().get("slots", []): frei = frei and (c + Vector3(cos(sl[0]), 0, sin(sl[0])) * float(sl[1])).distance_to(q) > 7.5   # auch künftige Bauplätze
			for ln in ort().get("streets", []): for sp2 in ln: frei = frei and (sp2 as Vector3).distance_to(q) > 4.0
			for sp in ort().get("spots", []): frei = frei and (sp["p"] as Vector3).distance_to(q) > 4.0
			var w: float = (g.y - g.x) * 14.0 + r
			if frei and w < bw: bw = w; best = q
	platz = best if best != Vector3.INF else c + Vector3(6, 0, 6)
	platz.y = world.h(platz.x, platz.z)
	world.clear_veg_rect(platz, 0.0, 3.4, 3.4)
	var zu := (platz - c) * Vector3(1, 0, 1); zu = zu.normalized()   # vom Dorf weg: Puppen stehen außen, man schaut vom Dorf darauf
	var sd := Vector3(-zu.z, 0, zu.x)
	for k in 2:
		var p: Vector3 = world.flacher_fleck(platz + zu * 1.6 + sd * (k * 2.6 - 1.3), 0.2)
		if p == Vector3.INF: p = platz + zu * 1.6 + sd * (k * 2.6 - 1.3); p.y = world.h(p.x, p.z)
		var u = world.creatures.spawn("strohpuppe", p); u.yaw = atan2(-zu.x, -zu.z); u.rotation.y = u.yaw; u.set_meta("puppe", true)
	var wq: Vector3 = world.flacher_fleck(platz - sd * 2.9, 0.55)
	if wq != Vector3.INF:
		var ws: Node3D = Moebel.knoten("Waffenstaender", false); ws.position = wq; ws.rotation.y = snappedf(atan2(sd.x, sd.z), PI * 0.5); add_child(ws)
		for m in ws.find_children("*", "GeometryInstance3D", true, false): (m as GeometryInstance3D).visibility_range_end = 90.0
		world.add_obstacle(wq, 0.6, 0.3, 1.6)
	var v: String = world.laufbahn.v; var mp := platz - zu * 1.2 + sd * 1.6
	meister = world.settlers.spawn({"nm": "Waffenmeister", "male": true, "rec": false, "volk": v, "look": {"male": true, "hair": "Buzzed", "hair_color": "grau", "role": "wache"}}, mp)
	meister.nm = tr("Waffenmeister %s") % NAMEN.get(v, "Brutus"); meister.villager = ort()["nm"]; meister.wander_home = mp; meister.set_meta("meister", true); meister.yaw = atan2(-zu.x, -zu.z)
	ort()["npcs"].append(meister)
	world.laufbahn.vs.aufstellen(platz - zu * 2.4 - sd * 1.4, atan2(-zu.x, -zu.z))

## Treffer auf eine Strohpuppe (creature.take_damage)
func getroffen(u) -> void:
	world.sound.play("chop", u.global_position + Vector3(0, 1, 0), -4.0, 0.8)
	var tw := create_tween(); var m: Node3D = u.model
	tw.tween_property(m, "rotation:x", -0.22, 0.07); tw.tween_property(m, "rotation:x", 0.12, 0.12); tw.tween_property(m, "rotation:x", 0.0, 0.16)
	if not laeuft() or st != PUPPE: return
	n += 1
	if n >= TREFFER: _weiter(DUELL, "Das sitzt! Sprich mit dem Waffenmeister.")

# ---------- Übungskampf ----------
func duell() -> void:
	if is_instance_valid(gegner): return
	var p: Vector3 = meister.position
	gegner = world.creatures.spawn("waffenmeister", p, {"volk": world.laufbahn.v, "herald": world.laufbahn.farbe(), "nm": meister.nm})
	gegner.set_meta("uebung", true); gegner.aggro = true; gegner.home = platz; gegner.yaw = meister.yaw
	meister.visible = false
	world.toast(tr("%s: „Los, zeig, was du kannst!“") % meister.nm)

## Ende des Übungskampfs: gewonnen, oder der Spieler ist fast besiegt (main: Tod wird abgefangen)
func duell_ende(sieg: bool) -> void:
	if not is_instance_valid(gegner): return
	var g = gegner; gegner = null
	meister.position = g.position; meister.yaw = g.yaw; meister.visible = true
	world.creatures.remove(g)
	world.surv.hp = maxf(world.surv.hp, 40.0); world.surv.changed.emit()
	if not sieg: world.toast(tr("%s: „Verschnauf kurz und versuch es noch mal.“") % meister.nm); return
	world.skills.gain("quest", 15)
	if st != DUELL: world.toast(tr("%s: „Guter Kampf!“") % meister.nm); return
	for t in ["spear", "shield"]: if not world.surv.owns(t): world.surv.give_tool(t)
	_nimm("spear")
	_weiter(MELDEN, "Bestanden! Du bekommst einen Speer und einen Schild.")

func _nimm(t: String) -> void:
	var i: int = world.surv.hotbar.find(t)
	if i >= 0: world.surv.sel = i; world.on_equip(t); world.surv.changed.emit()

# ---------- Ablauf ----------
func _weiter(s: int, t := "") -> void:
	st = s; world.sound.ui("ok")
	if t != "": world.toast(t)
	if world.goals: world.goals._tgt_t = 0.0
	world.surv.save_game()

## Eine Arbeit im Dorf ist erledigt (arbeit.gd)
func geholfen() -> void:
	if laeuft() and st == HELFEN: _weiter(MEISTER, "Gut gemacht! Jetzt lernst du kämpfen: Geh zum Waffenmeister.")

func _process(dt: float) -> void:
	_t += dt
	if _t < 0.5 or world == null or not world.laufbahn.an() or world.player == null: return
	_t = 0.0
	if is_instance_valid(gegner) and world.player.global_position.distance_to(platz) > 45.0: duell_ende(false)   # weggelaufen
	if not laeuft(): return
	var L = world.laufbahn
	if L.rang >= 1 and st < FELDZUG: st = FELDZUG   # anders aufgestiegen
	if st == FELDZUG and not L.feldzug.an():
		if L.feldzug.ziele(ort()["pos"]).is_empty() or L.herrscher(): _schluss()
		else: L.feldzug._t = minf(L.feldzug._t, 25.0)
	if st == DIEB and world.quests.dieb(Vector3(dz[0], 0, dz[1]), "weg"): _brief()

func _brief() -> void:
	var z: Array = world.laufbahn.feldzug.ziele(ort()["pos"])
	fb = world.realm.places.find(z[0]) if not z.is_empty() else -1
	world.quests.kampf_n += 1
	_weiter(BRIEF, tr("Du hast das Korn. Dabei liegt ein Brief mit dem Siegel von %s!") % world.realm.places[fb]["nm"] if fb >= 0 else tr("Du hast das Korn zurück!"))

## Feldzug vorbei (feldzug._ende)
func feldzug_ende(dabei: bool, gekaempft: bool) -> void:
	if laeuft() and st == FELDZUG and dabei and gekaempft: _schluss()

func _schluss() -> void:
	_weiter(FERTIG)
	world.toast(tr("Dein erster Feldzug liegt hinter dir. Jetzt gehst du deinen eigenen Weg: Aufträge, Feldzüge und der Thron am Ende."))

# ---------- Gespräche ----------
## Hat diese Figur gerade etwas zur Geschichte zu sagen?
func dran(npc) -> bool:
	if not world.laufbahn.an(): return false
	if npc == meister: return true
	return laeuft() and npc == vorsteher() and (st in [ANFANG, MELDEN, BRIEF] or (st == HELFEN and not world.arbeit.an()))

func rede(npc) -> void:
	var ui = world.ui; var L = world.laufbahn; var S = world.settlers
	var body: VBoxContainer = ui.window(npc.nm, "_story", 680.0, ort()["nm"])
	var sag := func(t: String) -> void:
		var l: Label = ui.lbl("„%s“" % t, 18); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 420; body.add_child(l)
	var soldat := tr(String(L.raenge()[1][0]))
	if npc == meister:
		if not is_instance_valid(meister): return
		if laeuft() and st == MEISTER:
			sag.call(tr("Du willst %s werden? Ich habe zwanzig Jahre gedient. Nimm das Holzschwert und triff die Strohpuppe.") % soldat)
			S.ui_row(body, "Holzschwert nehmen", tr("Triff die Puppe %d-mal") % TREFFER, func():
				ui.close_window()
				if not world.surv.owns("wsword"): world.surv.give_tool("wsword")
				_nimm("wsword"); n = 0; _weiter(PUPPE))
		elif laeuft() and st == PUPPE: sag.call(tr("Weiter! Noch %d Treffer.") % (TREFFER - n))
		elif laeuft() and st < MEISTER: sag.call(tr("Erst hilfst du im Dorf, dann bringe ich dir das Kämpfen bei."))
		else:
			sag.call(tr("Nicht schlecht. Jetzt gegen mich! Es ist nur eine Übung, niemand stirbt.") if st == DUELL else tr("Übung schadet nie. Noch eine Runde?"))
			S.ui_row(body, "Übungskampf", "Bis einer aufgibt", func(): ui.close_window(); duell())
		return
	match st:
		ANFANG:
			sag.call(tr("Willkommen in %s, %s! Hier fängt jeder klein an, auch der spätere Feldherr. Pack erst mit an, dann machen wir einen %s aus dir.") % [ort()["nm"], String(world.player_look.get("name", tr("Fremder"))), soldat])
			S.ui_row(body, "Ich packe mit an", "Hilf im Dorf und verdiene deine ersten Münzen", func(): ui.close_window(); _helfen())
		HELFEN:
			sag.call(tr("Es gibt noch genug zu tun."))
			S.ui_row(body, "Ich packe mit an", "Hilf im Dorf und verdiene deine ersten Münzen", func(): ui.close_window(); _helfen())
		MELDEN:
			sag.call(tr("Du kommst gerade recht. Heute Nacht hat ein Dieb unser Korn gestohlen. Er lagert vor dem Dorf und ist allein. Hol es zurück!"))
			S.ui_row(body, "Den Dieb stellen", "Nimm Speer und Schild mit", func(): ui.close_window(); var p: Vector3 = world.quests.dieb_ort(ort()); dz = [p.x, p.z]; _weiter(DIEB))
		BRIEF:
			sag.call((tr("Ein Brief aus %s! Sie planen einen Angriff auf uns. Das Heer muss ihnen zuvorkommen, und es braucht Leute wie dich.") % world.realm.places[fb]["nm"]) if fb >= 0 else tr("Gut gemacht! Das Heer braucht Leute wie dich."))
			S.ui_row(body, "Den Eid ablegen", tr("Du wirst %s und bekommst Schwert und Rüstung") % soldat, func(): ui.close_window(); eid())
	S.ui_row(body, "Aufträge und anderes", "", func(): world.quests.talk(npc, ort()))

func _helfen() -> void:
	st = HELFEN
	var pl := ort(); var da: Array = pl["spots"].map(func(s): return s["k"])
	for k in ["holz", "flick", "garten", "brunnen"]:
		if k in da and world.arbeit.beginnen(pl, k, ["coin", 8]): _weiter(HELFEN); return
	_weiter(MEISTER)   # Dorf ohne Arbeitsplätze: gleich zum Waffenmeister

func eid() -> void:
	var L = world.laufbahn
	st = FELDZUG; L.verdienst(maxi(0, int(L.raenge()[1][1]) - L.ver)); L.feldzug._t = 25.0
	_weiter(FELDZUG)

# ---------- Anzeige ----------
func ziel() -> Vector3:
	if not laeuft(): return Vector3.INF
	var kopf := func(c) -> Vector3: return (c.global_position if is_instance_valid(c) else (ort()["pos"] as Vector3)) + Vector3(0, 2.4, 0)
	match st:
		ANFANG, MELDEN, BRIEF: return kopf.call(vorsteher())
		HELFEN: return world.arbeit.ziel() if world.arbeit.an() else kopf.call(vorsteher())
		MEISTER, DUELL: return kopf.call(gegner if is_instance_valid(gegner) else meister)
		PUPPE: return platz + Vector3(0, 2.4, 0)
		DIEB: return Vector3(dz[0], world.h(dz[0], dz[1]) + 2.0, dz[1])
	return Vector3.INF   # Feldzug: eigener Wegweiser

func text() -> String:
	var L = world.laufbahn
	if not laeuft():
		if L.herrscher(): return tr("Du herrschst über das ganze Reich.")
		if L.bereit_fuer_thron(): return tr("Sprich in der Hauptstadt mit dem Herrscher – der Thron wartet.")
		return tr("Nächster Rang: %s (noch %d Verdienst)") % [tr(String(L.raenge()[L.rang + 1][0])), maxi(0, int(L.raenge()[L.rang + 1][1]) - L.ver)]
	match st:
		ANFANG: return tr("Du bist neu in %s. Sprich mit %s") % [ort()["nm"], _nm(vorsteher())]
		HELFEN: return tr("Hilf im Dorf mit: Geh zur Raute und pack an") if world.arbeit.an() else tr("Hol dir neue Arbeit bei %s") % _nm(vorsteher())
		MEISTER: return tr("Lerne kämpfen: Sprich mit %s") % _nm(meister)
		PUPPE: return tr("Triff die Strohpuppe mit dem Holzschwert (%d/%d)") % [n, TREFFER]
		DUELL: return tr("Besiege %s im Übungskampf") % _nm(meister)
		MELDEN: return tr("Du hast jetzt Speer und Schild. Melde dich bei %s") % _nm(vorsteher())
		DIEB: return tr("Stell den Dieb vor dem Dorf und hol das Korn zurück")
		BRIEF: return tr("Bring Korn und Brief zu %s") % _nm(vorsteher())
	if L.feldzug.an(): return tr("Dein erster Feldzug: Geh mit dem Heer")
	return tr("Du bist jetzt %s. Gleich ruft das Heer zum Feldzug") % tr(L.rangname()) if world.is_day() else tr("Du bist jetzt %s. Am Morgen ruft das Heer zum Feldzug") % tr(L.rangname())

func save_state() -> Dictionary: return {"st": st, "n": n, "dz": dz, "fb": fb}
func load_state(d: Dictionary) -> void:
	st = clampi(int(d.get("st", FERTIG)), 0, FERTIG); n = int(d.get("n", 0)); dz = d.get("dz", []); fb = int(d.get("fb", -1))
	if st == DIEB and dz.size() < 2: st = MELDEN
	aufbauen()
