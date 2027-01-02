extends Node3D
const SchildMod := preload("res://scripts/schild_mod.gd")
## Ein Lebewesen: Wildtier, Wolf, Bandit, Untoter, Goblin.
## Steuerung (wandern, fliehen, jagen, angreifen), Animation, Leben, Tod, Beute.
## Die Arten stehen in creatures.gd (SPEC). Menschen nutzen den Figuren-Baukasten (character.gd).

const Outfits := preload("res://scripts/outfits.gd")

var world
var mgr
var kind := ""
var spec: Dictionary
var hp := 10.0
var max_hp := 10.0
var state := "idle"       # idle, wander, flee, chase, attack, return, dead, carcass
var yaw := 0.0
var speed := 0.0
const Weapons := preload("res://scripts/weapons.gd")
var home := Vector3.ZERO
var route: Array = []
var horse: Node3D = null
var horse_ap: AnimationPlayer = null
var _fire_t := 4.0
var _avoid_side := 1.0
var _avoid_t := 0.0      # Wegpunkte (Straße) für Karawanen und Reisende
var goal := Vector3.ZERO
var t_state := 0.0
var atk_cd := 0.0
var atk_t := -1.0         # läuft ein Angriff: Zeit seit Beginn
var aware := 0.0          # Schleichen: Verdacht 0–1,2 (ab 1 Alarm)
var alert := false
var last_seen := Vector3.INF
var _st_t := 0.0; var _st_vis := 0.0; var _lost_t := 0.0
var quiet_death := false   # leise ausgeschaltet: kein Lärm
var aggro := false        # (Wildschwein) wurde angegriffen
var foe = null            # aktuelles Ziel (Spieler oder Siedler mit take_damage)
var dead_t := 0.0
var hit_t := 0.0
var camp := -1            # Banditenlager-Nummer
var fortress := -1        # Festung (realm.places)
var raid := false         # Überfall (keine Leine)
var burn := false         # Untote verbrennen bei Tag
var looted := false
var cave := -1             # in welcher Höhle (−1 = draußen)

var model: Node3D
var ap: AnimationPlayer
var human = null          # Character bei Menschen
var amap := {}
var cur_anim := ""
var hiebe := []
var base_scale := 1.0

func setup(w, m, k: String, s: Dictionary, pos: Vector3) -> void:
	world = w; mgr = m; kind = k; spec = s
	max_hp = float(s.get("hp", 20)); hp = max_hp
	home = pos; goal = pos
	position = pos
	yaw = randf() * TAU
	_build_model()
	state = "wander"; t_state = randf() * 3.0

func _build_model() -> void:
	if spec.has("build"):
		match String(spec["build"]):
			"target": model = _target_model()
			"puppe": model = Moebel.knoten("Strohpuppe", false)
			"ram": model = load("res://scripts/siegeworks.gd").ram_model()
			"blide": model = load("res://scripts/siege_models.gd").trebuchet_model()
			"cannon": model = load("res://scripts/siege_models.gd").cannon_model()
			_: model = load("res://scripts/siege.gd").catapult()
		add_child(model); ap = null
		base_scale = 1.0
		return
	if spec.has("role") or spec.has("pk"):
		var lk := {"male": randf() < 0.8, "hair": ["Buzzed", "SimpleParted", "Long"].pick_random(), "skin": "Light",
			"hair_color": ["braun", "schwarz", "dunkelbraun", "rot"].pick_random()}
		if spec.has("pk"): human = Character.make({"pk": String((spec["pk"] as Array).pick_random()), "sc": 1.0})   # Web-Figuren: Skelette, Goblins, Golems
		else: human = Character.make(_vary(Outfits.role(String(spec["role"]), lk)))
		model = human
		add_child(model)
		ap = human.anim
		if spec.has("arms"):
			var wk := String((spec["arms"] as Array).pick_random())
			var ba := BoneAttachment3D.new(); ba.bone_name = Weapons.knochen(wk); human.skel.add_child(ba)
			var wn: Node3D = Weapons.hold(world.player._bow() if wk == "bow" else Weapons.make(wk), wk)   # gleicher Griff wie beim Spieler
			ba.add_child(wn)
			if not wk in ["spear", "bow", "lbow"]: set_meta("nahkampf", wk)
			if wk == "spear": set_meta("speer", true)   # Speer sticht (eigener Clip), statt wie ein Schwert zu hauen
			var sk: String = String((spec.get("shields", [""]) as Array).pick_random())
			if sk != "":
				# Schild am Unterarm festgeschnallt (wie echte Schilde), Vorderseite nach außen
				var bl := BoneAttachment3D.new(); bl.bone_name = "lowerarm_l"; human.skel.add_child(bl)
				var col: Color = spec.get("herald", spec.get("shield_col", Weapons.SHIELD_COLS.pick_random()))
				var sh: Node3D = Weapons.strap(Weapons.shield(sk, col))
				bl.add_child(sh)
		elif spec.has("weapon"):
			var ba := BoneAttachment3D.new(); ba.bone_name = "hand_r"; human.skel.add_child(ba)
			var wpn: Node3D = (load(String(spec["weapon"])) as PackedScene).instantiate()
			wpn.scale = Vector3.ONE * float(spec.get("weapon_scale", 1.0))
			wpn.rotation_degrees = spec.get("weapon_rot", Vector3(0, 0, 0))
			wpn.position = spec.get("weapon_pos", Vector3(0, 0, 0))
			ba.add_child(wpn)
		amap["aim"] = "Bow_Draw"
		if spec.has("arms") and has_meta("nahkampf") and load("res://scripts/pk_anim.gd").has_clips(human) and not spec.has("h_attack") and not spec.get("horse", false): hiebe = ["Zwei_0", "Zwei_1", "Zwei_2"] if get_meta("nahkampf") == "gsword" else ["Hieb_0", "Hieb_1", "Hieb_2"]   # nicht immer derselbe Schlag
		for r in ["idle", "walk", "run", "attack", "die", "hit"]:
			amap[r] = String(spec.get("h_" + r, {"idle": "Idle", "walk": "Walk", "run": "Jog_Fwd", "attack": "Sword_Attack", "die": "Death01", "hit": "Hit_Chest"}[r]))
		if has_meta("speer") and not spec.get("horse", false) and not spec.has("h_attack") and human.anim.has_animation("spear_stoss"): amap["attack"] = "Spear_Thrust"
		if spec.get("horse", false):
			# Reiter im Sattel: eigenes Pferd unter der Figur, Reiter in Sitzhaltung
			horse = (load("res://assets/animals/Horse.glb") as PackedScene).instantiate(); horse.scale = Vector3.ONE * 0.25
			add_child(horse); horse_ap = horse.find_child("AnimationPlayer", true, false)
			human.position = Vector3(0, 0.92, -0.28)
			for r in ["idle", "walk", "run", "hit"]: amap[r] = "Driving"
	else:
		var path: String = String(spec["model"]) if not spec.has("models") else String((spec["models"] as Array).pick_random())
		model = (load(path) as PackedScene).instantiate()
		if path.ends_with(".glb"):   # vergessene Hilfskörper der Modellbauer (ohne Skelett): Zylinder im Huhn, weiße Bodenplatte unter Hirsch und Hirschkuh
			for mi in model.find_children("*", "MeshInstance3D", true, false): if (mi as MeshInstance3D).skin == null: mi.free()
		base_scale = float(spec.get("scale", 1.0)) * randf_range(0.92, 1.08)
		model.scale = Vector3.ONE * base_scale   # vor dem Einfügen: danach richtet sich die Würfelgröße (sonst zehnmal zu fein)
		add_child(model)
		ap = model.find_child("AnimationPlayer", true, false)
		_map_anims()
		if spec.get("sattel", false): model.get_node("Koerper/Sattel").visible = true
		if spec.has("skin_fix"): _recolor_skin()
	world.animlod.register(ap, self)
	if spec.has("role") or spec.has("pk"): base_scale = float(spec.get("scale", 1.0)) * randf_range(0.92, 1.08)
	model.scale = Vector3.ONE * base_scale
	model.position.y = float(spec.get("fuss", 0.0)) * base_scale   # Modelle, deren Füße unter dem Nullpunkt liegen (Fuchs steckte im Boden)
	model.rotation.y = deg_to_rad(float(spec.get("rot", 0.0)))
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## Jede Figur etwas anders: Helm/Kapuze/Umhang wechseln, Stofffarben leicht verschieben, Wappenfarbe der Festung
func _vary(o: Dictionary) -> Dictionary:
	var g: Array = (o.get("gear", []) as Array).duplicate()
	var drop := func(k: String, p: float):
		if g.has(k) and randf() < p: g.erase(k)
	var add := func(k: String, p: float):
		if not g.has(k) and randf() < p: g.append(k)
	match String(spec.get("role", "")):
		"bandit": drop.call("kapuze", 0.4); drop.call("gesichtstuch", 0.5); add.call("schulterschutz_leder", 0.3)
		"wache":
			var r := randf()
			if r < 0.3: g.erase("eisenhut"); g.append("nasalhelm")
			elif r < 0.45: g.erase("eisenhut")
			add.call("schulterschutz_leder", 0.4)
		"ritter": add.call("umhang_wolle", 0.35)
		"nordmann":
			if not spec.get("jarl", false): drop.call("nasalhelm", 0.2); drop.call("umhang_wolle", 0.3)
			else: g.erase("nasalhelm"); g.append("krone")
	o["gear"] = g
	var cols: Dictionary = (o.get("colors", {}) as Dictionary).duplicate()
	if cols.has("a"):
		var c: Color = cols["a"]
		cols["a"] = Color.from_hsv(fposmod(c.h + randf_range(-0.06, 0.06), 1.0), clampf(c.s * randf_range(0.7, 1.3), 0.0, 1.0), clampf(c.v * randf_range(0.8, 1.2), 0.05, 1.0), c.a)
	for k in ["a"]:
		if spec.has(k): cols[k] = spec[k]
	o["colors"] = cols
	if spec.has("volk"): o["volk"] = spec["volk"]
	if spec.has("herald"): o["cloth"] = spec["herald"]
	elif spec.has("cloth"): o["cloth"] = spec["cloth"]
	elif o.has("cloth"):
		var cc: Color = o["cloth"]; o["cloth"] = cc.lerp(Weapons.SHIELD_COLS.pick_random(), 0.35)
	if spec.has("trim"): o["trim"] = spec["trim"]
	return o

## Animationsnamen der Pakete auf Rollen abbilden (Idle/Walk/Run/Attack/Die/Hit)
func _map_anims() -> void:
	if ap == null: return
	var names := ap.get_animation_list()
	var want := {"idle": ["Idle", "Stand", "Idle.000"], "walk": ["Walk", "Walking", "WalkSlow"], "run": ["Run", "Run_Weapon", "Walking", "Walk"],
		"attack": ["SwordSlash", "Sword_Attack", "Punch", "Attack", "Jump"], "die": ["Death", "Die.000", "Dying", "Defeat"], "hit": ["RecieveHit", "Hit"]}
	for r in want:
		for w in want[r]:
			for n in names:
				var short := String(n).get_slice("/", 1) if String(n).contains("/") else String(n)
				if short.get_slice("|", short.get_slice_count("|") - 1) == w:
					amap[r] = n; break
			if amap.has(r): break
	if not amap.has("idle") and names.size() > 0: amap["idle"] = names[0]
	for r in ["walk", "run"]:
		if not amap.has(r): amap[r] = amap.get("walk", amap["idle"])
	for k in amap:
		var a: Animation = ap.get_animation(amap[k])
		if a and k in ["idle", "walk", "run"]: a.loop_mode = Animation.LOOP_LINEAR
	for k in spec.get("anims", {}):
		var want_n: String = spec["anims"][k]
		for n in names:
			if String(n) == want_n or String(n).ends_with("|" + want_n) or String(n).ends_with("/" + want_n): amap[k] = n; break

## Menschen-Haut im Charakterpaket ist schwarz (Stil des Pakets) – für Goblins/Untote eigene Hautfarbe
func _recolor_skin() -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s) as StandardMaterial3D
			if mat and String(mat.resource_name) == "Skin":
				var nm := mat.duplicate() as StandardMaterial3D
				nm.albedo_color = spec["skin_fix"]
				m.set_surface_override_material(s, nm)

func _play(role: String, blend := 0.2, spd := 1.0, restart := false) -> void:
	var n: String = amap.get(role, "")
	if n == "": return
	if human:
		if restart: human.cur = ""
		human.play(n, blend, spd); return
	if ap == null: return
	if cur_anim != n or restart:
		ap.play(n, blend, spd); cur_anim = n
	else:
		ap.speed_scale = spd

# ---------------- Verhalten ----------------
func tick(dt: float, near: bool) -> void:
	if state == "carcass":
		dead_t += dt
		if dead_t > float(spec.get("rot_time", 180.0)): mgr.remove(self)
		return
	if state == "dead":
		dead_t += dt
		if dead_t > 1.6:
			if spec.get("carcass", false): state = "carcass"; dead_t = 0.0
			elif dead_t > 6.0: mgr.remove(self)
		return
	if has_meta("td"): speed = 0.0; return   # wird gerade leise ausgeschaltet
	if stoss.length_squared() > 0.02:   # Rückstoß gleitet, statt zu springen
		var nz := position + stoss * dt
		if _walk_ok(nz): position = Vector3(nz.x, position.y, nz.z)
		stoss *= exp(-9.0 * dt)
	if taumel > 0.0:   # getroffen: kurz außer Gefecht (wie Web v1.52), der begonnene Schlag verzögert sich
		taumel -= dt; speed = 0.0; _move(dt); return
	atk_cd -= dt; t_state -= dt; hit_t = maxf(0.0, hit_t - dt)
	if burn and world.is_day():
		hp -= 6.0 * dt
		if randf() < dt * 6.0: world.fx_smoke(global_position + Vector3(0, 1.0, 0))
		if hp <= 0.0: die(null); return
	var pl = world.player
	var pp: Vector3 = pl.global_position
	var dpl := Vector2(pp.x - position.x, pp.z - position.z).length()
	if absf(pp.y - position.y) > 40.0: dpl = 9999.0      # Spieler in der Höhle bzw. draußen
	var b: String = spec.get("ai", "passive")
	match b:
		"passive": _passive(dpl, pp)
		"defensive": _defensive(dpl, pp)
		"hostile": _hostile(dpl, pp, dt)
		"pet": _pet(dpl, pp)
		"caravan":
			# Straße entlang: nächsten Wegpunkt ansteuern, danach zum Ziel (home)
			while not route.is_empty() and Vector2(position.x - route[0].x, position.z - route[0].z).length() < 2.5: route.pop_front()   # while: auch bei seltenen Fern-Ticks weiterfahren
			_steer_to(route[0] if not route.is_empty() else home, float(spec.get("walk", 2.0))); state = "wander"
		"ally": _ally()
		"duel": _hostile(dpl, pp, dt)   # Turnierritter: nur gegen den Spieler, Verbündete greifen nicht ein
		"dummy": speed = 0.0
		"ram": if world.angriff: world.angriff.ram_tick(self, dt)   # feindlicher Rammbock (angriff.gd)
		"siege":
			speed = 0.0; state = "wander"
			_fire_t -= dt
			if _fire_t <= 0.0 and world.siege:
				_fire_t = float(spec.get("fire_cd", 9.0)) * randf_range(0.85, 1.15)
				world.siege.fire(self)
	_move(dt)
	if atk_t >= 0.0: _attack_step(dt)

## Verbündeter Krieger: verteidigt die Siedlung
func _ally() -> void:
	if has_meta("army"): return _army()
	var b: Vector3 = get_meta("home") if has_meta("home") else world.settlers.base()   # Besatzung: ihr Ort
	var h = mgr.nearest_hostile(position, 25.0)
	if h:
		var hp: Vector3 = h.global_position
		_chase(h, Vector2(hp.x - position.x, hp.z - position.z).length(), hp); return
	foe = null
	if position.distance_to(b) > 10.0: _steer_to(b, float(spec.get("walk", 1.6)) * 1.5); state = "wander"
	else: _wander()

## Soldat deines Heers: kämpft gegen Feinde in der Nähe, sonst Formationsplatz (folgen/halten/heim)
func _army() -> void:
	var R = world.realm
	var anchor: Vector3 = world.player.global_position if R.army_mode == 0 else position
	if R.army_mode == 3: anchor = R.campaign_anchor()
	if has_meta("climb"): return   # klettert gerade die Leiter hoch
	var sq: Dictionary = R.squad(self)
	var o: int = int(sq.get("o", 0)) if R.army_mode in [0, 1] else -1   # Trupp-Befehl (nur beim Folgen/Halten; Heim und Feldzug gelten fürs ganze Heer)
	if o == R.O_HOLD: anchor = sq.get("hold", anchor)   # haltender Trupp verteidigt seinen Platz, nicht deinen
	var h = null
	if o == R.O_CLIMB and _climb(sq): return
	if o == R.O_ATK and is_instance_valid(sq.get("tgt")) and sq["tgt"].alive(): h = sq["tgt"]
	elif o in [R.O_CREW, R.O_CLIMB]: h = null   # Mannschaft bleibt am Gerät (wehrt sich nur aus nächster Nähe)
	elif o == R.O_SALLY:
		h = R.sally_target(position)
		if h == null: sq["o"] = R.O_FOLLOW; world.toast(tr("Ausfall geglückt – die Geräte sind zerstört!"))
	elif o == R.O_ATK or o == R.O_STURM: h = R.army_foe(position, 40.0)
	elif o == R.O_BACK: h = null
	else: h = R.army_foe(anchor, 4.0 if R.turtle(self) else (40.0 if R.army_mode == 3 else 18.0))
	if h == null and o != R.O_BACK: h = R.army_foe(position, 2.5 if o == R.O_CREW else 4.0)   # nur Selbstverteidigung – sonst nicht vom Spieler weglocken lassen
	if h and o not in [R.O_ATK, R.O_STURM, R.O_SALLY] and h.global_position.distance_to(anchor) > (45.0 if R.army_mode == 3 else 26.0): h = null
	if h and h.fortress >= 0 and h.perch < -1e8 and not has_meta("in"):   # Wachen hinter geschlossenem Tor sind (noch) nicht erreichbar
		var fp: Dictionary = R.places[h.fortress]
		if R.gate_closed(fp) and h.position.distance_to(fp["pos"]) < float(fp.get("R", 20.0)) - 1.0: h = null
	if h == null and spec.has("range") and o not in [R.O_BACK, R.O_CREW, R.O_CLIMB]: h = R.wall_foe(position, float(spec["range"]) + 2.0)   # Deckungsfeuer auf Mauerschützen
	if h == null and o in [R.O_ATK, R.O_STURM]: R.squad_done(self)   # Ziel besiegt: Trupp bleibt stehen
	if h and R.army_mode == 3 and not R.pcamp.is_empty():   # Tor zu: nicht gegen Wachen hinter der Mauer kämpfen, erst das Tor
		var tp: Dictionary = R.places[int(R.pcamp["ti"])]
		if R.gate_closed(tp) and h.position.distance_to(tp["pos"]) < float(tp.get("R", 20.0)) - 1.0: h = null
	if h:
		var hp: Vector3 = h.global_position
		SchildMod.an_figur(self, 0); _chase(h, Vector2(hp.x - position.x, hp.z - position.z).length(), hp); return
	foe = null
	var slot: Vector3 = R.army_slot(self)
	SchildMod.an_figur(self, (1 if R.squad_members(maxi(R.SQ.find(kind), 0)).find(self) < 3 else 2) if R.turtle(self) else 0)   # Schildkröte: vorn Wand, dahinter Dach
	var d := Vector2(slot.x - position.x, slot.z - position.z).length()
	if R.army_mode in [0, 3] and (d > 60.0 or absf(slot.y - position.y) > 30.0) and world.h(slot.x, slot.z) > world.WATER_H:
		position = Vector3(slot.x, world.h(slot.x, slot.z), slot.z); return
	if d > 0.8:
		_steer_to(slot, float(spec.get("run", 4.6)) if d > 6.0 else float(spec.get("walk", 1.8)) * 1.4); state = "wander"
		# hängt fest (Mauer, Haus)? nach 4 s ohne Fortschritt an den Platz nachrücken
		var best_d: float = float(get_meta("ad", 1e9))
		if d < best_d - 0.5: set_meta("ad", d); set_meta("at", 0.0)
		else:
			set_meta("at", float(get_meta("at", 0.0)) + get_process_delta_time())
			if float(get_meta("at")) > 4.0 and d > 8.0 and world.h(slot.x, slot.z) > world.WATER_H:
				position = Vector3(slot.x, world.h(slot.x, slot.z), slot.z); set_meta("ad", 1e9); set_meta("at", 0.0)
	else:
		speed = 0.0; state = "idle"; set_meta("ad", 1e9)
		if R.army_mode == 0: yaw = world.player.model_yaw + PI

## Leiter hinauf: am Fuß angekommen → in 2,6 s hoch über die Brüstung, dann in den Burghof hinunter (danach Sturm)
func _climb(sq: Dictionary) -> bool:
	var e: Dictionary = sq.get("eng", {})
	var lt: Array = (e.get("store", {}) as Dictionary).get("lt", [])
	if lt.size() < 5 or has_meta("in"): return false
	var base: Vector3 = e["pos"]
	if Vector2(base.x - position.x, base.z - position.z).length() > 2.5: return false
	var top := Vector3(lt[0], lt[1], lt[2]); var outw := Vector3(lt[3], 0, lt[4])
	var hi: Vector3 = top + outw * 1.15 + Vector3(0, 1.8, 0)
	var inside: Vector3 = top - outw * 3.5; inside.y = world.h(inside.x, inside.z)
	set_meta("climb", true); speed = 0.0; yaw = atan2(-outw.x, -outw.z); _play("walk", 0.2)
	var p0 := position
	var tw := create_tween()
	var wait: int = world.realm.army.filter(func(m): return m.has_meta("climb")).size()   # nacheinander, nicht alle auf einmal
	tw.tween_interval(wait * 0.9)
	tw.tween_method(func(k: float):
		var q: Vector3 = p0.lerp(hi, k) if k < 0.8 else hi.lerp(inside, (k - 0.8) / 0.2)
		position = q; perch = q.y, 0.0, 1.0, 3.2)
	tw.tween_callback(func():
		perch = -1e9; remove_meta("climb"); set_meta("in", true)
		world.realm.climbed(self))
	return true

## Gezähmter Hund: folgt, verteidigt, kommt mit in Höhlen
func _pet(dpl: float, pp: Vector3) -> void:
	if absf(pp.y - position.y) > 30.0 or dpl > 40.0:
		if world.boat and world.boat.on: speed = 0.0; return
		cave = world.caves.current if world.caves else -1
		var tp := pp + Vector3(randf_range(-1.5, 1.5), 0, randf_range(1.0, 2.0))
		position = Vector3(tp.x, world.caves.floor_y(cave) if cave >= 0 else world.h(tp.x, tp.z), tp.z)
		return
	var anc: Vector3 = get_meta("stay") if has_meta("stay") else pp   # Hund „Hier bleiben“: bewacht die Stelle
	var dm: int = int(get_meta("dmode", 0))   # Web DGM: 0 folgt, 1 bleibt, 2 Angriff, 3 passiv
	var h = null if dm == 3 else mgr.nearest_hostile(position if dm == 2 else anc, 22.0 if dm == 2 else (9.0 if dm == 1 else 14.0))
	if h and not world.player_dead and absf(h.position.y - position.y) < 20.0:
		var hp: Vector3 = h.global_position
		_chase(h, Vector2(hp.x - position.x, hp.z - position.z).length(), hp)
		return
	foe = null
	if has_meta("stay"):
		if position.distance_to(anc) > 1.5: _steer_to(anc, float(spec.get("walk", 1.4)) * 1.8); state = "wander"
		else: speed = 0.0; state = "idle"
		return
	if dpl > 3.2:
		_steer_to(pp, float(spec.get("run", 6.0)) if dpl > 7.0 else float(spec.get("walk", 1.4)) * 1.8)
		state = "wander"
	else:
		speed = 0.0; state = "idle"

func _passive(dpl: float, pp: Vector3) -> void:
	if has_meta("lured"):   # angelockt (Web lure): folgt dem Spieler ins Gehege
		if dpl > 2.5: _steer_to(pp, float(spec.get("walk", 1.4)) * 1.6); state = "wander"
		else: speed = 0.0; state = "idle"
		return
	var fr: float = float(spec.get("flee_r", 12.0)) * (1.6 if world.player.velocity.length() > 5.0 else 1.0)
	if dpl < fr and state != "flee":
		state = "flee"; t_state = randf_range(5.0, 9.0)
	if state == "flee":
		var away := Vector3(position.x - pp.x, 0, position.z - pp.z).normalized()
		_steer_dir(away, float(spec.get("run", 6.0)))
		if t_state <= 0.0 and dpl > fr * 1.4: state = "wander"; t_state = 1.0
		return
	_wander()

func _defensive(dpl: float, pp: Vector3) -> void:
	if aggro:
		_chase(world.player, dpl, pp)
		if position.distance_to(home) > float(spec.get("leash", 35.0)) or dpl > 30.0: aggro = false; state = "return"
		return
	if state == "return":
		_steer_to(home, float(spec.get("walk", 1.5)))
		if position.distance_to(home) < 3.0: state = "wander"
		return
	_wander()

func _hostile(dpl: float, pp: Vector3, dt: float) -> void:
	var ar: float = float(spec.get("aggro_r", 14.0)) * (1.5 if not world.is_day() else 1.0)
	if world.player_dead: ar = 0.0
	if world.laufbahn and world.laufbahn.eigen(self):   # Heer deines Volks kämpft wie jedes Heer, nur nicht gegen dich
		if has_meta("fz") and (not has_meta("bt") or world.laufbahn.feldzug.dicht()): return world.laufbahn.feldzug.schritt(self)
		if not has_meta("bt"): return _kamerad(ar)
	# Ziel wählen: Spieler, sonst nächster Siedler/Tier in Reichweite (Wölfe jagen auch Wild)
	var tgt = null; var td := 1e9
	var st = world.stealth
	if st and st.humanoid(self) and not raid and not has_meta("bt"):   # Menschen sehen nur nach vorn und ohne Hindernis
		if dpl < 70.0 and st.update(self, dt, dpl): tgt = world.player; td = dpl
		elif aware > 0.3 and last_seen != Vector3.INF and position.distance_to(home) < float(spec.get("leash", 40.0)):   # misstrauisch: nachsehen
			if Vector2(last_seen.x - position.x, last_seen.z - position.z).length() > 1.5: _steer_to(last_seen, float(spec.get("walk", 1.5)) * 1.15); state = "wander"
			else: speed = 0.0; yaw += dt * 1.2   # umschauen
			return
	elif (dpl < ar * (0.6 if st and st.sneak else 1.0) and (not has_meta("bt") or has_meta("btown"))) or (aggro and dpl < ar * 2.0): tgt = world.player; td = dpl   # Heere anderer Reiche greifen dich nur an, wenn du sie angreifst
	if tgt == null and mgr.has_method("near_prey"):
		var pr = mgr.near_prey(self, ar)
		if pr: tgt = pr; td = Vector2(pr.global_position.x - position.x, pr.global_position.z - position.z).length()
	if tgt != null and fortress >= 0 and _hinter_tor(tgt.global_position): tgt = null; aggro = false
	if tgt != null and (raid or position.distance_to(home) < float(spec.get("leash", 40.0)) or aggro):
		_chase(tgt, td, tgt.global_position)
		return
	if raid and mgr.raid_goal(self) != Vector3.INF:
		while not route.is_empty() and Vector2(position.x - route[0].x, position.z - route[0].z).length() < 4.0: route.pop_front()   # Heere: erst der Weg um Wasser und Orte (realm._camp_spawn)
		_steer_to(route[0] if not route.is_empty() else mgr.raid_goal(self), float(spec.get("walk", 1.5)) * 1.3)
		return
	if position.distance_to(home) > float(spec.get("leash", 40.0)) * 0.8:
		_steer_to(home, float(spec.get("walk", 1.5)))
		aggro = false
		return
	_wander()

## Burgwache drinnen, Ziel draußen, Tor zu: sie bleibt im Hof, statt durch das geschlossene Tor zu laufen
func _hinter_tor(z: Vector3) -> bool:
	var pl: Dictionary = world.realm.places[fortress]; var r: float = float(pl.get("R", 20.0)) - 1.0
	return position.distance_to(pl["pos"]) < r and z.distance_to(pl["pos"]) > r and world.realm.gate_closed(pl)

## Soldat deines Volks (Volk-Modus): lässt dich in Ruhe, verteidigt seinen Ort gegen echte Feinde
func _kamerad(ar: float) -> void:
	aware = 0.0; alert = false
	var f = mgr.nearest_hostile(position, ar)
	if f and position.distance_to(home) < float(spec.get("leash", 40.0)):
		var fp: Vector3 = f.global_position; _chase(f, Vector2(fp.x - position.x, fp.z - position.z).length(), fp); return
	if position.distance_to(home) > float(spec.get("leash", 40.0)) * 0.8: _steer_to(home, float(spec.get("walk", 1.5))); return
	_wander()

var taumel := 0.0
var stoss := Vector3.ZERO
func _gross() -> bool: return float(spec.get("hp", 30)) >= 150.0 or float(spec.get("height", 1.7)) > 2.2   # Bosse taumeln nicht
func _chase(tgt, d: float, tp: Vector3) -> void:
	foe = tgt
	var rng: float = float(spec.get("range", 0.0))
	if rng > 0.0 and tgt != world.player:   # Bogenschütze deines Heers: Abstand halten und schießen
		if d > rng: _steer_to(tp, float(spec.get("run", 5.0))); state = "chase"; return
		speed = 0.0; yaw = atan2(tp.x - position.x, tp.z - position.z); state = "attack"
		if atk_cd <= 0.0:
			atk_cd = float(spec.get("atk_cd", 2.4)) * randf_range(0.85, 1.15)
			_play("aim", 0.1, 1.4, true)
			world.defense._arrow(position + Vector3(0, 1.45, 0) + Vector3(sin(yaw), 0, cos(yaw)) * 0.5, tgt, float(spec.get("dmg", 8)))
		return
	var reach: float = float(spec.get("reach", 1.6))
	if human and tgt == world.player:   # Armlänge Abstand: sonst füllt der Kopf in der Ego-Sicht das Bild. Geschlagen wird bis reach + 0,7 m.
		reach = maxf(reach, 1.95)
		if d < 1.6 and atk_t < 0.0 and stoss.length_squared() < 0.02: stoss = Vector3(position.x - tp.x, 0, position.z - tp.z).normalized() * 4.0
	if d > reach:
		_steer_to(tp, float(spec.get("run", 5.0)))
		state = "chase"
	else:
		speed = 0.0
		yaw = atan2(tp.x - position.x, tp.z - position.z)
		state = "attack"
		if atk_cd <= 0.0 and atk_t < 0.0:
			atk_t = 0.0; atk_cd = float(spec.get("atk_cd", 1.6))
			if not hiebe.is_empty(): amap["attack"] = hiebe.pick_random()
			_play("attack", 0.1, float(spec.get("atk_speed", 1.0)), true)
			if kind in ["untoter", "goblin", "wolf", "polarwolf", "wildschwein"] and randf() < 0.5: world.sound.play("growl", global_position + Vector3(0, 1, 0), -4.0, 0.8 if kind == "untoter" else 1.3)
			if spec.has("warn") and tgt == world.player: world.creature_warn(self)

func _attack_step(dt: float) -> void:
	var before := atk_t
	atk_t += dt
	var hit_at: float = float(spec.get("hit_at", 0.45))
	if before < hit_at and atk_t >= hit_at and foe and is_instance_valid(foe) and state != "dead":
		var fp: Vector3 = foe.global_position
		if Vector2(fp.x - position.x, fp.z - position.z).length() < float(spec.get("reach", 1.6)) + 0.7:
			if foe == world.player: world.damage_player(float(spec.get("dmg", 5)), self)
			elif foe.has_method("take_damage"):
				if spec.get("ai", "") == "pet": mgr.dog_xp(self, 0.4)
				foe.take_damage((world.realm.tr_d() if world.realm and world.realm.is_mine(self) else 1.0) * float(spec.get("dmg", 5)) * (1.0 + 0.25 * (int(get_meta("dlv", 1)) - 1)) * (float(spec.get("vs_horse", 1.0)) if "spec" in foe and foe.spec.get("horse", false) else 1.0), self)   # Speer gegen Reiter
	if atk_t > float(spec.get("atk_len", 0.9)): atk_t = -1.0

func _wander() -> void:
	if state != "wander" and state != "idle": state = "wander"
	if t_state <= 0.0:
		if randf() < 0.45:
			state = "idle"; t_state = randf_range(2.0, 6.0); speed = 0.0
		else:
			state = "wander"; t_state = randf_range(4.0, 9.0)
			var r: float = float(spec.get("roam", 18.0))
			for i in 6:
				var g := home + Vector3(randf_range(-r, r), 0, randf_range(-r, r))
				if world.walkable(g) and not (fortress >= 0 and _hinter_tor(g)): goal = g; break
	if state == "wander": _steer_to(goal, float(spec.get("walk", 1.4)))
	else: speed = 0.0

func _steer_to(p: Vector3, spd: float) -> void:
	var d := Vector3(p.x - position.x, 0, p.z - position.z)
	if d.length() < 0.6: speed = 0.0; return
	_steer_dir(d.normalized(), spd)

var _sc_t := 0.0
var _st_in := Vector3.ZERO
var _st_out := Vector3.ZERO
var _st_ok := false
func _steer_dir(dir: Vector3, spd: float) -> void:
	# Hindernisse: Wasser, steiler Hang, Gebäude – seitlich ausweichen
	# einmal gewählte Ausweich-Seite eine Weile beibehalten → läuft um Häuser/Felsen herum statt hin und her zu pendeln
	_avoid_t -= get_process_delta_time() if is_inside_tree() else 0.016
	var order := [0.0, 0.6, -0.6, 1.2, -1.2, 2.0, -2.0, 2.6, -2.6]
	if _avoid_t > 0.0: order = [0.0, 0.6 * _avoid_side, 1.2 * _avoid_side, 1.8 * _avoid_side, 2.4 * _avoid_side, -0.6 * _avoid_side, -1.2 * _avoid_side]
	var ok := false
	_sc_t -= get_process_delta_time() if is_inside_tree() else 0.016
	if _sc_t > 0.0 and dir.dot(_st_in) > 0.99:   # Richtung kaum geändert: Ausweich-Ergebnis 0,2 s wiederverwenden (spart Geländeabfragen; _move prüft trotzdem jeden Schritt)
		ok = _st_ok; dir = _st_out
	else:
		_st_in = dir
		for a in order:
			var dd := dir.rotated(Vector3.UP, a)
			if _walk_ok(position + dd * 1.6) and _walk_ok(position + dd * 0.8):
				if a != 0.0: _avoid_side = signf(a); _avoid_t = 1.5
				dir = dd; ok = true; break
		_st_ok = ok; _st_out = dir; _sc_t = 0.2
	if not ok: speed = 0.0; return
	var ty := atan2(dir.x, dir.z)
	yaw = lerp_angle(yaw, ty, 0.25)
	speed = spd

func _walk_ok(p: Vector3) -> bool:
	if cave >= 0: return world.caves.walkable(cave, p)
	return world.walkable(p, position)

func _frei(p: Vector3) -> bool: return world.caves.walkable(cave, p) if cave >= 0 else world.walkable(p)

## Läuft, kommt aber nicht voran: andere Seite versuchen, dann ein anderes Ziel, notfalls aus dem Hindernis heraus
var _stau_p := Vector3.INF
var _stau_t := 0.0
var _stau_n := 0
func _stau_pruefen(dt: float) -> void:
	_stau_t += dt
	if _stau_t < 1.0: return
	_stau_t = 0.0
	var land: bool = cave >= 0 or world.h(position.x, position.z) > world.WATER_H + 0.1
	if land and not _frei(position): _stau_n = 9   # steckt in etwas drin, auch wenn es gerade steht
	elif speed < 0.5 or _stau_p.distance_to(position) > 0.35: _stau_n = 0
	else: _stau_n += 1
	if _stau_n > 0:
		_avoid_side = -_avoid_side if _avoid_side != 0.0 else 1.0; _avoid_t = 1.5; _sc_t = 0.0
		if _stau_n == 9:
			for r in [0.6, 1.2, 2.0, 3.0, 4.5]:
				for k in 12:
					var q: Vector3 = position + Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0)) * r
					if _frei(q): position = q; _stau_p = q; return
		elif _stau_n >= 2 and state == "wander": goal = position; state = "idle"; t_state = randf_range(1.0, 3.0); speed = 0.0; _stau_n = 0
	_stau_p = position

var perch := -1e9   # Mauerschütze: steht fest auf dem Wehrgang (Höhe), läuft nicht
var aim_t := 0.0    # Mauerschütze zielt (Bogen gespannt), von realm gesetzt
func _move(dt: float) -> void:
	if perch > -1e8:
		position.y = perch; rotation.y = yaw
		if state in ["dead", "carcass"]: position.y = perch   # bleibt oben liegen
		if atk_t < 0.0 and state != "dead": _play("aim" if aim_t > 0.0 else "idle", 0.25)
		aim_t = maxf(0.0, aim_t - dt)
		return
	if state in ["attack", "dead", "carcass"] or atk_t >= 0.0: speed = 0.0
	var v := Vector3(sin(yaw), 0, cos(yaw)) * speed
	if raid and speed > 0.0 and world.angriff and world.angriff.moat_at(position): v *= 0.45   # im Graben: mühsam
	var np := position + v * dt
	# Hier ohne Hangprüfung: die macht die Steuerung auf 0,8 m und 1,6 m. Auf der Schrittlänge eines Bildes hing sie an der Bildrate,
	# und wer vor einer Bodenstufe stand, kam nie mehr weg.
	if speed > 0.0 and not _frei(np):
		var nx := Vector3(np.x, 0, position.z); var nz := Vector3(position.x, 0, np.z)   # an der Kante entlanggleiten
		np = nx if _frei(nx) else (nz if _frei(nz) else position)
	_stau_pruefen(dt)
	np = mgr.separate(self, np)
	np.y = world.caves.floor_y(cave) if cave >= 0 else world.h(np.x, np.z)
	position = np
	rotation.y = yaw
	if horse_ap:
		var ha := "Idle" if speed < 0.3 else ("Walk" if speed < 4.0 else "Run")
		if state in ["dead", "carcass"]: ha = "Idle"
		if horse_ap.current_animation != ha: horse_ap.play(ha, 0.25)
	# Animation
	if atk_t >= 0.0: pass
	elif has_meta("rast") and human and speed < 0.1: human.play("Sitting_Idle", 0.3); model.position.y = -0.42   # Rast beim Marsch (versorgung.gd)
	elif speed < 0.1: _play("idle", 0.25)
	elif human and not spec.get("horse", false):
		# Menschen/Skelette: Schrittlänge der Animation passt zum Tempo (Gehen ≈1,35 m/s, Joggen ≈3,5 m/s),
		# sonst rennen die Beine, während die Figur langsam vorankommt
		if speed < 2.6: _play("walk", 0.2, clampf(speed / 1.35, 0.6, 1.7))
		else: _play("run", 0.2, clampf(speed / 3.5, 0.7, 1.6))
	elif speed < float(spec.get("walk", 1.5)) + 0.6: _play("walk", 0.2, speed / maxf(float(spec.get("walk", 1.5)), 0.1) * float(spec.get("walk_anim", 1.0)))
	else: _play("run", 0.2, speed / maxf(float(spec.get("run", 5.0)), 0.1) * float(spec.get("run_anim", 1.0)))

# ---------------- Schaden ----------------
func take_damage(dmg: float, from) -> void:
	if state in ["dead", "carcass"]: return
	if has_meta("army") and world.realm and world.realm.turtle(self): dmg *= 0.4   # Schildkröte
	if has_meta("fz") and world.laufbahn.feldzug.dicht(): dmg *= 0.4
	if world.realm and world.realm.is_mine(self): dmg /= world.realm.tr_h()   # Truppenausbildung Leben
	if has_meta("ziel"):   # Turnier-Zielscheibe: zählt nur Treffer
		world.events.target_hit(self); return
	if has_meta("puppe"):   # Strohpuppe am Übungsplatz
		if from == world.player: world.dmg_number(global_position + Vector3(0, 1.9, 0), dmg); world.ui.hitmark(false); world.laufbahn.weg.getroffen(self)
		return
	if from == world.player and dmg < 900.0 and world.skills: dmg *= world.skills.dmg_mul()
	if from == world.player and world.stealth and world.stealth.humanoid(self) and not alert and dmg < 900.0:   # Angriff aus dem Hinterhalt: doppelt
		dmg *= 2.0
		if world.stealth.sneak: world.toast("🗡 Hinterhalt – doppelter Schaden!")
	if from == world.player: aware = 1.2; alert = true; last_seen = world.player.global_position
	if world.stealth: world.stealth.make_noise(12.0)
	if has_meta("duel") and hp - dmg <= 0.0:   # Turnier: der Ritter gibt auf statt zu sterben
		hp = 1.0; world.events.duel_end(true); return
	if has_meta("uebung") and hp - dmg <= 0.0: hp = 1.0; world.laufbahn.weg.duell_ende(true); return
	hp -= dmg
	hit_t = 0.25
	world.sound.play("hit", global_position + Vector3(0, 1, 0), -3.0)
	world.fx_hit(global_position + Vector3(0, float(spec.get("height", 1.0)) * 0.6, 0), spec.get("blood", Color(0.55, 0.05, 0.05)))
	if from == world.player:
		if spec.get("ai", "") in ["hostile", "duel", "defensive"]: world.combat_t = 5.0
		if dmg < 900.0:
			world.dmg_number(global_position + Vector3(0, float(spec.get("height", 1.0)) + 0.3, 0), dmg)
			world.ui.hitmark(hp <= 0.0)
			world.hitstop(0.11 if world.player.krit else 0.08 if hp <= 0.0 else 0.05)
			world.sound.play("treffer", global_position + Vector3(0, 1, 0), 0.0, 0.85 if world.player.krit else 1.0)
			if String(spec.get("role", "")) in ["wache", "ritter"]: world._chips(global_position + Vector3(0, float(spec.get("height", 1.7)) * 0.65, 0), from.global_position, 7, Color(1.0, 0.86, 0.45))
		aggro = true
		if fortress >= 0 and world.diplomacy: world.diplomacy.on_attack_fortress(fortress)
		if spec.get("ai", "") == "passive": state = "flee"; t_state = 8.0
		mgr.alarm(self)
	# kurzer Rückstoß
	var selbst: bool = from == world.player and dmg < 900.0
	if selbst and not has_meta("ziel"):
		if not _gross():
			taumel = 0.6 if world.player.krit else 0.3
			if world.player.krit: atk_t = -1.0; atk_cd = maxf(atk_cd, 0.8)   # Volltreffer bricht den Angriff ab
			stoss = Vector3(position.x - from.global_position.x, 0, position.z - from.global_position.z).normalized() * (4.6 if world.player.krit else 1.8)
	elif from and is_instance_valid(from):
		var away := Vector3(position.x - from.global_position.x, 0, position.z - from.global_position.z).normalized()
		var np := position + away * 0.35
		if _walk_ok(np): position = np
	if hp <= 0.0: die(from)
	elif atk_t < 0.0 and (selbst or randf() < 0.5): _play("hit", 0.05, 1.3, true)

## Strohscheibe mit Ringen auf zwei Pfosten
func _target_model() -> Node3D:
	var n := Node3D.new()
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color(0.45, 0.3, 0.18)
	for x in [-0.45, 0.45]:
		var leg := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.1, 1.6, 0.1); leg.mesh = b; leg.material_override = wood
		leg.position = Vector3(x, 0.8, 0.1); leg.rotation.x = -0.15; n.add_child(leg)
	var cols := [Color(0.85, 0.75, 0.5), Color(0.9, 0.9, 0.85), Color(0.2, 0.3, 0.7), Color(0.8, 0.15, 0.1), Color(0.95, 0.8, 0.2)]
	for i in 5:
		var d := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.6 - i * 0.12; c.bottom_radius = c.top_radius; c.height = 0.14 + i * 0.012
		d.mesh = c; var m := StandardMaterial3D.new(); m.albedo_color = cols[i]; m.roughness = 1.0; d.material_override = m
		d.position = Vector3(0, 1.15, 0); d.rotation.x = PI / 2 - 0.15; n.add_child(d)
	return n

func die(by) -> void:
	state = "dead"; dead_t = 0.0; speed = 0.0; atk_t = -1.0
	if not quiet_death: _play("die", 0.1, 1.0, true)   # leise ausgeschaltet: stealth.gd lässt ihn zusammensacken
	if has_meta("st_icon"): (get_meta("st_icon") as Node).queue_free(); remove_meta("st_icon")
	if not spec.get("carcass", false): _drop_loot(by == world.player)
	mgr.died(self, by)

## Beute: Tiere ausnehmen (Kadaver), Menschen/Untote lassen Beute fallen
func _drop_loot(to_player: bool) -> void:
	if looted: return
	looted = true
	if not to_player: return
	var loot: Dictionary = spec.get("loot", {})
	for k in loot:
		var v = loot[k]
		var n: int = randi_range(int(v[0]), int(v[1])) if v is Array else int(v)
		if n > 0: world.surv.add(String(k), n)

func gut(with_knife: bool) -> void:
	if looted: return
	looted = true
	var loot: Dictionary = spec.get("loot", {})
	for k in loot:
		var v = loot[k]
		var n: int = randi_range(int(v[0]), int(v[1])) if v is Array else int(v)
		if not with_knife: n = maxi(1, n / 2) if n > 0 else 0
		if k == "meat" and world.research.has("hunt"): n = int(ceil(n * 1.5))
		if k == "hide" and world.research.has("vet"): n *= 2
		if n > 0: world.surv.add(String(k), n)
	mgr.remove(self)

func alive() -> bool: return state != "dead" and state != "carcass"
