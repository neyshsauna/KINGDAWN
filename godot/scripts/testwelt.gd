extends Node
## Testwelt (Besitzer 02.01., ersetzt die Lernwelt): Hauptmenü → Testwelt → Thema. Man steht sofort im passenden Feld mit allem, was man braucht.
## Läuft nur, solange Engine-Meta „testwelt“ gesetzt ist; survival.gd liest und schreibt dann keinen Spielstand.
## Neues Thema: Eintrag in THEMEN und ein Zweig in setup().

const Pieces := preload("res://scripts/pieces.gd")
const THEMEN := {"kampf": ["Kämpfen", "Kampfplatz mit allen Waffen und Feinden nach Wahl"]}
const FEINDE := ["bandit", "soldat", "ritter", "untoter", "goblin", "wolf", "berittener", "kraehe", "herzog"]
const LEISTE := ["hand", "sword", "gsword", "axe", "spear", "club", "whammer", "bow", "xbow"]
const WAFFEN := ["wsword", "knife", "sword2", "sword3", "musket", "rifle", "repeat", "pick"]   # liegen im Inventar
const H := 18.0        # halbe Feldbreite
const NAH := 12.0      # so nah muss man heran, bis wartende Feinde angreifen (oder einen treffen)
const PAUSE := 3.0     # Sekunden bis zu den nächsten Feinden

var world
var mitte := Vector3.ZERO
var art := "bandit"
var zahl := 3
var still := false      # Feinde stehen nur da
var nachschub := true   # nach dem Sieg kommen neue
var feinde := []
var ruest := ""         # "", "arm", "arm2"
var schild := "shield"  # "", "shield", "shield2"
var wach := false       # diese Gruppe greift an
var _leer := 0.0
var _t := 0.0

static func thema() -> String: return String(Engine.get_meta("testwelt", ""))

func setup(w) -> void:
	world = w
	_feld()
	_ausruesten()
	world.tod = 0.42; world.tod_speed = 0.0; world.weather.forced = 0
	world.start_set = true
	world.rewards.set_process(false); world.goals.set_process(false); world.goals.card.hide(); world.goals.mark.hide()
	for nr in world.story.page_objs: (world.story.page_objs[nr] as Node3D).queue_free()   # Tagebuchseite läge sonst mitten auf dem Platz und fängt den Angriffsknopf ab
	world.story.page_objs.clear()
	world.clock = 200.0   # Steuerungshinweis der ersten Minuten nicht quer in den Kampf legen
	_an_start(); welle()
	world.toast("Feinde, Rüstung und Schild wählst du oben rechts über „Feinde“." if world.touch.on else "Feinde, Rüstung und Schild wählst du mit F8.")

## Ebenes Feld mit Lehmboden, Zaun, Waffenständern, Zelten und Strohpuppen
func _feld() -> void:
	var c: Vector3 = world.HUT_POS.snapped(Vector3(2, 2, 2)); var hh := maxf(snappedf(world.h(c.x, c.z), 0.5), world.WATER_H + 1.0)
	var r := H * 1.45
	world.apply_pad([c.x, c.z, r, hh, world.pad_edge_for(c.x, c.z, r, hh), 1.0])
	c.y = world.h(c.x, c.z); mitte = c
	world.clear_area(c, r)
	for x in range(-2, 3): for z in range(-2, 3): world.roads._disc(c + Vector3(x, 0, z) * 6.0, 7.0, 1.0)
	world.no_grass(c, Vector2(H, H)); world.clear_by_mask(world.roads.mask, 0.35, 1.0); world.roads.mask_tex.update(world.roads.mask); world.grass_commit()
	var zaun := Node3D.new(); add_child(zaun); zaun.position = c
	for seite in 4:
		for k in int(H):
			var x := -H + 1.0 + k * 2.0
			if seite == 0 and absf(x) < 2.0: continue   # Ausgang hinter dem Spieler
			var p := Vector3(x, 0, H).rotated(Vector3.UP, seite * PI * 0.5)
			var f: Node3D = (load(Pieces.V + "Prop_WoodenFence_Single.gltf") as PackedScene).instantiate()
			f.position = p; f.rotation.y = seite * PI * 0.5; zaun.add_child(f)
			for dx in [-0.5, 0.5]: world.add_obstacle(c + Vector3(x + dx, 0, H).rotated(Vector3.UP, seite * PI * 0.5), 0.5, 0.35, 1.3)
	world.settle_parts(zaun); load("res://scripts/merge.gd").merge(zaun)
	var Vc = load("res://scripts/vox_camp.gd")
	for e in [["rack", Vector3(-6, 0, 16.5), 0.0, 0.8], ["rack", Vector3(6, 0, 16.5), 0.0, 0.8], ["tent", Vector3(-9, 0, -23), 0.0, 2.2], ["tent", Vector3(0, 0, -23), 0.0, 2.2], ["tent", Vector3(9, 0, -23), 0.0, 2.2],
			["crate", Vector3(-16.5, 0, 16), 0.0, 0.5], ["barrel", Vector3(-16.5, 0, 14.5), 0.0, 0.5], ["barrel", Vector3(16.5, 0, 16), 0.0, 0.5]]:
		var n: Node3D = Vc.piece(e[0]); add_child(n); n.position = c + e[1]; n.position.y = world.h(n.position.x, n.position.z); n.rotation.y = e[2]; world.add_obstacle(n.position, e[3], e[3] * 0.8, 1.5)
	for p in [Vector3(-12, 0, 8), Vector3(-12, 0, 4), Vector3(-12, 0, -14)]:   # zwei nah, eine weit für den Bogen
		var u = world.creatures.spawn("strohpuppe", c + p); u.yaw = PI * 0.5 if p.z > 0.0 else 0.0; u.rotation.y = u.yaw; u.set_meta("puppe", true)

func _ausruesten() -> void:
	var s = world.surv
	for t in LEISTE + WAFFEN: if t != "hand": s.give_tool(t)
	world.player.vorwaermen(LEISTE + WAFFEN)
	s.hotbar = LEISTE.duplicate(); s.sel = 1
	s.leicht = true
	_nachfuellen(); _schutz()

func _schutz() -> void:
	var s = world.surv
	for t in ["arm", "arm2", "shield", "shield2"]: s.tools.erase(t)
	s.eq["armE"] = ""; s.eq["shX"] = false
	for t in [ruest, schild]: if t != "": s.give_tool(t)
	s.changed.emit(); world.on_equip(s.equipped())

## Nichts geht aus und nichts geht kaputt
func _nachfuellen() -> void:
	var s = world.surv
	s.hun = 100.0; s.thr = 100.0
	for k in ["arw", "pulver", "patr"]: s.inv[k] = 99
	for t in LEISTE + WAFFEN: if s.DUR.has(t): s.tools[t] = s.dur_max(t)

func _an_start() -> void:
	var p = world.player; var q := mitte + Vector3(0, 0, H - 4.0)
	p.velocity = Vector3.ZERO; p.global_position = Vector3(q.x, world.h(q.x, q.z) + 0.1, q.z); p.yaw = 0.0; p.pitch = -0.08; p.update_cam()

func weg() -> void:
	for c in feinde: if is_instance_valid(c): world.creatures.remove(c)
	feinde.clear()

func welle() -> void:
	weg(); _leer = 0.0; wach = false
	var sz := -1.0 if world.player.global_position.z >= mitte.z else 1.0   # immer gegenüber, nie auf dem Spieler
	for i in zahl:
		var p := mitte + Vector3((i - (zahl - 1) * 0.5) * 3.0, 0, sz * (9.0 + (i % 2) * 2.0))
		var o := {"loot": {}, "carcass": false, "leash": 90.0, "aggro_r": 60.0, "ai": "dummy"}   # wartet, bis _wecken() ihn freigibt
		var c = world.creatures.spawn(art, Vector3(p.x, world.h(p.x, p.z), p.z), o)
		c.yaw = 0.0 if sz < 0.0 else PI; c.rotation.y = c.yaw; c.burn = false; c.alert = true   # Skelette verbrennen sonst am Tag; alert: kein doppelter Hinterhalt-Schaden beim Waffentest
		feinde.append(c)

## Feinde warten auf ihrem Platz, damit man in Ruhe Waffe und Stelle wählt
func _wecken() -> void:
	if still or wach: return
	var pp: Vector3 = world.player.global_position
	wach = feinde.any(func(c): return is_instance_valid(c) and (c.hp < c.max_hp or c.position.distance_to(pp) < NAH))
	if wach: for c in feinde: if is_instance_valid(c): c.spec["ai"] = "hostile"; c.alert = true; c.aware = 1.0; c.last_seen = pp

func lebend() -> int: return feinde.filter(func(c): return is_instance_valid(c) and c.alive()).size()

func _process(dt: float) -> void:
	_t += dt; _wecken()
	if _t > 1.0: _t = 0.0; _nachfuellen()
	if not nachschub or world.player_dead or lebend() > 0: _leer = 0.0; return
	_leer += dt
	if _leer >= PAUSE: welle()

## Tod: kurz liegen, dann mit vollem Leben zurück an den Start (main.player_die)
func aufstehen() -> void:
	world.surv.hp = world.surv.max_hp(); world.surv.sta = 100.0; world.player_dead = false
	world.player.model.cur = ""; world.player.model.play("Idle", 0.1)
	_an_start(); world.surv.changed.emit(); welle()
	world.toast("Noch mal! In der Testwelt verlierst du nichts.")

func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and not e.echo and e.keycode == KEY_F8 and not world.ui.open: open()

## Auswahl: Feinde, Anzahl, Verhalten, Rüstung, Schild
func open() -> void:
	var ui = world.ui; var s = world.surv; var A = world.admin
	var body: VBoxContainer = ui.window("Testwelt: Kämpfen", "_swords", 820.0, "Nichts wird gespeichert, deine Spielstände bleiben unberührt", 640.0)
	var wahl := func(titel: String, liste: Array, ist, setz: Callable):   # Knopfreihe, die Auswahl ist hervorgehoben
		var f: HFlowContainer = A._reihe(body, titel)
		for x in liste:
			var b: Button = A._knopf(f, String(x[1]), func(): setz.call(x[0]); open())
			if x[0] == ist: b.theme_type_variation = "PrimaryButton"
	wahl.call("Feind", FEINDE.map(func(k): return [k, world.creatures.SPEC[k]["nm"]]), art, func(x): art = x; welle())
	wahl.call("Wie viele", [[1, "1"], [2, "2"], [3, "3"], [5, "5"], [8, "8"]], zahl, func(x): zahl = x; welle())
	wahl.call("Feinde", [[false, "Greifen an"], [true, "Stehen still"]], still, func(x): still = x; welle())
	wahl.call("Nach dem Sieg", [[true, "Neue kommen"], [false, "Ruhe"]], nachschub, func(x): nachschub = x)
	wahl.call("Rüstung", [["", "Keine"], ["arm", "Leder"], ["arm2", "Eisen"]], ruest, func(x): ruest = x; _schutz())
	wahl.call("Schild", [["", "Keiner"], ["shield", "Holzschild"], ["shield2", "Eisenschild"]], schild, func(x): schild = x; _schutz())
	wahl.call("Unverwundbar", [[false, "AUS"], [true, "AN"]], s.god, func(x): s.god = x)
	var f: HFlowContainer = A._reihe(body, "")
	A._knopf(f, "Neue Feinde", func(): ui.close_window(); welle())
	A._knopf(f, "Alle weg", func(): nachschub = false; weg(); ui.close_window())
	A._knopf(f, "Voll heilen", func(): s.hp = s.max_hp(); s.sta = 100.0; s.changed.emit(); ui.close_window())
	A._knopf(f, "Zurück zum Start", func(): _an_start(); ui.close_window())
