extends Node3D
## Ein Siedler (oder Wanderer, solange nicht angeworben). Arbeitet nach Beruf, trägt Waren ins Lager,
## isst aus dem Lager, schläft nachts, flieht vor Gegnern (Wachen kämpfen). Regeln nach Kingdawn 1.43.

const Outfits := preload("res://scripts/outfits.gd")
const Alltag := preload("res://scripts/alltag.gd")
var alltag := {}   # Beruf, Zuhause, Tageszeit (alltag.gd)

var world
var mgr
var nm := ""
var male := true
var look := {}
var job := 0
var recruited := false
var villager := ""         # Dorfbewohner (nicht anwerbbar) – Name des Dorfes
var trader := false
var hp := 60.0
var ga := false   # Wache trägt Rüstung aus dem Lager (Web n.ga: 9 statt 5 Treffer)
var hurt := 0.0
var hun := 100.0
var mood := 60.0
var low_mood_ticks := 0
var model
var yaw := 0.0
var speed := 0.0
var state := "idle"        # idle, go, work, carry, sleep, flee, fight
var goal := Vector3.ZERO
var t := 0.0
var task := {}             # aktueller Auftrag: {k, i, node, ...}
var carry := {}            # getragene Waren
var anim := ""
var asleep := false
var wander_home := Vector3.ZERO
var atk_cd := 0.0
var hit_flash := 0.0
var _tool: Node3D
var _tool_k := ""
## Talente 1–5 je Bereich (wie Web v1.93): Kraft (Holz/Stein), Natur (Felder/Jagd/Sammeln), Handwerk (Mühle), Versorgung (Kochen), Kampf (Wache)
var tal := {}
const TAL_OF := {1: "kraft", 2: "kraft", 3: "natur", 4: "versorgung", 5: "kampf", 6: "natur", 7: "natur", 8: "handwerk", 9: "handwerk", 10: "handwerk", 11: "handwerk", 12: "handwerk", 13: "handwerk", 14: "natur", 15: "kraft", 16: "kampf"}
func _roll_talents() -> void:
	for k in ["kraft", "natur", "handwerk", "versorgung", "kampf"]: tal[k] = randi_range(1, 3)
	tal[tal.keys().pick_random()] = randi_range(4, 5)   # jeder kann eine Sache richtig gut
func talent() -> int: return int(tal.get(TAL_OF.get(job, ""), 3))

const WALK := 1.7
const RUN := 4.4

func setup(w, m, d: Dictionary, pos: Vector3) -> void:
	world = w; mgr = m
	nm = d.get("nm", "Siedler"); male = d.get("male", true); job = int(d.get("job", 0)); recruited = d.get("rec", false)
	hun = float(d.get("hun", 100.0)); mood = float(d.get("mood", 60.0))
	look = d.get("look", {})
	tal = d.get("tal", {})
	ga = bool(d.get("ga", false)); hp = max_hp()
	xp = int(d.get("xp", 0))
	if tal.is_empty(): _roll_talents()
	tk = String(d.get("tk", m.NEED.get(job, "")))   # alte Spielstände: passendes Werkzeug geschenkt
	tl = float(d.get("tl", 1.0))
	dr = float(d.get("dr", 0.0))
	if look.is_empty():
		look = {"male": male, "hair": (["Buzzed", "SimpleParted", "Long"] if male else ["Buns", "Long", "BuzzedFemale"]).pick_random(),
			"hair_color": ["braun", "schwarz", "dunkelbraun", "blond", "rot"].pick_random(), "skin": "Light",
			"role": ["bauer", "baeuerin_rot", "gestrandet"].pick_random() if not male else ["bauer", "gestrandet"].pick_random()}
		if not male and look["role"] == "gestrandet": look["role"] = "bauer"
	if String(d.get("volk", "")) != "": look["volk"] = d["volk"]; nm = Volk.leutename(d["volk"], nm, male)
	position = pos; wander_home = pos
	_build_model()
	yaw = randf() * TAU

func _build_model() -> void:
	if model: model.queue_free()
	var role: String = mgr.JOB_ROLE.get(job, look.get("role", "bauer")) if recruited else String(look.get("role", "gestrandet"))
	var o := Outfits.role(role, {"male": male, "hair": look.get("hair", "SimpleParted"), "hair_color": look.get("hair_color", "braun"), "skin": "Light"})
	if look.has("volk"): o["volk"] = look["volk"]; o["vorsteher"] = nm.begins_with("Vorsteher")
	if not male: o.erase("beard")
	if recruited and dr > 0.0 and o.has("gear") and not ("umhang_wolle" in o["gear"]):   # Kleidung vom Schneider: Wollumhang
		o["gear"] = (o["gear"] as Array) + ["umhang_wolle"]
	model = Character.make(o)
	add_child(model)
	world.animlod.register(model.anim, self)
	for h in [["hand_r", "Hand"], ["lowerarm_l", "HandL"]]: var ba := BoneAttachment3D.new(); ba.bone_name = h[0]; ba.name = h[1]; model.skel.add_child(ba)
	_tool_k = ""
	_show_tool(_hand_tool())

func _hand_tool() -> String:
	if not recruited: return ""
	if mgr.NEED.has(job) and not has_tool(): return ""
	return mgr.JOB_TOOL.get(job, "")

# ---------------- Werkzeug ----------------
var dr := 0.0     # Kleidung vom Schneider (Zustand 0…1)
var tk := ""      # Art des Werkzeugs, das der Siedler hat
var tl := 0.0     # Zustand 0…1
var _tool_warned := false
func has_tool() -> bool: return tl > 0.0 and tk == String(mgr.NEED.get(job, ""))

## Passendes Werkzeug sicherstellen: altes zurück in den Vorrat, neues holen
func check_tool() -> void:
	var need: String = mgr.NEED.get(job, "")
	if need == "": return
	if tk != need:
		if tk != "" and tl > 0.3: mgr.give_tool(tk)
		tk = need; tl = 0.0
	if tl <= 0.0 and mgr.take_tool(need): tl = 1.0; _tool_warned = false
	_show_tool(_hand_tool())

func _wear(dt: float) -> void:
	if not mgr.NEED.has(job): return
	if not has_tool():
		check_tool()
		if not has_tool() and not _tool_warned:
			_tool_warned = true
			world.toast(tr("%s hat keine %s – arbeitet nur halb so schnell. Siedlung → Werkzeug-Vorrat.") % [nm, tr(mgr.TNM[mgr.NEED[job]])])
		return
	tl -= dt / mgr.TOOL_LIFE
	if tl <= 0.0:
		tl = 0.0
		world.toast(tr("%ss %s ist kaputt.") % [nm, tr(mgr.TNM[tk])])
		check_tool()

func _show_tool(k: String) -> void:
	if k == _tool_k: return
	_tool_k = k
	if _tool: _tool.queue_free(); _tool = null
	var ba = model.skel.get_node_or_null("HandL" if k == "bow" else "Hand")
	if ba == null or k == "": return
	_tool = world.player._bow() if k == "bow" else (world.player._rod() if k == "rod" else tool_node(k))
	if _tool:
		if k in ["bow", "rod"]: load("res://scripts/weapons.gd").hold(_tool, k)
		ba.add_child(_tool); if model.has_method("item_neu"): model.item_neu(_tool)

## Werkzeug für die rechte Hand, schon in Griffhaltung (auch für tools/tooltest.gd)
static func tool_node(k: String) -> Node3D:
	var W = load("res://scripts/weapons.gd"); var n: Node3D = null
	match k:
		"axe": n = load("res://scripts/axe.gd").make()
		"pick": n = load("res://scripts/axe.gd").make_pick()
		"sword": n = W.make("bsword")   # gleiche Klingen wie alle anderen
		"hoe", "ham": n = W.make(k)
		"bucket":   # Holzeimer am Henkel (Gießen im Garten, Wasser vom Brunnen)
			var P = load("res://scripts/pieces.gd"); var b: Node3D = P.fit(P.PR + "Bucket_Wooden_1.gltf", 0.26, 0.26); b.position = Vector3(0, -0.3, 0.05)
			n = Node3D.new(); n.add_child(b); return n
	if n: W.hold(n, "bsword" if k == "sword" else k)
	return n

var gmode := 0          # Wache: 0 auf Posten (bzw. Gefolge an), 1 folgt dir, 2 hält ihren Platz
var hold_pos := Vector3.ZERO

func max_hp() -> float: return 108.0 if ga else 60.0

func set_job(j: int) -> void:
	if ga and j != 5: ga = false; mgr.put("arm", 1); hp = minf(hp, max_hp())   # Rüstung zurück ins Lager
	cave_t = 0.0; visible = true
	job = j; task = {}; carry = {}; state = "idle"; _tool_warned = false
	_unperch()
	if recruited: check_tool()
	_build_model()

func _play(n: String, blend := 0.2, spd := 1.0) -> void:
	if anim == n and model.cur != "": model.anim.speed_scale = spd; return
	anim = n; model.play(n, blend, spd)

# ---------------- Steuerung ----------------
func tick(dt: float) -> void:
	t -= dt; atk_cd -= dt; _dt = dt
	if has_meta("lenkt"): return   # Fuhrmann sitzt auf dem Wagen (fahrt.gd)
	if not recruited:
		if villager == "_cap": speed = 0.0; _play("Zombie_Idle"); return   # im Käfig (quests.gd)
		if villager == "_hurt": speed = 0.0; _play("Death01"); return   # verletzter Reisender liegt am Boden (begegnung.gd)
		if has_meta("vguard") and has_meta("chase"):   # beim Abwerben erwischt: jagt dich
			if world.clock > float(get_meta("chase")) or world.player_dead or position.distance_to(wander_home) > 60.0: remove_meta("chase")
			else:
				var pp: Vector3 = world.player.global_position
				_show_tool("sword")
				if position.distance_to(pp) > 1.8: _steer_to(pp, RUN)
				else:
					speed = 0.0; yaw = atan2(pp.x - position.x, pp.z - position.z)
					if atk_cd <= 0.0:
						atk_cd = 1.5; model.cur = ""; model.play("Sword_Attack", 0.1, 1.2)
						get_tree().create_timer(0.5).timeout.connect(func(): if position.distance_to(world.player.global_position) < 2.6: world.damage_player(9.0, self))
				_move(dt); return
		if has_meta("vguard"):   # Dorfwache: verteidigt das Dorf gegen Angreifer und Raubtiere
			var vf = world.creatures.nearest_hostile(position, 18.0)
			if vf == null: vf = world.realm.battle_foe(villager, position, 18.0)
			if vf and vf.position.distance_to(wander_home) < 40.0:
				_show_tool("sword"); _fight(vf, dt); _move(dt); return
		_wanderer(dt); _move(dt); return
	if cave_t > 0.0:   # unten in der Höhle (Bergmann/Geleitschutz)
		if job == 15: _job_miner(dt)
		else:
			cave_t -= dt
			if cave_t <= 0.0: visible = true
		return
	# Gefahr: Nicht-Wachen fliehen zur Siedlungsmitte
	var foe = world.creatures.nearest_hostile(position, 9.0 if job != 5 else 22.0)
	if foe and job != 5 and state != "flee" and not asleep:
		state = "flee"; t = 6.0; carry = carry
	# Gefolge: Wachen begleiten den Spieler und kämpfen an seiner Seite
	if job == 5 and gmode == 2:   # Wache hält ihren Platz (Web „Hier halten“)
		_unperch()
		var hf = world.creatures.nearest_hostile(hold_pos, 12.0)
		if hf: _fight(hf, dt); _move(dt); return
		if position.distance_to(hold_pos) > 1.5: _steer_to(hold_pos, RUN); state = "go"
		else: speed = 0.0; state = "idle"
		_move(dt); return
	if hurt > 0.0:   # verletzt: heilt in der Siedlung, folgt so lange nicht (Web n.hurt)
		hurt -= dt
		if hurt <= 0.0: hp = max_hp(); world.toast("%s ist wieder gesund." % nm)
	if job == 5 and hurt <= 0.0 and ((world.diplomacy and world.diplomacy.follow and gmode == 0) or gmode == 1) and not world.player_dead:
		_unperch()
		var pp: Vector3 = world.player.global_position
		if world.realm and position.distance_to(pp) < 9.0: pp = world.realm.follower_slot(self)   # Web gFol: nah am Spieler den Platz im Gefolge einnehmen, sonst erst aufschließen
		var pf = world.creatures.nearest_hostile(pp, 18.0)
		if pf and absf(pf.position.y - position.y) < 20.0: _fight(pf, dt); _move(dt); return
		var dd := Vector2(pp.x - position.x, pp.z - position.z).length()
		if absf(pp.y - position.y) > 30.0 or dd > 60.0:
			if not (world.boat and world.boat.on) and (world.caves == null or world.caves.current < 0):
				position = Vector3(pp.x + randf_range(-2, 2), world.h(pp.x, pp.z), pp.z + randf_range(1, 3))
			return
		if dd > 1.0: _steer_to(pp, RUN if dd > 6.0 else WALK * 1.4); state = "go"
		else: speed = 0.0; state = "idle"
		_move(dt); return
	if job == 5 and recruited and not ga and foe == null and mgr.take("arm", 1):   # Web guardGear: Rüstung aus dem Lager anlegen
		ga = true; hp += 48.0
		if world.player.global_position.distance_to(position) < 25.0: world.toast("🛡 %s hat sich aus dem Lager ausgerüstet." % nm)
	if job == 5 and recruited and _post(dt): return   # Web towG/wlG: Wachturm oder Wehrgang besetzen
	if job == 5 and foe:
		_fight(foe, dt); _move(dt); return
	# Nachts schlafen (Wachen halten Wache)
	if not world.is_day() and job != 5:
		_sleep(dt); return
	if asleep: _wake()
	if state == "flee":
		var away := Vector3(position.x - (foe.position.x if foe else position.x), 0, position.z - (foe.position.z if foe else position.z))
		var home: Vector3 = mgr.base()
		var dir := (home - position).normalized() if position.distance_to(home) > 4.0 else away.normalized()
		_steer_dir(dir, RUN)
		if t <= 0.0 and foe == null: state = "idle"
		_move(dt); return
	if not carry.is_empty():
		_deliver(dt); _move(dt); return
	var wdt: float = dt * mgr.work_mul(self)   # Talent + Erlass Arbeitszeit + Werkzeug
	if job != 0 and job != 5: _wear(dt)
	elif job == 5 and foe: _wear(dt)
	match job:
		0: _idle_near_base()
		1: _job_wood(wdt)
		2: _job_stone(wdt)
		3: _job_farm(wdt)
		4: _job_cook(wdt)
		5: _job_guard(dt)
		6: _job_hunt(wdt)
		7: _job_gather(wdt)
		8: _job_mill(wdt)
		9: _job_smith(wdt)
		10, 11, 12, 13, 14: _job_shop(wdt)
		15: _job_miner(dt)
		16: _job_escort(dt)
	_move(dt)

var vwork := {}   # Dorfbewohner-Arbeit: {"to": Feld/Baum, "phase": 0 hin, 1 arbeiten, 2 heimtragen}
func _wanderer(_dt: float) -> void:
	if has_meta("meister") or has_meta("steht"):   # Waffenmeister steht am Übungsplatz (volk_weg.gd)
		if position.distance_to(wander_home) > 1.0: _steer_to(wander_home, WALK * 0.8)
		else: state = "idle"; speed = 0.0
		return
	if Alltag.tick(self): return
	if t <= 0.0:
		t = randf_range(4.0, 9.0)
		if randf() < 0.4: state = "idle"; speed = 0.0
		else:
			state = "go"
			var r := 1.0 if (trader or villager == "_pet") else (4.0 if nm.begins_with("Vorsteher") else 10.0)   # Vorsteher bleibt am Dorfplatz, damit man ihn findet
			for i in 6:
				var g := wander_home + Vector3(randf_range(-r, r), 0, randf_range(-r, r))
				if world.walkable(g): goal = g; break
	if state == "go": _steer_to(goal, WALK * 0.8)

## Leben im Dorf: Holz hacken am Holzstapel, Wasser am Brunnen schöpfen und heimtragen, Garten gießen/jäten,
## Zaun flicken, am Markt einkaufen. Plätze legt realm._yard/_market an (pl["spots"]); jeder Platz ist kurz belegt.
const LIFE := {"holz": ["TreeChopping", "axe", 11.0], "brunnen": ["Interact", "", 4.5], "garten": ["Farm_Harvest", "", 10.0],
	"giessen": ["Farm_Watering", "bucket", 8.0], "flick": ["Fixing_Kneeling", "ham", 9.0], "markt": ["Interact", "", 6.0], "schmied": ["TreeChopping", "ham", 11.0]}
func _life_start(sp: Dictionary, k: String, pl: Dictionary) -> void:
	var dur: float = float(LIFE[k][2]) * randf_range(2.2, 3.6)
	sp["busy"] = world.clock + dur + 25.0
	var lanes: Array = pl.get("lanes", [])
	vwork = {"spot": sp, "k": k, "phase": 0, "dur": dur, "until": world.clock + 70.0 + dur, "home": alltag.get("tuer", (lanes.pick_random()[0] as Vector3) if not lanes.is_empty() else wander_home)}
	t = 0.0

func _village_life() -> bool:
	if not vwork.has("spot"): return false
	if world.clock > float(vwork["until"]): _life_end(); return false   # hängt fest → aufgeben
	var sp: Dictionary = vwork["spot"]; var k: String = vwork["k"]
	match int(vwork["phase"]):
		0:
			if _arrive(sp["p"], 0.45):
				vwork["phase"] = 1; t = float(vwork["dur"]); _show_tool(LIFE[k][1])
		1:
			speed = 0.0; yaw = lerp_angle(yaw, float(sp["f"]), 0.2)
			_play(LIFE[k][0], 0.25)
			if t <= 0.0:
				_show_tool("")
				if k == "brunnen": vwork["phase"] = 2; _show_tool("bucket")   # Eimer heimtragen
				else: _life_end(); t = randf_range(2.0, 5.0)
		2:
			_play("Walk", 0.2)
			if _arrive(vwork["home"], 1.2): _life_end(); t = randf_range(2.0, 5.0)
	return true

func _life_end() -> void:
	if vwork.has("spot"): vwork["spot"]["busy"] = 0.0
	vwork = {}; carry = {}; _show_tool("")

## Dorfbewohner arbeiten sichtbar: zum Feld (ernten) oder zu einem Baum (fällen), dann Ertrag zum Dorfplatz tragen
func _work_start(pl: Dictionary, wald: bool) -> bool:
	var tree := -1
	if wald:
		var bd: float = maxf(40.0, float(pl.get("rad", 0.0)) + 18.0); var innen: float = maxf(26.0, float(pl.get("wallR", 0.0)) + 3.0)
		for i in world.trees.size():
			var tr2: Dictionary = world.trees[i]
			if not tr2["alive"]: continue
			var dd: float = (tr2["t"].origin as Vector3).distance_to(wander_home)
			if dd < bd and dd > innen: bd = dd; tree = i
		if tree < 0: return false
	vwork = {"tree": tree, "to": world.trees[tree]["t"].origin if wald else _reihe(pl), "phase": 0, "n": 1 if wald else 3, "pl": pl, "until": world.clock + 150.0}
	t = 0.0
	return true

func _reihe(pl: Dictionary) -> Vector3:   # eine Stelle auf „seinem“ Acker
	var f: Array = pl["fields"]
	return (f[int(alltag.get("i", 0)) % f.size()] as Vector3) + Vector3(randf_range(-2.2, 2.2), 0, randf_range(-2.2, 2.2))

func _village_work() -> bool:
	if vwork.is_empty() or vwork.has("spot"): return false
	if world.clock > float(vwork["until"]): vwork = {}; carry = {}; _show_tool(""); return false   # hängt fest (Mauer) → aufgeben
	var to: Vector3 = vwork["to"]
	match int(vwork["phase"]):
		0:
			if _arrive(to, 1.6 if vwork["tree"] >= 0 else 0.7):
				vwork["phase"] = 1; t = 9.0 if vwork["tree"] >= 0 else 11.0
				_show_tool("axe" if vwork["tree"] >= 0 else "")
		1:
			speed = 0.0
			_play("TreeChopping" if vwork["tree"] >= 0 else "Farm_Harvest", 0.2)
			if t <= 0.0:
				vwork["n"] = int(vwork["n"]) - 1
				if int(vwork["n"]) > 0: vwork["to"] = _reihe(vwork["pl"]); vwork["phase"] = 0; return true   # nächste Reihe
				if vwork["tree"] >= 0 and world.trees[vwork["tree"]]["alive"] and randf() < 0.5: world.chop_hit(vwork["tree"], position, self)
				vwork["phase"] = 2; _show_tool("")
				carry = {"wood": 2} if vwork["tree"] >= 0 else {"wheat": 2}
		2:
			_play("Walk_Carry", 0.2)
			if _arrive(vwork["pl"].get("msp", wander_home), 2.0): vwork = {}; carry = {}; t = randf_range(2.0, 5.0)
	return true

func _idle_near_base() -> void:
	if t <= 0.0:
		t = randf_range(5.0, 10.0)
		var b: Vector3 = mgr.base()
		for i in 6:
			var g := b + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
			if world.walkable(g): goal = g; break
		state = "go" if randf() < 0.6 else "idle"
	if state == "go": _steer_to(goal, WALK)
	else: speed = 0.0

# ---------- Berufe ----------
func _arrive(p: Vector3, r := 1.3) -> bool:
	var d := Vector2(p.x - position.x, p.z - position.z).length()
	# Ziel selbst ist verbaut (Brunnen, Baum, Marktstand): am nächsten freien Fleck gilt man als angekommen
	var davor: bool = d < r + 2.5 and _weg.size() == 1 and _weg_z.distance_to(p) < 1.5 and Vector2(_weg[0].x - position.x, _weg[0].z - position.z).length() < 0.5
	if d <= r or davor: speed = 0.0; yaw = atan2(p.x - position.x, p.z - position.z); return true
	_steer_to(p, WALK); return false

func _job_wood(dt: float) -> void:
	if task.is_empty() or not world.trees[task["i"]]["alive"]:
		var i: int = mgr.find_tree(self)
		if i < 0: _idle_near_base(); return
		task = {"k": "tree", "i": i, "hits": 0}
	var tp: Vector3 = world.trees[task["i"]]["t"].origin
	if not _arrive(tp, 1.4): return
	_play("TreeChopping", 0.2)
	if t <= 0.0:
		t = 1.6
		world.chop_hit(task["i"], position, self)
		if not world.trees[task["i"]]["alive"]:
			carry = {"wood": 8 if world.research.has("axe2") else 4}; task = {}

func _job_stone(dt: float) -> void:
	if task.is_empty() or not world.res[task["i"]]["alive"]:
		var i: int = mgr.find_res(self, ["fels"])
		if i < 0: _idle_near_base(); return
		task = {"k": "rock", "i": i, "n": 0}
	var rp: Vector3 = world.res[task["i"]]["t"].origin
	if not _arrive(rp, 1.0 + world._fels_r(world.res[task["i"]]["t"])): return   # Felsen ist fest: ab der Oberfläche
	_play("TreeChopping", 0.2)
	if t <= 0.0:
		t = 1.6
		world.rock_hit(task["i"], position, self)
		task["n"] += 1
		if not world.res[task["i"]]["alive"] or task["n"] >= 6:
			carry = {"stone": task["n"] + 1}; task = {}

func _job_gather(dt: float) -> void:
	if task.is_empty() or not world.res[task["i"]]["alive"] or (world.res[task["i"]]["kind"] == "busch" and world.res[task["i"]]["back"] > world.clock):
		var i: int = mgr.find_res(self, ["busch", "pilz", "gras", "kiesel"])
		if i < 0: _idle_near_base(); return
		task = {"k": "res", "i": i}
	var r: Dictionary = world.res[task["i"]]
	if not _arrive(r["t"].origin, 1.2): return
	_play("Farm_Harvest", 0.2)
	if t <= 0.0:
		t = 2.4
		match r["kind"]:
			"busch": carry = {"berry": 2, "fiber": 1}; r["back"] = world.clock + 40.0
			"pilz": carry = {"mush": 1}; r["alive"] = false; r["back"] = world.clock + 300.0; world._res_show(r, false)
			"gras": carry = {"fiber": 1}; r["alive"] = false; r["back"] = world.clock + 180.0; world._res_show(r, false)
			"kiesel": carry = {"stone": 1}; r["alive"] = false; r["back"] = world.clock + 300.0; world._res_show(r, false)
		if randf() < 0.2 and r["kind"] == "gras": carry["wheat"] = 1
		task = {}

func _job_farm(dt: float) -> void:
	var bd = world.build
	if task.is_empty() or not is_instance_valid(task.get("node")):
		var p = mgr.find_field(self)
		if p == null: _idle_near_base(); return
		task = {"k": "field", "p": p, "node": p["node"]}
	var p: Dictionary = task["p"]
	if not _arrive(p["pos"], 2.4): return
	_play("Farm_Harvest" if bd.field_ripe(p) else "Farm_PlantSeed", 0.2)
	if t <= 0.0:
		t = 3.0
		var c: String = p["store"].get("c", "")
		if c == "":
			var st: Dictionary = mgr.stock()
			var seed := ""
			for k in (bd.SEED_ORDER if mgr.fpl == "auto" else [mgr.fpl]):   # Anbauplan
				if int(st.get(k, 0)) > 0: seed = k; break
			if seed == "": task = {}; t = 8.0; return
			mgr.take(seed, 1)
			p["store"] = {"c": seed, "t": world.clock}
			bd._field_show(p)
		elif bd.field_ripe(p):
			carry = bd.field_yield(c)
			p["store"] = {}; bd._field_show(p)
		task = {}

func _job_cook(dt: float) -> void:
	var fire = mgr.find_piece(2)
	if fire == null: _idle_near_base(); return
	if not _arrive(fire["pos"], 1.8): return
	var rec: String = mgr.cook_pick()   # Kochplan
	if rec == "": _play("Idle", 0.3); speed = 0.0; return
	_play("Interact", 0.2)
	if t <= 0.0:
		t = 5.0 + 2.0 * (mgr.COOK[rec] as Dictionary).size()
		for r in mgr.COOK[rec]: mgr.take(r, int(mgr.COOK[rec][r]))
		mgr.put(rec, 1)

func _job_mill(dt: float) -> void:
	var mill = mgr.find_piece(21)
	if mill == null: _idle_near_base(); return
	if not _arrive(mill["pos"] + Vector3(0, 0, 2.0).rotated(Vector3.UP, mill["rot"]), 1.2): return
	if int(mgr.stock().get("wheat", 0)) < 3: _play("Idle", 0.3); return
	_play("Interact", 0.2)
	if t <= 0.0:
		t = 8.0; mgr.take("wheat", 3); mgr.put("flour", 2)

## Schmied: an der Schmiede (sonst am Lagerfeuer, langsamer) Werkzeug aus dem Lager schmieden
var _smith_acc := 0.0
func _job_smith(dt: float) -> void:
	var sm = mgr.find_piece(30)
	var at: Vector3 = sm["pos"] + Vector3(0, 0, 2.2).rotated(Vector3.UP, sm["rot"]) if sm else mgr.base() + Vector3(2, 0, 2)
	if not _arrive(at, 1.2): return
	var k: String = mgr.most_needed()
	if k == "" or not mgr.can_pay_stock(mgr.TCOST[k]): _play("Idle", 0.3); return
	_play("Interact", 0.2)
	_smith_acc += dt * (1.0 if sm else 0.5)
	if _smith_acc >= 40.0:
		_smith_acc = 0.0
		for r in mgr.TCOST[k]: mgr.take(r, int(mgr.TCOST[k][r]))
		mgr.give_tool(k)
		if world.sound: world.sound.play("metal", position, -6.0)
		for sp in mgr.settlers():
			if not sp.has_tool(): sp.check_tool()

## Werkstatt: zum Gebäude gehen, Zutaten aus dem Lager verarbeiten (Takt nach Talent/Erlass)
var _shop_acc := 0.0
func _job_shop(dt: float) -> void:
	var sh: Array = mgr.SHOP[job]
	var pc = mgr.find_piece(int(sh[0]))
	if pc == null: _idle_near_base(); return
	var dock := int(sh[0]) == 34
	if not _arrive(pc["pos"] + (Vector3.ZERO if dock else Vector3(0, 0, 2.6).rotated(Vector3.UP, pc["rot"])), 4.5 if dock else 1.4): return
	var outk: String = (sh[2] as Dictionary).keys()[0]
	if int(mgr.stock().get(outk, 0)) >= int(sh[4]) or not mgr.can_pay_stock(sh[1]): _play("Idle", 0.3); speed = 0.0; return
	_play("Interact", 0.2)
	_shop_acc += dt
	if _shop_acc >= float(sh[3]):
		_shop_acc = 0.0
		for r in sh[1]: mgr.take(r, int(sh[1][r]))
		for r in sh[2]: mgr.put(r, int(sh[2][r]))

func _job_hunt(dt: float) -> void:
	if task.is_empty() or not is_instance_valid(task.get("c")) or (not task["c"].alive() and task["c"].state != "carcass"):
		var c = world.creatures.find_game(mgr.base(), 70.0, self)
		if c == null: _idle_near_base(); return
		task = {"k": "hunt", "c": c, "aim": 0.0}
	var c = task["c"]
	if c.state == "carcass":
		if _arrive(c.position, 1.4):
			_play("Farm_Harvest", 0.2)
			if t <= 0.0:
				carry = {}
				for k in c.spec.get("loot", {}):
					var v = c.spec["loot"][k]; carry[k] = int(v[1]) if v is Array else int(v)
				world.creatures.remove(c); task = {}
		else: t = 3.0
		return
	var d: float = position.distance_to(c.position)
	if d > 13.0: _steer_to(c.position, WALK * 1.2); return
	speed = 0.0; yaw = atan2(c.position.x - position.x, c.position.z - position.z)
	_play("Bow_Shoot", 0.2)
	_show_tool("bow")
	if t <= 0.0:
		t = 1.8
		world.realm._arrow_at(position + Vector3(0, 1.5, 0), c.position + Vector3(0, 0.6, 0), false)   # sichtbarer Pfeil
		if randf() < 0.38 + 0.07 * talent(): c.take_damage(18.0, self)
		else: c.state = "flee"; c.t_state = 6.0

func _job_guard(dt: float) -> void:
	if t <= 0.0:
		t = randf_range(6.0, 12.0)
		var a := randf() * TAU
		goal = mgr.base() + Vector3(cos(a), 0, sin(a)) * randf_range(6.0, 12.0)
		if not world.walkable(goal): goal = mgr.base() + Vector3(3, 0, 3)
	_steer_to(goal, WALK)

func _fight(foe, dt: float) -> void:
	var d: float = position.distance_to(foe.position)
	if d > 1.8: _steer_to(foe.position, RUN); return
	speed = 0.0; yaw = atan2(foe.position.x - position.x, foe.position.z - position.z)
	if atk_cd <= 0.0:
		atk_cd = 1.5
		model.cur = ""; model.play("Sword_Attack", 0.1, 1.2); anim = "Sword_Attack"
		get_tree().create_timer(0.5).timeout.connect(func():
			if is_instance_valid(foe) and foe.alive() and position.distance_to(foe.position) < 2.6:
				foe.take_damage(11.0 * rank_mul() * (world.realm.tr_d() if world.realm and job == 5 else 1.0), self)
				if not foe.alive(): add_xp(4))

# ---------- Lager ----------
func _deliver(dt: float) -> void:
	var sp: Vector3 = mgr.stock_pos()
	if not _arrive(sp, 2.2):
		return
	for k in carry: mgr.put(k, int(carry[k]))
	carry = {}
	t = 0.5

# ---------- Schlafen ----------
func _sleep(dt: float) -> void:
	if asleep: return
	var bed: Vector3 = mgr.bed_for(self)
	if _arrive(bed, 1.4):
		asleep = true; visible = false
	_move(dt)

func _wake() -> void:
	asleep = false; visible = true; state = "idle"; t = 0.0

# ---------- Bewegung ----------
var _weg: Array = []          # Wegpunkte (wege.gd)
var _weg_z := Vector3.INF     # Ziel, für das der Weg gilt
var _weg_t := 0.0             # Uhrzeit der letzten Suche
var _hang_p := Vector3.INF    # Festhänge-Wächter: Ort und Uhrzeit der letzten Probe, Ausweichen bis
var _hang_t := 0.0
var _hang_n := 0
var _aus_t := 0.0
var _dt := 0.016   # Takt des letzten tick(): Drehen und Wegpunkte hängen an der Zeit, nicht an der Bildrate
var _fein_t := 0.0
var _steer_t := 0.0
var _aus_s := 1.0

func _steer_to(p: Vector3, spd: float) -> void:
	var d := Vector3(p.x - position.x, 0, p.z - position.z)
	if d.length() < 0.4: speed = 0.0; return
	if world.wege == null or d.length() > 110.0: _steer_dir(d.normalized(), spd); return
	var now: float = world.clock
	if now - _steer_t > 0.4: _hang_p = position; _hang_t = now   # läuft gerade erst los
	_steer_t = now
	if now - _hang_t > 0.8:   # kaum vorangekommen (jemand steht im Weg): kurz seitlich ausweichen und neu suchen
		if _hang_p != Vector3.INF and now - _hang_t < 2.5 and _hang_p.distance_to(position) < spd * 0.2:
			if now < _fein_t: _aus_t = now + 0.6; _aus_s = -_aus_s
			_fein_t = now + 6.0   # erst genau Feld für Feld laufen, hilft das nicht: seitlich ausweichen
			_weg_z = Vector3.INF; _hang_n += 1
			if _hang_n >= 4 and not recruited:   # Ziel ist nicht erreichbar: etwas anderes tun
				_hang_n = 0; speed = 0.0; state = "idle"; t = randf_range(2.0, 4.0)
				if not vwork.is_empty(): _life_end()
				_hang_p = position; _hang_t = now; return
		else: _hang_n = maxi(0, _hang_n - 1)
		_hang_p = position; _hang_t = now
	if _weg_z.distance_to(p) > 1.5 or now - _weg_t > (8.0 if not _weg.is_empty() else 1.0):
		if now - _weg_t > 0.4 or _weg_z == Vector3.INF:
			_weg = world.wege.weg(_weg_mitte(), position, p, now < _fein_t); _weg_z = p; _weg_t = now
	while _weg.size() > 1 and Vector2(_weg[0].x - position.x, _weg[0].z - position.z).length() < maxf(0.25, spd * _dt * 0.75): _weg.pop_front()
	if _weg.is_empty(): _steer_dir(d.normalized(), spd); return
	var w: Vector3 = _weg[0]; var wd := Vector3(w.x - position.x, 0, w.z - position.z)
	if wd.length() < 0.3:   # Wegende, aber nicht am Ziel (kein Durchkommen): etwas anderes tun
		speed = 0.0; _weg_z = Vector3.INF
		if not recruited:
			state = "idle"; t = randf_range(2.0, 5.0)
			if not vwork.is_empty(): _life_end()
		return
	var dir := wd.normalized()
	if now < _aus_t: dir = dir.rotated(Vector3.UP, 1.1 * _aus_s)
	yaw = lerp_angle(yaw, atan2(dir.x, dir.z), 1.0 - pow(0.7, _dt * 60.0)); speed = minf(spd, wd.length() / maxf(_dt, 0.001)) if _weg.size() == 1 else spd   # nicht übers Ziel hinaus

func _weg_mitte() -> Vector3:   # Mitte des Orts, dessen Raster gilt
	if recruited or villager == "": return mgr.base() if recruited else (wander_home if wander_home != Vector3.ZERO else position.snapped(Vector3.ONE * 32.0))
	var pl = world.realm.place_by_name(villager)
	return pl["pos"] if pl != null else wander_home

## Steht in einem Hindernis (geschoben, gebaut, gespawnt): zum nächsten freien Fleck hinaus
func _raus() -> Vector3:
	for r in [0.4, 0.8, 1.2, 1.8, 2.5, 3.5, 5.0]:
		for k in 12:
			var q: Vector3 = position + Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0)) * r
			if world.walkable(q): return q
	return position

func _steer_dir(dir: Vector3, spd: float) -> void:
	for a in [0.0, 0.5, -0.5, 1.0, -1.0, 1.7, -1.7, 2.5, -2.5]:
		var dd := dir.rotated(Vector3.UP, a)
		if world.walkable(position + dd * 1.4, position):
			yaw = lerp_angle(yaw, atan2(dd.x, dd.z), 0.3); speed = spd; return
	speed = 0.0

func _move(dt: float) -> void:
	if perch > -1e8 and speed > 0.0: _unperch()   # anderer Auftrag (Essen, Folgen …): erst vom Posten herunter
	var v := Vector3(sin(yaw), 0, cos(yaw)) * speed
	var np := position + v * dt
	if perch < -1e8:
		if not world.walkable(position):
			var q: Vector3 = _raus(); np = position + (q - position).limit_length(1.6 * dt)
		else:
			if speed > 0.0 and not world.walkable(np):   # an der Kante entlanggleiten statt stehen bleiben
				var nx := Vector3(np.x, 0, position.z); var nz := Vector3(position.x, 0, np.z)
				np = nx if world.walkable(nx) else (nz if world.walkable(nz) else position)
			var sp: Vector3 = world.creatures.separate(self, np)
			if world.walkable(sp): np = sp   # nie in Wände und Möbel schieben lassen
	else: np = position
	np.y = world.h(np.x, np.z) if perch < -1e8 else perch
	position = np
	model.rotation.y = yaw
	if state == "work" or anim in ["TreeChopping", "Farm_Harvest", "Farm_PlantSeed", "Interact", "Spell_Simple_Shoot", "Sword_Attack"] and speed == 0.0:
		pass
	if speed < 0.1:
		if not (anim in ["TreeChopping", "Farm_Harvest", "Farm_PlantSeed", "Interact", "Spell_Simple_Shoot", "Sword_Attack"]): _play("Idle", 0.25)
	elif not carry.is_empty(): _play("Walk_Carry", 0.2, speed / 1.5)
	elif speed < 2.6: _play("Walk", 0.2, speed / 1.5)
	else: _play("Jog_Fwd", 0.2, speed / 4.0)
	if speed > 0.1 and anim in ["TreeChopping", "Farm_Harvest", "Farm_PlantSeed", "Interact", "Spell_Simple_Shoot", "Sword_Attack"]:
		_play("Walk", 0.2, speed / 1.5)

func take_damage(dmg: float, from) -> void:
	if job == 5 and world.realm: dmg /= world.realm.tr_h()
	hp -= dmg
	world.fx_hit(position + Vector3(0, 1.2, 0), Color(0.55, 0.05, 0.05))
	if hp <= 0.0:
		mgr.settler_died(self)
	elif job != 5:
		state = "flee"; t = 6.0
	elif hp < 25.0 and hurt <= 0.0 and gmode != 2:   # Web gFol: verletzte Wache geht zurück in die Siedlung
		hurt = 120.0; gmode = 0
		world.toast("🤕 %s ist verletzt und geht zurück in die Siedlung." % nm)

func alive() -> bool: return hp > 0.0

# ---------- Wache: Rang (Web uLv/uMul/wXP) und Posten auf Turm/Mauer (Web towG/wlG) ----------
const RANG_XP := [0, 15, 45, 100, 190, 330]
var xp := 0
var perch := -1e9          # Höhe des Postens (Turmplattform/Wehrgang), sonst Boden
var post = null            # {"k", "top", "foot", "out"}
var _post_t := 0.0
var _shot_cd := 0.0
func rank() -> int:
	var l := 1
	while l < 6 and xp >= RANG_XP[l]: l += 1
	return l
func rank_mul() -> float: return 1.0 + 0.15 * (rank() - 1)
func add_xp(a: int) -> void:
	var l0 := rank(); xp += a
	if rank() > l0: world.toast("🎖 %s ist jetzt Rang %d (%s) – kämpft stärker." % [nm, rank(), "★".repeat(rank() - 1)])

func _unperch() -> void:
	if post == null: return
	if perch > -1e8: position = post["foot"]; position.y = world.h(position.x, position.z)
	post = null; perch = -1e9

func _post(dt: float) -> bool:
	if post == null:
		_post_t -= dt
		if _post_t > 0.0: return false
		_post_t = 3.0
		post = mgr.free_post(self)
		if post == null: return false
	if not mgr.post_ok(post): _unperch(); return false
	if perch < -1e8:   # erst zum Fuß von Leiter/Treppe laufen, dann hinauf
		var ft: Vector3 = post["foot"]
		var tp: Vector3 = post["top"]
		if Vector2(ft.x - position.x, ft.z - position.z).length() > 1.6 and Vector2(tp.x - position.x, tp.z - position.z).length() > 3.2:   # Turm ist ein Hindernis: am Sockel reicht
			_steer_to(ft, RUN); state = "go"; _move(dt); return true
		perch = post["top"].y
		if world.player.global_position.distance_to(position) < 40.0: world.toast("🏹 %s besetzt %s und schießt von oben." % [nm, "den Wachturm" if String(post["k"]).begins_with("t") else "den Wehrgang"])
	position = post["top"]; speed = 0.0; state = "idle"
	_show_tool("bow")
	var tw: bool = String(post["k"]).begins_with("t")
	var ar: bool = world.research != null and world.research.has("arch")
	var e = world.creatures.nearest_hostile(position, (36.0 if ar else 26.0) if tw else 32.0)
	_shot_cd -= dt
	if e:
		yaw = atan2(e.position.x - position.x, e.position.z - position.z)
		if _shot_cd <= 0.0:
			_shot_cd = 2.6 * (0.7 if ar else 1.0)
			world.defense._arrow(position + Vector3(0, 1.4, 0), e, 12.0 * rank_mul(), self)
	elif post["out"] != Vector3.ZERO: yaw = atan2(post["out"].x, post["out"].z)
	_move(dt)
	return true

func save() -> Dictionary:
	return {"nm": nm, "male": male, "job": job, "rec": recruited, "hun": hun, "mood": mood, "look": look, "tal": tal, "ga": ga, "xp": xp, "tk": tk, "tl": tl, "dr": dr,
		"pos": [position.x, position.z]}

# ---------- Bergmann + Geleitschutz (Web Job 9/13, cvRisk, escort) ----------
## Bergmann geht in eine entdeckte Höhle, bleibt eine Weile unten und bringt Erz und Kohle ins Lager.
## Unten drohen Steinschlag und Höhlenbären – ein Geleitschutz senkt das Risiko auf 30 % und wehrt Bären ab.
var cave_t := 0.0     # > 0: unten in der Höhle
var esc = null        # Bergmann: sein Geleitschutz
var _cave_warn := false
func _door():
	if world.caves == null: return null
	var best = null; var bd := 1e9
	for cv in world.caves.caves:
		if not cv.get("seen", false): continue
		var d: float = (cv["door"] as Vector3).distance_to(position)
		if d < bd: bd = d; best = cv["door"]
	return best

func _job_miner(dt: float) -> void:
	if hurt > 0.0: _idle_near_base(); return   # verletzt: ruht sich aus
	if cave_t > 0.0:
		cave_t -= dt
		if cave_t <= 0.0: _cave_out()
		return
	var d = _door()
	if d == null:
		if not _cave_warn: _cave_warn = true; world.toast("%s: „Ich kenne keine Höhle. Betritt erst selbst eine, dann gehe ich dort Erz holen.“" % nm)
		_idle_near_base(); return
	if not _arrive(d, 1.6): return
	cave_t = 45.0; visible = false; speed = 0.0
	if esc and is_instance_valid(esc) and esc.job == 16 and esc.position.distance_to(position) < 4.0: esc.cave_t = 45.0; esc.visible = false

func _cave_out() -> void:
	visible = true
	var e = esc if esc and is_instance_valid(esc) and esc.job == 16 and esc.cave_t > 0.0 else null
	if e: e.cave_t = 0.0; e.visible = true
	var loot := {"ore": randi_range(2, 4), "coal": randi_range(1, 3)}
	if randf() < 0.15: loot["gold"] = 1
	if not has_tool(): for k in loot: loot[k] = maxi(1, int(loot[k]) / 2)
	var rk: float = 0.12 * maxf(0.4, 1.0 - 0.08 * (rank() - 1)) * (0.3 if e else 1.0)
	if randf() < rk:
		var r := randf()
		if r < 0.6:
			for k in loot: loot[k] = int(loot[k]) / 2
			hurt = 90.0; world.toast("🤕 Steinschlag! %s wurde in der Höhle verletzt, bringt weniger mit und muss sich ausruhen." % nm)
		elif r < 0.95 or e:
			if e: e.add_xp(4); world.toast("⚔ %s hat %s in der Höhle gegen einen Höhlenbären verteidigt!" % [e.nm, nm])
			else: loot = {}; hurt = 150.0; world.toast("🐻 Ein Höhlenbär hat %s angegriffen – ohne Beute geflohen! Ein Geleitschutz schützt deine Bergleute." % nm)
		else:
			world.toast("💀 %s ist in der Höhle verschollen … Mit Geleitschutz wäre das nicht passiert." % nm)
			mgr.settler_died(self); return
	add_xp(1)
	if not loot.is_empty(): carry = loot

func _job_escort(dt: float) -> void:
	if cave_t > 0.0: return   # unten beim Bergmann
	var foe = world.creatures.nearest_hostile(position, 10.0)
	if foe: _fight(foe, dt); return
	var m = null
	for q in mgr.list:
		if is_instance_valid(q) and q.recruited and q.job == 15 and q.esc == self: m = q; break
	if m == null:
		for q in mgr.list:
			if is_instance_valid(q) and q.recruited and q.job == 15 and not (q.esc and is_instance_valid(q.esc) and q.esc.job == 16): m = q; q.esc = self; break
	if m == null: _idle_near_base(); return
	if m.cave_t > 0.0:   # Bergmann ist schon unten: hinterher
		var d = m._door()
		if d and _arrive(d, 1.8): cave_t = m.cave_t; visible = false
		return
	var tp: Vector3 = m.position - Vector3(sin(m.yaw), 0, cos(m.yaw)) * 1.6
	if position.distance_to(tp) > 1.2: _steer_to(tp, RUN if position.distance_to(tp) > 6.0 else WALK * 1.4); state = "go"
	else: speed = 0.0; state = "idle"

