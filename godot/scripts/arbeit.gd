extends Node
## Mithelfen im Dorf (28.12., Wunsch des Besitzers): Arbeit ohne Vorkasse gegen Münzen, Essen oder Werkzeug, in beiden Spielmodi.
## Drei Arbeiten je Dorf und Tag an den Plätzen, an denen auch die Bewohner arbeiten (pl["spots"]). Man geht hin und packt mit E an.
## Gespeichert unter world.save_state()["arb"] (fehlt in alten Ständen → noch nichts gemacht).

## Arbeit → [Name, Handgriffe, Bewegung, Werkzeug (geliehen), Dauer s, Klang, Aufforderung, Symbol]
const ART := {
	"holz": ["Holz hacken", 5, "TreeChopping", "axe", 2.2, "chop", "Holz hacken", "wood"],
	"flick": ["Zaun flicken", 4, "Fixing_Kneeling", "ham", 2.4, "hit_wood", "Latte festnageln", "ham"],
	"garten": ["Unkraut jäten", 5, "Farm_Harvest", "", 1.8, "drop", "Unkraut jäten", "carrot"],
	"brunnen": ["Wasser tragen", 2, "Interact", "", 1.6, "drop", "Eimer füllen", "wsk"],
	"kiste": ["Kisten tragen", 2, "Interact", "", 1.4, "drop", "Kiste abstellen", "wood"],
}
const WERK := ["axe", "ham", "pick", "knife", "torch", "spade", "rod"]   # was es als Lohn gibt, das Nützlichste zuerst
const MUENZEN := 8; const ESSEN := 3
const VERDIENST := 3
var world
var job := {}      # k Arbeit, p Ort, i geschafft, n Handgriffe, lohn [Ware, Menge], a Arbeitsplatz [x, z, Blick], b Ablage [x, z], ph 0 arbeiten / 1 tragen
var heute := {}    # Ort → [Tag, erledigte Arbeiten]
var fertig_n := 0

func setup(w) -> void: world = w
func an() -> bool: return not job.is_empty()
func _p(a: Array) -> Vector3: return Vector3(a[0], world.h(a[0], a[1]), a[1])

## Gibt es hier Arbeit? Nicht im eigenen, feindlichen oder misstrauischen Ort
func moeglich(pl: Dictionary) -> bool:
	return pl["t"] == "v" and not pl.has("work") and not pl["own"] and not pl.get("spots", []).is_empty() and not world.diplomacy.war.has(world.realm.places.find(pl))

func _erledigt(i: int) -> Array:
	var e: Array = heute.get(i, [-1, []])
	return e[1] if int(e[0]) == int(world.creatures.day) else []

## Die Arbeiten von heute: [Arbeit, Lohn]. Eine für Münzen, eine für Essen, eine für Werkzeug (hast du alles: Holz)
func angebote(pl: Dictionary) -> Array:
	var i: int = world.realm.places.find(pl); var ks := []
	if pl.get("lanes", []).size() >= 2: ks.append("kiste")   # von Haus zu Haus, geht in jedem Dorf
	for sp in pl.get("spots", []): if ART.has(sp["k"]) and not ks.has(sp["k"]): ks.append(sp["k"])
	ks.sort()
	var r := RandomNumberGenerator.new(); r.seed = hash([pl["nm"], int(world.creatures.day)])
	for k in range(ks.size() - 1, 0, -1): var z := r.randi_range(0, k); var t = ks[k]; ks[k] = ks[z]; ks[z] = t
	var lohn := [["coin", MUENZEN], [["bread", "cmeat", "apple", "carrot"][r.randi() % 4], ESSEN]]
	var fehlt := WERK.filter(func(t): return not world.surv.owns(t))
	lohn.append([fehlt[0], 1] if not fehlt.is_empty() else ["wood", 12])
	var out := []
	for k in mini(3, ks.size()):
		if not _erledigt(i).has(ks[k]): out.append([ks[k], lohn[k]])
	return out

func _platz(pl: Dictionary, k: String) -> Dictionary:
	if k == "kiste":
		var hs: Array = pl["lanes"].map(func(l): return l[1]).filter(func(q): return world.walkable(q))
		return {"p": hs.pick_random(), "f": 0.0} if not hs.is_empty() else {}
	var ps: Array = pl["spots"].filter(func(s): return s["k"] == k)
	var pp: Vector3 = world.player.global_position
	ps.sort_custom(func(a, b): return (a["p"] as Vector3).distance_squared_to(pp) < (b["p"] as Vector3).distance_squared_to(pp))
	return ps[0] if not ps.is_empty() else {}

func beginnen(pl: Dictionary, k: String, lohn: Array) -> bool:
	var sp := _platz(pl, k)
	if sp.is_empty(): return false
	var a: Vector3 = sp["p"]; var n: int = ART[k][1]
	if world.surv.DUR.has(lohn[0]) or lohn[0] == "torch": n += 2 if k in ["holz", "flick", "garten"] else 1   # Werkzeug ist mehr wert
	job = {"k": k, "p": world.realm.places.find(pl), "i": 0, "n": n, "lohn": lohn, "a": [a.x, a.z, sp["f"]], "ph": 0}
	if k in ["brunnen", "kiste"]:   # etwas tragen: vom Brunnen zu einem Haus, von Haus zu Haus
		var b := Vector3.INF; var bd := 1e9
		for ln in pl.get("lanes", []):
			var q: Vector3 = ln[1]; var d := absf(q.distance_to(a) - 13.0)
			if world.walkable(q) and q.distance_to(a) > 3.0 and d < bd: bd = d; b = q
		if b == Vector3.INF: job = {}; return false
		job["b"] = [b.x, b.z]
		if k == "kiste": job["ph"] = 1   # erst die Kiste beim Haus holen
	sp["busy"] = world.clock + 180.0   # so lange lassen die Bewohner den Platz frei
	return true

func ziel() -> Vector3:
	if not an(): return Vector3.INF
	return _p(job["a"] if int(job["ph"]) == 0 else job["b"]) + Vector3(0, 1.6, 0)

func text() -> String:
	if not an(): return ""
	var t: String = tr(ART[job["k"]][0]) + " (%d/%d)" % [int(job["i"]), int(job["n"])]
	if job["k"] == "brunnen": t += " · " + tr("Bring den Eimer zum Haus" if int(job["ph"]) == 1 else "Füll den Eimer am Brunnen")
	elif job["k"] == "kiste": t += " · " + tr("Hol die nächste Kiste" if int(job["ph"]) == 1 else "Bring die Kiste zum anderen Haus")
	return t + " · " + tr("Lohn: %s") % lohn_text(job["lohn"])

func lohn_text(l: Array) -> String:
	var nm := tr(String(world.surv.NM[l[0]]))
	return nm if world.surv.DUR.has(l[0]) or l[0] == "torch" else "%d %s" % [int(l[1]), nm]

func nah(pos: Vector3) -> bool:
	if not an(): return false
	var z := ziel(); return Vector2(z.x - pos.x, z.z - pos.z).length() < 1.6

func aufforderung() -> String:
	var k: String = job["k"]; var t: String = ART[k][6]
	if k == "brunnen" and int(job["ph"]) == 1: t = "Eimer abstellen"
	elif k == "kiste" and int(job["ph"]) == 1: t = "Kiste aufheben"
	return "E  " + tr(t) + " (%d/%d)" % [int(job["i"]) + 1, int(job["n"])]

func anpacken() -> void:
	var A: Array = ART[job["k"]]; var pl = world.player; var z := ziel()
	var blick: float = float(job["a"][2]) + PI
	if int(job["ph"]) == 1 or job["k"] == "kiste": blick = atan2(-(z.x - pl.global_position.x), -(z.z - pl.global_position.z))
	pl.start_arbeit(A[2], A[4], blick, A[3])

## Ein Handgriff ist fertig (main.gather_done)
func getan() -> void:
	if not an(): return
	var k: String = job["k"]; var s = world.surv
	world.sound.play(ART[k][5], world.player.global_position + Vector3(0, 1, 0), -4.0)
	if job.has("b"):
		# Eimer: füllen (0) → abstellen (1, zählt). Kiste: aufheben (1) → absetzen (0, zählt)
		var zaehlt: bool = (int(job["ph"]) == 1) == (k == "brunnen")
		job["ph"] = 1 - int(job["ph"])
		world.player.set_tool("hand" if zaehlt else ("bucket" if k == "brunnen" else "kiste"))
		if not zaehlt: return
	else: world.on_equip(s.equipped())
	job["i"] = int(job["i"]) + 1
	if int(job["i"]) >= int(job["n"]): _lohn()

func _lohn() -> void:
	var s = world.surv; var l: Array = job["lohn"]; var i := int(job["p"]); var pl: Dictionary = world.realm.places[i]
	var k: String = job["k"]; var e := _erledigt(i) + [k]
	heute[i] = [int(world.creatures.day), e]; job = {}; fertig_n += 1
	world.on_equip(s.equipped())
	if s.DUR.has(l[0]) or l[0] == "torch": s.give_tool(l[0])
	else: s.add(l[0], int(l[1]), false)
	var D = world.diplomacy
	D.rel[i] = mini(100, int(D.rel.get(i, 0)) + 2)
	var t := tr("Danke für deine Hilfe! Lohn: %s") % lohn_text(l)
	if world.laufbahn.an():
		if world.laufbahn.eigener_ort(pl): world.laufbahn.verdienst(VERDIENST); t += " · " + tr("+%d Verdienst") % VERDIENST
	else: world.realm.fame += 1; t += " · " + tr("+1 Ruhm, Beziehung +2")
	world.skills.gain("quest", 8)
	world.sound.ui("ok"); world.toast(t)
	world.laufbahn.weg.geholfen()
	if k == "brunnen": world.laufbahn.vs.wasser_fertig()
	s.save_game()

func aufhoeren() -> void:
	job = {}; world.on_equip(world.surv.equipped()); world.toast("Arbeit abgebrochen.")

# ---------- Gespräch ----------
## Zeile im Gespräch mit Bewohnern und Vorstehern
func zeile(body: VBoxContainer, npc, pl: Dictionary) -> void:
	if not moeglich(pl): return
	world.settlers.ui_row(body, "Mithelfen", "Arbeit gegen Münzen, Essen oder Werkzeug. Du brauchst nichts mitzubringen.", func(): fenster(npc, pl))

func fenster(npc, pl: Dictionary) -> void:
	var ui = world.ui
	var body: VBoxContainer = ui.window(tr("Mithelfen in %s") % pl["nm"], "_person", 700.0, npc.nm)
	if an():
		body.add_child(ui.card_row(ART[job["k"]][7], "Deine Arbeit", text(), {}, "Aufhören", true, func(): ui.close_window(); aufhoeren())); return
	var o := angebote(pl)
	if o.is_empty(): body.add_child(ui.lbl(tr("„Für heute ist alles getan. Komm morgen wieder.“"), 17)); return
	for a in o:
		body.add_child(ui.card_row(ART[a[0]][7], ART[a[0]][0], tr("Lohn: %s") % lohn_text(a[1]), {}, "Anpacken", true, func():
			ui.close_window()
			if beginnen(pl, a[0], a[1]): world.sound.ui("ok"); world.toast(tr("%s: „Danke! Die Raute zeigt dir den Weg.“") % npc.nm)
			else: world.toast("Dort ist gerade kein Platz zum Arbeiten.")))

# ---------- Speichern ----------
func save_state() -> Dictionary: return {"j": job, "h": heute, "n": fertig_n}
func load_state(d: Dictionary) -> void:
	job = d.get("j", {}); fertig_n = int(d.get("n", 0)); heute = {}
	for k in d.get("h", {}): heute[int(k)] = d["h"][k]
	if an() and (not ART.has(job.get("k", "")) or int(job["p"]) >= world.realm.places.size()): job = {}
