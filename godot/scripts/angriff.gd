extends Node
## Belagerung deiner Siedlung in Wellen (v3.29)
## 2–3 Wellen je Angriff; was der Feind mitbringt, wächst mit deinem Zeitalter:
## Leitern (ab Frühzeit), Rammbock gegen dein Tor (ab Eisenzeit), Katapult (Mittelalter), Blide (Renaissance), Kanone (Industrialisierung).
## Du wehrst dich: Leitern umstoßen (E), Tor und Zaun flicken (E, Holz).

var world
var wave := {}            # laufender Angriff: pl, n (Welle), of (Wellen gesamt), t (bis zur nächsten)
var ladders: Array = []   # Feindleitern: {node, foot, inside, piece}
const FENCE := [27, 28, 10, 11, 12, 15]   # Zaun, Zauntor, Burgmauer/-tor/-turm/Treppe
const REPAIR_WOOD := 4

func setup(w) -> void:
	world = w

## Angriff beginnt (nach der Vorwarnung aus realm._sieges)
func start(pl: Dictionary) -> void:
	var e: int = world.research.era_unlocked() if world.research else 0
	for p in world.build.placed:   # Tore mit Fallgatter schließen sich
		if int(p["id"]) == 28 and p["store"].get("fg", false) and int(p["store"].get("open", 0)): world.build.gate_close(p)
	wave = {"pl": pl, "n": 0, "of": 2 if world.creatures.day < 15 and e < 4 else 3, "t": 0.0, "e": e}
	_next()

func _next() -> void:
	var pl: Dictionary = wave["pl"]; var e: int = wave["e"]
	wave["n"] = int(wave["n"]) + 1; wave["t"] = 55.0
	var k: int = wave["n"]
	var dm: float = [0.0, 1.0, 1.4][clampi(world.surv.dif(), 0, 2)]
	var n: int = maxi(2, int(round(minf(2.0 + world.creatures.day / 4.0 + e * 0.6, 9.0) * dm * (0.8 + 0.2 * k))))
	var base: Vector3 = world.settlers.base()
	var dir: Vector3 = (pl["pos"] - base); dir.y = 0; dir = dir.normalized().rotated(Vector3.UP, randf_range(-0.5, 0.5))
	var at: Vector3 = base + dir * 55.0
	var col: Color = world.realm.realm_col(pl)
	var foes: Array = []
	for i in n:
		var g = world.creatures.spawn("soldat", at + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)), {"volk": world.realm.volk_von(pl), "herald": col})
		g.raid = true; foes.append(g)
	if k == 1 and e >= 2: _ram(at, base, col, world.realm.volk_von(pl))
	if k == 2 and e >= 1:   # Leiterträger
		for i in mini(2, foes.size()): foes[i].set_meta("ladder", true)
	if k == 1 and (e >= 3 or world.creatures.day >= 10): _artillery(base, dir, e)
	if k >= 2: world.creatures.spawn("berittener", at + Vector3(0, 0, 4), {"volk": world.realm.volk_von(pl), "herald": col}).raid = true
	world.toast(tr("Welle %d von %d: die Truppen von %s greifen an!") % [k, int(wave["of"]), pl["nm"]])
	if k == 1 and world.diplomacy: world.diplomacy.siege_help()
	if k == 1 and world.realm and int(world.realm.ed.get("wpf", 0)):   # Erlass Wehrpflicht (Web S.wpf)
		for i in 2:
			var b: Vector3 = base + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
			world.creatures.spawn("verbuendeter", Vector3(b.x, world.h(b.x, b.z), b.z)).set_meta("ttl", 180.0)
		world.toast("🛡 Wehrpflicht: 2 Milizkämpfer verteidigen deine Siedlung.")

func _ram(at: Vector3, base: Vector3, col: Color, vk := "") -> void:
	var r = world.creatures.spawn("f_ramm", at, {})
	r.raid = true; r.set_meta("tgt", -1)
	for i in 2:   # zwei Mann schieben – fallen sie, steht der Bock
		var g = world.creatures.spawn("soldat", at + Vector3(i * 2 - 1, 0, 1.5), {"volk": vk, "herald": col})
		g.raid = true; g.set_meta("escort", r)
	world.toast("Ein Rammbock rollt auf dein Tor zu – erledige die Männer, die ihn schieben!")

func _artillery(base: Vector3, dir: Vector3, e: int) -> void:
	var kind := "katapult" if e < 4 else ("f_blide" if e < 5 else "f_kanone")
	var cp: Vector3 = base + dir * (42.0 if kind == "katapult" else 60.0)
	for k in 8:
		if world.walkable(cp): break
		cp = base + dir.rotated(Vector3.UP, (k + 1) * 0.4 * (1 if k % 2 == 0 else -1)) * cp.distance_to(base)
	cp.y = world.h(cp.x, cp.z)
	var cat = world.creatures.spawn(kind, cp)
	cat.yaw = atan2(base.x - cp.x, base.z - cp.z) + PI; cat.rotation.y = cat.yaw
	world.toast(tr("Ein %s wird vor deiner Siedlung aufgebaut – zerstöre es!") % tr(cat.spec.get("nm", kind)))

func _process(dt: float) -> void:
	if world == null or world.player == null: return
	if not wave.is_empty():
		wave["t"] = float(wave["t"]) - dt
		var alive: int = world.creatures.list.filter(func(c): return c.raid and c.alive() and c.spec.get("ai", "") == "hostile" and not c.has_meta("bt")).size()   # ohne vorbeiziehende Feldzüge
		if (float(wave["t"]) <= 0.0 or (alive <= 1 and float(wave["t"]) < 40.0)) and int(wave["n"]) < int(wave["of"]): _next()
		elif int(wave["n"]) >= int(wave["of"]) and alive == 0:
			wave = {}; world.surv.add("coin", 40)   # Web sgCheck
			world.toast("Der Angriff ist abgewehrt! +40 Münzen Kriegsbeute.")
	_carriers()
	_climbers()
	_machicolations(dt)

## Pechnase: alle 4 s Steine/heißes Wasser auf alles direkt vor dem Tor (Rammbock bekommt mehr ab)
func _machicolations(dt: float) -> void:
	for p in world.build.placed:
		if int(p["id"]) != 65: continue
		var t: float = float(p.get("mt", 0.0)) - dt
		p["mt"] = t
		if t > 0.0: continue
		p["mt"] = 4.0
		var hit := false
		for c in world.creatures.list:
			if not c.alive() or c.spec.get("ai", "") not in ["hostile", "ram"] or c.perch > -1e8: continue
			if Vector2(c.position.x - p["pos"].x, c.position.z - p["pos"].z).length() > 3.8: continue
			c.take_damage(25.0 if c.spec.get("ai", "") == "ram" else 12.0, world.player); hit = true
		if hit:
			var at: Vector3 = p["pos"] + Vector3(0, 0.6, 0)
			world.fx_smoke(at); world.fx_hit(at, Color(0.85, 0.85, 0.9)); world.sound.play("hit", at, 3.0, 0.7)

## Graben in der Nähe? (Angreifer langsamer, Rammbock bleibt stecken)
func moat_at(pos: Vector3, r := 2.4) -> bool:
	for p in world.build.placed:
		if int(p["id"]) == 66 and Vector2(pos.x - p["pos"].x, pos.z - p["pos"].z).length() < r: return true
	return false

## Leiterträger laufen zum nächsten Zaunstück und lehnen die Leiter an
func _carriers() -> void:
	for c in world.creatures.list:
		if not c.has_meta("ladder") or not c.alive(): continue
		var p: Dictionary = _nearest_fence(c.position, 60.0)
		if p.is_empty(): c.remove_meta("ladder"); continue
		var pp: Vector3 = p["pos"]; var base: Vector3 = world.settlers.base()
		var out: Vector3 = pp - base; out.y = 0; out = out.normalized()
		var foot: Vector3 = pp + out * 2.0
		c.set_meta("btgoal", foot)
		if Vector2(c.position.x - foot.x, c.position.z - foot.z).length() < 1.8:
			c.remove_meta("ladder"); c.remove_meta("btgoal")
			_place_ladder(p, foot, pp - out * 2.2)

func _place_ladder(p: Dictionary, foot: Vector3, inside: Vector3) -> void:
	foot.y = world.h(foot.x, foot.z); inside.y = world.h(inside.x, inside.z)
	var top: Vector3 = p["pos"] + Vector3(0, float(world.build.PD[int(p["id"])]["h"]) + 0.6, 0)
	var dir: Vector3 = top - foot
	var n: Node3D = load("res://scripts/siegeworks.gd").ladder_model(dir.length() + 0.4)
	world.add_child(n); n.look_at_from_position(foot, top, Vector3.UP)
	ladders.append({"node": n, "foot": foot, "inside": inside, "top": top, "piece": p})
	world.sound.play("hit_wood", foot, 4.0, 0.7)
	world.toast("Feinde lehnen eine Leiter an deinen Zaun – stoß sie um (E)!")
	for c in world.creatures.list:   # Angreifer in der Nähe nehmen die Leiter
		if c.raid and c.alive() and not c.has_meta("escort") and c.spec.get("ai", "") == "hostile" and c.position.distance_to(foot) < 45.0: c.set_meta("btgoal", foot)

## Wer am Leiterfuß steht, klettert über den Zaun (2,5 s) und läuft danach weiter zur Siedlung
func _climbers() -> void:
	for l in ladders:
		if not is_instance_valid(l["node"]): continue
		for c in world.creatures.list:
			if not c.alive() or not c.raid or c.has_meta("climb") or c.spec.get("ai", "") != "hostile": continue
			if Vector2(c.position.x - l["foot"].x, c.position.z - l["foot"].z).length() > 1.6: continue
			c.set_meta("climb", true); c.remove_meta("btgoal")
			var a: Vector3 = c.position; var hi: Vector3 = l["top"] + Vector3(0, 0.4, 0); var b: Vector3 = l["inside"]
			var tw: Tween = c.create_tween()
			tw.tween_method(func(k: float):
				if not is_instance_valid(c): return
				var q: Vector3 = a.lerp(hi, k / 0.75) if k < 0.75 else hi.lerp(b, (k - 0.75) / 0.25)
				c.position = q; c.perch = q.y, 0.0, 1.0, 2.6)
			tw.tween_callback(func(): if is_instance_valid(c): c.perch = -1e9; c.remove_meta("climb"))

## E an einer Feindleiter: umstoßen. Wer gerade klettert, stürzt (15 Schaden)
func ladder_near(pos: Vector3) -> int:
	for i in ladders.size():
		var l: Dictionary = ladders[i]
		if is_instance_valid(l["node"]) and (Vector2(pos.x - l["inside"].x, pos.z - l["inside"].z).length() < 2.6 or Vector2(pos.x - l["foot"].x, pos.z - l["foot"].z).length() < 2.2): return i
	return -1

func push_ladder(i: int) -> void:
	var l: Dictionary = ladders[i]; var n: Node3D = l["node"]
	ladders.remove_at(i)
	var away: Vector3 = (l["foot"] - l["inside"]).normalized()
	var tw := create_tween(); tw.tween_property(n, "rotation:x", n.rotation.x - 1.2, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(n, "position", n.position + away * 1.5, 0.7)
	tw.tween_callback(func(): world.sound.play("hit_wood", l["foot"], 6.0, 0.6); n.queue_free())
	for c in world.creatures.list:
		if c.has_meta("climb") and c.position.distance_to(l["top"]) < 4.5: c.take_damage(15.0, world.player)
	world.skills.gain("build")
	world.toast("Leiter umgestoßen!")

## Feindlicher Rammbock (ai "ram"): rollt mit Begleitern zum nächsten Tor/Zaun, rammt alle 2,2 s
func ram_tick(r, dt: float) -> void:
	r.speed = 0.0; r.state = "wander"
	var pushers: int = world.creatures.list.filter(func(c): return c.get_meta("escort", null) == r and c.alive()).size()
	for c in world.creatures.list:   # Begleiter bleiben am Bock
		if c.get_meta("escort", null) == r and c.alive() and c.foe == null: c.set_meta("btgoal", r.position + Vector3(0, 0, 0))
	if pushers == 0: return
	var p: Dictionary = _nearest_fence(r.position, 80.0, true)
	if p.is_empty(): return
	var pp: Vector3 = p["pos"]
	var d := Vector2(pp.x - r.position.x, pp.z - r.position.z)
	r.yaw = atan2(-d.x, -d.y); r.rotation.y = r.yaw
	if d.length() > 3.0:
		var step: Vector2 = d.normalized() * minf(0.9 * dt * minf(pushers, 2) / 2.0, d.length() - 3.0)
		if moat_at(r.position + Vector3(step.x, 0, step.y).normalized() * 2.6):
			if not r.has_meta("stuck"): r.set_meta("stuck", true); world.toast("Der Rammbock steckt vor deinem Graben fest!")
			return
		r.position += Vector3(step.x, 0, step.y); r.position.y = world.h(r.position.x, r.position.z)
		for w in r.model.find_children("Rad*", "", false, false): w.rotation.x -= step.length() / 0.48
		return
	var t: float = float(r.get_meta("rt", 2.2)) - dt
	r.set_meta("rt", t)
	if t > 0.0: return
	r.set_meta("rt", 2.2)
	var bal: Node3D = r.model.get_node_or_null("Balken")
	if bal:
		var tw := create_tween(); tw.tween_property(bal, "position:z", 1.2, 0.9); tw.tween_property(bal, "position:z", -0.4, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(bal, "position:z", 0.0, 0.4)
	world.sound.play("hit_wood", pp + Vector3(0, 1.5, 0), 6.0, 0.55)
	if world.player.global_position.distance_to(pp) < 16.0: world.player.shake(0.2)
	world.siege.damage_piece(world.build.placed.find(p))

## Nächstes Zaun-/Mauerstück (beim Rammbock bevorzugt ein Tor)
func _nearest_fence(from: Vector3, r: float, gates_first := false) -> Dictionary:
	var best := {}; var bd := r
	for p in world.build.placed:
		if int(p["id"]) not in FENCE or int(p["start"]) == 1: continue
		var d: float = (p["pos"] as Vector3).distance_to(from) - (8.0 if gates_first and int(p["id"]) in [28, 11] else 0.0)
		if d < bd: bd = d; best = p
	return best

## Tor/Zaun flicken (E): 4 Holz je Schaden
func can_repair(p: Dictionary) -> bool: return int(p.get("dmg", 0)) > 0 and int(p["start"]) == 0   # jedes beschädigte Bauteil
func repair(p: Dictionary) -> void:
	if not world.surv.has_cost({"wood": REPAIR_WOOD}): return world.toast(tr("Zum Flicken brauchst du %d Holz.") % REPAIR_WOOD)
	world.surv.pay({"wood": REPAIR_WOOD}); world.surv.changed.emit()
	p["dmg"] = int(p["dmg"]) - 1
	world.sound.play("hit_wood", p["pos"] + Vector3(0, 1, 0), 2.0, 1.2); world.skills.gain("build")
	world.toast(tr("%s geflickt") % tr(world.build.pname(int(p["id"]))) if int(p["dmg"]) == 0 else tr("Weiter flicken: noch %d Schaden") % int(p["dmg"]))
