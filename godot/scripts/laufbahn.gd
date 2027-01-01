extends Node
## Volk-Modus (27.12., Wunsch des Besitzers): man startet nicht mit eigener Fraktion, sondern als Bürger eines Volkes und arbeitet sich hoch.
## Ränge, Sold und Truppgröße stehen in volk.gd. Verdienst gibt es für Aufträge, besiegte Feinde und Eroberungen.
## v == "" → normaler Modus, dann tut dieses Skript nichts.

const PUNKTE := {"bandit": 3, "dieb": 2, "goblin": 3, "untoter": 1, "wolf": 1, "polarwolf": 1, "nordmann": 5, "jarl": 40, "kraehe": 40, "soldat": 6, "ritter": 12, "berittener": 12, "soeldner": 6}
const PFERD_AB := {"rom": 3, "osm": 2}   # ab diesem Rang stellt das Heer ein Pferd (Zenturio bzw. Onbaşı)
var pf := false        # Pferd vom Heer schon bekommen
var world
var v := ""
var ver := 0           # Verdienst
var rang := 0
var tag := 0           # letzter Soldtag
var heim := -1         # Ort, in dem man startet
var reich := -1
var vs                   # versorgung.gd (Rationen, Proviant, Nachschub)
var weg                  # volk_weg.gd (Geschichte bis zum ersten Feldzug)
var feldzug              # feldzug.gd (Heerzüge mit der Legion)

func setup(w) -> void:
	world = w; feldzug = load("res://scripts/feldzug.gd").new(); feldzug.name = "Feldzug"; add_child(feldzug); feldzug.setup(w)
	weg = load("res://scripts/volk_weg.gd").new(); weg.name = "Weg"; add_child(weg); weg.setup(w)
	vs = load("res://scripts/versorgung.gd").new(); vs.name = "Versorgung"; add_child(vs); vs.setup(w)
func an() -> bool: return v != ""
## Stärke/Schwäche des Volks (volk.gd "werte"): schutz (Schaden, den du nimmst), schaden, tempo, ausdauer (Sprint-Verbrauch)
func wert(k: String) -> float: return float(Volk.V[v].get("werte", {}).get(k, 1.0)) if an() and Volk.V.has(v) else 1.0
func raenge() -> Array: return Volk.V[v]["raenge"]
func rangname() -> String: return String(raenge()[rang][0]) if an() else ""
func herrscher() -> bool: return an() and rang == raenge().size() - 1
func trupp() -> int: return int(raenge()[rang][3]) if an() else 0
func farbe() -> Color: return Volk.V[v]["col"]
func eigener_ort(pl: Dictionary) -> bool: return an() and int(pl.get("realm", -1)) == reich
## Kämpfer des eigenen Volks (greift dich nicht an und wird von deinen Leuten nicht angegriffen)
func eigen(c) -> bool: return an() and String(c.spec.get("volk", "")) == v and not c.aggro

# ---------- Start ----------
func start(volk: String) -> bool:
	var R = world.realm; reich = -1
	for k in R.realms.size(): if R.volk_reich(k) == volk: reich = k
	if reich < 0: return false
	v = volk; ver = 0; rang = 0; pf = false; tag = world.creatures.day
	# Heimat: das Dorf, das der Hauptstadt am nächsten liegt
	var cap: Vector3 = R.places[int(R.realms[reich]["cap"])]["pos"]; var bd := 1e9
	for i in R.places.size():
		var pl: Dictionary = R.places[i]
		if int(pl.get("realm", -1)) != reich or pl["t"] != "v" or pl.has("work"): continue
		var d: float = (pl["pos"] as Vector3).distance_to(cap)
		if d < bd: bd = d; heim = i
	if heim < 0: heim = int(R.realms[reich]["cap"])
	var h: Dictionary = R.places[heim]; var c: Vector3 = h["pos"]
	if world.flying: world.fly_mode(false)
	var p := c + Vector3(0, 0, 3.4)
	for k in 24:
		var q := c + Vector3(cos(k * 0.8), 0, sin(k * 0.8)) * (3.4 + k * 0.2)
		if world.walkable(q): p = q; break
	for s in range(7, 22):   # besser: auf der Hauptstraße, rundum frei (nicht zwischen Marktstand und Mast)
		var st: Array = h.get("streets", [[]])[0] if not h.get("streets", []).is_empty() else []
		var q: Array = st.filter(func(e): return absf(Vector2(e.x - c.x, e.z - c.z).length() - s) < 0.6 and range(8).all(func(k): return world.walkable(e + Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * 1.6)))
		if not q.is_empty(): p = q[0]; break
	world._set_start(p); world.player.global_position = Vector3(p.x, world.h(p.x, p.z) + 0.2, p.z); world.spawn_pos = world.player.global_position
	_buendnis()
	world.surv.give_tool("knife"); world.surv.add("bread", 4, false); world.surv.add("coin", 10, false)
	kleidung(); weg.beginnen()
	world.ui.banner(h["nm"], tr("Du bist %s. Sprich mit dem Vorsteher, die Raute zeigt dir den Weg.") % tr(rangname()), "_story", farbe())
	return true

## Eigenes Reich verbündet, das nächste fremde Reich ist der Feind
func _buendnis() -> void:
	var R = world.realm; var D = world.diplomacy
	for i in R.places.size():
		if eigener_ort(R.places[i]): D.rel[i] = maxi(60, int(D.rel.get(i, 0))); D.allied[i] = true; D.war.erase(i)
	D.jfac = heim; D.jday = world.creatures.day
	var hp: Vector3 = R.places[heim]["pos"]; var fk := -1; var bd := 1e9
	for pl in R.places:
		if pl["t"] != "f" or eigener_ort(pl) or int(pl.get("realm", -1)) < 0: continue
		var d: float = (pl["pos"] as Vector3).distance_to(hp)
		if d < bd: bd = d; fk = int(pl["realm"])
	for i in R.places.size():
		if int(R.places[i].get("realm", -1)) == fk and R.places[i]["t"] == "f": D.war[i] = true; D.rel[i] = -80

func kleidung() -> void:
	var m = world.player.model
	if not an() or m == null or not m.has_meta("pk_p"): return
	var p: Dictionary = (m.get_meta("pk_p") as Dictionary).duplicate()
	p["volk"] = v; p["rolle"] = "koenig" if herrscher() else ("ritter" if rang >= 3 else ("wache" if rang >= 1 else "bauer")); p["rang"] = rang
	m.set_meta("pk_p", p); m.remove_meta("wear_key"); world.player._dress_k = ""; world.player.dress()

# ---------- Verdienst und Rang ----------
func verdienst(n: int, wofuer := "") -> void:
	if not an() or n <= 0: return
	ver += n
	if wofuer != "": world.toast(tr("+%d Verdienst: %s") % [n, tr(wofuer)])
	while rang < raenge().size() - 2 and ver >= int(raenge()[rang + 1][1]): _befoerdern()   # Herrscher wird man nur am Thron

func _befoerdern() -> void:
	rang += 1
	var s = world.surv
	if rang == 1:
		for t in ["sword", "shield", "arm2" if v == "rom" else "arm"]: if not s.owns(t): s.give_tool(t)   # Römer kämpften in Eisen (Kette/Schienenpanzer), nie in Leder
	elif rang == 3 and not s.owns("arm2"): s.give_tool("arm2")
	s.add("coin", 10 * rang, false)
	kleidung(); _auffuellen()
	var txt := tr("Sold: %d Münzen am Tag") % int(raenge()[rang][2])
	if trupp() > 0: txt += "  ·  " + tr("Du führst jetzt %d Mann") % trupp()
	world.ui.banner(tr("Befördert: %s") % tr(rangname()), txt, "_crown", farbe())

func auftrag(pl: Dictionary) -> void: verdienst(18 if eigener_ort(pl) else 6, "Auftrag erfüllt")

func besiegt(c, von) -> void:
	if not an() or String(c.spec.get("volk", "")) == v: return
	if von != world.player and not (is_instance_valid(von) and von.has_meta("army")): return
	verdienst(int(PUNKTE.get(c.kind, 0)))

## Eroberte Festung: gehört dem Volk, nicht dir (außer du bist Herrscher)
func erobert(pl: Dictionary) -> void:
	if not an(): return
	if not herrscher():
		pl["own"] = false; world.realm._set_realm(pl, reich, true)
	else: pl["realm"] = reich
	verdienst(70, "Festung erobert")

## Ein Ort wechselt das Reich (realm._set_realm): eigene Orte sind verbündet, verlorene nicht mehr
func ort_wechsel(pl: Dictionary, alt: int, k: int) -> void:
	if not an() or alt == k: return
	var i: int = world.realm.places.find(pl); var D = world.diplomacy
	if k == reich:
		D.war.erase(i); D.allied[i] = true; D.rel[i] = 60
		pl["er"] = true; pl["loy"] = 40; pl["kurs"] = 0.0; pl["ger"] = false   # frisch erobert: noch untreu (aufstand.gd)
		if herrscher(): pl["own"] = true; pl["cq"] = world.clock
	elif alt == reich: D.allied.erase(i); D.rel[i] = -40

func bereit_fuer_thron() -> bool: return an() and rang == raenge().size() - 2 and ver >= int(raenge()[-1][1])

## Gespräch mit dem Herrscher in der Hauptstadt
func audienz(npc) -> void:
	var ui = world.ui
	var body: VBoxContainer = ui.window(npc.nm, "_crown", 640.0, tr("Herrscher: %s") % tr(String(Volk.V[v]["nm"])))
	if bereit_fuer_thron():
		body.add_child(ui.lbl("„Du hast mehr für uns getan als jeder andere. Meine Zeit ist um. Der Thron gehört dir.“", 17))
		world.settlers.ui_row(body, tr("Den Thron besteigen: %s werden") % tr(String(raenge()[-1][0])), "Alle Orte des Reichs gehören dann dir", func(): ui.close_window(); kroenen(npc))
	else:
		var n: Array = raenge()[rang + 1]
		body.add_child(ui.lbl(tr("„%s, dein Name wird genannt. Diene weiter.“") % tr(rangname()), 17))
		body.add_child(ui.lbl(tr("Nächster Rang: %s · Verdienst %d von %d") % [tr(String(n[0])), ver, int(n[1])], 16, ui.UT.TEXT_DIM))

func kroenen(npc = null) -> void:
	rang = raenge().size() - 1
	for i in world.realm.places.size():
		var pl: Dictionary = world.realm.places[i]
		if eigener_ort(pl): pl["own"] = true; pl["cq"] = world.clock
	world.realm.fame += 50; world.diplomacy.jfac = -1
	if is_instance_valid(npc): npc.nm = tr("Früherer Herrscher"); npc.look["role"] = "bauer"; npc._build_model()
	kleidung(); _auffuellen()
	world.ui.banner(tr("Heil dir, %s!") % tr(rangname()), tr("Das ganze Reich gehört jetzt dir."), "_crown", farbe())

# ---------- Sold und Trupp ----------
func _auffuellen() -> void:
	var da: int = world.realm.army_alive().size(); var pp: Vector3 = world.player.global_position
	for k in range(da, trupp()):
		var a := k * 1.3
		world.realm._spawn_soldier(pp + Vector3(cos(a), 0, sin(a)) * (2.5 + k * 0.25))

func _process(_dt: float) -> void:
	if an() and not pf and rang >= int(PFERD_AB.get(v, 99)) and not world.player_dead and (world.caves == null or world.caves.current < 0) and not (world.boat and world.boat.on) and not world.fahrt.an():
		pf = true; world.fahrt.pferd_geben(); world.toast(tr("Als %s bekommst du ein Pferd vom Heer. Steig mit H auf.") % tr(rangname()))
	if not an() or world.player_dead or tag == world.creatures.day or not world.is_day(): return
	tag = world.creatures.day
	var sold := int(raenge()[rang][2])
	if sold > 0: world.surv.add("coin", sold, false); world.toast(tr("Sold als %s: +%d Münzen") % [tr(rangname()), sold])
	if world.caves == null or world.caves.current < 0: _auffuellen()

# ---------- Anzeige (Reich-Seite) ----------
func karte(box: VBoxContainer) -> void:
	if not an(): return
	var ui = world.ui; var UT = ui.UT
	var hc: PanelContainer = ui.header_card("_swords", tr(rangname()) + "  ·  " + tr(String(Volk.V[v]["nm"])), tr("Verdienst %d") % ver)
	var hv: VBoxContainer = hc.get_meta("v")
	if not herrscher():
		var n: Array = raenge()[rang + 1]; var u := int(raenge()[rang][1])
		hv.add_child(ui.mini_bar("", clampi(ver, u, int(n[1])) - u, "gold", 320.0, float(int(n[1]) - u)))
		hv.add_child(ui.lbl((tr("Sprich in der Hauptstadt mit dem Herrscher – der Thron wartet.") if bereit_fuer_thron() else tr("Nächster Rang: %s ab %d Verdienst") % [tr(String(n[0])), int(n[1])]), 15, UT.TEXT_DIM))
		hv.add_child(ui.lbl("Verdienst: Aufträge +18, Mithelfen +3, Feinde +1 bis +40, eroberte Festung +70", 13, UT.TEXT_DIM))
	hv.add_child(ui.lbl(tr("Sold %d Münzen am Tag · Trupp %d Mann") % [int(raenge()[rang][2]), trupp()], 14, UT.GREEN))
	box.add_child(hc)
	feldzug.karte(box); world.aufstand.karte(box)

func save_state() -> Dictionary: return {"v": v, "ver": ver, "rang": rang, "tag": tag, "heim": heim, "reich": reich, "pf": pf, "fz": feldzug.save_state(), "weg": weg.save_state(), "vs": vs.save_state()} if an() else {}
func load_state(d: Dictionary) -> void:
	v = String(d.get("v", ""))
	if not Volk.V.has(v): v = ""; return
	pf = bool(d.get("pf", false)); ver = int(d.get("ver", 0)); rang = clampi(int(d.get("rang", 0)), 0, raenge().size() - 1); tag = int(d.get("tag", 0)); heim = int(d.get("heim", -1)); reich = int(d.get("reich", -1))
	feldzug.load_state(d.get("fz", {})); weg.load_state(d.get("weg", {})); vs.load_state(d.get("vs", {}))
	kleidung.call_deferred()
