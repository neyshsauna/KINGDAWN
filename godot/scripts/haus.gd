extends Node
## Häuser, Brunnen und Taverne in Orten benutzen (28.12., Wunsch des Besitzers): schlafen, Truhe, kochen, trinken. Nur Funktion, kein Aussehen.
## Wo Bett, Truhe und Herd stehen, merkt sich house.gd (Meta „nutz“). Gilt für Dorfhäuser und selbst gebaute Häuser.
## Truhen sind deine Ablage; was du hineinlegst, bleibt dort. Gespeichert unter world.save_state()["haus"] (fehlt in alten Ständen → leer).

const WEITE := {"bett": 1.75, "truhe": 1.5, "herd": 1.7}
const MET := 3; const EINTOPF := 4   # Münzen beim Wirt
var world
var truhen := {}     # Haus-Schlüssel → Inhalt
var _nah := []       # [Hausknoten, Ort oder null] im Umkreis
var _t := 0.0

func setup(w) -> void: world = w

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or world.player == null: return
	_t = 0.5; suchen()

func suchen() -> void:
	_nah = []
	var pp: Vector3 = world.player.global_position
	for h in get_tree().get_nodes_in_group("dach"):
		if not h.has_meta("nutz") or h.global_position.distance_to(pp) > 11.0: continue
		_nah.append([h, _ort(h.global_position)])

func _ort(p: Vector3) -> Variant:
	if world.build.placed.any(func(b): return is_instance_valid(b.get("node")) and (b["pos"] as Vector3).distance_to(p) < 1.5): return null   # selbst gebaut
	for pl in world.realm.places: if Vector2(pl["pos"].x - p.x, pl["pos"].z - p.z).length() < maxf(26.0, float(pl.get("wallR", 26.0))): return pl
	return null

func willkommen(pl) -> bool: return pl == null or world.laufbahn.eigener_ort(pl) or (world.diplomacy.welcome(pl) and not world.diplomacy.war.has(world.realm.places.find(pl)))

## Möbel in Reichweite: das nächste. {} = keins
func ziel(pos: Vector3) -> Dictionary:
	var best := {}; var bd := 9.0
	for e in _nah:
		if not is_instance_valid(e[0]): continue
		var l: Vector3 = (e[0] as Node3D).global_transform.affine_inverse() * pos
		for m in e[0].get_meta("nutz"):
			var d := Vector2(l.x - m[1].x, l.z - m[1].z).length()
			if d < WEITE[m[0]] and d < bd and absf(l.y - m[1].y) < 1.3: bd = d; best = {"k": "haus", "art": m[0], "h": e[0], "pl": e[1]}
	return best

func aufforderung(z: Dictionary) -> String:
	if not willkommen(z["pl"]): return tr("Hier bist du nicht willkommen")
	return "E  " + tr({"bett": "Schlafen", "truhe": "Truhe öffnen", "herd": "Kochen"}[z["art"]])

func benutzen(z: Dictionary) -> void:
	if not willkommen(z["pl"]): return world.toast("Hier bist du nicht willkommen")
	var h: Node3D = z["h"]
	match z["art"]:
		"bett":
			var rot := h.global_rotation.y   # Aufwachen genau da, wo man jetzt neben dem Bett steht
			world.sleep_in_bed({"pos": world.player.global_position - Vector3(0, 0, 1.3).rotated(Vector3.UP, rot), "rot": rot, "eigen": h.has_meta("bed")})
		"truhe": world.ui.open_chest({"store": inhalt(h)})
		"herd": world.ui.tab = 1; world.ui.toggle()

func _key(h: Node3D) -> String: return "%d_%d" % [roundi(h.global_position.x), roundi(h.global_position.z)]
func inhalt(h: Node3D) -> Dictionary:
	var k := _key(h)
	if not truhen.has(k): truhen[k] = {}
	return truhen[k]

## Herd in der Nähe zählt wie ein Lagerfeuer (build.near)
func herd_nah(p: Vector3) -> bool:
	return _nah.any(func(e): return is_instance_valid(e[0]) and willkommen(e[1]) and e[0].get_meta("nutz").any(func(m): return m[0] == "herd" and (e[0].global_transform * m[1]).distance_to(p) < 3.2))

# ---------- Brunnen ----------
func brunnen(pos: Vector3) -> bool:
	for pl in world.realm.places:
		if pl["t"] == "v" and not pl.has("work") and Vector2(pl["pos"].x - pos.x, pl["pos"].z - pos.z).length() < 2.7: return true
	return false

func schlauch_text() -> String:
	var s = world.surv
	for k in ["wsk2", "wsk"]: if s.owns(k) and int(s.sips.get(k, 0)) < int(s.SIPS[k]): return " · " + tr("Schlauch füllen (%d/%d)") % [int(s.sips.get(k, 0)), int(s.SIPS[k])]
	return ""

# ---------- Wirt (HTML: Krug Met stillt 40 Durst und 8 Hunger) ----------
## Steht vor der Tür der Dorftaverne, sobald es eine gibt
func wirt(pl: Dictionary) -> void:
	if pl.has("wirt") or not pl.has("mx") or world.settlers == null: return
	for e in pl.get("hl", []):
		if e[4] != "taverne": continue
		var h: Node3D = e[0]; var p: Vector3 = h.global_transform * Vector3(e[1] * 0.5 - 0.9, 0, e[2] * 0.5 + 1.5); p.y = world.h(p.x, p.z)
		var rom: bool = world.realm.volk_von(pl) == "rom"; var osm: bool = world.realm.volk_von(pl) == "osm"
		var s = world.settlers.spawn({"nm": "Wirt", "male": true, "rec": false, "volk": world.realm.volk_von(pl), "look": {"male": true, "role": "bauer"}}, p)
		s.nm = tr("Wirt %s") % ("Falco" if rom else ("Hasan" if osm else "Gunther")); s.villager = pl["nm"]; s.wander_home = p; s.set_meta("steht", true); s.set_meta("wirt", true); s.yaw = h.global_rotation.y
		pl["wirt"] = s; pl["npcs"].append(s); return

func wirt_reden(npc, pl: Dictionary) -> void:
	if not willkommen(pl): return world.toast("Hier bist du nicht willkommen")
	var ui = world.ui; var s = world.surv
	var body: VBoxContainer = ui.window(npc.nm, "bread", 680.0, tr("Taverne in %s") % pl["nm"])
	body.add_child(ui.card_row("met", "Krug Met", "Stillt Durst (+40) und etwas Hunger (+8)", {"coin": MET}, "Trinken", s.count("coin") >= MET, func(): ui.close_window(); kaufen("met")))
	body.add_child(ui.card_row("soup", "Eintopf", "Macht satt (+60) und löscht Durst (+20)", {"coin": EINTOPF}, "Kaufen", s.count("coin") >= EINTOPF, func(): ui.close_window(); kaufen("soup")))
	world.settlers.ui_row(body, "Nach Gerüchten fragen", "Der Wirt hört viel von den Reisenden", func(): ui.close_window(); world.toast("%s: %s" % [npc.nm, geruecht(pl["pos"])]))

func kaufen(k: String) -> void:
	var s = world.surv; var preis := MET if k == "met" else EINTOPF
	if s.count("coin") < preis: return world.toast("Dafür fehlen dir Münzen.")
	s.inv["coin"] = s.count("coin") - preis
	s.hun = minf(100.0, s.hun + (8.0 if k == "met" else 60.0)); s.thr = minf(100.0, s.thr + (40.0 if k == "met" else 20.0))
	world.sound.ui("ok"); world.toast("Der Wirt reicht dir einen Krug Met. Zum Wohl!" if k == "met" else "Ein heißer Eintopf. Das tut gut!"); s.changed.emit(); s.save_game()

const HIMMEL := ["Osten", "Südosten", "Süden", "Südwesten", "Westen", "Nordwesten", "Norden", "Nordosten"]
func geruecht(c: Vector3) -> String:
	var l := []
	for cp in world.creatures.camps: if not cp["cleared"]: l.append([c.distance_to(cp["pos"]), cp["pos"], "„Im %s, etwa %d m von hier, lagern Banditen.“"])
	for cp in world.goblins.camps: if cp.get("up", false): l.append([c.distance_to(cp["pos"]), cp["pos"], "„Im %s, etwa %d m von hier, hausen Goblins.“"])
	for cv in world.caves.caves: l.append([c.distance_to(cv["door"]), cv["door"], "„Im %s, etwa %d m von hier, gibt es eine Höhle.“"])
	if l.is_empty(): return tr("„Zurzeit ist alles ruhig.“")
	l.sort_custom(func(a, b): return a[0] < b[0])
	var e: Array = l[randi() % mini(3, l.size())]
	return tr(e[2]) % [tr(HIMMEL[posmod(roundi(atan2(e[1].z - c.z, e[1].x - c.x) / (PI / 4.0)), 8)]), roundi(e[0] / 10.0) * 10]

func save_state() -> Dictionary:
	var o := {}
	for k in truhen: if not (truhen[k] as Dictionary).is_empty(): o[k] = truhen[k]
	return o
func load_state(d: Dictionary) -> void: truhen = d.duplicate(true)
