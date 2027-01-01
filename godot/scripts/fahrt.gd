extends Node3D
## Fuhrmann (29.12., Wunsch des Besitzers): wartet mit Pferd und Wagen vor jedem Dorf, fährt dich gegen Münzen in den nächsten Ort und verkauft
## Pferde mit Sattel (im Volk-Modus hat man weder Gehege noch Werkbank). Unterwegs E: überspringen oder absteigen. Nichts davon muss gespeichert werden.

const TEMPO := 6.5
const M_JE_MUENZE := 80.0
const PFERD := 75            # Pferd 60 (farm.gd) + Sattel
const SITZ := Vector3(0, 0.95, -2.3)
const KUTSCHER := Vector3(0, 0.95, -1.1)
var world
var f := {}                  # laufende Fahrt: {n: Wagen, weg, ziel, rest}
var _t := 0.0

func setup(w) -> void: world = w
func an() -> bool: return not f.is_empty()
func prompt() -> String: return "E  " + tr("Überspringen oder absteigen")

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or world.player == null or world.realm == null or world.settlers == null or world.roads == null: return
	_t = 1.0; var pp: Vector3 = world.player.global_position
	for pl in world.realm.places:
		if pl.has("mx") and not pl.has("fuhr") and (pl["pos"] as Vector3).distance_to(pp) < 130.0: _aufstellen(pl)

## Ebener, freier Platz neben der Straße vor einem Tor
func _standplatz(pl: Dictionary) -> Array:
	var c: Vector3 = pl["pos"]
	for weit in [1.0, 5.0, 9.0, 14.0]:
		for d in pl["doors"]:
			var u: Vector3 = ((d - c) * Vector3(1, 0, 1)).normalized(); var v := Vector3(-u.z, 0, u.x)
			for s in [3.6, -3.6, 5.0, -5.0]:
				var p: Vector3 = d + u * weit + v * s; var g: Vector2 = world.ground_span(p.x - 1.6, p.z - 1.6, p.x + 1.6, p.z + 1.6)
				if g.y - g.x < 0.6 and [-3.2, -1.6, 0.0, 1.4].all(func(k): return world.walkable(p + u * k) and world.walkable(p + u * k + v * 0.9) and world.walkable(p + u * k - v * 0.9)) and world.walkable(p - v * signf(s) * 1.9):
					p.y = world.h(p.x, p.z); return [p, atan2(u.x, u.z), -v * signf(s)]
	return []

func _wagen(p: Vector3) -> Node3D:
	var n := Node3D.new(); var kamel: bool = Biome.bei(p) == Biome.WUESTE
	var m: Node3D = (load("res://assets/animals/Camel.scn" if kamel else "res://assets/animals/Horse.glb") as PackedScene).instantiate()
	m.scale = Vector3.ONE * (1.0 if kamel else 0.25); m.position.z = 0.9; n.add_child(m)
	n.set_meta("ap", m.find_child("AnimationPlayer", true, false)); _lauf(n, "Idle", 1.0)
	var wag: Node3D = load("res://scripts/pieces.gd").fit("res://assets/village/Prop_Wagon.gltf", 2.0, 3.6); wag.position = Vector3(0, 0, -1.6); n.add_child(wag)
	return n

func _lauf(n: Node3D, a: String, tempo: float) -> void:
	var ap = n.get_meta("ap")
	if ap == null: return
	if ap.current_animation != a: ap.play(a, 0.25)
	ap.speed_scale = tempo

func _aufstellen(pl: Dictionary) -> void:
	var s := _standplatz(pl); pl["fuhr"] = null
	if s.is_empty(): return
	var p: Vector3 = s[0]; var n := _wagen(p); add_child(n); n.global_position = p; n.rotation.y = s[1]; for m in n.find_children("*", "GeometryInstance3D", true, false): world.realm.view_range(m, 150.0)
	for k in [-2.6, 0.4]: world.add_obstacle(p + Vector3(sin(s[1]), 0, cos(s[1])) * k, 1.0, 0.8, 1.5)
	var q: Vector3 = p + s[2] * 1.9; q.y = world.h(q.x, q.z); var vo: String = world.realm.volk_von(pl)
	var npc = world.settlers.spawn({"nm": "Fuhrmann", "male": true, "rec": false, "volk": vo, "look": {"male": true, "role": "bauer"}}, q)
	npc.nm = tr("Fuhrmann %s") % {"rom": "Gaius", "osm": "Yusuf"}.get(vo, "Karl"); npc.villager = pl["nm"]; npc.wander_home = q
	npc.set_meta("steht", true); npc.set_meta("fuhr", true); npc.yaw = atan2(s[2].x, s[2].z)
	pl["fuhr"] = npc; pl["npcs"].append(npc)

# ---------- Gespräch ----------
## Freundliche Orte, zu denen man fahren kann: [Ort, Länge, Preis], nächste zuerst
func ziele(pl: Dictionary) -> Array:
	var a := []
	for o in world.realm.places:
		if o == pl or not world.haus.willkommen(o) or not world.roads.erreichbar(pl["pos"], o["pos"]): continue
		var l: float = world.roads._len(world.roads.route(pl["door"], o.get("door", o["pos"])))
		a.append([o, l, maxi(2, ceili(l / M_JE_MUENZE))])
	a.sort_custom(func(x, y): return x[1] < y[1])
	return a.slice(0, 6)

func reden(npc, pl: Dictionary) -> void:
	if not world.haus.willkommen(pl): return world.toast("Hier bist du nicht willkommen")
	var ui = world.ui; var s = world.surv
	var body: VBoxContainer = ui.window(npc.nm, "a_pferd", 700.0, tr("Wagen und Pferde"))
	for z in ziele(pl): body.add_child(ui.card_row("_map", z[0]["nm"], tr("%d m · etwa %d Sekunden") % [int(z[1]), int(z[1] / TEMPO)], {"coin": z[2]}, "Mitfahren", s.count("coin") >= z[2], func(): ui.close_window(); los(pl, z)))
	if not world.ride.has_horse(): body.add_child(ui.card_row("a_pferd", "Eigenes Pferd mit Sattel", "Gehört dir. Du rufst es überall mit H.", {"coin": PFERD}, "Kaufen", s.count("coin") >= PFERD, func(): ui.close_window(); pferd_kaufen()))

func _zahlen(n: int) -> bool:
	if world.surv.count("coin") < n: world.toast("Dafür fehlen dir Münzen."); return false
	world.surv.inv["coin"] = world.surv.count("coin") - n; world.surv.changed.emit(); return true

func pferd_kaufen() -> void:
	if world.ride.has_horse() or not _zahlen(PFERD): return
	pferd_geben(); world.sound.ui("ok"); world.toast("Das Pferd gehört jetzt dir. Steig mit H auf.")

## Pferd neben den Spieler stellen, Sattel dazu (auch vom Heer: laufbahn.gd)
func pferd_geben() -> void:
	if not world.surv.owns("saddle"): world.surv.give_tool("saddle")
	if world.ride.has_horse(): return
	var pp: Vector3 = world.player.global_position; var p: Vector3 = pp + Vector3(2, 0, 0)
	for k in 24:
		var q := pp + Vector3(cos(k * 0.8), 0, sin(k * 0.8)) * (2.2 + k * 0.1)
		if [Vector3.ZERO, Vector3(0.8, 0, 0), Vector3(-0.8, 0, 0), Vector3(0, 0, 0.8), Vector3(0, 0, -0.8)].all(func(e): return world.walkable(q + e)): p = q; break
	world.ride.stall("pferd", p, 0.0)

# ---------- Fahrt ----------
func los(pl: Dictionary, z: Array) -> void:
	var F = world.laufbahn.feldzug
	if an() or world.creatures.hostile_near(world.player.global_position, 25.0): return world.toast("Jetzt nicht: Feinde sind in der Nähe!")
	if F.an() and F.zug["dabei"]: return world.toast("Du bist auf dem Feldzug. Das Heer wartet auf dich.")
	if not _zahlen(int(z[2])): return
	if world.ride.riding: world.ride.dismount()
	var weg: Array = world.roads.route(pl["door"], z[0].get("door", z[0]["pos"])); var a: Vector3 = pl["door"]
	var n := _wagen(a); add_child(n); a.y = world.h(a.x, a.z); n.global_position = a
	var r: Vector3 = weg[mini(3, weg.size() - 1)] - a; n.rotation.y = atan2(r.x, r.z)
	var npc = pl.get("fuhr")   # der Fuhrmann lenkt selbst
	if is_instance_valid(npc): npc.set_meta("lenkt", true); n.set_meta("npc", npc)
	f = {"n": n, "weg": weg, "ziel": z[0], "rest": float(z[1])}
	world.sound.play("cloth", a, -2.0, 0.8)

## Vom Spieler je Physik-Schritt aufgerufen (wie boat.move)
func schritt(pl, dt: float) -> void:
	var n: Node3D = f["n"]; var weg: Array = f["weg"]; var p: Vector3 = n.global_position; var s := TEMPO * dt
	while not weg.is_empty() and Vector2(weg[0].x - p.x, weg[0].z - p.z).length() <= s + 0.6: weg.pop_front()
	if weg.is_empty(): return ende(true)
	var r: Vector3 = ((weg[0] - p) * Vector3(1, 0, 1)).normalized()
	p += r * s; f["rest"] = float(f["rest"]) - s
	n.rotation.y = lerp_angle(n.rotation.y, atan2(r.x, r.z), clampf(dt * 4.0, 0.0, 1.0))
	var v := Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))   # Höhe und Neigung über die ganze Länge mitteln, sonst hüpft der Wagen über jede Stufe
	var vorn: float = world.h(p.x + v.x, p.z + v.z); var hinten: float = world.h(p.x - v.x * 2.6, p.z - v.z * 2.6)
	p.y = lerpf(n.global_position.y, lerpf(vorn, hinten, 0.28), clampf(dt * 6.0, 0.0, 1.0)); n.global_position = p
	n.rotation.x = lerpf(n.rotation.x, -atan2(vorn - hinten, 3.6), clampf(dt * 5.0, 0.0, 1.0))
	_lauf(n, "Walk", 1.7)
	var npc = n.get_meta("npc", null)
	if is_instance_valid(npc): npc.position = n.global_transform * KUTSCHER; npc.yaw = n.rotation.y; npc.model.rotation.y = npc.yaw; npc.model.play("Sitting_Idle", 0.25)
	pl.global_position = n.global_transform * SITZ; pl.velocity = Vector3.ZERO
	pl.model_yaw = n.rotation.y + PI; pl.model.rotation.y = n.rotation.y; pl.model.play("Sitting_Idle", 0.25)

func menue() -> void:
	var ui = world.ui
	var body: VBoxContainer = ui.window(tr("Unterwegs nach %s") % f["ziel"]["nm"], "a_pferd", 640.0, tr("noch %d m") % int(f["rest"]))
	world.settlers.ui_row(body, "Überspringen", "Zeit, Hunger und Durst werden verrechnet", func(): ui.close_window(); ueberspringen())
	world.settlers.ui_row(body, "Absteigen", "Das Fahrgeld ist weg", func(): ui.close_window(); ende(false))

func ueberspringen() -> void:
	if not an(): return
	if world.creatures.hostile_near(world.player.global_position, 25.0): return world.toast("Jetzt nicht: Feinde sind in der Nähe!")
	var zeit: float = float(f["rest"]) / TEMPO; var s = world.surv; var V = world.laufbahn.vs
	s.hun = maxf(1.0, s.hun - zeit * V.HUNGER_S); s.thr = maxf(1.0, s.thr - zeit * V.DURST_S); s.changed.emit()
	world.tod = fmod(world.tod + zeit * world.tod_speed, 1.0); world._apply_tod()
	(f["n"] as Node3D).global_position = f["ziel"].get("door", f["ziel"]["pos"]); ende(true)

func ende(da: bool) -> void:
	if not an(): return
	var n: Node3D = f["n"]; var zl: Dictionary = f["ziel"]; f = {}
	var npc = n.get_meta("npc", null)   # Fuhrmann steht wieder an seinem Platz
	if is_instance_valid(npc): npc.remove_meta("lenkt"); npc.position = npc.wander_home; npc._weg_z = Vector3.INF
	var p: Vector3 = world.realm._begehbar_bei(n.global_transform * Vector3(1.9, 0, -1.0)); n.queue_free()
	var pl = world.player; pl.model.position = Vector3.ZERO; pl.global_position = p + Vector3(0, 0.3, 0); pl.velocity = Vector3.ZERO
	if da:
		var r: Vector3 = zl["pos"] - p; pl.yaw = atan2(-r.x, -r.z); world.toast(tr("Da sind wir: %s!") % zl["nm"])
