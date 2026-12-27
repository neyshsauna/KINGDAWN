extends Node
## Reich & Diplomatie (nach Kingdawn 1.43): Beziehungen zu Dörfern und Festungen, Geschenke, Bündnisse,
## Krieg und Frieden, Karawanen (mit Überfällen), Gefolge (Wachen folgen dir) und der Kriegsmodus.

var world
var rel := {}          # Ort-Index → Beziehung −100…100
var allied := {}       # Ort-Index → true
var war := {}          # Ort-Index → true (nur Festungen)
var follow := false    # Gefolge: Wachen folgen dem Spieler
var war_mode := false
var _car_t := 240.0
var caravan = null
var ambush: Array = []
var _war_t := 200.0
var won := false
var jfac := -1         # Mitglied dieses Orts (Web jfac), -1 = keiner
var jday := 0          # Tag der letzten Vorräte

func setup(w) -> void:
	world = w
	for i in world.realm.places.size():
		rel[i] = 10 if world.realm.places[i]["t"] == "v" else -20

func status(i: int) -> String:
	var pl: Dictionary = world.realm.places[i]
	if pl["own"]: return "dein"
	if war.has(i): return "Krieg"
	if allied.has(i): return "Bündnis"
	if int(rel[i]) >= 30: return "freundlich"
	if int(rel[i]) <= -30: return "feindselig"
	return "neutral"

## Greift der Spieler Wachen einer Festung an, herrscht Krieg
func on_attack_fortress(fi: int) -> void:
	truce.erase(fi)   # wer selbst angreift, bricht den Waffenstillstand
	if fi < 0 or war.has(fi): return
	war[fi] = true; allied.erase(fi); rel[fi] = mini(int(rel[fi]), -60)
	world.toast("Du hast %s angegriffen – jetzt herrscht Krieg!" % world.realm.places[fi]["nm"])

## Darf diese Festung Truppen gegen dich schicken?
func hostile(fi: int) -> bool:
	if int(truce.get(fi, -1)) >= world.creatures.day: return false   # Waffenstillstand
	return war.has(fi) or (not allied.has(fi) and int(rel.get(fi, 0)) < 0)

## Bündnis (auch als Mitglied) oder Waffenstillstand mit einem Ort dieses Reichs: es schickt kein Heer gegen dich
func realm_peace(k: int) -> bool:
	return range(world.realm.places.size()).any(func(i): return int(world.realm.places[i].get("realm", -1)) == k and (allied.has(i) or int(truce.get(i, -1)) >= world.creatures.day))

## Lädt dieser Ort dich zu Turnier/Jahrmarkt ein? Start-Beziehung ist hier 10 (Web 50) → Grenze: nicht verärgert
func welcome(pl: Dictionary) -> bool:
	return pl["own"] or int(rel.get(world.realm.places.find(pl), 0)) >= 0

# ---------- Aktionen ----------
func gift(i: int) -> void:
	if world.surv.count("coin") < 20: return world.toast("Ein Geschenk kostet 20 Münzen.")
	world.surv.inv["coin"] -= 20; world.surv.changed.emit()
	rel[i] = mini(100, int(rel[i]) + 15)
	world.toast("Geschenk an %s: Beziehung jetzt %d." % [world.realm.places[i]["nm"], rel[i]] + ("  Sie sind jetzt freundlich – mit weiteren Geschenken wird vielleicht ein Bündnis daraus." if int(rel[i]) >= 30 and int(rel[i]) - 15 < 30 else ""))

func ally(i: int) -> void:
	if int(rel[i]) < 40: return world.toast("Für ein Bündnis muss die Beziehung mindestens 40 sein.")
	if world.surv.count("coin") < 40: return world.toast("Ein Bündnis kostet 40 Münzen.")
	world.surv.inv["coin"] -= 40; world.surv.changed.emit()
	allied[i] = true
	world.toast("Bündnis mit %s! Sie schicken dir Krieger, wenn du belagert wirst." % world.realm.places[i]["nm"])

## Waffenstillstand (Web truce): 60 Münzen, 3 Tage greifen sie dich nicht an
var truce := {}
func make_truce(i: int) -> void:
	if world.surv.count("coin") < 60: return world.toast("Ein Waffenstillstand kostet 60 Münzen.")
	world.surv.inv["coin"] -= 60; world.surv.changed.emit()
	truce[i] = world.creatures.day + 3
	world.toast("🕊 Waffenstillstand mit %s für 3 Tage – sie greifen dich nicht an." % world.realm.places[i]["nm"])

func declare_war(i: int) -> void:
	war[i] = true; allied.erase(i); rel[i] = -80
	world.toast("Du hast %s den Krieg erklärt! Ihre Krieger stehen bereit." % world.realm.places[i]["nm"])

func peace(i: int) -> void:
	if world.surv.count("coin") < 120: return world.toast("Ein Friedensvertrag kostet 120 Münzen.")
	world.surv.inv["coin"] -= 120; world.surv.changed.emit()
	war.erase(i); rel[i] = 0
	world.toast("Frieden mit %s." % world.realm.places[i]["nm"])

## Einer Fraktion beitreten (Web joinF): verbündet und Beziehung ab 80 → jeden Morgen Vorräte
func join(i: int) -> void:
	var nm: String = world.realm.places[i]["nm"]
	if int(rel[i]) < 80: return world.toast("%s nimmt dich erst ab Beziehung 80 auf (Geschenke helfen)." % nm)
	jfac = i; jday = world.creatures.day
	world.toast("Du bist jetzt Mitglied von %s! Jeden Morgen schicken sie dir Vorräte, und als Verbündete helfen sie bei Belagerungen." % nm)

func _member_tick() -> void:
	if jfac < 0 or jday == world.creatures.day or not world.is_day(): return
	jday = world.creatures.day
	if not allied.has(jfac) or world.realm.places[jfac]["own"]: jfac = -1; return
	world.settlers.put("ration", 6); world.settlers.put("wood", 4); world.surv.add("coin", 5, false)
	world.toast("%s schickt dir als Mitglied Vorräte: +6 Nahrung, +4 Holz, +5 Münzen" % world.realm.places[jfac]["nm"])

## Verbündete schicken bei einer Belagerung je zwei Krieger
func siege_help() -> void:
	for i in allied:
		var pl: Dictionary = world.realm.places[i]
		for k in 2:
			var b: Vector3 = world.settlers.base() + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
			var c = world.creatures.spawn("verbuendeter", Vector3(b.x, world.h(b.x, b.z), b.z))
			c.set_meta("ttl", 180.0)
		world.toast("Deine Verbündeten aus %s eilen dir zu Hilfe!" % pl["nm"])

# ---------- Reich-Seite im Menü ----------
func fill(box: VBoxContainer) -> void:
	for c in box.get_children(): c.queue_free()
	var ui = world.ui; var UT = ui.UT
	world.laufbahn.karte(box)
	var hc: PanelContainer = ui.header_card("_realm", world.realm.TTL[world.realm.rank], "Ruhm %d  ·  %d Orte gehören dir" % [world.realm.fame, world.realm.own_n()])
	var hv: VBoxContainer = hc.get_meta("v")
	if war_mode: hv.add_child(ui.lbl("Kriegsmodus – Ziel: Erobere alle feindlichen Festungen (%d/%d)" % [world.realm.own_f(), _forts()], 16, UT.RED))
	var fb := Button.new(); fb.text = "Gefolge: Wachen folgen dir – " + ("AN" if follow else "AUS"); fb.custom_minimum_size = Vector2(0, 42)
	fb.icon = UT.icon("_swords"); fb.add_theme_constant_override("icon_max_width", 24); fb.toggle_mode = true; fb.button_pressed = follow
	fb.pressed.connect(func(): follow = not follow; world.toast("Gefolge " + ("an: deine Wachen begleiten dich." if follow else "aus: die Wachen bleiben in der Siedlung.")); fill(box))
	(hc.get_meta("h") as HBoxContainer).add_child(fb)
	box.add_child(hc)
	box.add_child(ui._section("Orte im Tal", "Geschenk 20 M (+15) · Bündnis 40 M (ab 40) · Frieden 120 M"))
	var stc := {"dein": UT.GOLD, "Krieg": UT.RED, "Bündnis": UT.GREEN, "freundlich": Color(0.6, 0.8, 0.95), "feindselig": Color(0.95, 0.6, 0.4), "neutral": UT.TEXT_DIM}
	for i in world.realm.places.size():
		var pl: Dictionary = world.realm.places[i]
		var pc := PanelContainer.new(); pc.theme_type_variation = "Card"; box.add_child(pc)
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 14); pc.add_child(h)
		h.add_child(ui.icon_rect("_settle" if pl["t"] == "f" else "_person", 46))
		var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 3); h.add_child(v)
		var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 10); v.add_child(top)
		var nl = ui.lbl(pl["nm"], 18); nl.add_theme_font_override("font", UT.font_bold()); top.add_child(nl)
		top.add_child(ui.lbl("Dorf" if pl["t"] == "v" else "Festung", 15, UT.TEXT_DIM))
		var stt := status(i); top.add_child(ui.badge(stt, stc.get(stt, UT.TEXT_DIM)))
		if not pl["own"]: v.add_child(ui.mini_bar("", int(rel[i]) + 100, "gold" if int(rel[i]) >= 0 else "boss", 220.0, 200.0))
		if pl["own"]: continue
		var acts := [["Geschenk", "_coin", func(): gift(i); fill(box)]]
		if war.has(i): acts.append(["Frieden", "_check", func(): peace(i); fill(box)])
		if pl["t"] == "f" and (war.has(i) or int(rel[i]) < 0) and int(truce.get(i, -1)) < world.creatures.day: acts.append(["Waffenstillstand 60 M", "_check", func(): make_truce(i); fill(box)])
		if int(truce.get(i, -1)) >= world.creatures.day: v.add_child(ui.lbl("🕊 Waffenstillstand bis Tag %d" % (int(truce[i]) + 1), 13, UT.GREEN))
		else:
			if not allied.has(i) and int(rel[i]) >= 0: acts.append(["Bündnis", "_realm", func(): ally(i); fill(box)])
			if allied.has(i) and jfac != i: acts.append(["Beitreten", "_realm", func(): join(i); fill(box)])
			if jfac == i:
				v.add_child(ui.lbl("Du bist Mitglied – jeden Morgen Vorräte", 13, UT.GREEN))
				acts.append(["Austreten", "_cancel", func(): jfac = -1; world.toast("Du bist aus %s ausgetreten." % pl["nm"]); fill(box)])
			if pl["t"] == "f" and not war.has(i): acts.append(["Krieg erklären", "_swords", func(): declare_war(i); fill(box)])
		for a in acts:
			var b := Button.new(); b.text = a[0]; b.icon = UT.icon(a[1]); b.add_theme_constant_override("icon_max_width", 22)
			b.custom_minimum_size = Vector2(150, 42); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; b.pressed.connect(a[2]); h.add_child(b)
	world.realm.army_ui(box, func(): fill(box))
	box.add_child(ui.lbl("Karawanen: Dörfer, die dir gehören oder freundlich sind, schicken Waren. Wegelagerer überfallen sie manchmal – hilf ihnen!", 14, UT.TEXT_DIM))

func _forts() -> int: return world.realm.places.filter(func(p): return p["t"] == "f").size()

# ---------- Karawanen ----------
func _process(dt: float) -> void:
	if world.title and world.title.mode != "": return
	_member_tick()
	_car_t -= dt
	if caravan == null and _car_t <= 0.0:
		_car_t = randf_range(300.0, 420.0)
		_send_caravan()
	if caravan != null:
		if not is_instance_valid(caravan) or not caravan.alive():
			world.toast("Die Karawane wurde von Wegelagerern ausgeraubt!")
			caravan = null; ambush.clear()
		else:
			var b: Vector3 = world.settlers.base()
			if caravan.global_position.distance_to(b) < 7.0: _arrive()
			elif ambush.is_empty() and caravan.get_meta("ambush", false) == false and caravan.global_position.distance_to(b) < 75.0:
				caravan.set_meta("ambush", true)
				if randf() < 0.4: _ambush()
			if not ambush.is_empty() and ambush.all(func(x): return not is_instance_valid(x) or not x.alive()):
				ambush.clear()
				world.surv.add("coin", 15)
				var vi: int = caravan.get_meta("from", -1)
				if vi >= 0: rel[vi] = mini(100, int(rel[vi]) + 10)
				world.toast("Karawane gerettet! +15 Münzen, die Beziehung wird besser.")
	# Verbündete Krieger verschwinden nach einiger Zeit
	for c in world.creatures.list.duplicate():
		if c.has_meta("ttl"):
			c.set_meta("ttl", float(c.get_meta("ttl")) - dt)
			if float(c.get_meta("ttl")) <= 0.0: world.creatures.remove(c)
	if war_mode: _war_tick(dt)

func _send_caravan() -> void:
	var cands := []
	for i in world.realm.places.size():
		var pl: Dictionary = world.realm.places[i]
		if pl["t"] == "v" and (pl["own"] or int(rel[i]) >= 30 or allied.has(i)): cands.append(i)
	if cands.is_empty() or world.settlers.settlers().size() < 1: return
	var vi: int = cands.pick_random()
	var p: Vector3 = world.realm.places[vi]["pos"] + Vector3(0, 0, 8)
	caravan = world.creatures.spawn("karawane", Vector3(p.x, world.h(p.x, p.z), p.z))
	caravan.set_meta("from", vi)
	caravan.home = world.settlers.base()
	if world.roads: caravan.route = world.roads.route(caravan.global_position, caravan.home)
	world.toast("Eine Karawane aus %s ist zu deiner Siedlung unterwegs." % world.realm.places[vi]["nm"])

func _ambush() -> void:
	var cp: Vector3 = caravan.global_position
	for k in 3:
		var a := randf() * TAU
		var p := cp + Vector3(cos(a), 0, sin(a)) * 9.0
		var b = world.creatures.spawn("bandit", Vector3(p.x, world.h(p.x, p.z), p.z))
		b.raid = true; b.set_meta("prey", caravan)
		ambush.append(b)
	world.toast("Wegelagerer überfallen eine Karawane in deiner Nähe! Hilf ihr!")
	world.sound.ui("error")

func _arrive() -> void:
	var vi: int = caravan.get_meta("from", -1)
	var goods := {}
	for k in 3:
		var g: String = ["wheat", "bread", "wood", "stone", "meat", "wool", "cloth", "ibar", "coal", "fish"].pick_random()
		goods[g] = int(goods.get(g, 0)) + randi_range(3, 6)
	for g in goods: world.settlers.put(g, goods[g])
	if vi >= 0 and not world.realm.places[vi]["own"]: rel[vi] = mini(100, int(rel[vi]) + 5)
	world.toast("Die Karawane ist angekommen: " + ", ".join(goods.keys().map(func(k): return "%d %s" % [goods[k], world.surv.NM.get(k, k)])) + " (im Lager)")
	world.creatures.remove(caravan); caravan = null; ambush.clear()

# ---------- Kriegsmodus ----------
## Neues Spiel im Kriegsmodus: fertige Burg, Truppen, Vorräte; alle Festungen sind im Krieg mit dir
func start_war() -> void:
	war_mode = true
	for i in world.realm.places.size():
		if world.realm.places[i]["t"] == "f": war[i] = true; rel[i] = -80
	var s = world.surv
	var start := {"wood": 80, "stone": 60, "ibar": 12, "coin": 250, "cmeat": 10, "bread": 8, "arw": 40, "fiber": 20, "hide": 6, "bone": 2}
	for k in start: s.add(k, start[k], false)
	for t in ["axe", "pick", "ham", "sword", "bow", "shield", "arm", "knife", "saddle"]: s.give_tool(t)
	world.realm.rank = 2
	for r in ["agri", "hunt", "iron", "arch"]:
		if not world.research.has(r): world.research.done.append(r)
	# Burg: Lagerfeuer, Lagerhaus, Thron, Häuser, Wachturm, Palisaden
	var c: Vector3 = world.HUT_POS + Vector3(14, 0, 12)
	world.clear_area(c, 22.0)
	var put := func(id: int, off: Vector3, rot: float):
		var p: Vector3 = c + off; p.y = world.h(p.x, p.z)
		world.build.add(id, p, rot)
	put.call(2, Vector3(0, 0, 0), 0.0); put.call(19, Vector3(-8, 0, -6), 0.0); put.call(35, Vector3(0, 0, -7), 0.0)
	put.call(55, Vector3(8, 0, -6), 0.0); put.call(54, Vector3(9, 0, 4), 0.0); put.call(54, Vector3(-9, 0, 4), 0.0)
	put.call(5, Vector3(3, 0, 3), 0.0); put.call(18, Vector3(-3, 0, 3), 0.0); put.call(4, Vector3(0, 0, 10), 0.0); put.call(16, Vector3(5, 0, -1), 0.0)
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		put.call(27, Vector3(cos(a), 0, sin(a)) * 16.0, -a + PI * 0.5)
	world.build.placed.filter(func(p): return int(p["id"]) == 19)[0]["store"].merge({"wood": 40, "stone": 30, "wheat": 20, "bread": 10, "meat": 10})
	var jobs := [5, 5, 5, 1, 2, 3, 4]
	for k in jobs.size():
		var sp: Vector3 = c + Vector3(randf_range(-6, 6), 0, randf_range(-4, 6))
		var ml := randf() < 0.7
		var st = world.settlers.spawn({"nm": (world.settlers.NAMES_M if ml else world.settlers.NAMES_F).pick_random(), "male": ml, "rec": true, "job": jobs[k]}, sp)
		st.set_job(jobs[k])
	world.player.global_position = c + Vector3(0, 1, 4)
	world.toast("Kriegsmodus: Du herrschst über eine Burg. Erobere alle feindlichen Festungen – und halte deine eigene!")

func _war_tick(dt: float) -> void:
	if won: return
	if world.realm.own_f() >= _forts():
		won = true
		world.toast("Sieg! Alle Festungen gehören dir – das ganze Reich ist dein. (Du kannst weiterspielen.)")
		world.realm.rank = maxi(world.realm.rank, 5)
		world.sound.ui("ok")
		return
	_war_t -= dt
	if _war_t > 0.0: return
	_war_t = randf_range(200.0, 300.0)
	var foes := []
	for i in war:
		if not world.realm.places[i]["own"]: foes.append(i)
	if foes.is_empty(): return
	world.realm.warn_attack(world.realm.places[foes.pick_random()])

func save_state() -> Dictionary:
	return {"rel": rel, "allied": allied.keys(), "war": war.keys(), "follow": follow, "wm": war_mode, "won": won, "truce": truce, "jf": jfac, "jd": jday}

func load_state(d: Dictionary) -> void:
	for k in d.get("rel", {}): rel[int(k)] = int(d["rel"][k])
	allied = {}
	for k in d.get("allied", []): allied[int(k)] = true
	war = {}
	for k in d.get("war", []): war[int(k)] = true
	jfac = int(d.get("jf", -1)); jday = int(d.get("jd", 0))
	if jfac >= world.realm.places.size(): jfac = -1
	truce = {}
	for k in d.get("truce", {}): truce[int(k)] = int(d["truce"][k])
	follow = bool(d.get("follow", false)); war_mode = bool(d.get("wm", false)); won = bool(d.get("won", false))
