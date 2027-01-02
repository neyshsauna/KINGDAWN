extends Node3D
const House := preload("res://scripts/house.gd")
## Kingdawn 2.0 – Welt-Prototyp: Gelände, Gras, Bäume, Steine, See, Himmel, Tag/Nacht, Spieler

var SIZE := 320.0           # Weltbreite in m: feste Welt/alte Stände 320, neue Zufallswelten 512 (wie die große Web-Welt)
const RES := 1.0            # Gitterabstand in m
const WATER_H := -1.2
const LAKE := Vector2(48, 36)          # alter kleiner See (nur für Spielstände mit Bauten im neuen Seegebiet)
var LAKE2 := Vector2(74, 58)           # großer See ab 2.7 (bei Zufallswelten um den Ursprung gedreht)
var ISLE := Vector2(80, 64)            # Nordmänner-Insel
var ISLE_V := Vector2(75.5, 59.5)      # flaches Dorfplateau auf der Insel (zur Landestelle hin)
## Welt-Saatwert: 0 = feste Welt (alte Spielstände, Tests, Titelbild), sonst Zufallswelt aus „Neues Spiel“
var world_seed := 0
var _save_cache = null
func _save_dict():
	if Engine.has_meta("testwelt"): return null
	if _save_cache == null: _save_cache = load("res://scripts/survival.gd").read_save()
	return _save_cache if typeof(_save_cache) == TYPE_DICTIONARY else null
func _pick_world() -> void:
	var sv = _save_dict()
	if sv != null: world_seed = int(sv.get("world", {}).get("seed", 0))
	elif Engine.has_meta("new_seed"): world_seed = int(Engine.get_meta("new_seed"))
	if Engine.has_meta("new_seed"): Engine.remove_meta("new_seed")
	for a0 in OS.get_cmdline_user_args():
		if a0.begins_with("--seed="): world_seed = int(a0.substr(7)); sv = null   # Test: neue Zufallswelt erzwingen
	if sv != null:
		SIZE = float(sv.get("world", {}).get("size", 320.0))   # alte Stände behalten ihre Größe
		gob_pos = sv.get("world", {}).get("gob", {}).get("pos", [])
		terr = int(sv.get("world", {}).get("terr", 1))   # … und ihr Gelände
		late_pads = sv.get("world", {}).get("tp", []).map(func(p): return p.map(func(x): return float(x)))   # erst nach dem Weltaufbau (_apply_late_pads)
	elif world_seed != 0:
		terr = 6   # 6 = weniger Orte, viel Abstand, Häuser an Wegen (ortsplan.gd), 5 = dazu Osmanen, 4 = Römer (ab 3.87), 3 = Ebenen + Biome + mehr Orte (ab 3.85), 2 = Ebenen (3.83/3.84), 1 = hügelig
		for a2 in OS.get_cmdline_user_args():
			if a2.begins_with("--gelaende="): terr = int(a2.substr(11))   # Schalter nur zum Vergleichen
		SIZE = float(Engine.get_meta("new_size", 512.0))   # Charakter-Erstellung: Normal 512 m / Riesig 768 m
		for a1 in OS.get_cmdline_user_args():
			if a1.begins_with("--size="): SIZE = float(a1.substr(7))
	if Engine.has_meta("new_size"): Engine.remove_meta("new_size")
	if world_seed != 0:
		var a := float(world_seed % 3600) / 3600.0 * TAU
		LAKE2 = LAKE2.rotated(a); ISLE = ISLE.rotated(a); ISLE_V = ISLE_V.rotated(a)
	Biome.setup(world_seed, SIZE, terr >= 3 and world_seed != 0)
## Zufallswelt: Startplatz irgendwo im Tal (trocken, flach, nicht am See, nicht am Rand)
func _pick_start() -> void:
	if world_seed == 0: return
	var rng := RandomNumberGenerator.new(); rng.seed = world_seed * 7 + 1
	for k in 3000:
		var p := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * SIZE * 0.36
		var y := h(p.x, p.z)
		if y < WATER_H + 1.2 or y > 9.0 or in_lake(p, 18.0) or Biome.bei(p) != Biome.GRAS: continue
		var g := Vector2(h(p.x + 2, p.z) - h(p.x - 2, p.z), h(p.x, p.z + 2) - h(p.x, p.z - 2)).length() * 0.25
		if g > 0.12: continue
		HUT_POS = Vector3(p.x, 0, p.z); return
var lake2 := true
func area_f() -> float: return (SIZE / 320.0) * (SIZE / 320.0)   # Mengen wachsen mit der Weltfläche
func lake_c() -> Vector2: return LAKE2 if lake2 else LAKE
func in_lake(p: Vector3, margin := 0.0) -> bool: return Vector2(p.x, p.z).distance_to(lake_c()) < (64.0 if lake2 else 40.0) + margin
## Großer See nur, wenn im neuen Seegebiet nichts vom Spieler steht (sonst stünde es unter Wasser)
func _pick_lake() -> void:
	if not FileAccess.file_exists(load("res://scripts/survival.gd").path()): return
	var sv = _save_dict()
	if sv == null: return
	var wd: Dictionary = sv.get("world", {})
	if wd.has("lake2"): lake2 = bool(wd["lake2"]); return
	for pc in wd.get("build", []):
		if Vector2(float(pc[1]), float(pc[3])).distance_to(LAKE2) < 72.0: lake2 = false; return

var noise := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var flat_mask := FastNoiseLite.new()   # wo Ebenen liegen (Geländeversion 2)
var terr := 1   # Geländeversion: 1 = hügelig (feste Welt, Spielstände bis 3.82), 2 = breite Ebenen zwischen Hügeln (neue Welten ab 3.83)
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var water_mat: ShaderMaterial
var env: Environment
var fog_end_base := 320.0
var weather
var laufbahn   # laufbahn.gd (Volk-Modus: Rang und Verdienst)
var aufstand   # aufstand.gd (Treue eroberter Burgen, Rebellen)
var player   # CharacterBody3D mit player.gd
var cam: Camera3D
var tod := 0.31            # Tageszeit 0..1 (0.25 = Sonnenaufgang)
var tod_speed := 1.0 / 1200.0  # ein Tag = 20 min
var hud: Label
var foto_t := 0.0
var hud_chip := {}
var perf_on := false
var perf_lbl: Label
var shot_views := []
var patch_tex: NoiseTexture2D
var patch_img: Image

## Beim Beenden eigene Übersetzungen abmelden (sonst stürzt Godot beim Aufräumen ab)
func _exit_tree() -> void:
	for e in _tauf: WorkerThreadPool.wait_for_task_completion(_tauf[e]["task"])   # Bodenkacheln im Hintergrund erst fertig werden lassen (sonst Absturz)
	_tauf.clear()
	for t in terrain_tiles: if is_instance_valid(t[0]): _tloesen(t[0])
	for loc in ["en", "tr"]:
		var t := TranslationServer.get_translation_object(loc)
		if t and t.get_script() != null: TranslationServer.remove_translation(t)

const VoxMesh := preload("res://scripts/vox_mesh.gd")
func _on_node_added(n: Node) -> void:   # Würfelstil: jedes eingefügte Datei-Modell (Requisiten, Möbel, Zäune …) wird zu Würfeln
	if n is MeshInstance3D: VoxMesh.vox_one(n as MeshInstance3D)

func _ready() -> void:
	Nah.aktiv = true
	if FileAccess.file_exists("user://update/start.lock"):   # boot.gd: Start mit Update hat geklappt, sobald das Spiel 20 s läuft
		get_tree().create_timer(20.0).timeout.connect(func(): DirAccess.remove_absolute("user://update/start.lock"))
	if vox and not OS.has_environment("KD_NOVOXMESH"): get_tree().node_added.connect(_on_node_added)
	get_tree().node_added.connect(_pfx_add)
	var I18n = load("res://scripts/i18n.gd")
	var lg: String = I18n.lang_saved()
	for a0 in OS.get_cmdline_user_args():
		if a0.begins_with("--lang="): lg = a0.substr(7)
		if a0.begins_with("--testwelt="): Engine.set_meta("testwelt", a0.substr(11)); Engine.set_meta("new_seed", 7)   # Test ohne Menü
	I18n.apply(lg)
	get_tree().root.theme = load("res://scripts/ui_theme.gd").build()
	var ld = load("res://scripts/loading.gd").new(); add_child(ld); ld.setup(Engine.has_meta("new_seed"))
	set_process(false)   # _process braucht Sonne/Umgebung – erst nach _build_env
	await get_tree().process_frame; await get_tree().process_frame   # erst zeichnen, dann die Welt bauen
	_pick_world()
	noise.seed = 7 if world_seed == 0 else world_seed; noise.frequency = 0.008; noise.fractal_octaves = 4
	detail.seed = 3 if world_seed == 0 else world_seed * 31 + 3; detail.frequency = 0.05
	flat_mask.seed = world_seed + 5; flat_mask.frequency = 0.006; flat_mask.fractal_octaves = 1
	patch_tex = _noise_tex(0.004, 5, false)
	# Wolkenschatten, die über das Tal ziehen (Gelände, Gras, Bäume, Holz/Fels)
	var ct := _noise_tex(0.006, 4, false); ct.width = 256; ct.height = 256
	RenderingServer.global_shader_parameter_set("cloud_tex", ct)
	RenderingServer.global_shader_parameter_set("cloud_amt", 0.3)
	_build_env()
	set_process(true)
	await ld.step(0.08)
	_pick_lake()
	_pick_start()
	await ld.step(0.15)
	_build_terrain()
	_build_horizon()
	await ld.step(0.42)
	_build_water()
	patch_img = patch_tex.get_image()
	while patch_img == null:   # Rauschbild entsteht im Hintergrund; durch die Ladeschritte kann es schon fertig sein
		await patch_tex.changed; patch_img = patch_tex.get_image()
	await ld.step(0.5)
	_scatter()
	await ld.step(0.72)
	if world_seed == 0: _build_hut()   # Zufallswelt: kein Lager – der Spieler wählt sein Startgebiet (startwahl.gd)
	_build_player()
	_build_hud()
	surv = load("res://scripts/survival.gd").new(); surv.name = "Surv"; surv.world = self; add_child(surv)
	build = load("res://scripts/build.gd").new(); build.name = "Build"; build.world = self; add_child(build)
	ui = load("res://scripts/ui.gd").new(); add_child(ui); ui.setup(surv)
	touch = load("res://scripts/touch.gd").new(); add_child(touch); touch.setup(self)
	pad = load("res://scripts/pad.gd").new(); add_child(pad); pad.setup(self)
	animlod = load("res://scripts/animlod.gd").new(); animlod.name = "AnimLOD"; animlod.world = self; add_child(animlod)
	creatures = load("res://scripts/creatures.gd").new(); creatures.name = "Creatures"; add_child(creatures); creatures.setup(self)
	settlers = load("res://scripts/settlers.gd").new(); settlers.name = "Settlers"; add_child(settlers); settlers.setup(self)
	farm = load("res://scripts/farm.gd").new(); farm.name = "Farm"; add_child(farm); farm.setup(self)
	orchard = load("res://scripts/orchard.gd").new(); orchard.name = "Obst"; add_child(orchard); orchard.setup(self)
	stealth = load("res://scripts/stealth.gd").new(); stealth.name = "Schleichen"; add_child(stealth); stealth.setup(self)
	fishing = load("res://scripts/fishing.gd").new(); fishing.name = "Fishing"; add_child(fishing); fishing.setup(self)
	boat = load("res://scripts/boat.gd").new(); boat.name = "Boat"; add_child(boat); boat.setup(self)
	harbor = load("res://scripts/harbor.gd").new(); harbor.name = "Harbor"; add_child(harbor); harbor.setup(self)
	wege = load("res://scripts/wege.gd").new(); wege.name = "Wege"; add_child(wege); wege.setup(self)
	ride = load("res://scripts/ride.gd").new(); ride.name = "Ride"; add_child(ride); ride.setup(self)
	seasons = load("res://scripts/seasons.gd").new(); seasons.name = "Seasons"; add_child(seasons); seasons.setup(self)
	rewards = load("res://scripts/rewards.gd").new(); rewards.name = "Rewards"; add_child(rewards); rewards.setup(self)
	defense = load("res://scripts/defense.gd").new(); defense.name = "Defense"; add_child(defense); defense.setup(self)
	research = load("res://scripts/research.gd").new(); research.name = "Research"; add_child(research); research.setup(self)
	admin = load("res://scripts/admin.gd").new(); admin.name = "Admin"; add_child(admin); admin.world = self
	var wfx = load("res://scripts/winterfx.gd").new(); wfx.name = "WinterFX"; add_child(wfx); wfx.setup(self)
	skills = load("res://scripts/skills.gd").new(); skills.name = "Skills"; add_child(skills); skills.setup(self)
	realm = load("res://scripts/realm.gd").new(); realm.name = "Realm"; add_child(realm); realm.setup(self)
	laufbahn = load("res://scripts/laufbahn.gd").new(); laufbahn.name = "Laufbahn"; add_child(laufbahn); laufbahn.setup(self)
	aufstand = load("res://scripts/aufstand.gd").new(); aufstand.name = "Aufstand"; add_child(aufstand); aufstand.setup(self)
	diplomacy = load("res://scripts/diplomacy.gd").new(); diplomacy.name = "Diplomacy"; add_child(diplomacy); diplomacy.setup(self)
	caves = load("res://scripts/caves.gd").new(); caves.name = "Caves"; add_child(caves); caves.setup(self)
	story = load("res://scripts/story.gd").new(); story.name = "Story"; add_child(story); story.setup(self)
	events = load("res://scripts/events.gd").new(); events.name = "Events"; add_child(events); events.setup(self)
	goblins = load("res://scripts/goblins.gd").new(); goblins.name = "Goblins"; add_child(goblins); goblins.setup(self)
	boden = load("res://scripts/boden.gd").new(); boden.name = "Boden"; add_child(boden); boden.setup(self)
	beute = load("res://scripts/lagerbeute.gd").new(); beute.name = "Lagerbeute"; add_child(beute); beute.setup(self)
	haus = load("res://scripts/haus.gd").new(); haus.name = "Haus"; add_child(haus); haus.setup(self)
	fahrt = load("res://scripts/fahrt.gd").new(); fahrt.name = "Fahrt"; add_child(fahrt); fahrt.setup(self)
	for pl in realm.places: haus.wirt(pl)
	arbeit = load("res://scripts/arbeit.gd").new(); arbeit.name = "Arbeit"; add_child(arbeit); arbeit.setup(self)
	quests = load("res://scripts/quests.gd").new(); quests.name = "Quests"; add_child(quests); quests.setup(self)
	begegnung = load("res://scripts/begegnung.gd").new(); begegnung.name = "Begegnung"; add_child(begegnung); begegnung.setup(self)
	_ld_finish(ld)
	siege = load("res://scripts/siege.gd").new(); siege.name = "Siege"; add_child(siege); siege.setup(self)
	siegeworks = load("res://scripts/siegeworks.gd").new(); siegeworks.name = "Siegeworks"; add_child(siegeworks); siegeworks.setup(self)
	roads = load("res://scripts/roads.gd").new(); roads.name = "Roads"; add_child(roads); roads.setup(self); grass_commit()
	_aeste(); clear_by_mask(roads.mask, 0.35, 1.0)   # noch einmal: Äste und alles, was seitlich in den Weg ragt
	settle_world()   # Würfelstil: nichts schwebt über einer tieferen Stufe
	sound = load("res://scripts/sound.gd").new(); sound.name = "Sound"; add_child(sound); sound.setup(self)
	weather = load("res://scripts/weather.gd").new(); weather.name = "Wetter"; add_child(weather); weather.setup(self)
	title = load("res://scripts/title.gd").new(); add_child(title); title.setup(self)
	startwahl = load("res://scripts/startwahl.gd").new(); add_child(startwahl); startwahl.setup(self)
	befehle = load("res://scripts/befehle.gd").new(); add_child(befehle); befehle.setup(self)
	angriff = load("res://scripts/angriff.gd").new(); add_child(angriff); angriff.setup(self)
	goals = load("res://scripts/goals.gd").new(); goals.name = "Goals"; add_child(goals); goals.setup(self)
	load_opts()
	sound.process_mode = Node.PROCESS_MODE_ALWAYS
	map = load("res://scripts/map.gd").new(); ui.add_child(map); map.set_anchors_preset(Control.PRESET_FULL_RECT); map.setup(self)
	var hw = load("res://scripts/hud_web.gd").new(); ui.add_child(hw); ui.move_child(hw, 1); hw.setup(self)   # Web-HUD (Herzen, Minikarte, Kompass)
	var fresh: bool = not surv.load_game()
	if fresh:
		# Neues Spiel: zwei Truhen in der Starthütte (feste Welt); Zufallswelt startet mit nichts
		var ht: Transform3D = start_xf()
		for k in (2 if hut else 0):
			var lp := Vector3(1.15 if k == 0 else -1.15, 0.0, -1.2)
			var p: Dictionary = build.add(14, ht * lp, ht.basis.get_euler().y, {}, 1)
			p["tag"] = k
		if Engine.get_meta("war_new", false):
			Engine.set_meta("war_new", false)
			diplomacy.start_war()
		if String(Engine.get_meta("volk_new", "")) != "" and world_seed != 0:   # als Teil eines Volks starten
			laufbahn.start(String(Engine.get_meta("volk_new")))
		Engine.set_meta("volk_new", "")
	player.vorwaermen(surv.tools.keys()); on_equip(surv.equipped())
	story.start()
	if Engine.has_meta("testwelt"): testwelt = load("res://scripts/testwelt.gd").new(); testwelt.name = "Testwelt"; add_child(testwelt); testwelt.setup(self)
	_load_quality(); set_quality(quality)
	VoxMesh.aufraeumen()
	var nah := Nah.new(); nah.name = "Nah"; add_child(nah)
	# Handy/Tablet: feste 30 Bilder/s (gleichmäßig, weniger Hitze/Akku) – wie viele Konsolen-/Handyspiele
	if OS.has_feature("mobile") or OS.has_feature("web_ios") or OS.has_feature("web_android"): Engine.max_fps = 60   # Wunsch des Besitzers: 60 Bilder/s (120-Hz-Display sonst ungleichmäßig)
	perf_on = bool(opt("perf"))
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var a := OS.get_cmdline_user_args()
	for s in a:
		if s.begins_with("--env="):   # Test: --env=fog_enabled:false,glow_enabled:false
			for kv in s.substr(6).split(","):
				var k := kv.split(":"); env.set(k[0], str_to_var(k[1]))
	for s in a:
		if s.begins_with("--views="): shot_views = Array(s.substr(8).split(",")).map(func(x): return int(x))
	for s in a:
		if s.begins_with("--chopshots="): _chopshots(s.substr(12)); return
	for s in a:
		if s.begins_with("--dorfshots="): _dorfshots(s.substr(12)); return
	for s in a:
		if s.begins_with("--e1test="): _e1test(s.substr(9)); return
	for s in a:
		if s.begins_with("--e1btest="): _e1btest(s.substr(10)); return
	for s in a:
		if s.begins_with("--touchtest="): _touchtest(s.substr(12)); return
	for s in a:
		if s.begins_with("--crtest="): _crtest(s.substr(9)); return
	for s in a:
		if s.begins_with("--farmtest="): _farmtest(s.substr(11)); return
		if s.begins_with("--erstellbild="): _erstellbild(s.substr(14)); return
		if s.begins_with("--speerbild="): _speerbild(s.substr(12)); return
		if s.begins_with("--bauhang="): _bauhang(s.substr(10)); return
		if s == "--steigtest": _steigtest(); return
	for s in a:
		if s.begins_with("--deftest="): _deftest(s.substr(10)); return
	for s in a:
		if s.begins_with("--ridetest="): _ridetest(s.substr(11)); return
	for s in a:
		if s.begins_with("--cavetest="): _cavetest(s.substr(11)); return
	for s in a:
		if s.begins_with("--boattest="): _boattest(s.substr(11)); return
	for s in a:
		if s.begins_with("--hafentest="): _hafentest(s.substr(12)); return
	for s in a:
		if s.begins_with("--wartest="): _wartest(s.substr(10)); return
	for s in a:
		if s.begins_with("--uitest="): _uitest(s.substr(9)); return
	for s in a:
		if s.begins_with("--wpntest="): _wpntest(s.substr(10)); return
	for s in a:
		if s.begins_with("--bautest="): _bautest(s.substr(10)); return
	for s in a:
		if s.begins_with("--sttest="): _sttest(s.substr(9)); return
	for s in a:
		if s.begins_with("--realmtest="): _realmtest(s.substr(12)); return
	for s in a:
		if s.begins_with("--tourtest="): _tourtest(s.substr(11)); return
	for s in a:
		if s.begins_with("--perftest="): _perftest(s.substr(11)); return
	for s in a:
		if s.begins_with("--padtest="): _padtest(s.substr(10)); return
	for s in a:
		if s.begins_with("--walltest="): _walltest(s.substr(11)); return
	for s in a:
		if s.begins_with("--ringtest="): _ringtest(s.substr(11)); return
	for s in a:
		if s.begins_with("--housetest="): _housetest(s.substr(12)); return
		if s.begins_with("--tooltest="): _tooltest(s.substr(11)); return
		if s.begins_with("--waffenbild="): _waffenbild(s.substr(13)); return
		if s.begins_with("--camptest="): _camptest(s.substr(11)); return
		if s.begins_with("--lagerbild="): _lagerbild(s.substr(12)); return
		if s.begins_with("--ortbild="): _ortbild(s.substr(10)); return
		if s.begins_with("--biomtest"): _biomtest(s.substr(11)); return
		if s.begins_with("--volkbild="): _volkbild(s.substr(11)); return
		if s.begins_with("--volktest"): _volktest(s.substr(11)); return
		if s == "--dorftest": _dorftest(); return
		if s.begins_with("--nutztest"): _nutztest(s.trim_prefix("--nutztest").trim_prefix("=")); return
		if s == "--hammertest": _hammertest(); return
		if s.begins_with("--fahrttest"): _fahrttest(s.trim_prefix("--fahrttest").trim_prefix("=")); return
		if s.begins_with("--alltagtest"): _alltagtest(s.trim_prefix("--alltagtest").trim_prefix("=")); return
		if s.begins_with("--wegbild="): _wegbild(s.get_slice("=", 1)); return
		if s.begins_with("--marschtest"): _marschtest(s.trim_prefix("--marschtest").trim_prefix("=")); return
		if s.begins_with("--ortetest"): _ortetest(s.trim_prefix("--ortetest").trim_prefix("=")); return
		if s.begins_with("--wegtest"): _wegtest(s.trim_prefix("--wegtest").trim_prefix("=")); return
		if s.begins_with("--aufstandtest"): _aufstandtest(s.substr(15)); return
		if s.begins_with("--kameltest"): _kameltest(s.substr(12)); return
		if s.begins_with("--dorfbild="): _dorfbild(s.substr(11)); return
		if s.begins_with("--hausschau="): _hausschau(s.substr(12)); return
		if s == "--kramtest": _kramtest(); return
		if s.begins_with("--volkfeldtest"): _volkfeldtest(s.substr(15)); return
		if s.begins_with("--thronetest="): _thronetest(s.substr(13)); return
		if s.begins_with("--shoptest="): _shoptest(s.substr(11)); return
		if s.begins_with("--siegetest="): _siegetest(s.substr(12)); return
		if s.begins_with("--armytest="): _armytest(s.substr(11)); return
		if s.begins_with("--trupptest="): _trupptest(s.substr(12)); return
		if s.begins_with("--belagertest="): _belagertest(s.substr(14)); return
		if s.begins_with("--geraetetest="): _geraetetest(s.substr(14)); return
		if s.begins_with("--wellentest="): _wellentest(s.substr(13)); return
		if s.begins_with("--abwehrtest="): _abwehrtest(s.substr(13)); return
		if s.begins_with("--kriegsbilder="): _kriegsbilder(s.substr(15)); return
		if s.begins_with("--pakettest="): _pakettest(s.substr(12)); return
		if s.begins_with("--gebaeudebilder="): _gebaeudebilder(s.substr(17)); return
		if s.begins_with("--spielstart="): _spielstart(s.substr(13)); return
		if s.begins_with("--lookbild="): _lookbild(s.substr(11)); return
		if s.begins_with("--zauntest="): _zauntest(s.substr(11)); return
		if s.begins_with("--lauftest="): _lauftest(s.substr(11)); return
		if s.begins_with("--testlichtung="): _testlichtung(s.substr(15)); return
		if s.begins_with("--admintest="): _admintest(s.substr(12)); return
		if s.begins_with("--jahreszeitenbild="): _jahreszeitenbild(s.substr(19)); return
		if s.begins_with("--startwahlbild="): _startwahlbild(s.substr(16)); return
		if s.begins_with("--haustest="): _haustest(s.substr(11)); return
		if s.begins_with("--eigentest="): _eigentest(s.substr(12)); return
		if s.begins_with("--falterbild="): _falterbild(s.substr(13)); return
		if s.begins_with("--obsttest="): _obsttest(s.substr(11)); return
		if s.begins_with("--kronetest="): _kronetest(s.substr(12)); return
		if s.begins_with("--mauertest"): _mauertest(); return
		if s.begins_with("--eisbruch"): _eisbruch(); return
		if s.begins_with("--gehegetest"): _gehegetest(); return
		if s.begins_with("--wachentest"): _wachentest(); return
		if s.begins_with("--bewohnertest"): _bewohnertest(); return
		if s.begins_with("--soldtest"): _soldtest(); return
		if s.begins_with("--stimmigtest"): _stimmigtest(); return
		if s.begins_with("--bodenbild="): _bodenbild(s.substr(12)); return
		if s.begins_with("--gelaendebild="): _gelaendebild(s.substr(15)); return
		if s.begins_with("--auftragtest"): _auftragtest(s.get_slice("=", 1) if "=" in s else ""); return
		if s.begins_with("--restetest"): _restetest(); return
		if s.begins_with("--schleichtest"): _schleichtest(); return
		if s.begins_with("--drehbild="): _drehbild(s.substr(11)); return
		if s.begins_with("--pruefetest"): _pruefetest(); return
		if s.begins_with("--arbeitstest="): _arbeitstest(s.substr(14)); return
		if s.begins_with("--schleichbild="): _schleichbild(s.substr(15)); return
		if s.begins_with("--besatzungtest="): _besatzungtest(s.substr(16)); return
		if s.begins_with("--spurentest="): _spurentest(s.substr(13)); return
		if s.begins_with("--variantentest="): _variantentest(s.substr(16)); return
		if s.begins_with("--gebaeudeinventar="): _gebaeudeinventar(s.substr(19)); return
		if s.begins_with("--figurbild="): _figurbild(s.substr(12)); return
		if s.begins_with("--feldzugtest="): _feldzugtest(s.substr(14)); return
		if s.begins_with("--modtest="): _modtest(s.substr(10)); return
		if s.begins_with("--pentest="): _pentest(s.substr(10)); return
		if s.begins_with("--cattest="): _cattest(s.substr(10)); return
		if s == "--memtest": _memtest(); return
		if s.begins_with("--tour="): _tour(s.substr(7)); return
		if s.begins_with("--audit="): _audit(s.substr(8)); return
		if s.begins_with("--weathertest="): _weathertest(s.substr(14)); return
		if s.begins_with("--eventtest="): _eventtest(s.substr(12)); return
		if s == "--dumpchar": _dumpchar(); return
		if s.begins_with("--npcshot="): _npcshot(s.substr(10)); return
		if s.begins_with("--camtest="): _camtest(s.substr(10)); return
		if s.begins_with("--keyart="): _keyart(s.substr(9)); return
		if s.begins_with("--portraits="): _portraits(s.substr(12)); return
		if s.begins_with("--gamepadtest="): _gamepadtest(s.substr(14)); return
		if s.begins_with("--loadtest="): _loadtest(s.substr(11)); return
		if s == "--coasttest": _coasttest(); return
		if s.begins_with("--mapshot="): _mapshot(s.substr(10)); return
		if s == "--flytest": _flytest(); return
		if s.begins_with("--pickertest="): _pickertest(s.substr(13)); return
		if s.begins_with("--pickshots="): _pickshots(s.substr(12)); return
		if s.begins_with("--holdtest="): _holdtest(s.substr(11)); return
		if s.begins_with("--settlertest="): _settlertest(s.substr(14)); return
		if s.begins_with("--spadetest="): _spadetest(s.substr(12)); return
		if s.begins_with("--ebenetest="): _ebenetest(s.substr(12)); return
		if s.begins_with("--bugtest="): _bugtest(s.substr(10)); return
	for s in a:
		if s.begins_with("--battletest="): _battletest(s.substr(13)); return
	for s in a:
		if s.begins_with("--isletest="): _isletest(s.substr(11)); return
	for s in a:
		if s.begins_with("--foetest="): _foetest(s.substr(10)); return
	for s in a:
		if s.begins_with("--shot="):
			_shots(s.substr(7))
	var testing := false
	for s in a:
		if s.contains("test") or s.begins_with("--shot") or s.begins_with("--chopshots"): testing = true
	if not testing and not Engine.get_meta("skip_title", false):
		title.show_title(); warmup()
		_cloud_title()
	elif not testing and FileAccess.file_exists(load("res://scripts/survival.gd").path()) == false: pass
	Engine.set_meta("skip_title", false)
	for s in a:
		if s.begins_with("--titleshot="): _titleshot(s.substr(12))
		if s.begins_with("--titlefilm="): _titlefilm(s.substr(12)); return
	if not testing and laufbahn.an() and fresh: surv.save_game()
	if not testing and world_seed != 0 and not start_set:   # neue Zufallswelt: Startgebiet wählen, dann erwachen
		startwahl.open("neu", func(p: Vector3): _set_start(p); surv.save_game())
	if not testing and testwelt == null and surv.inv.is_empty() and surv.tools.size() <= 1:
		var wt: String = "Willkommen, %s! Schau dich in der Hütte um – dort stehen zwei Truhen." if hut else "Willkommen, %s! Du hast nur deine Kleidung. Am Boden liegen Äste und Steine – daraus machst du eine Axt (Tab → Herstellen)."
		if hut: get_tree().create_timer(2.0).timeout.connect(func(): toast(wt % player_look.get("name", "")))
		else: _welcome_t = wt   # erscheint nach dem Erwachen

# ---------- Höhe ----------
## Breite, fast ebene Täler und Hochflächen zwischen den Hügeln (etwa ein Drittel des Landes), nie unter Wasser
func _plains(x: float, z: float, v: float) -> float:
	var m := smoothstep(-0.24, 0.16, flat_mask.get_noise_2d(x, z))
	if m <= 0.0: return v
	var b := noise.get_noise_2d(x * 0.3, z * 0.3) * 8.0 + smoothstep(60.0, 150.0, Vector2(x, z).length()) * 14.0 * (noise.get_noise_2d(x * 0.2 + 99.0, z * 0.2) * 0.35 + 0.6) - 0.3
	return lerpf(v, 0.3 + (b + sqrt(b * b + 4.0)) * 0.5 - 0.5 + detail.get_noise_2d(x, z) * 0.12, m)

# ---------- Würfelgelände (26.12., Entscheidung Würfelstil) ----------
## Das Land besteht aus 0,5-m-Blöcken. h() liefert die Blockhöhe, zwischen den Blockmitten weich verbunden:
## so stehen Häuser, Bäume und Figuren genau auf den Blöcken, und Laufen/Kollision bleiben ohne Treppensprünge.
const VX := 0.5
var vox := Models.vox
var _vq := {}             # 32-m-Kachel (Weltraster ab 0) → 64×64 gerasterte Blockhöhen
func _vq_tile(ti: int, tj: int) -> PackedFloat32Array:
	var k := Vector2i(ti, tj)
	if _vq.has(k): return _vq[k]
	var a := PackedFloat32Array(); a.resize(4096)
	for j in 64:
		for i in 64:
			a[j * 64 + i] = _vq_roh(ti * 64 + i, tj * 64 + j)
	_vq[k] = a
	return a
## Höhe der Blockoberkante in Zelle (ix, iz) = floor(x / VX)
func vq(ix: int, iz: int) -> float:
	var ti := floori(ix / 64.0); var tj := floori(iz / 64.0); var k := Vector2i(ti, tj)
	if not _vq.has(k):   # ganze Kachel erst rastern, wenn dort viel gefragt wird – ferne Gegenden kosten sonst Ladezeit für nichts
		var n: int = _vq_frage.get(k, 0); _vq_frage[k] = n + 1
		if n < 600: return _vq_roh(ix, iz)
	return _vq_tile(ti, tj)[(iz - tj * 64) * 64 + (ix - ti * 64)]
var _vq_frage := {}
func _vq_roh(ix: int, iz: int) -> float: return roundf(h_smooth((ix + 0.5) * VX, (iz + 0.5) * VX) / VX) * VX
func _vq_drop(x0: float, z0: float, x1: float, z1: float) -> void:   # nach Ebnen/Bauen: betroffene Kacheln neu rastern
	for tj in range(floori(z0 / 32.0) - 1, floori(z1 / 32.0) + 2):
		for ti in range(floori(x0 / 32.0) - 1, floori(x1 / 32.0) + 2): _vq.erase(Vector2i(ti, tj))

func h(x: float, z: float) -> float:
	if not vox: return h_smooth(x, z)
	var gx := x / VX - 0.5; var gz := z / VX - 0.5
	var i0 := floori(gx); var j0 := floori(gz); var fx := gx - i0; var fz := gz - j0
	return lerpf(lerpf(vq(i0, j0), vq(i0 + 1, j0), fx), lerpf(vq(i0, j0 + 1), vq(i0 + 1, j0 + 1), fx), fz)

func h_smooth(x: float, z: float) -> float:
	var v := noise.get_noise_2d(x, z) * 11.0 + detail.get_noise_2d(x, z) * 0.8
	v += smoothstep(60.0, 150.0, Vector2(x, z).length()) * 14.0 * (noise.get_noise_2d(x * 0.5 + 99.0, z * 0.5) * 0.5 + 0.7)
	if terr >= 2: v = _plains(x, z, v)
	if lake2:
		# großer See mit unregelmäßigem Ufer, tiefer zur Mitte
		var dv := Vector2(x, z) - LAKE2; var d := dv.length(); var a := atan2(dv.y, dv.x)
		var wob := 60.0 if world_seed == 0 else 160.0   # Zufallswelt: zerklüfteteres Ufer
		var rr := 50.0 + noise.get_noise_2d(cos(a) * wob + 300.0, sin(a) * wob + 300.0) * (14.0 if world_seed == 0 else 17.0)
		var deep := WATER_H - 2.2 - 2.6 * smoothstep(rr - 8.0, rr * 0.45, d)
		v = lerp(v, deep, smoothstep(rr + 8.0, rr - 9.0, d))
		# Insel: Strand zur Landestelle, Dorfplateau, felsiger Hügel auf der Rückseite
		var iv := Vector2(x, z) - ISLE; var di := iv.length(); var ai := atan2(iv.y, iv.x)
		var ir := 23.0 + noise.get_noise_2d(cos(ai) * 40.0 + 700.0, sin(ai) * 40.0 + 700.0) * 7.0
		var top := 2.0 + detail.get_noise_2d(x * 1.5, z * 1.5) * 0.5
		var hd := Vector2(x, z).distance_to(ISLE + Vector2(5, 4))
		top += smoothstep(15.0, 2.0, hd) * 3.5   # runde Kuppe statt Felsspitze (sah vom See aus wie ein Kegel aus)
		v = lerp(v, top, smoothstep(ir + 5.0, ir - 7.0, di))
		v = lerp(v, 2.3 + detail.get_noise_2d(x * 3.0, z * 3.0) * 0.08, smoothstep(13.5, 10.0, Vector2(x, z).distance_to(ISLE_V)))
	else:
		var ld := Vector2(x, z).distance_to(LAKE)
		v = lerp(v, WATER_H - 3.2, smoothstep(40.0, 22.0, ld))           # alter See
		v = lerp(v, 1.4 + detail.get_noise_2d(x * 2.0, z * 2.0) * 0.4, smoothstep(17.0, 6.0, ld))   # alte Insel
	if world_seed == 0: v = lerp(v, 0.6, smoothstep(18.0, 6.0, Vector2(x, z).length()))  # flache Lichtung an der Starthütte
	if not _pad_grid.is_empty(): v = _pad_h(x, z, v)
	return v

# ---------- Gelände ebnen (Spaten) ----------
var pads: Array = []      # [x, z, r, h] – mit dem Spaten geebnete Stellen, gespeichert in world.tp
var _pad_grid := {}       # 16-m-Raster → Pads
const PAD_EDGE := 2.5     # weicher Übergang zum alten Gelände

## Überlappende Pads gewichtet mischen (nicht nacheinander) – sonst entstehen Buckel, wo zwei Ränder sich treffen
func _pad_h(x: float, z: float, v: float) -> float:
	var sw := 0.0; var swh := 0.0; var mw := 0.0
	for p in _pad_grid.get(Vector2i(floori(x / 16.0), floori(z / 16.0)), []):
		var d := Vector2(x - p[0], z - p[1]).length(); var ed: float = _pad_edge(p)
		if d >= p[2] + ed: continue
		var w := smoothstep(p[2] + ed, p[2], d)
		if vox and d <= p[2]: return float(p[3])   # Würfelstil: im Kern gilt die älteste Fläche allein → jede bebaute Fläche bleibt genau eben
		sw += w; swh += w * float(p[3]); mw = maxf(mw, w)
	return v if sw <= 0.0 else lerpf(v, swh / sw, mw)

func _pad_edge(p: Array) -> float: return float(p[4]) if p.size() > 4 else PAD_EDGE

## Rand so breit, dass aus dem Höhenunterschied eine sanfte Böschung wird statt einer Stufe (höchstens ~1:3,5)
func pad_edge_for(x: float, z: float, r: float, hh: float) -> float:
	var e := PAD_EDGE
	for it in 4:   # Rand so lange verbreitern, bis der Höhenunterschied an seinem Ende passt (Hang steigt oft weiter an)
		var dh := 0.0
		for k in 16:
			var a := k * TAU / 16.0
			for f in [0.5, 1.0]: dh = maxf(dh, absf(h(x + cos(a) * (r + e * f), z + sin(a) * (r + e * f)) - hh) / f)
		e = clampf(dh * 5.0, PAD_EDGE, 16.0)
	return e

## Gemeinsame Bauhöhe: Häuser in der Nähe (≤ 18 m) mit ähnlicher Höhe geben die Ebene vor → Dorf auf einer Höhe statt Stufen
func village_level(x: float, z: float, hh: float) -> float:
	var best := 1e9; var lv := hh
	for g in pads:   # schon geebnete Flächen (Häuser, Felder, Werkstätten, Spaten) in der Nähe geben die Höhe vor
		if g.size() < 5 or float(g[2]) < 1.5: continue
		var d := Vector2(float(g[0]) - x, float(g[1]) - z).length(); var qh: float = float(g[3])
		if d < 18.0 and absf(qh - hh) < 1.8 and d < best: best = d; lv = qh
	return lv

func _pad_add(p: Array) -> void:
	pads.append(p)
	var e: float = p[2] + _pad_edge(p)
	_vq_drop(p[0] - e, p[1] - e, p[0] + e, p[1] + e)
	for gz in range(floori((p[1] - e) / 16.0), floori((p[1] + e) / 16.0) + 1):
		for gx in range(floori((p[0] - e) / 16.0), floori((p[0] + e) / 16.0) + 1):
			var k := Vector2i(gx, gz)
			if not _pad_grid.has(k): _pad_grid[k] = []
			_pad_grid[k].append(p)

## Spaten: Boden vor dem Spieler auf seine Standhöhe ebnen (wie im Web, v2.16)
func level_ground() -> void:
	var pp: Vector3 = player.global_position
	var fwd := Vector3(-sin(float(player.yaw)), 0, -cos(float(player.yaw)))
	var c := pp + fwd * 2.6
	var hh := snappedf(h(pp.x, pp.z), 0.05)
	if h(c.x, c.z) < WATER_H + 0.2: return toast("Im Wasser kann man nicht graben.")
	if absf(h(c.x, c.z) - hh) > 2.6: return toast("Zu großer Höhenunterschied – erst näher heran.")
	for q in build.placed:
		if Vector2(q["pos"].x - c.x, q["pos"].z - c.z).length() < 3.6: return toast("Zu nah an einem Gebäude.")
	if pads.size() >= 800: return toast("Hier wurde schon genug gegraben.")
	# an eine schon geebnete Fläche in der Nähe anschließen → eine durchgehende ebene Fläche statt Stufen
	var best := 1e9
	for g in _pad_grid.get(Vector2i(floori(c.x / 16.0), floori(c.z / 16.0)), []):
		var dd := Vector2(c.x - g[0], c.z - g[1]).length()
		if dd < float(g[2]) + 3.0 and absf(float(g[3]) - hh) < 1.2 and dd < best: best = dd; hh = float(g[3])
	if absf(h(c.x, c.z) - hh) < 0.08: return toast("Der Boden ist hier schon eben.")
	apply_pad([c.x, c.z, 2.4, hh, pad_edge_for(c.x, c.z, 2.4, hh)])
	surv.wear("spade"); skills.gain("build")
	sound.play("drop", Vector3(c.x, hh, c.z))
	fx_hit(Vector3(c.x, hh + 0.2, c.z), Color(0.42, 0.3, 0.18))

## Würfelstil: Boden unter einem Grundriss (Kreis r) auf EINE Blockhöhe ebnen → nichts schwebt über tieferen Blöcken,
## nichts steckt in höheren (Zäune, Gehege, Felder). Höhe = Mittel des Bodens, aufs Blockraster gerundet. gen: beim
## Weltaufbau (6. Feld = nicht speichern, entsteht beim Laden neu). Ohne Würfelstil nichts tun.
func level_here(x: float, z: float, r: float, gen := true, fest := NAN) -> float:   # fest: Höhe aus dem Spielstand
	if not vox: return h(x, z)
	var sm := 0.0; var n := 0
	for o in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		sm += h(x + o.x * r * 0.7, z + o.y * r * 0.7); n += 1
	var hh := snappedf(village_level(x, z, sm / n), VX) if is_nan(fest) else fest
	if hh < WATER_H + 0.3: return h(x, z)
	var p := [x, z, r, hh, pad_edge_for(x, z, r, hh)]
	if gen: p.append(1.0)
	apply_pad(p)
	return hh

## Pad einbauen und alles in der Nähe anpassen: Geländekacheln, Kollision, Rasen-Höhenkarte,
## Pflanzen/Blumen/Steine wandern mit dem Boden (keine schwebenden Blumen), Bäume im Kern werden gerodet.
## Pflanzen unter einem Gebäude-Grundriss ausblenden (sonst wachsen Blumen durch den Boden)
func clear_veg_rect(c: Vector3, rot: float, hw: float, hd: float) -> void:
	var r := Vector2(hw, hd).length()
	var box := AABB(Vector3(c.x - r, -100, c.z - r), Vector3(r * 2, 400, r * 2))
	var inv := Basis(Vector3.UP, -rot)
	for v in veg:
		var mi: MultiMeshInstance3D = v[0]
		if not is_instance_valid(mi) or not mi.get_aabb().intersects(box): continue
		var mm := mi.multimesh
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			var l: Vector3 = inv * (t.origin - c)
			if absf(l.x) < hw and absf(l.z) < hd: mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), t.origin))

func apply_pad(p: Array) -> void:
	var c := Vector3(p[0], 0, p[1]); var r: float = p[2]; var e: float = r + _pad_edge(p)
	clear_area(c, r * 0.8)
	var moves := []
	var box := AABB(Vector3(c.x - e - 3.0, -100, c.z - e - 3.0), Vector3(e * 2 + 6.0, 400, e * 2 + 6.0))
	for v in veg:
		var mi: MultiMeshInstance3D = v[0]
		if not is_instance_valid(mi) or not mi.get_aabb().intersects(box): continue
		var mm := mi.multimesh
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			var d := Vector2(t.origin.x - c.x, t.origin.z - c.z).length()
			if d < e + 0.3 and t.basis.get_scale().x > 0.001: moves.append([mm, i, t, h(t.origin.x, t.origin.z), d < r * 0.9 and bool(v[2])])
	_pad_add(p)
	for m in moves:
		var t: Transform3D = m[2]
		if m[4]: (m[0] as MultiMesh).set_instance_transform(m[1], Transform3D(Basis().scaled(Vector3.ZERO), t.origin)); continue   # frische Erde: Blumen/Kraut weg
		t.origin.y += h(t.origin.x, t.origin.z) - float(m[3])
		if vox: t = settle_aabb(t, foot_aabb((m[0] as MultiMesh).mesh))
		(m[0] as MultiMesh).set_instance_transform(m[1], t)
	_baum_nach([[c, e]])
	_terrain_patch(c, e)

## Bäume auf geebnetem Boden: Fernbild (impostor.gd), Stammkörper und gemerkte Lage ziehen mit dem echten Baum mit, sonst schwebt er aus der Ferne
func _baum_nach(areas: Array) -> void:
	for a in areas:
		var c: Vector3 = a[0]; var e: float = a[1] + 0.3
		for gz in range(floori((c.z - e) / 8.0), floori((c.z + e) / 8.0) + 1): for gx in range(floori((c.x - e) / 8.0), floori((c.x + e) / 8.0) + 1):
			for i in _tree_grid.get(Vector2i(gx, gz), []):
				var tr: Dictionary = trees[i]; var t: Transform3D = tr["t"]; t.origin.y = h(t.origin.x, t.origin.z); t = settle(t, tr["path"])
				var dy: float = t.origin.y - (tr["t"] as Transform3D).origin.y
				if not tr["alive"] or absf(dy) < 0.01: continue
				tr["t"] = t
				if tr.has("imp"): var im: Array = tr["imp"]; im[2] = (im[2] as Transform3D).translated(Vector3(0, dy, 0)); (im[0] as MultiMesh).set_instance_transform(im[1], im[2])
				if is_instance_valid(tr.get("body")): (tr["body"] as Node3D).position.y += dy

## Geebnete Stellen aus dem Spielstand ([x, z, r, h] oder mit eigenem Rand). Erst wenn Wald, Orte und Lager stehen:
## Die würfeln nach der Bodenhöhe, sonst käme nach jedem Hausbau beim Laden ein anderer Wald heraus.
var late_pads := []
func _apply_late_pads() -> void:
	if late_pads.is_empty(): return
	var moves := {}; var areas := []
	for p in late_pads:
		var c := Vector3(p[0], 0, p[1]); var e: float = p[2] + _pad_edge(p); areas.append([c, e])
		var box := AABB(Vector3(c.x - e - 3.0, -100, c.z - e - 3.0), Vector3(e * 2 + 6.0, 400, e * 2 + 6.0))
		for v in veg:
			var mi: MultiMeshInstance3D = v[0]
			if not is_instance_valid(mi) or not mi.get_aabb().intersects(box): continue
			for i in mi.multimesh.instance_count:
				var t := mi.multimesh.get_instance_transform(i)
				var d := Vector2(t.origin.x - c.x, t.origin.z - c.z).length()
				if d >= e + 0.3 or t.basis.get_scale().x <= 0.001: continue
				var k := [mi.multimesh, i]; var hide: bool = d < float(p[2]) * 0.9 and bool(v[2])
				if not moves.has(k): moves[k] = [t, h(t.origin.x, t.origin.z), hide]
				elif hide: moves[k][2] = true
	for p in late_pads: _pad_add(p)
	for a in areas: _vq_drop(a[0].x - a[1], a[0].z - a[1], a[0].x + a[1], a[0].z + a[1])
	for k in moves:
		var t: Transform3D = moves[k][0]
		if moves[k][2]: t = Transform3D(Basis().scaled(Vector3.ZERO), t.origin)
		else: t.origin.y += h(t.origin.x, t.origin.z) - float(moves[k][1])
		(k[0] as MultiMesh).set_instance_transform(k[1], t)
	_baum_nach(areas)
	_terrain_patches(areas)
	late_pads = []

func _terrain_patch(c: Vector3, e: float) -> void: _terrain_patches([[c, e]])

## Gelände, Kollision und Höhenkarte um die Stellen [Mitte, Radius] neu aufbauen, jede Kachel nur einmal
func _terrain_patches(areas: Array) -> void:
	_tver += 1
	var half := SIZE * 0.5
	for a in areas: _vq_drop(a[0].x - a[1], a[0].z - a[1], a[0].x + a[1], a[0].z + a[1])
	for t in terrain_tiles: (t[0] as MeshInstance3D).visibility_parent = NodePath()   # Abhängigkeiten lösen, sonst stolpert der RenderingServer beim Netzwechsel (array_index == -1)
	for t in terrain_tiles:
		var mi: MeshInstance3D = t[0]
		var hk: float = 32.0 if t.size() > 2 and t[2] else 16.0
		if areas.any(func(a): return absf(mi.position.x - a[0].x) < hk + a[1] and absf(mi.position.z - a[0].z) < hk + a[1]):
			mi.mesh = ((_vox_block(mi.position.x, mi.position.z, int(t[1])) if hk > 16.0 else _vox_tile(mi.position.x, mi.position.z, int(t[1])))) if vox else _terrain_tile(mi.position.x, mi.position.z, 32.0, [1.0, 2.0, 4.0][int(t[1])])
	if vox: _terrain_ranges()
	for q: Vector2i in _koll:
		var m := Vector2(q.x * 32.0 + 16.5, q.y * 32.0 + 16.5)
		if areas.any(func(a): return absf(m.x - a[0].x) < 17.5 + a[1] and absf(m.y - a[0].z) < 17.5 + a[1]): _koll_daten(q)
	if vox: return
	# Kollision und Höhenkarte (altes, glattes Gelände)
	var data: PackedFloat32Array = _hshape.map_data if _hshape else PackedFloat32Array()
	for a in areas:
		var c: Vector3 = a[0]; var e: float = a[1]
		var n := int(SIZE / RES) + 1
		var i0 := clampi(floori((c.x - e - 1.0 + half) / RES), 0, n - 1); var i1 := clampi(ceili((c.x + e + 1.0 + half) / RES), 0, n - 1)
		var j0 := clampi(floori((c.z - e - 1.0 + half) / RES), 0, n - 1); var j1 := clampi(ceili((c.z + e + 1.0 + half) / RES), 0, n - 1)
		if _hshape:
			for j in range(j0, j1 + 1):
				for i in range(i0, i1 + 1): data[j * n + i] = h(-half + i * RES, -half + j * RES)
		if _himg:
			for j in range(j0, j1 + 1):
				for i in range(i0, i1 + 1): _himg.set_pixel(i, j, Color(h(-half + i * RES, -half + j * RES), 0, 0))
	if _hshape: _hshape.map_data = data
	if _himg: _htex.update(_himg)

func _noise_tex(freq: float, oct: int, normal: bool) -> NoiseTexture2D:
	var t := NoiseTexture2D.new(); t.width = 512; t.height = 512; t.seamless = true; t.as_normal_map = normal
	var n := FastNoiseLite.new(); n.frequency = freq; n.fractal_octaves = oct; n.seed = 101 + oct * 7 + int(freq * 10000.0)
	t.noise = n
	return t

# ---------- Umgebung ----------
func _build_env() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new(); var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sky.gdshader")
	sm.set_shader_parameter("cloud_noise", _noise_tex(0.01, 5, false)); sky.sky_material = sm; env.sky = sky
	sm.set_shader_parameter("warmth", 1.0 if comic else 0.0)
	sky.radiance_size = Sky.RADIANCE_SIZE_64; sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	# Sea-of-Thieves-Richtung: warmes Sonnenlicht, kühle lila-blaue Schatten, kräftige Farben, klarer Vordergrund
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.42, 0.48, 0.86); env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.45; env.tonemap_white = 6.0   # AgX: natürlichere Lichter, kein Neon-Grün
	if RenderingServer.get_current_rendering_method() == "gl_compatibility": env.tonemap_exposure = 1.4   # Browser/einfacher Renderer: sonst überbelichtet (Blumen, Wege)
	env.glow_enabled = true; env.glow_intensity = 0.45; env.glow_bloom = 0.0; env.glow_hdr_threshold = 1.7; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_radius = 1.0; env.ssao_intensity = 0.75; env.ssao_power = 1.0   # stärker färbte Schatten an Hausfundamenten schwarz
	# Nebel nur in der Ferne (Tiefennebel ab 45 m) → blauer Dunst am Horizont, kein Milchschleier vorne
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 45.0; env.fog_depth_end = 320.0; env.fog_depth_curve = 1.6
	env.fog_density = 0.7; env.fog_aerial_perspective = 0.35; env.fog_sky_affect = 0.3; env.fog_sun_scatter = 0.1
	env.volumetric_fog_density = 0.004; env.volumetric_fog_albedo = Color(0.95, 0.9, 0.85)
	env.volumetric_fog_anisotropy = 0.7; env.volumetric_fog_length = 64.0
	env.adjustment_enabled = true; env.adjustment_saturation = 1.05; env.adjustment_contrast = 1.0; env.adjustment_brightness = 1.04   # Web-Look: hell, weich, dunstig
	if comic:   # Entwurf Comic-Look wie 1.43: klar, hell, satt – kein Dunst, keine Körnung
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = 1.15; env.tonemap_white = 6.0
		env.ambient_light_color = Color(0.62, 0.66, 0.82); env.ambient_light_energy = 0.75
		env.fog_depth_begin = 35.0; env.fog_depth_end = 300.0; env.fog_density = 0.55; env.fog_aerial_perspective = 0.4; env.fog_sky_affect = 0.45; env.fog_sun_scatter = 0.35
		env.adjustment_saturation = 1.08; env.adjustment_contrast = 1.12; env.adjustment_brightness = 1.0
		env.glow_intensity = 0.8; env.glow_bloom = 0.06; env.glow_hdr_threshold = 1.0; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT   # Leuchten um Sonne/Lichter
		if RenderingServer.get_current_rendering_method() == "gl_compatibility": env.adjustment_saturation = 0.9; env.tonemap_exposure = 1.3   # Web: gleiche Palette wirkt dort greller und dunkler
	if look2:   # v2: AgX hält helle Flächen (Rüstung, Putz) und Sonne im Zaum, natürliche Sättigung; PC und Web gleiche Grundwerte
		RenderingServer.global_shader_parameter_set("look2", 1.0)
		env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.14   # Feinabstimmung 18.12.: Mitten freundlicher
		env.adjustment_saturation = 1.26; env.adjustment_contrast = 1.05; env.adjustment_brightness = 1.0
		if RenderingServer.get_current_rendering_method() == "gl_compatibility":   # Web/iPhone: Farbregler wirken dort nicht → in den Materialien
			env.tonemap_exposure = float(OS.get_environment("WEB_EXP")) if OS.get_environment("WEB_EXP") != "" else 1.12
			RenderingServer.global_shader_parameter_set("gsat", float(OS.get_environment("WEB_SAT")) if OS.get_environment("WEB_SAT") != "" else 0.92)
			RenderingServer.global_shader_parameter_set("gbri", float(OS.get_environment("WEB_BRI")) if OS.get_environment("WEB_BRI") != "" else 1.0); RenderingServer.global_shader_parameter_set("gtint", Vector3(1.05, 0.98, 0.9))
		env.fog_depth_begin = 30.0; env.fog_depth_end = 280.0; env.fog_density = 0.5; env.fog_aerial_perspective = 0.5; env.fog_sky_affect = 0.35; env.fog_sun_scatter = 0.25
		env.glow_intensity = 0.45; env.glow_hdr_threshold = 1.2
	if vox:   # Würfelstil (27.12.): kräftiger, warmer Look wie Tellus – mehr Kontrast, satte aber nicht grelle Farben, goldener Dunst
		env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_exposure = 0.9; env.tonemap_white = 6.0
		env.adjustment_saturation = 1.02; env.adjustment_contrast = 1.08; env.adjustment_brightness = 1.0
		env.fog_depth_begin = 40.0; env.fog_depth_end = 300.0; env.fog_depth_curve = 1.4; env.fog_density = 0.9;   # Ferne geht ganz im Dunst auf (kein harter grüner Streifen vor den Bergen)
		env.fog_aerial_perspective = 0.55; env.fog_sky_affect = 0.4; env.fog_sun_scatter = 0.45
		env.glow_intensity = 0.55; env.glow_bloom = 0.04; env.glow_hdr_threshold = 1.1; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
		env.ssao_radius = 0.6; env.ssao_intensity = 0.9   # zusätzlich zur Würfel-AO: Kontakt unter Figuren/Objekten
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun = DirectionalLight3D.new(); sun.shadow_enabled = true; sun.light_energy = 2.0
	sun.directional_shadow_max_distance = 80.0; sun.shadow_blur = 1.2
	add_child(sun)
	# Mond: kühles blaues Licht ohne Schatten (billig), nur nachts
	moon = DirectionalLight3D.new(); moon.shadow_enabled = false; moon.light_color = Color(0.55, 0.68, 1.0); moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	moon.rotation = Vector3(deg_to_rad(-55.0), deg_to_rad(-140.0), 0.0); add_child(moon)
	_moon_disc_make()
	_apply_tod()

# ---------- Grafikstufen (F1 Niedrig, F2 Mittel, F3 Hoch, F4 Ultra) ----------
var quality := 1
const QN := ["Niedrig", "Mittel", "Hoch", "Ultra"]

func _load_quality() -> void:
	var cf := ConfigFile.new()
	var start_q: int = 0 if _handheld() else 1   # Handy/Tablet (auch im Browser) starten mit „Niedrig“
	quality = start_q
	if cf.load("user://settings.cfg") == OK: quality = int(cf.get_value("gfx", "q", start_q))

func set_quality(q: int) -> void:
	quality = clampi(q, 0, 3)
	var vp := get_viewport()
	var fp := RenderingServer.get_current_rendering_method() == "forward_plus"
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if quality < 3 and fp else Viewport.SCALING_3D_MODE_BILINEAR
	# Handy/Browser (auch iPhone-Safari, das sich nicht als „mobile“ meldet): Retina-Bildschirm nie in voller Auflösung rechnen
	var small := OS.has_feature("mobile") or OS.has_feature("web") or OS.get_environment("WEBSIM") == "1"   # WEBSIM: Handy-Einstellungen im Test
	vp.scaling_3d_scale = 1.0   # Wunsch des Besitzers: immer volle Auflösung (scharf); Leistung kommt aus Gras/Schatten/Effekten
	res_max = vp.scaling_3d_scale
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED if small else Viewport.MSAA_2X][quality]
	if fp: vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	env.ssao_enabled = quality >= 1 and fp   # auch im Comic: Kontaktschatten an Häusern/Bäumen wie in den Vorlagen
	RenderingServer.environment_set_ssao_quality([RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM][quality], true, 0.5, 2, 50, 300)
	env.ssil_enabled = quality >= 3 and not comic
	env.volumetric_fog_enabled = quality >= 3 and RenderingServer.get_current_rendering_method() == "forward_plus" and not comic
	env.glow_enabled = quality >= 1
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 2048, 4096][quality], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW][quality])
	sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][quality]
	sun.directional_shadow_max_distance = [40.0, 60.0, 80.0, 110.0][quality]
	if small:   # Handy/Browser: höchstens 2 Schattenstufen, kleinere Schattenkarte
		RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 2048, 2048][quality], true)
		# Leistung 19.12.: jede Schattenstufe zeichnet alle Schattenwerfer noch einmal → bis „Hoch“ nur eine Stufe, kürzer
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if quality <= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = [35.0, 45.0, 55.0, 80.0][quality]
	if realm:   # Kleinteile in Dörfern/Burgen (Fässer, Kisten, Laternen …) auf Handy/Browser nur bis 50 m zeichnen
		# shortcut: gilt für beim Start vorhandene Teile; später gewachsene Häuser erst beim nächsten Qualitätswechsel
		for m in realm.find_children("*", "GeometryInstance3D", true, false):
			if m.has_meta("nah"): continue   # Netz kommt erst in der Nähe (nah.gd), leere Hülle ist kein Kleinteil
			var cur: float = (m as GeometryInstance3D).visibility_range_end
			if cur > 0.0 and cur < 50.0: continue   # Inneneinrichtung (24 m) nicht wieder aufweiten
			# Handy: Tür, Rauch und gebündelte Requisiten nur nah (Zeichenaufrufe im Dorf 860 → ~500); Türen und Kleinkram ohne Schatten
			var nahw := 0.0
			if String(m.name) == "Tuer": nahw = 60.0
			elif String(m.name) == "Rauch": nahw = 90.0
			elif m is MultiMeshInstance3D and m.has_meta("gleich"): nahw = 100.0
			if nahw > 0.0:
				(m as GeometryInstance3D).visibility_range_end = nahw if small else 210.0; (m as GeometryInstance3D).visibility_range_end_margin = 6.0
				if small:
					m.set_meta("vr", nahw)
					if String(m.name) == "Tuer" or (m is MultiMeshInstance3D and (m as MultiMeshInstance3D).multimesh and (m as MultiMeshInstance3D).multimesh.mesh and (m as MultiMeshInstance3D).multimesh.mesh.get_aabb().size.length() < 2.5): (m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				elif m.has_meta("vr") and float(m.get_meta("vr")) == nahw: m.remove_meta("vr")
				continue
			if (m as VisualInstance3D).get_aabb().size.length() < 1.5:
				(m as GeometryInstance3D).visibility_range_end = 50.0 if small else 0.0; (m as GeometryInstance3D).visibility_range_end_margin = 5.0
				if small: (m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # Handy: Kleinteil-Schatten sieht man kaum, kosten aber einen zweiten Durchgang
				if small: m.set_meta("vr", 50.0)        # sonst überschreibt realm.set_view() die 50 m wieder
				elif m.has_meta("vr") and float(m.get_meta("vr")) == 50.0: m.remove_meta("vr")
	for v in veg:   # Büsche/Stauden (mittlere Pflanzen) werfen auf Handy/Browser keinen Schatten; Bäume schon
		if float(v[1]) > 0.0 and not bool(v[2]): (v[0] as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if small else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Rasen: auf „Niedrig“ grober Nah-Ring (Handy), sonst fein; Fern-Ring ab Mittel
	var tier := 0 if quality == 0 else 1
	if tier != _lawn_tier and _lawn_tier != -1: _build_lawn(tier)
	if lawns.size() == 2 and tier == 1:
		(lawns[1][0] as Node3D).visible = quality >= 1
		(lawns[0][1] as ShaderMaterial).set_shader_parameter("thin_to", [0.12, 0.25, 0.35, 0.45][quality])
		(lawns[0][1] as ShaderMaterial).set_shader_parameter("thin0", [8.0, 14.0, 18.0, 22.0][quality])
	if cam: cam.far = [350.0, 450.0, 600.0, 600.0][quality]
	var vm: float = [0.6, 0.8, 1.0, 1.3][quality]
	var web_phone := OS.has_feature("web_ios") or OS.has_feature("web_android") or OS.get_environment("KD_HANDHELD") != ""
	var tree_r: float = ([45.0, 60.0, 80.0, 100.0] if web_phone and imp != null else ([120.0, 160.0, 200.0, 0.0] if OS.has_feature("mobile") else ([85.0, 120.0, 160.0, 200.0] if small else [85.0, 130.0, 190.0, 0.0])))[quality]   # Handy-Browser: echte Bäume nur nah (Prozessor-begrenzt); App hat Luft: weit, damit kein Wechsel im Blickfeld
	if vox and imp != null: tree_r = [50.0, 65.0, 85.0, 110.0][quality]   # Würfelbäume haben ~5000 Dreiecke: echt nur nah, dahinter die (aus Würfelbäumen gebackenen) Bildtafeln
	var cpad := 0.0
	for v in veg:
		if v[1] > 0.0: (v[0] as GeometryInstance3D).visibility_range_end = v[1] * vm + cpad
		else:
			(v[0] as GeometryInstance3D).visibility_range_end = tree_r + cpad
			(v[0] as GeometryInstance3D).visibility_range_end_margin = 12.0
	if imp: imp.set_range(maxf(tree_r - 22.0, 8.0) if tree_r > 0.0 else 1e6, cam.far if cam else 400.0)   # Sichtweite der echten Bäume zählt bis zur Kachelmitte (±22 m): Tafeln etwas früher, damit keine Lücken entstehen
	if realm: realm.set_view([120.0, 160.0, 210.0, 260.0][quality])
	if not terrain_tiles.is_empty(): _terrain_ranges()
	if water_mesh: water_mesh.subdivide_width = ([48, 64, 96, 96] if small else [48, 96, 160, 160])[quality]; water_mesh.subdivide_depth = water_mesh.subdivide_width
	# Nebel verdeckt das Sichtende (wie in großen Open-World-Spielen)
	env.fog_depth_begin = [18.0, 22.0, 26.0, 26.0][quality]
	fog_end_base = [120.0, 175.0, 260.0, 320.0][quality]; env.fog_depth_end = fog_end_base
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":   # Web/iPhone: Tiefennebel wirkt dort viel dichter → dünner und weiter weg (sonst milchig-weiße Welt, 21.12.)
		env.fog_density = float(OS.get_environment("WEB_FOG")) if OS.get_environment("WEB_FOG") != "" else 0.3
		fog_end_base *= float(OS.get_environment("WEB_FOGEND")) if OS.get_environment("WEB_FOGEND") != "" else 2.0; env.fog_depth_end = fog_end_base
	if lawns.size() == 2: (lawns[1][0] as Node3D).visible = quality >= 1
	vp.mesh_lod_threshold = [4.0, 2.0, 1.2, 0.8][quality]
	var cf := ConfigFile.new(); cf.load("user://settings.cfg"); cf.set_value("gfx", "q", quality); cf.save("user://settings.cfg")
	if flying: fly_mode(true)   # automatisches Senken während der Gebietswahl darf die Flug-Sichtweite nicht zurücksetzen (Bäume ploppten erst beim Anhalten auf)

func _apply_tod() -> void:
	if caves and caves.current >= 0: return
	var ang := (tod - 0.25) * TAU          # 0.25 Aufgang, 0.5 Mittag, 0.75 Untergang
	# 29.12.: Sonne nur in kleinen Stufen drehen. Dreht sie jedes Bild ein Stück, verschieben sich alle Schattenkanten jedes Bild um Bruchteile
	# eines Schattenpunkts → die Schatten „flattern“ auf der Stelle. 0,6° je Stufe ist ein kaum sichtbarer Ruck alle paar Sekunden.
	var sx: float = snappedf(-sin(ang) * (0.78 if comic else 1.25) - 0.05, deg_to_rad(0.6))
	if absf(sx - sun.rotation.x) > 0.0001 or absf(sun.rotation.y - deg_to_rad(35.0)) > 0.0001: sun.rotation = Vector3(sx, deg_to_rad(35.0), 0.0)
	var d: float = clamp(sin(ang) * 2.0 + 0.2, 0.0, 1.0)
	var warm: float = clamp(1.0 - abs(sin(ang)) * 1.6, 0.0, 1.0)
	House.glow().emission_energy_multiplier = (1.0 - d) * 2.4
	House.scheibe().set_shader_parameter("nah", Color(0.07, 0.09, 0.16, 0.16).lerp(Color(0.74, 0.86, 0.95, 0.16), d))
	House.scheibe().set_shader_parameter("fern", Vector3(1.0, 0.318, 0.055) * (1.0 - d) * 2.4 + Vector3(0.017, 0.010, 0.006) * (0.3 + d))   # wie House.glow() (linear)
	sun.light_color = Color(1.0, 0.88, 0.70).lerp(Color(1.0, 0.58, 0.30), warm)
	sun.light_energy = 2.1 * d
	if comic:   # warmes Goldlicht wie in den Vorlagebildern (16.12.)
		sun.light_color = Color(1.0, 0.8, 0.56).lerp(Color(1.0, 0.6, 0.3), warm); sun.light_energy = 2.5 * d
	if moon: moon.light_energy = 0.6 * (1.0 - d)
	if water_mat: water_mat.set_shader_parameter("day", d)
	env.ambient_light_color = Color(0.24, 0.29, 0.52).lerp(Color(0.70, 0.73, 0.80).lerp(Color(0.72, 0.6, 0.62), warm * 0.5), d)
	env.ambient_light_energy = 0.9 + 0.75 * d   # hellere Schatten (dunkle Erde wirkte im Schatten schwarz)
	if comic: env.ambient_light_color = Color(0.24, 0.29, 0.52).lerp(Color(0.52, 0.6, 0.86), d); env.ambient_light_energy = 0.7 + 0.45 * d   # kühle, dunklere Schatten
	# einfacher Renderer (Web/iPad) hat keine Luftperspektive: warmer Nebel färbte die ganze Ferne beige → dort bläulicher Dunst
	var fw: float = 0.2 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 0.6
	env.fog_light_color = Color(0.07, 0.1, 0.2).lerp(Color(0.72, 0.82, 0.95).lerp(Color(0.98, 0.72, 0.5), warm * fw), d)
	if comic: env.fog_light_color = Color(0.07, 0.1, 0.2).lerp(Color(0.86, 0.8, 0.7).lerp(Color(1.0, 0.7, 0.45), warm), d)   # warmer Dunst in der Ferne
	if horizon:
		for c in horizon.get_children(): (c as MeshInstance3D).material_override.set_shader_parameter("haze", Vector3(env.fog_light_color.r, env.fog_light_color.g, env.fog_light_color.b))
	if weather: weather.apply(sun, env)
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":   # Web/iPad: ohne SSAO/GI wirkten Schatten und Wiese fast schwarz
		env.ambient_light_energy *= 1.45; sun.shadow_opacity *= 0.7
	if look2:   # v2: warmes Sonnenlicht, kühle aber nicht schwarze Schatten, warmer Dunst – ohne die Web-Aufheller (×1,45 usw.)
		sun.light_color = Color(1.0, 0.88, 0.72).lerp(Color(1.0, 0.64, 0.38), warm); sun.light_energy = 2.2 * d
		env.ambient_light_color = Color(0.22, 0.27, 0.45).lerp(Color(0.56, 0.62, 0.78), d); env.ambient_light_energy = 0.66 + 0.5 * d
		if RenderingServer.get_current_rendering_method() == "gl_compatibility": env.ambient_light_energy *= 1.35   # Web: ohne SSAO/GI etwas mehr Grundlicht (früher ×1,45 = zu flach)
		sun.shadow_opacity = 0.82; sun.shadow_blur = 2.0   # weichere, hellere Schatten
		env.fog_light_color = Color(0.07, 0.1, 0.2).lerp(Color(0.8, 0.8, 0.76).lerp(Color(0.98, 0.76, 0.52), warm), d)
		if seasons:   # Winter: kühles klares Licht, bläulicher Schatten, heller Dunst · Sommer: etwas wärmer
			var sw: float = seasons.snow; var su: float = seasons.summer
			sun.light_color = sun.light_color.lerp(Color(0.94, 0.96, 1.0), sw * 0.6).lerp(Color(1.0, 0.82, 0.6), su * 0.25)
			env.ambient_light_color = env.ambient_light_color.lerp(Color(0.6, 0.68, 0.86), sw * 0.5 * d)
			env.fog_light_color = env.fog_light_color.lerp(Color(0.84, 0.88, 0.95) * d, sw * 0.6)
	if vox:   # Würfelstil: goldene Sonne, kühlere tiefere Schatten (Würfelkanten lesbar), warmer Dunst
		sun.light_color = Color(1.0, 0.9, 0.76).lerp(Color(1.0, 0.6, 0.32), warm); sun.light_energy = 2.0 * d
		env.ambient_light_color = Color(0.3, 0.37, 0.62).lerp(Color(0.58, 0.62, 0.72), d); env.ambient_light_energy = 0.82 + 0.16 * d   # 01.01.: Tag weniger blau (Schnee im Schatten wirkte knallblau, dunkle Nadeln schwarz)   # Nacht: blaues Mondlicht, Würfel bleiben lesbar (vorher schwarze Umrisse)
		sun.shadow_opacity = 0.9; sun.shadow_blur = 1.0
		env.fog_light_color = Color(0.07, 0.1, 0.2).lerp(Color(0.86, 0.82, 0.74).lerp(Color(1.0, 0.72, 0.48), warm), d)
		if seasons:
			var sw2: float = seasons.snow
			sun.light_color = sun.light_color.lerp(Color(0.95, 0.96, 1.0), sw2 * 0.6)
			env.fog_light_color = env.fog_light_color.lerp(Color(0.84, 0.88, 0.95) * d, sw2 * 0.6)
		if horizon:
			for c in horizon.get_children(): (c as MeshInstance3D).material_override.set_shader_parameter("haze", Vector3(env.fog_light_color.r, env.fog_light_color.g, env.fog_light_color.b))
	if events: events.apply(env)

# ---------- Horizont: Berge + Waldkante in der Ferne (Vorlagebilder 16.12.: kein leerer grauer Rand) ----------
var horizon: Node3D
func _build_horizon() -> void:
	horizon = Node3D.new(); horizon.name = "Horizont"; add_child(horizon)
	if not RenderingServer.frame_pre_draw.is_connected(_horizon_follow): RenderingServer.frame_pre_draw.connect(_horizon_follow)   # läuft auch bei Pause (Titel)
	# eigener Dunst statt Szenen-Nebel: der Nebel (im Web schon nach 120 m) machte die Berge zur weißen Wand
	var sh := Shader.new(); sh.code = """shader_type spatial;
render_mode fog_disabled, specular_disabled;
uniform vec3 haze = vec3(0.8, 0.8, 0.8);
uniform float amt = 0.5;
uniform float foot = -40.0;   // unten ganz im Dunst, nach oben klarer: die Berge wachsen aus dem Nebel
varying vec3 col;
varying float wy;
void vertex() { col = COLOR.rgb; wy = VERTEX.y; }
void fragment() { float a = mix(0.97, amt, smoothstep(foot, foot + 45.0, wy)); vec3 c = pow(mix(col, haze, a), vec3(2.2)); ALBEDO = c; EMISSION = c * 0.25; ROUGHNESS = 1.0; }"""   # etwas Eigenlicht: im Web wurde die Schattenseite schwarz
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var ph := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	var far: float = 330.0   # innerhalb der kleinsten Sichtweite (350 m)
	# [Radius, Grundhöhe, Höhe, Wald?, Farbe unten, Farbe Mitte, Farbe oben]
	if vox: _build_horizon_vox(sh, far, ph, rng); return
	for ring in [[far * 0.98, -6.0, 62.0, 0.0, Color(0.22, 0.34, 0.22), Color(0.32, 0.4, 0.34), Color(0.52, 0.54, 0.58)],
			[far * 0.78, -4.0, 20.0, 1.0, Color(0.12, 0.22, 0.13), Color(0.16, 0.3, 0.17), Color(0.22, 0.38, 0.2)]]:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)   # flache Flächen = Low-Poly-Look
		var n: int = 600 if ring[3] > 0.0 else 180; var r: float = ring[0]
		var rows := [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]   # Fuß, Mitte (Kanten), Grat
		for i in n + 1:
			var a := float(i) / n * TAU
			var hh: float
			if ring[3] > 0.0:   # Waldkante: unregelmäßige Tannenspitzen auf sanften Hügeln
				hh = 0.45 + 0.2 * sin(a * 5.0 + ph[3]) + 0.1 * sin(a * 13.0 + ph[1]) + (rng.randf_range(0.2, 0.55) if i % 2 == 0 else rng.randf_range(-0.15, 0.05))
			else:   # Gipfel: spitze Grate aus mehreren Wellen + Zufall je Punkt → keine glatte Wand
				hh = 0.35 + 0.35 * pow(absf(sin(a * 4.0 + ph[0])), 0.6) + 0.22 * pow(absf(sin(a * 9.0 + ph[1])), 1.5) + rng.randf_range(-0.06, 0.1)
			var dir := Vector3(cos(a), 0, sin(a))
			var top_h: float = ring[1] + ring[2] * clampf(hh, 0.05, 1.2)
			rows[0].append(dir * (r + 40.0) + Vector3(0, ring[1] - 30.0, 0))
			rows[1].append(dir * (r + rng.randf_range(-6.0, 14.0)) + Vector3(0, lerpf(ring[1], top_h, 0.45) + rng.randf_range(-4.0, 4.0), 0))
			rows[2].append(dir * (r + 22.0) + Vector3(0, top_h, 0))
		var cols: Array = [ring[4], ring[5], ring[6]]
		for k in 2:
			for i in n:
				var A: Vector3 = rows[k][i]; var B: Vector3 = rows[k + 1][i]; var C: Vector3 = rows[k + 1][i + 1]; var D: Vector3 = rows[k][i + 1]
				for q in [[A, cols[k]], [B, cols[k + 1]], [C, cols[k + 1]], [A, cols[k]], [C, cols[k + 1]], [D, cols[k]]]:
					st.set_color(q[1]); st.add_vertex(q[0])
		st.generate_normals()
		var mat := ShaderMaterial.new(); mat.shader = sh; mat.set_shader_parameter("amt", 0.5 if ring[3] == 0.0 else 0.32)
		var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.extra_cull_margin = 2000.0
		horizon.add_child(mi)

## Nichts schwebt (27.12.): Objekt so weit absenken, dass sein Fuß auf dem TIEFSTEN Block darunter steht
## (in höhere Blöcke sinkt es ein, das sieht man nicht als Fehler). Abstand zu h() bleibt erhalten.
var _foot_path := {}
func settle(t: Transform3D, path: String) -> Transform3D:
	if not vox: return t
	var fa: AABB
	if _foot_path.has(path): fa = _foot_path[path]
	else:
		fa = AABB(); var first := true
		for p in Models.parts(path):
			var m: Mesh = p[0]
			if m.get_aabb().position.y > 0.5: continue   # Krone usw.
			var f: AABB = (p[1] as Transform3D) * foot_aabb(m)
			fa = f if first else fa.merge(f); first = false
		_foot_path[path] = fa
	return settle_aabb(t, fa)

## Bodenhöhe für einen Knoten an Weltpunkt wp (Drehung ry): sein Fuß steht auf dem tiefsten Block darunter
func node_ground(n: Node3D, wp: Vector3, ry := 0.0) -> float:
	var hh := h(wp.x, wp.z)
	if not vox: return hh
	var fa := AABB(); var first := true; var y0 := INF
	var parts := []
	for m in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		var mi := m as MeshInstance3D
		if mi.mesh == null: continue
		var t := Transform3D.IDENTITY; var nd: Node = mi
		while nd != n and nd is Node3D: t = (nd as Node3D).transform * t; nd = nd.get_parent()
		var ab: AABB = t * mi.mesh.get_aabb()
		parts.append(ab); y0 = minf(y0, ab.position.y)
	for ab in parts:
		if ab.position.y > y0 + 0.3: continue
		fa = ab if first else fa.merge(ab); first = false
	if first: return hh
	var xf := Transform3D(Basis(Vector3.UP, ry).scaled(n.scale), wp)
	return settle_aabb(xf, fa).origin.y

## Jedes direkte Teil (z. B. Zaunfeld) einzeln auf den tiefsten Block darunter absenken; Knoten muss im Baum sein
func settle_parts(n: Node3D) -> void:
	if not vox or not n.is_inside_tree(): return
	for c in n.get_children():
		if not (c is Node3D) or c is CollisionObject3D or c is CollisionShape3D: continue
		var ms: Array = (c as Node3D).find_children("*", "MeshInstance3D", true, false) + ([c] if c is MeshInstance3D else [])
		var abs := []; var y0 := INF
		for m in ms:
			var mi := m as MeshInstance3D
			if mi.mesh == null: continue
			var ab: AABB = mi.global_transform * mi.mesh.get_aabb(); abs.append(ab); y0 = minf(y0, ab.position.y)
		if abs.is_empty(): continue
		var fa := AABB(); var first := true
		for ab in abs:
			if ab.position.y > y0 + 0.3: continue
			fa = ab if first else fa.merge(ab); first = false
		var g := ground_span(fa.position.x + 0.05, fa.position.z + 0.05, fa.end.x - 0.05, fa.end.z - 0.05)
		if y0 > g.x + 0.02: (c as Node3D).global_position.y -= y0 - g.x

## Ganzen Knoten absenken, bis sein Fuß auf dem tiefsten Block darunter steht (Teile bleiben zusammen)
## Außenteil eines Hauses (Bank, Fass, Holzstapel; Fuß = eigener Ursprung): auf den tiefsten Block darunter setzen.
## Über den Ursprung, weil die Netze im Würfelstil erst im Hintergrund entstehen (beim Aufstellen noch leer).
func settle_aussen(n: Node3D) -> bool:
	var hn := n.get_parent() as Node3D
	if hn != null and "w" in hn and "d" in hn:   # am Haus: ebenen Fleck entlang der Wand suchen, sonst weglassen (halb versunken oder schwebend sieht kaputt aus)
		var hb := hn.global_transform; var l0: Vector3 = hb.affine_inverse() * n.global_position; var hw := float(hn.w) * 0.5; var hd := float(hn.d) * 0.5
		var half := 0.42 if String(n.name).contains("Barrel") else 0.75
		var q := flacher_fleck(n.global_position, half, func(p: Vector3) -> bool:
			var l: Vector3 = hb.affine_inverse() * p
			var frei := absf(l.x) > hw + half * 0.55 or absf(l.z) > hd + half * 0.55   # nicht in der Wand
			return frei and not (l.z > hd and l.x < -hw + 1.9 + half) and Vector2(l.x - l0.x, l.z - l0.z).length() < 1.3)   # nie vor der Tür
		n.visible = q != Vector3.INF
		if q != Vector3.INF: n.global_position = q
		return true
	if settle_whole(n, true): return true   # Netze schon da (zusammengefasst): nach ihrer echten Grundfläche
	var p := n.global_position
	var g := ground_span(p.x - 0.8, p.z - 0.8, p.x + 0.8, p.z + 0.8)
	if p.y > g.x + 0.02 and g.x > WATER_H + 0.05:
		n.global_position.y = g.x; return true
	return false

func settle_whole(n: Node3D, force := false) -> bool:   # force: auch wenn es weit über dem Gelände hängt
	var abs2 := []; var y0 := INF
	for m in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.visible: continue
		var u: Node = mi; var bad := false
		while u != n and u != null:
			if String(u.name) == "Innen" or u is Skeleton3D: bad = true; break
			u = u.get_parent()
		if bad: continue
		var ab: AABB = mi.global_transform * mi.mesh.get_aabb(); abs2.append(ab); y0 = minf(y0, ab.position.y)
	for m in n.find_children("*", "MultiMeshInstance3D", true, false) + ([n] if n is MultiMeshInstance3D else []):   # zusammengefasste Teile (merge.gd)
		var mmi := m as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null: continue
		var mm := mmi.multimesh; var fa0: AABB = foot_aabb(mm.mesh)
		for i in mini(mm.instance_count, 200):
			var ab: AABB = mmi.global_transform * mm.get_instance_transform(i) * fa0
			if ab.size.y > 0.0: abs2.append(ab); y0 = minf(y0, ab.position.y)
	if abs2.is_empty(): return false
	var fa := AABB(); var first := true
	for ab in abs2:
		if ab.position.y > y0 + 0.3: continue
		fa = ab if first else fa.merge(ab); first = false
	if fa.size.x > 30.0 or fa.size.z > 30.0: return false
	var g := ground_span(fa.position.x + 0.05, fa.position.z + 0.05, fa.end.x - 0.05, fa.end.z - 0.05)
	if y0 > g.x + 0.02 and (force or y0 < g.y + 0.6) and y0 > WATER_H + 0.05:
		n.global_position.y -= y0 - g.x; return true
	return false

## Nach dem Weltaufbau: alle Bauwerke/Requisiten der Orte, Lager, Ereignisse, Geschichte auf den Boden setzen
func settle_world() -> void:
	if not vox: return
	var t0 := Time.get_ticks_msec(); var moved := 0
	for cont in [realm, caves, story, events, goblins, beute, harbor, diplomacy, roads]:
		if cont == null: continue
		for a in (cont as Node).get_children():
			if not (a is Node3D) or a is CharacterBody3D or a is MultiMeshInstance3D: continue
			if settle_whole(a): moved += 1
			for b in a.get_children():
				if not (b is Node3D) or b is CharacterBody3D or b is CollisionObject3D or b is MultiMeshInstance3D or b.has_meta("nah"): continue
				# Häuser nicht: Höhe stimmt schon (House.ground_top), der 3 m tiefe Sockel ist in der Ferne nur noch nicht geladen
				if not b.has_method("add_ramp") and settle_whole(b): moved += 1
				if b.has_method("add_ramp"):   # Haus: Bank, Fass, Kisten draußen stehen auf dem Gelände, nicht auf Bodenhöhe des Hauses
					for c in b.get_children():
						if c is Node3D and not (c is CollisionObject3D or c is MultiMeshInstance3D) and c.has_meta("aussen") and settle_aussen(c): moved += 1

	var vegs := {}
	for v in veg: vegs[v[0]] = true
	for mmi in find_children("*", "MultiMeshInstance3D", true, false):   # zusammengefasste Teile (merge.gd) überall, außer Wald/Pflanzen
		if vegs.has(mmi) or mmi.get_parent() == self or (imp and mmi.get_parent() == imp): continue
		moved += _settle_mm(mmi as MultiMeshInstance3D)
	print("BODEN: %d Teile abgesenkt (%d ms)" % [moved, Time.get_ticks_msec() - t0])

## Einzelne Teile einer MultiMesh (Zaunfelder, Pfähle, Steine) absenken – aber keins, auf dem etwas anderes aufliegt
func _settle_mm(mmi: MultiMeshInstance3D) -> int:
	var mm := mmi.multimesh
	if mm == null or mm.mesh == null or mm.mesh.get_aabb().position.y > 0.5: return 0
	var u: Node = mmi
	while u != null:
		if String(u.name) == "Innen": return 0
		u = u.get_parent()
	var fa0 := foot_aabb(mm.mesh); var full := mm.mesh.get_aabb()
	var gt := mmi.global_transform; var gi := gt.affine_inverse()
	var others := []   # Unterkanten aller Teile der Gruppe (auch Nachbar-MultiMeshes)
	for sib in mmi.get_parent().get_children():
		if sib is MultiMeshInstance3D and (sib as MultiMeshInstance3D).multimesh and (sib as MultiMeshInstance3D).multimesh.mesh:
			var m2 := (sib as MultiMeshInstance3D).multimesh
			for j in mini(m2.instance_count, 1500): others.append([sib, j, (sib as Node3D).global_transform * m2.get_instance_transform(j) * m2.mesh.get_aabb()])
	var n := 0
	for i in mini(mm.instance_count, 1500):
		var t := mm.get_instance_transform(i)
		if t.basis.get_scale().x < 0.01: continue
		var fw: AABB = gt * t * fa0
		if fw.size.x > 6.0 or fw.size.z > 6.0: continue
		var top: float = (gt * t * full).end.y
		var holds := false
		for o in others:
			if o[0] == mmi and o[1] == i: continue
			var ob: AABB = o[2]
			if absf(ob.position.x - fw.position.x) > 4.0 or absf(ob.position.z - fw.position.z) > 4.0: continue
			if ob.position.y > top - 0.15 and ob.position.y < top + 0.3 and ob.intersects(AABB(Vector3(fw.position.x, ob.position.y - 0.01, fw.position.z), Vector3(fw.size.x, 0.02, fw.size.z))): holds = true; break
		var g := ground_span(fw.position.x + 0.05, fw.position.z + 0.05, fw.end.x - 0.05, fw.end.z - 0.05)
		var y0 := fw.position.y
		# Fass/Kiste steht auf einer Stufe, weil ein Garten oder Feld nebenan den Boden nach dem Aufstellen geebnet hat: auf ebenen Fleck daneben statt halb in die Erde
		if not holds and maxf(fw.size.x, fw.size.z) < 1.2 and full.size.y > 0.4 and full.size.y < 1.4 and Moebel.hat(mm.mesh.resource_name):
			var mi := fw.get_center()
			if g.y - g.x > 0.05 and absf(g.y - y0) < 0.6:
				var q := flacher_fleck(Vector3(mi.x, 0, mi.z), maxf(fw.size.x, fw.size.z) * 0.5); var hin := gt * t
				if q == Vector3.INF: hin.basis = Basis.from_scale(Vector3.ONE * 0.001)
				else: hin.origin += Vector3(q.x - mi.x, q.y - y0, q.z - mi.z)
				mm.set_instance_transform(i, gi * hin); n += 1; continue
		if not (y0 > g.x + 0.02 and y0 < g.y + 0.6 and y0 > WATER_H + 0.05): continue
		var wt := gt * t
		if holds:   # trägt etwas (Pfosten unter Riegel): nicht verschieben, sondern nach unten bis auf den Block verlängern
			var tall := top - y0
			if tall < 1.5 * maxf(fw.size.x, fw.size.z) or tall < 0.5: continue
			var k := (top - g.x) / tall
			wt.basis = Basis.from_scale(Vector3(1, k, 1)) * wt.basis
			wt.origin.y = top - (top - wt.origin.y) * k
		else:
			wt.origin.y -= y0 - g.x
		mm.set_instance_transform(i, gi * wt); n += 1
	return n

func settle_aabb(t: Transform3D, fa: AABB) -> Transform3D:
	var w := t * fa   # Fuß in der Welt
	var g := ground_span(w.position.x + 0.05, w.position.z + 0.05, w.end.x - 0.05, w.end.z - 0.05)
	var hh := h(t.origin.x, t.origin.z)
	if g.x < hh: t.origin.y -= hh - g.x
	return t

## Höchster/niedrigster Block (Oberkante) unter einer Fläche (Welt-xz-Rechteck)
func ground_span(x0: float, z0: float, x1: float, z1: float) -> Vector2:
	var lo := INF; var hi := -INF
	var i0 := floori(x0 / VX); var i1 := floori(x1 / VX); var j0 := floori(z0 / VX); var j1 := floori(z1 / VX)
	if (i1 - i0) * (j1 - j0) > 400: return Vector2(h(x0, z0), h(x0, z0))
	for i in range(i0, i1 + 1):
		for j in range(j0, j1 + 1):
			var y := vq(i, j); lo = minf(lo, y); hi = maxf(hi, y)
	return Vector2(lo, hi)

## Nächster Fleck um p, auf dem ein Gegenstand (halbe Breite) ganz auf EINER Blockhöhe steht; INF = keiner in 1,25 m
func flacher_fleck(p: Vector3, half: float, erlaubt := Callable()) -> Vector3:
	for r in [0.0, 0.25, 0.5, 0.75, 1.0, 1.25]:
		for k in (12 if r > 0.0 else 1):
			var q: Vector3 = p + Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0)) * r
			var g := ground_span(q.x - half, q.z - half, q.x + half, q.z + half)
			if g.y - g.x > 0.05 or g.x < WATER_H + 0.05: continue
			if erlaubt.is_valid() and not erlaubt.call(q): continue
			return Vector3(q.x, g.x, q.z)
	return Vector3.INF

## Fuß eines Netzes: Kasten der Eckpunkte in den untersten 0,25 m (das, was den Boden berührt)
var _foot := {}
func foot_aabb(m: Mesh) -> AABB:
	if _foot.has(m): return _foot[m]
	var ab := m.get_aabb(); var y0 := ab.position.y
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
	for si in m.get_surface_count():
		var a := m.surface_get_arrays(si)
		for v in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			if v.y < y0 + 0.25:
				lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.z)); hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.z))
	var r := AABB(Vector3(lo.x, y0, lo.y), Vector3(hi.x - lo.x, 0.25, hi.y - lo.y)) if lo.x < INF else ab
	_foot[m] = r
	return r

## Würfelstil-Regel (27.12. Besitzer): nichts darf schweben. Prüft alle festen Netze nahe am Boden:
## schwebt ein Teil über einem tieferen Block (Unterkante > tiefste Blockoberkante darunter + 0,12 m)?
var _schwebe_last := []
func _schwebe_report() -> int:
	var bad := []
	var skip := func(n: Node) -> bool:
		var u: Node = n
		while u != null and u != self:
			if u == player or u == horizon or u is Skeleton3D or u is CharacterBody3D or u is CPUParticles3D or u is GPUParticles3D or String(u.name) in ["Innen", "Horizont", "WinterFX", "VoxShell"] or u.has_meta("fliegt"): return true
			u = u.get_parent()
		return terrain_tiles.any(func(t): return t[0] == n)
	var check := func(name: String, ab: AABB) -> void:   # ab = Fuß-Kasten (nur was unten aufsetzt)
		if ab.size.x > 40.0 or ab.size.z > 40.0: return
		var g := ground_span(ab.position.x + 0.05, ab.position.z + 0.05, ab.end.x - 0.05, ab.end.z - 0.05)
		var bottom := ab.position.y
		if bottom < g.y + 0.6 and bottom > g.x + 0.12 and bottom > WATER_H + 0.1: bad.append([bottom - g.x, name, Vector3i(ab.get_center()), ab.size])
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or skip.call(mi) or mi.mesh.get_aabb().position.y > 0.5: continue   # Teil sitzt oben an etwas (Dach, Krone)
		if mi.position.y + mi.mesh.get_aabb().position.y > 0.5 and mi.get_parent() is Node3D and mi.get_parent().get_child_count() > 1: continue   # Beschlag/Riegel an einem Teil, das selbst tiefer reicht
		check.call(String(mi.get_parent().get_parent().name) + "/" + String(mi.get_parent().name) + "/" + String(mi.name) + "[" + (mi.mesh.resource_name if mi.mesh.resource_name != "" else mi.mesh.get_class()) + "]", mi.global_transform * foot_aabb(mi.mesh))
	for n in find_children("*", "MultiMeshInstance3D", true, false):
		var mm := (n as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null or not (n as Node3D).is_visible_in_tree() or skip.call(n): continue
		if mm.mesh is QuadMesh or (n as GeometryInstance3D).material_override is ShaderMaterial and String((n as GeometryInstance3D).material_override.shader.resource_path).contains("impost"): continue   # Bildtafeln
		if mm.mesh.get_aabb().position.y > 0.5: continue   # Krone / oberes Teil
		var lab := foot_aabb(mm.mesh); var gt := (n as Node3D).global_transform
		for i in mini(mm.instance_count, 4000):
			var t := mm.get_instance_transform(i)
			if t.basis.get_scale().x < 0.01: continue
			check.call("MM:%s/%s[%s %d]" % [n.get_parent().name, n.name, (mm.mesh.resource_name if mm.mesh.resource_name != "" else mm.mesh.resource_path.get_file()).left(28), mm.mesh.get_faces().size() / 3], gt * t * lab)
	bad.sort_custom(func(a, b): return a[0] > b[0])
	_schwebe_last = bad.filter(func(b): return not String(b[1]).contains("Holz"))
	var by := {}
	for b in bad: by[b[1]] = by.get(b[1], 0) + 1
	print("SCHWEBT: %d Teile" % bad.size())
	for b in bad.slice(0, 25): print("SCHWEBT %.2f m  %s  bei %s  Fuß %s" % [b[0], b[1], b[2], b[3]])
	if OS.has_environment("KD_SCHWEBE_ALLE"):
		for b in bad: print("SCHWEBE-ALLE %.2f %s %s %s" % [b[0], b[1], b[2], b[3]])
	var ks := by.keys(); ks.sort_custom(func(a, b): return by[a] > by[b])
	for k in ks.slice(0, 15): print("SCHWEBT-ART %4d × %s" % [by[k], k])
	return bad.size()

## Messung: Netzgröße nach Herkunft (Eckpunkte × Instanzen), größte zuerst
func _mem_report() -> void:
	var by := {}
	var add := func(k: String, m: Mesh, inst: int) -> void:
		if m == null: return
		var vtx := 0
		for si in m.get_surface_count():
			var a := m.surface_get_arrays(si); vtx += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var e: Array = by.get(k, [0, 0, 0]); e[0] += vtx * inst; e[1] += 1; e[2] += vtx; by[k] = e
	for n in find_children("*", "MeshInstance3D", true, false):
		var k := String(n.get_parent().name).left(14) + "/" + String(n.name).left(12)
		if n.get_parent() == self: k = "main/" + String(n.name).left(12)
		if terrain_tiles.any(func(t): return t[0] == n): k = "GELAENDE"
		add.call(k, (n as MeshInstance3D).mesh, 1)
	for n in find_children("*", "MultiMeshInstance3D", true, false):
		var mm := (n as MultiMeshInstance3D).multimesh
		if mm and mm.mesh:
			var tri0 := 0
			for si in mm.mesh.get_surface_count():
				var aa := mm.mesh.surface_get_arrays(si); tri0 += (aa[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if aa[Mesh.ARRAY_INDEX] != null else (aa[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			add.call("MM:%s(%d)" % [String(n.get_parent().name).left(10), tri0 / 3], mm.mesh, mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count)
	var ks := by.keys(); ks.sort_custom(func(a, b): return by[a][0] > by[b][0])
	for k in ks.slice(0, 25): print("MEM %-32s Dreiecke %8d  Netze %5d  (größtes eigenes %d)" % [k, by[k][0] / 3, by[k][1], by[k][2] / 3])

var _hz_foot := -6.0
## Würfelstil: Horizont aus Blocksäulen – Berge mit Gras/Fels/Schnee in 4-m-Stufen, davor Waldkante aus gestuften Tannen-Silhouetten
func _build_horizon_vox(sh: Shader, far: float, ph: Array, rng: RandomNumberGenerator) -> void:
	for ring in [[far * 0.98, -6.0, 92.0, 0.0, 4.0, 4.5]]:   # nur Berge: die Waldkante wirkte als flache grüne Wand, echte Bäume füllen die Ferne
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var r: float = ring[0]; var step: float = ring[4]; var cw: float = ring[5]
		var n := int(TAU * r / cw)
		var hs := PackedFloat32Array(); hs.resize(n)
		for i in n:
			var a := float(i) / n * TAU
			var hh: float
			if ring[3] > 0.0: hh = 0.5 + 0.2 * sin(a * 5.0 + ph[3]) + 0.12 * sin(a * 23.0 + ph[1]) + 0.1 * sin(a * 61.0 + ph[2]) + rng.randf_range(-0.06, 0.1)   # geschlossene Waldkante
			else: hh = 0.35 + 0.35 * pow(absf(sin(a * 4.0 + ph[0])), 0.6) + 0.22 * pow(absf(sin(a * 9.0 + ph[1])), 1.5) + rng.randf_range(-0.04, 0.06)
			hs[i] = ring[1] + snappedf(ring[2] * clampf(hh, 0.05, 1.2), step)
		var base: float = ring[1] - 30.0
		var colf := func(y: float, top: float) -> Color:   # Farbe nach Höhe (Berge) bzw. Tannengrün (Wald)
			if ring[3] > 0.0: return Color(0.14, 0.27, 0.16).lerp(Color(0.2, 0.36, 0.2), clampf((y - ring[1]) / 18.0, 0.0, 1.0))
			var t: float = (y - float(ring[1])) / float(ring[2])
			if t > 0.78 and y >= top - step * 1.01: return Color(0.9, 0.92, 0.95)
			if t > 0.5: return Color(0.5, 0.5, 0.52).lerp(Color(0.6, 0.6, 0.62), fposmod(y * 0.37, 1.0) * 0.4)
			return Color(0.3, 0.44, 0.24).lerp(Color(0.38, 0.5, 0.28), fposmod(y * 0.53, 1.0) * 0.5)
		for i in n:
			var a0 := float(i) / n * TAU; var a1 := float(i + 1) / n * TAU
			var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
			var top: float = hs[i]
			var f0 := d0 * r; var f1 := d1 * r; var b0 := d0 * (r + 40.0); var b1 := d1 * (r + 40.0)
			var y := base
			while y < top:   # Vorderseite stufenweise (je Stufe eigene Farbe → Schichten sichtbar)
				var y2 := minf(y + step, top)
				var c: Color = colf.call(y2, top)
				for q in [f0 + Vector3(0, y, 0), f0 + Vector3(0, y2, 0), f1 + Vector3(0, y2, 0), f0 + Vector3(0, y, 0), f1 + Vector3(0, y2, 0), f1 + Vector3(0, y, 0)]:
					st.set_color(c * 0.82); st.add_vertex(q)
				y = y2
			var ct: Color = colf.call(top, top)
			for q in [f0 + Vector3(0, top, 0), b0 + Vector3(0, top, 0), b1 + Vector3(0, top, 0), f0 + Vector3(0, top, 0), b1 + Vector3(0, top, 0), f1 + Vector3(0, top, 0)]:
				st.set_color(ct); st.add_vertex(q)
			for sd in [[i - 1, f0, b0, -1], [i + 1, f1, b1, 1]]:   # Seitenwände zum niedrigeren Nachbarn
				var nh: float = hs[posmod(sd[0], n)]
				if nh >= top: continue
				var fa: Vector3 = sd[1]; var ba: Vector3 = sd[2]
				var cs: Color = colf.call(top, top) * 0.7
				for q in [fa + Vector3(0, nh, 0), ba + Vector3(0, nh, 0), ba + Vector3(0, top, 0), fa + Vector3(0, nh, 0), ba + Vector3(0, top, 0), fa + Vector3(0, top, 0)]:
					st.set_color(cs); st.add_vertex(q)
		st.generate_normals()
		var mat := ShaderMaterial.new(); mat.shader = sh; mat.set_shader_parameter("amt", 0.24 if ring[3] == 0.0 else 0.14); mat.set_shader_parameter("foot", -6.0)   # von oben hebt _process den Fuß an (sonst glatter grüner Streifen hinter dem Weltrand)
		var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.extra_cull_margin = 2000.0
		horizon.add_child(mi)

# ---------- Gelände ----------
func _build_terrain() -> void:
	var n := int(SIZE / RES) + 1
	var half := SIZE * 0.5
	_vq.clear()
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/vox_ground.gdshader" if vox else "res://shaders/terrain.gdshader"); terrain_mat = m
	# Nur die gebrauchten Texturen einbauen: WebGL/iPad-Browser erlauben 16 je Shader – mit allen 19 blieb der Boden unsichtbar
	var lite := OS.has_feature("web") or OS.get_environment("LITE") == "1"
	if (paint_ground or lite) and not vox:
		var sh := Shader.new()
		sh.code = m.shader.code.replace("shader_type spatial;", "shader_type spatial;" + ("\n#define PAINT" if paint_ground else "") + ("\n#define LITE" if lite else ""))
		m.shader = sh
	if not paint_ground and not vox:
		for k in ["grass", "dirt", "rock"]:
			m.set_shader_parameter(k + "_d", load("res://tex/%s_d.jpg" % k))
			m.set_shader_parameter(k + "_n", load("res://tex/%s_n.jpg" % k))
	m.set_shader_parameter("patch_noise", patch_tex); m.set_shader_parameter("water_h", WATER_H); m.set_shader_parameter("detail", 0.0 if comic else 1.0)
	if paint_ground and not vox:
		m.set_shader_parameter("paint", 1.0)
		for k in [["pg", "grass"], ["pm", "meadow"], ["pd", "dirt"], ["pp", "path"], ["pr", "rock"]]:
			m.set_shader_parameter(k[0] + "_d", load("res://tex/p_%s_d.jpg" % k[1]))
			if not lite: m.set_shader_parameter(k[0] + "_n", load("res://tex/p_%s_n.jpg" % k[1]))
	if vox: Biome.boden(m, SIZE)
	# Gelände in 32-m-Kacheln mit 3 Detailstufen (1 m / 2 m / 4 m) und Schürzen gegen Lücken.
	# Nur sichtbare Kacheln werden gezeichnet, ferne grob – wie Terrain-LOD in Open-World-Spielen.
	var tc := 32.0
	var cnt := int(SIZE / tc)
	terrain_tiles.clear()
	# Grobe Stufe (4 m) überall; feine Stufen (1 m / 2 m) entstehen erst in deiner Nähe und verschwinden wieder,
	# wenn du weit weg bist → Speicher hängt nicht mehr von der Kartengröße ab (große Welten aufs iPad).
	_tfine.clear(); _tmittel.clear(); _tauf.clear(); _tfern.clear()
	var netze := []
	if vox:   # Raster und Fernkacheln auf allen Prozessorkernen; danach wird _vq nur noch gelesen
		var rand := ceili(half / 32.0) + 1; var br := rand * 2; var felder := []; felder.resize(br * br)
		_auf_kernen(br * br, func(i: int) -> void:
			var a := PackedFloat32Array(); a.resize(4096)
			var bx := (i % br - rand) * 64; var bz := (i / br - rand) * 64
			for j in 64:
				for k in 64: a[j * 64 + k] = _vq_roh(bx + k, bz + j)
			felder[i] = a)
		for i in br * br: _vq[Vector2i(i % br - rand, i / br - rand)] = felder[i]
		var cb := cnt / 2; netze.resize(cb * cb)   # ganz fern: 4-m-Blöcke, je 2×2 Kacheln ein Netz (Leistung: ein Viertel der Zeichenaufrufe)
		_auf_kernen(cb * cb, func(i: int) -> void: netze[i] = _vox_block(-half + (i % cb + 0.5) * 64.0, -half + (i / cb + 0.5) * 64.0, 3))
		for i in cb * cb: _tfern[Vector2i(i % cb, i / cb)] = _terrain_add(-half + (i % cb + 0.5) * 64.0, -half + (i / cb + 0.5) * 64.0, 3, netze[i], true)
	else:
		for tj in cnt:
			for ti in cnt: _terrain_add(-half + (ti + 0.5) * tc, -half + (tj + 0.5) * tc, 2)
	_terrain_ranges()
	_terrain_stream(true)
	# Kollision
	if vox: _koll.clear(); return   # Würfelgelände: Kollision nur um den Spieler (_koll_stream)
	var hs := HeightMapShape3D.new(); hs.map_width = n; hs.map_depth = n; _hshape = hs
	var data := PackedFloat32Array(); data.resize(n * n)
	for j in n:
		for i in n:
			data[j * n + i] = h(-half + i * RES, -half + j * RES)
	hs.map_data = data
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); cs.shape = hs; sb.add_child(cs); add_child(sb)

## Kollision des Würfelgeländes: 32-m-Kacheln nur um den Spieler (nur er stößt am Boden an, alle anderen fragen h())
var _koll := {}   # Kachel → StaticBody3D
var _koll_k := Vector2i(99999, 0)
var _koll_baum := {}   # Kachel → StaticBody3D mit den Baumstämmen
func _physics_process(_dt: float) -> void:   # läuft vor dem Spieler → nach Schnellreise ist der Boden schon da
	if player: _koll_stream(player.global_position)

func _koll_stream(p: Vector3) -> void:
	var k := Vector2i(floori(p.x / 32.0), floori(p.z / 32.0))
	if k == _koll_k: return
	_koll_k = k
	for q: Vector2i in _koll.keys():
		if maxi(absi(q.x - k.x), absi(q.y - k.y)) > 3: _koll[q].queue_free(); _koll.erase(q)
	for q: Vector2i in _koll_baum.keys():
		if maxi(absi(q.x - k.x), absi(q.y - k.y)) > 3: _koll_baum[q].queue_free(); _koll_baum.erase(q)
	var rand := ceili(SIZE / 64.0)
	for dj in range(-2, 3):
		for di in range(-2, 3):
			var q := k + Vector2i(di, dj)
			if not _koll_baum.has(q) and not _tree_grid.is_empty(): _koll_baum[q] = _stamm_koerper(q); add_child(_koll_baum[q])
			if not vox or _koll.has(q) or q.x < -rand or q.y < -rand or q.x >= rand or q.y >= rand: continue
			var hv := HeightMapShape3D.new(); hv.map_width = 66; hv.map_depth = 66   # Punkte auf den Blockmitten, je zwei Reihen in die Nachbarkachel
			var cs := CollisionShape3D.new(); cs.shape = hv; cs.scale = Vector3(VX, 1.0, VX)
			var sb := StaticBody3D.new(); sb.add_child(cs); sb.position = Vector3(q.x * 32.0 + 16.5, 0, q.y * 32.0 + 16.5)
			_koll[q] = sb; _koll_daten(q); add_child(sb)

func _koll_daten(q: Vector2i) -> void:
	var d := PackedFloat32Array(); d.resize(66 * 66)
	for j in 66:
		for i in 66: d[j * 66 + i] = vq(q.x * 64 + i, q.y * 64 + j)
	(_koll[q].get_child(0) as CollisionShape3D).shape.map_data = d

var terrain_tiles: Array = []
var _tfine := {}          # Vector2i Kachel → [LOD0-Knoten, LOD1-Knoten]
var _tstream_t := 0.0
func _auf_kernen(n: int, f: Callable) -> void:
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(f, n, -1, true))

## 2×2 Kacheln (64 m) als ein Netz für die Ferne; felder wie bei _vox_tile (dann auch im Hintergrund-Faden)
func _vox_block(bx: float, bz: float, li: int, felder := {}) -> ArrayMesh:
	var vs := PackedVector3Array(); var ns := PackedVector3Array(); var cs := PackedColorArray(); var u2 := PackedVector2Array(); var ix := PackedInt32Array()
	for o in [Vector2(-16, -16), Vector2(16, -16), Vector2(-16, 16), Vector2(16, 16)]:
		var a: Array = _vox_tile(bx + o.x, bz + o.y, li, felder, true)
		if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty(): continue
		var b0 := vs.size(); var off := Vector3(o.x, 0, o.y)
		for v: Vector3 in a[Mesh.ARRAY_VERTEX]: vs.append(v + off)
		ns.append_array(a[Mesh.ARRAY_NORMAL]); cs.append_array(a[Mesh.ARRAY_COLOR]); u2.append_array(a[Mesh.ARRAY_TEX_UV2])
		if a[Mesh.ARRAY_INDEX] != null and not (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			for q: int in a[Mesh.ARRAY_INDEX]: ix.append(q + b0)
		else:
			for q in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(): ix.append(q + b0)
	var am := ArrayMesh.new()
	if vs.is_empty(): return am
	var out := []; out.resize(Mesh.ARRAY_MAX); out[Mesh.ARRAY_VERTEX] = vs; out[Mesh.ARRAY_NORMAL] = ns; out[Mesh.ARRAY_COLOR] = cs; out[Mesh.ARRAY_TEX_UV2] = u2; out[Mesh.ARRAY_INDEX] = ix
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return am

var _tfern := {}   # 64-m-Block → Knoten Stufe 3 (immer da)
func _terrain_add(cx: float, cz: float, li: int, netz: Mesh = null, blk := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = netz if netz else (_vox_block(cx, cz, li) if blk else _vox_tile(cx, cz, li)) if vox else _terrain_tile(cx, cz, 32.0, [1.0, 2.0, 4.0][li])
	mi.material_override = terrain_mat
	if vox: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.position = Vector3(cx, 0, cz)
	if not vox or li > 0: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # Würfelkanten werfen nah Schatten (Stufen lesbar)
	terrain_tiles.append([mi, li, blk])
	add_child(mi)
	return mi

## Geländekacheln um den Spieler nachladen und ferne freigeben. Stufe 0/1 (nah) und 2 (bis MITTEL) entstehen im
## Hintergrund-Faden aus kopierten Höhen; bis sie da sind, zeigt die gröbere Stufe das Land (nie ein Loch).
const MITTEL := 340.0
var _tmittel := {}   # Kachel → [Knoten Stufe 2]
var _tauf := {}      # laufend: [Kachel, fein?] → {task, netze, ver}
var _tver := 0       # steigt, wenn Boden geebnet wird: ältere Ergebnisse verwerfen
func _tkachel(k: Vector2i) -> Vector2: return Vector2(-SIZE * 0.5 + (k.x + 0.5) * 32.0, -SIZE * 0.5 + (k.y + 0.5) * 32.0)
func _tblock(b: Vector2i) -> Vector2: return Vector2(-SIZE * 0.5 + (b.x + 0.5) * 64.0, -SIZE * 0.5 + (b.y + 0.5) * 64.0)
## fein: Kachel k (32 m) mit Stufe 0 und 1; sonst Block k (64 m) mit Stufe 2
func _tstart(k: Vector2i, fein: bool) -> void:
	var m := _tkachel(k) if fein else _tblock(k); var fl := {}; var rr := 1 if fein else 2
	for dj in range(-rr, rr + 1):
		for di in range(-rr, rr + 1):
			var q := Vector2i(floori(m.x / 32.0) + di, floori(m.y / 32.0) + dj); fl[q] = _vq_tile(q.x, q.y)
	var a := {"netze": [], "ver": _tver}
	a["task"] = WorkerThreadPool.add_task(func() -> void:
		if fein:
			for li in [0, 1]: a["netze"].append(_vox_tile(m.x, m.y, li, fl))
		else: a["netze"].append(_vox_block(m.x, m.y, 2, fl)))
	_tauf[[k, fein]] = a
func _tfertig(e: Array) -> bool:
	var a: Dictionary = _tauf[e]; WorkerThreadPool.wait_for_task_completion(a["task"]); _tauf.erase(e)
	if a["ver"] != _tver: return false
	var m := _tkachel(e[0]) if e[1] else _tblock(e[0]); var kn := []
	for i in a["netze"].size(): kn.append(_terrain_add(m.x, m.y, i if e[1] else 2, a["netze"][i], not e[1]))
	(_tfine if e[1] else _tmittel)[e[0]] = kn
	return true

func _terrain_stream(all := false) -> void:
	if player == null and not all: return
	var c: Vector3 = (get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() else Vector3.ZERO) if player == null else player.global_position
	var c2 := Vector2(c.x, c.z)
	var r: Array = [[55.0, 110.0], [70.0, 150.0], [90.0, 190.0], [110.0, 230.0]][quality]
	var keep: float = float(r[1]) + 64.0   # alle vier Kacheln eines Blocks müssen fein da sein, bevor der Block weicht (Block-Mitte r1 + 23)
	var made := false
	for e in _tauf.keys():
		if WorkerThreadPool.is_task_completed(_tauf[e]["task"]): made = _tfertig(e) or made
	var mitte := Vector2i(floori((c.x + SIZE * 0.5) / 32.0), floori((c.z + SIZE * 0.5) / 32.0))
	var weit: float = MITTEL + 24.0 if vox else 0.0
	var rad := int(ceil(maxf(keep, weit) / 32.0)) + 1; var cnt := int(SIZE / 32.0)
	var will := []
	for dj in range(-rad, rad + 1):
		for di in range(-rad, rad + 1):
			var k := mitte + Vector2i(di, dj)
			if k.x < 0 or k.y < 0 or k.x >= cnt or k.y >= cnt: continue
			var d := _tkachel(k).distance_to(c2)
			if d <= keep - 16.0 and not _tfine.has(k) and not _tauf.has([k, true]): will.append([d, k, true])
			if not vox or k.x % 2 or k.y % 2: continue
			var b := Vector2i(k.x / 2, k.y / 2); var db := _tblock(b).distance_to(c2)
			if db <= weit and not _tmittel.has(b) and not _tauf.has([b, false]): will.append([db + 60.0, b, false])
	will.sort_custom(func(a, b): return a[0] < b[0])
	for w in will:
		if not vox:   # altes, glattes Gelände: wie bisher direkt
			var m := _tkachel(w[1]); _tfine[w[1]] = [_terrain_add(m.x, m.y, 0), _terrain_add(m.x, m.y, 1)]; made = true
			if not all: break
		elif all or _tauf.size() < 4 or w[0] < 30.0: _tstart(w[1], w[2])
	for e in _tauf.keys():   # Weltaufbau und Schnellreise: was direkt um den Spieler liegt, muss sofort stimmen
		if all or (e[1] and _tkachel(e[0]).distance_to(c2) < 30.0): made = _tfertig(e) or made
	for paar in [[_tfine, keep + 64.0], [_tmittel, weit + 64.0]]:
		for k: Vector2i in paar[0].keys():
			if (_tkachel(k) if paar[0] == _tfine else _tblock(k)).distance_to(c2) <= paar[1]: continue
			for mi in paar[0][k]:
				for i in terrain_tiles.size():
					if terrain_tiles[i][0] == mi: terrain_tiles.remove_at(i); break
				_tloesen(mi); (mi as Node).queue_free()
			paar[0].erase(k); made = true
	if made: _terrain_ranges()

## Vor dem Freigeben vom Block lösen: Godot 4.5 lässt gelöschte Kinder sonst in dessen Liste stehen → Zugriff auf gelöschten Speicher, Absturz beim nächsten Ebnen
func _tloesen(mi: MeshInstance3D) -> void:
	mi.visibility_parent = NodePath(); RenderingServer.instance_set_visibility_parent(mi.get_instance(), RID())
var _hshape: HeightMapShape3D
var _himg: Image
var _htex: ImageTexture
var water_mesh: PlaneMesh
## Detailstufen-Grenzen je Grafikstufe
func _terrain_ranges() -> void:
	var r: Array = [[55.0, 110.0], [70.0, 150.0], [90.0, 190.0], [110.0, 230.0]][quality]
	if not vox:
		for e in terrain_tiles:
			var mi: MeshInstance3D = e[0]
			match int(e[1]):
				0: mi.visibility_range_begin = 0.0; mi.visibility_range_end = r[0]
				1: mi.visibility_range_begin = r[0]; mi.visibility_range_end = r[1]
				_:
					var key := Vector2i(floori((mi.position.x + SIZE * 0.5) / 32.0), floori((mi.position.z + SIZE * 0.5) / 32.0))
					mi.visibility_range_begin = r[1] if _tfine.has(key) else 0.0; mi.visibility_range_end = 0.0
		return
	# Würfelgelände als Detailstufen-Baum (wie HLOD): Fern-Block (Stufe 3, 64 m) → Mittel-Block (Stufe 2, 64 m) → feine Kacheln (Stufe 1/0, 32 m).
	# Ein Kind ist nur sichtbar, solange sein Elternteil wegen der Nähe ausgeblendet ist (visibility_parent) → nie Loch, nie doppelt.
	var nahb := float(r[1]) + 23.0   # Block-Mitte: so weit wie die fernste Kachel-Mitte darin bei r1
	for b: Vector2i in _tfern:
		var fb: MeshInstance3D = _tfern[b]; var alle := true
		for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]: if not _tfine.has(b * 2 + o): alle = false
		var mb: MeshInstance3D = _tmittel[b][0] if _tmittel.has(b) else null
		fb.visibility_range_end = 0.0
		if mb:
			fb.visibility_range_begin = MITTEL
			mb.visibility_parent = mb.get_path_to(fb); mb.visibility_range_end = 0.0; mb.visibility_range_begin = nahb if alle else 0.0
		else: fb.visibility_range_begin = nahb if alle else 0.0
		var dad: MeshInstance3D = mb if mb else fb
		for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			for mi in _tfine.get(b * 2 + o, []):
				(mi as MeshInstance3D).visibility_parent = (mi as Node).get_path_to(dad)
	for e in terrain_tiles:
		match int(e[1]):
			0: (e[0] as MeshInstance3D).visibility_range_begin = 0.0; (e[0] as MeshInstance3D).visibility_range_end = r[0]
			1: (e[0] as MeshInstance3D).visibility_range_begin = r[0]; (e[0] as MeshInstance3D).visibility_range_end = 0.0

## Höhe der gröberen Geländestufe (Rasterweite step) – gleiche Dreiecke wie _terrain_tile
func h_lod(x: float, z: float, step: float) -> float:
	var gx := (x + SIZE * 0.5) / step; var gz := (z + SIZE * 0.5) / step
	var x0 := floorf(gx) * step - SIZE * 0.5; var z0 := floorf(gz) * step - SIZE * 0.5
	var fx := gx - floorf(gx); var fz := gz - floorf(gz)
	var b := h(x0 + step, z0); var c := h(x0, z0 + step)
	if fx + fz <= 1.0:
		var a := h(x0, z0)
		return a + (b - a) * fx + (c - a) * fz
	var d := h(x0 + step, z0 + step)
	return d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)

func _terrain_normal(x: float, z: float) -> Vector3:
	return Vector3(h(x - 0.5, z) - h(x + 0.5, z), 1.0, h(x, z - 0.5) - h(x, z + 0.5)).normalized()

## Würfel-Kachel 32 m: Stufe 0 = 0,5-m-Blöcke, 1 = 1 m, 2 = 2 m. Oberseiten gierig zu Rechtecken zusammengefasst,
## Seitenwände nur wo der Nachbar tiefer liegt. UV2: x = oben Absturz zum tiefsten Nachbarn, an Seiten echte Stufenhöhe (Blöcke); y = Tiefe unter der Kante.
func _vox_tile(cx: float, cz: float, li: int, felder := {}, roh := false) -> Variant:   # roh: nur die Felder (für _vox_block, ohne Rückfrage beim RenderingServer → im Faden sicher)   # felder = Höhenkacheln als Kopie, dann auch im Hintergrund-Faden erlaubt
	var cs: float = VX * (1 << li)
	var k := int(32.0 / cs)
	var x0 := cx - 16.0; var z0 := cz - 16.0
	var m := int(cs / VX)
	var hb := func(i: int, j: int) -> float:   # Blockhöhe der groben Zelle (i, j) relativ zur Kachel, auch außerhalb
		var ix := floori((x0 + (i + 0.5) * cs) / VX); var iz := floori((z0 + (j + 0.5) * cs) / VX)
		if not felder.is_empty():
			var tk := Vector2i(floori(ix / 64.0), floori(iz / 64.0))
			return (felder[tk] as PackedFloat32Array)[(iz - tk.y * 64) * 64 + (ix - tk.x * 64)]
		return _vq_roh(ix, iz) if li >= 2 and not _vq.has(Vector2i(floori(ix / 64.0), floori(iz / 64.0))) else vq(ix, iz)
	var H := PackedFloat32Array(); H.resize((k + 2) * (k + 2))
	for j in range(-1, k + 1):
		for i in range(-1, k + 1): H[(j + 1) * (k + 2) + i + 1] = hb.call(i, j)
	var at := func(i: int, j: int) -> float: return H[(j + 1) * (k + 2) + i + 1]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var W := Color.WHITE
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, u2: Vector2, u2b: Vector2, ao := [W, W, W, W]) -> void:
		st.set_normal(n)
		var order := [0, 1, 2, 0, 2, 3] if ao[0].r + ao[2].r >= ao[1].r + ao[3].r else [1, 2, 3, 1, 3, 0]   # Diagonale nach AO
		var pts := [a, b, c, d]; var uvs := [u2, u2, u2b, u2b]
		for q in order:
			st.set_color(ao[q]); st.set_uv2(uvs[q]); st.add_vertex(pts[q])
	# Oberseiten: gierig zusammenfassen (gleiche Höhe, gleicher Absturz-Typ)
	var drop := PackedFloat32Array(); drop.resize(k * k)
	for j in k:
		for i in k:
			var y: float = at.call(i, j)
			drop[j * k + i] = minf(4.0, (y - minf(minf(at.call(i - 1, j), at.call(i + 1, j)), minf(at.call(i, j - 1), at.call(i, j + 1)))) / VX)
	var used := PackedByteArray(); used.resize(k * k)
	# Zellen am Fuß einer Stufe bekommen Ecken-AO (Schatten in der Kehle) und werden einzeln gebaut
	var occ := PackedByteArray(); occ.resize(k * k)
	for j in k:
		for i in k:
			var y: float = at.call(i, j)
			for e in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
				if at.call(i + e.x, j + e.y) > y: occ[j * k + i] = 1; break
	var AOV := [1.0, 0.8, 0.66, 0.54]
	for j in k:
		for i in k:
			if used[j * k + i]: continue
			var y: float = at.call(i, j); var dr := minf(drop[j * k + i], 3.0)
			if occ[j * k + i]:
				used[j * k + i] = 1
				var aoc := []
				for cs2 in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
					var s1: bool = at.call(i + cs2.x, j) > y; var s2: bool = at.call(i, j + cs2.y) > y; var cc: bool = at.call(i + cs2.x, j + cs2.y) > y
					var lv: float = AOV[3 if (s1 and s2) else int(s1) + int(s2) + int(cc)]
					aoc.append(Color(lv, lv, lv))
				var ax0 := i * cs - 16.0; var az0 := j * cs - 16.0
				quad.call(Vector3(ax0, y, az0), Vector3(ax0 + cs, y, az0), Vector3(ax0 + cs, y, az0 + cs), Vector3(ax0, y, az0 + cs), Vector3.UP, Vector2(dr, 0.0), Vector2(dr, 0.0), aoc)
				continue
			var w := 1
			while i + w < k and not used[j * k + i + w] and not occ[j * k + i + w] and at.call(i + w, j) == y and minf(drop[j * k + i + w], 3.0) == dr: w += 1
			var hh := 1; var ok := true
			while j + hh < k and ok:
				for q in w:
					if used[(j + hh) * k + i + q] or occ[(j + hh) * k + i + q] or at.call(i + q, j + hh) != y or minf(drop[(j + hh) * k + i + q], 3.0) != dr: ok = false; break
				if ok: hh += 1
			for b in hh:
				for q in w: used[(j + b) * k + i + q] = 1
			var ax := i * cs - 16.0; var az := j * cs - 16.0; var bx := (i + w) * cs - 16.0; var bz := (j + hh) * cs - 16.0
			quad.call(Vector3(ax, y, az), Vector3(bx, y, az), Vector3(bx, y, bz), Vector3(ax, y, bz), Vector3.UP, Vector2(dr, 0.0), Vector2(dr, 0.0))
	# Seitenwände (an den Kachelrändern zusätzlich 1,5 m tiefer als Schürze gegen Lücken zwischen Detailstufen)
	for j in k:
		for i in k:
			var y: float = at.call(i, j)
			var ax := i * cs - 16.0; var az := j * cs - 16.0; var bx := ax + cs; var bz := az + cs
			for d in 4:
				var ni: int = i + [1, -1, 0, 0][d]; var nj: int = j + [0, 0, 1, -1][d]
				var ny: float = at.call(ni, nj)
				var edge := ni < 0 or nj < 0 or ni >= k or nj >= k
				var rd := maxf(0.0, y - ny) / VX   # echte Stufenhöhe (ohne Schürze) für die Farbe
				if edge: ny = minf(ny, y) - 1.5
				if ny >= y: continue
				var dep := (y - ny) / VX
				match d:
					0: quad.call(Vector3(bx, y, bz), Vector3(bx, y, az), Vector3(bx, ny, az), Vector3(bx, ny, bz), Vector3.RIGHT, Vector2(rd, 0), Vector2(rd, dep))
					1: quad.call(Vector3(ax, y, az), Vector3(ax, y, bz), Vector3(ax, ny, bz), Vector3(ax, ny, az), Vector3.LEFT, Vector2(rd, 0), Vector2(rd, dep))
					2: quad.call(Vector3(ax, y, bz), Vector3(bx, y, bz), Vector3(bx, ny, bz), Vector3(ax, ny, bz), Vector3.BACK, Vector2(rd, 0), Vector2(rd, dep))
					3: quad.call(Vector3(bx, y, az), Vector3(ax, y, az), Vector3(ax, ny, az), Vector3(bx, ny, az), Vector3.FORWARD, Vector2(rd, 0), Vector2(rd, dep))
	if roh: return st.commit_to_arrays()
	return st.commit()

func _terrain_tile(cx: float, cz: float, tc: float, step: float) -> ArrayMesh:
	var k := int(tc / step) + 1
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := cx - tc * 0.5; var z0 := cz - tc * 0.5
	for j in k:
		for i in k:
			var x := x0 + i * step; var z := z0 + j * step
			st.set_uv(Vector2(x, z) / 3.0); st.set_normal(_terrain_normal(x, z))
			st.add_vertex(Vector3(x - cx, h(x, z), z - cz))
	for j in k - 1:
		for i in k - 1:
			var a := j * k + i
			st.add_index(a); st.add_index(a + 1); st.add_index(a + k)
			st.add_index(a + 1); st.add_index(a + k + 1); st.add_index(a + k)
	# Schürze: Rand 1,5 m nach unten → keine Lücken zwischen Kacheln verschiedener Stufen
	var base := k * k
	var edge := []
	for i in k: edge.append(i)
	for j in range(1, k): edge.append(j * k + k - 1)
	for i in range(k - 2, -1, -1): edge.append((k - 1) * k + i)
	for j in range(k - 2, 0, -1): edge.append(j * k)
	edge.append(0)
	for e in edge.size():
		var i: int = edge[e] % k; var j: int = edge[e] / k
		var x := x0 + i * step; var z := z0 + j * step
		st.set_uv(Vector2(x, z) / 3.0); st.set_normal(_terrain_normal(x, z))
		st.add_vertex(Vector3(x - cx, h(x, z) - 1.5, z - cz))
	for e in edge.size() - 1:
		var a: int = edge[e]; var b: int = edge[e + 1]; var c := base + e; var d := base + e + 1
		st.add_index(a); st.add_index(c); st.add_index(b)
		st.add_index(b); st.add_index(c); st.add_index(d)
		st.add_index(a); st.add_index(b); st.add_index(c)
		st.add_index(b); st.add_index(d); st.add_index(c)
	st.generate_tangents()
	return st.commit()

func _build_water() -> void:
	var mi := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(SIZE, SIZE); pm.subdivide_width = 160; pm.subdivide_depth = 160
	water_mesh = pm
	mi.mesh = pm; mi.position.y = WATER_H
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/water.gdshader"); m.set_shader_parameter("ice_r", SIZE * 0.46)
	m.set_shader_parameter("wave_noise", _noise_tex(0.02, 3, true)); mi.material_override = m; water_mat = m
	add_child(mi)

# ---------- Pflanzen & Steine ----------
func _grassy(x: float, z: float) -> bool:
	var y := h(x, z)
	if y < WATER_H + 0.6: return false
	var nx := h(x + 1, z) - h(x - 1, z); var nz := h(x, z + 1) - h(x, z - 1)
	return abs(nx) + abs(nz) < 1.1

func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new(); rng.seed = 5 + world_seed
	for b in 7:
		var a := rng.randf() * TAU; var r := rng.randf() * 0.12
		var o := Vector3(cos(a) * r, 0, sin(a) * r); var hh := rng.randf_range(0.3, 0.6); var w := 0.045
		var d := Vector3(cos(a + 1.57), 0, sin(a + 1.57)) * w; var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.15)
		st.set_color(Color(rng.randf(), 0, 0))
		st.add_vertex(o - d); st.add_vertex(o + d); st.add_vertex(o + lean + Vector3(0, hh, 0))
	return st.commit()

func _blob_crown(rng: RandomNumberGenerator, tall := 1.0) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cnt := rng.randi_range(5, 8)
	for k in cnt:
		var sm := SphereMesh.new(); sm.radial_segments = 12; sm.rings = 8
		var r := rng.randf_range(0.9, 1.6) * (1.0 - float(k) / cnt * 0.35); sm.radius = r; sm.height = r * 1.75
		var ang := rng.randf() * TAU; var rad := rng.randf_range(0.3, 1.3) * (1.0 - float(k) / cnt * 0.5)
		var off := Vector3(cos(ang) * rad, 3.0 + float(k) / cnt * 3.2 * tall + rng.randf_range(-0.3, 0.3), sin(ang) * rad)
		var arr := sm.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]; var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in idx:
			st.set_normal(nn[i]); st.add_vertex(v[i] + off)
	return st.commit()

func _pine_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 4:
		var cm := CylinderMesh.new(); cm.top_radius = 0.0; cm.bottom_radius = 2.0 - k * 0.38; cm.height = 2.6 - k * 0.2; cm.radial_segments = 10; cm.rings = 1
		var arr := cm.get_mesh_arrays(); var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]; var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in idx:
			st.set_normal(nn[i]); st.add_vertex(v[i] + Vector3(0, 2.6 + k * 1.35, 0))
	return st.commit()

func _rock_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	var sm := SphereMesh.new(); sm.radial_segments = 10; sm.rings = 6
	var arr := sm.get_mesh_arrays(); var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var sc := Vector3(rng.randf_range(0.8, 1.4), rng.randf_range(0.5, 0.8), rng.randf_range(0.8, 1.3))
	var nz := FastNoiseLite.new(); nz.seed = rng.randi(); nz.frequency = 1.2
	for i in v.size():
		v[i] = v[i] * sc * (1.0 + nz.get_noise_3dv(v[i] * 2.0) * 0.25)
	arr[Mesh.ARRAY_VERTEX] = v
	var st := SurfaceTool.new(); st.create_from_arrays(arr); st.generate_normals()
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays()); return am

const CELL := 32.0
# ---------- Sammelbares (Etappe 1) ----------
var res := []            # {t, kind, parts, alive, hp, back(Zeitpunkt der Rückkehr)}
var res_at := {}
var res_grid := {}       # 4-m-Raster → Indizes
var surv                 # survival.gd
var build                # build.gd
var ui                   # ui.gd
var touch                # touch.gd (Handy/Tablet)
var pad                  # pad.gd (Controller)
const PAD_HELP_PS := "Linker Stick laufen · L3 rennen · □ benutzen · R2 angreifen · L2 blocken · L1/R1 Werkzeug · △ Menü · ↓ Karte · Options Pause"
const PAD_HELP_XB := "Linker Stick laufen · L3 rennen · X benutzen · RT angreifen · LT blocken · LB/RB Werkzeug · Y Menü · ↓ Karte · Menütaste Pause"
var creatures            # creatures.gd (Tiere, Banditen, Untote, Goblins)
var settlers             # settlers.gd (Wanderer, Siedler, Berufe, Stufen)
var boden                # boden.gd (Abgelegtes)
var beute                # lagerbeute.gd (Truhen, Kisten, Säcke in den Lagern)
var gob_pos := []        # Lage der Goblin-Lager aus dem Spielstand (leer = neu suchen)
var goblins              # goblins.gd (Goblin-Lager, Herkunft der Überfälle)
var begegnung            # begegnung.gd (fahrender Händler, verletzter Reisender)
var fahrt                # fahrt.gd (Fuhrmann, Mitfahren, Pferdekauf)
var haus                 # haus.gd (Bett, Truhe, Herd, Brunnen, Wirt)
var arbeit               # arbeit.gd (Mithelfen im Dorf)
var quests               # quests.gd (Aufträge der Dorfältesten, Gefangene)
var skills               # skills.gd (Erfahrung, Stufen, Fertigkeitspunkte)
var research             # research.gd (Forschung, Zeitalter)
var testwelt             # testwelt.gd (nur in der Testwelt gesetzt)
var admin                # admin.gd (Admin-Modus zum Testen, F10 / Menü → Admin)
var realm                # realm.gd (Dörfer, Festungen, Titel, Handel, Belagerung)
var map                  # map.gd
var sound                # sound.gd
var title                # title.gd (Titel, Pause, Optionen)
var player_look := {}
var animlod              # animlod.gd (Animations-Detailstufen)
var farm                 # farm.gd (Tierhaltung im Gehege)
var stealth              # stealth.gd (Schleichen, Sichtkegel, leises Ausschalten)
var orchard              # orchard.gd (Obstbäume: Äpfel, Birnen, Kirschen)
var fishing              # fishing.gd (Angeln)
var wege                 # wege.gd (Wegsuche der Bewohner)
var ride                 # ride.gd (Reiten)
var seasons              # seasons.gd (Jahreszeiten)
var caves                # caves.gd (Höhlen mit Erz)
var boat                 # boat.gd (Ruderboot)
var harbor               # harbor.gd (Handelsschiff)
var diplomacy            # diplomacy.gd (Beziehungen, Karawanen, Gefolge, Kriegsmodus)
var story                # story.gd (Eriks Tagebuch, Akt 3)
var rewards              # rewards.gd (Tagesbelohnung, Erfolge)
var defense              # defense.gd (Fallen, Elektrozaun, Kanone, Wachturm, Radar)
var goals
var events               # events.gd (Meteor, Blutmond, Turnier, Flüchtlinge, Schatzkarten, Fundstellen, Wracks, Museum)
var player_dead := false
var obstacles: Array = []    # [Position, Radius] – Lager usw., Lebewesen laufen außen herum
var target := {}         # aktuelles Ziel vor dem Spieler
var clock := 0.0         # Spielzeit in s (für Nachwachsen)
const RES_TXT := {"ast": "Äste aufheben", "kiesel": "Steine aufheben", "pilz": "Pilze sammeln", "busch": "Beeren und Zweige sammeln", "gras": "Fasern rupfen", "fels": "Stein abbauen (Spitzhacke)"}
const RES_BACK := {"ast": 300.0, "kiesel": 300.0, "pilz": 300.0, "gras": 180.0, "fels": 900.0}

func _res_kind(path: String) -> String:
	if path.contains("Pebble_"): return "kiesel"
	if path.contains("Branch_"): return "ast"
	if path.contains("Mushroom_"): return "pilz"
	if path.contains("Bush_Common"): return "busch"
	if path.contains("Grass_Wispy_Tall") or path.contains("Grass_Common_Tall"): return "gras"
	if path.contains("Rock_Medium"): return "fels"
	return ""

func _res_show(r: Dictionary, on: bool) -> void:
	if is_instance_valid(r.get("body")): (r["body"] as CollisionShape3D).disabled = not on
	if r.has("obs"): r["obs"][1] = _fels_r(r["t"]) + 0.3 if on else 0.0   # abgebaut = auch für Bewohner frei
	for p in r["parts"]:
		(p[0] as MultiMesh).set_instance_transform(p[1], p[2] if on else Transform3D(Basis().scaled(Vector3.ZERO), (p[2] as Transform3D).origin))

## Was liegt vor dem Spieler? Reihenfolge: Tür, Baum, Sammelbares, Wasser
func find_target(pos: Vector3, fwd: Vector3) -> Dictionary:
	if arbeit and arbeit.an() and arbeit.nah(pos): return {"k": "arbeit"}
	if harbor and harbor.near_ship(pos): return {"k": "ship"}
	var bi: int = beute.near(pos) if beute else -1
	if bi >= 0: return {"k": "beute", "i": bi}
	var bo: int = boden.near(pos, fwd) if boden else -1
	if bo >= 0: return {"k": "boden", "i": bo}
	if caves:
		if caves.current >= 0:
			if caves.near_exit(pos): return {"k": "cave_exit"}
			if caves.chest_near(pos): return {"k": "cave_chest"}
			var vi: int = caves.vein_in_front(pos, fwd)
			if vi >= 0: return {"k": "vein", "i": vi}
		else:
			var di: int = caves.near_door(pos)
			if di >= 0: return {"k": "cave", "i": di}
	if angriff and angriff.ladder_near(pos) >= 0: return {"k": "eladder", "i": angriff.ladder_near(pos)}
	if events:
		var ev: Dictionary = events.spot_near(pos)
		if not ev.is_empty(): return {"k": "event", "e": ev}
	if stealth:
		var tdc = stealth.takedown_target()
		if tdc: return {"k": "takedown", "c": tdc}
	var hz: Dictionary = haus.ziel(pos) if haus else {}
	if creatures:
		var c = creatures.in_front(pos, fwd, 2.4)
		if c and (hz.is_empty() or creatures.hostile_near(pos, 4.0)): return {"k": "creature", "c": c}   # ein Tier draußen hinter der Wand verdeckt nicht Bett und Truhe
		if realm:
			var so = realm.soldier_in_front(pos, fwd, 2.4)
			if so: return {"k": "soldier", "c": so}
		c = creatures.in_front(pos, fwd, 2.0, true)
		if c: return {"k": "carcass", "c": c}
	if settlers:
		for s in settlers.list:
			var d := Vector2(s.position.x - pos.x, s.position.z - pos.z)
			if s.visible and d.length() < 2.2 and (d.length() < 0.8 or d.normalized().dot(Vector2(fwd.x, fwd.z).normalized()) > 0.4):
				return {"k": "settler", "s": s}
	if not hz.is_empty(): return hz
	if haus and haus.brunnen(pos): return {"k": "brunnen"}
	var pi: int = build.in_front(pos, fwd) if build else -1
	if pi >= 0: return {"k": "piece", "i": pi}
	if story:
		var pg: int = story.page_near(pos)
		if pg > 0: return {"k": "page", "n": pg}
	if hut and pos.distance_to(hut.door_world()) < 2.3: return {"k": "door"}
	if orchard:
		var fi: int = orchard.in_front(pos, fwd)
		if fi >= 0: return {"k": "fruit", "i": fi}
	var ti := tree_in_front(pos, fwd); var axt: bool = surv.equipped() == "axe"
	if ti >= 0 and axt: return {"k": "tree", "i": ti}
	var best := -1; var bd := 9.0   # bestes Ziel: nah und in Blickrichtung (nicht nur das nächste, sonst gewinnt ein Kiesel am Rand)
	var g := Vector2i(floori(pos.x / 4.0), floori(pos.z / 4.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for i in res_grid.get(g + Vector2i(dx, dz), []):
				var r: Dictionary = res[i]
				if not r["alive"]: continue
				var o: Vector3 = r["t"].origin
				var d := Vector2(o.x - pos.x, o.z - pos.z)
				var dl := d.length() - (_fels_r(r["t"]) if r["kind"] == "fels" else 0.0)   # Felsen sind fest: ab der Oberfläche messen
				var blick := d.normalized().dot(Vector2(fwd.x, fwd.z).normalized()); var wert := dl + (1.0 - blick) * 1.5 - (0.8 if r["kind"] == "ast" else 0.0)
				if dl < (2.6 if r["kind"] == "ast" else 2.1) and wert < bd and (dl < 0.8 or blick > 0.3):
					bd = wert; best = i
	if ti >= 0 and (best < 0 or (surv.owns("axe") and not res[best]["kind"] in ["ast", "kiesel", "pilz"])): return {"k": "tree", "i": ti}   # was unter Bäumen liegt, geht ohne Axt in der Hand vor
	if best >= 0: return {"k": "res", "i": best}
	var ahead := pos + fwd * 1.6
	if (caves == null or caves.current < 0) and h(ahead.x, ahead.z) < WATER_H - 0.05: return {"k": "water"}
	return {}

func target_text(tg: Dictionary) -> String:
	if tg.is_empty() and surv.equipped() == "spade": return "E  Boden vor dir auf deine Höhe ebnen"
	match tg.get("k", ""):
		"arbeit": return arbeit.aufforderung()
		"haus": return haus.aufforderung(tg)
		"brunnen": return "E  " + tr("Trinken") + haus.schlauch_text()
		"door": return "E  Tür öffnen / schließen"
		"eladder": return "E  Leiter umstoßen"
		"event": return events.spot_text(tg["e"])
		"page": return "E  Tagebuchseite lesen"
		"ship": return "E  Mit dem Kapitän des Handelsschiffs handeln"
		"cave": return "E  Höhle betreten" + ("" if surv.owns("torch") else "  (dunkel – eine Fackel hilft)")
		"cave_exit": return "E  Höhle verlassen"
		"cave_chest": return "E  Schatztruhe öffnen"
		"beute": return beute.prompt(tg["i"])
		"boden": return boden.prompt(tg["i"])
		"vein": return caves.vein_text(tg["i"])
		"fruit": return orchard.prompt(tg["i"])
		"tree": return "E  Baum fällen" + ("" if surv.owns("axe") else "  (du brauchst eine Axt – Tab → Herstellen)")
		"water": return "E  Eis aufbrechen · Trinken" if seasons and seasons.snow > 0.85 else "E  Trinken"
		"creature":
			var c = tg["c"]
			if c.kind == "hund":
				if c.spec.get("ai", "") == "pet": return "E  Dein Hund: Befehle"
				return "E  Mit einem Knochen zähmen" if surv.count("bone") > 0 else "Streunender Hund – mit einem Knochen könntest du ihn zähmen"
			if c.kind == "kamel" and surv.equipped() == "hand": return tr("E  Kamel füttern und zähmen – Vertrauen %d %%") % int(c.get_meta("trust", 0.0))
			if c.kind in LURE and surv.equipped() == "hand" and not c.has_meta("lured"): return "E  %s anlocken (1 Nahrung) – führe es ins Gehege" % c.spec.get("nm", c.kind)
			if c.has_meta("lured"): return "%s folgt dir – führe es ins Gehege" % c.spec.get("nm", c.kind)
			return "E  Angreifen: %s" % c.spec.get("nm", c.kind)
		"soldier": return "E  %s: Befehle" % tg["c"].spec.get("nm", "Soldat")
		"takedown": return ("E  Leise ausschalten" if surv.owns("knife") else "Leise ausschalten: dafür brauchst du ein Jagdmesser")
		"settler":
			var s = tg["s"]
			if s.villager == "_pet": return "E  Bittsteller anhören"
			if s.villager == "_cap": return "E  %s befreien (gefangen)" % s.nm
			if s.villager == "_hurt": return "E  %s ist verletzt – helfen" % s.nm
			if s.trader: return "E  Handeln mit %s" % s.nm
			if laufbahn.weg.dran(s): return "E  " + tr("Mit %s sprechen") % s.nm
			if quests.is_giver(s): return "E  %s – %s" % [s.nm, quests.state_text()]
			if s.villager != "": return "E  Mit %s aus %s sprechen" % [s.nm, s.villager]
			if not s.recruited:
				var why: String = settlers.recruit_cost_ok()
				return "E  %s anwerben (3 Essen)%s" % [s.nm, ("  – " + why) if why != "" else ""]
			return "%s · %s · Laune %d  (Tab → Siedlung)" % [s.nm, settlers.JOBS[s.job], int(s.mood)]
		"carcass":
			var c = tg["c"]
			return "E  %s ausnehmen%s" % [c.spec.get("nm", c.kind), "" if surv.owns("knife") else "  (mit Jagdmesser doppelter Ertrag)"]
		"piece":
			var p: Dictionary = build.placed[tg["i"]]
			var t := ""
			match int(p["id"]):
				68, 69, 70: t = orchard.piece_prompt(p)
				27: t = "E  Palisade: ausbauen / abreißen" if surv.equipped() == "ham" else "Palisade – mit dem Hammer ausbauen"
				2: t = "E  Kochen am Lagerfeuer"
				5: t = "E  Herstellen an der Werkbank"
				16:
					var q: Array = p["store"].get("q", [])
					t = "E  Fertiges abholen" if not p["store"].get("fo", {}).is_empty() else ("E  Schmelzen im Ofen" + (" (%d in Arbeit)" % q.size() if q.size() > 0 else ""))
				18: t = "E  Schlafen" if not is_day() or tod > 0.7 else "E  Bett: hier wachst du auf"
				3:
					var c: String = p["store"].get("c", "")
					if c == "": t = "E  Säen"
					elif build.field_ripe(p): t = "E  %s ernten" % surv.NM.get(c, c)
					else: t = "%s wächst (%d %%)" % [surv.NM.get(c, c), int(100.0 * (clock - float(p["store"]["t"])) / build.grow_time(c, p["pos"]))]
				22: t = "E  Wasser trinken"
				26: t = ("E  " + tr("Honig ernten (%d)") % build.honey(p)) if build.honey(p) > 0 else "Bienenstock – die Bienen sammeln Nektar"
				9: t = "E  Handeln am Marktstand"
				30: t = "E  Schmiede: schmieden und reparieren"
				11: t = "E  " + tr("Burgtor schließen" if int(p["store"].get("open", 0)) else "Burgtor öffnen")
				28: t = ("E  Palisadentor: ausbauen / Fallgatter / abreißen" if surv.equipped() == "ham" else "E  Tor " + ("schließen" if int(p["store"].get("open", 0)) else "öffnen"))
				19: t = "E  Lagerhaus öffnen"
				21: t = "E  Mühle: Mehl mahlen"
				35, 57: t = "E  Hof halten (Titel: %s)" % realm.TTL[realm.rank]
				14: t = "E  Truhe öffnen"
				20: t = farm.text(p)
				54, 55, 56: t = build.house_name(p) + ("    ·    E  ausbauen" if surv.equipped() == "ham" else "")
				_: t = tr(build.pname(int(p["id"]))) + "    ·    " + tr("E: Info")
			if int(p["id"]) in build.SHOPS and surv.equipped() == "ham" and p["start"] == 0: t = build.pname(int(p["id"])) + tr("  (Stufe %d)    ·    E  modernisieren") % build.shop_lv(p)
			if angriff.can_repair(p): t = "E  " + tr("%s flicken (%d Schaden · %d Holz)") % [tr(build.pname(int(p["id"]))), int(p["dmg"]), angriff.REPAIR_WOOD]
			if surv.equipped() == "ham" and p["start"] == 0: t += "    ·    X  abreißen"
			return t
		"res":
			var r: Dictionary = res[tg["i"]]
			if r["kind"] == "busch" and r["back"] > clock: return "Hier wachsen gerade keine Beeren – gleich wieder"
			if r["kind"] == "fels" and not surv.owns("pick"): return "Felsen: du brauchst eine Spitzhacke (Tab → Herstellen)"
			return "E  " + RES_TXT[r["kind"]]
	return ""

## E an Gebäuden ohne eigene Handlung: kurz erklären, was es tut (wer arbeitet hier, was bringt es)
func piece_info(p: Dictionary) -> void:
	var d: String = build.desc(int(p["id"]))
	toast(tr(build.pname(int(p["id"]))) + (": " + tr(d) if d != "" else ""))

## E/Linksklick: passende Handlung starten (vom Spieler aufgerufen)
func interact(pl) -> void:
	var tg := target
	if tg.is_empty() and surv.equipped() == "spade": return level_ground()
	match tg.get("k", ""):
		"door": hut.toggle_door()
		"eladder": angriff.push_ladder(tg["i"])
		"event": events.use(tg["e"])
		"page": story.read_page(tg["n"])
		"ship": harbor.trade()
		"cave": caves.enter(tg["i"])
		"cave_exit": caves.leave()
		"cave_chest": caves.open_chest()
		"arbeit": arbeit.anpacken()
		"haus": haus.benutzen(tg)
		"brunnen": pl.start_gather("water", -1)
		"beute": beute.open(tg["i"])
		"boden": boden.aufheben(tg["i"])
		"vein":
			if not surv.auto_tool("pick"): return toast("Ohne Spitzhacke geht das nicht. Stell eine her (Tab).")
			pl.start_swing("ore", tg["i"], caves.vein_xf(tg["i"]))
		"piece":
			var p: Dictionary = build.placed[tg["i"]]
			if angriff.can_repair(p): angriff.repair(p)
			elif int(p["id"]) in build.SHOPS and surv.equipped() == "ham" and p["start"] == 0:
				build.shop_menu(p)   # Hammer: Werkstatt modernisieren (vor Lager/Ofen/Mühle)
			elif int(p["id"]) == 14:
				if p["start"] == 1: build.open_start(p, int(p.get("tag", 0)))
				else: ui.open_chest(p)
			elif int(p["id"]) == 18:
				sleep_in_bed(p)
			elif int(p["id"]) == 16 and build.collect_smelt(p):
				pass
			elif int(p["id"]) == 3:
				var fm: String = build.field_use(p)
				if fm != "": toast(fm)
			elif int(p["id"]) == 22: pl.start_gather("water", -1)
			elif int(p["id"]) in [27, 28] and surv.equipped() == "ham": build.pal_menu(p)
			elif int(p["id"]) in [28, 11]: build.gate_toggle(p)
			elif int(p["id"]) == 19: ui.open_chest(p)
			elif int(p["id"]) in [35, 57]: realm.court()
			elif int(p["id"]) == 61: events.museum_menu(p)
			elif int(p["id"]) == 20: farm.menu(p)
			elif int(p["id"]) in [54, 55, 56] and surv.equipped() == "ham": build.house_menu(p)
			elif int(p["id"]) == 67: build.eigen_menu(p)
			elif int(p["id"]) in [68, 69, 70]: orchard.piece_harvest(p)
			elif p["id"] in [2, 5, 16, 21, 30]: ui.toggle()
			elif int(p["id"]) == 26: build.honey_take(p)
			elif int(p["id"]) == 9: realm.trade_open({"nm": "Marktstand", "villager": ""})
			else: piece_info(p)
		"fruit": orchard.harvest(tg["i"])
		"tree":
			if not surv.auto_tool("axe"): return toast("Ohne Axt geht das nicht. Stell eine her (Tab).")
			pl.start_swing("tree", tg["i"], trees[tg["i"]]["t"])
		"water": pl.start_gather("water", -1)
		"creature":
			if tg["c"].kind == "hund":
				if tg["c"].spec.get("ai", "") == "pet": dog_menu(tg["c"]); return
				if surv.count("bone") > 0:
					surv.inv["bone"] -= 1; surv.changed.emit(); creatures.tame(tg["c"])
				return
			if tg["c"].kind == "kamel" and surv.equipped() == "hand": creatures.feed_mount(tg["c"]); return
			if tg["c"].kind in LURE and surv.equipped() == "hand":
				if tg["c"].has_meta("lured"): return
				lure(tg["c"]); return
			pl.start_attack()
		"soldier": realm.sol_menu(tg["c"])
		"takedown": stealth.takedown(tg["c"])
		"settler":
			if tg["s"].villager == "_fair": events.fair_talk(tg["s"])
			elif tg["s"].villager == "_pet": realm.petition(tg["s"])
			elif tg["s"].villager == "_cap": quests.free_captive(tg["s"])
			elif tg["s"].villager == "_hurt": begegnung.help(tg["s"])
			elif tg["s"].villager == "_mer": begegnung.trade()
			elif tg["s"].trader: realm.trade_open(tg["s"])
			elif tg["s"].villager != "": realm.villager_talk(tg["s"])
			elif not tg["s"].recruited: settlers.recruit_pick(tg["s"])
			else: settlers.settler_menu(tg["s"])
		"carcass":
			pl.start_gather("carcass", -1)
			tg["c"].gut(surv.owns("knife"))
			if surv.owns("knife"): surv.wear("knife")
		"res":
			var r: Dictionary = res[tg["i"]]
			if r["kind"] == "fels":
				if not surv.auto_tool("pick"): return toast("Ohne Spitzhacke geht das nicht. Stell eine her (Tab).")
				pl.start_swing("rock", tg["i"], r["t"])
			elif r["kind"] == "busch" and r["back"] > clock:
				toast("Hier wachsen gerade keine Beeren – komm gleich wieder.")
			else:
				pl.start_gather(r["kind"], tg["i"])

## Sammeln abgeschlossen (Hand)
func gather_done(kind: String, i: int) -> void:
	if kind == "water": surv.drink(); return
	if kind == "arbeit": return arbeit.getan()
	if i < 0: return
	var r: Dictionary = res[i]
	if not r["alive"]: return
	skills.gain("gather")
	var x2 := 2 if skills.roll("sammel") else 1   # Sammler: doppelte Ausbeute
	match kind:
		"kiesel": surv.add("stone", x2)
		"ast": surv.add("wood", 2 * x2)   # wie HTML: +2 Holz
		"pilz": surv.add("mush", x2)
		"gras":
			surv.add("fiber", x2)
			if randf() < 0.25: surv.add("wheat", 1)
		"busch":
			if seasons.berries_ok(): surv.add("berry", 2 * x2)
			else: toast("Im Winter tragen die Büsche keine Beeren, nur Zweige. Leg im Herbst Vorräte an!")
			surv.add("fiber", 1); surv.add("wood", x2)   # Zweige: ohne Axt die erste Holzquelle
			if not seasons.berries_ok(): pass
			elif randf() < 0.15: surv.add("carrot", 1)
			elif randf() < 0.12: surv.add("potato", 1)
			r["back"] = clock + 40.0
			return
	r["alive"] = false; r["back"] = clock + RES_BACK[kind]; _res_show(r, false)

## Spitzhacke trifft Felsen: je Schlag 1 Stein, nach 6 Schlägen ist er weg
func rock_hit(i: int, from: Vector3, npc = null) -> void:
	var r: Dictionary = res[i]
	if not r["alive"]: return
	if npc == null: surv.wear("pick")
	if sound: sound.play("chop", r["t"].origin, -3.0 if npc == null else -9.0, 1.5)
	r["hp"] -= 1
	if npc == null:
		surv.add("stone", surv.amu((1 if r["hp"] > 0 else 2) * (2 if research.has("iron") else 1) + (1 if skills.roll("stein") else 0)))
		skills.gain("rock")
	_chips(r["t"].origin + Vector3(0, 0.5, 0), from, 10, Color(0.6, 0.58, 0.55))
	if r["hp"] <= 0:
		r["alive"] = false; r["hp"] = 6; r["back"] = clock + RES_BACK["fels"]; _res_show(r, false)

func _res_regrow() -> void:
	for r in res:
		if not r["alive"] and r["back"] <= clock and (r["kind"] != "fels" or player.global_position.distance_to(r["t"].origin) > 5.0):   # Fels nie um den Spieler herum
			r["alive"] = true; _res_show(r, true)
	# Bäume wachsen nach (15 Min), nicht direkt neben dem Spieler
	for tr in trees:
		if not tr["alive"] and float(tr.get("back", 1e12)) <= clock and player.global_position.distance_to(tr["t"].origin) > 25.0:
			if build and build.blocked(tr["t"].origin): tr["back"] = clock + 600.0; continue
			tr["alive"] = true; tr["hp"] = int(tr.get("hp0", 5))
			_baum_fest(tr, true)
			_set_parts(tr, Transform3D.IDENTITY)
			for n in tr.get("stump", []): if is_instance_valid(n): n.queue_free()

func pickup_note(k: String, n: int) -> void:
	if ui: ui.note(surv.NM.get(k, k), n, k)

func on_equip(t: String) -> void:
	if player: player.set_tool(t)

## Spielstand der Welt
func save_state() -> Dictionary:
	var felled := []; var clr := []   # gefällt (Stumpf, wächst nach) / weggeräumt fürs Bauen (bleibt weg)
	for i in trees.size():
		if not trees[i]["alive"]: (felled if trees[i].has("back") else clr).append(i)
	var gone := []
	for i in res.size():
		if not res[i]["alive"] or res[i]["back"] > clock: gone.append([i, int(res[i]["alive"]), res[i]["back"] - clock, res[i]["hp"]])
	var p: Vector3 = player.global_position
	if caves and caves.surface_pos() != null: p = caves.surface_pos()
	if boat and boat.on:
		var l = boat._land_ahead()
		p = l if l != null else HUT_POS + Vector3(0, 1, 4)
	return {"clk": clock, "wp": map.wp if map else [], "bo": boden.save_state(), "lauf": laufbahn.save_state(), "arb": arbeit.save_state(), "haus": haus.save_state(), "auf": aufstand.save_state(), "bg": begegnung.save_state(), "gob": goblins.save_state(), "lb": beute.save_state(), "seed": world_seed, "terr": terr, "size": SIZE, "tp": pads.filter(func(p): return p.size() < 6), "lake2": lake2, "story": story.save_state(), "caves": caves.save_state(), "pos": [p.x, p.y, p.z], "yaw": player.yaw, "tod": tod, "felled": felled, "clr": clr, "res": gone, "build": build.save_state(), "cr": creatures.save_state(), "st": settlers.save_state(), "rs": research.save_state(), "sk": skills.save_state(), "rl": realm.save_state(), "goal": goals.idx if goals else 0, "ride": ride.save_state(), "dip": diplomacy.save_state(), "boat": boat.save_state(), "ev": events.save_state(), "qu": quests.save_state(), "spawn": [spawn_pos.x, spawn_pos.y, spawn_pos.z] if spawn_pos != Vector3.INF else [], "start": [HUT_POS.x, HUT_POS.z] if start_set else [], "obst": orchard.save_state() if orchard else []}

func load_state(d: Dictionary) -> void:
	clock = float(d.get("clk", 0.0))   # zuerst: alles Weitere rechnet mit der Spieluhr
	_apply_late_pads()
	if map: map.wp = d.get("wp", [])
	if d.has("pos"):
		player.global_position = Vector3(d["pos"][0], d["pos"][1] + 0.3, d["pos"][2]); player.yaw = float(d.get("yaw", 0.0))
	tod = float(d.get("tod", tod))
	if orchard: orchard.load_state(d.get("obst", []))
	build.load_state(d.get("build", []))
	research.load_state(d.get("rs", {}))
	skills.load_state(d.get("sk", {}))
	realm.load_state(d.get("rl", {}))
	if goals: goals.idx = int(d.get("goal", 0)) + (1 if int(d.get("goal", 0)) >= 7 and not d.has("arb") else 0)   # Ziel „Mithelfen“ kam dazu
	arbeit.load_state(d.get("arb", {})); haus.load_state(d.get("haus", {}))
	ride.load_state(d.get("ride", {}))
	diplomacy.load_state(d.get("dip", {}))
	boat.load_state(d.get("boat", {}))
	story.load_state(d.get("story", {}))
	caves.load_state(d.get("caves", {}))
	creatures.load_state(d.get("cr", {}))
	settlers.load_state(d.get("st", {}))
	events.load_state(d.get("ev", {}))
	quests.load_state(d.get("qu", {}))
	begegnung.load_state(d.get("bg", {}))
	laufbahn.load_state(d.get("lauf", {}))
	aufstand.load_state(d.get("auf", []))
	goblins.load_state(d.get("gob", {}))
	beute.load_state(d.get("lb", []))
	boden.load_state(d.get("bo", []))
	if d.get("spawn", []).size() == 3: spawn_pos = Vector3(d["spawn"][0], d["spawn"][1], d["spawn"][2])
	if d.get("start", []).size() == 2: _set_start(Vector3(d["start"][0], 0, d["start"][1]))
	var nf: int = d.get("felled", []).size(); var gone: Array = d.get("felled", []) + d.get("clr", [])
	for gi in gone.size():
		if int(gone[gi]) >= trees.size(): continue   # Spielstand aus 3.0 (andere Baumzahl): fremde Einträge überspringen
		var tr: Dictionary = trees[int(gone[gi])]
		if not tr["alive"]: continue   # schon vom Weltaufbau weggeräumt (Dorf, Weg, Lager): kein Stumpf, wächst nicht nach
		tr["alive"] = false; _baum_fest(tr, false)
		for p in tr["parts"]: (p[0] as MultiMesh).set_instance_transform(p[1], Transform3D(Basis().scaled(Vector3.ZERO), tr["t"].origin))
		_imp_show(tr, false)
		if gi < nf: tr["stump"] = _stump(tr["t"]); tr["back"] = clock + 600.0
	for e in d.get("res", []):
		if int(e[0]) >= res.size(): continue
		var r: Dictionary = res[int(e[0])]
		r["alive"] = int(e[1]) == 1; r["back"] = clock + float(e[2]); r["hp"] = int(e[3])
		if not r["alive"]: _res_show(r, false)
var trees := []          # {t, path, parts:[[MultiMesh, idx, Transform, part]], hp, alive, body}
const Alltag := preload("res://scripts/alltag.gd")
var deko := []           # [MultiMesh, Orte]: reine Zierpflanzen, werden nur von Wegen geräumt
var kakteen := {}        # 8-m-Raster → [{t, parts:[[MultiMesh, idx]], saeule}]: nicht fällbar, aber Orte räumen sie weg und man läuft nicht hindurch
var tree_at := {}
var flower_grid := {}   # 8-m-Zellen → Blütenköpfe (Weltposition)
var wood := 0
var veg := []   # [MultiMeshInstance3D, Grund-Sichtweite, klein]
var imp = null   # Baum-Bildtafeln für die Ferne (impostor.gd)

func _mm(mesh: Mesh, xs: Array, mat: Material, shadow := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xs.size()
	for i in xs.size(): mm.set_instance_transform(i, xs[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
	if mat: mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func tree_nah(grid: Dictionary, x: float, z: float, r: float) -> bool:
	var gk := Vector2i(floori(x / 4.0), floori(z / 4.0))
	for gy in range(-1, 2):
		for gx in range(-1, 2):
			for q in grid.get(gk + Vector2i(gx, gy), []): if q.distance_to(Vector2(x, z)) < r: return true
	return false

func _scatter() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 42 + world_seed
	_build_lawn()
	# Quaternius Stylized Nature MegaKit: Bäume, Büsche, Blumen, Farne, Pilze, Steine
	var placed := []
	var groups := {}  # Pfad -> Array[Transform3D]
	var add := func(path: String, t: Transform3D) -> void:
		if not groups.has(path): groups[path] = []
		groups[path].append(settle(t, path))
	var N := "res://assets/nature/%s.gltf"
	var af := (SIZE / 320.0) * (SIZE / 320.0)   # Mengen wachsen mit der Fläche
	var E := SIZE * 0.47
	var grid := {}   # 4-m-Raster statt Vergleich mit allen Bäumen (große Welt)
	for i in int(3200 * af):
		var x := rng.randf_range(-E, E); var z := rng.randf_range(-E, E)
		if Vector2(x, z).length() < 18.0 or not _grassy(x, z): continue
		var forest := noise.get_noise_2d(x * 1.7 + 31.0, z * 1.7)
		var bio := Biome.k(x, z)
		if Biome.an and rng.randf() < Biome.anteile(x, z)[2] * 1.15 - 0.08: continue   # Wüste fast baumlos (HTML)
		if forest < (-0.12 if bio != Biome.DSCHUNGEL else -0.4) and rng.randf() < 0.85: continue
		var ok := true
		var gk := Vector2i(floori(x / 4.0), floori(z / 4.0))
		for gy in range(-1, 2):
			for gx in range(-1, 2):
				for q in grid.get(gk + Vector2i(gx, gy), []):
					if q.distance_to(Vector2(x, z)) < 4.0: ok = false
		if not ok: continue
		placed.append(Vector2(x, z))
		if not grid.has(gk): grid[gk] = []
		grid[gk].append(Vector2(x, z))
		var y := h(x, z); var s := rng.randf_range(0.85, 1.35)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
		var kind := "Pine_%d" % rng.randi_range(1, 5) if (forest > 0.15 or y > 8.0) else ("CommonTree_%d" % rng.randi_range(1, 5) if rng.randf() < 0.8 else "TwistedTree_%d" % rng.randi_range(1, 5))
		if rng.randf() < 0.01: kind = "DeadTree_%d" % rng.randi_range(1, 5)
		if bio == Biome.SCHNEE: kind = "SnowPine_%d" % rng.randi_range(1, 3)
		elif bio == Biome.WUESTE: kind = "PalmTree_%d" % rng.randi_range(1, 3)
		elif bio == Biome.DSCHUNGEL and rng.randf() < 0.8: kind = "JungleTree_%d" % rng.randi_range(1, 3)
		add.call(N % kind, Transform3D(b, Vector3(x, y - 0.15, z)))
	if Biome.an:   # Palmen: am Wasser dicht, sonst vereinzelt in kleinen Gruppen (HTML)
		for i in int(700 * af):
			var x := rng.randf_range(-E, E); var z := rng.randf_range(-E, E)
			if Biome.k(x, z) != Biome.WUESTE or not _grassy(x, z): continue
			var y := h(x, z)
			if y > WATER_H + 1.8 and rng.randf() > 0.12: continue
			for j in rng.randi_range(1, 3):
				var px := x + rng.randf_range(-4, 4) * minf(j, 1); var pz := z + rng.randf_range(-4, 4) * minf(j, 1)
				if not _grassy(px, pz) or tree_nah(grid, px, pz, 2.0): continue
				var gk := Vector2i(floori(px / 4.0), floori(pz / 4.0))
				if not grid.has(gk): grid[gk] = []
				grid[gk].append(Vector2(px, pz))
				add.call(N % ("PalmTree_%d" % rng.randi_range(1, 3)), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.25)), Vector3(px, h(px, pz) - 0.15, pz)))
	if Biome.an and vox:   # Kakteen in der Wüste (Besitzer 27.12.): einzeln und in kleinen Gruppen, kleine Kugelkakteen dazwischen
		for i in int(800 * af):
			var x := rng.randf_range(-E, E); var z := rng.randf_range(-E, E)
			if Biome.k(x, z) != Biome.WUESTE or Biome.anteile(x, z)[Biome.WUESTE] < 0.7 or not _grassy(x, z): continue
			for j in rng.randi_range(1, 3):
				var px := x + rng.randf_range(-5, 5) * minf(j, 1); var pz := z + rng.randf_range(-5, 5) * minf(j, 1)
				if not _grassy(px, pz) or tree_nah(grid, px, pz, 2.5): continue
				var gk := Vector2i(floori(px / 4.0), floori(pz / 4.0))
				if not grid.has(gk): grid[gk] = []
				grid[gk].append(Vector2(px, pz))
				var kn := rng.randi_range(1, 3) if rng.randf() < 0.55 else rng.randi_range(4, 5)
				if _kakteen.size() < 8: _kakteen.append(Vector3(px, h(px, pz), pz))
				add.call(N % ("Cactus_%d" % kn), Transform3D(Basis(Vector3.UP, rng.randi_range(0, 3) * PI * 0.5).scaled(Vector3.ONE * rng.randf_range(0.9, 1.15)), Vector3(px, h(px, pz) - 0.1, pz)))
	# Unterholz: Büsche, Farne, Pflanzen, Blumen, Pilze
	if look2:   # v2: natürliche Gruppen mit freien Flächen dazwischen, an Waldrändern dichter
		for i in int(820 * af):
			var a := rng.randf() * TAU; var r := sqrt(rng.randf()) * SIZE * 0.44
			var x := cos(a) * r; var z := sin(a) * r
			if Vector2(x, z).length() < 9.0 or Vector2(x, z).distance_to(Vector2(HUT_POS.x, HUT_POS.z)) < 7.0: continue
			var fo := noise.get_noise_2d(x * 1.7 + 31.0, z * 1.7)
			var bio := Biome.k(x, z)
			if bio == Biome.SCHNEE or bio == Biome.WUESTE: continue   # dort wachsen keine Büsche und Blumen (HTML)
			if bio == Biome.DSCHUNGEL: fo = maxf(fo, 0.2)   # überall Farn und Unterholz
			if fo < -0.2 and rng.randf() < 0.6: continue   # offene Wiesen bleiben frei
			_veg_patch(rng, x, z, fo, func(k: String, t: Transform3D) -> void: add.call(N % k, t))
	var under := ["Bush_Common", "Bush_Common_Flowers", "Fern_1", "Plant_1", "Plant_7", "Plant_1_Big", "Plant_7_Big", "Flower_3_Group", "Flower_4_Group", "Flower_3_Single", "Flower_4_Single", "Clover_1", "Clover_2", "Mushroom_Common", "Mushroom_Laetiporus", "Grass_Wispy_Tall", "Grass_Common_Tall"]
	for i in (0 if look2 else int(5000 * af)):
		var a := rng.randf() * TAU; var r := sqrt(rng.randf()) * SIZE * 0.44
		var x := cos(a) * r; var z := sin(a) * r
		if Vector2(x, z).length() < 7.0 or not _grassy(x, z): continue
		if Vector2(x, z).distance_to(Vector2(HUT_POS.x, HUT_POS.z)) < 5.5: continue
		var k: String = under[rng.randi() % under.size()]
		if k.begins_with("Mushroom") and noise.get_noise_2d(x * 1.7 + 31.0, z * 1.7) < 0.1: continue
		var s := rng.randf_range(0.8, 1.3)
		add.call(N % k, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, h(x, z) - 0.05, z)))
	# Steine und Kiesel
	for i in int(900 * af):
		var x := rng.randf_range(-E, E); var z := rng.randf_range(-E, E)
		if Vector2(x, z).length() < 10.0: continue
		var y := h(x, z); if y < WATER_H - 0.5: continue
		var big := rng.randf() < 0.35
		var k := ("Rock_Medium_%d" % rng.randi_range(1, 3)) if big else ("Pebble_Round_%d" % rng.randi_range(1, 5) if rng.randf() < 0.5 else "Pebble_Square_%d" % rng.randi_range(1, 6))
		if big and Biome.bei(Vector3(x, 0, z)) in [Biome.SCHNEE, Biome.WUESTE]: k = ("Snow" if Biome.k(x, z) == Biome.SCHNEE else "Sand") + k
		var s := rng.randf_range(0.7, 1.6) * (2.2 if big and rng.randf() < 0.2 else 1.0)
		add.call(N % k, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, y - 0.1 * s, z)))
	# In 32-m-Kacheln aufteilen → Kamera-/Schatten-Culling greift, Sichtweite je Art, automatische LOD je Kachel
	for path in groups:
		var small: bool = path.contains("Flower") or path.contains("Clover") or path.contains("Pebble") or path.contains("Grass") or path.contains("Mushroom") or path.contains("Fern") or path.contains("Plant_")
		var mid: bool = path.contains("Bush") or path.contains("Rock")
		var vis: float = 55.0 if small else (140.0 if mid else 0.0)
		var cells := {}
		for t in groups[path]:
			var cell: float = CELL if SIZE <= 512.0 else 64.0   # große Welten: gröbere Kacheln = viel weniger Knoten
			var key := Vector2i(floori(t.origin.x / cell), floori(t.origin.z / cell))
			if not cells.has(key): cells[key] = []
			cells[key].append(t)
		var is_tree: bool = path.contains("Tree_") or path.contains("Pine_")
		var rkind := _res_kind(path)
		if path.contains("Flower"):   # Blütenköpfe merken: Schmetterlinge landen darauf
			var top := 0.0
			for part in Models.parts(path): top = maxf(top, ((part[1] as Transform3D) * (part[0] as Mesh).get_aabb()).end.y)
			for t in groups[path]:
				var fp: Vector3 = t.origin + Vector3(0, top * t.basis.get_scale().y * 0.92, 0)
				var fk := Vector2i(floori(fp.x / 8.0), floori(fp.z / 8.0))
				if not flower_grid.has(fk): flower_grid[fk] = []
				flower_grid[fk].append(fp)
		for part in Models.parts(path):
			for key in cells:
				var xs := []
				for t in cells[key]: xs.append(t * (part[1] as Transform3D))
				var mi := _mm(part[0], xs, null, not small)
				if vis > 0.0: mi.visibility_range_end = vis; mi.visibility_range_end_margin = 6.0
				veg.append([mi, vis, small])
				if is_tree:
					for k in cells[key].size():
						var t: Transform3D = cells[key][k]
						if not tree_at.has(t.origin):
							tree_at[t.origin] = trees.size()
							trees.append({"t": t, "path": path, "parts": [], "hp": 5, "alive": true})
						trees[tree_at[t.origin]]["parts"].append([mi.multimesh, k, xs[k], part])
				if small and rkind == "": deko.append([mi.multimesh, PackedVector3Array(cells[key].map(func(t): return t.origin))])
				if path.contains("Cactus_"):
					for k in cells[key].size():
						var t: Transform3D = cells[key][k]; var gk := Vector2i(floori(t.origin.x / 8.0), floori(t.origin.z / 8.0))
						if not kakteen.has(gk): kakteen[gk] = []
						var e = null
						for q in kakteen[gk]: if q["t"].origin == t.origin: e = q
						if e == null: e = {"t": t, "parts": [], "saeule": int(path.get_file().get_basename().get_slice("_", 1)) <= 3}; kakteen[gk].append(e)
						e["parts"].append([mi.multimesh, k])
				if rkind != "":
					for k in cells[key].size():
						var t: Transform3D = cells[key][k]
						if not res_at.has(t.origin):
							res_at[t.origin] = res.size()
							res.append({"t": t, "kind": rkind, "parts": [], "alive": true, "hp": 6, "back": 0.0})
							var gk := Vector2i(floori(t.origin.x / 4.0), floori(t.origin.z / 4.0))
							if not res_grid.has(gk): res_grid[gk] = []
							res_grid[gk].append(res_at[t.origin])
						res[res_at[t.origin]]["parts"].append([mi.multimesh, k, xs[k], part])
	_tree_bodies()
	imp = load("res://scripts/impostor.gd").new()
	imp.build(self, trees, func(p): return Models.parts(p))
	_imp_bake()

## Unter Häusern, Plätzen, Straßen und Höfen wächst nichts: gleiche Karte wie beim Gras (sonst Farn durch Pflaster und Schmiedeboden)
func _kraut_raus() -> void:
	_gmask_tex()
	var zu := func(p: Vector3) -> bool:
		var x := int(p.x + SIZE * 0.5); var z := int(p.z + SIZE * 0.5)
		return x >= 0 and z >= 0 and x < _gmask.get_width() and z < _gmask.get_height() and _gmask.get_pixel(x, z).r < 0.5
	for r in res:
		if r["alive"] and r["kind"] != "fels" and zu.call(r["t"].origin): r["alive"] = false; r["back"] = 1e12; _res_show(r, false)
	for v in veg:
		if not v[2] or not is_instance_valid(v[0]): continue
		var mm: MultiMesh = v[0].multimesh
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			if t.basis.x.length_squared() > 1e-6 and zu.call(t.origin): mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), t.origin))

## Äste (und Kiesel um die Orte) zum Aufheben, wie in der HTML-Fassung. Nach Orten und Straßen, damit nichts davon weggeräumt wird:
## unter Bäumen, vereinzelt überall (auch Wüste und Schnee) und ein Ring um jeden Ort, denn dort ist die Umgebung sonst leer.
func _aeste() -> void:
	for r in res:   # Orte und Wege haben den Boden nachträglich geebnet: was jetzt schwebt oder versunken ist, neu aufsetzen
		var d: float = r["t"].origin.y - h(r["t"].origin.x, r["t"].origin.z)
		if d > 0.35 or d < -0.9 * r["t"].basis.get_scale().x:
			if r["parts"].is_empty() or r["parts"][0].size() < 4: continue
			var tl: Array = r["parts"][0][3]; var fuss: AABB = (tl[1] as Transform3D) * foot_aabb(tl[0])
			var hub: float = settle_aabb(Transform3D(r["t"].basis, Vector3(r["t"].origin.x, h(r["t"].origin.x, r["t"].origin.z), r["t"].origin.z)), fuss).origin.y - r["t"].origin.y
			r["t"].origin.y += hub
			for p in r["parts"]:
				p[2].origin.y += hub
				if r["alive"]: (p[0] as MultiMesh).set_instance_transform(p[1], p[2])
	_kraut_raus()
	for r in res:   # Felsen: ab jetzt auch für Bewohner im Weg (erst nach dem Weltaufbau, sonst verschieben sich die Orte)
		if r["kind"] == "fels": add_obstacle(r["t"].origin, _fels_r(r["t"]) + 0.3 if r["alive"] else 0.0); r["obs"] = obstacles.back()
	var rng := RandomNumberGenerator.new(); rng.seed = world_seed * 13 + 77
	var pl := {"Branch_1": [], "Pebble_Round_2": []}; var E := SIZE * 0.47
	var leg := func(art: String, x: float, z: float) -> void:
		var a := rng.randf() * TAU; var y := h(x, z); var dx := cos(a) * 0.4; var dz := -sin(a) * 0.4
		if absf(x) > E or absf(z) > E or y < WATER_H + 0.3 or absf(h(x + dx, z + dz) - y) > 0.12 or absf(h(x - dx, z - dz) - y) > 0.12 or not walkable(Vector3(x, y, z)): return
		pl[art].append(Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * rng.randf_range(0.85, 1.15)), Vector3(x, y, z)))
	for tr in trees:
		if not tr["alive"] or rng.randf() > 0.22: continue
		var a := rng.randf() * TAU; var r := rng.randf_range(1.3, 3.2); leg.call("Branch_1", tr["t"].origin.x + cos(a) * r, tr["t"].origin.z + sin(a) * r)
	for i in int(200.0 * (SIZE / 320.0) * (SIZE / 320.0)): leg.call("Branch_1", rng.randf_range(-E, E), rng.randf_range(-E, E))
	for p in realm.places:
		for i in 34:
			var a := rng.randf() * TAU; var r: float = float(p.get("R", 16.0)) + rng.randf_range(2.0, 22.0); leg.call("Branch_1" if i % 2 else "Pebble_Round_2", p["pos"].x + cos(a) * r, p["pos"].z + sin(a) * r)
	for art in pl:
		var part: Array = Models.parts("res://assets/nature/%s.gltf" % art)[0]; var cells := {}
		for t in pl[art]:
			var k := Vector2i(floori(t.origin.x / 64.0), floori(t.origin.z / 64.0))
			if not cells.has(k): cells[k] = []
			cells[k].append(t)
		for k in cells:
			var xs: Array = cells[k].map(func(t): return t * (part[1] as Transform3D)); var mi := _mm(part[0], xs, null, false)
			mi.visibility_range_end = 55.0; mi.visibility_range_end_margin = 6.0; veg.append([mi, 55.0, true])
			for j in cells[k].size():
				var t: Transform3D = cells[k][j]; var gk := Vector2i(floori(t.origin.x / 4.0), floori(t.origin.z / 4.0))
				if not res_grid.has(gk): res_grid[gk] = []
				res_grid[gk].append(res.size())
				res.append({"t": t, "kind": _res_kind(art), "parts": [[mi.multimesh, j, xs[j], part]], "alive": true, "hp": 6, "back": 0.0})

## Zufällige Blüte im Umkreis r um p (für Schmetterlinge), sonst Vector3.INF
func flower_near(p: Vector3, r: float) -> Vector3:
	var c := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0)); var n := int(ceil(r / 8.0)); var pick := Vector3.INF; var cnt := 0
	for dx in range(-n, n + 1):
		for dz in range(-n, n + 1):
			for fp in flower_grid.get(c + Vector2i(dx, dz), []):
				if (fp as Vector3).distance_to(p) < r and fp.y > WATER_H:
					cnt += 1
					if randi() % cnt == 0: pick = fp   # gleichverteilt ziehen ohne Liste
	return pick

## v2-Vegetation: eine natürliche Pflanzengruppe um (x,z). Art nach Umgebung (fo = Waldrauschen), Größen und Formen gemischt,
## Abstand nach Gauß (dicht in der Mitte, ausfransend), große Stauden klein und selten. put(kind, Transform3D)
func _veg_patch(rng: RandomNumberGenerator, x: float, z: float, fo: float, put: Callable) -> int:
	var kinds: Array   # [Art, Anteil, Größe min, Größe max]
	var w := rng.randf()
	if fo < -0.15: w = rng.randf_range(0.3, 0.8)   # offene Wiese: Blumeninseln und hohes Gras statt Büsche/Stauden
	if fo > 0.05 and w < 0.55:   # Waldrand / Schatten: Farne, Pilze, Busch
		kinds = [["Fern_1", 6, 0.55, 1.1], ["Bush_Common", 1, 0.6, 1.0], ["Mushroom_Common", 1, 0.6, 1.0], ["Mushroom_Laetiporus", 1, 0.6, 0.9], ["Plant_7", 2, 0.5, 0.85]]
	elif w < 0.3:   # Buschgruppe mit Kraut am Rand
		kinds = [["Bush_Common", 3, 0.55, 1.05], ["Bush_Common_Flowers", 1, 0.55, 0.9], ["Fern_1", 2, 0.5, 0.9], ["Grass_Wispy_Tall", 2, 0.6, 1.0], ["Plant_1", 1, 0.45, 0.8]]
	elif w < 0.55:   # Blumeninsel: wenige Blüten in Klee und Gras
		kinds = [["Clover_1", 3, 0.6, 1.0], ["Clover_2", 3, 0.6, 1.0], ["Flower_3_Single", 3, 0.55, 0.9], ["Flower_4_Single", 3, 0.55, 0.9], ["Flower_3_Group", 2, 0.5, 0.8], ["Flower_4_Group", 1, 0.5, 0.8], ["Grass_Common_Tall", 2, 0.5, 0.9]]
	elif w < 0.8:   # hohes Gras
		kinds = [["Grass_Wispy_Tall", 4, 0.55, 1.1], ["Grass_Common_Tall", 4, 0.5, 1.0], ["Plant_1", 1, 0.45, 0.75], ["Clover_2", 1, 0.6, 0.9]]
	else:   # Stauden: normal groß, die großen Arten klein und einzeln
		kinds = [["Plant_1", 3, 0.5, 0.85], ["Plant_7", 3, 0.5, 0.85], ["Plant_1_Big", 1, 0.32, 0.5], ["Plant_7_Big", 1, 0.32, 0.5], ["Fern_1", 2, 0.5, 0.9]]
	var tot := 0
	for k in kinds: tot += int(k[1])
	var n := rng.randi_range(4, 11); var rad := rng.randf_range(1.4, 3.4)
	var cnt := 0
	for i in n:
		var pick := rng.randi() % tot; var e: Array = kinds[0]
		for k in kinds:
			pick -= int(k[1])
			if pick < 0: e = k; break
		var d := minf(absf(rng.randfn(0.0, 0.55)), 1.6) * rad; var a := rng.randf() * TAU
		var px := x + cos(a) * d; var pz := z + sin(a) * d
		if not _grassy(px, pz): continue
		var sc := rng.randf_range(float(e[2]), float(e[3])) * (1.0 - d / rad * 0.25)   # am Rand kleiner
		put.call(String(e[0]), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.15), sc)), Vector3(px, h(px, pz) - 0.05, pz)))
		cnt += 1
	return cnt

# ---------- Rasen (GPU, wandert mit der Kamera) ----------
var lawns := []  # [MultiMeshInstance3D, ShaderMaterial, snap]

func _blade_mesh() -> ArrayMesh:
	# 5 Halme je Büschel, je 2 Segmente (gebogen), Höhe 0.3 m (Shader skaliert) – dichter Teppich statt einzelner Stifte
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	for b in 5:
		var a := rng.randf() * TAU; var o := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.07)
		var side := Vector3(cos(a + 1.57), 0, sin(a + 1.57)); var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.03, 0.09)
		var hb := rng.randf_range(0.6, 1.0) * 0.3; var w := 0.03
		var p0 := o - side * w; var p1 := o + side * w
		var m := o + lean * 0.35 + Vector3(0, hb * 0.55, 0)
		var p2 := m - side * w * 0.7; var p3 := m + side * w * 0.7
		var tip := o + lean + Vector3(0, hb, 0)
		for v in [p0, p1, p3, p0, p3, p2, p2, p3, tip]:
			st.set_normal(Vector3(0, 1, 0)); st.add_vertex(v)
	st.index()   # gleiche Ecken teilen: 25 statt 45 Ecken je Büschel (Gras-Vertexshader läuft 25.000× pro Bild)
	return st.commit()

var _lawn_tier := -1
## Dynamische Auflösung: GPU-Zeit messen, Auflösung zwischen 55 % und Stufen-Maximum anpassen
var res_max := 1.0
var _drs_t := 0.0
var _drs_gpu := 0.0
var _drs_n := 0
var _drs_good := 0
func _dyn_res(dt: float) -> void:
	var vp := get_viewport()
	var g := RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
	var est := g <= 0.0
	if est: g = dt * 1000.0   # Browser liefert keine GPU-Zeit → Bildzeit nehmen (sonst passte sich die Auflösung im Web nie an)
	_drs_gpu += g; _drs_n += 1; _drs_t += dt
	if _drs_t < 2.0: return
	var avg := _drs_gpu / _drs_n
	_drs_t = 0.0; _drs_gpu = 0.0; _drs_n = 0
	var budget := 1000.0 / (30.0 if OS.has_feature("mobile") or OS.has_feature("web") else 60.0)
	var lo := 0.4 if _handheld() else 0.55   # iPhone-Browser hängt an der Pixelmenge (3×-Display): darf tiefer
	if avg > budget * 0.92 and vp.scaling_3d_scale > lo + 0.01:
		vp.scaling_3d_scale = maxf(lo, vp.scaling_3d_scale - 0.06); _drs_good = 0
	elif avg < budget * 0.6 and vp.scaling_3d_scale < res_max and not est:   # Browser: nur senken – Hoch/Runter-Pendeln ruckelt bei jedem Umschalten
		_drs_good += 1
		if _drs_good >= 3: vp.scaling_3d_scale = minf(res_max, vp.scaling_3d_scale + 0.04); _drs_good = 0
	else: _drs_good = 0
## Auto-Grafik: bleibt die Bildrate trotz kleinster Auflösung zu niedrig, eine Stufe runter (nur Handy)
var _aq_t := 0.0
var _aq_low := 0.0
## Handy oder Tablet – als App oder im Browser (iPhone/iPad-Safari, Claude-App)
func _handheld() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_ios") or OS.has_feature("web_android") or OS.get_environment("KD_HANDHELD") != ""   # Umgebungsvariable: Handy im Test nachstellen

func _auto_quality(dt: float) -> void:
	if not _handheld() or quality == 0 or get_tree().paused: return
	_aq_t += dt
	if _aq_t < 1.0: return
	_aq_t = 0.0
	var fps := Engine.get_frames_per_second()
	if fps < 24.0: _aq_low += 1.0
	else: _aq_low = maxf(0.0, _aq_low - 0.5)
	if _aq_low >= 8.0:
		_aq_low = 0.0
		set_quality(quality - 1)
		toast("Grafik automatisch auf „%s“ gesenkt" % QN[quality])

## Shader vorwärmen: Effekte einmal kurz vor der Kamera zeigen, solange das Titelbild offen ist,
## damit beim ersten Hieb/Feuer nichts hakt (wie Shader-Precompile in großen Spielen)
func warmup() -> void:
	if cam == null: return
	var at := cam.global_position + (-cam.global_transform.basis.z) * 3.0
	var keep := []
	for c in [Color(0.7, 0.05, 0.05), Color(0.6, 0.6, 0.6)]:
		fx_hit(at, c)
	fx_smoke(at)
	_chips(at, at + Vector3.RIGHT)
	for n in get_children():
		if n is CPUParticles3D: n.process_mode = Node.PROCESS_MODE_ALWAYS; keep.append(n)
	await get_tree().create_timer(0.6, true).timeout
	for n in keep:
		if is_instance_valid(n): n.queue_free()

func _build_lawn(tier := 1) -> void:
	for l in lawns: (l[0] as Node3D).queue_free()
	lawns.clear(); _lawn_tier = tier
	if vox: return   # Würfelstil: keine weichen Halme (Würfel-Grasbüschel folgen eigens)
	var n := int(SIZE / RES) + 1; var half := SIZE * 0.5
	var img := Image.create(n, n, false, Image.FORMAT_RF)
	for j in n:
		for i in n:
			img.set_pixel(i, j, Color(h(-half + i * RES, -half + j * RES), 0, 0))
	var ht := ImageTexture.create_from_image(img)
	_himg = img; _htex = ht
	var mesh := _blade_mesh(); var sh: Shader = load("res://shaders/lawn.gdshader")
	# [Abstand, Radius, Parameter] – Nah-Ring dicht, Fern-Ring 1/4 Dichte mit breiteren Halmen
	# dichter Nah-Ring: der Boden soll auf Grasflächen nicht durchscheinen
	var near := [0.2, 30.0, {"thin0": 18.0, "thin1": 30.0, "thin_to": 0.3, "end0": 28.0, "end1": 30.0, "wscale": 1.15}]
	if tier == 0: near = [0.3, 24.0, {"thin0": 15.0, "thin1": 24.0, "thin_to": 0.2, "end0": 22.0, "end1": 24.0, "wscale": 1.7}]
	for cfg in [near,
			[0.4, 75.0, {"fade_in0": 28.0, "fade_in1": 30.0, "thin0": 60.0, "thin1": 75.0, "thin_to": 0.0, "end0": 72.0, "end1": 75.0, "wscale": 1.6}]]:
		var sp: float = cfg[0]; var r: float = cfg[1]; var k := int(r / sp)
		var m := ShaderMaterial.new(); m.shader = sh
		m.set_shader_parameter("hmap", ht); m.set_shader_parameter("patch_noise", patch_tex); m.set_shader_parameter("grass_mask", _gmask_tex())
		m.set_shader_parameter("size", SIZE); m.set_shader_parameter("texn", float(n)); m.set_shader_parameter("water_h", WATER_H)
		m.set_shader_parameter("spacing", sp); var web := RenderingServer.get_current_rendering_method() == "gl_compatibility"
		m.set_shader_parameter("lift", (1.0 if comic else 1.15) if web else 1.0); m.set_shader_parameter("desat", 0.25 if web and comic else 0.0); m.set_shader_parameter("comic", 1.0 if comic else 0.0); m.set_shader_parameter("transl", 0.22); m.set_shader_parameter("rim", 0.04)
		for key in cfg[2]: m.set_shader_parameter(key, cfg[2][key])
		# Ring in 8×8 Kacheln → Gras hinter/neben der Kamera wird gar nicht erst berechnet (Frustum-Culling)
		var ring := Node3D.new(); add_child(ring)
		var tn := 5 if _handheld() and (2 * k) % 5 == 0 else 8   # Handy: weniger, größere Kacheln = weniger Zeichenaufrufe
		var tk := 2 * k / tn
		for ty in tn:
			for tx in tn:
				var i0 := -k + tx * tk; var j0 := -k + ty * tk
				var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh
				mm.instance_count = tk * tk
				var idx := 0
				for j in range(j0, j0 + tk):
					for i in range(i0, i0 + tk):
						mm.set_instance_transform(idx, Transform3D(Basis(), Vector3(i * sp, 0, j * sp))); idx += 1
				var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.custom_aabb = AABB(Vector3(i0 * sp - 1.0, -60, j0 * sp - 1.0), Vector3(tk * sp + 2.0, 120, tk * sp + 2.0))
				ring.add_child(mi)
		lawns.append([ring, m, sp * 4.0])

## Graslos-Maske (1 Pixel = 1 m): unter Häusern, Langhäusern usw. wächst kein Gras durch den Boden
var terrain_mat: ShaderMaterial
var roads                # roads.gd (Straßennetz, Reisende)
var siege                # siege.gd (Katapulte)
var siegeworks           # siegeworks.gd (eigene Rammböcke, Leitern, Katapulte)
## Kreis ohne Gras, ohne sofortiges Hochladen (für viele Punkte, danach grass_commit())
func no_grass_px(c: Vector3, r: float) -> void:
	_gmask_tex()
	var ri := int(ceil(r))
	for j in range(-ri, ri + 1):
		for i in range(-ri, ri + 1):
			if i * i + j * j > r * r: continue
			var px := int(c.x + i + SIZE * 0.5); var pz := int(c.z + j + SIZE * 0.5)
			if px >= 0 and pz >= 0 and px < int(SIZE) and pz < int(SIZE): _gmask.set_pixel(px, pz, Color.BLACK)
func grass_commit() -> void: _gmask_t.update(_gmask)
var _gmask: Image
var _gmask_t: ImageTexture
func _gmask_tex() -> ImageTexture:
	if _gmask_t == null:
		_gmask = Image.create(int(SIZE), int(SIZE), false, Image.FORMAT_L8); _gmask.fill(Color.WHITE)
		_gmask_t = ImageTexture.create_from_image(_gmask)
	return _gmask_t
func no_grass(c: Vector3, half: Vector2, rot := 0.0, col := Color.BLACK) -> void:   # col WHITE = Gras wächst wieder (Abriss)
	_gmask_tex()
	var r := int(ceil(half.length())) + 1; var b := Basis(Vector3.UP, -rot)
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var q := b * Vector3(i, 0, j)
			if absf(q.x) > half.x or absf(q.z) > half.y: continue
			var px := int(c.x + i + SIZE * 0.5); var pz := int(c.z + j + SIZE * 0.5)
			if px >= 0 and pz >= 0 and px < int(SIZE) and pz < int(SIZE): _gmask.set_pixel(px, pz, col)
	_gmask_t.update(_gmask)

func _lawn_follow() -> void:
	var c := get_viewport().get_camera_3d()
	if c == null: return
	var cp := c.global_position
	for l in lawns:
		var s: float = l[2]
		(l[0] as Node3D).global_position = Vector3(floor(cp.x / s) * s, 0, floor(cp.z / s) * s)
		(l[1] as ShaderMaterial).set_shader_parameter("cam_pos", cp)

# ---------- Spieler ----------
func _build_player() -> void:
	player = CharacterBody3D.new(); player.set_script(load("res://scripts/player.gd"))
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8; cs.shape = cap; cs.position.y = 0.9
	player.add_child(cs)
	cam = Camera3D.new(); cam.fov = float(opt("fov")); cam.far = 600.0; add_child(cam); cam.current = true
	player.position = Vector3(0, h(0, 0) + 0.2, 6) if world_seed == 0 else Vector3(HUT_POS.x + 1.0, h(HUT_POS.x + 1.0, HUT_POS.z + 3.0) + 0.3, HUT_POS.z + 3.0)
	add_child(player)
	# Aussehen aus der Charakter-Erstellung (neues Spiel) bzw. aus dem Spielstand
	player_look = {"male": true, "hair": "SimpleParted", "beard": true, "hair_color": "dunkelbraun", "name": "Ansgar"}
	if FileAccess.file_exists("user://new_look.json"):
		var nl = JSON.parse_string(FileAccess.get_file_as_string("user://new_look.json"))
		if typeof(nl) == TYPE_DICTIONARY:
			player_look = nl
			if nl.has("fc"): Engine.set_meta("new_fc", int(nl["fc"]))   # Fraktionsfarbe aus der Erstellung → Wappen (realm.gd)
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://new_look.json"))
	elif FileAccess.file_exists(load("res://scripts/survival.gd").path()):
		var sv = load("res://scripts/survival.gd").read_save()
		if typeof(sv) == TYPE_DICTIONARY and sv.has("look"): player_look = sv["look"]
	var lk: Dictionary = player_look.duplicate(); lk["outfit"] = "Peasant"
	player.setup(cam, lk)
	player.update_cam()

func _build_hud() -> void:
	var cl := CanvasLayer.new(); add_child(cl)
	var UT = load("res://scripts/ui_theme.gd")
	# Info-Chips: Tag/Jahreszeit/Uhrzeit und Münzen
	var chips := HBoxContainer.new(); hud_chips = chips; chips.position = Vector2(16, 16); chips.add_theme_constant_override("separation", 8); cl.add_child(chips)
	for k in ["day", "coin"]:
		var pc := PanelContainer.new(); pc.add_theme_stylebox_override("panel", UT.sb("pill", 14, Vector4(8, 2, 14, 2))); chips.add_child(pc)
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); pc.add_child(h)
		var ic := TextureRect.new(); ic.custom_minimum_size = Vector2(24, 24); ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; ic.texture = UT.icon("_sun" if k == "day" else "_coin"); h.add_child(ic)
		var l := Label.new(); l.add_theme_font_size_override("font_size", 17); l.add_theme_font_override("font", UT.font_bold())
		l.add_theme_color_override("font_color", UT.TEXT); h.add_child(l)
		hud_chip[k] = [ic, l]
	hud = Label.new(); hud.position = Vector2(18, 180); hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_theme_font_size_override("font_size", 16); hud.add_theme_color_override("font_color", UT.TEXT)
	var hsb := StyleBoxFlat.new(); hsb.bg_color = Color(0.07, 0.09, 0.14, 0.62); hsb.set_corner_radius_all(10)   # lesbar auf hellem Gras und Himmel
	hsb.content_margin_left = 10; hsb.content_margin_right = 12; hsb.content_margin_top = 5; hsb.content_margin_bottom = 6
	hud.add_theme_stylebox_override("normal", hsb); hud.add_theme_constant_override("line_spacing", 2)
	cl.add_child(hud)
	perf_lbl = Label.new(); perf_lbl.visible = false; perf_lbl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	perf_lbl.add_theme_font_size_override("font_size", 11); perf_lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	perf_lbl.add_theme_constant_override("outline_size", 3); perf_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6)); cl.add_child(perf_lbl)

func _unhandled_input(e: InputEvent) -> void:
	# F12: Bildschirmfoto in den Bilder-Ordner (für Rückmeldungen an Claude)
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_F1, KEY_F2, KEY_F3, KEY_F4]:
		set_quality([KEY_F1, KEY_F2, KEY_F3, KEY_F4].find(e.keycode))
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F9: perf_on = not perf_on
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F10 and admin: admin.open()
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_M: map.toggle()
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F10:
		surv.save_game(); get_tree().quit()
	if e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_TAB or e.keycode == KEY_I): build.cancel(); ui.toggle()
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_X and target.get("k", "") == "piece" and surv.equipped() == "ham" and not ui.open:
		build.demolish(target["i"])
	if e is InputEventKey and e.pressed and not e.echo and e.keycode >= KEY_1 and e.keycode <= KEY_9: surv.select(e.keycode - KEY_1)
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F11:
		var w := get_window(); w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F12:
		var dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES) + "/Kingdawn"
		DirAccess.make_dir_recursive_absolute(dir)
		var f := dir + "/kingdawn_%d.png" % Time.get_unix_time_from_system()
		get_viewport().get_texture().get_image().save_png(f)
		hud.text = "Foto gespeichert: " + f; hud.visible = true; foto_t = 3.0

func _notification(what: int) -> void:
	# iPhone: App in den Hintergrund = kann jederzeit beendet werden. Auf dem Titelbild gibt es nichts zu sichern.
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED] and surv and title and title.mode != "title": surv.save_game()

## Menü offen: Welt dahinter weich unscharf (wie in großen Spielen), nur ab Stufe Mittel
var _dof := 0.0
var look2 := OS.get_environment("LOOK") != "1"   # Grafik v2 (Rustic Medieval) – Standard seit 3.39 (Freigabe 18.12.), LOOK=1 = alter Look
var comic := OS.get_environment("STYLE") != "soft"   # Comic-Look wie Version 1.43 (Standard seit 3.33); STYLE=soft = alter weicher Look
var paint_ground := OS.get_environment("GROUND") != "photo"   # gemalter Boden ist Standard; GROUND=photo = alter Fotoboden
func _menu_blur(dt: float) -> void:
	if cam == null: return
	var want: float = 1.0 if quality >= 1 and (ui.open or (title and title.mode == "pause")) else 0.0
	if comic: want = 0.0
	_dof = move_toward(_dof, want, dt * 4.0)
	if _dof <= 0.001:
		if cam.attributes: cam.attributes.dof_blur_far_enabled = false
		return
	if cam.attributes == null: cam.attributes = CameraAttributesPractical.new()
	var a := cam.attributes as CameraAttributesPractical
	a.dof_blur_far_enabled = true; a.dof_blur_far_distance = 1.5; a.dof_blur_far_transition = 5.0; a.dof_blur_amount = 0.11 * _dof

## Kampfanzeige (Web v1.67): 5 s nach jedem Treffer „Kampf“ oben in der Mitte
var combat_t := 0.0
var _cmb: Control
func _combat_badge(dt: float) -> void:
	combat_t = maxf(0.0, combat_t - dt)
	if _cmb == null:
		if combat_t <= 0.0: return
		_cmb = ui.badge(tr("Kampf"), Color(1.0, 0.42, 0.32)); hud.get_parent().add_child(_cmb)
		_cmb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb.visible = combat_t > 0.0 and not player_dead
	if _cmb.visible: _cmb.position = Vector2((get_viewport().get_visible_rect().size.x - _cmb.size.x) * 0.5, 44.0 + safe_ins().y)

## Mondscheibe am Nachthimmel (bei Blutmond rot). Steht tiefer als das Mondlicht, damit man sie auch beim
## normalen Blick nach vorn sieht.
var moon_disc: MeshInstance3D
var moon_dir := Vector3(-0.56, 0.47, -0.68).normalized()
func _moon_disc_make() -> void:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var r := Vector2(x - 63.5, y - 63.5).length() / 63.5
			var disc := clampf((0.62 - r) * 40.0, 0.0, 1.0)   # scharfe Scheibe
			var glow := pow(clampf(1.0 - r, 0.0, 1.0), 2.2) * 0.55   # Hof
			var mare := 0.0   # weiche „Meere“ (dunklere Flecken)
			for bl in [[52.0, 50.0, 14.0], [76.0, 60.0, 11.0], [62.0, 80.0, 9.0], [44.0, 74.0, 7.0]]:
				mare += exp(-(pow(x - bl[0], 2.0) + pow(y - bl[1], 2.0)) / (2.0 * bl[2] * bl[2]))
			var spot := 1.0 - 0.22 * clampf(mare, 0.0, 1.0) * disc
			img.set_pixel(x, y, Color(spot, spot, spot, clampf(disc + glow, 0.0, 1.0)))
	moon_disc = MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(150, 150); moon_disc.mesh = qm
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.albedo_texture = ImageTexture.create_from_image(img); m.disable_fog = true; m.disable_receive_shadows = true
	moon_disc.material_override = m; moon_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; moon_disc.extra_cull_margin = 2000.0
	add_child(moon_disc)

func _moon_disc_update() -> void:
	if moon_disc == null: return
	var c := get_viewport().get_camera_3d()
	var night: float = 1.0 - clampf(sin((tod - 0.25) * TAU) * 2.0 + 0.35, 0.0, 1.0)
	moon_disc.visible = c != null and night > 0.01
	if not moon_disc.visible: return
	var dist: float = c.far * 0.85   # innerhalb der Sichtweite, sonst wird die Scheibe weggeschnitten
	moon_disc.global_position = c.global_position + moon_dir * dist; moon_disc.scale = Vector3.ONE * (dist / 1500.0)
	var bl: bool = events != null and events.blood
	(moon_disc.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.32, 0.22, night) if bl else Color(0.92, 0.95, 1.0, night * 0.95)

## Web: Cloud-Stand nachladen (läuft neben dem Titel, blockiert nichts); danach Titel neu, damit „Weiter“ erscheint
func _cloud_title() -> void:
	if await surv.cloud_pull(get_tree()) and title.mode == "title": title.show_title()
## Autospeichern alle 2 Minuten (Browser hat kein „Beenden“: App zu = sonst alles weg)
var _autosave_t := 0.0
func _autosave(dt: float) -> void:
	if (title and title.mode != "") or not OS.get_cmdline_user_args().is_empty(): return   # nicht in Tests
	_autosave_t += dt
	if _autosave_t >= 120.0 and surv.hp > 0.0: _autosave_t = 0.0; surv.save_game()
## Leistungstest (Pausenmenü): misst die Bildzeit mit und ohne die teuren Bestandteile, Ergebnis als Fenster (Screenshot schicken)
var benching := false
func bench() -> void:
	if benching: return
	benching = true
	var fps0 := Engine.max_fps; Engine.max_fps = 0
	var vp := get_viewport()
	var res := []
	var meas := func(nm: String) -> void:
		await get_tree().create_timer(1.2).timeout   # Shader-Umbau abwarten
		var ts := []; var sp := 0.0
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 2500:
			var a := Time.get_ticks_usec(); await get_tree().process_frame; ts.append((Time.get_ticks_usec() - a) / 1000.0)
			sp += (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
		ts.sort()
		res.append([nm, ts[ts.size() / 2], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), sp / ts.size()])
	toast(tr("Leistungstest läuft (ca. 50 s) – nicht bewegen"))
	await meas.call("Alles")
	for l in lawns: (l[0] as Node3D).visible = false
	await meas.call("Ohne Gras")
	for l in lawns: (l[0] as Node3D).visible = true
	if lawns.size() == 2: (lawns[1][0] as Node3D).visible = quality >= 1
	sun.shadow_enabled = false; await meas.call("Ohne Schatten"); sun.shadow_enabled = true
	var gl := env.glow_enabled; env.glow_enabled = false; await meas.call("Ohne Leuchten"); env.glow_enabled = gl
	var fg := env.fog_enabled; env.fog_enabled = false; await meas.call("Ohne Nebel"); env.fog_enabled = fg
	var vis := []
	for v2 in veg: vis.append((v2[0] as Node3D).visible); (v2[0] as Node3D).visible = false
	await meas.call("Ohne Pflanzen")
	for i in veg.size(): (veg[i][0] as Node3D).visible = vis[i]
	vp.scaling_3d_scale = 0.5; await meas.call("Halbe Auflösung"); vp.scaling_3d_scale = 1.0
	var pfx := find_children("*", "CPUParticles3D", true, false)
	var pm := []
	for p in pfx: pm.append(p.process_mode); p.process_mode = Node.PROCESS_MODE_DISABLED
	await meas.call("Ohne Partikel")
	for i in pfx.size(): if is_instance_valid(pfx[i]): pfx[i].process_mode = pm[i]
	creatures.process_mode = Node.PROCESS_MODE_DISABLED; settlers.process_mode = Node.PROCESS_MODE_DISABLED
	await meas.call("Ohne Figuren")
	creatures.process_mode = Node.PROCESS_MODE_INHERIT; settlers.process_mode = Node.PROCESS_MODE_INHERIT
	var cls := get_children().filter(func(c): return c is CanvasLayer and (c as CanvasLayer).visible)
	for c in cls: (c as CanvasLayer).visible = false; c.process_mode = Node.PROCESS_MODE_DISABLED
	await meas.call("Ohne Oberfläche")
	for c in cls: (c as CanvasLayer).visible = true; c.process_mode = Node.PROCESS_MODE_INHERIT
	realm.visible = false; realm.process_mode = Node.PROCESS_MODE_DISABLED
	await meas.call("Ohne Orte")
	realm.visible = true; realm.process_mode = Node.PROCESS_MODE_INHERIT
	for t in terrain_tiles: if is_instance_valid(t): (t as Node3D).visible = false
	await meas.call("Ohne Gelände")
	for t in terrain_tiles: if is_instance_valid(t): (t as Node3D).visible = true
	# Untergrenze: ganze 3D-Welt aus (Spieler, Kamera und Oberfläche bleiben) = was Browser + Engine pro Bild mindestens kosten
	var w3 := get_children().filter(func(c): return c is Node3D and (c as Node3D).visible and c != player and c != cam and not (c is WorldEnvironment) and not (c is DirectionalLight3D))
	w3 = w3.filter(func(c): return not c.has_method("die"))   # kurzlebige Effekte nicht anfassen
	for c in w3: (c as Node3D).visible = false; c.process_mode = Node.PROCESS_MODE_DISABLED
	creatures.process_mode = Node.PROCESS_MODE_DISABLED; settlers.process_mode = Node.PROCESS_MODE_DISABLED
	await meas.call("Leere Welt")
	for c in w3:
		if is_instance_valid(c): (c as Node3D).visible = true; c.process_mode = Node.PROCESS_MODE_INHERIT
	creatures.process_mode = Node.PROCESS_MODE_INHERIT; settlers.process_mode = Node.PROCESS_MODE_INHERIT
	Engine.max_fps = fps0
	benching = false
	var dpr := str(JavaScriptBridge.eval("window.devicePixelRatio", true)) if OS.has_feature("web") else "1"
	var body: VBoxContainer = ui.window(tr("Leistungstest"), "_research", 560.0, "%d×%d px · DPR %s · Grafik %s" % [vp.get_visible_rect().size.x, vp.get_visible_rect().size.y, dpr, QN[quality]])
	for r in res:
		var lb: Label = ui.lbl("%s:  %.1f ms  (%d FPS)  ·  %d Aufrufe" % [tr(r[0]), r[1], int(1000.0 / maxf(r[1], 1.0)), r[2]], 16)
		lb.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; body.add_child(lb)
	body.add_child(ui.lbl(tr("Bitte Screenshot davon schicken."), 14))

var _mp_us := 0
func _process(dt: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_process_body(dt)
	_mp_us += Time.get_ticks_usec() - _t0
## Partikel-LOD: Rauch/Feuer (CPU-Partikel) werden auf dem Handy-Browser sonst alle jedes Bild auf dem Prozessor gerechnet, auch 200 m entfernt
const PFX_R := 60.0
var _pfx := []
var _pfx_t := 0.0
func _pfx_add(n: Node) -> void:
	if n is CPUParticles3D: _pfx.append(n)
func _pfx_tick(dt: float) -> void:
	_pfx_t -= dt
	if _pfx_t > 0.0 or cam == null: return
	_pfx_t = 0.4
	var cp := cam.global_position
	for i in range(_pfx.size() - 1, -1, -1):
		var p = _pfx[i]
		if not is_instance_valid(p): _pfx.remove_at(i); continue
		if (p as CPUParticles3D).one_shot or not (p as Node3D).is_inside_tree(): continue
		var off: bool = (p as Node3D).global_position.distance_to(cp) > PFX_R
		if off != (p.process_mode == Node.PROCESS_MODE_DISABLED):
			p.process_mode = Node.PROCESS_MODE_DISABLED if off else Node.PROCESS_MODE_INHERIT
			(p as GeometryInstance3D).visibility_range_end = PFX_R + 5.0
## Horizont vor jedem Bild nachführen – auch in Titel/Startwahl, wo das Spiel pausiert ist (sonst blieb dort der grüne Bergfuß sichtbar)
func _horizon_follow() -> void:
	if not is_instance_valid(horizon) or not is_instance_valid(cam): return
	horizon.global_position = Vector3(cam.global_position.x, 0.0, cam.global_position.z)   # wandert mit wie ein Himmel
	if vox:   # Würfelberge: je höher die Kamera, desto tiefer im Dunst der Bergfuß (von oben sieht man sonst den Weltrand)
		var vc := get_viewport().get_camera_3d(); var cy: float = vc.global_position.y if vc else cam.global_position.y   # echte Bildkamera (Startwahl, Testbilder)
		var ft := lerpf(-6.0, 26.0, clampf((cy - 6.0) / 20.0, 0.0, 1.0))
		if not is_equal_approx(ft, _hz_foot):
			_hz_foot = ft
			for c in horizon.get_children(): (c as MeshInstance3D).material_override.set_shader_parameter("foot", ft)

func _process_body(dt: float) -> void:
	_pfx_tick(dt)
	_imp_season(dt)
	_autosave(dt)
	_lure_tick(dt)
	if player: RenderingServer.global_shader_parameter_set("player_head", player.global_position + Vector3(0, 1.1, 0))   # Blätter vor der Figur ausdünnen
	_moon_disc_update()

	_combat_badge(dt)
	_menu_blur(dt)
	_auto_quality(dt)
	_lawn_follow()
	_tstream_t -= dt
	if _tstream_t <= 0.0: _tstream_t = 0.25; _terrain_stream()
	clock += dt
	if int(clock * 2.0) != int((clock - dt) * 2.0): _res_regrow()
	if player and surv:
		var fwd := Basis(Vector3.UP, player.yaw if player.first_person else player.model_yaw) * Vector3(0, 0, -1)
		target = {} if (stealth and stealth.busy) or fahrt.an() else find_target(player.global_position, fwd)
		if target.is_empty() and not (stealth and stealth.busy) and not fahrt.an(): target = find_target(player.global_position, Basis(Vector3.UP, player.yaw) * Vector3(0, 0, -1))
		if build.ghost == null:
			var fp: String = fahrt.prompt() if fahrt.an() else (fishing.prompt() if fishing else "")
			if fp == "" and (boat.on or target.is_empty() or target.get("k", "") == "water"): fp = boat.prompt()
			if fp == "" and surv.equipped() == "rod" and fishing.can_cast(): fp = "E  Angel auswerfen"
			if fp == "" and ride.prompt() != "" and target.is_empty(): fp = ride.prompt()
			ui.set_prompt("" if ui.open else (fp if fp != "" else target_text(target)))
	tod = fmod(tod + dt * tod_speed * (60.0 if Input.is_key_pressed(KEY_T) else 1.0), 1.0)
	_apply_tod()
	foto_t -= dt
	if hud and foto_t <= 0.0:
		var hh := int(tod * 24.0); var mn := int(fmod(tod * 1440.0, 60.0))
		if not hud_chip.is_empty():
			hud_chip["day"][1].text = "Tag %d · %s · %02d:%02d" % [creatures.day, tr(seasons.name_now()), hh, mn] + ("" if weather == null or weather.state == 0 else " · " + tr(weather.name_now())) + (" · " + tr("Überladen") if surv.overloaded() else "")
			hud_chip["day"][0].texture = load("res://scripts/ui_theme.gd").icon("_sun" if is_day() else "_moon")
			hud_chip["coin"][1].text = str(surv.count("coin"))
			var ins := safe_ins(); hud_chips.position = Vector2(16 + ins.x, 16 + ins.y)
			# Münzen unter der runden Minikarte (wie im Entwurf)
			var cc: Control = hud_chip["coin"][1].get_parent().get_parent()
			if cc.get_parent() == hud_chips: cc.reparent(hud_chips.get_parent())
			var vs := get_viewport().get_visible_rect().size
			cc.position = Vector2(14 + ins.x + 52 - cc.size.x / 2.0, 52 + ins.y + 112)   # unter der Minikarte (oben links wie 1.43)
			cc.visible = hud_chips.visible
		# Info-Zeile: nur Warnungen, Hilfe in den ersten Minuten und Leistungswerte
		var lines := []
		if seasons.cold: lines.append(tr("Dir ist kalt! (Wollmantel/Feuer)"))
		if clock < 150.0 and bool(opt("hints")):
			if pad.active: lines.append(PAD_HELP_PS if pad.ps() else PAD_HELP_XB)
			elif touch and touch.on: lines.append(tr("Linker Daumen laufen · rechter Daumen umsehen · Werkzeug unten antippen"))
			else: lines.append(tr("WASD · Shift rennen · E/Klick benutzen · Rechtsklick blocken · 1–9 Werkzeug · Tab Menü · M Karte · Esc Pause") + ("  ·  H Pferd" if ride.has_horse() else "") + ("  ·  H Dampfwagen" if surv.owns("scar") else ""))
		perf_lbl.visible = perf_on and ui.visible and not ui.open
		if perf_lbl.visible:   # eine kleine Zeile in der Ecke, nie mitten im Bild
			perf_lbl.text = "%d FPS · %.1f ms · %d Aufrufe · %.1f Mio · %s %d %%" % [Engine.get_frames_per_second(), 1000.0 / maxf(Engine.get_frames_per_second(), 1.0), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, QN[quality], int(get_viewport().scaling_3d_scale * 100.0)]
			var ins3 := safe_ins(); perf_lbl.position = Vector2(10.0 + ins3.x, get_viewport().get_visible_rect().size.y - 18.0)
		hud.text = "\n".join(lines)
		hud.visible = hud.text != "" and ui.visible and not ui.open and not (map and map.visible)
		if hud.visible:
			var ins2 := safe_ins(); var vs2 := get_viewport().get_visible_rect().size
			hud.position = Vector2(18 + ins2.x, vs2.y - ins2.w - 150 - hud.size.y) if not (touch and touch.on) else Vector2(vs2.x * 0.5 - hud.size.x * 0.5, ui.prompt_box.position.y - 78.0 - hud.size.y)   # über „Entdeckt!“ und der Aufforderung

# ---------- Testbilder (nur für Claude) ----------
## Dörfer von oben und vom Boden (Anlage-Formen prüfen)
func _dorfshots(path: String) -> void:
	await get_tree().create_timer(3.0).timeout
	while imp and (imp.baking or not _imp_ready): await get_tree().process_frame
	hud.visible = false; ui.visible = false; player.set_physics_process(false)
	creatures.process_mode = Node.PROCESS_MODE_DISABLED
	var vs: Array = realm.places.filter(func(p): return p["t"] == "v" and not p.has("work"))
	if OS.get_environment("KD_WEAR") != "":   # Kleidung am Spieler: von vorn/hinten, Inventar mit Ausrüstung, Ego-Ärmel
		player.set_physics_process(true); player.set_first_person(false)   # am Startplatz (frei, kein Haus im Bild)
		for t in ["arm", "arm2", "hat", "coat", "shield", "boot", "amu", "wsk", "sword"]: surv.give_tool(t)
		player.set_tool("sword")
		for i in 2:
			await get_tree().create_timer(1.5).timeout
			player.set_physics_process(false)
			var mp: Vector3 = player.global_position + Vector3(0, 1.0, 0)
			var dir := Vector3(-sin(player.model_yaw), 0, -cos(player.model_yaw)) * (1.0 if i == 0 else -1.0)
			cam.global_position = mp + dir * 3.2 + Vector3(0, 0.5, 0); cam.look_at(mp)
			await get_tree().create_timer(0.5).timeout
			_shot(path + "_wear_%d.png" % i)
			player.set_physics_process(true)
			if i == 0: player.set_tool("bow")   # Bogen: Schild wandert auf den Rücken
		player.set_tool("sword")
		ui.visible = true; ui.tab = 0; ui.toggle()
		await get_tree().create_timer(1.5).timeout
		_shot(path + "_wear_inv.png")
		ui.toggle(); ui.visible = false
		player.set_first_person(true); hud.visible = true
		await get_tree().create_timer(1.2).timeout
		_shot(path + "_wear_ego.png")
		get_tree().quit(); return
	if OS.get_environment("KD_EGO") != "":   # Ego-Sicht: Arm mit verschiedenen Werkzeugen
		hud.visible = true
		var c0: Vector3 = vs[0]["pos"] + Vector3(6, 0, 6); c0.y = h(c0.x, c0.z)
		player.global_position = c0; player.set_physics_process(true)
		for t in (OS.get_environment("KD_EGO").split(",") if OS.get_environment("KD_EGO").length() > 1 else ["axe", "pick", "sword", "hoe", "ham", "torch"]):
			player.set_tool(t); player.set_first_person(true)
			await get_tree().create_timer(1.0).timeout
			_shot(path + "_ego_%s.png" % t)
		get_tree().quit(); return
	if OS.get_environment("KD_LAGER") != "":   # Banditenlager und Burgen: von oben und schräg
		var tg := []
		for cp in creatures.camps: tg.append(["lager", cp["pos"], cp])
		for pl in realm.places: if pl["t"] == "f" and tg.size() < 6 and not OS.get_environment("KD_LAGER") in ["lager", "zelt"]: tg.append(["burg", pl["pos"], pl])
		for i in tg.size():
			var q: Vector3 = tg[i][1]; var big: bool = tg[i][0] == "burg"
			player.global_position = q + Vector3(0, 300, 0)
			if OS.get_environment("KD_LAGER") == "zelt":   # nur Nahaufnahmen der Zelte
				if i > 1: break
			else:
				cam.global_position = q + Vector3(0.1, 55.0 if big else 34.0, 0); cam.look_at(q); env.fog_enabled = false
				await get_tree().create_timer(1.5).timeout
				_shot(path + "_%s%d_oben.png" % [tg[i][0], i])
			var o := Vector3(1, 0, 0.6).normalized() * (34.0 if big else 17.0)
			cam.global_position = q + o + Vector3(0, h(q.x + o.x, q.z + o.z) - q.y + (14.0 if big else 5.5), 0); cam.look_at(q + Vector3(0, 1.0, 0)); env.fog_enabled = true
			await get_tree().create_timer(1.2).timeout
			if OS.get_environment("KD_LAGER") != "zelt": _shot(path + "_%s%d_schraeg.png" % [tg[i][0], i])
			if not big and is_instance_valid(tg[i][2]["node"]) and not tg[i][2]["node"].get_meta("tents", []).is_empty():   # Nahaufnahme Zelt und Feuer
				var tq: Vector3 = tg[i][2]["node"].get_meta("tents")[0]
				var dv2: Vector3 = (tq - q); dv2.y = 0; var sd2 := Vector3(-dv2.z, 0, dv2.x).normalized()
				var cp3: Vector3 = q + dv2 * 0.35 + sd2 * 3.2
				cam.global_position = cp3 + Vector3(0, h(cp3.x, cp3.z) - q.y + 1.7, 0); cam.look_at(tq + Vector3(0, 0.9, 0))
				await get_tree().create_timer(1.2).timeout
				_shot(path + "_%s%d_zelt.png" % [tg[i][0], i])
			if big:   # im Burghof: vom Bergfried zum Tor
				var dv: Vector3 = (tg[i][2]["door"] - q); dv.y = 0; dv = dv.normalized()
				var cp2: Vector3 = q - dv * 4.0; cam.global_position = cp2 + Vector3(0, h(cp2.x, cp2.z) - q.y + 6.0, 0); cam.look_at(q + dv * 12.0 + Vector3(0, h(q.x, q.z) - q.y, 0))
				await get_tree().create_timer(1.2).timeout
				_shot(path + "_%s%d_hof.png" % [tg[i][0], i])
		get_tree().quit(); return
	if OS.get_environment("KD_MARKT") != "":   # Prüfung: keine Haustür und kein Haus am Marktstand
		for pl in vs:
			var c: Vector3 = pl["pos"]; var u := Vector3(cos(float(pl["a0"]) + PI / 10.0), 0, sin(float(pl["a0"]) + PI / 10.0)); var v := Vector3(-u.z, 0, u.x)
			var md := 99.0; var mh := 99.0
			for k in 2:
				var sp: Vector3 = c - v * 3.7 + u * (2.7 if k == 0 else -2.7)
				for ln in pl.get("lanes", []): md = minf(md, Vector2(ln[0].x - sp.x, ln[0].z - sp.z).length())
				for hl in pl["hl"]:
					if is_instance_valid(hl[0]): mh = minf(mh, Vector2(hl[0].global_position.x - sp.x, hl[0].global_position.z - sp.z).length())
			print("MARKT ", pl["nm"], " Tür ", snappedf(md, 0.1), " m, Hausmitte ", snappedf(mh, 0.1), " m")
		get_tree().quit(); return
	for i in (0 if OS.get_environment("KD_LEBEN") != "" else mini(vs.size(), 6)):
		var pl: Dictionary = vs[i]; var c: Vector3 = pl["pos"]
		print("DORF %d %s Form %s Häuser %d Stufe %d Notplätze %d" % [i, pl["nm"], pl.get("layout", "?"), pl["houses"], pl["stage"], pl.get("layout_fb", 0)])
		var st0: Array = pl.get("streets", [[]])[0]
		print("  Straße Punkte ", st0.size(), " Maske Mitte ", roads.mask.get_pixel(int(c.x + SIZE * 0.5), int(c.z + SIZE * 0.5)).r if roads else -1.0, " bei Punkt1 ", roads.mask.get_pixel(int(st0[1].x + SIZE * 0.5), int(st0[1].z + SIZE * 0.5)).r if st0.size() > 1 else -1.0)
		if pl["wall"]:
			var ms: Array = (pl["wall"] as Node3D).find_children("*", "GeometryInstance3D", true, false)
			var m0: GeometryInstance3D = ms[0]
			print("  Mauer: ", ms.size(), " Teile; erstes ", m0.name, " sichtbar ", m0.is_visible_in_tree(), " Bereich ", m0.visibility_range_begin, "-", m0.visibility_range_end, " Lage ", Vector3i(m0.global_position), " Dorf ", Vector3i(c))
		player.global_position = c + Vector3(0, 300, 0)
		cam.global_position = c + Vector3(0.1, 62, 0); cam.look_at(c); env.fog_enabled = false
		await get_tree().create_timer(1.5).timeout
		_shot(path + "_%d_oben.png" % i)
		var uu := Vector3(cos(float(pl["a0"]) + PI / 10.0), 0, sin(float(pl["a0"]) + PI / 10.0))
		var gp: Vector3 = c + uu * 19.0; gp.y = h(gp.x, gp.z) + 2.0
		cam.global_position = gp; cam.look_at(c - uu * 10.0 + Vector3(0, h(c.x, c.z) - gp.y + 2.0, 0)); env.fog_enabled = true
		await get_tree().create_timer(1.5).timeout
		_shot(path + "_%d_boden.png" % i)
		if i < 2:   # Nahaufnahme: Häuser auf Dachhöhe (Dächer, Schornsteine, Stufen)
			for hi in mini(pl["hl"].size(), 2):
				var hn: Node3D = pl["hl"][hi][0]
				if not is_instance_valid(hn): continue
				var hp: Vector3 = hn.global_position; var off := hn.global_transform.basis.z * 7.0 + hn.global_transform.basis.x * 5.0
				cam.global_position = hp + off + Vector3(0, 4.0, 0); cam.look_at(hp + Vector3(0, 2.0, 0))
				await get_tree().create_timer(1.0).timeout
				_shot(path + "_%d_nah%d.png" % [i, hi])
	if OS.get_environment("KD_LEBEN") != "":   # Dorfleben: Bewohner eine Weile arbeiten lassen, zählen, Bild vom Platz
		var pl0: Dictionary = vs[0]; var c0: Vector3 = pl0["pos"]
		player.global_position = c0 + Vector3(0, 0, 3); player.set_physics_process(false)
		Engine.time_scale = 4.0
		for k in 3:
			await get_tree().create_timer(10.0 * Engine.time_scale).timeout
			var cnt := {}
			for n in pl0["npcs"]:
				if is_instance_valid(n): var kk: String = String(n.vwork.get("k", "baum" if not n.vwork.is_empty() else "-")); cnt[kk] = cnt.get(kk, 0) + 1
			print("LEBEN t=", k * 10, " ", cnt, " Plätze ", pl0.get("spots", []).size())
			if k >= 1:
				var uu := Vector3(cos(float(pl0["a0"]) + PI / 10.0), 0, sin(float(pl0["a0"]) + PI / 10.0))
				var gp: Vector3 = c0 + uu * 9.0 + Vector3(0, h(c0.x, c0.z) - c0.y + 3.0, 0)
				cam.global_position = gp; cam.look_at(c0 + Vector3(0, 1.0, 0))
				Engine.time_scale = 1.0; await get_tree().create_timer(0.5).timeout
				_shot(path + "_leben%d.png" % k); Engine.time_scale = 4.0
	get_tree().quit()

func _shots(path: String) -> void:
	hud.visible = false
	var views := [[Vector3(0, 2.2, 6), Vector3(10, 1.5, -20)], [Vector3(20, 8, 60), Vector3(48, -1, 36)], [Vector3(-30, 20, -40), Vector3(10, 0, 10)], [Vector3(6, 1.0, 2), Vector3(8, 0.6, -4)], "spieler", "huette", "huette2", "oben", "start", "burg", "dorf", "burg2", "dorfnah", "burghof"]
	player.set_physics_process(false)
	for i in views.size():
		if not shot_views.is_empty() and not shot_views.has(i): continue
		var v = views[i]
		if v is String and v == "oben":   # ganze Welt von oben (Orte, Burgen, Straßen)
			cam.global_position = Vector3(0, SIZE * 0.95, 1); cam.look_at(Vector3.ZERO); cam.far = SIZE * 3.0; env.fog_enabled = false; ui.visible = false; if player._vm: player._vm.visible = false
		elif v is String and (v == "burg" or v == "dorf" or v == "burg2"):   # erste Burg / erstes Dorf von außen
			var ps: Array = realm.places.filter(func(q): return q["t"] == ("v" if v == "dorf" else "f"))
			if ps.size() > (1 if v == "burg2" else 0):
				var pl: Dictionary = ps[1 if v == "burg2" else 0]
				var c: Vector3 = pl["pos"]; var dv: Vector3 = (pl.get("door", c + Vector3(0, 0, 30)) - c); dv.y = 0; dv = dv.normalized()
				var cp: Vector3 = c + dv * 46.0 + Vector3(-dv.z, 0, dv.x) * 16.0; cp.y = h(cp.x, cp.z) + 9.0
				cam.global_position = cp; cam.look_at(c + Vector3(0, 4, 0))
		elif v is String and (v == "dorfnah" or v == "burghof"):   # mitten im Dorf / im Burghof
			var ps: Array = realm.places.filter(func(q): return q["t"] == ("v" if v == "dorfnah" else "f"))
			var best: Dictionary = ps[0]
			for q in ps:
				if v == "dorfnah" and int(q.get("stage", 0)) > int(best.get("stage", 0)): best = q
			var c: Vector3 = best["pos"]
			var dv: Vector3 = (best.get("door", c + Vector3(0, 0, 30)) - c); dv.y = 0; dv = dv.normalized()
			cam.global_position = c + dv * (6.0 if v == "dorfnah" else 10.0) + Vector3(0, h(c.x, c.z) - c.y + 2.2, 0); cam.look_at(c - dv * 12.0 + Vector3(0, h(c.x, c.z) - c.y + 3.5, 0))
		elif v is String and v == "start":   # Startplatz der Zufallswelt
			var sp: Vector3 = start_xf().origin
			cam.global_position = sp + Vector3(5, 3.5, 5); cam.look_at(sp)
		elif v is String and v.begins_with("huette"):
			var hp: Vector3 = hut.global_position
			var fwd := hut.global_basis * Vector3(0, 0, 1)
			var side := hut.global_basis * Vector3(1, 0, 0)
			if v == "huette":
				cam.global_position = hp + fwd * 9.5 + side * 3.5 + Vector3(0, 2.6, 0); cam.look_at(hp + Vector3(0, 2.0, 0))
				player.global_position = hp + fwd * 3.6 + side * -0.3; player.global_position.y = h(player.global_position.x, player.global_position.z) + 0.05
				player.model_yaw = atan2(fwd.x, fwd.z); player.velocity = Vector3.ZERO; player._animate(0.016, Vector3.ZERO)
			else:
				cam.global_position = hp - fwd * 8.0 - side * 6.0 + Vector3(0, 5.0, 0); cam.look_at(hp + Vector3(0, 2.0, 0))
		elif v is String:   # Schulterkamera hinter der Spielerfigur, Figur läuft
			player.global_position = Vector3(2, h(2, 2) + 0.05, 2); player.yaw = 0.5; player.pitch = -0.12
			player.velocity = Vector3(-1.9, 0, -3.3); player.model_yaw = player.yaw; player._animate(0.016, Vector3.ZERO); player.update_cam()
		else:
			var p: Vector3 = v[0]; p.y += h(p.x, p.z)
			cam.global_position = p; cam.look_at(v[1] + Vector3(0, h(v[1].x, v[1].z), 0))
		_lawn_follow()
		for f in 8: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [path, i])
	get_tree().quit()


# ---------- Bäume fällen ----------
## Jeder Baum bekommt einen Stamm-Zylinder als Kollision (man läuft nicht mehr durch Bäume)
func _tree_bodies() -> void:   # nur noch das Suchraster; die Stämme zum Dagegenlaufen baut _koll_stream um den Spieler
	_tree_grid.clear()
	for i in trees.size():
		var o: Vector3 = trees[i]["t"].origin
		var key := Vector2i(floori(o.x / 8.0), floori(o.z / 8.0))
		if not _tree_grid.has(key): _tree_grid[key] = []
		_tree_grid[key].append(i)

func staemme(p: Vector3, r: float) -> Array:   # stehende Bäume im Umkreis r (höchstens 8 m)
	var out := []
	for x in range(floori((p.x - r) / 8.0), floori((p.x + r) / 8.0) + 1):
		for z in range(floori((p.z - r) / 8.0), floori((p.z + r) / 8.0) + 1):
			for i in _tree_grid.get(Vector2i(x, z), []): if trees[i]["alive"] and Vector2(trees[i]["t"].origin.x - p.x, trees[i]["t"].origin.z - p.z).length() < r: out.append(i)
	return out

static var _stamm := {}   # Dicke → gemeinsame Form
func _stamm_koerper(q: Vector2i) -> StaticBody3D:   # alle Baumstämme einer 32-m-Kachel
	var sb := StaticBody3D.new()
	for gz in range(q.y * 4, q.y * 4 + 4):
		for gx in range(q.x * 4, q.x * 4 + 4):
			for i in _tree_grid.get(Vector2i(gx, gz), []):
				var tr: Dictionary = trees[i]; var t: Transform3D = tr["t"]
				var r: float = snappedf((0.7 if String(tr["path"]).contains("JungleTree") else 0.28) * t.basis.get_scale().x, 0.05)   # Urwaldriese: dicker Stamm mit Brettwurzeln
				if not _stamm.has(r):
					var cy := CylinderShape3D.new(); cy.radius = r; cy.height = 4.0; _stamm[r] = cy
				var cs := CollisionShape3D.new(); cs.shape = _stamm[r]; cs.position = t.origin + Vector3(0, 2.0, 0)
				cs.disabled = not tr["alive"]; sb.add_child(cs); tr["body"] = cs
			for kt in kakteen.get(Vector2i(gx, gz), []):   # Säulenkakteen: fester Stamm (Kugelkakteen sind zu klein)
				if not kt["saeule"]: continue
				if not _stamm.has(0.3):
					var cy := CylinderShape3D.new(); cy.radius = 0.3; cy.height = 4.0; _stamm[0.3] = cy
				var cs := CollisionShape3D.new(); cs.shape = _stamm[0.3]; cs.position = kt["t"].origin + Vector3(0, 2.0, 0); sb.add_child(cs); kt["body"] = cs
	for gz in range(q.y * 8, q.y * 8 + 8):   # Felsen: fest, solange sie nicht abgebaut sind
		for gx in range(q.x * 8, q.x * 8 + 8):
			for i in res_grid.get(Vector2i(gx, gz), []):
				var rr: Dictionary = res[i]
				if rr["kind"] != "fels": continue
				var s: float = snappedf(rr["t"].basis.get_scale().x, 0.1); var key := "f%.1f" % s
				if not _stamm.has(key):
					var cy := CylinderShape3D.new(); cy.radius = FELS_R * s; cy.height = 0.95 * s; _stamm[key] = cy
				var cs := CollisionShape3D.new(); cs.shape = _stamm[key]; cs.position = rr["t"].origin + Vector3(0, 0.47 * s, 0)
				cs.disabled = not rr["alive"]; sb.add_child(cs); rr["body"] = cs
	for gz in range(q.y * 4, q.y * 4 + 4):   # Brunnen, Stände, Kisten …: was Bewohner umgehen, hält auch den Spieler auf
		for gx in range(q.x * 4, q.x * 4 + 4):
			for o in _obs_grid.get(Vector2i(gx, gz), []):
				if o.size() < 4 or floori(o[0].x / 8.0) != gx or floori(o[0].z / 8.0) != gz: continue
				var key := "o%.2f_%.1f" % [o[2], o[3]]
				if not _stamm.has(key):
					var cy := CylinderShape3D.new(); cy.radius = o[2]; cy.height = o[3] + 0.5; _stamm[key] = cy
				var cs := CollisionShape3D.new(); cs.shape = _stamm[key]; cs.position = Vector3(o[0].x, h(o[0].x, o[0].z) + o[3] * 0.5 - 0.25, o[0].z); sb.add_child(cs)
	return sb

## Körper der Kachel neu bauen, wenn neben dem Spieler etwas dazukommt oder verschwindet (Dorf wächst, Heer räumt auf)
func _fest_neu(p: Vector3) -> void:
	var q := Vector2i(floori(p.x / 32.0), floori(p.z / 32.0))
	if not _koll_baum.has(q) or _fest_offen.has(q): return
	_fest_offen[q] = true
	(func():
		_fest_offen.erase(q)
		if _koll_baum.has(q): _koll_baum[q].queue_free(); _koll_baum[q] = _stamm_koerper(q); add_child(_koll_baum[q])).call_deferred()
var _fest_offen := {}

const FELS_R := 0.8   # Radius eines Felsens bei Größe 1
func _fels_r(t: Transform3D) -> float: return FELS_R * t.basis.get_scale().x

## Stamm fest/durchlässig (gefällt); weit weg gibt es keinen Körper, dann zählt beim Bauen "alive"
func _baum_fest(tr: Dictionary, an: bool) -> void:
	if is_instance_valid(tr.get("body")): (tr["body"] as CollisionShape3D).disabled = not an

var _tree_grid := {}   # 8-m-Raster → Baum-Indizes (schnelle Suche statt alle Bäume je Bild)

## Baum vor dem Spieler (max. 2,4 m, grob in Blickrichtung)
func tree_in_front(pos: Vector3, fwd: Vector3) -> int:
	var best := -1; var bd := 2.4
	var near: Array = []
	var cx := floori(pos.x / 8.0); var cz := floori(pos.z / 8.0)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]: near.append_array(_tree_grid.get(Vector2i(cx + dx, cz + dz), []))
	for i in near:
		var tr: Dictionary = trees[i]
		if not tr["alive"]: continue
		var o: Vector3 = tr["t"].origin
		var d := Vector2(o.x - pos.x, o.z - pos.z)
		var dl := d.length()
		if dl < bd and (dl < 0.9 or d.normalized().dot(Vector2(fwd.x, fwd.z).normalized()) > 0.35):
			bd = dl; best = i
	return best

## Ein Axtschlag: Baum wackelt, nach 5 Schlägen fällt er
func chop_hit(i: int, from: Vector3, npc = null) -> void:
	var tr: Dictionary = trees[i]
	if not tr["alive"]: return
	if npc == null: surv.wear("axe")
	if sound: sound.play("chop", tr["t"].origin + Vector3(0, 1, 0), -2.0 if npc == null else -8.0, randf_range(0.9, 1.08))
	tr["hp"] -= 1
	var o: Vector3 = tr["t"].origin; var sc: float = (tr["t"] as Transform3D).basis.get_scale().x
	var zu := (from - o); zu.y = 0; zu = zu.normalized()
	_chips(o + zu * 0.28 * sc + Vector3(0, 0.9, 0), from, 12, _holzfarbe(tr, true))   # Rinde
	_chips(o + zu * 0.28 * sc + Vector3(0, 0.9, 0), from, 8, Color(0.86, 0.7, 0.45))   # helles Holz aus der Kerbe
	_blaetter(o + Vector3(0, 3.2 * sc, 0), 6 + 4 * int(npc == null), 1.6 * sc, 0.0)   # ein paar Blätter rieseln aus der Krone
	if npc == null and player: player.shake(0.06)
	if tr["hp"] > 0:
		_shake(tr, from)
		return
	tr["alive"] = false; tr["back"] = clock + 900.0
	_baum_fest(tr, false)
	_fell(tr, from, npc == null)

## Bildtafeln backen; solange stehen die Jahreszeiten still (sie setzen sonst jedes Bild dieselben globalen Werte)
func _imp_bake() -> void:
	for i in 3: await get_tree().process_frame   # Jahreszeit erst setzen lassen
	var t0 := Time.get_ticks_msec()
	await imp.bake(self, func(p): return Models.parts(p), seasons.index() if seasons else 0)
	if not imp.done: imp = null; set_quality(quality); _imp_ready = true; return   # Backen ging nicht (keine Grafik): echte Bäume wieder weit zeigen
	var t1 := Time.get_ticks_msec()
	if seasons and vox: await _imp_prebake((seasons.index() + 1) % 4)
	_imp_ready = true
	print("BILDTAFELN %d Arten · gebacken %d ms, nächste Jahreszeit %d ms" % [imp.info.size(), t1 - t0, Time.get_ticks_msec() - t1])

## Ladebild erst ausblenden, wenn die Baum-Bildtafeln (auch die der nächsten Jahreszeit) fertig sind:
## das Vorbacken setzt die Jahreszeit-Werte kurz auf das Ziel, das darf man nicht sehen. Höchstens 20 s warten.
var _imp_ready := false
func _ld_finish(ld) -> void:
	ld.finish()   # die Vorbacke ändert die sichtbare Welt nicht mehr (eigene Materialien), kein Warten nötig

## Nächste Jahreszeit im Hintergrund vorbacken (eigene Material-Kopien mit festen Jahreszeit-Werten, die sichtbare Welt bleibt gleich).
## So blendet der Wechsel sofort und gleichlaufend mit den nahen Bäumen über (vorher ~90 s alte Farben in der Ferne).
func _imp_prebake(si: int) -> void:
	if imp == null or imp.atlases.has(si): return
	imp.keep_tex = true
	await imp.bake(self, func(p): return Models.parts(p), si, true)
	imp.keep_tex = false

## Jahreszeit gewechselt und Überblendung fertig → Bildtafeln neu backen (alle 5 s geprüft)
var _imp_chk := 0.0
func _imp_season(dt: float) -> void:
	_imp_chk -= dt
	if imp == null or not imp.done or imp.baking or seasons == null or _imp_chk > 0.0: return
	_imp_chk = 5.0
	var si: int = seasons.index()
	var settled: bool = absf(seasons.autumn - (1.0 if si == 2 else 0.0)) < 0.01 and absf(seasons.snow - (1.0 if si == 3 else 0.0)) < 0.01 and absf(seasons.spring - (1.0 if si == 0 else 0.0)) < 0.01
	if si != imp.season and imp.atlases.has(si) and imp.atlases.has(imp.season):   # vorgebacken: im Gleichschritt mit den Bäumen überblenden
		_imp_chk = 0.25
		var w: float = [seasons.spring, seasons.summer, seasons.autumn, seasons.snow][si]
		imp.blend(imp.season, si, w)
		if settled:
			imp.blend(si, si, 0.0); imp.season = si
			_imp_prebake((si + 1) % 4)   # im Hintergrund schon die übernächste vorbereiten
		return
	if si != imp.season and settled:
		await imp.bake(self, func(p): return Models.parts(p), si)
		_imp_prebake((si + 1) % 4)

func _imp_show(tr: Dictionary, on: bool) -> void:
	if imp: imp.show(tr, on)

func _set_parts(tr: Dictionary, extra: Transform3D) -> void:
	if extra == Transform3D(): _imp_show(tr, true)
	for p in tr["parts"]:
		var x: Transform3D = p[2]
		(p[0] as MultiMesh).set_instance_transform(p[1], Transform3D(extra.basis, extra.origin) * x if extra != Transform3D() else x)

func _shake(tr: Dictionary, from: Vector3) -> void:
	var o: Vector3 = tr["t"].origin
	var away := (o - from); away.y = 0; away = away.normalized()
	var axis := away.cross(Vector3.UP).normalized()
	var st: float = 1.0 + 0.6 * float(3 - clampi(int(tr["hp"]), 0, 3))   # je weniger übrig, desto mehr schwankt er
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void:
		if not tr["alive"]: return   # schon gefällt: ein noch laufendes Wackeln darf den Baum nicht wieder aufstellen
		var r := Basis(axis, -a * 0.07 * st)
		_set_parts(tr, Transform3D(r, o - r * o)), 1.0, 0.0, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

## Rinden- bzw. Blattfarbe des Baums (aus den Vertex-Farben seiner Netze; Winter/Herbst aus der Jahreszeit)
func _holzfarbe(tr: Dictionary, rinde: bool) -> Color:
	if not rinde:
		if seasons and seasons.snow > 0.5: return Color(0.9, 0.93, 0.96)
		if seasons and seasons.autumn > 0.5: return Color(0.78, 0.45, 0.15)
		return Color(0.3, 0.47, 0.19)
	return Color(0.38, 0.27, 0.18)

## Blätter (Würfel) rieseln oder platzen aus der Krone; stoss > 0 = Aufprall
func _blaetter(at: Vector3, n: int, breite: float, stoss: float) -> void:
	var p := CPUParticles3D.new(); p.one_shot = true; p.amount = maxi(n, 1); p.lifetime = 2.4 if stoss <= 0.0 else 1.6; p.explosiveness = 0.5 if stoss <= 0.0 else 0.95
	var bm := BoxMesh.new(); bm.size = Vector3(0.13, 0.13, 0.13)
	var mat := StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.roughness = 0.95; bm.material = mat
	var grad := Gradient.new(); var lf := _holzfarbe({}, false)
	grad.set_color(0, lf.darkened(0.2)); grad.set_color(1, lf.lightened(0.15)); p.color_initial_ramp = grad
	p.mesh = bm; p.position = at
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(breite, breite * 0.5, breite)
	p.direction = Vector3.UP; p.spread = 180.0
	p.initial_velocity_min = stoss * 0.4; p.initial_velocity_max = 0.4 + stoss
	p.gravity = Vector3(0.4, -1.6 if stoss <= 0.0 else -6.0, 0.2); p.damping_min = 0.6; p.damping_max = 1.4
	p.angular_velocity_min = -180; p.angular_velocity_max = 180
	p.scale_amount_min = 0.6; p.scale_amount_max = 1.2
	add_child(p); p.emitting = true
	get_tree().create_timer(p.lifetime + 0.6).timeout.connect(p.queue_free)

## Staubwolke beim Aufprall
func _staub(at: Vector3, breite: float) -> void:
	var p := CPUParticles3D.new(); p.one_shot = true; p.amount = 30; p.lifetime = 1.6; p.explosiveness = 0.9
	var bm := BoxMesh.new(); bm.size = Vector3(0.38, 0.38, 0.38)
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.62, 0.55, 0.43, 0.55); mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; bm.material = mat
	p.mesh = bm; p.position = at; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(breite, 0.1, breite * 0.3)
	p.direction = Vector3.UP; p.spread = 70.0; p.initial_velocity_min = 0.6; p.initial_velocity_max = 1.8; p.gravity = Vector3(0, -0.6, 0); p.damping_min = 1.0; p.damping_max = 2.0
	var sc := Curve.new(); sc.add_point(Vector2(0, 0.5)); sc.add_point(Vector2(0.4, 1.0)); sc.add_point(Vector2(1, 0.0)); p.scale_amount_curve = sc
	add_child(p); p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)

## Baum kippt weg vom Spieler (langsam, dann schneller, Ächzen), schlägt auf (Blätter, Staub, Wackeln), bleibt kurz liegen
## und zerfällt in Stämme, die zum Spieler fliegen (dann gibt es das Holz). Stumpf aus Würfeln bleibt.
func _fell(tr: Dictionary, from: Vector3, to_player := true) -> void:
	var t: Transform3D = tr["t"]; var o := t.origin; var sc: float = t.basis.get_scale().x
	for p in tr["parts"]: (p[0] as MultiMesh).set_instance_transform(p[1], Transform3D(Basis().scaled(Vector3.ZERO), o))
	_imp_show(tr, false)
	var pivot := Node3D.new(); pivot.position = o; add_child(pivot)
	for p in tr["parts"]:
		var mi := MeshInstance3D.new(); mi.mesh = p[3][0]
		mi.transform = Transform3D(t.basis, Vector3.ZERO) * (p[3][1] as Transform3D)
		pivot.add_child(mi)
	var away := (o - from); away.y = 0; away = away.normalized()
	var axis := away.cross(Vector3.UP).normalized()
	tr["stump"] = _stump(t)
	if sound: sound.play("creak", o + Vector3(0, 2, 0), -3.0, 0.8)
	var liegt := 1.45 - clampf((h(o.x + away.x * 4.0, o.z + away.z * 4.0) - o.y) * 0.18, -0.2, 0.35)   # am Hang früher liegen
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void: pivot.basis = Basis(axis, -a), 0.0, 0.08, 0.5).set_trans(Tween.TRANS_SINE)   # erst ein Zucken
	tw.tween_method(func(a: float) -> void: pivot.basis = Basis(axis, -a), 0.08, liegt, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		var krone := o + away * 4.2 * sc + Vector3(0, 0.6, 0)
		_chips(o + away * 2.0 * sc + Vector3(0, 0.3, 0), o, 24, Color(0.86, 0.7, 0.45))
		_blaetter(krone, 80, 1.6 * sc, 3.5); _staub(o + away * 3.0 * sc, 2.2 * sc)
		if sound: sound.play("treefall", o + away * 3.0, -2.0)
		if player and player.global_position.distance_to(o) < 14.0: player.shake(0.25))
	tw.tween_method(func(a: float) -> void: pivot.basis = Basis(axis, -a), liegt, liegt - 0.07, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)   # federt hoch
	tw.tween_method(func(a: float) -> void: pivot.basis = Basis(axis, -a), liegt - 0.07, liegt, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.0)
	tw.tween_callback(func() -> void:
		var n := 3 + randi() % 3
		if research.has("axe2"): n *= 2
		if to_player and surv.tier_of("axe") >= 2: n *= 2   # Eisen-/Obsidianaxt: doppelt Holz
		if to_player: n += skills.wood_bonus(); skills.gain("tree")
		_blaetter(o + away * 3.5 * sc + Vector3(0, 0.5, 0), 26, 1.6 * sc, 1.5)
		var stuecke := clampi(int(round(3.0 * sc)), 2, 4)
		for k in stuecke: _stamm_stueck(o + away * (1.0 + k * 1.05) * sc, away, sc, k, stuecke, n if k == 0 else 0, to_player)
		pivot.queue_free())

## Ein Stammstück (Würfel): hüpft beim Zerfallen, liegt kurz, fliegt dann zum Spieler und gibt das Holz (nur das erste Stück zählt die Menge)
func _stamm_stueck(at: Vector3, away: Vector3, sc: float, k: int, alle: int, holz: int, to_player: bool) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = _stamm_netz(); add_child(mi)
	var y := h(at.x, at.z) + 0.16 * sc
	mi.global_position = Vector3(at.x, y, at.z); mi.scale = Vector3.ONE * sc
	mi.basis = Basis(Vector3.UP, atan2(away.x, away.z) + randf_range(-0.25, 0.25)).scaled(Vector3.ONE * sc)
	var tw := create_tween()
	tw.tween_property(mi, "position:y", y + 0.35, 0.18).set_delay(k * 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "position:y", y, 0.25).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.7 + k * 0.12)
	if to_player and player:
		tw.tween_method(func(a: float) -> void:
			if not is_instance_valid(mi): return
			var ziel: Vector3 = player.global_position + Vector3(0, 1.0, 0)
			mi.global_position = mi.global_position.lerp(ziel, a * a); mi.scale = Vector3.ONE * sc * lerpf(1.0, 0.25, a), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void:
			if sound: sound.play("drop", player.global_position, -8.0, 1.2 + k * 0.08)
			if holz > 0: surv.add("wood", surv.amu(holz)))
	else:
		tw.tween_interval(2.5); tw.tween_property(mi, "scale", Vector3.ZERO, 0.4)
	tw.tween_callback(mi.queue_free)

## Stammstück 1 m × 0,3 m aus 0,0625-m-Würfeln: Rinde mit Riefen, Stirnseiten hell mit Jahresringen (einmal gebaut)
var _stamm_cache: Mesh
func _stamm_netz() -> Mesh:
	if _stamm_cache: return _stamm_cache
	var v := {}
	for z in range(-8, 8):
		for x in range(-3, 3):
			for y in range(-3, 3):
				var d := Vector2(x + 0.5, y + 0.5).length()
				if d > 2.9: continue
				var c := Color(0.36, 0.25, 0.16).darkened(0.12 if (x * 7 + z) % 3 == 0 else 0.0)
				if z == -8 or z == 7: c = Color(0.82, 0.66, 0.42).darkened(0.12 if int(d) % 2 == 1 else 0.0)   # Jahresringe
				v[Vector3i(x, y, z)] = c
	_stamm_cache = Vox.mesh_from(v, 0.0625, Vox.mat()); _stamm_cache.set_meta("vox", true)
	return _stamm_cache

## Stumpf aus Würfeln (0,0625 m): Rinde mit Riefen, oben helle Schnittfläche mit Jahresringen und Kerbe, am Fuß Wurzelansätze
func _stump(t: Transform3D) -> Array:
	var sc := t.basis.get_scale().x; var r := 4.0 * sc; var v := {}
	for x in range(-int(r) - 2, int(r) + 2):
		for z in range(-int(r) - 2, int(r) + 2):
			var d := Vector2(x + 0.5, z + 0.5).length()
			var hh := 6 - (2 if x + z > int(r * 0.6) else 0)   # schräge Kante: dort brach er
			for y in hh:
				var rr := r + (1.2 if y == 0 else 0.0) + (1.6 if y == 0 and (x * 5 + z * 3) % 4 == 0 else 0.0)   # Wurzelansätze
				if d > rr: continue
				var c := Color(0.36, 0.25, 0.16).darkened(0.14 if (x * 3 + z * 5 + y) % 4 == 0 else 0.0)
				if y == hh - 1 and d < r - 0.6: c = Color(0.84, 0.68, 0.44).darkened(0.1 if int(d) % 2 == 1 else 0.0)
				v[Vector3i(x, y, z)] = c
	var m := MeshInstance3D.new(); m.mesh = Vox.mesh_from(v, 0.0625, Vox.mat()); m.mesh.set_meta("vox", true)
	m.position = t.origin + Vector3(-0.03125, -0.06, 0); add_child(m)
	return [m]

## Holzsplitter-Partikel
func _chips(at: Vector3, from: Vector3, n := 14, col := Color(0.85, 0.68, 0.42)) -> void:
	var p := CPUParticles3D.new(); p.one_shot = true; p.amount = n; p.lifetime = 0.9; p.explosiveness = 0.95
	var bm := BoxMesh.new(); bm.size = Vector3(0.06, 0.03, 0.09)
	var mat := StandardMaterial3D.new(); mat.albedo_color = col; bm.material = mat
	p.mesh = bm; p.position = at
	var d := (from - at); d.y = 0
	p.direction = (d.normalized() + Vector3(0, 1.2, 0)).normalized(); p.spread = 40.0
	p.initial_velocity_min = 2.0; p.initial_velocity_max = 4.5; p.gravity = Vector3(0, -12, 0)
	p.angular_velocity_min = -400; p.angular_velocity_max = 400
	add_child(p); p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)

var toast_lbl: Label
var _toast_tw: Tween
var msg_log: Array = []   # [Zeit, Text] – Pause → Meldungen
## Meldung platzieren: offenes Menü → unten über der Liste, sonst oben
func toast_place() -> void:
	if toast_lbl == null: return
	var pcn: Control = toast_lbl.get_parent()
	var vs := get_viewport().get_visible_rect().size
	pcn.position = Vector2((vs.x - pcn.size.x) * 0.5, (vs.y - pcn.size.y - 10.0) if ui and ui.open else vs.y * 0.17)   # offenes Menü: ganz unten (über der Werkzeugleiste, nicht über Knöpfen)
	(pcn.get_parent() as CanvasLayer).layer = 5 if ui and ui.open else 0   # offen: über dem Menü; sonst unter Bannern/Todesbild wie früher

## Text mit Tastenhinweis: am Touchgerät „Tab“ durch ☰ ersetzen (dort gibt es keine Tab-Taste)
func keys(t: String) -> String:
	var s := tr(t)
	if touch and touch.on: s = s.replace("Tab → ", tr("Menü") + " → ").replace("(Tab", "(" + tr("Menü"))   # ☰ fehlt in der Schrift → Wort statt Zeichen
	return s

func toast(t: String) -> void:
	var UT = load("res://scripts/ui_theme.gd")
	if toast_lbl == null:
		var pc := PanelContainer.new(); pc.add_theme_stylebox_override("panel", UT.sb("toast", 14, Vector4(26, 12, 26, 14)))
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tl := CanvasLayer.new(); tl.layer = 5; add_child(tl); tl.add_child(pc)   # über dem Menü, sonst ist „Hergestellt“ im offenen Menü unsichtbar
		var hl: CanvasLayer = hud.get_parent(); tl.visible = hl.visible
		hl.visibility_changed.connect(func(): tl.visible = hl.visible)   # Pause/Titel blenden die HUD-Ebene aus → Meldung mit
		toast_lbl = Label.new(); toast_lbl.add_theme_font_size_override("font_size", 22); toast_lbl.add_theme_font_override("font", UT.font_bold())
		toast_lbl.add_theme_color_override("font_color", UT.TEXT); toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pc.add_child(toast_lbl)
	var pcn: PanelContainer = toast_lbl.get_parent()
	var tt: String = tr(t)
	if msg_log.is_empty() or msg_log[-1][1] != tt:
		msg_log.append([tr("Tag %d · %02d:%02d") % [creatures.day if creatures else 1, int(tod * 24.0), int(fmod(tod * 1440.0, 60.0))], tt])
		if msg_log.size() > 40: msg_log.pop_front()
	toast_lbl.text = keys(t); pcn.modulate.a = 0.0
	var vs := get_viewport().get_visible_rect().size
	toast_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF; toast_lbl.custom_minimum_size.x = 0.0
	pcn.size = Vector2.ZERO
	var natural: float = toast_lbl.get_minimum_size().x
	if natural > vs.x * 0.6:
		toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; toast_lbl.custom_minimum_size.x = vs.x * 0.6
	pcn.reset_size()
	toast_place()
	if _toast_tw: _toast_tw.kill()
	var tw := create_tween(); tw.tween_property(pcn, "modulate:a", 1.0, 0.18); tw.tween_interval(1.6 + t.length() * 0.035); tw.tween_property(pcn, "modulate:a", 0.0, 0.5)
	_toast_tw = tw


## Test: Hack-Animation in Phasen fotografieren (Seitenansicht), danach Baum fällen lassen
func _chopshots(path: String) -> void:
	hud.visible = false
	await get_tree().process_frame
	var best := 0; var bd := 1e9
	for i in trees.size():
		var d: float = (trees[i]["t"].origin as Vector3).distance_to(Vector3(22, 0, 8))
		if d < bd: bd = d; best = i
	var o: Vector3 = trees[best]["t"].origin
	var sd := 0.55 * (trees[best]["t"] as Transform3D).basis.get_scale().x + 0.7
	player.global_position = o + Vector3(0, 0, sd); player.global_position.y = h(o.x, o.z + sd) + 0.02
	player.yaw = 0.0; player.model_yaw = 0.0
	player.set_physics_process(false)
	player.chop_tree = best; player.model.play("TreeChopping", 0.0)
	player.model.rotation.y = PI
	var ln: float = player.model.anim.current_animation_length
	print("TreeChopping Länge ", ln)
	var k := 0
	k = 0
	for ph in [0.15, 0.75]:
		player.model.anim.seek(ph * ln, true)
		cam.global_position = player.global_position + Vector3(2.6, 1.3, 0.2); cam.look_at(player.global_position + Vector3(0, 1.0, -0.4))
		for f in 4: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [path, k]); k += 1
	# Fällen
	for j in trees.size():
		if j != best and (trees[j]["t"].origin as Vector3).distance_to(o) < 16.0: _set_parts_hidden(trees[j])
	cam.global_position = o + Vector3(11, 2.5, -3); cam.look_at(o + Vector3(0, 2.5, -3))
	for f in 4: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s_fall0.png" % path)
	print("Baum ", best, " bei ", o, " Teile ", trees[best]["parts"].size(), " Spieler ", player.global_position, "")
	for n in 5: chop_hit(best, player.global_position); await get_tree().create_timer(0.05).timeout
	print("alive ", trees[best]["alive"])
	# andere Bäume in der Nähe ausblenden, damit man den fallenden sieht
	for j in trees.size():
		if j != best and (trees[j]["t"].origin as Vector3).distance_to(o) < 16.0: _set_parts_hidden(trees[j])
	cam.global_position = o + Vector3(7, 2.2, -2.5); cam.look_at(o + Vector3(0, 1.2, -2.5))
	for e in [[1.3, 1], [0.8, 2], [0.35, 3], [1.3, 4], [0.9, 5]]:   # kippt, Aufprall, federt, zerfällt, fliegt
		await get_tree().create_timer(e[0]).timeout
		get_viewport().get_texture().get_image().save_png("%s_fall%d.png" % [path, e[1]])
	get_tree().quit()

func _set_parts_hidden(tr: Dictionary) -> void:
	_imp_show(tr, false)
	for p in tr["parts"]: (p[0] as MultiMesh).set_instance_transform(p[1], Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))


# ---------- Starthütte ----------
var HUT_POS := Vector3(-8.0, 0.0, -5.0)    # Startpunkt (alte Welt: Starthütte; Zufallswelt: Reiselager)
const HUT_ROT := 35.0                       # Tür zeigt Richtung Startpunkt
var hut: Hut
var startwahl            # startwahl.gd: Startgebiet wählen, Erwachen
var befehle              # befehle.gd: Trupp-Leiste + Befehlsrad
var angriff              # angriff.gd: Belagerung deiner Siedlung in Wellen
var start_set := false   # Zufallswelt: Startgebiet gewählt (wird gespeichert)
## Startgebiet steht fest: Startpunkt, Tagebuchseite 1 dorthin, Willkommen
var _welcome_t := ""
func _set_start(p: Vector3) -> void:
	HUT_POS = Vector3(p.x, 0, p.z); start_set = true
	if story and story.page_objs.has(1): (story.page_objs[1] as Node3D).global_position = Vector3(p.x + 1.4, h(p.x + 1.4, p.z + 1.0) + 0.05, p.z + 1.0)
	if _welcome_t != "": toast(_welcome_t % player_look.get("name", "")); _welcome_t = ""

func start_xf() -> Transform3D: return hut.global_transform if hut else Transform3D(Basis(), Vector3(HUT_POS.x, h(HUT_POS.x, HUT_POS.z), HUT_POS.z))

func _build_hut() -> void:
	hut = Hut.new(); add_child(hut)
	hut.position = Vector3(HUT_POS.x, h(HUT_POS.x, HUT_POS.z) + 0.12, HUT_POS.z)
	hut.rotation_degrees.y = HUT_ROT
	hut.build()
	# kein Gras im Haus
	for l in lawns:
		(l[1] as ShaderMaterial).set_shader_parameter("no_grass", Vector4(HUT_POS.x, HUT_POS.z, 2.1, 2.1))
		(l[1] as ShaderMaterial).set_shader_parameter("no_grass_rot", -deg_to_rad(HUT_ROT))


## Test Etappe 1 (nur für Claude): sammeln, herstellen, abbauen, Inventar, speichern/laden
func _e1test(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var near := func(kind: String) -> int:
		var b := -1; var bd := 1e9
		for i in res.size():
			if res[i]["kind"] == kind and res[i]["alive"]:
				var d: float = (res[i]["t"].origin as Vector3).distance_to(player.global_position)
				if d < bd: bd = d; b = i
		return b
	var go := func(i: int) -> void:
		var o: Vector3 = res[i]["t"].origin
		player.global_position = Vector3(o.x, h(o.x, o.z + 1.4) + 0.05, o.z + 1.4)
		player.yaw = 0.0; player.model_yaw = 0.0; player.velocity = Vector3.ZERO
	print("E1 Start Inventar ", surv.inv, " Werkzeuge ", surv.tools)
	for kind in ["busch", "kiesel", "kiesel", "kiesel", "pilz", "gras"]:
		var i: int = near.call(kind)
		go.call(i)
		await get_tree().create_timer(0.3).timeout
		print("E1 Ziel bei ", kind, ": ", target, " → ", target_text(target))
		interact(player)
		await get_tree().create_timer(1.4).timeout
	get_viewport().get_texture().get_image().save_png(path + "_1_sammeln.png")
	print("E1 nach Sammeln ", surv.inv)
	surv.add("wood", 3, false); surv.add("stone", 3, false)
	for r in surv.recipes:
		if r.get("id", "") == "pick": surv.craft(r)
	print("E1 Werkzeuge ", surv.tools, " Leiste ", surv.hotbar)
	var fi: int = near.call("fels")
	var o: Vector3 = res[fi]["t"].origin
	player.global_position = Vector3(o.x, h(o.x, o.z + 2.0) + 0.05, o.z + 2.0); player.yaw = 0.0; player.model_yaw = 0.0
	await get_tree().create_timer(0.4).timeout
	print("E1 Ziel Felsen: ", target_text(target))
	for k in 8:
		if res[fi]["alive"]:
			interact(player)
			await get_tree().create_timer(0.2).timeout
			if k == 2: get_viewport().get_texture().get_image().save_png(path + "_2_fels.png")
			while player.chop_tree >= 0: await get_tree().create_timer(0.1).timeout
	print("E1 Felsen weg: ", not res[fi]["alive"], " Stein ", surv.count("stone"), " Haltbarkeit Spitzhacke ", surv.tools.get("pick"))
	ui.toggle()
	await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png(path + "_3_inventar.png")
	ui.toggle()
	surv.save_game()
	var before: Dictionary = surv.inv.duplicate()
	surv.inv = {}; surv.load_game()
	print("E1 Laden gleich: ", before == surv.inv, " Felsen nach Laden weg: ", not res[fi]["alive"])
	get_tree().quit()


## Test Etappe 1b: Start-Truhen, Bauen, Kochen, Werkbank, Ofen, Truhe, Speichern/Laden
func _e1btest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	print("E1B Bauteile am Start: ", build.placed.size(), " Werkzeuge ", surv.tools)
	for p in build.placed.duplicate():
		player.global_position = p["pos"] + Vector3(0, 0.1, 1.1)
		await get_tree().create_timer(0.3).timeout
		print("E1B Ziel: ", target_text(target))
		interact(player)
	print("E1B nach Truhen: Werkzeuge ", surv.tools.keys(), " Inventar ", surv.inv)
	surv.add("wood", 40, false); surv.add("stone", 30, false); surv.add("fiber", 5, false); surv.add("meat", 2, false)
	var hp: Vector3 = HUT_POS
	var spots := [[2, Vector3(6, 0, 3)], [5, Vector3(9, 0, 0)], [16, Vector3(10, 0, 5)], [14, Vector3(7, 0, -2)]]
	for e in spots:
		var pos: Vector3 = hp + e[1]; pos.y = h(pos.x, pos.z)
		var why: String = build._check(e[0], pos)
		print("E1B baue ", build.pname(e[0]), " → ", "ok" if why == "" else why)
		if why == "":
			surv.pay(build.cost(e[0])); build.add(e[0], pos, 0.3)
	var fire_p: Vector3 = hp + Vector3(6, 0, 3); fire_p.y = h(fire_p.x, fire_p.z)
	player.global_position = fire_p + Vector3(0, 0.2, 1.6)
	await get_tree().create_timer(0.3).timeout
	for r in surv.recipes:
		if r.get("out", {}).has("cmeat"): print("E1B Kochen: ", surv.recipe_ok(r)); surv.craft(r)
		if r.get("id", "") == "bow": print("E1B Bogen am Feuer: ", surv.recipe_ok(r))
	# Mehrfach-Herstellen: 3× kochen kostet genau 3× Material und gibt 3× Ertrag; mehr als möglich wird gekappt
	for r in surv.recipes:
		if r.get("out", {}).has("cmeat"):
			for k in r["c"]: surv.inv[k] = int(r["c"][k]) * 4
			var c0: int = surv.count("cmeat"); var mx: int = surv.max_craft(r)
			surv.craft(r, 3); var c1: int = surv.count("cmeat")
			surv.craft(r, 50); var c2: int = surv.count("cmeat")
			var ok3: bool = c1 - c0 == 3 * int(r["out"]["cmeat"]) and c2 - c1 == 1 * int(r["out"]["cmeat"]) and mx == 4
			print("MEHRFACH ", "ok" if ok3 else "FEHLER", " max=", mx, " nach3=", c1 - c0, " rest=", c2 - c1, " max_danach=", surv.max_craft(r))
			break
	var wb: Vector3 = hp + Vector3(9, 0, 0)
	player.global_position = Vector3(wb.x, h(wb.x, wb.z + 1.6) + 0.1, wb.z + 1.6)
	await get_tree().create_timer(0.3).timeout
	for r in surv.recipes:
		if r.get("id", "") == "bow": print("E1B Bogen an Werkbank: '", surv.recipe_ok(r), "'"); surv.craft(r)
		if r.get("out", {}).has("coal"): print("E1B Kohle (Ofen in der Nähe): '", surv.recipe_ok(r), "'"); surv.craft(r)
	print("E1B Inventar ", surv.inv, " Werkzeuge ", surv.tools.keys())
	var ch: Dictionary = build.placed[build.placed.size() - 1]
	ch["store"]["stone"] = 7
	surv.save_game()
	var nb: int = build.placed.size()
	build.load_state([]); surv.load_game()
	print("E1B nach Laden: Bauteile ", build.placed.size(), "/", nb, " Truhe ", build.placed[build.placed.size() - 1]["store"])
	tod = 0.79
	player.global_position = fire_p + Vector3(-3.5, 0.2, 4.5); player.yaw = deg_to_rad(-35); player.model_yaw = player.yaw; player.pitch = -0.25
	await get_tree().create_timer(1.5).timeout
	get_viewport().get_texture().get_image().save_png(path + "_feuer.png")
	get_tree().quit()


## Test Touch: Finger simulieren (Stick, Umsehen, Knöpfe)
func _tap(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = get_viewport().get_final_transform() * p; e.pressed = down
	Input.parse_input_event(e)
func _drag(i: int, p: Vector2, rel: Vector2) -> void:
	var ft: Transform2D = get_viewport().get_final_transform()
	var e := InputEventScreenDrag.new(); e.index = i; e.position = ft * p; e.relative = ft.basis_xform(rel)
	Input.parse_input_event(e)
func _touchtest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var vs: Vector2 = get_viewport().get_visible_rect().size
	print("TT an=", touch.on, " Fläche ", vs, " Renderer ", RenderingServer.get_current_rendering_method(), " Grafik ", QN[quality])
	var p0: Vector3 = player.global_position
	_tap(0, Vector2(200, vs.y - 230), true)
	await get_tree().process_frame
	_drag(0, Vector2(200, vs.y - 320), Vector2(0, -90))
	await get_tree().create_timer(1.2).timeout
	get_viewport().get_texture().get_image().save_png(path + "_laufen.png")
	_tap(0, Vector2(200, vs.y - 320), false)
	print("TT gelaufen: ", snappedf((player.global_position - p0).length(), 0.1), " m")
	var y0: float = player.yaw
	_tap(1, Vector2(vs.x * 0.6, vs.y * 0.5), true); await get_tree().process_frame
	_drag(1, Vector2(vs.x * 0.6 + 120, vs.y * 0.5), Vector2(120, 0)); await get_tree().process_frame
	_tap(1, Vector2(vs.x * 0.6 + 120, vs.y * 0.5), false)
	print("TT umsehen: yaw ", snappedf(y0, 0.01), " -> ", snappedf(player.yaw, 0.01))
	var ib: Vector2 = touch.btns["inv"][0]
	_tap(2, ib, true); await get_tree().process_frame; _tap(2, ib, false)
	await get_tree().create_timer(0.5).timeout
	print("TT Inventar offen: ", ui.open)
	for k in {"berry": 6, "wood": 12, "stone": 9, "cmeat": 2}: surv.add(k, 6, false)
	surv.give_tool("axe"); surv.tools["axe"] = 10
	ui._fill_panel(); await get_tree().create_timer(0.3).timeout
	var ev := InputEventScreenTouch.new(); ev.pressed = true
	var first: Control = ui.inv_box.get_child(0)
	first.gui_input.emit(ev)
	await get_tree().create_timer(0.3).timeout
	print("TT Infokarte sichtbar: ", ui._detail.visible)
	get_viewport().get_texture().get_image().save_png(path + "_inventar.png")
	var tg: Control = ui.pages[0].get_child(0).get_node("Tools").get_child(0)
	tg.gui_input.emit(ev); await get_tree().create_timer(0.3).timeout
	get_viewport().get_texture().get_image().save_png(path + "_werkzeug.png")
	ui.tab = 1; ui._fill_panel(); await get_tree().create_timer(0.3).timeout
	get_viewport().get_texture().get_image().save_png(path + "_herstellen.png")
	ui.tab = 0; ui._fill_panel()
	_tap(2, ib, true); await get_tree().process_frame; _tap(2, ib, false)
	await get_tree().process_frame
	print("TT Inventar zu: ", not ui.open)
	get_tree().quit()


# ================= Welt-Dienste für Lebewesen, Kampf, Tod =================
func is_day() -> bool: return tod > 0.24 and tod < 0.77

## Kann ein Lebewesen hier stehen? (kein Wasser, nicht zu steil, nicht in Gebäuden, in der Welt)
func walkable(p: Vector3, from = null) -> bool:
	var half := SIZE * 0.5 - 4.0
	if absf(p.x) > half or absf(p.z) > half: return false
	var hy := h(p.x, p.z)
	if hy < WATER_H + 0.1: return false
	if from != null:
		var fv: Vector3 = from
		var dl := Vector2(p.x - fv.x, p.z - fv.z).length()
		if dl > 0.05 and absf(hy - h(fv.x, fv.z)) / dl > 1.1: return false
	if Vector2(p.x - HUT_POS.x, p.z - HUT_POS.z).length() < 3.6 and not (laufbahn and laufbahn.an()): return false   # im Volk-Modus steht am Startpunkt nichts
	for o in _obs_grid.get(Vector2i(floori(p.x / 8.0), floori(p.z / 8.0)), []):
		if Vector2(p.x - o[0].x, p.z - o[0].z).length() < o[1]: return false
	if build and build.blocked(p): return false
	return true

func remove_obstacles(arr: Array) -> void:
	for o in arr:
		obstacles.erase(o)
		for k in _obs_grid: (_obs_grid[k] as Array).erase(o)
		if o.size() > 3: _fest_neu(o[0])
var _obs_grid := {}   # 8-m-Raster: Burgmauern bringen Hunderte Hindernisse, walkable() prüft nur die eigene Zelle
## r = so weit gehen Bewohner darum herum · fest = Radius des Körpers für den Spieler (0 = hat schon einen oder ist flach), hoch = seine Höhe
func add_obstacle(p: Vector3, r: float, fest := 0.0, hoch := 1.0) -> void:
	var o := [p, r] if fest <= 0.0 else [p, r, fest, hoch]; obstacles.append(o)
	if fest > 0.0: _fest_neu(p)
	for gz in range(floori((p.z - r) / 8.0), floori((p.z + r) / 8.0) + 1):
		for gx in range(floori((p.x - r) / 8.0), floori((p.x + r) / 8.0) + 1):
			var k := Vector2i(gx, gz)
			if not _obs_grid.has(k): _obs_grid[k] = []
			_obs_grid[k].append(o)

## Bäume/Sammelbares dort entfernen, wo die Maske (1 px = 1 m) über thr liegt (Straßen)
## rand: so weit muss Platz neben dem Weg sein (Stamm- bzw. Felsbreite kommt dazu)
func clear_by_mask(img: Image, thr: float, rand := 0.0) -> void:
	var S := int(SIZE)
	var weg := func(o: Vector3, r: float) -> bool:
		for d in ([Vector2.ZERO] if r <= 0.0 else [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]):
			var x := int(o.x + d.x + SIZE * 0.5); var z := int(o.z + d.y + SIZE * 0.5)
			if x >= 0 and z >= 0 and x < S and z < S and img.get_pixel(x, z).r >= thr: return true
		return false
	var nichts := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)
	for e in deko:   # Farne, Klee, Blumen, Pflanzen
		for i in e[1].size(): if weg.call(e[1][i], 0.0): (e[0] as MultiMesh).set_instance_transform(i, nichts); e[1][i] = Vector3(1e6, 0, 1e6)
	for gk in kakteen:
		var kl: Array = kakteen[gk]
		for i in range(kl.size() - 1, -1, -1):
			if not weg.call(kl[i]["t"].origin, rand): continue
			for q in kl[i]["parts"]: (q[0] as MultiMesh).set_instance_transform(q[1], nichts)
			if kl[i].has("body"): (kl[i]["body"] as CollisionShape3D).disabled = true
			kl.remove_at(i)
	for tr in trees:
		if not tr["alive"]: continue
		var o: Vector3 = tr["t"].origin
		if not weg.call(o, rand): continue
		tr["alive"] = false; _baum_fest(tr, false)
		for q in tr["parts"]: (q[0] as MultiMesh).set_instance_transform(q[1], Transform3D(Basis().scaled(Vector3.ZERO), o))
		_imp_show(tr, false)
	for rr in res:
		if not rr["alive"]: continue
		var o2: Vector3 = rr["t"].origin
		if not weg.call(o2, 0.0 if rand <= 0.0 else (_fels_r(rr["t"]) + 0.2 if rr["kind"] == "fels" else 0.3)): continue
		rr["alive"] = false; rr["back"] = 1e12; _res_show(rr, false)

## Bäume/Sammelbares in einem Kreis entfernen (Lagerplätze)
func clear_area(p: Vector3, r: float) -> void:
	for gz in range(floori((p.z - r) / 8.0), floori((p.z + r) / 8.0) + 1):
		for gx in range(floori((p.x - r) / 8.0), floori((p.x + r) / 8.0) + 1):
			for i in _tree_grid.get(Vector2i(gx, gz), []):
				var tr: Dictionary = trees[i]
				if not tr["alive"] or Vector2(tr["t"].origin.x - p.x, tr["t"].origin.z - p.z).length() >= r: continue
				tr["alive"] = false; _baum_fest(tr, false)
				for q in tr["parts"]: (q[0] as MultiMesh).set_instance_transform(q[1], Transform3D(Basis().scaled(Vector3.ZERO), tr["t"].origin))
				_imp_show(tr, false)
	for gz in range(floori((p.z - r) / 8.0), floori((p.z + r) / 8.0) + 1):
		for gx in range(floori((p.x - r) / 8.0), floori((p.x + r) / 8.0) + 1):
			var kl: Array = kakteen.get(Vector2i(gx, gz), [])
			for j in range(kl.size() - 1, -1, -1):
				var kt: Transform3D = kl[j]["t"]
				if Vector2(kt.origin.x - p.x, kt.origin.z - p.z).length() >= r: continue
				for q in kl[j]["parts"]: (q[0] as MultiMesh).set_instance_transform(q[1], Transform3D(Basis().scaled(Vector3.ZERO), kt.origin))
				if kl[j].has("body"): (kl[j]["body"] as CollisionShape3D).disabled = true
				kl.remove_at(j)
	for gz in range(floori((p.z - r) / 4.0), floori((p.z + r) / 4.0) + 1):
		for gx in range(floori((p.x - r) / 4.0), floori((p.x + r) / 4.0) + 1):
			for i in res_grid.get(Vector2i(gx, gz), []):
				var rr: Dictionary = res[i]
				if rr["alive"] and Vector2(rr["t"].origin.x - p.x, rr["t"].origin.z - p.z).length() < r:
					rr["alive"] = false; rr["back"] = 1e12; _res_show(rr, false)

func fx_hit(at: Vector3, col: Color) -> void:
	_chips(at, player.global_position, 10, col)

func fx_smoke(at: Vector3) -> void:
	_chips(at, at + Vector3(0, -1, 0), 3, Color(0.25, 0.25, 0.25))

## Angesagter Angriff: „!“ über dem Gegner
func creature_warn(c) -> void:
	var l := Label3D.new(); l.text = "!"; l.font_size = 52; l.modulate = Color(1, 0.3, 0.2); l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.position = Vector3(0, float(c.spec.get("height", 1.7)) + 0.5, 0); l.no_depth_test = true
	c.add_child(l)
	get_tree().create_timer(0.6).timeout.connect(l.queue_free)

## Schaden am Spieler: Rüstung, Blocken, Treffer-Anzeige, Tod
func damage_player(dmg: float, from) -> void:
	if player_dead: return
	dmg *= [0.5, 1.0, 1.4][surv.dif()]   # Schwierigkeit
	var f := 1.0
	f *= surv.arm_f()
	if player.blocking and from and is_instance_valid(from):
		var to_from: Vector3 = (from.global_position - player.global_position); to_from.y = 0
		var fwd := Vector3(-sin(player.model_yaw), 0, -cos(player.model_yaw))
		if to_from.normalized().dot(fwd) > 0.2:
			f *= {"shield2": 0.2, "shield": 0.4}.get(surv.shield_k(), 1.0)
			_chips(player.global_position + Vector3(0, 1.2, 0) + fwd * 0.7, from.global_position, 8, Color(1.0, 0.86, 0.5) if surv.shield_k() == "shield2" else Color(0.72, 0.5, 0.28))
			sound.play("schild", player.global_position + Vector3(0, 1.2, 0), 0.0, 1.15 if surv.shield_k() == "shield2" else 0.85); player.ego_abgewehrt()
	if from and is_instance_valid(from) and from.has_meta("duel") and surv.hp - dmg * f < 15.0:
		return events.duel_end(false)   # Turnier: kurz vor dem Ende ausgeschieden, niemand stirbt
	if from and is_instance_valid(from) and from.has_meta("uebung") and surv.hp - dmg * f < 20.0: return laufbahn.weg.duell_ende(false)   # Übungskampf: niemand stirbt
	if surv.god: return   # Admin: Gott-Modus
	surv.hp -= dmg * f
	combat_t = 5.0
	ui.hurt(clampf(dmg * f / 10.0, 0.25, 1.0))   # abgewehrt: nur ein Hauch Rot
	sound.play("hit", player.global_position + Vector3(0, 1.2, 0), -2.0, 0.85)
	player.shake(0.25)
	if surv.hp <= 0.0: player_die()
	surv.changed.emit()

## Schadenszahl über dem Ziel (immer gleich groß auf dem Bildschirm)
func dmg_number(at: Vector3, v: float) -> void:
	if not opt_dmgnum: return
	var UT = load("res://scripts/ui_theme.gd")
	var big := v >= 40.0
	var l := Label3D.new(); l.text = str(int(round(v))); l.font = UT.font_bold(); l.font_size = 56 if big else 44
	l.fixed_size = true; l.pixel_size = 0.0009; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true
	l.modulate = Color(1.0, 0.78, 0.3) if big else Color(1, 0.95, 0.85); l.outline_size = 12; l.outline_modulate = Color(0.1, 0.03, 0.02, 0.95)
	l.render_priority = 10; l.outline_render_priority = 9
	add_child(l); l.global_position = at + Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25))
	l.scale = Vector3.ONE * 1.5
	var tw := create_tween().set_parallel()
	tw.tween_property(l, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "global_position:y", at.y + 0.9, 0.85).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)

## Kurzes Einfrieren beim Treffer – macht Schläge wuchtig
func hitstop(t: float) -> void:
	if not opt_shake or Engine.time_scale < 1.0: return
	Engine.time_scale = 0.06
	await get_tree().create_timer(t, true, false, true).timeout
	Engine.time_scale = 1.0

var hud_chips: HBoxContainer
var opt_dmgnum := true
var opt_shake := true
## Spieler-Einstellungen (user://settings.cfg, Abschnitt "opt")
const OPT_DEF := {"sens": 1.0, "invert": false, "fov": 70.0, "ui": 1.0, "shake": true, "dmgnum": true, "guide": true, "hints": true, "hold_run": false, "perf": false}
var opts := {}
func opt(k: String) -> Variant: return opts.get(k, OPT_DEF[k])
func load_opts() -> void:
	var cf := ConfigFile.new(); cf.load("user://settings.cfg")
	for k in OPT_DEF: opts[k] = cf.get_value("opt", k, OPT_DEF[k])
	apply_opts()
func set_opt(k: String, v) -> void:
	opts[k] = v
	var cf := ConfigFile.new(); cf.load("user://settings.cfg"); cf.set_value("opt", k, v); cf.save("user://settings.cfg")
	apply_opts()
func apply_opts() -> void:
	opt_shake = bool(opt("shake")); opt_dmgnum = bool(opt("dmgnum"))
	if cam: cam.fov = float(opt("fov"))
	var base: float = 1.25 if touch and touch.on else 1.0
	get_tree().root.content_scale_factor = base * float(opt("ui"))
## Sicherer Bereich (Notch, abgerundete Ecken) in logischen Pixeln: links, oben, rechts, unten
var _safe_v := Vector4.ZERO
var _safe_t := -1.0
func safe_ins() -> Vector4:
	# shortcut: einmal pro Sekunde neu berechnet (Drehen des Geräts wirkt mit bis zu 1 s Verzögerung)
	var now := Time.get_ticks_msec() / 1000.0
	if now - _safe_t > 1.0: _safe_t = now; _safe_v = _calc_safe()
	return _safe_v
func _calc_safe() -> Vector4:
	var ss := DisplayServer.screen_get_size()
	var sa := DisplayServer.get_display_safe_area()
	if ss.x <= 0 or sa.size.x <= 0 or get_window().size.x <= 0: return Vector4.ZERO
	if get_window().mode != Window.MODE_FULLSCREEN and get_window().mode != Window.MODE_EXCLUSIVE_FULLSCREEN and not OS.has_feature("mobile"): return Vector4.ZERO
	var k: float = get_viewport().get_visible_rect().size.x / float(get_window().size.x)
	return Vector4(sa.position.x, sa.position.y, ss.x - sa.end.x, ss.y - sa.end.y) * k

var spawn_pos := Vector3.INF
func player_die() -> void:
	player_dead = true; surv.hp = 0.0
	player.model.play("Death01", 0.1)
	await get_tree().create_timer(2.2).timeout
	if testwelt: testwelt.aufstehen(); return
	if world_seed == 0:   # feste Welt: wie bisher direkt bei der Hütte bzw. im Bett
		var q: Vector3 = spawn_pos if spawn_pos != Vector3.INF else HUT_POS + Vector3(4.5, 0, 3.0)
		await startwahl.awaken(Vector3(q.x, h(q.x, q.z), q.z), false); _revive(); return
	var dropped: bool = events.death_drop(player.global_position)
	startwahl.death_menu(spawn_pos, func(_p: Vector3): _revive(dropped))

func _revive(dropped := false) -> void:
	player.velocity = Vector3.ZERO
	surv.hp = 60.0; surv.hun = maxf(surv.hun, 40.0); surv.thr = maxf(surv.thr, 40.0)
	player_dead = false
	surv.changed.emit()
	toast(tr("Du bist wieder da.") + (tr("  Deine Sachen liegen in einem Beutel, wo du gefallen bist (20 Min., auf der Karte).") if dropped else "") + ("" if spawn_pos != Vector3.INF else tr("  Bau ein Bett (Hammer → Bauen), dann kannst du dort aufwachen.")))

## Bett: Schlafen bis zum Morgen, setzt den Wiederbelebungspunkt
func sleep_in_bed(p: Dictionary) -> void:
	spawn_pos = p["pos"] + Vector3(0, 0, 1.3).rotated(Vector3.UP, float(p["rot"]))
	if is_day() and tod < 0.7:
		toast("Hier wachst du künftig auf. Schlafen kannst du erst am Abend.")
		return
	if creatures.hostile_near(player.global_position, 14.0):
		toast("Du kannst nicht schlafen – Feinde in der Nähe!")
		return
	ui.fade(1.2)
	await get_tree().create_timer(1.2).timeout
	tod = 0.27
	var own: bool = p.get("eigen", false)   # eigenes Bett: besser ausgeschlafen
	surv.hun = maxf(surv.hun - (10.0 if own else 15.0), 0.0); surv.thr = maxf(surv.thr - (12.0 if own else 20.0), 0.0); laufbahn.vs.schutz(surv)
	surv.hp = surv.max_hp() if own else minf(surv.hp + 40.0, surv.max_hp())
	if own: surv.sta = 100.0
	for c in creatures.list.duplicate():
		if c.kind == "untoter": creatures.remove(c)
	surv.changed.emit(); surv.save_game()
	toast("Gut ausgeschlafen im eigenen Bett – Leben und Ausdauer voll." if own else "Guten Morgen! Ein neuer Tag beginnt.")


## Test Lebewesen: alle Arten in einer Reihe, dann Kampf
## Speerträger laufend/angreifend von vorn und seitlich (Speer darf nicht durch den Kopf gehen)
func _speerbild(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	surv.god = true; tod = 0.45; _apply_tod(); ui.visible = false
	for c in creatures.list.duplicate(): creatures.remove(c)
	var p: Vector3 = player.global_position + Vector3(0, 0, -6); p.y = h(p.x, p.z)
	var m = creatures.spawn("speertraeger", p, {"warn": false, "aggro_r": 0.0})
	m.set_process(false); m.set_physics_process(false)
	var k := 0
	if OS.has_environment("KD_SPEERTEST"):   # Speer-Winkel durchrechnen: wie oft geht der Schaft durch den Kopf?
		var W = load("res://scripts/weapons.gd")
		var ch = m.model; var sk: Skeleton3D = ch.skel
		var hb := sk.find_bone("spine006")
		var spear: Node3D = null
		for n in m.find_children("*", "Node3D", true, false):
			if n.get_parent() is BoneAttachment3D and (n.get_parent() as BoneAttachment3D).bone_name == "hand_r": spear = n
		var best := []
		for ax in range(120, 241, 15):
			for az in range(-60, 61, 15):
				for gy in [0.0, -0.3, 0.3]:
					spear.rotation_degrees = Vector3(ax, 0, az); spear.position = Vector3(0, gy, 0.02)
					var bad := 0; var tot := 0; var low := 0
					for an in ["run", "walk", "idle", "attack"]:
						m._play(an, 0.0, 1.0, true)
						var ap: AnimationPlayer = ch.anim
						for kk in 10:
							ap.seek(kk / 10.0 * ap.current_animation_length, true); sk.force_update_all_bone_transforms()
							var head: Vector3 = (sk.global_transform * sk.get_bone_global_pose(hb)).origin + Vector3(0, 0.22, 0)
							var stf: Transform3D = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand_r")) * spear.transform
							var a: Vector3 = stf * Vector3(0, -0.7, 0); var b: Vector3 = stf * Vector3(0, 1.5, 0)
							var q := Geometry3D.get_closest_point_to_segment(head, a, b)
							tot += 1
							if q.distance_to(head) < float(OS.get_environment("KD_KOPF") if OS.has_environment("KD_KOPF") else "0.42"): bad += 1
							if minf(a.y, b.y) < m.global_position.y + 0.05: low += 1   # steckt im Boden
					best.append([bad + low, bad, low, ax, az, gy])
		best.sort_custom(func(x, y): return x[0] < y[0])
		for e in best.slice(0, 8): print("SPEER Fehler %d (Kopf %d, Boden %d) bei x=%d z=%d griff=%.1f" % [e[0], e[1], e[2], e[3], e[4], e[5]])
		get_tree().quit(); return
	m.global_position = p; m.rotation.y = 0.0
	if m.get("yaw") != null: m.yaw = 0.0
	for an in ["run", "walk", "idle", "attack"]:
		m._play(an, 0.0, 1.0, true)
		var aps := _ka_manual([m])
		for t in [0.1, 0.35, 0.6]:
			for ap in aps: (ap as AnimationPlayer).seek(t * (ap as AnimationPlayer).current_animation_length, true)
			for view in [[Vector3(0.8, 1.5, 3.2), "vorn"], [Vector3(3.2, 1.4, 0.3), "seite"]]:
				await _look_shot("%s_%s_%d_%s.png" % [path, an, int(t * 100), view[1]], m.global_position + (view[0] as Vector3), m.global_position + Vector3(0, 1.1, 0))
				await RenderingServer.frame_post_draw
	get_tree().quit()

## Charakter erstellen (Würfel-Baukasten): Startbild, dann dreimal Zufall
func _erstellbild(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	title.show_create()
	for k in 4:
		await get_tree().create_timer(2.5).timeout
		await RenderingServer.frame_post_draw
		await _shot(path + "_%d.png" % k)
		title._kit_random(); title._preview()
	get_tree().quit()

func _uitest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.42
	var give := {"wood": 34, "stone": 12, "berry": 9, "cmeat": 4, "fiber": 7, "hide": 3, "ore": 5, "coal": 4, "bread": 2, "coin": 120, "arw": 16, "carrot": 3}
	for k in give: surv.add(k, give[k], false)
	for t in ["axe", "pick", "ham", "sword", "bow", "knife", "shield", "torch"]: surv.give_tool(t)
	surv.tools["axe"] = 14
	surv.select(1); surv.hp = 72; surv.hun = 55; surv.thr = 83
	build.add(5, player.global_position + Vector3(2, 0, -2), 0.0)
	for k in 3:
		var sp = settlers.spawn({"nm": ["Adelheid", "Bertold", "Konrad"][k], "male": k > 0, "rec": true}, player.global_position + Vector3(k, 0, 3))
		sp.recruited = true; sp.set_job([1, 3, 5][k])
	toast("Willkommen, Ansgar! Schau dich in der Hütte um – dort stehen zwei Truhen.")
	pickup_note("wood", 3); pickup_note("berry", 2)
	ui.set_prompt("E  Baum fällen")
	await get_tree().create_timer(0.6).timeout
	_shot(path + "_hud.png")
	for tb in [0, 1, 2, 3, 4, 5]:
		ui.tab = tb
		if not ui.open: ui.toggle()
		else: ui._fill_panel()
		await get_tree().create_timer(0.4).timeout
		_shot(path + "_tab%d.png" % tb)
		if tb == 1:   # Mehrfach-Herstellen sichtbar machen: erstes Rezept mit Zähler auf 3×, dorthin scrollen
			var mr = null
			for r in surv.recipes:
				if r.has("out") and surv.max_craft(r) > 1: ui.craft_qty[r["nm"]] = 3; mr = r; break
			ui._fill_panel(); await get_tree().create_timer(0.3).timeout
			for b in ui.find_children("*", "Button", true, false):
				if (b as Button).text.begins_with("MAX "):
					var sc: Node = b.get_parent()
					while sc and not (sc is ScrollContainer): sc = sc.get_parent()
					if sc: (sc as ScrollContainer).ensure_control_visible(b.get_parent().get_parent().get_parent())
					break
			await get_tree().create_timer(0.3).timeout
			_shot(path + "_mehrfach.png")
			if mr: surv.craft(mr, 3); await get_tree().create_timer(0.5).timeout; _shot(path + "_mehrfach2.png")
	ui.toggle()
	ui.open_chest(build.placed[0]); await get_tree().create_timer(0.4).timeout; _shot(path + "_truhe.png"); ui.close_chest()
	harbor.trade(); await get_tree().create_timer(0.4).timeout; _shot(path + "_handel.png"); ui.toggle()
	realm.court(); await get_tree().create_timer(0.4).timeout; _shot(path + "_hof.png"); ui.toggle()
	rewards.streak = 2; rewards.last_day = ""; rewards._daily(true); await get_tree().create_timer(0.5).timeout; _shot(path + "_tagesbonus.png"); ui.close_window()
	map.toggle(); await get_tree().create_timer(0.4).timeout; _shot(path + "_karte.png"); map.toggle()
	ui.banner("Burg Rabenstein erobert", "Die Festung gehört jetzt dir.", "_swords"); ui.achievement_pop("Funkenschläger", "Ein Lagerfeuer bauen", 5)
	await get_tree().create_timer(0.9).timeout; _shot(path + "_banner.png")
	ui.death_screen("Du erwachst bei deiner Hütte …\nDeine Sachen liegen noch dort, wo du gefallen bist."); await get_tree().create_timer(1.0).timeout; _shot(path + "_tod.png")
	title.show_pause(); title.show_achievements(); await get_tree().create_timer(0.5).timeout; _shot(path + "_erfolge.png")
	story.show_page(1); await get_tree().create_timer(0.4).timeout; _shot(path + "_tagebuch.png"); ui.toggle()
	title.show_pause(); await get_tree().create_timer(0.5).timeout; _shot(path + "_pause.png")
	title.show_create(); await get_tree().create_timer(0.5).timeout; _shot(path + "_figur.png")
	for ot in 4:
		title._opt_tab = ot; title.show_options("title"); await get_tree().create_timer(0.5).timeout; _shot(path + "_optionen%d.png" % ot)
	title.show_credits("title"); await get_tree().create_timer(0.5).timeout; _shot(path + "_credits.png")
	title.show_title(); await get_tree().create_timer(1.0).timeout; _shot(path + "_titel.png")
	for c in title.root.get_children(): print("UI titel ", c.get_class(), " ", c.size, " ", c.position, " vis ", c.visible)
	print("UI root ", title.root.size)
	get_tree().quit()

func _wartest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45
	diplomacy.start_war()
	await get_tree().create_timer(2.0).timeout
	print("WAR Siedler ", settlers.settlers().size(), " Bauteile ", build.placed.size(), " Münzen ", surv.count("coin"), " Krieg mit ", diplomacy.war.keys(), " Zeile ", story.line())
	player.yaw = PI; player.pitch = -0.35
	await get_tree().create_timer(0.5).timeout
	_shot(path + "_burg.png")
	# Diplomatie mit Dorf 0
	diplomacy.gift(0); diplomacy.gift(0); diplomacy.ally(0)
	print("WAR Dorf 0: ", diplomacy.status(0), " rel ", diplomacy.rel[0])
	diplomacy.peace(2)
	print("WAR Festung 2 nach Frieden: ", diplomacy.status(2), " feindlich ", diplomacy.hostile(2))
	# Gefolge
	diplomacy.follow = true
	player.global_position += Vector3(18, 0, 0)
	player.global_position.y = h(player.global_position.x, player.global_position.z) + 0.3
	await get_tree().create_timer(4.0).timeout
	var gd: Array = settlers.settlers().filter(func(x): return x.job == 5).map(func(x): return snappedf(x.position.distance_to(player.global_position), 0.1))
	print("WAR Gefolge-Abstände: ", gd, " Spieler ", player.global_position, " Wachen ", settlers.settlers().filter(func(x): return x.job == 5).map(func(x): return x.position))
	diplomacy.follow = false
	# Karawane mit Überfall
	diplomacy._car_t = 0.0
	await get_tree().create_timer(0.5).timeout
	print("WAR Karawane: ", diplomacy.caravan != null)
	if diplomacy.caravan:
		diplomacy.caravan.global_position = settlers.base() + Vector3(40, 0, 0); diplomacy.caravan.position.y = h(diplomacy.caravan.position.x, diplomacy.caravan.position.z)
		diplomacy._ambush()
		for b in diplomacy.ambush: b.take_damage(999.0, player)
		await get_tree().create_timer(0.6).timeout
		diplomacy.caravan.global_position = settlers.base() + Vector3(2, 0, 0)
		await get_tree().create_timer(0.6).timeout
		print("WAR Karawane angekommen: ", diplomacy.caravan == null, " Lager ", settlers.stock())
	diplomacy._war_t = 0.0
	await get_tree().create_timer(0.5).timeout
	print("WAR Angriff angekündigt: ", not realm._warn.is_empty())
	ui.tab = 5; ui.toggle(); await get_tree().create_timer(0.5).timeout
	print("WAR Panel ", ui.panel.size, " pos ", ui.panel.position, " Seite ", ui.pages[5].get_child(0).get_child_count(), " min ", ui.pages[5].get_child(0).get_combined_minimum_size())
	_shot(path + "_reich.png")
	get_tree().quit()

func _hafentest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.42
	# Hund zähmen
	var dg = creatures.spawn("hund", Vector3(4, h(4, 6), 6))
	surv.add("bone", 1)
	player.global_position = Vector3(4, h(4, 8) + 0.3, 8); player.yaw = 0.0
	await get_tree().create_timer(0.4).timeout
	target = {"k": "creature", "c": dg}; print("HAFEN Hund: ", target_text(target)); interact(player)
	player.global_position += Vector3(10, 0, 0)
	await get_tree().create_timer(3.0).timeout
	print("HAFEN Hund folgt: ", dg.spec["ai"], " Abstand %.1f" % dg.global_position.distance_to(player.global_position))
	var gb = creatures.spawn("goblin", player.global_position + Vector3(4, 0, 0))
	gb.spec = gb.spec.duplicate(); gb.spec["walk"] = 0.0; gb.spec["run"] = 0.0; gb.spec["aggro_r"] = 0.0
	await get_tree().create_timer(5.0).timeout
	print("HAFEN Goblin nach Hundebissen: ", gb.hp, " / 25")
	# Steg + Markt + Stufe Dorf → Schiff
	var isl: Vector3 = story.island
	var dir := Vector3(isl.x, 0, isl.z).normalized()
	var p := Vector3.ZERO
	for k in 200:
		var q := dir * (k * 0.5)
		if h(q.x, q.z) < WATER_H - 0.6: break
		p = q
	var yaw := atan2(-dir.x, -dir.z)
	var jp := p + dir * 2.5
	build.add(34, Vector3(jp.x, 0, jp.z), yaw)
	var mp := p - dir * 8.0
	build.add(9, Vector3(mp.x, h(mp.x, mp.z), mp.z), yaw)
	settlers.stage = 2
	print("HAFEN: ", harbor.line())
	harbor.t = 0.0
	await get_tree().create_timer(1.0).timeout
	harbor.t = 0.0
	await get_tree().create_timer(0.5).timeout
	var e: Vector3 = harbor._end(harbor.jetty)
	player.global_position = e + Vector3(0, 1.0, 0) - dir * 1.0; player.yaw = yaw - 0.6; player.pitch = -0.15
	await get_tree().create_timer(1.0).timeout
	print("HAFEN Schiff: ", harbor.state, " am Schiff: ", harbor.near_ship(player.global_position), " · ", target_text(find_target(player.global_position, -dir)))
	_shot(path + "_schiff.png")
	surv.add("coin", 100); harbor.trade(); await get_tree().create_timer(0.5).timeout
	_shot(path + "_handel.png")
	get_tree().quit()

func _boattest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.42
	var isl: Vector3 = story.island
	print("BOAT Insel ", isl, " Nordmänner ", creatures.list.filter(func(c): return c.kind in ["nordmann", "jarl"]).size())
	# Uferpunkt Richtung Insel suchen (vom Start aus)
	var dir := Vector3(isl.x, 0, isl.z).normalized()
	var p := Vector3.ZERO
	for k in 200:
		var q := dir * (k * 0.5)
		if h(q.x, q.z) < WATER_H - 0.4: break
		p = q
	player.global_position = Vector3(p.x, h(p.x, p.z) + 0.3, p.z) - dir * 1.0
	player.yaw = atan2(-dir.x, -dir.z); player.pitch = -0.2
	surv.add("wood", 20); surv.add("hide", 2)
	await get_tree().create_timer(0.5).timeout
	print("BOAT Hinweis ohne Boot: '", boat.prompt(), "'")
	surv.give_tool("boat")
	print("BOAT Hinweis mit Boot: '", boat.prompt(), "'")
	target = {}; player._act(); await get_tree().create_timer(0.3).timeout
	print("BOAT liegt: ", boat.placed, " Hinweis '", boat.prompt(), "'")
	player._act(); await get_tree().create_timer(0.3).timeout
	print("BOAT im Boot: ", boat.on)
	var p0: Vector3 = player.global_position
	Input.action_press("move_f")
	for i in 40:
		var d: Vector3 = isl - player.global_position; d.y = 0
		player.yaw = atan2(-d.x, -d.z)
		await get_tree().create_timer(0.25).timeout
		if i == 8: _shot(path + "_rudern.png")
		if boat._land_ahead() != null and d.length() < 14.0: break
	Input.action_release("move_f")
	print("BOAT gerudert %.1f m, Abstand Insel %.1f m, Hinweis '%s'" % [p0.distance_to(player.global_position), Vector2(isl.x - player.global_position.x, isl.z - player.global_position.z).length(), boat.prompt()])
	player._act(); await get_tree().create_timer(0.5).timeout
	print("BOAT ausgestiegen: ", not boat.on, " Spieler y ", player.global_position.y)
	player.pitch = -0.1
	await get_tree().create_timer(1.0).timeout
	_shot(path + "_insel.png")
	for c in creatures.list.duplicate():
		if c.kind == "jarl": c.take_damage(9999.0, player)
	await get_tree().create_timer(3.0).timeout
	# Schwimmen: Spieler ins tiefe Wasser setzen
	var wq: Vector3 = story.island + Vector3(-story.island.x, 0, -story.island.z).normalized() * 30.0
	player.global_position = Vector3(wq.x, WATER_H - 2.0, wq.z)
	await get_tree().create_timer(2.0).timeout
	print("BOAT Schwimmen: ", player.swimming, " y %.2f (Wasser %.2f, Grund %.2f) Anim %s" % [player.global_position.y, WATER_H, h(wq.x, wq.z), player.model.cur])
	_shot(path + "_schwimmen.png")
	story.st = 5; story._a3_tick()
	print("BOAT Jarl besiegt: ", story.bosses.has("jarl"), " Akt3 ", story.a3, " Münzen ", surv.count("coin"), " Zeile ", story.line())
	get_tree().quit()

func _cavetest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45
	print("CAVE Höhlen: ", caves.caves.map(func(c): return c["door"]), " Ruine ", story.ruin, " Geschichte ", story.line())
	# Seite 1 in der Hütte
	var p1: Vector3 = story._page_pos(1)
	player.global_position = p1 + Vector3(0, 0.3, 1.0); player.yaw = 0.0
	await get_tree().create_timer(0.3).timeout
	target = find_target(player.global_position, Vector3(0, 0, -1))
	print("CAVE Ziel in der Hütte: ", target, " · ", target_text(target))
	interact(player); await get_tree().create_timer(0.5).timeout
	_shot(path + "_seite1.png")
	await get_tree().process_frame; ui.modal.queue_free(); ui.open = false
	print("CAVE nach Seite 1: ", story.line())
	# Ruine
	var r: Vector3 = story.ruin
	player.global_position = r + Vector3(0, 2, 9); player.yaw = 0.0; player.pitch = -0.2
	await get_tree().create_timer(1.0).timeout
	_shot(path + "_ruine.png")
	story.read_page(2); await get_tree().process_frame; ui.modal.queue_free(); ui.open = false
	print("CAVE nach Seite 2: ", story.line(), " Krähe lebt ", story._boss_alive("kraehe"))
	# Höhleneingang
	var cv: Dictionary = caves.caves[0]
	var d: Vector3 = cv["door"]
	player.global_position = d + Vector3(sin(cv["yaw"]), 0, cos(cv["yaw"])) * 6.0 + Vector3(0, 1, 0)
	player.yaw = cv["yaw"]; player.pitch = -0.05
	await get_tree().create_timer(1.0).timeout
	_shot(path + "_eingang.png")
	var dc0 := Camera3D.new(); add_child(dc0)
	dc0.global_position = d + Vector3(sin(cv["yaw"]), 0, cos(cv["yaw"])) * 11.0 + Vector3(0, 4, 0); dc0.look_at(d + Vector3(0, 1.5, 0)); dc0.make_current()
	await get_tree().create_timer(0.3).timeout; _shot(path + "_eingang2.png"); dc0.queue_free(); cam.make_current()
	# Stufe 3: Steinwächter
	story.st = 3; story.bosses["kraehe"] = true
	surv.give_tool("pick"); surv.give_tool("torch"); surv.select(surv.hotbar.find("torch"))
	caves.enter(0)
	await get_tree().create_timer(1.5).timeout
	player.pitch = -0.1
	await get_tree().create_timer(0.5).timeout
	_shot(path + "_innen.png")
	var dc := Camera3D.new(); add_child(dc); dc.fov = 70
	dc.global_position = caves.caves[0]["c"] + Vector3(0, 5, 12); dc.look_at(caves.caves[0]["c"] + Vector3(0, 0, -2)); dc.make_current()
	await get_tree().create_timer(0.3).timeout; _shot(path + "_innen2.png")
	dc.queue_free(); cam.make_current()
	player.yaw = 0.0
	print("CAVE drin: ", caves.current, " Lebewesen in Höhle ", creatures.list.filter(func(c): return c.cave == 0).size(), " Boss ", story._boss_alive("steinwaechter"))
	var o0: int = surv.count("ore") + surv.count("coal") + surv.count("gold")
	for k in 3: caves.vein_hit(k, player.global_position)
	print("CAVE Erz abgebaut: ", surv.count("ore") + surv.count("coal") + surv.count("gold") - o0)
	for c in creatures.list.duplicate():
		if c.get_meta("boss", "") == "steinwaechter": c.take_damage(9999.0, player)
	await get_tree().create_timer(0.5).timeout
	print("CAVE Seite 4 liegt: ", story.page_objs.has(4), " Obsidian ", surv.count("obs"))
	story.read_page(4); await get_tree().process_frame; ui.modal.queue_free(); ui.open = false
	print("CAVE Stufe ", story.st, " ", story.line(), " Urkeiler lebt ", story._boss_alive("urkeiler"))
	player.global_position = cv["c"] + Vector3(0, 0.4, -(caves.R - 3.5)); await get_tree().process_frame
	print("CAVE Truhe: ", caves.chest_near(player.global_position)); caves.open_chest()
	var st := save_state()
	print("CAVE Speicher-Pos draußen: ", st["pos"])
	caves.leave(); await get_tree().create_timer(1.0).timeout
	print("CAVE draußen: ", caves.current, " Spieler ", player.global_position)
	get_tree().quit()

func _ridetest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.42
	var base := HUT_POS + Vector3(16, 0, 14)
	clear_area(base, 12.0)
	build.ghost = Node3D.new(); build.ghost.position = Vector3(base.x, h(base.x, base.z), base.z)   # wie beim echten Bauen: Boden ebnen
	build._level_site(20, build.ghost.position, 0.0)
	var pen: Dictionary = build.add(20, build.ghost.position, 0.0)
	build.ghost.free(); build.ghost = null
	surv.add("a_pferd", 1); farm.use(pen)
	player.global_position = Vector3(base.x, h(base.x, base.z) + 0.3, base.z + 8.0)
	player.yaw = PI * 0.15; player.pitch = -0.2
	ride.toggle()
	print("RIDE ohne Sattel: reitet=", ride.riding)
	surv.give_tool("saddle")
	ride.toggle()
	print("RIDE mit Sattel: reitet=", ride.riding, " Gehege ", pen["store"].get("an"))
	var p0: Vector3 = player.global_position
	Input.action_press("move_f")
	await get_tree().create_timer(1.5).timeout
	_shot(path + "_reiten.png")
	Input.action_release("move_f")
	print("RIDE Strecke in 1,5 s: %.1f m" % p0.distance_to(player.global_position))
	await get_tree().create_timer(0.5).timeout
	ride.toggle()
	print("RIDE abgesessen: reitet=", ride.riding, " Pferd steht ", ride.free_pos != null, " Hinweis ", ride.prompt())
	var st := save_state()
	print("RIDE gespeichert: ", st["ride"])
	# Dampfwagen
	var cp := base + Vector3(14, 0, 0)
	for i in 40:
		if h(cp.x, cp.z) > WATER_H + 0.5 and cp.distance_to(ride.free_pos) > 6.0: break
		cp += Vector3(3, 0, 2)
	player.global_position = cp; player.global_position.y = h(player.global_position.x, player.global_position.z) + 0.3
	surv.give_tool("scar"); surv.add("coal", 2)
	ride.toggle()
	print("CAR fährt=", ride.riding, " fahrzeug=", ride.vehicle)
	p0 = player.global_position
	player.set_first_person(false)
	player.yaw = 0.0
	Input.action_press("move_f")
	await get_tree().create_timer(1.5).timeout
	print("CAR v=%.1f soll=%.1f fps=%d" % [Vector2(player.velocity.x, player.velocity.z).length(), ride.speed(false), Engine.get_frames_per_second()])
	_shot(path + "_dampfwagen.png")
	Input.action_release("move_f")
	print("CAR Strecke in 1,5 s: %.1f m  Kohle %d" % [p0.distance_to(player.global_position), surv.count("coal")])
	# gegen einen Baum fahren: der Wagen muss davor stehen bleiben
	var tb := -1; var tbd := 1e9
	for i in trees.size():
		var to: Vector3 = trees[i]["t"].origin
		var dd: float = Vector2(to.x - player.global_position.x, to.z - player.global_position.z).length()
		if trees[i]["alive"] and dd < tbd and dd > 12.0 and h(to.x, to.z) > WATER_H + 0.5: tbd = dd; tb = i
	if tb >= 0:
		var to: Vector3 = trees[tb]["t"].origin
		var st0: Vector3 = to + Vector3(0, 0, 7.0); st0.y = h(st0.x, st0.z) + 0.6
		player.global_position = st0; player.yaw = 0.0
		Input.action_press("move_f"); await get_tree().create_timer(2.0).timeout; Input.action_release("move_f")
		print("CAR Baum: Abstand Mitte %.2f m (Stamm bei z=%.1f, Wagen z=%.1f)" % [Vector2(to.x - player.global_position.x, to.z - player.global_position.z).length(), to.z, player.global_position.z])
	ride.toggle()
	print("CAR abgestellt: fährt=", ride.riding, " steht ", ride.car_pos, " Hinweis ", ride.prompt(), " save ", save_state()["ride"])
	# Jahreszeiten
	player.global_position = HUT_POS + Vector3(6, 2, 16); player.yaw = PI; player.pitch = -0.15
	player.set_first_person(false)
	for si in [2, 3]:
		seasons.forced = si; seasons._last = -1
		await get_tree().create_timer(2.0).timeout
		_shot(path + "_jz%d.png" % si)
		print("RIDE Jahreszeit ", seasons.name_now(), " Herbst ", seasons.autumn, " Schnee ", seasons.snow, " Wachstum x", seasons.grow_factor(), " Beeren ", seasons.berries_ok(), " kalt ", seasons.cold)
	print("RIDE Erfolge: ", rewards.got.keys())
	get_tree().quit()

func _deftest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	for c in creatures.list.duplicate(): creatures.remove(c)
	tod = 0.45
	var base := HUT_POS + Vector3(16, 0, 14)
	clear_area(base, 18.0)
	# Feuerwaffe: Gewehr gegen Banditen
	player.global_position = Vector3(base.x, h(base.x, base.z) + 0.3, base.z + 14.0)
	player.yaw = 0.0; player.pitch = -0.05
	surv.give_tool("rifle"); surv.add("patr", 10); surv.select(surv.hotbar.find("rifle"))
	var b = creatures.spawn("bandit", Vector3(base.x, h(base.x, base.z), base.z))
	b.spec = b.spec.duplicate(); b.spec["ai"] = "none"; b.state = "idle"; b.t_state = 999.0
	await get_tree().create_timer(0.5).timeout
	var hp0: float = b.hp
	for i in 3:
		var d: Vector3 = b.global_position + Vector3(0, 1.1, 0) - (player.global_position + Vector3(0, 1.45, 0))
		player.yaw = atan2(-d.x, -d.z); player.pitch = asin(clampf(d.normalized().y, -1, 1))
		await get_tree().process_frame
		player.shoot_cd = 0.0; player.shoot()
		if i == 0:
			await get_tree().create_timer(0.03).timeout; _shot(path + "_schuss.png")
		await get_tree().create_timer(0.4).timeout
	print("DEF Gewehr: Bandit Leben ", hp0, " -> ", b.hp, " tot=", not b.alive(), " Patronen ", surv.count("patr"))
	creatures.remove(b)
	# Verteidigung: Falle, Elektrozaun mit Generator, Kanone, Radar
	surv.add("coal", 20)
	build.add(29, Vector3(base.x - 6, h(base.x - 6, base.z), base.z), 0.0)
	var gen: Dictionary = build.add(6, Vector3(base.x + 6, h(base.x + 6, base.z + 6), base.z + 6), 0.0); gen["store"]["on"] = 1.0
	build.add(51, Vector3(base.x + 2, h(base.x + 2, base.z), base.z), 0.0)
	build.add(49, Vector3(base.x, h(base.x, base.z + 8), base.z + 8), 0.0)
	build.add(52, Vector3(base.x - 8, h(base.x - 8, base.z + 8), base.z + 8), 0.0)
	var foes := []
	for q in [Vector3(base.x - 6, 0, base.z), Vector3(base.x + 2, 0, base.z + 0.6), Vector3(base.x, 0, base.z - 14)]:
		var g = creatures.spawn("goblin", Vector3(q.x, h(q.x, q.z), q.z))
		g.spec = g.spec.duplicate(); g.spec["walk"] = 0.0; g.spec["run"] = 0.0; g.spec["aggro_r"] = 0.0; g.spec["roam"] = 0.0; g.state = "idle"; g.t_state = 999.0
		foes.append([g, g.hp])
	await get_tree().create_timer(6.0).timeout
	for f in foes: print("DEF Goblin ", ["Falle", "Zaun", "Kanone"][foes.find(f)], ": ", f[1], " -> ", f[0].hp)
	print("DEF Radar-Punkte: ", defense.radar_marks.size())
	# Angeln
	var wp := Vector3.ZERO
	for r in range(10, 120, 2):
		for k in 24:
			var q := HUT_POS + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * r
			if h(q.x, q.z) < WATER_H - 0.4 and wp == Vector3.ZERO:
				wp = q
	var dir := (wp - HUT_POS); dir.y = 0; dir = dir.normalized()
	var stand := wp - dir * 1.0
	for i in 30:
		if h(stand.x, stand.z) > WATER_H + 0.05: break
		stand -= dir * 0.5
	stand -= dir * 0.6
	player.global_position = Vector3(stand.x, h(stand.x, stand.z) + 0.3, stand.z)
	player.yaw = atan2(-dir.x, -dir.z); player.pitch = -0.25
	surv.give_tool("rod"); surv.select(surv.hotbar.find("rod"))
	await get_tree().create_timer(0.5).timeout
	print("DEF Angeln Hinweis: ", fishing.can_cast())
	fishing.act()
	await get_tree().create_timer(1.2).timeout
	_shot(path + "_warten.png")
	fishing.t = 0.05
	await get_tree().create_timer(0.3).timeout
	print("DEF Angeln Zustand: ", fishing.state, " · ", fishing.prompt(), " bob ", fishing.bob.global_position, fishing.bob.visible, " spieler ", player.global_position, " anim ", player.model.cur)
	_shot(path + "_angeln.png")
	var f0: int = surv.count("fish"); fishing.act()
	print("DEF Fisch gefangen: ", surv.count("fish") - f0)
	get_tree().quit()

## Später bauen am Hang (Würfelstil): Gehege, Palisaden, Hütte, Kiste wie mit try_place auf die steilste Stelle nahe der Hütte,
## dann Schwebe-Prüfung nur dieser Teile und Bilder. Nichts darf in der Luft hängen oder in höheren Blöcken stecken.
## Steigtest: läuft der Spieler 1-Block-Stufen hoch (Hänge bis 1 Block je Block)? KD_WINKEL setzt floor_max_angle zum Vergleich.
var _kakteen := []   # erste Kaktus-Stellen, nur für Testbilder (KD_BLICK=kaktus)
func _steigtest() -> void:
	await get_tree().create_timer(1.5).timeout
	for c in creatures.list.duplicate(): creatures.remove(c)
	if OS.get_environment("KD_WINKEL") != "": player.floor_max_angle = deg_to_rad(float(OS.get_environment("KD_WINKEL")))
	var spots := []
	var bi := floori(HUT_POS.x / VX); var bj := floori(HUT_POS.z / VX)
	var wueste := OS.get_environment("KD_WUESTE") != ""
	var rr := RandomNumberGenerator.new(); rr.seed = 5
	for t in 6000:
		var gi := (t % 54) * 3 - 80; var gj := (t / 54) * 3 - 80
		if wueste:
			var q := Vector2(rr.randf_range(-SIZE * 0.45, SIZE * 0.45), rr.randf_range(-SIZE * 0.45, SIZE * 0.45))
			if Biome.k(q.x, q.y) != Biome.WUESTE: continue
			gi = floori(q.x / VX) - bi; gj = floori(q.y / VX) - bj
		elif t >= 54 * 54: break
		if true:
			for d in ([Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)] if OS.get_environment("KD_DIAG") != "" else [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]):
				var ix := bi + gi; var iz := bj + gj; var ok := true; var rise := 0.0; var steile := 0
				var y0 := vq(ix, iz)
				if y0 < WATER_H + 0.5: continue
				for k in range(1, 9):   # 4 m weit: jede Stufe höchstens 1 Block, nie bergab, insgesamt ≥ 1,5 m hoch
					var dy := vq(ix + d.x * k, iz + d.y * k) - vq(ix + d.x * (k - 1), iz + d.y * (k - 1))
					if dy < -0.01 or dy > VX + 0.01: ok = false; break
					if dy > 0.01: steile += 1
					rise += dy
				# seitlich auch keine Wand (sonst ist es eine Rinne)
				if ok and rise >= 1.5 and spots.size() < 40: spots.append([ix, iz, d, rise, steile])
	if wueste:   # Stufenhöhen in der Wüste zählen
		var hist := {}; var nw := 0
		for t in 20000:
			var q := Vector2(rr.randf_range(-SIZE * 0.45, SIZE * 0.45), rr.randf_range(-SIZE * 0.45, SIZE * 0.45))
			if Biome.k(q.x, q.y) != Biome.WUESTE: continue
			nw += 1
			var ix := floori(q.x / VX); var iz := floori(q.y / VX)
			var dy := int(round(absf(vq(ix + 1, iz) - vq(ix, iz)) / VX))
			hist[dy] = hist.get(dy, 0) + 1
		print("STEIG Wüste Proben ", nw, " Stufen (Blöcke:Anzahl) ", hist, " an=", Biome.an, " SIZE=", SIZE)
	print("STEIG Stellen ", spots.size(), " Winkel ", rad_to_deg(player.floor_max_angle))
	var gut := 0; var n := 0
	for sp in spots:
		var d: Vector2i = sp[2]
		var st := Vector3((sp[0] + 0.5) * VX, vq(sp[0], sp[1]) + 0.1, (sp[1] + 0.5) * VX)
		player.global_position = st; player.velocity = Vector3.ZERO
		player.yaw = atan2(-float(d.x), -float(d.y))
		Input.action_press("move_f")
		await get_tree().create_timer(2.2).timeout
		Input.action_release("move_f")
		var gain: float = player.global_position.y - st.y + 0.1
		var weit := Vector2(player.global_position.x - st.x, player.global_position.z - st.z).length()
		n += 1
		if weit > (3.6 * 1.41 if absi(d.x) + absi(d.y) == 2 else 3.6) * 0.95: gut += 1
		print("STEIG %d %s Anstieg %.1f m (%d Stufen) -> %.1f m weit, %.1f m hoch" % [n, str(d), sp[3], sp[4], weit, gain])
	print("STEIG Ergebnis %d von %d hochgelaufen" % [gut, n])
	get_tree().quit()

func _bauhang(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	for c in creatures.list.duplicate(): creatures.remove(c)
	tod = 0.42; _apply_tod(); ui.visible = false
	var best := HUT_POS; var bs := 0.0
	for gx in range(-12, 13):
		for gz in range(-12, 13):
			var q := HUT_POS + Vector3(gx * 4.0, 0, gz * 4.0)
			if q.distance_to(HUT_POS) < 14.0 or in_lake(q, 8.0) or h(q.x, q.z) < WATER_H + 2.0 or h(q.x - 8, q.z - 7) < WATER_H + 1.0: continue
			var d := absf(h(q.x + 4, q.z) - h(q.x - 4, q.z)) + absf(h(q.x, q.z + 4) - h(q.x, q.z - 4))
			if d > bs and d < 4.5: bs = d; best = q
	best.y = h(best.x, best.z); clear_area(best, 14.0)
	print("BAUHANG Stelle ", best, " Hang ", snappedf(bs, 0.01))
	var items := [[20, Vector3(0, 0, 0), 0.0], [27, Vector3(-7, 0, -6), 0.0], [27, Vector3(-3, 0, -6), 0.0], [28, Vector3(1, 0, -6), 0.0], [54, Vector3(8, 0, 2), 0.3], [27, Vector3(-7, 0, 6), PI / 2]]
	var nodes := []
	for it in items:
		var gp: Vector3 = best + it[1]; gp.y = h(gp.x, gp.z)
		build.ghost = Node3D.new(); build.ghost.position = gp
		if build.levels(it[0]): build._level_site(it[0], build.ghost.position, it[2])
		var d: Dictionary = build.add(it[0], build.ghost.position, it[2])
		nodes.append(d["node"]); build.ghost.free(); build.ghost = null
	await get_tree().create_timer(2.0).timeout
	var bad := 0
	for n in nodes:
		for mi in (n as Node).find_children("*", "GeometryInstance3D", true, false):
			var ab: AABB = (mi as VisualInstance3D).get_aabb()
			ab = (mi as Node3D).global_transform * ab
			if ab.size.y < 0.05: continue
			var g := ground_span(ab.position.x + 0.1, ab.position.z + 0.1, ab.end.x - 0.1, ab.end.z - 0.1)
			if mi.get_parent() == n and ab.position.y > g.x + 0.12 and ab.position.y < g.y + 0.6: bad += 1; print("BAUHANG schwebt ", n.name, "/", mi.name, " ", snappedf(ab.position.y - g.x, 0.01))
			if absf(g.y - g.x) > 0.01 and ab.size.x < 6.0: print("BAUHANG uneben unter ", n.name, "/", mi.name, " ", g)
	print("BAUHANG fertig, schwebend ", bad)
	player.global_position = best + Vector3(0, 1, 14)
	await _look_shot(path + "_a.png", best + Vector3(-4, 7, 15), best)
	await _look_shot(path + "_b.png", best + Vector3(14, 6, -10), best)
	get_tree().quit()

func _farmtest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	for c in creatures.list.duplicate(): creatures.remove(c)
	tod = 0.42
	var base := HUT_POS + Vector3(16, 0, 14)
	clear_area(base, 12.0)
	build.ghost = Node3D.new(); build.ghost.position = Vector3(base.x, h(base.x, base.z), base.z)   # wie beim echten Bauen: Boden ebnen
	build._level_site(20, build.ghost.position, 0.0)
	var pen: Dictionary = build.add(20, build.ghost.position, 0.0)
	build.ghost.free(); build.ghost = null
	player.global_position = Vector3(base.x, h(base.x, base.z) + 0.3, base.z + 7.0)
	player.yaw = 0.0; player.pitch = -0.3; player.model_yaw = 0.0
	surv.add("coin", 200)
	for k in ["a_huhn", "a_huhn", "a_schaf", "a_kuh", "a_pferd"]: surv.add(k, 1)
	surv.add("wheat", 12)
	for i in 6: farm.use(pen)
	print("FARM Tiere: ", pen["store"].get("an"), " Futter ", pen["store"].get("feed"), " Text: ", farm.text(pen))
	await get_tree().create_timer(4.0).timeout
	_shot(path + "_gehege.png")
	farm._tick(pen, 200.0)
	print("FARM nach 200 s: ", pen["store"].get("pr"), " Futter ", pen["store"].get("feed"), " Text: ", farm.text(pen))
	var e0: int = surv.count("egg"); farm.use(pen)
	print("FARM eingesammelt: Eier ", surv.count("egg") - e0, " Wolle ", surv.count("wool"), " Milch ", surv.count("milk"))
	print("FARM Pferd holen: ", farm.take_horse(), " Tiere ", pen["store"].get("an"))
	surv.save_game()
	get_tree().quit()

func _crtest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	for c in creatures.list.duplicate(): creatures.remove(c)
	tod = 0.45
	var base := HUT_POS + Vector3(16, 0, 14)
	clear_area(base, 16.0)
	player.global_position = Vector3(base.x, h(base.x, base.z) + 0.3, base.z + 7.5)
	player.yaw = 0.0; player.pitch = -0.18; player.model_yaw = 0.0
	var ks := ["hirsch", "hirsch", "fuchs", "huhn", "wildschwein", "wildschaf", "wolf", "bandit", "untoter", "goblin"]
	var cs := []
	for i in ks.size():
		var p := base + Vector3(-11.0 + i * 2.4, 0, 0)
		var c = creatures.spawn(ks[i], Vector3(p.x, h(p.x, p.z), p.z))
		c.state = "idle"; c.t_state = 999.0; c.yaw = 0.0; c.spec = c.spec.duplicate(); c.spec["ai"] = "none"; c.spec["flee_r"] = 0.0
		cs.append(c)
	await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png(path + "_reihe.png")
	for c in cs: c.yaw = PI * 0.5
	await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png(path + "_seite.png")
	for c in cs: creatures.remove(c)
	# Kampf: Bandit greift an, Spieler mit Holzschwert
	surv.give_tool("wsword"); surv.select(surv.hotbar.find("wsword"))
	var b = creatures.spawn("bandit", Vector3(base.x, h(base.x, base.z), base.z + 3.0))
	var hp0: float = surv.hp
	for i in 80:
		await get_tree().create_timer(0.1).timeout
		var d: Vector3 = b.global_position - player.global_position
		player.yaw = atan2(-d.x, -d.z)
		if i % 8 == 0: target = find_target(player.global_position, Vector3(-sin(player.yaw), 0, -cos(player.yaw))); player._act()
		if i == 20: get_viewport().get_texture().get_image().save_png(path + "_kampf.png")
		if not b.alive(): break
	print("CR Kampf: Bandit tot=", not b.alive(), " Spieler-Leben ", snappedf(hp0, 1), " -> ", snappedf(surv.hp, 1), " Münzen ", surv.count("coin"))
	# Jagd: Hirsch mit Bogen
	surv.give_tool("bow"); surv.add("arw", 5, false); surv.select(surv.hotbar.find("bow"))
	var hz = creatures.spawn("hirsch", Vector3(base.x, h(base.x, base.z + 10), base.z - 6.0))
	hz.spec = hz.spec.duplicate(); hz.spec["flee_r"] = 0.0
	player.pitch = -0.02
	for i in 30:
		var d: Vector3 = hz.global_position + Vector3(0, 0.9, 0) - (player.global_position + Vector3(0, 1.45, 0))
		player.yaw = atan2(-d.x, -d.z); player.pitch = atan2(d.y, Vector2(d.x, d.z).length()) + 0.02
		player.update_cam()
		player.shoot()
		await get_tree().create_timer(1.0).timeout
		if not hz.alive(): break
	await get_tree().create_timer(2.0).timeout
	print("CR Jagd: Hirsch Zustand=", hz.state, " Pfeile übrig ", surv.count("arw"))
	surv.give_tool("knife")
	player.global_position = hz.global_position + Vector3(0, 0.3, 1.2)
	await get_tree().create_timer(0.3).timeout
	var tg := find_target(player.global_position, (hz.global_position - player.global_position).normalized())
	print("CR Ziel am Kadaver: ", tg.get("k", ""), " · ", target_text(tg))
	target = tg; interact(player)
	print("CR nach Ausnehmen: Fleisch ", surv.count("meat"), " Fell ", surv.count("hide"))
	# Tod & Wiederbeleben
	damage_player(500.0, null)
	await get_tree().create_timer(4.5).timeout
	print("CR nach Tod: tot=", player_dead, " Leben ", surv.hp)
	# Nacht: Untote erscheinen
	tod = 0.9
	for i in 8: creatures._spawner()
	print("CR Nacht: Untote ", creatures._count("untoter"), " Lager ", creatures.camps.size(), " Wild ", creatures.list.size())
	get_tree().quit()


func _wpntest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45
	var base := HUT_POS + Vector3(16, 0, 14); clear_area(base, 10.0)
	player.global_position = Vector3(base.x, h(base.x, base.z) + 0.2, base.z)
	player.model_yaw = -PI * 0.5; player.yaw = 0.0; player.pitch = -0.1; player.cam_dist = 2.2
	for t in ["wsword", "bow", "sword"]:
		surv.give_tool(t); surv.select(surv.hotbar.find(t))
		await get_tree().create_timer(0.6).timeout
		get_viewport().get_texture().get_image().save_png(path + "_" + t + ".png")
	player.start_attack()
	await get_tree().create_timer(0.22).timeout
	get_viewport().get_texture().get_image().save_png(path + "_hieb.png")
	get_tree().quit()


## Test Bauen: alle Gebäude nebeneinander, Feld wachsen lassen, Tor, Brunnen
func _bautest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	for c in creatures.list.duplicate(): creatures.remove(c)
	tod = 0.42
	var base := HUT_POS + Vector3(24, 0, 20)
	clear_area(base, 30.0)
	var rows := [[54, 55, 56, 19, 24], [30, 31, 21, 22, 4, 9], [27, 28, 3, 3, 3, 20], [13, 17, 40, 41, 42, 44, 45, 35, 18, 14, 5, 16]]
	var gap := [8.0, 7.0, 6.0, 2.6]
	var z := -10.0
	for ri in rows.size():
		var x := -16.0
		for id in rows[ri]:
			var p := base + Vector3(x, 0, z); p.y = h(p.x, p.z)
			var pc: Dictionary = build.add(id, p, 0.0)
			if id == 3:
				pc["store"] = {"c": ["wheat", "carrot", "pumpkin"][int(x) % 3], "t": clock - 140.0 * (1 + int(x) % 3)}
			x += gap[ri]
		z += [9.0, 8.0, 7.0, 4.0][ri]
	await get_tree().create_timer(1.5).timeout
	player.global_position = base + Vector3(0, h(base.x, base.z + 22) - base.y + 0.3, 22); player.global_position.y = h(base.x, base.z + 22) + 0.3
	player.yaw = 0.0; player.pitch = -0.35; player.cam_dist = 6.0
	await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png(path + "_a.png")
	player.global_position = Vector3(base.x - 26, h(base.x - 26, base.z - 4) + 0.3, base.z - 4)
	player.yaw = -PI * 0.5; player.pitch = -0.25
	await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png(path + "_b.png")
	# Begehbar? Spieler läuft durch die Tür in die Hütte (54)
	var hut54: Dictionary = build.placed.filter(func(q): return int(q["id"]) == 54)[0]
	var door: Vector3 = hut54["node"].to_global(Vector3(-1.0, 0, 3.5))
	player.global_position = door + Vector3(0, 0.5, 0)
	player.yaw = 0.0; player.pitch = -0.1
	for i in 30:
		Input.action_press("move_f"); await get_tree().create_timer(0.05).timeout
	Input.action_release("move_f")
	var inside: Vector3 = hut54["node"].to_local(player.global_position)
	print("BAU in Hütte: lokal ", inside.snapped(Vector3.ONE * 0.1), " drin=", absf(inside.x) < 2.0 and absf(inside.z) < 2.0)
	get_viewport().get_texture().get_image().save_png(path + "_innen.png")
	var fs: Array = build.placed.filter(func(q): return int(q["id"]) == 3)
	print("BAU Teile ", build.placed.size(), " Felder: ", fs.map(func(q): return [q["store"].get("c", ""), build.field_stage(q)]))
	get_tree().quit()


func fill_settlement(box: VBoxContainer) -> void: settlers.fill(box)


## Test Siedler: Siedlung bauen, Wanderer anwerben, Berufe, 4-fache Zeit
func _shot(path: String) -> void:
	if DisplayServer.get_name() == "headless": return
	if OS.get_environment("NOHUD") == "1":   # Bilder für Ladebildschirm/Werbung ohne Oberfläche
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func _sttest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	for c in creatures.list.duplicate():
		if c.spec.get("ai", "") == "hostile": creatures.remove(c)
	tod = 0.3
	var b := HUT_POS + Vector3(14, 0, 10)
	var items := [[2, Vector3(0, 0, 0)], [19, Vector3(9, 0, -2)], [22, Vector3(-5, 0, 5)], [3, Vector3(-6, 0, -7)], [3, Vector3(-1, 0, -7)], [55, Vector3(6, 0, 10)], [54, Vector3(-4, 0, 13)]]
	for e in items:
		var p: Vector3 = b + e[1]; p.y = h(p.x, p.z)
		build.add(e[0], p, 0.0)
	surv.add("cmeat", 20, false); surv.add("wheat", 6, false); surv.add("meat", 4, false)
	var wl: Array = settlers.list.filter(func(x): return not x.recruited)
	while wl.size() < 6:
		settlers._spawn_wanderer(); wl = settlers.list.filter(func(x): return not x.recruited)
	var jobs := [1, 2, 7, 3, 4, 5]
	for i in 6:
		var w = wl[i]
		w.position = b + Vector3(randf_range(-3, 3), 0, randf_range(2, 5)); w.position.y = h(w.position.x, w.position.z)
		settlers.recruit(w)
		w.set_job(jobs[i])
	# Saat ins Lager
	settlers.put("wheat", 4); settlers.put("meat", 3)
	print("ST Kapazität ", settlers.capacity(), " Siedler ", settlers.settlers().size(), " Lager ", settlers.stock())
	player.global_position = b + Vector3(0, 0, 16); player.global_position.y = h(player.global_position.x, player.global_position.z) + 0.3
	player.yaw = 0.0; player.pitch = -0.4; player.cam_dist = 7.0
	var fast: bool = DisplayServer.get_name() == "headless"
	Engine.time_scale = 4.0 if fast else 1.0
	await get_tree().create_timer(25.0 * (4.0 if fast else 0.1), true, false, false).timeout
	_shot(path + "_a.png")
	if not fast: get_tree().quit(); return
	await get_tree().create_timer(95.0 * 4.0, true, false, false).timeout
	Engine.time_scale = 1.0
	print("ST nach 120 s: Lager ", settlers.stock(), " Stufe ", settlers.STAGES[settlers.stage])
	for x in settlers.settlers(): print("ST  ", x.nm, " ", settlers.JOBS[x.job], " Zustand ", x.state, " Hunger ", int(x.hun), " Laune ", int(x.mood), " trägt ", x.carry)
	_shot(path + "_b.png")
	ui.tab = 3; ui.toggle()
	await get_tree().create_timer(0.5).timeout
	_shot(path + "_menu.png")
	get_tree().quit()

func fill_research(box: VBoxContainer) -> void: research.fill(box)


func _realmtest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.4
	print("RT Orte: ", realm.places.map(func(p): return [p["nm"], p["t"], Vector2(p["pos"].x, p["pos"].z).round()]))
	var v: Dictionary = realm.places.filter(func(p): return p["t"] == "v")[0]
	var f: Dictionary = realm.places.filter(func(p): return p["t"] == "f")[0]
	for pl in [v, f]:
		var c: Vector3 = pl["pos"]
		player.global_position = c + Vector3(0, 0, 30); player.global_position.y = h(c.x, c.z + 30) + 0.3
		player.yaw = 0.0; player.pitch = -0.28; player.cam_dist = 6.0
		for cr in creatures.list:
			if cr.fortress >= 0: cr.spec = cr.spec.duplicate(); cr.spec["aggro_r"] = 0.0
		await get_tree().create_timer(1.5).timeout
		_shot(path + "_" + pl["t"] + ".png")
	map.toggle(); await get_tree().create_timer(0.5).timeout; _shot(path + "_karte.png"); map.toggle()
	# Handel
	surv.add("coin", 100, false)
	var tr = v["npcs"].filter(func(n): return n.trader)[0]
	realm.trade_open(tr); await get_tree().create_timer(0.5).timeout; _shot(path + "_handel.png"); ui.toggle()
	# Festung erobern
	for g in f["guards"].duplicate():
		if is_instance_valid(g): g.take_damage(999.0, player)
	await get_tree().create_timer(0.5).timeout
	print("RT Festung erobert: ", f["own"], " Ruhm ", realm.fame, " Münzen ", surv.count("coin"))
	# Thron + Krönung Häuptling
	var tp := HUT_POS + Vector3(10, 0, 8); tp.y = h(tp.x, tp.z)
	build.add(35, tp, 0.0)
	print("RT Titel-Bedingungen Häuptling: ", realm.need(1))
	get_tree().quit()


func _titlefilm(path: String) -> void:
	await get_tree().create_timer(2.0, true).timeout
	for k in 4:
		title._shot_i = k; title.show_title()
		await get_tree().create_timer(8.5, true).timeout
		await _shot(path + "_film%d.png" % (k + 1))
	get_tree().quit()

func _titleshot(path: String) -> void:
	for k in 3:   # alle Hintergrundszenen des Titels
		title._shot_i = k; title.show_title()
		await get_tree().create_timer(3.0, true).timeout
		await _shot(path + ("_titel.png" if k == 0 else "_titel%d.png" % (k + 1)))
	title.show_create()
	await get_tree().create_timer(1.0, true).timeout
	_shot(path + "_figur.png")
	title.show_options("title")
	await get_tree().create_timer(1.0, true).timeout
	_shot(path + "_optionen.png")
	title.show_slots()
	await get_tree().create_timer(1.0, true).timeout
	_shot(path + "_slots.png")
	surv.save_game()
	print("EXPORT -> ", title._export_save(load("res://scripts/survival.gd").slot()))
	title.show_import()
	await get_tree().create_timer(1.0, true).timeout
	_shot(path + "_import.png")
	title.show_pause()
	await get_tree().create_timer(1.0, true).timeout
	_shot(path + "_pause.png")
	title._resume()
	realm.arms = {"s": 3, "c": 0, "c2": 8, "p": 3}; realm.court()
	await get_tree().create_timer(1.0, true).timeout
	_shot(path + "_wappen.png")
	get_tree().quit()


func _tourtest(path: String) -> void:
	await get_tree().create_timer(2.5).timeout
	_shot(path + "_start.png")
	tod = 0.88
	player.yaw = PI * 0.8
	for i in 6: creatures._spawner()
	for c in creatures.list:
		if c.kind == "untoter": c.position = player.global_position + Vector3(randf_range(-6, 6), 0, randf_range(-12, -6)).rotated(Vector3.UP, player.yaw); c.position.y = h(c.position.x, c.position.z)
	await get_tree().create_timer(1.5).timeout
	_shot(path + "_nacht.png")
	get_tree().quit()


## Leistungsmessung: Zeichenaufrufe, Objekte, Dreiecke, Skript-/Physikzeit an 3 Orten
## Test: Gegner-Aufstellung (Vielfalt, Waffen, Schilde, Wappenfarben)
func _foetest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45; ui.visible = false; hud.visible = false; hud_chips.visible = false
	var c0 := HUT_POS + Vector3(14, 0, 14)
	clear_area(c0, 14.0)
	var row := [["bandit", {}], ["bandit", {}], ["bandit", {}], ["soldat", {"herald": realm.HERALD[0]}], ["soldat", {"herald": realm.HERALD[1]}], ["soldat", {"herald": realm.HERALD[2]}],
		["ritter", {"herald": realm.HERALD[0]}], ["ritter", {"herald": realm.HERALD[3]}], ["nordmann", {}], ["nordmann", {}], ["nordmann", {}], ["jarl", {}], ["berittener", {"herald": realm.HERALD[1]}], ["katapult", {}]]
	for i in row.size():
		var p := c0 + Vector3((i - row.size() / 2.0) * 1.3, 0, 0); p.y = h(p.x, p.z)
		var c = creatures.spawn(row[i][0], p, row[i][1])
		creatures.list.erase(c); c.yaw = 0.0; c.rotation.y = 0.0; c._play("idle", 0.0)
	player.set_physics_process(false); player.visible = false
	for k in 3:
		var cp: Vector3 = [c0 + Vector3(0, h(c0.x, c0.z) + 1.6, 9.5), c0 + Vector3(0, h(c0.x, c0.z) + 1.6, -9.5), c0 + Vector3(-2.0, h(c0.x, c0.z) + 1.3, 3.2)][k]
		cam.global_position = cp; cam.look_at(c0 + Vector3(-2.0 if k == 2 else 0.0, h(c0.x, c0.z) + 1.0, 0))
		_lawn_follow()
		await get_tree().create_timer(1.0).timeout
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [path, k])
	get_tree().quit()

## Test: Nordmänner-Insel aus mehreren Blickwinkeln + Wiese
func _isletest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.42
	ui.visible = false; hud.visible = false; hud_chips.visible = false
	story._spawn_norse()
	var sl := []
	for r in [0.0, 4.0, 8.0, 12.0, 16.0, 20.0, 24.0]:
		var q: Vector2 = ISLE + Vector2(5, 4) + Vector2(r, 0)
		sl.append("r%d h%.1f s%.2f" % [r, h(q.x, q.y), 1.0 - _terrain_normal(q.x, q.y).y])
	print("ISLE hang ", sl)
	print("ISLE lake2=", lake2, " island=", story.island, " Nordmänner=", creatures.list.filter(func(c): return c.kind in ["nordmann", "jarl"]).size())
	for pl in realm.places: print("ISLE Ort ", pl["nm"], " ", pl["pos"], " im See: ", in_lake(pl["pos"]))
	for cp in creatures.camps: print("ISLE Lager ", cp["pos"], " im See: ", in_lake(cp["pos"]))
	player.set_physics_process(false); player.visible = false
	var I: Vector3 = story.island
	var land := Vector3(-I.x, 0, -I.z).normalized()
	var side := Vector3(-land.z, 0, land.x)
	var views := [[I + land * 55.0 + Vector3(0, 6, 0), I + Vector3(0, 3, 0)], [I + land * 30.0 + side * 25.0 + Vector3(0, 28, 0), I],
		[I + land * 22.0 + side * 3.0 + Vector3(0, 3.5, 0), I + land * 10.0 + Vector3(0, 2.5, 0)], [I + land * 7.0 + side * 6.0 + Vector3(0, 3.0, 0), I + Vector3(-3, 3, -4)],
		[HUT_POS + Vector3(4.5, h(HUT_POS.x + 4.5, HUT_POS.z + 5) + 2.4, 5), HUT_POS + Vector3(0, h(HUT_POS.x, HUT_POS.z) + 0.3, 0)]]
	for e in roads.edges:
		var pts: Array = e[2]; var mid: Vector3 = pts[pts.size() / 2]; var nx: Vector3 = pts[mini(pts.size() - 1, pts.size() / 2 + 6)]
		var dir := (nx - mid).normalized()
		views.append([mid - dir * 14.0 + Vector3(0, 5, 0), mid + dir * 10.0])
		print("ISLE Straße ", e[0], "→", e[1], " ", int(e[3]), " m")
	views.append([Vector3(0, 230, 1), Vector3(0, 0, 0)])
	print("ISLE Start ", HUT_POS, " seed ", world_seed)
	for i in views.size():
		var v: Array = views[i]
		cam.global_position = v[0]; if cam.global_position.y < h(v[0].x, v[0].z) + 0.5: cam.global_position.y = h(v[0].x, v[0].z) + 1.6
		cam.look_at(v[1])
		_lawn_follow()
		await get_tree().create_timer(0.8).timeout
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [path, i])
	get_tree().quit()

func _perftest(path: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--q="): set_quality(int(a.substr(4)))
	await get_tree().create_timer(2.0).timeout
	tod = 0.45
	var v: Dictionary = realm.places.filter(func(p): return p["t"] == "v")[0]
	var spots := [["Start", player.global_position, player.yaw], ["Dorf", v["pos"] + Vector3(0, 0, 26), 0.0],
		["Dorf_fern", v["pos"] + Vector3(0, 0, 75), 0.0]]
	if "--perffeld" in OS.get_cmdline_user_args():
		var fpos: Vector3 = HUT_POS + Vector3(12, 0, -10)
		clear_area(fpos, 6.0)
		for k in 3:   # drei Felder mit Weizen, Karotten, Kürbis nebeneinander
			var PC = load("res://scripts/pieces.gd"); var fn: Node3D = PC.field(); add_child(fn)
			fn.global_position = Vector3(fpos.x - 4.6 + k * 4.6, h(fpos.x - 4.6 + k * 4.6, fpos.z) + 0.02, fpos.z)
			PC.field_crops(fn, ["wheat", "carrot", "pumpkin"][k], 3)
		spots = [["Feld", fpos + Vector3(0, 0, 5.5), 0.0]]
	while imp and (imp.baking or not _imp_ready): await get_tree().process_frame   # Baum-Bildtafeln fertig backen lassen
	if "--perfcpu" in OS.get_cmdline_user_args():   # Skriptzeit je Kind-Knoten (headless, ohne Grafik)
		var mt := func() -> float:
			var t := 0.0; var ph := 0.0
			for i in 90:
				await get_tree().process_frame
				t += Performance.get_monitor(Performance.TIME_PROCESS); ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
			print("CPU   process %.2f · physics %.2f · main._process %.2f ms" % [t / 90.0 * 1000.0, ph / 90.0 * 1000.0, _mp_us / 90.0 / 1000.0]); _mp_us = 0
			return (t + ph) / 90.0 * 1000.0
		await get_tree().create_timer(1.0).timeout
		var cnt := {}
		for n in find_children("*", "", true, false):
			var c := n.get_class()
			if c in ["CPUParticles3D", "GPUParticles3D", "AnimationPlayer", "AnimationTree", "Skeleton3D", "Label", "Label3D", "CharacterBody3D", "RigidBody3D", "Area3D", "OmniLight3D", "SpotLight3D", "AudioStreamPlayer3D", "Timer", "Tween", "NavigationAgent3D", "VisibleOnScreenNotifier3D"]:
				var k2 := c + (" aktiv" if (n is AnimationPlayer and (n as AnimationPlayer).is_playing() and (n as AnimationPlayer).callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL) or (n is CPUParticles3D and (n as CPUParticles3D).emitting and (n as Node3D).is_visible_in_tree()) else "")
				cnt[k2] = int(cnt.get(k2, 0)) + 1
		print("NODES ", cnt)
		Engine.set_meta("prof", {})
		var base: float = await mt.call()
		var pd: Dictionary = Engine.get_meta("prof", {}); var ks := pd.keys(); ks.sort_custom(func(x, y): return pd[x] > pd[y])
		for k in ks.slice(0, 18): print("PROF %-34s %.2f ms" % [k, pd[k] / 90.0 / 1000.0])
		print("CPU gesamt %.2f ms (process+physics)" % base)
		var groups := {"Figuren (Tiere/Siedler/Reich)": [creatures, settlers, realm], "UI (CanvasLayer)": get_children().filter(func(c): return c is CanvasLayer),
			"Spieler": [player], "Rest ohne Spieler/UI": get_children().filter(func(c): return not (c is CanvasLayer) and c != player and not c in [creatures, settlers, realm])}
		for gname in groups:
			var pms := []
			for ch in groups[gname]: pms.append(ch.process_mode); ch.process_mode = Node.PROCESS_MODE_DISABLED
			var t: float = await mt.call()
			for i in groups[gname].size(): groups[gname][i].process_mode = pms[i]
			print("CPU  %-32s %.2f ms" % [gname, base - t])
		var pm0 := process_mode
		var t2: float = await mt.call()
		print("CPU  nochmal gesamt %.2f ms" % t2)
		get_tree().quit(); return
	if "--perfpause" in OS.get_cmdline_user_args():
		title.show_pause(); await get_tree().create_timer(0.6).timeout; _shot(path + "_pause.png"); get_tree().quit(); return
	if "--perfbench" in OS.get_cmdline_user_args():
		await bench(); await get_tree().create_timer(0.5).timeout; _shot(path + "_bench.png"); get_tree().quit(); return
	if "--perffill" in OS.get_cmdline_user_args():   # Pixelkosten je Bestandteil (Software-GPU: Zeit ~ Füllrate, wie am iPhone)
		get_viewport().scaling_3d_scale = 1.0
		player.global_position = spots[0][1]; player.yaw = spots[0][2]; player.pitch = -0.15
		var vp_rid := get_viewport().get_viewport_rid()
		var meas := func(nm: String) -> void:
			await get_tree().create_timer(0.6).timeout
			var g := 0.0; var c := 0.0; var t0 := Time.get_ticks_usec()
			for i in 12:
				await get_tree().process_frame
				g += RenderingServer.viewport_get_measured_render_time_gpu(vp_rid); c += RenderingServer.viewport_get_measured_render_time_cpu(vp_rid)
			print("FILL %-14s gpu %.1f ms · cpu %.1f ms · wand %.1f ms · Aufrufe %d" % [nm, g / 12.0, c / 12.0, (Time.get_ticks_usec() - t0) / 12000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		await meas.call("alles")
		for l in lawns: (l[0] as Node3D).visible = false
		await meas.call("ohne Rasen")
		for l in lawns: (l[0] as Node3D).visible = true
		sun.shadow_enabled = false; await meas.call("ohne Schatten"); sun.shadow_enabled = true
		env.glow_enabled = false; await meas.call("ohne Glow"); env.glow_enabled = quality >= 1
		var fg := env.fog_enabled; env.fog_enabled = false; await meas.call("ohne Nebel"); env.fog_enabled = fg
		for v2 in veg: (v2[0] as Node3D).visible = false
		await meas.call("ohne Pflanzen")
		for v2 in veg: (v2[0] as Node3D).visible = true
		var s0 := get_viewport().scaling_3d_scale; get_viewport().scaling_3d_scale = 0.5; await meas.call("Aufl. 50 %"); get_viewport().scaling_3d_scale = s0
		get_tree().quit(); return
	if "--perfaufrufe" in OS.get_cmdline_user_args():   # Zeichenaufrufe je Gruppe (Dorf): Gruppe ausblenden, Unterschied messen
		player.global_position = spots[1][1]; player.global_position.y = h(spots[1][1].x, spots[1][1].z) + 0.3; player.yaw = spots[1][2]; player.pitch = -0.15
		var dc := func() -> int:
			for i in 4: await get_tree().process_frame
			return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		await get_tree().create_timer(1.5).timeout
		if OS.has_environment("KD_LISTE"):   # wer steckt hinter den namenlosen Reich-Teilen mit Schatten und hinter „Events“?
			var cnt := {}
			for g in realm.find_children("@*", "GeometryInstance3D", true, false) + events.find_children("*", "GeometryInstance3D", true, false):
				if (g as Node3D).global_position.distance_to(player.global_position) > 120.0 or not (g as Node3D).is_visible_in_tree(): continue
				if g.get_parent() == null or (g is MeshInstance3D and (g as MeshInstance3D).mesh == null) or (g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh == null): continue
				var k := "%s · %s/%s/%s · S%d" % [g.get_class(), g.get_parent().get_parent().get_parent().name if g.get_parent().get_parent() and g.get_parent().get_parent().get_parent() else "", g.get_parent().get_parent().name if g.get_parent().get_parent() else "", g.get_parent().name, (g as GeometryInstance3D).cast_shadow]
				cnt[k] = cnt.get(k, 0) + 1
			var ks := cnt.keys(); ks.sort_custom(func(x, y): return cnt[x] > cnt[y])
			for k in ks.slice(0, 40): print("LISTE %4d %s" % [cnt[k], k])
			get_tree().quit(); return
		var base: int = await dc.call(); print("AUFRUFE gesamt %d" % base)
		for i in 3: print("AUFRUFE nochmal %d" % await dc.call())
		var rs := env.reflected_light_source; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED; print("AUFRUFE ohne Himmelsspiegelung %d" % await dc.call()); env.reflected_light_source = rs
		var tsp := tod_speed; tod_speed = 0.0; print("AUFRUFE Tageszeit steht %d" % await dc.call()); print("AUFRUFE Tageszeit steht %d" % await dc.call()); tod_speed = tsp
		base = await dc.call()
		var gruppen := {"Pflanzen klein (55 m)": veg.filter(func(e): return e[2]).map(func(e): return e[0]),
			"Büsche/Steine (140 m)": veg.filter(func(e): return not e[2] and e[1] > 0.0).map(func(e): return e[0]),
			"Bäume": veg.filter(func(e): return e[1] == 0.0).map(func(e): return e[0]), "Rasen": lawns.map(func(e): return e[0])}
		for c in get_children():
			if c is Node3D and not c is MultiMeshInstance3D and not lawns.any(func(e): return e[0] == c) and c != player:
				var gn := "namenlos " + c.get_class() if String(c.name).begins_with("@") else String(c.name)
				if not gruppen.has(gn): gruppen[gn] = []
				gruppen[gn].append(c)
		for g in realm.find_children("*", "GeometryInstance3D", true, false):   # Reich nach Teil-Namen aufschlüsseln
			var gn := "Reich/" + String(g.name).rstrip("0123456789@").trim_suffix("@") + ("" if (g as GeometryInstance3D).cast_shadow == 0 else " (S)")
			if not gruppen.has(gn): gruppen[gn] = []
			gruppen[gn].append(g)
		var erg := []
		for gname in gruppen:
			if OS.has_environment("KD_KURZ") and not gname in ["Realm", "Bäume", "Settlers", "Creatures", "Story", "Events", "namenlos MeshInstance3D", "namenlos DirectionalLight3D", "Seasons", "Ride"]: continue
			var ns: Array = gruppen[gname].filter(func(x): return (x as Node3D).visible)
			if ns.is_empty(): continue
			for x in ns: (x as Node3D).visible = false
			var d: int = base - await dc.call()
			for x in ns: (x as Node3D).visible = true
			if d > 3: erg.append([d, gname])
		erg.sort_custom(func(x, y): return x[0] > y[0])
		for e in erg: print("AUFRUFE %-36s %4d" % [e[1], e[0]])
		sun.shadow_enabled = false; print("AUFRUFE Sonnenschatten aus: -%d" % (base - await dc.call())); sun.shadow_enabled = true
		for gname in ["Pflanzen klein (55 m)", "Büsche/Steine (140 m)", "Bäume"]:
			var ns: Array = gruppen[gname]; var cs := ns.map(func(x): return (x as GeometryInstance3D).cast_shadow)
			for x in ns: (x as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			print("AUFRUFE Schatten %-28s -%d" % [gname, base - await dc.call()])
			for i in ns.size(): (ns[i] as GeometryInstance3D).cast_shadow = cs[i]
		get_tree().quit(); return
	for sp in spots:
		player.global_position = sp[1]; player.global_position.y = h(sp[1].x, sp[1].z) + 0.3; player.yaw = sp[2]; player.pitch = -0.15
		await get_tree().create_timer(1.0).timeout
		var pt := 0.0; var ph := 0.0; var n := 0
		for i in 20:
			await get_tree().process_frame
			pt += Performance.get_monitor(Performance.TIME_PROCESS); ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS); n += 1
		print("PERF %s: Bilder/s %d (Software-Grafik) · Knoten Pflanzen %d" % [sp[0], Engine.get_frames_per_second(), veg.size()])
		print("PERF %s: Zeichenaufrufe %d · Objekte %d · Dreiecke %.2f Mio · Skript %.2f ms · Physik %.2f ms · Knoten %d" % [sp[0],
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, pt / n * 1000.0, ph / n * 1000.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		_shot(path + "_" + sp[0] + ".png")
	if "--perfteile" in OS.get_cmdline_user_args():   # Dreiecke je Gruppe im Blickfeld (Dorf): wo geht die Leistung hin?
		player.global_position = spots[1][1]; player.global_position.y = h(spots[1][1].x, spots[1][1].z) + 0.3; player.yaw = spots[1][2]; player.pitch = -0.15
		await get_tree().create_timer(1.5).timeout
		var cm := get_viewport().get_camera_3d(); var fr := cm.get_frustum(); var grp := {}; var gs := {}
		var tris := func(m: Mesh) -> int:
			var t := 0
			if m == null: return 0
			for si in m.get_surface_count():
				var a: Array = m.surface_get_arrays(si) if m is ArrayMesh else []
				if a.is_empty(): continue
				t += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
			return t
		var seen := {}
		for gi in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
			var g := gi as GeometryInstance3D
			if not g.is_visible_in_tree(): continue
			var ab := g.global_transform * g.get_aabb(); var inside := true
			for pl in fr:   # ganz außerhalb einer Ebene → nicht sichtbar
				var far := true
				for ci in 8: if not pl.is_point_over(ab.get_endpoint(ci)): far = false; break
				if far: inside = false; break
			var dd := ab.get_center().distance_to(cm.global_position)
			if not inside or (g.visibility_range_end > 0.0 and dd > g.visibility_range_end + g.visibility_range_end_margin): continue
			var t := 0
			if g is MeshInstance3D:
				var m: Mesh = (g as MeshInstance3D).mesh
				if not seen.has(m): seen[m] = tris.call(m)
				t = seen[m]
			elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
				var mm := (g as MultiMeshInstance3D).multimesh
				if not seen.has(mm.mesh): seen[mm.mesh] = tris.call(mm.mesh)
				t = seen[mm.mesh] * (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count)
			var pth := String(g.get_path()).split("/"); var key := pth[3] if pth.size() > 3 else String(g.name)
			if key.begins_with("@MultiMeshInstance3D") and (g as MultiMeshInstance3D).multimesh: key = "MMI " + str((g as MultiMeshInstance3D).multimesh.mesh.resource_name if (g as MultiMeshInstance3D).multimesh.mesh else "?")
			if pth.size() > 4 and key in ["Realm", "realm"]: key += "/" + String(g.name).rstrip("0123456789")
			key += " (S)" if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else ""
			grp[key] = grp.get(key, 0) + t; gs[key] = gs.get(key, 0) + 1
			if OS.has_environment("KD_TEILE_LISTE") and String(g.name).begins_with("@") and key.begins_with("Realm"):   # wer sind die namenlosen Einzelteile?
				var wer := "%s/%s · %s · nomerge %s" % [g.get_parent().get_parent().name if g.get_parent().get_parent() else "", g.get_parent().name, (g as MeshInstance3D).mesh.resource_name if g is MeshInstance3D and (g as MeshInstance3D).mesh else g.get_class(), g.has_meta("nomerge") or g.get_parent().has_meta("nomerge")]
				gs["  " + wer] = gs.get("  " + wer, 0) + 1; grp["  " + wer] = grp.get("  " + wer, 0) + 1
			if key.begins_with("Story") and t > 15000: print("TEILE   Story-Objekt %s · %d Tsd · %.0f m · Ende %.0f" % [String(g.get_path()).substr(String(g.get_path()).find("Story")), t / 1000, dd, g.visibility_range_end])
		var ks := grp.keys(); ks.sort_custom(func(x, y): return grp[x] > grp[y])
		if OS.has_environment("KD_TEILE_LISTE"):
			var kl := gs.keys().filter(func(x): return String(x).begins_with("  ")); kl.sort_custom(func(x, y): return gs[x] > gs[y])
			for k in kl.slice(0, 30): print("TEILE LISTE %4d %s" % [gs[k], k])
		for k in ks.slice(0, 40 if OS.has_environment("KD_TEILE_LISTE") else 25): print("TEILE %-44s %7.0f Tsd Dreiecke  %4d Objekte" % [k, grp[k] / 1000.0, gs[k]])
		get_tree().quit(); return
	if "--perfhaus" in OS.get_cmdline_user_args():   # Was zeichnet ein Dorfhaus? (sichtbare Meshes nach Name/Material)
		var vn: Node3D = v["node"]
		var best: Node3D = null; var bn := 0; var tot := []
		for hn in vn.get_children():
			if not (hn is Node3D): continue
			var n0 := 0
			for m in hn.find_children("*", "MeshInstance3D", true, false):
				if (m as MeshInstance3D).mesh and m.visible: n0 += (m as MeshInstance3D).mesh.get_surface_count()
			tot.append(n0)
			if n0 > bn: bn = n0; best = hn
		print("PERF HAUS Flächen je Kind: ", tot)
		var cnt := {}
		for m in best.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null or not mi.visible: continue
			for si in mi.mesh.get_surface_count():
				var mat: Material = mi.get_surface_override_material(si) if mi.get_surface_override_material(si) else (mi.material_override if mi.material_override else mi.mesh.surface_get_material(si))
				var k := "%s (%s) | %s" % [mi.name, mi.get_parent().name, (mat.resource_name if mat and mat.resource_name != "" else (mat.get_class() if mat else "-"))]
				cnt[k] = cnt.get(k, 0) + 1
		var ks := cnt.keys(); ks.sort_custom(func(x, y): return cnt[x] > cnt[y])
		print("PERF HAUS größtes Kind %s: %d Flächen" % [best.name, bn])
		for mm in best.find_children("*", "GeometryInstance3D", true, false):
			if mm is MeshInstance3D and (mm as MeshInstance3D).mesh and mm.visible:
				print("PERF HAUS  rng %s/%s: %.0f–%.0f" % [mm.get_parent().name, mm.name, mm.visibility_range_begin, mm.visibility_range_end])
		for k in ks.slice(0, 30): print("PERF HAUS    %d× %s" % [cnt[k], k])
	# Grafik-Kosten je Gruppe (Start-Ansicht): ausblenden und Unterschied messen
	var spi := 1 if "--perfdorf" in OS.get_cmdline_user_args() else 0
	if DisplayServer.get_name() != "headless":
		player.global_position = spots[spi][1]; player.global_position.y = h(spots[spi][1].x, spots[spi][1].z) + 0.3; player.yaw = spots[spi][2]
		await get_tree().create_timer(0.5).timeout
		var b := await _rstat()
		print("PERF Basis: %d Aufrufe, %.2f Mio Dreiecke" % [b[0], b[1]])
		var pm: Array = player.find_children("*", "MeshInstance3D", true, false); var ps := 0
		for m in pm: ps += (m as MeshInstance3D).mesh.get_surface_count() if (m as MeshInstance3D).mesh else 0
		var rm: Array = realm.find_children("*", "MeshInstance3D", true, false); var rs := 0; var rsm := 0
		for m in rm:
			var sc: int = (m as MeshInstance3D).mesh.get_surface_count() if (m as MeshInstance3D).mesh else 0
			rs += sc
			if (m as MeshInstance3D).get_aabb().size.length() < 1.5: rsm += sc
		print("PERF Reich-Teile: %d Meshes, %d Flächen, davon %d Flächen an Kleinteilen (<1,5 m)" % [rm.size(), rs, rsm])
		print("PERF Spielerfigur: %d Meshes, %d Flächen (Materialien), Schatten-Modus %d, Qualität %d" % [pm.size(), ps, sun.directional_shadow_mode, quality])
		var groups := {"Vegetation": veg.map(func(v): return v[0]), "Rasen": lawns.map(func(l): return l[0]), "Tiere/Gegner": [creatures], "Menschen": [settlers],
			"Reich": [realm], "Bauteile": [build], "Starthütte": [hut], "Spieler": [player]}
		for c in realm.get_children():   # Reich weiter aufschlüsseln (größte Brocken)
			if c is Node3D: groups["Reich/" + str(c.name)] = [c]
		var res := []
		for g in groups:
			var b0 := await _rstat()                       # frische Basis je Gruppe (Werte schwanken sonst)
			for n in groups[g]: n.visible = false
			var r := await _rstat()
			for n in groups[g]: n.visible = true
			res.append([b0[0] - r[0], g, b0[1] - r[1]])
		res.sort_custom(func(x, y): return x[0] > y[0])
		for e in res.slice(0, 18): print("PERF  %s: %d Aufrufe, %.2f Mio Dreiecke" % [e[1], e[0], e[2]])
		# größten Reich-Brocken eine Ebene tiefer (nach Name gruppiert)
		var top: Array = res.filter(func(e): return str(e[1]).begins_with("Reich/"))
		if not top.is_empty():
			var nd: Node3D = groups[top[0][1]][0]
			var byname := {}
			for c in nd.get_children():
				if c is Node3D: byname.get_or_add(str(c.name).rstrip("0123456789").trim_suffix("@").get_slice("@", 0) + (c.get_class() if str(c.name).begins_with("@") else ""), []).append(c)
			var r2 := []
			for k in byname:
				var b1 := await _rstat()
				for n in byname[k]: n.visible = false
				var r := await _rstat()
				for n in byname[k]: n.visible = true
				var mi := 0
				for n in byname[k]: mi += n.find_children("*", "MeshInstance3D", true, false).size() + (1 if n is MeshInstance3D else 0)
				r2.append([b1[0] - r[0], k, byname[k].size(), mi])
			r2.sort_custom(func(x, y): return x[0] > y[0])
			for e in r2.slice(0, 14): print("PERF    %s ×%d: %d Aufrufe (%d MeshInstances)" % [e[1], e[2], e[0], e[3]])
	# Kosten je System direkt messen (100 Aufrufe, Mittelwert in ms)
	var dt := 1.0 / 30.0
	for nd in [self, creatures, settlers, realm, build, sound, goals, surv, touch, ui]:
		if not nd.has_method("_process"): continue
		var t0 := Time.get_ticks_usec()
		for i in 100: nd._process(dt)
		print("PERF  %s._process: %.3f ms" % [nd.name, (Time.get_ticks_usec() - t0) / 100000.0])
	var t1 := Time.get_ticks_usec()
	for i in 100: player._physics_process(dt)
	print("PERF  player._physics_process: %.3f ms" % ((Time.get_ticks_usec() - t1) / 100000.0))
	var aps := find_children("*", "AnimationPlayer", true, false)
	var idle := aps.filter(func(a): return a.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE and a.active).size()
	print("PERF  Animations-LOD: %d von %d Animationen laufen jedes Bild (Rest seltener oder pausiert)" % [idle, aps.size()])
	for ap in aps: ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var t2 := Time.get_ticks_usec()
	for i in 20:
		for ap in aps: ap.advance(dt)
	print("PERF  %d Animationen: %.3f ms" % [aps.size(), (Time.get_ticks_usec() - t2) / 20000.0])
	var sks := find_children("*", "Skeleton3D", true, false)
	print("PERF  Skelette %d, MeshInstances %d" % [sks.size(), find_children("*", "MeshInstance3D", true, false).size()])
	get_tree().quit()

func _rstat() -> Array:
	for i in 3: await get_tree().process_frame
	return [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6]

func _ptime() -> float:
	var pt := 0.0
	for i in 30:
		await get_tree().process_frame
		pt += Performance.get_monitor(Performance.TIME_PROCESS)
	return pt / 30.0 * 1000.0

## Test Spaten: Hang ebnen, Höhe/Kollision/Pflanzen prüfen, Bild vorher/nachher
func _padtest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	surv.give_tool("spade")
	# steile Stelle suchen
	var best := Vector3.ZERO; var bd := 0.0
	for i in 400:
		var q := Vector3(randf_range(-60, 60), 0, randf_range(-60, 60))
		if h(q.x, q.z) < WATER_H + 1.0: continue
		var d := absf(h(q.x, q.z - 2.6) - h(q.x, q.z))
		if d > bd and d < 2.4: bd = d; best = q
	player.global_position = Vector3(best.x, h(best.x, best.z) + 0.3, best.z); player.yaw = 0.0; player.pitch = -0.35
	await get_tree().create_timer(0.8).timeout
	get_viewport().get_texture().get_image().save_png(path + "_vor.png")
	var c := best + Vector3(0, 0, -2.6)
	var cnt_before := 0
	for v in veg:
		for i in (v[0] as MultiMeshInstance3D).multimesh.instance_count:
			var t: Transform3D = (v[0] as MultiMeshInstance3D).multimesh.get_instance_transform(i)
			if Vector2(t.origin.x - c.x, t.origin.z - c.z).length() < 5.0 and t.basis.get_scale().x > 0.001: cnt_before += 1
	var h0 := h(c.x, c.z); var hp := snappedf(h(best.x, best.z), 0.05)
	target = {}
	var si: int = surv.hotbar.find("spade")
	if si < 0: surv.hotbar[1] = "spade"; si = 1
	surv.select(si)
	print("PAD Text: ", target_text({}))
	level_ground()
	await get_tree().create_timer(0.8).timeout
	var float_max := 0.0
	for v in veg:
		for i in (v[0] as MultiMeshInstance3D).multimesh.instance_count:
			var t: Transform3D = (v[0] as MultiMeshInstance3D).multimesh.get_instance_transform(i)
			if Vector2(t.origin.x - c.x, t.origin.z - c.z).length() < 5.0 and t.basis.get_scale().x > 0.001 and bool(v[2]):
				float_max = maxf(float_max, t.origin.y - h(t.origin.x, t.origin.z))
	var ray := PhysicsRayQueryParameters3D.create(Vector3(c.x, 60, c.z), Vector3(c.x, -60, c.z))
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	print("PAD Hang %.2f m · vorher %.2f → nachher %.2f (Ziel %.2f) · Kollision %.2f · Pflanzen im Umkreis %d · max. Abstand Pflanze-Boden %.2f m · Pads %d" % [bd, h0, h(c.x, c.z), hp, hit.get("position", Vector3.ZERO).y, cnt_before, float_max, pads.size()])
	get_viewport().get_texture().get_image().save_png(path + "_nach.png")
	print("PAD gespeichert: ", save_state().get("tp", []).size())
	get_tree().quit()

## Test Burg: Treppe hoch auf den Wehrgang laufen, Mauerschützen, Bilder
func _walltest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	var pl: Dictionary = realm.places.filter(func(q): return q["t"] == "f")[0]
	var c: Vector3 = pl["pos"]
	print("WALL Schützen: ", pl.get("archers", []).size(), " Höhen: ", pl.get("archers", []).map(func(a): return snappedf(a.position.y - h(a.position.x, a.position.z), 0.1)))
	# Treppe finden: Treppen-Körper sind StaticBody mit schrägem Basis-Y
	var ramp: StaticBody3D = null
	for sb in (pl["node"] as Node3D).find_children("*", "StaticBody3D", true, false):
		if absf((sb as StaticBody3D).global_transform.basis.z.normalized().y) > 0.2: ramp = sb; break
	if ramp == null: print("WALL keine Treppe"); get_tree().quit(); return
	var dz: Vector3 = -ramp.global_transform.basis.z.normalized()   # Richtung nach oben
	var start: Vector3 = ramp.global_position - dz * 6.0
	player.global_position = Vector3(start.x, h(start.x, start.z) + 0.5, start.z)
	player.yaw = atan2(-dz.x, -dz.z); player.pitch = 0.05
	await get_tree().create_timer(0.5).timeout
	_shot(path + "_treppe.png")
	Input.action_press("move_f")
	var y0: float = player.global_position.y
	await get_tree().create_timer(5.0).timeout
	Input.action_release("move_f")
	await get_tree().create_timer(0.5).timeout
	var gp: Vector3 = player.global_position
	print("WALL Spieler: Boden %.2f → jetzt %.2f m über Gelände %.2f (Start %.2f)" % [h(start.x, start.z), gp.y, h(gp.x, gp.z), y0])
	player.pitch = -0.25; player.yaw += PI * 0.5
	await get_tree().create_timer(0.4).timeout
	_shot(path + "_oben.png")
	get_tree().quit()

## Test eigene Ringmauer: Palisade, Ausbau zu Stein, Speichern/Laden, Bild von oben
func _ringtest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	var b: Vector3 = HUT_POS + Vector3(14, 0, 10); b.y = h(b.x, b.z)
	build.add(2, b, 0.0)
	surv.add("wood", 2000, false); surv.add("stone", 2000, false)
	var box := VBoxContainer.new(); add_child(box)
	realm.ring_ui(box, func(): pass)
	print("RING Karten: ", box.get_child_count())
	(box.get_child(1).find_children("*", "Button", true, false)[0] as Button).pressed.emit()
	print("RING nach Palisade: ", realm.ring, " Holz ", surv.count("wood"), " Hindernisse ", realm._ring_obs.size())
	for c in box.get_children(): c.queue_free()
	await get_tree().process_frame
	realm.ring_ui(box, func(): pass)
	(box.get_child(1).find_children("*", "Button", true, false)[0] as Button).pressed.emit()
	print("RING nach Stein: ", realm.ring, " Stein ", surv.count("stone"))
	var st: Dictionary = realm.save_state(); realm.ring = {}; realm._ring_build(); realm.load_state(st)
	print("RING nach Laden: ", realm.ring, " Knoten ", realm._ring_node != null)
	box.queue_free()
	var pp: Vector3 = b + Vector3(0, 0, 34); pp.y = h(pp.x, pp.z) + 6.0
	player.global_position = pp; player.yaw = 0.0; player.pitch = -0.32
	await get_tree().create_timer(1.5).timeout
	_shot(path + "_oben.png")
	get_tree().quit()

## Test Häuser: Hütte → Steinhaus → 3 Geschosse, Treppe hochlaufen, Bilder außen/innen
func _housetest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	surv.add("wood", 500, false); surv.add("stone", 500, false); surv.add("coin", 500, false)
	for t in research.TECH: research.done.append(String(t[3]))
	var shots := []
	var x := 0.0
	for id in [54, 55, 56]:
		var q: Vector3 = HUT_POS + Vector3(16 + x, 0, 14); q.y = h(q.x, q.z); x += 9.0
		clear_area(q, 5.0)
		var p: Dictionary = build.add(id, q, 0.0)
		build.house_menu(p)
		for b in ui.modal.find_children("*", "Button", true, false):
			if (b as Button).text.begins_with("Umbauen") or (b as Button).text == tr("Umbauen"): (b as Button).pressed.emit(); break
		for k in 2:
			build.house_menu(p)
			for b in ui.modal.find_children("*", "Button", true, false):
				if (b as Button).text == tr("Aufsetzen") and not (b as Button).disabled: (b as Button).pressed.emit(); break
		ui.close_window()
		shots.append(p)
	for p in shots: print("HAUS ", build.house_name(p), " Betten ", build.beds_of(p), " fl ", p["store"].get("fl", 0))
	print("HAUS Platz gesamt ", settlers.capacity())
	var p0: Dictionary = shots[1]
	var c: Vector3 = p0["node"].global_position
	player.global_position = c + Vector3(-1, 0.3, 9); player.yaw = 0.0; player.pitch = 0.15
	await get_tree().create_timer(1.0).timeout
	_shot(path + "_aussen.png")
	# in die Tür, dann zur Treppe und hoch
	player.global_position = c + Vector3(1.0 - 0.0, 0.3, 2.3)   # unten an der Treppe (rechts vorne innen)
	player.yaw = 0.0; player.pitch = 0.2
	await get_tree().create_timer(0.6).timeout
	_shot(path + "_treppe.png")
	Input.action_press("move_f")
	await get_tree().create_timer(3.0).timeout
	Input.action_release("move_f")
	await get_tree().create_timer(0.5).timeout
	print("HAUS Spieler-Höhe über Hausboden: %.2f (Obergeschoss = 3.12)" % (player.global_position.y - c.y))
	player.yaw = PI * 0.75
	await get_tree().create_timer(0.4).timeout
	_shot(path + "_oben.png")
	get_tree().quit()

## Test Schlacht: Reich greift ein Dorf an, Spieler schaut zu
func _battletest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	var vs: Array = realm.places.filter(func(q): return q["t"] == "v")
	var pl: Dictionary = vs[0]
	for q in vs:
		if int(q.get("stage", 0)) > int(pl.get("stage", 0)): pl = q
	var k: int = (int(pl.get("realm", 0)) + 1) % realm.realms.size()
	var c: Vector3 = pl["pos"]
	var g0: int = settlers.list.filter(func(q): return q.has_meta("vguard") and q.villager == pl["nm"]).size()
	realm._battle_start(pl, k)
	print("BATTLE Dorf %s Stufe %d Wachen %d Angreifer %d" % [pl["nm"], int(pl["stage"]), g0, (realm.battle["units"] as Array).size()])
	var src: Vector3 = realm.realms_cap_pos(k)
	var dir: Vector3 = (c - src); dir.y = 0; dir = dir.normalized()
	var pp: Vector3 = c - dir * 22.0 + Vector3(-dir.z, 0, dir.x) * 14.0; pp.y = h(pp.x, pp.z) + 1.0
	player.global_position = pp; player.yaw = atan2(-(c.x - pp.x), -(c.z - pp.z)) ; player.pitch = -0.1
	for i in 6:
		await get_tree().create_timer(5.0).timeout
		var au: int = (realm.battle.get("units", []) as Array).filter(func(u): return is_instance_valid(u) and u.alive()).size()
		var gd: int = settlers.list.filter(func(q): return is_instance_valid(q) and q.alive() and q.has_meta("vguard") and q.villager == pl["nm"]).size()
		print("BATTLE t=%d Angreifer %d Wachen %d läuft %s HP %d" % [(i + 1) * 5, au, gd, str(not realm.battle.is_empty()), int(surv.hp)])
		if i == 1 and OS.get_environment("NOON") != "": tod = 0.5
		if i == 2 and OS.get_environment("HIDEH") != "":
			(pl["node"] as Node3D).visible = false
		if i == 2: _shot(path + "_schlacht.png")
		if i == 2 and OS.get_environment("DIAG") != "":
			env.ssao_enabled = false; env.ssil_enabled = false
			await get_tree().create_timer(0.3).timeout; _shot(path + "_noao.png")
			sun.shadow_enabled = false
			await get_tree().create_timer(0.3).timeout; _shot(path + "_noshadow.png")
			print("BATTLE diag quality ", quality, " ssao war an")
	print("BATTLE Reich des Dorfs jetzt %d (Angreifer %d)" % [int(pl.get("realm", -1)), k])
	get_tree().quit()


## Test Siedler-Werkzeug: ohne Werkzeug halbes Tempo, Vorrat, Abnutzung, Schmied
## Waffen im Würfelstil prüfen: Ego-Sicht (Schwert, Axt, Bogen, Fackel) und Schwünge von außen (Anfang/Treffer/Ende)
func _waffenbild(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	surv.god = true; tod = 0.42; _apply_tod(); ui.visible = false
	for c in creatures.list.duplicate(): creatures.remove(c)
	for t in Array(OS.get_environment("KD_NUR").split(",")) if OS.get_environment("KD_NUR").length() > 1 else ["axe", "pick", "ham", "whammer", "spade"] if OS.has_environment("KD_NUR") else ["axe", "pick", "wsword", "sword", "sword2", "sword3", "gsword", "knife", "spear", "club", "ham", "whammer", "spade", "bow", "xbow", "musket", "torch", "rod"]:
		player.set_tool(t); player.set_first_person(true)
		await get_tree().create_timer(0.8).timeout
		await _shot("%s_ego_%s.png" % [path, t])
		if t in ["sword", "axe", "pick", "knife"]:   # Schlag in der Ego-Sicht: Treffer-Moment
			player.atk_w = player.WPN[t]; player.atk_t = float(player.WPN[t][3]) * 0.95
			player.set_physics_process(false); player._vm_tick(0.0, 0.0)
			await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw   # _shot nimmt das letzte fertige Bild
			await _shot("%s_ego_%s_hieb.png" % [path, t]); player.atk_t = -1.0; player.set_physics_process(true)
		if t == "bow":   # direkt nach dem Schuss: Rückstoß
			player.shot_age = 0.08; player.set_physics_process(false); player._vm_tick(0.0, 0.0)
			await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
			await _shot("%s_ego_bow_schuss.png" % path); player.set_physics_process(true)
	for t in (["sword", "axe"] if not OS.has_environment("KD_NUR") else ["pick"]):   # Ablauf eines Hiebs in 8 Bildern (flüssig? springt etwas?)
		player.set_tool(t); player.set_first_person(true); await get_tree().create_timer(0.5).timeout
		player.set_physics_process(false); player.atk_w = player.WPN[t]
		for k in 8:
			player.atk_t = float(player.WPN[t][4]) * k / 7.0; player._vm_tick(0.0, 0.0)
			await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
			await _shot("%s_ablauf_%s_%d.png" % [path, t, k])
		player.atk_t = -1.0; player.set_physics_process(true)
	player.set_first_person(false)
	var p: Vector3 = player.global_position; var f := Vector3(-sin(float(player.yaw)), 0, -cos(float(player.yaw))); var sd := f.cross(Vector3.UP)
	for t in (["sword", "axe", "spear", "gsword"] if not OS.has_environment("KD_NUR") else ["pick", "axe"]):
		player.set_tool(t); await get_tree().create_timer(0.4).timeout
		player.set_physics_process(false)
		var an: String = player.WPN[t][2]
		player.model.cur = ""; player.model.play(an, 0.0)
		var ap: AnimationPlayer = player.model.anim
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for k in 3:
			ap.seek(float(player.WPN[t][4]) * [0.15, 0.45, 0.8][k], true)
			await _look_shot("%s_hieb_%s_%d.png" % [path, t, k], p + f * 2.6 + sd * 1.6 + Vector3(0, 1.4, 0), p + Vector3(0, 1.0, 0))
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		player.set_physics_process(true)
	get_tree().quit()

func _tooltest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.42
	var a = settlers.spawn({"nm": "Holger", "male": true, "rec": true}, player.global_position + Vector3(2, 0, 3))
	a.recruited = true; a.set_job(1)
	print("TOOL ohne: hat=", a.has_tool(), " mul=%.2f" % settlers.work_mul(a))
	for k in {"wood": 20, "stone": 20}: surv.add(k, 20, false)
	settlers._tools_ui(VBoxContainer.new())
	surv.pay(settlers.TCOST["axe"]); settlers.give_tool("axe"); a.check_tool()
	print("TOOL mit: hat=", a.has_tool(), " mul=%.2f" % settlers.work_mul(a), " vorrat=", settlers.tstock)
	a._wear(settlers.TOOL_LIFE * 1.01)
	print("TOOL nach Verschleiß: hat=", a.has_tool(), " tl=", a.tl)
	var b = settlers.spawn({"nm": "Wieland", "male": true, "rec": true}, player.global_position + Vector3(-2, 0, 3))
	b.recruited = true; b.set_job(9)
	print("TOOL gebraucht: ", settlers.most_needed())
	build.add(30, player.global_position + Vector3(-6, 0, 6), 0.0)
	b._smith_acc = 39.5
	for i in 400:
		b.tick(0.05)
		if a.has_tool(): break
		await get_tree().process_frame
	print("TOOL Schmied fertig: holger hat=", a.has_tool(), " vorrat=", settlers.tstock, " holz=", settlers.stock().get("wood", 0))
	var sv: Dictionary = settlers.save_state()
	print("TOOL save ts=", sv["ts"], " a=", sv["s"][0].get("tk"), "/", sv["s"][0].get("tl"))
	ui.tab = 3
	if not ui.open: ui.toggle()
	else: ui._fill_panel()
	await get_tree().create_timer(0.5).timeout
	_shot(path + "_siedlung.png")
	get_tree().quit()


## Test Feldzug gegen eine Burg: Heer marschiert (Karte), wird nahe beim Spieler sichtbar, stürmt die Burg
func _camptest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45
	var fs: Array = realm.places.filter(func(q): return q["t"] == "f" and not q.get("cap", false))
	if fs.is_empty(): print("CAMP keine Burg"); get_tree().quit(); return
	var pl: Dictionary = fs[0]
	var k: int = (int(pl.get("realm", 0)) + 1) % realm.realms.size()
	var c: Vector3 = pl["pos"]
	var src: Vector3 = realm.realms_cap_pos(k); var dir: Vector3 = (c - src); dir.y = 0; dir = dir.normalized()
	realm._war_t = 1e9
	var pp: Vector3 = c - dir * 45.0 + Vector3(-dir.z, 0, dir.x) * 22.0; pp.y = h(pp.x, pp.z) + 1.0
	player.global_position = pp; player.yaw = atan2(-(c.x - pp.x), -(c.z - pp.z)); player.pitch = -0.05
	realm.camps.append({"k": k, "ti": realm.places.find(pl), "p": c - dir * 200.0, "units": [], "n": 7})
	map.toggle(); await get_tree().create_timer(0.5).timeout; _shot(path + "_karte.png"); map.toggle()
	var sv: Dictionary = realm.save_state()
	print("CAMP save cp=", sv["cp"])
	realm.camps[0]["p"] = c - dir * 75.0
	surv.hp = 9999.0
	for i in 40:
		await get_tree().create_timer(3.0).timeout
		surv.hp = 100.0
		var cp = realm.camps[0] if not realm.camps.is_empty() else null
		var g: int = pl["guards"].filter(func(q): return is_instance_valid(q) and q.alive()).size()
		var au: int = (realm.battle.get("units", []) as Array).filter(func(u): return is_instance_valid(u) and u.alive()).size()
		print("CAMP t=%d heer=%s einheiten=%d schlacht=%s angreifer=%d besatzung=%d" % [(i + 1) * 3, str(cp != null), (cp["units"] as Array).size() if cp else 0, str(not realm.battle.is_empty()), au, g])
		if i == 2: _shot(path + "_marsch.png")
		if not realm.battle.is_empty() and not has_meta("bshot"):
			set_meta("bshot", 1); await get_tree().create_timer(4.0).timeout; _shot(path + "_sturm.png"); Engine.time_scale = 3.0
		if cp == null and realm.battle.is_empty(): break
	print("CAMP Burg %s gehört jetzt Reich %d (Angreifer %d), Besatzung %d" % [pl["nm"], int(pl.get("realm", -1)), k, pl["guards"].size()])
	realm._set_realm(pl, k, false)
	await get_tree().create_timer(1.0).timeout
	print("CAMP nach Eroberung: Reich %d Besatzung %d Schützen %d" % [int(pl["realm"]), pl["guards"].filter(func(q): return is_instance_valid(q)).size(), pl["archers"].size()])
	var st: Dictionary = realm.save_state(); realm.load_state(st)
	print("CAMP nach Laden: Reich %d Feldzüge %d" % [int(pl["realm"]), realm.camps.size()])
	get_tree().quit()


## Test Thronsaal: bauen, hineingehen, Podest betreten, am Thron Hof halten
func _thronetest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.75
	realm.arms = {"s": 3, "c": 1}
	var q: Vector3 = HUT_POS + Vector3(20, 0, 16); q.y = h(q.x, q.z)
	clear_area(q, 9.0)
	var p: Dictionary = build.add(57, q, 0.0)
	await get_tree().process_frame
	var n: Node3D = p["node"]
	var door: Vector3 = n.global_position + Vector3(-3.0 + 1.0, 0.3, 6.0 + 3.0)
	player.global_position = door; player.yaw = 0.0; player.pitch = 0.0
	Input.action_press("move_f")
	await get_tree().create_timer(2.6).timeout
	Input.action_release("move_f")
	print("THRON in der Tür? z=%.1f (Saal-Front %.1f)" % [player.global_position.z, n.global_position.z + 6.0])
	player.global_position = n.global_position + Vector3(0, 0.4, 4.5); player.yaw = 0.0; player.pitch = -0.05
	await get_tree().create_timer(1.0).timeout
	_shot(path + "_saal.png")
	Input.action_press("move_f")
	await get_tree().create_timer(2.8).timeout
	Input.action_release("move_f")
	await get_tree().create_timer(0.4).timeout
	print("THRON vor dem Thron: y=%.2f (Boden %.2f) Hinweis: %s" % [player.global_position.y, n.global_position.y, target_text(target)])
	_shot(path + "_thron.png")
	get_tree().quit()


## Test Werkstätten: Schmelzer, Weber, Gerber, Schneider; Kleidung, Ketten-Hinweise
func _shoptest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.4
	for k in {"wool": 8, "hide": 6, "ore": 6, "coal": 4, "cloth": 2, "leather": 1, "wheat": 9}: surv.add(k, {"wool": 8, "hide": 6, "ore": 6, "coal": 4, "cloth": 2, "leather": 1, "wheat": 9}[k], false)
	var b: Vector3 = settlers.base()
	var x := 0.0
	for id in [16, 31, 32, 33]:
		var q: Vector3 = b + Vector3(-14 + x, 0, 12); q.y = h(q.x, q.z); x += 7.0
		clear_area(q, 4.0); build.add(id, q, 0.0)
	print("SHOP Hinweise vorher: ", settlers.chain_hints())
	var ss := []
	for j in [10, 11, 12, 13]:
		var sp = settlers.spawn({"nm": "W%d" % j, "male": true, "rec": true}, b + Vector3(j - 11, 0, 4))
		sp.recruited = true; sp.set_job(j); ss.append(sp)
	Engine.time_scale = 4.0
	await get_tree().create_timer(40.0).timeout
	Engine.time_scale = 1.0
	var st: Dictionary = settlers.stock()
	print("SHOP nach 80 s×4: ibar=%d cloth=%d leather=%d garb=%d wool=%d hide=%d ore=%d" % [int(st.get("ibar", 0)), int(st.get("cloth", 0)), int(st.get("leather", 0)), int(st.get("garb", 0)), int(st.get("wool", 0)), int(st.get("hide", 0)), int(st.get("ore", 0))])
	settlers._eat_tick()
	for q in ss: print("SHOP   %s job %d state %s pos %s ziel %s acc %.1f" % [q.nm, q.job, q.state, q.position, settlers.find_piece(int(settlers.SHOP[q.job][0]))["pos"], q._shop_acc])
	var c0: int = int(settlers.stock().get("cloth", 0))
	for i in 40: ss[1]._job_shop(1.0)
	print("SHOP Weber 40 s direkt: Tuch %d → %d" % [c0, int(settlers.stock().get("cloth", 0))])
	print("SHOP angezogen: ", ss.map(func(q): return q.dr), " Stimmung-Ziel %.0f" % settlers.mood_target())
	print("SHOP Hinweise nachher: ", settlers.chain_hints())
	player.global_position = b + Vector3(-4, 2.0, 6); player.yaw = PI * 0.85; player.pitch = -0.2
	await get_tree().create_timer(0.6).timeout
	_shot(path + "_werkstatt.png")
	get_tree().quit()


## Test Belagerung: Burgtor zu bei Krieg, Rammbock bricht es, Katapult trifft, Sturmleiter auf den Wehrgang
func _siegetest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45
	surv.hp = 9999.0
	var fs: Array = realm.places.filter(func(q): return q["t"] == "f" and not q.get("cap", false))
	var f: Dictionary = fs[0]
	var fi: int = realm.places.find(f)
	realm._war_t = 1e9
	var out: Vector3 = (f["gate"] - f["pos"]); out.y = 0; out = out.normalized()
	var side := Vector3(-out.z, 0, out.x)
	var g: Vector3 = f["gate"]
	player.global_position = g + out * 18.0 + Vector3(0, 2, 0)
	diplomacy.declare_war(fi)
	await get_tree().create_timer(1.2).timeout
	print("SIEGE Tor zu=%s Kollision aktiv=%s HP %.0f" % [str(realm.gate_closed(f)), str(not (f["gbody"] as CollisionShape3D).disabled), float(f["ghp"])])
	# Rammbock 14 m vor dem Tor, du schiebst
	var rp: Vector3 = g + out * 14.0; rp.y = h(rp.x, rp.z)
	print("SIEGE Rammbock erlaubt: '%s'" % build._check(58, rp))
	var ram: Dictionary = build.add(58, rp, 0.0)
	Engine.time_scale = 3.0
	for i in 20:
		player.global_position = (ram["pos"] as Vector3) + out * 3.0 + Vector3(0, 1.0, 0); surv.hp = 9999.0
		await get_tree().create_timer(2.0).timeout
		if i == 5:
			player.yaw = atan2(out.x, out.z); player.pitch = -0.15
			player.global_position = (ram["pos"] as Vector3) + out * 7.0 + side * 3.0 + Vector3(0, 1.5, 0)
			Engine.time_scale = 1.0; await get_tree().create_timer(0.4).timeout; _shot(path + "_rammbock.png"); Engine.time_scale = 3.0
		if i % 4 == 0: print("SIEGE   ram %s Abstand %.1f Spieler %.1f" % [ram["pos"], (ram["pos"] as Vector3).distance_to(g), player.global_position.distance_to(ram["pos"])])
		if bool(f.get("gbroken", false)): break
	Engine.time_scale = 1.0
	print("SIEGE Rammbock: Abstand zum Tor %.1f m, Tor-HP %.0f, gebrochen=%s, Tor zu=%s" % [(ram["pos"] as Vector3).distance_to(g), float(f["ghp"]), str(f.get("gbroken")), str(realm.gate_closed(f))])
	# Katapult: Tor wieder heil
	f["gbroken"] = false; f["ghp"] = 100.0; realm._gate_apply(f, true)
	var cp: Vector3 = g + out * 45.0 + side * 8.0; cp.y = h(cp.x, cp.z)
	print("SIEGE Katapult erlaubt: '%s'" % build._check(60, cp))
	clear_area(cp, 12.0); player.set_first_person(false)
	var cat: Dictionary = build.add(60, cp, 0.0)
	player.global_position = cp + side * 7.0 + out * 2.0 + Vector3(0, 1.5, 0)
	player.yaw = atan2(-(cp.x - player.global_position.x), -(cp.z - player.global_position.z)); player.pitch = -0.05
	cat["ct"] = 3.3
	await get_tree().create_timer(2.6).timeout
	_shot(path + "_katapult_spannen.png")
	await get_tree().create_timer(0.75).timeout
	_shot(path + "_katapult_wurf.png")
	await get_tree().create_timer(11.0).timeout
	print("SIEGE Katapult nach 14 s: Tor-HP %.0f" % float(f["ghp"]))
	# Sturmleiter an der Mauer (nicht am Tor)
	var w: Array = []
	for ww in f["walk"]:
		if ((ww[0] as Vector3) - g).length() > 12.0: w = ww; break
	var top: Vector3 = w[0]; var ow := Vector3(w[1].z, 0, -w[1].x)
	if (top + ow - f["pos"]).length() < (top - f["pos"]).length(): ow = -ow
	var lp: Vector3 = top + ow * 6.0; lp.y = h(lp.x, lp.z)
	print("SIEGE Leiter erlaubt: '%s'" % build._check(59, lp))
	clear_area(lp, 12.0)
	var lad: Dictionary = build.add(59, lp, 0.0)
	await get_tree().process_frame
	var lb0: Vector3 = lad["pos"]
	player.global_position = lb0 + ow * 7.0 + side * 6.0 + Vector3(0, 2.0, 0); player.pitch = 0.15
	player.yaw = atan2(-(lb0.x - player.global_position.x), -(lb0.z - player.global_position.z))
	await get_tree().create_timer(0.6).timeout
	_shot(path + "_leiter_auf.png")
	await get_tree().create_timer(1.4).timeout
	var b0: Vector3 = lad["pos"]
	player.global_position = b0 + ow * 1.2 + Vector3(0, 0.6, 0); player.yaw = atan2(ow.x, ow.z)
	await get_tree().create_timer(0.3).timeout
	print("SIEGE Leiter Fuß %s (Mauer %s), Start %s, lt %s" % [b0, top, player.global_position, lad["store"].get("lt")])
	Input.action_press("move_f")
	for k in 6:
		await get_tree().create_timer(0.5).timeout
		print("SIEGE   t=%.1f pos %s floor=%s" % [k * 0.5, player.global_position, str(player.is_on_floor())])
	Input.action_release("move_f")
	print("SIEGE Leiter: Spieler y=%.2f, Wehrgang y=%.2f, Abstand Mauer %.1f m" % [player.global_position.y, top.y, Vector2(player.global_position.x - top.x, player.global_position.z - top.z).length()])
	player.global_position = b0 + ow * 6.0 + side * 5.0 + Vector3(0, 2.0, 0); player.yaw = atan2((b0 - player.global_position).x * -1.0, (b0 - player.global_position).z * -1.0) ; player.pitch = 0.1
	await get_tree().create_timer(0.5).timeout
	_shot(path + "_leiter.png")
	get_tree().quit()


## Test Heer + Zeitalter-Optik + Meldungsverlauf
## Trupps + Befehlsrad: Anwerben je Art, Folgen/Formation, Angreifen mit Blickziel, Schützen schießen, Sturm, Rückzug, Speer gegen Reiter, Speichern
func _trupptest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45; surv.hp = 9999.0; realm._war_t = 1e9
	var ok := func(c: bool, t: String): print(("TRUPP OK   " if c else "TRUPP FEHL ") + t)
	var fs: Array = realm.places.filter(func(q): return q["t"] == "f" and not q.get("cap", false))
	for g in fs[0]["guards"]:
		if is_instance_valid(g): creatures.remove(g)
	fs[0]["guards"] = []
	realm._conquer(fs[0])
	if fs.size() > 1: realm._conquer(fs[1])   # zwei Burgen: Platz für 10 Soldaten
	surv.add("coin", 900, false); surv.add("ibar", 20, false); surv.add("wood", 60, false); surv.add("fiber", 30, false)
	for si in 3:
		for k in 3: realm.recruit_soldier(si)
	ok.call(realm.squads_alive() == [0, 1, 2] and realm.army_alive().size() == 9, "3 Trupps je 3 Mann angeworben (%s)" % str(realm.army_alive().map(func(u): return u.kind)))
	var p0: Vector3 = (fs[0]["pos"] as Vector3) + Vector3(0, 0, 45); p0.y = h(p0.x, p0.z) + 1.0
	player.global_position = p0; player.yaw = 0.0; player.model_yaw = 0.0
	for u in realm.army: u.position = p0 + Vector3(randf_range(-3, 3), 0, 4)
	await get_tree().create_timer(10.0).timeout
	var dmax := 0.0
	for u in realm.army: dmax = maxf(dmax, u.position.distance_to(realm.army_slot(u)))
	ok.call(dmax < 3.0, "Folgen: alle auf ihrem Platz (max. %.1f m)" % dmax)
	var bs: float = realm.squad_members(2)[0].position.distance_to(player.global_position); var ss: float = realm.squad_members(0)[0].position.distance_to(player.global_position)
	ok.call(bs > ss, "Schützen stehen hinter dem Fußvolk (%.1f > %.1f m)" % [bs, ss])
	realm.order(1, 5); realm.order(1, 5)
	ok.call(int(realm.squads[1]["form"]) == 2, "Formation wechselt Linie→Keil→Kreis")
	await get_tree().create_timer(4.0).timeout
	befehle.open_wheel("key"); befehle.vec = Vector2(0, -100)
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path + "_rad.png")
	ok.call(befehle.open and is_equal_approx(Engine.time_scale, 0.35), "Rad offen, Zeit verlangsamt")
	befehle.vec = Vector2.ZERO; befehle.release()
	ok.call(not befehle.open and Engine.time_scale == 1.0, "Rad zu ohne Befehl (Zeiger in der Mitte)")
	# Angreifen: Feind vor der Kamera
	var fwd: Vector3 = -cam.global_transform.basis.z; fwd.y = 0; fwd = fwd.normalized()
	var en: Array = []
	for k in 3: en.append(creatures.spawn("bandit", player.global_position + fwd * (16.0 + k) + Vector3(k - 1, 0, 0), {"aggro_r": 0.0}))
	await get_tree().create_timer(0.3).timeout
	ok.call(realm.aim_target() != null, "Feind im Blick gefunden")
	befehle.sel = 0; befehle.open_wheel("key"); befehle.vec = Vector2(0, -100); befehle.release()
	ok.call(int(realm.squads[0]["o"]) == realm.O_ATK, "Rad: Angreifen an Fußvolk")
	befehle.sel = 2; befehle.open_wheel("key"); befehle.vec = Vector2(100, -50); befehle.release()
	ok.call(int(realm.squads[2]["o"]) == realm.O_STURM, "Rad: Sturm! an Schützen")
	var arrows := [0]
	var hp0: float = 0.0
	for e in en: hp0 += e.hp
	await get_tree().create_timer(2.0).timeout
	var shooting: bool = realm.squad_members(2).any(func(u): return u.state == "attack" and u.foe != null and u.position.distance_to(u.foe.position) > 4.0)
	ok.call(shooting, "Schützen schießen aus Abstand")
	await get_tree().create_timer(16.0).timeout
	var alive: int = en.filter(func(e): return is_instance_valid(e) and e.alive()).size()
	ok.call(alive == 0, "Feinde besiegt (noch %d)" % alive)
	ok.call(int(realm.squads[0]["o"]) == realm.O_HOLD, "nach dem Sieg hält der Trupp (Befehl %d)" % int(realm.squads[0]["o"]))
	realm.order(0, realm.O_BACK)
	await get_tree().create_timer(9.0).timeout
	ok.call(int(realm.squads[0]["o"]) == realm.O_FOLLOW, "Rückzug endet mit Folgen")
	# Speer gegen Reiter
	var sp = realm.squad_members(1)[0]; var rt = creatures.spawn("berittener", sp.position + Vector3(1.5, 0, 0), {"aggro_r": 0.0})
	var rh: float = rt.hp; sp.foe = rt; sp.atk_t = 0.0
	for k in 40: sp._attack_step(0.02)
	ok.call(rh - rt.hp >= 9.0 * 2.5 - 0.1, "Speer trifft Reiter mit Bonus (%.0f Schaden)" % (rh - rt.hp))
	creatures.remove(rt)
	# Speichern/Laden
	var sv: Dictionary = realm.save_state()
	realm.load_state(sv)
	await get_tree().create_timer(0.5).timeout
	ok.call(realm.army_alive().map(func(u): return u.kind).count("bogenschuetze") == 3 and int(realm.squads[1]["form"]) == 2, "Speichern/Laden behält Truppenarten und Formation")
	await get_tree().create_timer(3.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path + "_leiste.png")
	print("TRUPP ENDE")
	get_tree().quit()

## Belagerung mit Mannschaft: Rammbock bemannen (über den Blick), Tor brechen ohne dich, Sturm; Leiter klettern; Deckungsfeuer
func _belagertest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45; surv.hp = 99999.0; realm._war_t = 1e9
	var ok := func(c: bool, t: String): print(("BELAGER OK   " if c else "BELAGER FEHL ") + t)
	var fs: Array = realm.places.filter(func(q): return q["t"] == "f" and not q.get("cap", false))
	for g in fs[0]["guards"]:
		if is_instance_valid(g): creatures.remove(g)
	fs[0]["guards"] = []; realm._conquer(fs[0])
	var tg: Dictionary = realm.places.filter(func(q): return q["t"] == "f" and not q["own"])[0]
	var ti: int = realm.places.find(tg)
	diplomacy.declare_war(ti)
	for u in realm.army: if is_instance_valid(u): creatures.remove(u)   # sauberer Start (Spielstand kann ein Heer enthalten)
	realm.army = []; realm.squads = [{}, {}, {}]; realm.army_mode = 0
	tg["ghp"] = 100.0; tg["gbroken"] = false; realm._gate_apply(tg, true)
	for c in creatures.list.duplicate():   # Feldwachen vor dem Tor weg (die räumt man im Spiel vorher mit „Sturm!“)
		if c.alive() and c.spec.get("ai", "") == "hostile" and c.perch < -1e8 and c.position.distance_to(tg["gate"]) < 80.0 and c.position.distance_to(tg["pos"]) > float(tg.get("R", 20.0)): creatures.remove(c)
	for p in build.placed.duplicate(): if int(p["id"]) in [58, 59, 60]: build.demolish(build.placed.find(p))
	surv.add("coin", 900, false); surv.add("ibar", 20, false); surv.add("wood", 60, false); surv.add("fiber", 30, false)
	for k in 3: realm.recruit_soldier(1)
	for k in 2: realm.recruit_soldier(2)
	for k in 2: realm.recruit_soldier(0)
	print("BELAGER dbg Heer ", realm.army_alive().map(func(u): return u.kind), " Platz ", realm.army_cap())
	var gate: Vector3 = tg["gate"]; var o: Vector3 = gate - tg["pos"]; o.y = 0; o = o.normalized()
	clear_area(gate + o * 14.0, 12.0)
	var ram: Dictionary = build.add(58, Vector3(gate.x + o.x * 18.0, h(gate.x + o.x * 18.0, gate.z + o.z * 18.0), gate.z + o.z * 18.0), atan2(o.x, o.z))
	var pp: Vector3 = gate + o * 30.0; pp.y = h(pp.x, pp.z) + 0.5
	player.global_position = pp; var dv: Vector3 = (ram["pos"] as Vector3) - pp; player.yaw = atan2(-dv.x, -dv.z); player.model_yaw = player.yaw; player.pitch = -0.15
	for u in realm.army: u.position = pp + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
	await get_tree().create_timer(3.0).timeout
	ok.call(not realm.aim_engine().is_empty(), "Rammbock im Blick erkannt")
	realm.order(1, realm.O_ATK)
	ok.call(int(realm.squads[1]["o"]) == realm.O_CREW, "Blick auf Rammbock + Angreifen = Bemannen")
	realm.order(2, realm.O_HOLD); realm.squads[2]["hold"] = gate + o * 14.0   # Schützen in Schussweite der Mauer
	realm.order(0, realm.O_HOLD); realm.squads[0]["hold"] = gate + o * 60.0   # Fußvolk wartet außer Pfeilweite
	player.global_position = pp + o * 8.0   # du stehst weit weg (> 9 m): nur die Mannschaft schiebt
	var d0: float = (ram["pos"] as Vector3).distance_to(gate)
	await get_tree().create_timer(14.0).timeout
	var crew: int = realm.crew_at(ram)
	var d1: float = (ram["pos"] as Vector3).distance_to(gate)
	ok.call(crew >= 2, "Mannschaft am Bock: %d" % crew)
	ok.call(d1 < d0 - 5.0, "Bock rollt ohne dich zum Tor (%.1f → %.1f m)" % [d0, d1])
	await get_tree().create_timer(4.0).timeout
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path + "_ramm.png")
	var hp0: float = float(tg.get("ghp", 100.0))
	for u in realm.squad_members(2): print("BELAGER dbg schuetze ", u.state, " foe ", u.foe.kind if u.foe and is_instance_valid(u.foe) else "-", " wall ", realm.wall_foe(u.position, 26.0) != null, " naechster Mauerschuetze ", snappedf(tg["archers"].map(func(a): return a.position.distance_to(u.position)).min() if not tg.get("archers", []).is_empty() else -1.0, 0.1), " hold ", snappedf(u.position.distance_to(realm.squads[2]["hold"]), 0.1))
	var shooters: int = realm.squad_members(2).filter(func(u): return u.foe != null and is_instance_valid(u.foe) and u.foe.perch > -1e8).size()
	for u in realm.squad_members(0) + realm.squad_members(1): print("BELAGER dbg ", u.kind, " hp ", u.hp, " ", u.state)
	ok.call(shooters > 0 or tg.get("archers", []).is_empty(), "Schützen geben Deckungsfeuer auf Mauerschützen (%d)" % shooters)
	var t := 0
	while not bool(tg.get("gbroken", false)) and t < 60: await get_tree().create_timer(1.0).timeout; t += 1
	ok.call(bool(tg.get("gbroken", false)), "Tor gebrochen nach %d s (vorher %.0f HP)" % [t, hp0])
	await get_tree().create_timer(1.0).timeout
	ok.call(int(realm.squads[1]["o"]) == realm.O_STURM, "Mannschaft stürmt durchs offene Tor")
	# Leiter an einer zweiten Stelle
	var w: Array = (tg["walk"] as Array).filter(func(q): return (q[0] - gate).length() > 9.0)
	var lad: Dictionary = {}
	if not w.is_empty():
		var top: Vector3 = w[0][0]; var ow: Vector3 = top - tg["pos"]; ow.y = 0; ow = ow.normalized()
		lad = build.add(59, Vector3(top.x + ow.x * 4.0, 0, top.z + ow.z * 4.0), 0.0)
		await get_tree().create_timer(2.0).timeout
		if realm.squad_members(0).is_empty():   # Fußvolk im Kampf gefallen: zwei neue anwerben
			for k in 2: realm.recruit_soldier(0)
			for u in realm.squad_members(0): u.position = (lad["pos"] as Vector3) + o * 8.0
		realm.squads[0]["eng"] = lad; realm.squads[0]["o"] = realm.O_CLIMB
		for u in realm.squad_members(0): u.remove_meta("in")
		await get_tree().create_timer(25.0).timeout
		var inn: int = realm.squad_members(0).filter(func(u): return u.has_meta("in")).size()
		ok.call(inn >= 2 or (inn >= 1 and realm.squad_members(0).size() == 1), "über die Leiter in den Hof: %d von %d" % [inn, realm.squad_members(0).size()])
		ok.call(int(realm.squads[0]["o"]) in [realm.O_STURM, realm.O_HOLD], "nach dem Klettern: Sturm (danach Halten)")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path + "_ende.png")
	print("BELAGER ENDE")
	get_tree().quit()

## Neue Belagerungsgeräte: Freischaltung, Turm mit Mannschaft an die Mauer + hinüber, Blide und Kanone treffen das Tor
func _geraetetest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45; surv.hp = 99999.0; realm._war_t = 1e9
	var ok := func(c: bool, t: String): print(("GERAET OK   " if c else "GERAET FEHL ") + t)
	ok.call(build.locked(62).contains("Forschung") and build.locked(58).contains("Forschung") and build.locked(59) == "", "gesperrt ohne Forschung: Turm, Rammbock; Leiter frei")
	for t in ["iron", "mason", "belag", "cannon"]: research.done.append(t)
	build.stage = 3
	ok.call(build.locked(62) == "" and build.locked(64) == "", "nach Forschung baubar")
	var fs: Array = realm.places.filter(func(q): return q["t"] == "f" and not q.get("cap", false))
	for g in fs[0]["guards"]:
		if is_instance_valid(g): creatures.remove(g)
	fs[0]["guards"] = []; realm._conquer(fs[0])
	var tg: Dictionary = realm.places.filter(func(q): return q["t"] == "f" and not q["own"])[0]
	diplomacy.declare_war(realm.places.find(tg))
	for c in creatures.list.duplicate():
		if c.alive() and c.spec.get("ai", "") == "hostile" and c.perch < -1e8 and c.position.distance_to(tg["gate"]) < 90.0 and c.position.distance_to(tg["pos"]) > float(tg.get("R", 20.0)): creatures.remove(c)
	for a in tg.get("archers", []): if is_instance_valid(a): creatures.remove(a)
	tg["archers"] = []
	tg["ghp"] = 100.0; tg["gbroken"] = false; realm._gate_apply(tg, true)
	surv.add("coin", 900, false); surv.add("ibar", 20, false)
	for k in 4: realm.recruit_soldier(1)
	var gate: Vector3 = tg["gate"]; var o: Vector3 = gate - tg["pos"]; o.y = 0; o = o.normalized()
	# Blide 80 m vor dem Tor, du stehst dabei
	var bp: Vector3 = gate + o * 80.0; bp.y = h(bp.x, bp.z)
	clear_area(bp, 6.0)
	var bl: Dictionary = build.add(63, bp, 0.0)
	player.global_position = bp + Vector3(3, 1, 0)
	var g0: float = float(tg["ghp"])
	await get_tree().create_timer(14.0).timeout
	ok.call(float(tg["ghp"]) <= g0 - 39.0, "Blide trifft das Tor (%.0f → %.0f)" % [g0, float(tg["ghp"])])
	build.demolish(build.placed.find(bl))
	# Kanone ohne und mit Pulver
	var kp: Vector3 = gate + o * 70.0; kp.y = h(kp.x, kp.z)
	var kn: Dictionary = build.add(64, kp, 0.0)
	player.global_position = kp + Vector3(3, 1, 0)
	surv.inv.erase("pulver")
	var g1: float = float(tg["ghp"])
	await get_tree().create_timer(10.0).timeout
	ok.call(is_equal_approx(float(tg["ghp"]), g1), "Kanone ohne Pulver schießt nicht")
	surv.add("pulver", 3, false)
	await get_tree().create_timer(10.0).timeout
	ok.call(float(tg["ghp"]) <= g1 - 49.0 and surv.inv.get("pulver", 0) == 2, "Kanone mit Pulver: Tor %.0f → %.0f, Pulver übrig %d" % [g1, float(tg["ghp"]), surv.inv.get("pulver", 0)])
	build.demolish(build.placed.find(kn))
	# Turm: Mannschaft schiebt ihn an die Mauer, dann klettert sie hinüber
	var w: Array = (tg["walk"] as Array).filter(func(q): return (q[0] - gate).length() > 10.0)
	var top: Vector3 = w[0][0]; var ow: Vector3 = top - tg["pos"]; ow.y = 0; ow = ow.normalized()
	var tp: Vector3 = top + ow * 22.0; tp.y = h(tp.x, tp.z)
	var tw: Dictionary = build.add(62, tp, 0.0)
	player.global_position = tp + ow * 30.0; player.global_position.y = h(player.global_position.x, player.global_position.z) + 1.0
	for u in realm.army: u.position = tp + ow * 4.0
	realm.squads[1]["eng"] = tw; realm.squads[1]["o"] = realm.O_CREW
	var t := 0
	while not tw["store"].has("lt") and t < 80: await get_tree().create_timer(1.0).timeout; t += 1
	ok.call(tw["store"].has("lt"), "Turm an der Mauer nach %d s" % t)
	ok.call(int(realm.squads[1]["o"]) == realm.O_CLIMB, "Mannschaft steigt über die Brücke")
	await get_tree().create_timer(15.0).timeout
	var inn: int = realm.squad_members(1).filter(func(u): return u.has_meta("in")).size()
	ok.call(inn >= 2, "über den Turm in die Burg: %d von %d" % [inn, realm.squad_members(1).size()])
	print("GERAET ENDE")
	get_tree().quit()

## Angriff auf deine Siedlung: Wellen, Rammbock am Zauntor, Flicken, Leitern + Umstoßen, Abwehr-Meldung
func _wellentest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45; surv.hp = 99999.0; realm._war_t = 1e9; creatures.day = 12
	var ok := func(c: bool, t: String): print(("WELLE OK   " if c else "WELLE FEHL ") + t)
	for t in ["axe2", "hunt", "agri", "cart", "iron", "smith"]: research.done.append(t)
	ok.call(research.era_unlocked() == 3, "Zeitalter Mittelalter (%d)" % research.era_unlocked())
	var pl: Dictionary = realm.places.filter(func(q): return q["t"] == "f" and not q["own"])[0]
	var base: Vector3 = settlers.base()
	var dir: Vector3 = pl["pos"] - base; dir.y = 0; dir = dir.normalized(); var sd := dir.cross(Vector3.UP)
	for c in creatures.list.duplicate(): if c.alive() and c.position.distance_to(base) < 90.0 and c.spec.get("ai", "") == "hostile": creatures.remove(c)
	var gate: Dictionary = {}
	for i in range(-5, 6):
		var q: Vector3 = base + dir * 13.0 + sd * (i * 4.0); q.y = h(q.x, q.z)
		var p: Dictionary = build.add(28 if i == 0 else 27, q, atan2(sd.x, sd.z))
		if i == 0: gate = p
	angriff.start(pl)
	await get_tree().create_timer(1.0).timeout
	var kinds: Array = creatures.list.filter(func(c): return c.raid and c.alive()).map(func(c): return c.kind)
	ok.call(kinds.has("f_ramm") and kinds.count("soldat") >= 3, "Welle 1: %s" % str(kinds))
	ok.call(creatures.list.any(func(c): return c.kind == "katapult" and c.alive()), "Katapult ab Mittelalter")
	player.global_position = base - dir * 20.0; player.global_position.y = h(player.global_position.x, player.global_position.z) + 1.0
	var t := 0
	while int(gate.get("dmg", 0)) == 0 and t < 70 and build.placed.has(gate): await get_tree().create_timer(1.0).timeout; t += 1
	ok.call(int(gate.get("dmg", 0)) > 0, "Rammbock beschädigt dein Tor nach %d s (Schaden %d)" % [t, int(gate.get("dmg", 0))])
	surv.add("wood", 20, false)
	var d0: int = int(gate.get("dmg", 0)); var w0: int = surv.count("wood")
	angriff.repair(gate)
	ok.call(int(gate["dmg"]) == d0 - 1 and surv.count("wood") == w0 - 4, "Tor geflickt: Schaden %d → %d, Holz −4" % [d0, int(gate["dmg"])])
	t = 0
	while int(angriff.wave.get("n", 0)) < 2 and t < 70: await get_tree().create_timer(1.0).timeout; t += 1
	ok.call(int(angriff.wave.get("n", 0)) == 2, "Welle 2 nach %d s" % t)
	t = 0
	while angriff.ladders.is_empty() and t < 100: await get_tree().create_timer(1.0).timeout; t += 1
	ok.call(not angriff.ladders.is_empty(), "Leiter am Zaun nach %d s" % t)
	var climbed := false
	t = 0
	while not climbed and t < 25:
		await get_tree().create_timer(1.0).timeout; t += 1
		climbed = creatures.list.any(func(c): return c.has_meta("climb"))
	ok.call(climbed, "Angreifer klettern über den Zaun")
	if not angriff.ladders.is_empty():
		var l0 = angriff.ladders[0]["node"]
		angriff.push_ladder(0)
		await get_tree().create_timer(1.0).timeout
		ok.call(not is_instance_valid(l0) and not angriff.ladders.any(func(l): return l["node"] == l0), "Leiter umgestoßen")
	for c in creatures.list.duplicate(): if c.raid and c.alive(): c.take_damage(9999.0, player)
	for c in creatures.list.duplicate(): if c.kind in ["katapult", "f_ramm"] and c.alive(): c.take_damage(9999.0, player)
	t = 0
	while not angriff.wave.is_empty() and t < 80:
		await get_tree().create_timer(1.0).timeout; t += 1
		for c in creatures.list.duplicate(): if c.raid and c.alive(): c.take_damage(9999.0, player)
	ok.call(angriff.wave.is_empty(), "Angriff abgewehrt (alle Wellen)")
	print("WELLE ENDE")
	get_tree().quit()

## Verteidigungsbauteile: Fallgatter (8 Treffer, schließt selbst), Pechnase trifft den Rammbock, Graben hält ihn auf, Ausfall gegen Geräte
func _abwehrtest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45; surv.hp = 99999.0; realm._war_t = 1e9; creatures.day = 12
	var ok := func(c: bool, t: String): print(("ABWEHR OK   " if c else "ABWEHR FEHL ") + t)
	for t in ["axe2", "hunt", "agri", "cart", "iron", "smith", "mason"]: research.done.append(t)
	build.stage = 3
	var pl: Dictionary = realm.places.filter(func(q): return q["t"] == "f" and not q["own"])[0]
	var base: Vector3 = settlers.base()
	var dir: Vector3 = pl["pos"] - base; dir.y = 0; dir = dir.normalized(); var sd := dir.cross(Vector3.UP)
	for c in creatures.list.duplicate(): if c.alive() and c.position.distance_to(base) < 90.0 and c.spec.get("ai", "") == "hostile": creatures.remove(c)
	var gq: Vector3 = base + dir * 13.0; gq.y = h(gq.x, gq.z)
	var gate: Dictionary = build.add(28, gq, atan2(sd.x, sd.z))
	build.gate_toggle(gate)
	surv.add("ibar", 20, false); surv.add("wood", 40, false); surv.add("stone", 40, false)
	build.add_portcullis(gate)
	ok.call(gate["store"].get("fg", false) and gate["node"].get_node_or_null("Fallgatter") != null, "Fallgatter eingebaut")
	ok.call(build._check(65, gq + sd * 1.0) == "" and build._check(65, gq + dir * 20.0) != "", "Pechnase nur am Tor")
	var pn: Dictionary = build.add(65, gq, atan2(sd.x, sd.z))
	angriff.start(pl)
	ok.call(int(gate["store"].get("open", 0)) == 0, "Fallgatter-Tor schließt bei Angriff")
	for k in 7: siege.damage_piece(build.placed.find(gate))
	ok.call(build.placed.has(gate), "Fallgatter-Tor hält 7 Treffer aus")
	gate["dmg"] = 0
	# Rammbock direkt vors Tor: Pechnase trifft ihn
	var r = creatures.list.filter(func(c): return c.kind == "f_ramm")[0]
	r.position = gq + dir * 2.4; r.position.y = h(r.position.x, r.position.z)
	var hp0: float = r.hp
	await get_tree().create_timer(9.0).timeout
	ok.call(r.hp < hp0 - 24.0, "Pechnase trifft den Rammbock (%.0f → %.0f)" % [hp0, r.hp])
	# Graben vor einem zweiten Zaun: Bock bleibt stecken
	var zq: Vector3 = base + sd * 30.0 + dir * 13.0; zq.y = h(zq.x, zq.z)
	creatures.remove(r)
	var r2 = creatures.spawn("f_ramm", zq + dir * 16.0, {}); r2.raid = true
	for i in 2: var g = creatures.spawn("soldat", zq + dir * 17.0, {}); g.raid = true; g.set_meta("escort", r2)
	build.placed.erase(gate); gate["node"].queue_free()
	var fz: Dictionary = build.add(27, zq, atan2(sd.x, sd.z))
	var mq: Vector3 = zq + dir * 6.0
	apply_pad([mq.x, mq.z, 2.0, h(mq.x, mq.z) - 1.3, 1.4])   # wie beim Bauen (try_place gräbt die Grube)
	build.add(66, Vector3(mq.x, h(mq.x, mq.z), mq.z), atan2(sd.x, sd.z))
	await get_tree().create_timer(20.0).timeout
	ok.call(r2.has_meta("stuck") and int(fz.get("dmg", 0)) == 0, "Graben hält den Rammbock auf (Abstand zum Zaun %.1f m)" % r2.position.distance_to(zq))
	# Ausfall: Fußvolk zerstört Katapult
	player.global_position = base + Vector3(0, 1, 0)
	for k in 3: realm._spawn_soldier(base + Vector3(k, 0, 2), "verbuendeter")
	realm.army_mode = 0
	ok.call(realm.sally_ready(), "Ausfall möglich (Geräte vor der Siedlung)")
	realm.order(0, realm.O_STURM)
	ok.call(int(realm.squads[0]["o"]) == realm.O_SALLY, "Sturm wird zum Ausfall")
	var t := 0
	while realm.sally_ready() and t < 90:
		await get_tree().create_timer(1.0).timeout; t += 1
		for c in creatures.list.duplicate(): if c.raid and c.alive() and c.spec.get("ai", "") == "hostile": c.take_damage(9999.0, player)   # Fußsoldaten weg, damit der Ausfall die Geräte erreicht
	ok.call(not realm.sally_ready(), "Ausfall: Geräte zerstört nach %d s" % t)
	print("ABWEHR ENDE")
	get_tree().quit()

## Bilder zum Ansehen: Verteidigung (Fallgatter, Pechnase, Graben, feindlicher Rammbock, Leiter) und eigene Geräte vor einer Burg
func _kriegsbilder(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.42; surv.hp = 99999.0; realm._war_t = 1e9; creatures.day = 12
	for t in ["axe2", "hunt", "agri", "cart", "iron", "smith", "mason", "belag", "cannon"]: research.done.append(t)
	var pl: Dictionary = realm.places.filter(func(q): return q["t"] == "f" and not q["own"])[0]
	var base: Vector3 = settlers.base()
	var dir: Vector3 = pl["pos"] - base; dir.y = 0; dir = dir.normalized(); var sd := dir.cross(Vector3.UP)
	for c in creatures.list.duplicate(): if c.alive() and c.position.distance_to(base) < 90.0 and c.spec.get("ai", "") == "hostile": creatures.remove(c)
	clear_area(base + dir * 18.0, 16.0)
	var gate: Dictionary = {}
	for i in range(-3, 4):
		var q: Vector3 = base + dir * 13.0 + sd * (i * 4.0); q.y = h(q.x, q.z)
		var p: Dictionary = build.add(28 if i == 0 else 27, q, atan2(sd.x, sd.z))
		if i == 0: gate = p
	surv.add("ibar", 20, false); surv.add("wood", 40, false)
	build.add_portcullis(gate)
	build.add(65, gate["pos"], gate["rot"])
	for k in [-1, 1]:
		var mq: Vector3 = base + dir * 19.0 + sd * (k * 6.0)
		apply_pad([mq.x, mq.z, 2.0, h(mq.x, mq.z) - 1.3, 1.4]); build.add(66, Vector3(mq.x, h(mq.x, mq.z), mq.z), atan2(sd.x, sd.z))
	var r = creatures.spawn("f_ramm", base + dir * 17.0, {}); r.raid = true
	r.yaw = atan2(dir.x, dir.z); r.rotation.y = r.yaw
	for i in 2: var g = creatures.spawn("soldat", base + dir * 17.0 + sd * (i * 2.6 - 1.3), {"aggro_r": 0.0}); g.raid = true; g.yaw = atan2(-dir.x, -dir.z)
	var lq: Vector3 = base + dir * 13.0 + sd * 8.0
	angriff._place_ladder(build.placed.filter(func(q): return (q["pos"] as Vector3).distance_to(lq) < 1.0)[0], lq + dir * 2.0, lq - dir * 2.2)
	var cat = creatures.spawn("f_blide", base + dir * 45.0 + sd * 8.0, {}); cat.yaw = atan2(-dir.x, -dir.z) + PI; cat.rotation.y = cat.yaw
	var kn = creatures.spawn("f_kanone", base + dir * 40.0 - sd * 9.0, {}); kn.yaw = atan2(-dir.x, -dir.z) + PI; kn.rotation.y = kn.yaw
	creatures.set_process(false)
	player.global_position = base - dir * 3.0; player.global_position.y = h(player.global_position.x, player.global_position.z)
	await _ka(path + "_abwehr.png", base + dir * 4.0 - sd * 9.0 + Vector3(0, 7.0, 0), base + dir * 18.0 + Vector3(0, 1.5, 0), 16.0, 55.0)
	await _ka(path + "_abwehr2.png", base + dir * 30.0 + sd * 10.0 + Vector3(0, 6.0, 0), base + dir * 14.0 + Vector3(0, 1.5, 0), 18.0, 55.0)
	creatures.set_process(true)
	# eigene Geräte vor der Burg
	var tg: Dictionary = pl
	diplomacy.declare_war(realm.places.find(tg))
	var g2: Vector3 = tg["gate"]; var o: Vector3 = g2 - tg["pos"]; o.y = 0; o = o.normalized(); var s2 := o.cross(Vector3.UP)
	clear_area(g2 + o * 30.0, 22.0)
	var tw: Vector3 = g2 + o * 14.0 + s2 * 12.0; tw.y = h(tw.x, tw.z); build.add(62, tw, atan2(o.x, o.z))
	var bq: Vector3 = g2 + o * 40.0 + s2 * 6.0; bq.y = h(bq.x, bq.z); build.add(63, bq, atan2(o.x, o.z))
	var kq: Vector3 = g2 + o * 30.0 - s2 * 7.0; kq.y = h(kq.x, kq.z); build.add(64, kq, atan2(o.x, o.z))
	player.global_position = g2 + o * 60.0; player.global_position.y = h(player.global_position.x, player.global_position.z)
	await _ka(path + "_geraete.png", g2 + o * 52.0 - s2 * 14.0 + Vector3(0, 8.0, 0), g2 + o * 18.0 + Vector3(0, 3.0, 0), 30.0, 55.0)
	print("BILDER ENDE")
	get_tree().quit()

## Prüfung der Reparaturen 3.31: Burgtor, Treppe/Wehrgang, Eintopf, Werkzeugstufen, Wasserschlauch, Schaden speichern, Honig, Schmiede, Strom
func _pakettest(path: String) -> void:
	await get_tree().create_timer(1.0).timeout
	var ok := func(c: bool, t: String): print(("PAKET OK   " if c else "PAKET FEHL ") + t)
	var base: Vector3 = HUT_POS + Vector3(18, 0, 18); base.y = h(base.x, base.z)
	clear_area(base, 20.0)
	apply_pad([base.x, base.z, 12.0, base.y, 6.0])
	# Burgtor
	var g: Dictionary = build.add(11, base, 0.0)
	var tb: Node = g["node"].get_node_or_null("TorKoerper")
	ok.call(tb != null and build.blocked(base), "Burgtor zu: blockiert")
	build.gate_toggle(g); await get_tree().create_timer(0.3).timeout
	ok.call((tb.get_child(0) as CollisionShape3D).disabled and not build.blocked(base), "Burgtor offen: durchgehbar")
	# Mauer + Treppe: Strahl von oben trifft Wehrgang (4 m) und Treppenmitte (~2 m)
	var wq: Vector3 = base + Vector3(8, 0, 0); var w: Dictionary = build.add(10, wq, 0.0)
	var sq: Vector3 = base + Vector3(8, 0, 2.9); build.add(15, sq, 0.0)
	await get_tree().physics_frame; await get_tree().physics_frame
	var ss := get_world_3d().direct_space_state
	var hit := func(p: Vector3) -> float:
		var r := ss.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 20, 0), p - Vector3(0, 5, 0)))
		return float(r["position"].y) - p.y if not r.is_empty() else -99.0
	ok.call(absf(hit.call(wq) - 4.0) < 0.1, "Wehrgang oben begehbar (%.2f m)" % hit.call(wq))
	ok.call(absf(hit.call(sq) - 2.0) < 0.4 and hit.call(sq + Vector3(0, 0, 1.6)) < 1.0 and hit.call(sq - Vector3(0, 0, 1.6)) > 3.0, "Treppe als Rampe 0 → 4 m (Mitte %.2f)" % hit.call(sq))
	# Spieler läuft die Treppe hoch auf den Wehrgang (echte Bewegung)
	player.global_position = sq + Vector3(0, 0.3, 3.2); player.yaw = 0.0; player.model_yaw = 0.0
	await get_tree().create_timer(0.5).timeout
	Input.action_press("move_f")
	var ymax := -99.0
	for k in 30:
		await get_tree().create_timer(0.1).timeout
		ymax = maxf(ymax, player.global_position.y - base.y)
	Input.action_release("move_f")
	ok.call(ymax > 3.8, "Spieler läuft die Treppe hoch bis auf den Wehrgang (%.1f m)" % ymax)
	# Eintopf
	build.add(2, base + Vector3(-6, 0, 0), 0.0); player.global_position = base + Vector3(-6, 1, 1.5)
	surv.hun = 20.0; surv.thr = 20.0; surv.add("meat", 2, false); surv.add("potato", 1, false)
	var meal: Dictionary = surv.recipes.filter(func(r): return r.get("id", "") == "meal")[0]
	surv._craft_one(meal, true)
	ok.call(surv.hun >= 79.0 and surv.thr >= 59.0 and not surv.tools.has("meal"), "Eintopf: Hunger %.0f, Durst %.0f, kein Werkzeug" % [surv.hun, surv.thr])
	# Werkzeugstufen
	research.done.append("iron"); research.done.append("smith")
	build.add(5, base + Vector3(-6, 0, -4), 0.0); player.global_position = base + Vector3(-6, 1, -2.5)
	surv.give_tool("axe"); surv.give_tool("pick"); surv.add("ibar", 10, false); surv.add("wood", 20, false)
	var up: Dictionary = surv.recipes.filter(func(r): return r.get("up", "") == "pick" and int(r["t"]) == 2)[0]
	ok.call(surv.recipe_ok(up) == "", "Eisenspitzhacke herstellbar (%s)" % surv.recipe_ok(up))
	surv._craft_one(up, true)
	ok.call(surv.tier_of("pick") == 2 and int(surv.tools["pick"]) == 160 and surv.dur_max("pick") == 160, "Spitzhacke Stufe 2, 160 Schläge")
	ok.call(surv.recipe_ok(up) == "Hast du schon", "Stufe 2 nicht doppelt")
	# Wasserschlauch
	surv.give_tool("wsk"); surv.thr = 30.0; surv._tick10()
	ok.call(surv.thr > 55.0 and int(surv.sips["wsk"]) == 4, "Wasserschlauch: Schluck automatisch (Durst %.0f, %d übrig)" % [surv.thr, int(surv.sips["wsk"])])
	surv.drink()
	ok.call(int(surv.sips["wsk"]) == 5, "Wasserschlauch am Wasser nachgefüllt")
	# Schaden speichern
	siege.damage_piece(build.placed.find(w))
	var sv: Array = build.save_state(); build.load_state(sv)
	var w2: Array = build.placed.filter(func(q): return int(q["id"]) == 10)
	ok.call(not w2.is_empty() and int(w2[0].get("dmg", 0)) == 1, "Schaden bleibt nach Laden (%d)" % (int(w2[0].get("dmg", 0)) if not w2.is_empty() else -1))
	# Honig
	var hv: Dictionary = build.add(26, base + Vector3(0, 0, 8), 0.0)
	hv["store"]["t"] = clock - 250.0
	var hn: int = build.honey(hv); var h0: int = surv.count("honey")
	build.honey_take(hv)
	ok.call(hn == 2 and surv.count("honey") == h0 + 2 and build.honey(hv) == 0, "Bienenstock: 2 Honig nach 250 s")
	ok.call(not (hv["node"].get_child(0) is MeshInstance3D and (hv["node"].get_child(0) as MeshInstance3D).mesh is BoxMesh and hv["node"].get_child_count() == 1), "Bienenstock hat ein Modell")
	# Schmiede: Viertelpreis
	surv.give_tool("sword"); surv.tools["sword"] = 10
	var c_far: Dictionary = surv.repair_cost("sword")
	build.add(30, base + Vector3(6, 0, -8), 0.0); player.global_position = base + Vector3(6, 1, -5.0)
	var c_near: Dictionary = surv.repair_cost("sword")
	ok.call(c_near.values().reduce(func(a, b): return a + b, 0) < c_far.values().reduce(func(a, b): return a + b, 0), "Schmiede repariert billiger (%s statt %s)" % [str(c_near), str(c_far)])
	# Strom: Radar ohne Generator aus, Elektrozaun leitet über Zäune
	var rd: Dictionary = build.add(52, base + Vector3(-10, 0, 8), 0.0)
	ok.call(not defense.has_radar(), "Radar ohne Strom aus")
	var gen: Dictionary = build.add(6, base + Vector3(-30, 0, 0), 0.0); gen["store"]["on"] = 1.0
	var last: Dictionary = {}
	for i in 8: last = build.add(27 if i < 7 else 51, base + Vector3(-30 + 6 + i * 4.0, 0, -12), 0.0)
	ok.call(build._powered(last) and not build._near_power(last["pos"]), "Elektrozaun bekommt Strom über die Zaunkette")
	print("PAKET ENDE")
	get_tree().quit()

## Bild: Ritter-Modelle nebeneinander (Auswahl für die Spielerfigur)
func _figurbild(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.45; _apply_tod()
	var base: Vector3 = HUT_POS + Vector3(-55, 0, -45); base.y = h(base.x, base.z)
	clear_area(base, 10.0)
	var names := ["Knight", "Knight_01", "Knight_02"]
	for i in names.size():
		var c := PkChar.new(); add_child(c); c.build({"pk": names[i], "sc": 1.0, "hide": ""})
		var q: Vector3 = base + Vector3((i - 1.0) * 1.3, 0, 0); q.y = h(q.x, q.z); c.global_position = q
	await _ka(path + "_ritter.png", base + Vector3(0, 1.8, 3.6), base + Vector3(0, 0.8, 0), 3.6, 45.0)
	get_tree().quit()

## Testlichtung für die Grafik-Überarbeitung (Nutzer 18.12.): Gras + Pflanzen, verschiedene Bäume, Felsen, Erdweg,
## mittelalterliches Haus, Spielerfigur. Bilder: Übersicht + Spielersicht, morgens / mittags / abends.
func _testlichtung(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var B: Vector3 = HUT_POS + Vector3(-55, 0, -45); B.y = h(B.x, B.z)
	clear_area(B, 26.0); apply_pad([B.x, B.z, 24.0, B.y, 10.0])
	build.add(55, B + Vector3(0, 0, -9), 0.0)   # Wohnhaus, Front zur Kamera
	var way := [B + Vector3(-16, 0, 14), B + Vector3(-7, 0, 6), B + Vector3(-1, 0, -2), B + Vector3(0, 0, -5.5), B + Vector3(9, 0, -12), B + Vector3(18, 0, -16)]
	roads._paint(way); roads.mask_tex.update(roads.mask)
	var N := "res://assets/nature/%s.gltf"
	var put := func(kind: String, off: Vector3, sc: float, rot: float) -> void:
		var q: Vector3 = B + off; q.y = h(q.x, q.z) - 0.05
		var t := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3.ONE * sc), q)
		for part in Models.parts(N % kind):
			var mi := MeshInstance3D.new(); mi.mesh = part[0]; add_child(mi); mi.global_transform = t * (part[1] as Transform3D)
	for e in [["CommonTree_1", Vector3(-13, 0, -8), 1.0], ["CommonTree_3", Vector3(-19, 0, 0), 1.1], ["TwistedTree_2", Vector3(-10, 0, 10), 1.0],
			["Pine_2", Vector3(11, 0, -2), 1.0], ["Pine_4", Vector3(16, 0, 6), 1.15], ["Pine_1", Vector3(7, 0, -19), 1.0], ["CommonTree_4", Vector3(-4, 0, -20), 1.0]]:
		put.call(e[0], e[1], e[2], randf() * TAU)
	for e in ([] if look2 else [["Bush_Common", Vector3(-5, 0, -6)], ["Bush_Common_Flowers", Vector3(5, 0, -5)], ["Fern_1", Vector3(-9, 0, 2)], ["Fern_1", Vector3(8, 0, 3)],
			["Plant_1", Vector3(-3, 0, 9)], ["Plant_7_Big", Vector3(4, 0, 9)], ["Plant_1_Big", Vector3(-12, 0, 5)], ["Flower_3_Group", Vector3(2, 0, 4)],
			["Flower_4_Group", Vector3(-6, 0, 3)], ["Flower_3_Single", Vector3(6, 0, 1)], ["Clover_1", Vector3(-2, 0, 6)], ["Clover_2", Vector3(3, 0, 7)],
			["Grass_Wispy_Tall", Vector3(-8, 0, 7)], ["Grass_Common_Tall", Vector3(9, 0, 8)], ["Mushroom_Common", Vector3(-11, 0, -4)]]) + [
			["Rock_Medium_1", Vector3(12, 0, 11)], ["Rock_Medium_2", Vector3(-15, 0, 9)], ["Rock_Medium_3", Vector3(6, 0, -12)],
			["Pebble_Round_2", Vector3(-1, 0, 3)], ["Pebble_Square_3", Vector3(1, 0, 10)], ["Pebble_Round_4", Vector3(-4, 0, 12)]]:
		put.call(e[0], e[1], 1.0, randf() * TAU)
	if look2:   # v2: Pflanzengruppen wie in der Welt (_veg_patch), fester Zufall → Vorher/Nachher vergleichbar
		var rng := RandomNumberGenerator.new(); rng.seed = 7
		var nveg := 0
		var vput := func(k: String, t: Transform3D) -> void:
			for part in Models.parts(N % k):
				var mi := MeshInstance3D.new(); mi.mesh = part[0]; add_child(mi); mi.global_transform = t * (part[1] as Transform3D)
		for c in [Vector2(-6, -5), Vector2(6, -6), Vector2(-10, 3), Vector2(9, 4), Vector2(-4, 10), Vector2(5, 10), Vector2(-15, -6), Vector2(14, -10), Vector2(-17, 11), Vector2(1, 15), Vector2(1.5, 7), Vector2(11, 14), Vector2(-9, 16), Vector2(15, 1)]:
			nveg += _veg_patch(rng, B.x + c.x, B.z + c.y, 0.1 if c.x < -12 or c.y < -5 else (-0.3 if c.length() < 9.0 or c.y > 12.0 else -0.1), vput)
		print("TESTLICHTUNG Pflanzen ", nveg)
	player.look["pk"] = "Knight_01"; player._build_model(player.look)   # Ritter wie beim Nutzer (Spielerfigur)
	for f in [["Knight_02", Vector3(3.2, 0, 1.0), -0.5], ["Army_Knight_Red", Vector3(5.0, 0, -1.5), -0.9]]:   # weitere Ritter zum Vergleich
		var kc := PkChar.new(); add_child(kc); kc.build({"pk": f[0], "sc": 1.0, "hide": ""})
		var kp: Vector3 = B + f[1]; kp.y = h(kp.x, kp.z); kc.global_position = kp; kc.rotation.y = f[2]
	var pp: Vector3 = B + Vector3(-2.5, 0, 5.0); pp.y = h(pp.x, pp.z) + 0.1
	for t in [0.3, 0.5, 0.7]:
		tod = t; _apply_tod()
		player.global_position = pp; player.velocity = Vector3.ZERO; player.yaw = 0.15; player.model_yaw = 0.15; player.pitch = -0.12
		await get_tree().create_timer(2.0).timeout
		await _shot(path + "_spieler_%d.png" % int(t * 100))
		await _ka(path + "_uebersicht_%d.png" % int(t * 100), B + Vector3(11, 7.5, 19), B + Vector3(-1, 1.5, -4), 22.0, 55.0)
		if t != 0.3:   # Nahaufnahmen: Figuren, Pflanzen, Boden
			player.model_yaw = PI - 0.4; await _ka(path + "_figuren_%d.png" % int(t * 100), B + Vector3(-1.5, 1.6, 10.5), B + Vector3(1.0, 1.0, 3.0), 8.0, 50.0)
			await _ka(path + "_pflanzen_%d.png" % int(t * 100), B + Vector3(-1, 1.8, 15), B + Vector3(-5, 0.3, 6), 10.0, 55.0)
			await _ka(path + "_boden_%d.png" % int(t * 100), B + Vector3(10, 4.0, 22), B + Vector3(14, 0, 12), 11.0, 55.0)
	get_tree().quit()

## Admin-Modus: Fenster zeigen und alle Schummel-Aktionen einmal auslösen
func _admintest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	admin.open(); await get_tree().create_timer(1.0).timeout; await _shot(path + "_fenster.png")
	var such := func(t: String) -> Button:
		for b in ui.modal.find_children("*", "Button", true, false): if (b as Button).text.begins_with(t) and not b.is_queued_for_deletion(): return b
		return null
	var n0 := 0
	for t in ["Unverw", "Alles kost", "Ohne G", "Holz", "Essen", "Beeren", "Tiere", "Waffen", "Steinaxt", "Steinaxt", "Eisenschwert", "Rüstung", "Eisenrüstung"]:
		var b: Button = such.call(t)
		if b: b.pressed.emit(); n0 += 1
		else: print("ADMIN Knopf fehlt: ", t)
		if t in ["Holz", "Eisenrüstung", "Beeren"]: await get_tree().create_timer(0.6).timeout; await _shot(path + "_%s.png" % {"Holz": "roh", "Eisenrüstung": "ruest", "Beeren": "essen"}[t])
		await get_tree().process_frame
	var hp0: float = surv.hp; damage_player(30.0, null)
	var gut: bool = n0 == 13 and surv.god and surv.hp == hp0 and surv.count("wood") >= 10 and surv.tier_of("axe") >= 2 and surv.owns("sword") and surv.owns("arm2") and surv.has_cost({"steel": 999}) and surv.max_craft(surv.recipes.filter(func(r): return r.has("out"))[0]) in [0, 99] and surv.load_kg() == 0.0
	surv.gratis = false; surv.leicht = false
	gut = gut and not surv.has_cost({"steel": 999}) and surv.load_kg() > 0.0
	print("ADMIN %s · %d Knöpfe · Inventar %s" % ["OK" if gut else "FEHLER", n0, surv.inv])
	(such.call("Rucksack leeren") as Button).pressed.emit(); (such.call("Wirklich") as Button).pressed.emit()
	print("ADMIN leeren %s" % ("OK" if surv.count("wood") == 0 and surv.owns("axe") else "FEHLER"))
	get_tree().quit()

## Alle vier Jahreszeiten mittags an der Testlichtungs-Stelle (Nutzer 19.12.)
func _jahreszeitenbild(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = float(OS.get_environment("JZ_TOD")) if OS.get_environment("JZ_TOD") != "" else 0.5; _apply_tod()
	var B: Vector3 = HUT_POS + Vector3(-55, 0, -45); B.y = h(B.x, B.z)
	player.global_position = B + Vector3(-4, 0.3, 14); player.yaw = 0.3
	for si in 4:
		seasons.forced = si; seasons._last = -1
		await get_tree().create_timer(4.0).timeout
		var tw0 := Time.get_ticks_msec()
		while imp and (imp.baking or imp.season != si) and Time.get_ticks_msec() - tw0 < 400000: await get_tree().process_frame   # Bildtafeln der Jahreszeit fertig (neu gebacken oder übergeblendet)
		await _shot(path + "_%d.png" % si)
		var fx = get_node("WinterFX")
		print("JZ %d: Schmetterlinge sichtbar %d · Laub/Blüten fallen %s" % [si, fx._bfly.filter(func(b): return b.visible).size(), fx._fall.emitting])
		if si in [0, 1, 2] and OS.get_environment("JZ_NAH") == "1":
			var pp: Vector3 = player.global_position
			await _ka(path + "_%d_nah.png" % si, pp + Vector3(3.0, 1.6, 4.5), pp + Vector3(0, 0.8, -2.0), 5.0, 60.0)
	player.global_position = B + Vector3(-4, 0.3, 14); player.velocity = Vector3.ZERO
	await get_tree().create_timer(0.5).timeout
	Input.action_press("move_f"); await get_tree().create_timer(2.5).timeout; Input.action_release("move_f")
	await get_tree().create_timer(0.4).timeout
	await _ka(path + "_spuren.png", player.global_position + Vector3(2.5, 2.0, 3.0), player.global_position + Vector3(0, 0.4, 2.5), 4.0, 55.0)
	if OS.get_environment("NOEIS") == "1": get_tree().quit(); return
	# Eis-Test (Winter aktiv): Spieler über tiefes Wasser setzen, 2 s laufen
	var lake := Vector3.INF
	for k in 4000:
		var q := Vector3(randf_range(-150, 150), 0, randf_range(-150, 150))
		if h(q.x, q.z) < WATER_H - 1.6: lake = q; break
	if lake != Vector3.INF:
		player.global_position = Vector3(lake.x, WATER_H + 0.5, lake.z); player.velocity = Vector3.ZERO
		await get_tree().create_timer(1.0).timeout
		Input.action_press("move_f"); await get_tree().create_timer(2.0).timeout; Input.action_release("move_f")
		print("EIS Winter: y über Wasser %.2f, schwimmt %s, Weg %.1f m" % [player.global_position.y - WATER_H, player.swimming, Vector2(player.global_position.x - lake.x, player.global_position.z - lake.z).length()])
		await _shot(path + "_eis.png")
		await _ka(path + "_eisnah.png", player.global_position + Vector3(3, 2.2, 4), player.global_position + Vector3(-2, 0, -4), 6.0, 60.0)
	get_tree().quit()

## Bilder der Standortwahl (Nutzer 18.12.: „Sachen im Hintergrund klötzig“)
func _startwahlbild(path: String) -> void:
	await get_tree().create_timer(1.0).timeout
	startwahl.open("neu", func(_p): pass)
	for k in 3:
		await get_tree().create_timer(7.0).timeout
		await _shot(path + "_%d.png" % k)
		startwahl.step(1)
	get_tree().quit()

## Testgebäude Wohnhaus vorher/nachher (HAUS=2 = verbesserte Fassung): außen, Seite, innen zwei Blickrichtungen, Ritter als Maßstab
func _haustest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.45; _apply_tod()
	var B: Vector3 = HUT_POS + Vector3(-55, 0, -45); B.y = h(B.x, B.z)
	clear_area(B, 26.0); apply_pad([B.x, B.z, 24.0, B.y, 10.0])
	player.global_position = B + Vector3(0, 0, 40); player.visible = false
	if OS.get_environment("SEASON") != "": seasons.forced = int(OS.get_environment("SEASON")); seasons._last = -1; await get_tree().create_timer(4.0).timeout
	var v2 := OS.get_environment("HAUS") == "2"
	if v2: no_grass(B, Vector2(2.5, 3.5))   # Fix-Vorschlag: gebaute Häuser ohne Gras innen (wie Dorfhäuser)
	var knight := PkChar.new(); add_child(knight); knight.build({"pk": "Knight_01", "sc": 1.0, "hide": ""})
	for v in ([0, 1, 2] if v2 else [0]):
		House.v2_variant = v
		var n: Node3D = load("res://scripts/pieces.gd").make(55); add_child(n); n.global_position = B
		if seasons.snow > 0.01: House.snow_roofs(get_tree(), true)   # Test: Dach-Schnee/Eiszapfen sofort, nicht erst nach 20 s
		var tri := 0; var parts := 0
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).mesh: tri += (mi as MeshInstance3D).mesh.get_faces().size() / 3; parts += 1
		print("HAUS Variante %d: Teile %d, Dreiecke %d, Lichter %d" % [v, parts, tri, n.find_children("*", "Light3D", true, false).size()])
		var t := "_v%d" % v if v2 else ""
		if v == 0:
			knight.global_position = B + Vector3(-2.6, 0, 4.2); knight.rotation.y = 0.6
			await _ka(path + "_aussen.png", B + Vector3(5.5, 2.6, 9.5), B + Vector3(-0.3, 1.6, 1.0), 10.0, 50.0)
			await _ka(path + "_seite.png", B + Vector3(8.5, 2.2, -3.5), B + Vector3(0.5, 1.2, -0.5), 9.0, 50.0)
		knight.global_position = B + Vector3(-0.6, 0.02, 1.6); knight.rotation.y = 2.6
		await _ka(path + "_innen1%s.png" % t, B + Vector3(0.9, 1.75, 2.65), B + Vector3(-0.9, 0.7, -2.2), 3.5, 80.0)
		await _ka(path + "_innen2%s.png" % t, B + Vector3(-0.6, 1.8, -2.55), B + Vector3(0.6, 0.7, 2.6), 3.5, 80.0)
		n.queue_free(); await get_tree().process_frame
	if OS.get_environment("HT_EXTRA") == "1": await _haustest_extra(path, B)
	get_tree().quit()

## Zusatzprüfung: Durch die Tür laufen, 12 Häuser Leistung, Starthütte
func _haustest_extra(path: String, B: Vector3) -> void:
	House.v2_variant = -1
	var hs := []
	for i in 12:
		var q: Vector3 = B + Vector3(-12 + (i % 4) * 8.0, 0, -9 + int(i / 4) * 9.0)
		var n: Node3D = load("res://scripts/pieces.gd").make(55); add_child(n); n.global_position = q; hs.append(n)
		if OS.get_environment("HAUS") == "2": no_grass(q, Vector2(2.5, 3.5))
	player.visible = true
	var door: Vector3 = hs[5].global_position + Vector3(-1.0, 0.2, 5.0)
	player.global_position = door; player.velocity = Vector3.ZERO; player.yaw = 0.0
	await get_tree().create_timer(0.5).timeout
	Input.action_press("move_f"); await get_tree().create_timer(2.2).timeout; Input.action_release("move_f")
	await get_tree().create_timer(0.3).timeout
	var rel: Vector3 = player.global_position - hs[5].global_position
	print("HAUS Lauftest: Start z=+5,0 vor der Tür → jetzt x=%.2f z=%.2f (innen wenn |x|<2 und |z|<3)" % [rel.x, rel.z])
	player.global_position = B + Vector3(0, 0, 40); player.visible = false
	var cam := B + Vector3(0, 14, 26)
	var c := Camera3D.new(); add_child(c); c.global_position = cam; c.look_at(B + Vector3(0, 0, -2)); c.current = true
	for k in 30: await get_tree().process_frame
	var ms := 0.0
	for k in 20:
		await get_tree().process_frame; ms += Performance.get_monitor(Performance.TIME_PROCESS)
	print("HAUS Leistung 12 Häuser: Zeichenaufrufe %d · Objekte %d · Dreiecke %.2f Mio · Bilder/s %d (Software-Grafik)" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, Engine.get_frames_per_second()])
	await _ka(path + "_dorf12.png", cam, B + Vector3(0, 0, -2), 26.0, 55.0)
	c.queue_free()
	for n in hs: n.queue_free()
	var hb := Basis(Vector3.UP, deg_to_rad(HUT_ROT))
	await _ka(path + "_starthuette_aussen.png", HUT_POS + hb * Vector3(4.5, 2.5, 7.0) + Vector3(0, h(HUT_POS.x, HUT_POS.z), 0), HUT_POS + Vector3(0, h(HUT_POS.x, HUT_POS.z) + 1.2, 0), 8.0, 50.0)
	await _ka(path + "_starthuette_innen.png", HUT_POS + hb * Vector3(0.6, 1.7, 1.6) + Vector3(0, h(HUT_POS.x, HUT_POS.z), 0), HUT_POS + hb * Vector3(-0.5, 0.6, -1.6) + Vector3(0, h(HUT_POS.x, HUT_POS.z), 0), 3.0, 80.0)

## Bestandsaufnahme Gebäude (Nutzer 18.12.): jedes Gebäude einzeln auf ebener Fläche, Ritter als Maßstab,
## Außenbild + Innenbild (begehbare Häuser), Zahlen (Teile, Dreiecke, Maße) ins Log. Ändert nichts am Spiel.
func _gebaeudeinventar(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.42; _apply_tod()
	var B: Vector3 = HUT_POS + Vector3(-55, 0, -45); B.y = h(B.x, B.z)
	clear_area(B, 30.0); apply_pad([B.x, B.z, 28.0, B.y, 10.0])
	player.global_position = B + Vector3(0, 0, 40); player.visible = false
	var P = load("res://scripts/pieces.gd")
	var inside := [19, 24, 30, 31, 32, 33, 54, 55, 56, 57, 61]
	var ids := [19, 24, 30, 31, 32, 33, 54, 55, 56, 57, 61, 4, 9, 20, 21, 22, 26, 27, 28, 34, 10, 11, 12, 15, 65, 8, 46, 47, 48, 50, 6, 52, 53]
	var extra := {"55_2og": func(): return House.make(4, 6, "plaster", "wohnen", 2), "56_stein_1og": func(): return House.make(6, 6, "brick", "wohnen", 1),
		"langhaus": func(): return load("res://scripts/norse.gd").longhouse(12.0, 6.0, true)}
	var knight := PkChar.new(); add_child(knight); knight.build({"pk": "Knight_01", "sc": 1.0, "hide": ""})
	var kb := _aabb(knight); print("INV Ritter Höhe %.2f m" % kb.size.y)
	var all: Array = ids.duplicate(); all.append_array(extra.keys()); all = all.slice(int(OS.get_environment("INV_FROM")))   # Teilläufe (Zeitlimit)
	if OS.get_environment("INV_IDS") != "": all = all.filter(func(x): return str(x) in OS.get_environment("INV_IDS").split(","))
	if OS.get_environment("INV_IN") == "1": all = all.filter(func(x): return x in inside or (extra.has(x) and x != "langhaus"))
	for id in all:
		var n: Node3D = extra[id].call() if extra.has(id) else P.make(id)
		add_child(n); n.global_position = B
		await get_tree().process_frame
		var bb := _aabb(n); var tri := 0; var parts := 0
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).mesh: tri += (mi as MeshInstance3D).mesh.get_faces().size() / 3; parts += 1
		var nm: String = str(id)
		for e in build.PD: if id is int and int(e["id"]) == id: nm = "%s_%s" % [id, e["nm"]]
		print("INV %s | Teile %d | Dreiecke %d | Maße %.1f x %.1f x %.1f m | Unterkante %.2f" % [nm, parts, tri, bb.size.x, bb.size.y, bb.size.z, bb.position.y - B.y])
		var r: float = maxf(maxf(bb.size.x, bb.size.z), bb.size.y)
		knight.global_position = B + Vector3(bb.size.x * 0.5 + 0.8, 0, bb.size.z * 0.5 + 0.6)
		var c := B + Vector3(0, bb.size.y * 0.45, 0)
		if OS.get_environment("INV_IN") != "1": await _ka(path + "_%s_aussen.png" % nm, c + Vector3(r * 0.75, r * 0.35 + 1.0, r * 1.25), c, r * 1.4, 50.0)
		if id in inside or extra.has(id) and id != "langhaus":
			knight.global_position = B + Vector3(-0.5, 0.05, 0.3)
			var dz: float = (float(n.get("d")) if n.get("d") != null else bb.size.z - 2.0) * 0.5 - 0.45
			await _ka(path + "_%s_innen.png" % nm, B + Vector3(0.9, 1.65, dz), B + Vector3(-0.3, 1.0, -dz), 3.0, 78.0)
		n.queue_free(); await get_tree().process_frame
	if OS.get_environment("INV_IN") == "1": get_tree().quit(); return
	# Kontakt am Hang: Wohnhaus auf natürlichem Gelände (ohne Ebnung)
	for ang in [0.0, 1.6, 3.2]:
		var q: Vector3 = B + Vector3(cos(ang), 0, sin(ang)) * 70.0; q.y = h(q.x, q.z)
		var n2: Node3D = P.make(55); add_child(n2); n2.global_position = q
		await _ka(path + "_hang_%d.png" % int(ang * 10), q + Vector3(7, 3.5, 9), q + Vector3(0, 1.2, 0), 10.0, 50.0)
		n2.queue_free()
	get_tree().quit()

func _aabb(n: Node3D) -> AABB:
	var a := AABB(); var first := true
	for v in n.find_children("*", "VisualInstance3D", true, false):
		if v is GPUParticles3D or v is CPUParticles3D or v is Light3D: continue
		var b: AABB = (v as VisualInstance3D).global_transform * (v as VisualInstance3D).get_aabb()
		if b.size.length() < 0.001: continue
		if first: a = b; first = false
		else: a = a.merge(b)
	return a

## Test: kann die Figur nach dem Start laufen? (Nutzer 18.12.: „kann nicht laufen, nur umschauen“)
func _lauftest(_path: String) -> void:
	for k in 8: await get_tree().create_timer(1.0).timeout
	var p0: Vector3 = player.global_position
	Input.action_press("move_f"); await get_tree().create_timer(3.0).timeout; Input.action_release("move_f")
	var p1: Vector3 = player.global_position
	print("LAUF seed ", world_seed, " Weg ", snappedf(Vector2(p1.x - p0.x, p1.z - p0.z).length(), 0.01), " m  start ", p0, " fly ", player.get("fly"), " frozen ", player.get("frozen"), " ui ", ui.open)
	# echter Daumen links: Touch + Ziehen nach oben, wie auf dem iPhone
	if touch and touch.on:
		var vs: Vector2 = touch._vs()
		var a := Vector2(vs.x * 0.2, vs.y * 0.6)
		touch._layout(); print("LAUF hit '", touch._hit(a), "' hb ", ui._hb.get_global_rect(), " hub ", touch.hub, " on ", touch.on)
		var t := InputEventScreenTouch.new(); t.index = 0; t.position = a; t.pressed = true; touch._input(t)
		await get_tree().process_frame
		var d := InputEventScreenDrag.new(); d.index = 0; d.position = a + Vector2(0, -80); d.relative = Vector2(0, -80); touch._input(d)
		var q0: Vector3 = player.global_position
		await get_tree().create_timer(3.0).timeout
		var q1: Vector3 = player.global_position
		var y0: float = player.yaw
		var lt := InputEventScreenTouch.new(); lt.index = 1; lt.position = Vector2(vs.x * 0.75, vs.y * 0.4); lt.pressed = true; touch._input(lt)
		var lp: Vector2 = lt.position
		for k in 10:
			var st: Vector2 = Vector2(5, 0) if k % 2 == 0 else Vector2(0, 0)
			lp += st; var ld := InputEventScreenDrag.new(); ld.index = 1; ld.position = lp; ld.relative = st; touch._input(ld)
		await get_tree().create_timer(0.5).timeout
		print("LAUF Umsehen: Drehung %.4f (erwartet %.4f)" % [y0 - player.yaw, 25.0 * touch.LOOK_W / vs.x * float(opt("sens"))])
		var lt2 := InputEventScreenTouch.new(); lt2.index = 3; lt2.position = Vector2(vs.x * 0.9, vs.y * 0.2); lt2.pressed = true; touch._input(lt2)
		var y1: float = player.yaw
		var ld2 := InputEventScreenDrag.new(); ld2.index = 3; ld2.position = lt2.position + Vector2(2, 0); ld2.relative = Vector2(-800, 0); touch._input(ld2)
		print("LAUF Fingerwechsel: falsches relative -800 px ignoriert, Drehung %.4f (soll klein)" % (y1 - player.yaw))
		# hängender Stick: Finger 0 links gedrückt, Loslassen geht verloren, neuer Finger 5 links → muss Stick sein, nicht Kamera
		var pt0: float = player.pitch
		var ta := InputEventScreenTouch.new(); ta.index = 5; ta.position = Vector2(vs.x * 0.2, vs.y * 0.7); ta.pressed = true; touch._input(ta)
		var tb := InputEventScreenDrag.new(); tb.index = 5; tb.position = ta.position + Vector2(0, -60); tb.relative = Vector2(0, -60); touch._input(tb)
		await get_tree().create_timer(0.3).timeout
		print("LAUF hängender Stick: neuer linker Finger ist Stick=%s, Kamera gekippt um %.3f (soll 0)" % [touch.stick_id == 5, player.pitch - pt0])
		print("LAUF touch vs ", vs, " stick_id ", touch.stick_id, " stick_v ", touch.stick_v, " Weg ", snappedf(Vector2(q1.x - q0.x, q1.z - q0.z).length(), 0.01), " m  move_f ", Input.get_action_strength("move_f"))
	get_tree().quit()

## Test: stehen alle Palisaden noch auf dem Boden? (Bauhöhe vs. Gelände nach dem Start)
func _zauntest(_path: String) -> void:
	for k in 20:
		await get_tree().create_timer(1.0).timeout
	var Cs = load("res://scripts/castle.gd")
	var worst := 0.0; var wp := Vector3.ZERO
	for q in Cs.probe:
		var dd: float = q.y - h(q.x, q.z)
		if absf(dd) > absf(worst): worst = dd; wp = q
	print("ZAUN seed ", world_seed, " Stücke ", Cs.probe.size(), " größte Abweichung ", snappedf(worst, 0.01), " m bei ", wp, " pads ", pads.size())
	if _path != "x" and lake2:   # Bilder: Spieler am Ufer schaut zur Insel (Palisade der Nordmänner), Grafik „Hoch“
		set_quality(2)
		var q := Vector3(ISLE.x, 0, ISLE.y); var dirv := (Vector3(0, 0, 0) - q); dirv.y = 0; dirv = dirv.normalized()
		for dist in [90.0, 180.0]:
			var p: Vector3 = q + dirv * float(dist); p.y = h(p.x, p.z) + 1.0
			player.global_position = p; player.yaw = atan2(dirv.x, dirv.z)
			await get_tree().create_timer(4.0).timeout
			await _shot(_path + "_%d.png" % int(dist))
	get_tree().quit()

## Bilder für den Look: Spielerblick + Dorf von oben, morgens / mittags / abends
func _lookbild(path: String) -> void:
	await get_tree().create_timer(5.0).timeout
	var v: Vector3 = HUT_POS
	for pl in realm.places:
		if pl.get("t", "") == "v": v = pl["pos"]; break
	var d := (HUT_POS - v); d.y = 0; d = d.normalized() if d.length() > 1.0 else Vector3(0, 0, 1)
	for t in [0.3, 0.5, 0.7]:
		tod = t; _apply_tod(); await get_tree().create_timer(1.5).timeout
		player.yaw = PI * 0.25; await get_tree().create_timer(1.5).timeout
		await _shot(path + "_p%d.png" % int(t * 100))
		var a: Vector3 = v + d * 46.0; a.y = h(a.x, a.z) + 18.0
		await _ka(path + "_d%d.png" % int(t * 100), a, v + Vector3(0, 2, 0), 40.0, 55.0)
	get_tree().quit()

## Bilder: so sieht der Spieler die Welt direkt nach dem Start (vier Blickrichtungen)
func _spielstart(path: String) -> void:
	await get_tree().create_timer(6.0).timeout
	for k in 4:
		player.yaw = k * PI * 0.5; await get_tree().create_timer(2.5).timeout
		await _shot(path + "_%d.png" % k)
	if touch and touch.on:   # ☰-Raster offen
		touch.hub = true; await get_tree().create_timer(0.5).timeout; await _shot(path + "_hub.png")
	get_tree().quit()

## Bilder: Werkstätten mit eigener Ausstattung, Werke, Bienenstock, Burgtor/Mauer/Treppe
func _gebaeudebilder(path: String) -> void:
	await get_tree().create_timer(1.0).timeout
	tod = 0.4
	var base: Vector3 = HUT_POS + Vector3(-55, 0, -45); base.y = h(base.x, base.z)
	clear_area(base + Vector3(10, 0, -13), 36.0)
	apply_pad([base.x + 10.0, base.z - 13.0, 34.0, base.y, 8.0])
	var ids := [30, 31, 32, 33, 26]
	for i in ids.size(): build.add(ids[i], base + Vector3(i * 7.0, 0, 0), 0.0)
	var ids2 := [8, 46, 47, 48, 50]
	for i in ids2.size(): build.add(ids2[i], base + Vector3(i * 7.0, 0, -26), 0.0)
	var gq: Vector3 = base + Vector3(-14, 0, -12)
	var gt: Dictionary = build.add(11, gq, 0.0); build.gate_toggle(gt)
	for x in [-4.0, 4.0, 8.0]: build.add(10, gq + Vector3(x, 0, 0), 0.0)
	build.add(15, gq + Vector3(8, 0, 2.9), 0.0)
	player.global_position = base + Vector3(-8, 0, 30); player.global_position.y = h(player.global_position.x, player.global_position.z)
	await _ka(path + "_werkstatt.png", base + Vector3(14, 5.0, 14.0), base + Vector3(14, 1.5, 0.0), 14.0, 60.0)
	await _ka(path + "_werke.png", base + Vector3(14, 6.0, -12.0), base + Vector3(14, 1.5, -26.0), 14.0, 60.0)
	await _ka(path + "_burg.png", gq + Vector3(3, 5, 13), gq + Vector3(3, 2, 0), 14.0, 55.0)
	print("BILDER ENDE")
	get_tree().quit()

func _armytest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45; surv.hp = 9999.0
	var fs: Array = realm.places.filter(func(q): return q["t"] == "f" and not q.get("cap", false))
	for g in fs[0]["guards"]:
		if is_instance_valid(g): creatures.remove(g)
	fs[0]["guards"] = []
	realm._conquer(fs[0])
	surv.add("coin", 300, false); surv.add("ibar", 10, false)
	for i in 4: realm.recruit_soldier()
	print("ARMY angeworben %d / Platz %d, Münzen %d" % [realm.army_alive().size(), realm.army_cap(), surv.count("coin")])
	var p0: Vector3 = (fs[0]["pos"] as Vector3) + Vector3(0, 0, 40); p0.y = h(p0.x, p0.z) + 1.0
	player.global_position = p0; player.yaw = 0.0
	await get_tree().create_timer(3.0).timeout
	for u in realm.army: print("ARMY   ", u.state, " foe ", u.foe.kind if u.foe and is_instance_valid(u.foe) else "-", " hp ", u.hp, " pos ", u.position, " slot ", realm.army_slot(u), " ai ", u.spec.get("ai"))
	await get_tree().create_timer(9.0).timeout
	print("ARMY folgen: Abstände ", realm.army.map(func(u): return snappedf(u.position.distance_to(player.global_position), 0.1)))
	var wf = creatures.spawn("wolf", player.global_position + Vector3(6, 0, -6))
	await get_tree().create_timer(10.0).timeout
	print("ARMY Wolf lebt noch: ", is_instance_valid(wf) and wf.alive())
	realm.set_army_mode(1)
	player.global_position += Vector3(25, 0, 0)
	await get_tree().create_timer(4.0).timeout
	print("ARMY halten: Abstand zum Haltepunkt ", realm.army.map(func(u): return snappedf(u.position.distance_to(realm.army_hold), 0.1)))
	realm.set_army_mode(0)
	await get_tree().create_timer(6.0).timeout
	var sv: Dictionary = realm.save_state()
	print("ARMY save ar=", sv["ar"])
	player.yaw = PI; player.pitch = -0.35
	player.set_first_person(false)
	await get_tree().create_timer(1.0).timeout
	_shot(path + "_heer.png")
	# Zeitalter-Optik
	for t in research.TECH: research.done.append(String(t[3]))
	var q: Vector3 = player.global_position + Vector3(10, 0, -10); q.y = h(q.x, q.z); clear_area(q, 14.0)
	var hp: Dictionary = build.add(55, q, 0.0)
	tod = 0.9
	await get_tree().create_timer(2.5).timeout
	print("ARMY Zeitalter %d, Deko da: %s" % [research.era_unlocked(), str(hp["node"].get_node_or_null("Zeitalter") != null)])
	player.global_position = q + Vector3(-5, 1.5, 7); player.pitch = 0.05
	player.yaw = atan2(-(q.x - player.global_position.x), -(q.z - player.global_position.z))
	await get_tree().create_timer(1.0).timeout
	_shot(path + "_haus_nacht.png")
	print("ARMY Meldungen im Verlauf: %d, letzte: %s" % [msg_log.size(), msg_log[-1][1] if not msg_log.is_empty() else ""])
	get_tree().quit()


## Test eigener Feldzug: Heer marschiert allein (Spieler weit weg), rammt das Tor, erobert; dann Reichs-Angriff auf deine Burg
func _feldzugtest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45; surv.hp = 9999.0; realm._war_t = 1e9
	var fs: Array = realm.places.filter(func(q): return q["t"] == "f" and not q.get("cap", false))
	var home: Dictionary = fs[0]
	for g in home["guards"]:
		if is_instance_valid(g): creatures.remove(g)
	home["guards"] = []; realm._conquer(home)
	surv.add("coin", 600, false); surv.add("ibar", 20, false)
	for i in 10: realm.recruit_soldier()
	var tg: Dictionary = realm.campaign_targets()[0]
	if tg == home: tg = realm.campaign_targets()[1]
	print("FZ Heer %d, Ziel %s (%d m), Besatzung %d" % [realm.army_alive().size(), tg["nm"], int((tg["pos"] as Vector3).distance_to(home["pos"])), (tg["guards"] as Array).size()])
	for i in range((tg["guards"] as Array).size() - 4):   # Test: kleinere Besatzung, damit die Eroberung durchläuft
		var g = tg["guards"].pop_front()
		if is_instance_valid(g): creatures.remove(g)
	realm.start_campaign(tg)
	map.toggle(); await get_tree().create_timer(0.5).timeout; _shot(path + "_karte.png"); map.toggle()
	# für den Test: Heer schon 60 m vor dem Tor (der lange Marsch ist oben geprüft)
	var go: Vector3 = (tg["gate"] - tg["pos"]); go.y = 0; go = go.normalized()
	realm.pcamp["p"] = tg["gate"] + go * 60.0
	for u in realm.army:
		var sl: Vector3 = realm.army_slot(u); u.position = Vector3(sl.x, h(sl.x, sl.z), sl.z)
	Engine.time_scale = 4.0
	for i in 34:
		await get_tree().create_timer(5.0).timeout
		surv.hp = 9999.0
		var gd: int = (tg["guards"] as Array).filter(func(q): return is_instance_valid(q) and q.alive()).size()
		if i % 3 == 0: print("FZ   st=%.1f" % float(realm.pcamp.get("st", -1.0)))
		if i % 3 == 0: print("FZ t=%d Heer %d, Marschpunkt %d m vom Ziel, Tor HP %.0f, Besatzung %d, eigen=%s" % [(i + 1) * 20, realm.army_alive().size(), int((realm.pcamp.get("p", tg["pos"]) as Vector3).distance_to(tg["pos"])), float(tg.get("ghp", 0)), gd, str(tg["own"])])
		if not tg.get("gbroken", false) and float(tg.get("ghp", 100)) < 60.0 and not has_meta("s1"):
			set_meta("s1", 1); Engine.time_scale = 1.0
			var g: Vector3 = tg["gate"]; var out: Vector3 = (g - tg["pos"]).normalized()
			player.global_position = g + out * 16.0 + Vector3(4, 2, 0); player.yaw = atan2(out.x, out.z); player.pitch = -0.1
			await get_tree().create_timer(1.5).timeout; _shot(path + "_tor.png")
			player.global_position = home["pos"] + Vector3(0, 3, 30); Engine.time_scale = 4.0
		if realm.pcamp.is_empty(): break
	Engine.time_scale = 1.0
	for g in tg["guards"]:
		if is_instance_valid(g) and g.alive(): print("FZ   übrig: %s %s Abstand Mitte %.1f y %.1f (Boden %.1f) state %s ai %s" % [g.kind, g.position, g.position.distance_to(tg["pos"]), g.position.y, h(g.position.x, g.position.z), g.state, g.spec.get("ai")])
	print("FZ Ende: %s eigen=%s, Heer %d, Modus %d" % [tg["nm"], str(tg["own"]), realm.army_alive().size(), realm.army_mode])
	# Reichsangriff auf deine Burg (abstrakt, du bist weit weg)
	var k: int = 0
	var dfn: Array = realm.defenders_of(tg)
	tg["cq"] = -1e9
	realm._resolve(tg, k)
	print("FZ Reich greift %s an (Verteidiger %d): eigen danach=%s" % [tg["nm"], dfn.size(), str(tg["own"])])
	get_tree().quit()


## Test Werkstatt-Stufen + Dorf-Stockwerke
func _modtest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.82
	for t in research.TECH: research.done.append(String(t[3]))
	var q: Vector3 = HUT_POS + Vector3(18, 0, 10); q.y = h(q.x, q.z); clear_area(q, 8.0)
	var w: Dictionary = build.add(31, q, 0.0)
	var sp = settlers.spawn({"nm": "Wanda", "male": false, "rec": true}, q + Vector3(0, 0, 4)); sp.recruited = true; sp.set_job(11)
	var m0: float = settlers.work_mul(sp)
	for k in {"stone": 80, "wood": 40, "coin": 300, "ibar": 30, "coal": 20, "gbar": 2}: surv.add(k, 80, false)
	build.shop_menu(w); ui.close_window()
	for i in 4:
		w["store"]["lv"] = i + 1; build._shop_deco(w)
	print("MOD Stufe %d, Tempo %.2f → %.2f, Stimmung +%.0f" % [build.shop_lv(w), m0, settlers.work_mul(sp), build.shop_mood()])
	player.global_position = q + Vector3(-2, 1.5, 9); player.yaw = atan2(-(q.x - player.global_position.x), -(q.z - player.global_position.z)); player.pitch = 0.1
	player.set_first_person(true)
	await get_tree().create_timer(1.5).timeout
	_shot(path + "_werkstatt.png")
	# Dorf-Stockwerke
	var vs: Array = realm.places.filter(func(p): return p["t"] == "v")
	var v: Dictionary = vs[0]
	creatures.day = 40
	realm._village_era(v)
	await get_tree().process_frame
	print("MOD Dorf %s Stockwerke %d, Häuser %d" % [v["nm"], int(v.get("fl", 0)), (v.get("hl", []) as Array).size()])
	tod = 0.45
	var c: Vector3 = v["pos"]
	player.global_position = c + Vector3(0, 3, 0); player.yaw = 0.3; player.pitch = -0.05
	await get_tree().create_timer(1.5).timeout
	_shot(path + "_dorf.png")
	get_tree().quit()


## Test Gehege-Abteile, Nachwuchs, Jahreszeit; Anbau- und Kochplan
func _pentest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.42
	var q: Vector3 = HUT_POS + Vector3(16, 0, 12); q.y = h(q.x, q.z); clear_area(q, 7.0)
	var pen: Dictionary = build.add(20, q, 0.0)
	for k in ["a_schaf", "a_schaf", "a_huhn", "a_huhn", "a_huhn", "a_kuh", "a_pferd"]: surv.add(k, 1, false)
	for i in 8: farm.use(pen)
	pen["store"]["feed"] = 6
	print("PEN Tiere %s, Arten %s" % [pen["store"]["an"], farm.species(pen["store"]["an"])])
	pen["store"]["br"] = 0.5
	farm._tick(pen, 1.0); farm._sync(pen, farm._key(pen))
	print("PEN nach Nachwuchs: %d Tiere" % (pen["store"]["an"] as Array).size())
	await get_tree().create_timer(4.0).timeout
	var bad := 0
	for n in farm.vis[farm._key(pen)]:
		var o: Vector3 = n.get_meta("off"); var sec: Array = farm._section(pen, n.get_meta("kind"))
		if o.x < sec[0] - 0.2 or o.x > sec[1] + 0.2 or o.z < sec[2] - 0.2 or o.z > sec[3] + 0.2: bad += 1
	print("PEN Tiere außerhalb ihres Abteils: %d" % bad)
	# Pläne
	settlers.fpl = "carrot"; settlers.cpl = "soup"
	for k in {"carrot": 6, "potato": 6, "wheat": 5, "meat": 4}: surv.add(k, 6, false)
	var f: Dictionary = build.add(3, q + Vector3(-14, 0, 0), 0.0)
	var fa = settlers.spawn({"nm": "Berta", "male": false, "rec": true}, q + Vector3(-12, 0, 2)); fa.recruited = true; fa.set_job(3)
	var ck = settlers.spawn({"nm": "Kuno", "male": true, "rec": true}, q + Vector3(-6, 0, 2)); ck.recruited = true; ck.set_job(4)
	print("PEN Koch wählt: %s" % settlers.cook_pick())
	Engine.time_scale = 3.0
	await get_tree().create_timer(15.0).timeout
	Engine.time_scale = 1.0
	print("PEN Feld gesät: '%s' · Suppe im Lager: %d · Fleisch noch %d" % [f["store"].get("c", ""), int(settlers.stock().get("soup", 0)), int(settlers.stock().get("meat", 0))])
	player.global_position = q + Vector3(0, 2.5, 10); player.yaw = 0.0; player.pitch = -0.35
	await get_tree().create_timer(1.0).timeout
	_shot(path + "_gehege.png")
	ui.tab = 3
	if not ui.open: ui.toggle()
	else: ui._fill_panel()
	await get_tree().create_timer(0.6).timeout
	_shot(path + "_plan.png")
	get_tree().quit()


## Bildtest Katapult-Animation (Spannen, Wurf) auf freier Fläche
func _cattest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45
	var q: Vector3 = HUT_POS + Vector3(20, 0, 14); q.y = h(q.x, q.z); clear_area(q, 14.0)
	var n: Node3D = siegeworks.catapult_model(); add_child(n); n.global_position = q; n.rotation.y = PI / 2
	player.set_first_person(false)
	clear_veg_rect(q, 0.0, 10.0, 10.0)
	player.set_first_person(true)
	player.global_position = q + Vector3(7.0, 3.5, 7.0); player.yaw = PI * 0.25; player.pitch = -0.28
	await get_tree().create_timer(1.0).timeout
	_shot(path + "_ruhe.png")
	siegeworks._wind(n)
	await get_tree().create_timer(3.1).timeout
	_shot(path + "_gespannt.png")
	siegeworks._throw(n, q + Vector3(-40, 0, 0), {}, false)
	await get_tree().create_timer(0.5).timeout
	_shot(path + "_wurf.png")
	get_tree().quit()


## Speicher messen (für die Kartengröße aufs iPad)
func _memtest() -> void:
	await get_tree().create_timer(4.0).timeout
	var mi := 0
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false): mi += 1
	var mm := 0
	for n in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false): mm += (n as MultiMeshInstance3D).multimesh.instance_count
	print("MEM Welt %d m: RAM %.0f MB, Video %.0f MB, Texturen %.0f MB, Puffer %.0f MB, Objekte %d, MeshInstanzen %d, Pflanzen-Instanzen %d, Draw-Calls %d" % [int(SIZE),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
		int(Performance.get_monitor(Performance.OBJECT_COUNT)), mi, mm, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	var cnt := {}
	for n in get_tree().root.find_children("*", "", true, false):
		var c := n.get_class(); cnt[c] = int(cnt.get(c, 0)) + 1
	var ks := cnt.keys(); ks.sort_custom(func(a, b): return cnt[a] > cnt[b])
	print("MEM Knoten: ", ks.slice(0, 8).map(func(k): return "%s %d" % [k, cnt[k]]))
	print("MEM Bäume %d, Hindernisse %d, veg %d, Gelände-Kacheln %d" % [trees.size(), obstacles.size(), veg.size(), terrain_tiles.size()])
	get_tree().quit()


## Optik-Rundgang: Bilder von allem, was billig aussehen könnte
## Wetter: Regen draußen, Gewitter mit Blitz, drinnen trocken + dumpf, Winter ohne Regen
func _weathertest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.45; surv.hp = 9999.0; realm._war_t = 1e9
	var q: Vector3 = HUT_POS + Vector3(22, 0, 16); q.y = h(q.x, q.z); clear_area(q, 9.0)
	build.add(55, q, 0.0)
	player.set_first_person(false)
	player.global_position = q + Vector3(-4, 1.2, 9); player.yaw = atan2(-(q.x - player.global_position.x), -(q.z - player.global_position.z))
	weather.forced = 2
	await get_tree().create_timer(3.0).timeout
	_shot(path + "_regen.png")
	print("WX regen state=%d wet=%.2f indoors=%s vol=%.1f lp=%.0f grow=%.2f hud=%s" % [weather.state, weather.wet, weather.indoors, weather._rain_snd.volume_db, weather._lp.cutoff_hz, seasons.grow_factor(), hud_chip["day"][1].text])
	weather.forced = 3; weather._bolt_t = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	weather.flash = 1.0; await get_tree().process_frame
	print("WX blitz flash=%.2f bright=%.2f" % [weather.flash, env.adjustment_brightness])
	_shot(path + "_blitz.png")
	await get_tree().create_timer(2.5).timeout
	_shot(path + "_gewitter.png")
	player.set_first_person(true)
	player.global_position = q + Vector3(0.6, 0.3, 1.6); player.yaw = 0.0; player.pitch = -0.1
	await get_tree().create_timer(3.0).timeout
	_shot(path + "_drinnen.png")
	print("WX drinnen indoors=%s rain_visible=%s lp=%.0f vol=%.1f" % [weather.indoors, weather.rain.visible, weather._lp.cutoff_hz, weather._rain_snd.volume_db])
	weather.forced = 4; player.set_first_person(false); player.global_position = q + Vector3(-4, 1.2, 9)
	await get_tree().create_timer(2.0).timeout
	_shot(path + "_nebel.png")
	seasons.forced = 3; weather.forced = 2
	await get_tree().create_timer(2.0).timeout
	seasons._last = -1; weather.forced = 1
	await get_tree().create_timer(1.0).timeout
	player.global_position = q + Vector3(-4, 4.0, 11); player.pitch = -0.25
	await get_tree().create_timer(2.0).timeout
	_shot(path + "_winter.png")
	print("WX winter state=%d raining=%s snow=%.2f overlay=%s" % [weather.state, weather.raining(), seasons.snow, str(get_tree().get_nodes_in_group("dach").size())])
	get_tree().quit()

## Spaten: 10 Mal hintereinander am Hang ebnen → eine glatte, ebene Fläche (keine Stufen/Buckel)
## Dorf am Hang: drei Häuser nebeneinander → gleiche Höhe, sanfte Böschungen statt Stufen
func _ebenetest(path: String) -> void:
	await get_tree().create_timer(1.0).timeout
	tod = 0.42
	var ok := func(c: bool, t: String): print(("EBENE OK   " if c else "EBENE FEHL ") + t)
	# Hang suchen: 30 m Strecke mit 2–5 m Höhenunterschied, trocken
	var a := Vector3.ZERO; var dir := Vector3(1, 0, 0)
	for k in 4000:
		var x := randf_range(-SIZE * 0.35, SIZE * 0.35); var z := randf_range(-SIZE * 0.35, SIZE * 0.35); var dv := Vector3(cos(k), 0, sin(k))
		var h0 := h(x, z); var h1 := h(x + dv.x * 24.0, z + dv.z * 24.0)
		if absf(h1 - h0) > 1.5 and absf(h1 - h0) < 3.5 and minf(h0, h1) > WATER_H + 1.0 and realm.places.all(func(pl): return (pl["pos"] as Vector3).distance_to(Vector3(x, 0, z)) > 60.0): a = Vector3(x, h0, z); dir = dv; break
	ok.call(a != Vector3.ZERO, "Hang gefunden (%.1f m Gefälle auf 24 m)" % absf(h(a.x + dir.x * 24.0, a.z + dir.z * 24.0) - a.y))
	var nat: Array = []
	for i in 3: var q: Vector3 = a + dir * (i * 9.5); nat.append(h(q.x, q.z))
	var steep := func() -> float:   # steilste Stelle rund um das Dorf (Höhenänderung pro Meter)
		var w := 0.0
		for k in 60:
			var c: Vector3 = a + dir * 9.5; var ang := k * TAU / 60.0
			for rr in range(4, 24):
				var p0 := c + Vector3(cos(ang), 0, sin(ang)) * rr; var p1 := c + Vector3(cos(ang), 0, sin(ang)) * (rr + 1)
				w = maxf(w, absf(h(p1.x, p1.z) - h(p0.x, p0.z)))
		return w
	var before: float = steep.call()
	var ys: Array = []
	var ids := [54, 3, 21]   # Haus, Feld, Mühle: alles mit Grundfläche ebnet den Boden
	for i in 3:
		var q: Vector3 = a + dir * (i * 9.5); q.y = h(q.x, q.z)
		build.ghost_id = ids[i]; build.ghost = Node3D.new(); build.ghost.position = q
		if build.levels(ids[i]): build._level_site(ids[i], q, atan2(dir.x, dir.z))
		var np: Dictionary = build.add(ids[i], build.ghost.position, atan2(dir.x, dir.z))
		build.ghost.free(); build.ghost = null
		ys.append(h(q.x, q.z))
	print("EBENE Natur ", nat.map(func(v): return snappedf(v, 0.1)), " Häuser ", ys.map(func(v): return snappedf(v, 0.1)))
	ok.call(absf(ys[0] - ys[1]) < 0.15 and absf(ys[1] - ys[2]) < 0.15, "Haus, Feld und Mühle auf einer Höhe (%.2f / %.2f / %.2f)" % [ys[0], ys[1], ys[2]])
	var worst: float = steep.call()
	ok.call(worst < maxf(0.75, before + 0.3), "keine Stufen: steilste Böschung %.2f m/m (Natur vorher %.2f)" % [worst, before])
	var mid: Vector3 = a + dir * 9.5; mid.y = h(mid.x, mid.z)
	var sd: Vector3 = dir.cross(Vector3.UP)
	player.global_position = mid + sd * 40.0; player.global_position.y = h(player.global_position.x, player.global_position.z)
	clear_area(mid, 22.0)   # nur fürs Bild: Bäume weg, damit man den Boden sieht
	await _ka(path + "_dorf.png", mid + sd * 22.0 + Vector3(0, 14.0, 0), mid + Vector3(0, 1.0, 0), 26.0, 55.0)
	await _ka(path + "_dorf2.png", mid - dir * 26.0 + sd * 6.0 + Vector3(0, 8.0, 0), mid + Vector3(0, 1.0, 0), 28.0, 55.0)
	print("EBENE ENDE")
	get_tree().quit()

func _spadetest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	surv.give_tool("spade")
	var best := Vector3.ZERO; var bs := 0.0
	for i in 400:   # steilen, freien Hang suchen
		var q := Vector3(randf_range(-120, 120), 0, randf_range(-120, 120))
		if not walkable(q) or in_lake(q, 10.0): continue
		var sl := absf(h(q.x + 3, q.z) - h(q.x - 3, q.z)) / 6.0
		if sl > bs and sl < 0.5: bs = sl; best = q
	var dirx := signf(h(best.x + 3, best.z) - h(best.x - 3, best.z))
	player.global_position = Vector3(best.x, h(best.x, best.z) + 0.5, best.z)
	player.yaw = atan2(dirx, 0.0) if dirx != 0.0 else 0.0
	player.yaw = -PI / 2 if dirx > 0 else PI / 2   # bergauf schauen (vorne = −sin(yaw), −cos(yaw))
	await get_tree().create_timer(0.5).timeout
	await _look_shot(path + "_vorher.png", best + Vector3(-8 * dirx, h(best.x, best.z) + 5, 9), best + Vector3(4 * dirx, h(best.x, best.z), 0))
	var hs := []
	for k in 10:
		level_ground()
		var fwd := Vector3(-sin(player.yaw), 0, -cos(player.yaw))
		player.global_position += fwd * 1.6; player.global_position.y = h(player.global_position.x, player.global_position.z) + 0.3
		await get_tree().process_frame
	for k in 25:
		var x: float = best.x + dirx * k * 0.75
		hs.append(snappedf(h(x, best.z), 0.01))
	var mx := 0.0
	for k in hs.size() - 1: mx = maxf(mx, absf(hs[k + 1] - hs[k]) / 0.75)
	print("SPADE hang=%.2f höhen=%s max-steigung=%.2f pads=%d" % [bs, str(hs), mx, pads.size()])
	await _look_shot(path + "_nachher.png", best + Vector3(-8 * dirx, h(best.x, best.z) + 5, 9), best + Vector3(4 * dirx, h(best.x, best.z), 0))
	get_tree().quit()

## Siedler je Beruf mit dem Werkzeug, das sie im Spiel tragen: in Ruhe und in ihrer Arbeits-Animation
func _settlertest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.45; weather.forced = 0
	for n in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false): n.visible = false
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	var base: Vector3 = player.global_position + Vector3(0, 0, -8)
	player.global_position += Vector3(0, 0, 30)
	var WORK := {1: "TreeChopping", 2: "TreeChopping", 3: "Farm_Harvest", 5: "Sword_Attack", 6: "Bow_Draw", 9: "Fixing_Kneeling", 14: "Interact"}
	var i := 0
	for j in WORK:
		var at := base + Vector3((i - 3) * 3.0, 0, 0); at.y = h(at.x, at.z); i += 1
		var st = settlers.spawn({"nm": "Test%d" % j, "male": i % 2 == 0}, at)
		st.recruited = true; st.tk = String(settlers.NEED.get(j, "")); st.tl = 1.0; st.set_job(j)
		st.set_physics_process(false); st.set_process(false)   # Test: Figur bleibt stehen, Animation läuft
		st._show_tool(st._hand_tool()); st.yaw = 0.5; st.rotation.y = 0.5
		await get_tree().create_timer(0.5).timeout
		var shoot := func(f: int):
			var mp: Vector3 = (st.model as Node3D).global_position
			var mb: Basis = (st.model as Node3D).global_transform.basis.orthonormalized()
			await _shot_cam("%s_%d_%d.png" % [path, j, f], mp + mb * Vector3(1.0, 1.35, 1.9), mp + Vector3(0, 0.9, 0))
		await shoot.call(0)
		st.model.cur = ""; st.model.play(WORK[j], 0.05)
		for f in 2:
			await get_tree().create_timer(0.3).timeout
			await shoot.call(f + 1)
		settlers.list.erase(st); st.queue_free()
	get_tree().quit()

## 3.17 Griff-Prüfung: Mensch, Skelett, Goblin halten denselben Gegenstand – in Ruhe und mitten in der Aktion
func _holdtest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.45; weather.forced = 0
	var W := load("res://scripts/weapons.gd")
	var items: Array = Array(OS.get_environment("HOLDK").split(",")) if OS.get_environment("HOLDK") != "" else ["sword", "gsword", "bsword", "knife", "spear", "club", "mace", "baxe", "axe", "pick", "torch", "bow", "musket", "ham", "whammer", "spade", "rod", "xbow", "rifle", "repeat", "sword2", "sword3", "wsword", "hoe"]
	var base: Vector3 = player.global_position + Vector3(0, 0, -8)
	player.global_position += Vector3(0, 0, 30)
	for n in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false): n.visible = false   # Gras/Blumen verdecken sonst die Hände
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	for k in items:
		var figs := []
		for j in 3:
			var o: Dictionary = load("res://scripts/outfits.gd").role("wache", {"male": true}) if j == 0 else {"pk": ["", "Skeleton", "Basic_Goblin"][j], "sc": 1.0}
			var m: Node3D = Character.make(o); add_child(m)
			var at := base + Vector3((j - 1) * 4.5, 0, 0); at.y = h(at.x, at.z)
			m.global_position = at; m.rotation.y = 0.5
			animlod.register(m.anim, m)
			var ba := BoneAttachment3D.new(); ba.bone_name = "hand_r"; ba.name = "BA"; m.skel.add_child(ba)
			var it: Node3D
			match k:
				"axe": it = load("res://scripts/axe.gd").make()
				"pick": it = load("res://scripts/axe.gd").make_pick()
				"torch": it = player._torch()
				"bow": it = player._bow()
				"musket", "rifle", "repeat": it = player._gun(k)
				"xbow": it = player._xbow()
				"rod": it = player._rod()
				_: it = W.make(k)
			ba.add_child(W.hold(it, k))
			if OS.get_environment("HOLDSH") != "":   # Schild am linken Unterarm wie creature._build_model
				var bl := BoneAttachment3D.new(); bl.bone_name = "lowerarm_l"; m.skel.add_child(bl)
				bl.add_child(W.strap(W.shield(["kite", "round", "kite"][j], W.SHIELD_COLS[j])))
			figs.append(m)
		await get_tree().create_timer(0.5).timeout
		var an: String = {"axe": "TreeChopping", "pick": "TreeChopping", "bow": "Bow_Draw", "musket": "Pistol_Shoot", "rifle": "Pistol_Shoot", "repeat": "Pistol_Shoot", "xbow": "Pistol_Shoot", "torch": "Idle", "rod": "Interact", "spade": "Farm_Harvest", "hoe": "Farm_Harvest", "ham": "Fixing_Kneeling"}.get(k, "Sword_Attack")
		# Nahaufnahme je Figur (Hand groß genug zum Beurteilen): Ruhe, dann drei Phasen der Aktion
		for f in 4:
			if f == 1:
				for m in figs: m.cur = ""; m.play(an, 0.05)
			if f > 0: await get_tree().create_timer(0.22).timeout
			for j in 3:
				var fm: Node3D = figs[j]
				var hp: Vector3 = (fm.skel.get_node("BA") as Node3D).global_position if fm.skel.has_node("BA") else fm.global_position + Vector3(0, 1.0, 0)
				await _shot_cam("%s_%s_%d_%d.png" % [path, k, j, f], fm.global_position + fm.global_transform.basis.orthonormalized() * Vector3(1.0, 1.35, 1.7), hp)
		for m in figs: m.queue_free()
	if OS.get_environment("HOLDSH") != "":   # Spieler mit Eisenschild, von vorn-links und von hinten
		player.global_position = base; player.set_first_person(false); surv.tools["shield2"] = 100.0
		player.set_tool("sword"); player.yaw = 0.0
		await get_tree().create_timer(0.6).timeout
		var pp: Vector3 = player.global_position + Vector3(0, 1.1, 0)
		await _shot_cam(path + "_spieler_vorn.png", pp + Vector3(-1.2, 0.2, -2.0), pp)
		await _shot_cam(path + "_spieler_seite.png", pp + Vector3(-2.2, 0.2, 0.3), pp)
		_shot(path + "_spieler_kamera.png")
	get_tree().quit()

## 3.16 Kamera von hinten: draußen, Haus hinter der Figur (ausblenden), im Haus (nah, unter der Decke), Verlassen, Burg
func _camtest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.45; surv.hp = 99999.0; realm._war_t = 1e9; weather.forced = 0
	player.set_first_person(false)
	var info := func(tag: String): print("CAM %s indoor=%s d=%.2f room=%.2f ceil=%.1f faded=%d" % [tag, player._indoor, player._cd, player._room_d, player._ceil - player.global_position.y if player._ceil < 1e8 else -1.0, player._faded.size()])
	await get_tree().create_timer(1.5).timeout
	_shot(path + "_1_draussen.png"); info.call("draussen")
	var hn: Node3D = null; var bd := 1e9
	var vil: Array = realm.places.filter(func(q): return q["t"] == "v")
	for n in get_tree().get_nodes_in_group("dach"):
		if n.get_script() != load("res://scripts/house.gd"): continue
		var d := 1e9
		for v in vil: d = minf(d, (n as Node3D).global_position.distance_to(v["pos"]))
		if d < bd: bd = d; hn = n
	var hv: Vector3 = hn.get_meta("half"); var hb: Basis = hn.global_transform.basis.orthonormalized()
	var fz: Vector3 = hb.z
	# vor der Tür, mit dem Rücken zum Haus: das Haus steht zwischen Kamera und Figur
	var p1: Vector3 = hn.global_position + fz * (hv.z + 1.6); p1.y = h(p1.x, p1.z) + 0.2
	player.global_position = p1; player.velocity = Vector3.ZERO
	player.yaw = atan2(-fz.x, -fz.z); player.pitch = -0.15
	await get_tree().create_timer(2.0).timeout
	_shot(path + "_2_haus_hinter.png"); info.call("haus_hinter")
	var rot := Basis(Vector3.UP, player.yaw) * Basis(Vector3.RIGHT, player.pitch)
	var pv: Vector3 = player.global_position + Basis(Vector3.UP, player.yaw) * Vector3(0.45, 1.62, 0)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pv, pv + rot * Vector3(0, 0, 3.6), 1, [player.get_rid()]))
	print("CAM hit ", hit.get("collider"), " ", (hit["collider"] as Node).get_path() if hit else "", " house=", hn.get_path())
	# ins Haus: Mitte, Blick zur Tür
	var p2: Vector3 = hn.global_position + fz * (hv.z - 1.0) - hb.x * (hv.x - 1.0); p2.y = hn.global_position.y + 0.3   # gleich hinter der Tür
	player.global_position = p2; player.velocity = Vector3.ZERO; player.yaw = atan2(fz.x, fz.z)
	await get_tree().create_timer(2.0).timeout
	_shot(path + "_3_im_haus.png"); info.call("im_haus")
	player.yaw = atan2(-fz.x, -fz.z)
	await get_tree().create_timer(1.5).timeout
	_shot(path + "_4_im_haus_rueck.png"); info.call("im_haus_rueck")
	# hinaus: Figur steht draußen, Kamera fährt weich zurück
	var p3: Vector3 = hn.global_position + fz * (hv.z + 4.0); p3.y = h(p3.x, p3.z) + 0.2
	player.global_position = p3; player.yaw = atan2(-fz.x, -fz.z)
	for i in 4:
		await get_tree().create_timer(0.25).timeout
		_shot("%s_5_raus_%d.png" % [path, i]); info.call("raus%d" % i)
	# Burghof
	for pl in realm.places:
		if pl["t"] != "f": continue
		var c: Vector3 = pl["pos"]; player.global_position = Vector3(c.x, h(c.x, c.z) + 0.5, c.z)
		await get_tree().create_timer(2.5).timeout
		_shot(path + "_6_burg.png"); info.call("burg")
		break
	get_tree().quit()

## Prüfbilder: Mauerschütze (Ruhe + Schuss) und Kämpfer mit Waffen (Ruhe + Angriff), je aus der Nähe
func _npcshot(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.45; surv.hp = 99999.0; realm._war_t = 1e9; weather.forced = 0
	# Mauerschütze: Ruhe, Zielen, Pfeil ab der Bogenhand
	for pl in realm.places:
		var ars: Array = pl.get("archers", []).filter(func(q): return is_instance_valid(q))
		if ars.is_empty(): continue
		var a = ars[0]; var o := Vector3(sin(float(a.yaw)), 0, cos(float(a.yaw)))
		player.global_position = a.position + o * 30.0; player.global_position.y = h(player.global_position.x, player.global_position.z) + 0.5
		await get_tree().create_timer(1.0).timeout
		var cpos: Vector3 = a.global_position - o * 1.6 + o.cross(Vector3.UP) * 1.6 + Vector3(0, 1.6, 0)
		await _shot_cam(path + "_wall0.png", cpos, a.global_position + Vector3(0, 1.1, 0))
		a.aim_t = 99.0
		await get_tree().create_timer(0.6).timeout
		await _shot_cam(path + "_wall1.png", cpos, a.global_position + Vector3(0, 1.1, 0))
		realm._arrow_at(realm._bow_hand(a), a.global_position + o * 20.0, false)
		await get_tree().create_timer(0.05).timeout
		await _shot_cam(path + "_wall2.png", cpos, a.global_position + Vector3(0, 1.1, 0))
		break
	# alle Kämpfer-Arten: Ruhe + Angriff, Kamera folgt der Figur
	player.global_position = settlers.base() + Vector3(8, 0, 8); player.global_position.y = h(player.global_position.x, player.global_position.z) + 0.3
	for n in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false): n.visible = false
	await get_tree().create_timer(1.0).timeout
	var pp: Vector3 = player.global_position + Vector3(0, 0, -7)
	var kinds: Array = Array(OS.get_environment("NPCK").split(",")) if OS.get_environment("NPCK") != "" else ["bandit", "soldat", "ritter", "untoter", "goblin", "kraehe", "herzog", "lich", "berittener", "turnierritter", "verbuendeter", "nordmann", "jarl", "soeldner"]
	for k in kinds:
		var c = creatures.spawn(k, Vector3(pp.x, h(pp.x, pp.z), pp.z), {"ai": "none", "flee_r": 0.0})
		c.yaw = 0.0
		await get_tree().create_timer(0.8).timeout
		var sc: float = float(c.spec.get("height", 1.8)) / 1.8
		var shoot := func(f: int):
			var tg: Vector3 = c.global_position + Vector3(0, 1.0 * sc, 0)
			await _shot_cam("%s_%s_%d.png" % [path, k, f], tg + Vector3(1.6, 0.45, 2.9) * sc, tg - Vector3(0, 0.1, 0) * sc)
		await shoot.call(0)
		creatures.set_process(false)   # Test: Verwaltung würde sofort wieder „idle“ setzen
		c._play("attack", 0.05, 1.0, true)
		for f in 2:
			await get_tree().create_timer(0.3).timeout
			await shoot.call(f + 1)
		creatures.set_process(true); creatures.remove(c)
	get_tree().quit()

func _dumpchar() -> void:
	await get_tree().create_timer(1.0).timeout
	var sk: Skeleton3D = player.model.skel
	var names := []
	for i in sk.get_bone_count(): names.append("%d:%s<%d" % [i, sk.get_bone_name(i), sk.get_bone_parent(i)])
	print("BONES ", " ".join(names))
	print("ANIMS ", " ".join(player.model.anim.get_animation_list()))
	print("MODEL scale ", player.model.scale, " skel xf ", sk.transform, " skel global scale ", sk.global_transform.basis.get_scale())
	player.set_first_person(true)
	await get_tree().create_timer(0.5).timeout
	for t in OS.get_environment("VMT").split(",") if OS.get_environment("VMT") != "" else ["hand", "axe", "pick", "sword", "bow", "torch", "musket", "spear"]:
		player.set_tool(t); player.set_first_person(true)
		await get_tree().create_timer(0.6).timeout
		_shot("/tmp/ev/vm_%s.png" % t)
		if OS.get_environment("VMSWING") != "":
			var wp: Array = player.WPN.get(t, player.WPN["hand"])
			player.atk_k = t if player.WPN.has(t) else "hand"; player.atk_w = wp; player.atk_t = 0.0; player.atk_hit = false
			player.model.cur = ""; player.model.play(String(wp[2]), 0.08, float(wp[5]))
			for i in 8:
				await get_tree().create_timer(0.1).timeout
				_shot("/tmp/ev/sw_%s_%d.png" % [t, i])
			await get_tree().create_timer(0.8).timeout
		player.set_first_person(false)
		var cp: Vector3 = player.global_position + Vector3(0, 1.1, 0)
		var hb: Node3D = player.model.skel.get_node("Hand")
		await _look_shot("/tmp/ev/tp_%s.png" % t, hb.global_position + (cam.global_position - cp).normalized() * 0.0 + Vector3(0.9, 0.3, 0.9), hb.global_position)
	get_tree().quit()

## Testbild aus einer freien Kamera (Spieler bleibt, wo er ist)
## Sofortbild aus freier Kamera (ohne Wartezeit, für Animationsphasen)
## Prototyp Startgebiet-Wahl v2: Flugmodus (weite Sicht, wenig Nebel, Wald überall sichtbar), Morgenlicht,
## Flughöhe 35–45 m mit schrägem Blick, Schilder, Anzeige des Gebiets, Landung an einem sicheren Platz.
var flying := false
func fly_mode(on: bool) -> void:
	flying = on
	if on:
		for v in veg: (v[0] as GeometryInstance3D).visibility_range_end = (v[1] if v[1] > 0.0 else 110.0) * 1.7   # weiter als im Spiel, aber nicht unbegrenzt (Leistung)
		if realm: realm.set_view(380.0)
		env.volumetric_fog_enabled = false   # Nebel stellt weather.apply ein (flying)
		if cam: cam.far = 1500.0
	else: set_quality(quality)

## sicherer Startplatz in einem Gebiet: flach, trocken, Abstand zu Siedlungen, Burgen und Banditen
func region_spot(a: float) -> Vector3:
	var rng := RandomNumberGenerator.new(); rng.seed = world_seed * 13 + int(a * 100.0)
	var c := Vector3(cos(a), 0, sin(a)) * SIZE * 0.33
	for k in 600:
		var p := c + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 55.0
		var y := h(p.x, p.z)
		if y < WATER_H + 1.2 or in_lake(p, 8.0): continue
		if Vector2(h(p.x + 2, p.z) - h(p.x - 2, p.z), h(p.x, p.z + 2) - h(p.x, p.z - 2)).length() * 0.25 > 0.12: continue
		if realm.places.any(func(q): return Vector2(q["pos"].x, q["pos"].z).distance_to(Vector2(p.x, p.z)) < 45.0): continue
		if creatures.camps.any(func(q): return Vector2(q["pos"].x, q["pos"].z).distance_to(Vector2(p.x, p.z)) < 45.0): continue
		return Vector3(p.x, y, p.z)
	return Vector3(c.x, h(c.x, c.z), c.z)

## Gefahr eines Startplatzes: Abstand zur nächsten Burg / zum nächsten Banditenlager (kleiner = gefährlicher)
func region_danger(p: Vector3) -> float:
	var fort := 1e9
	for q in realm.places:
		if q["t"] == "f": fort = minf(fort, Vector2(q["pos"].x, q["pos"].z).distance_to(Vector2(p.x, p.z)))
	for q in creatures.camps: fort = minf(fort, Vector2(q["pos"].x, q["pos"].z).distance_to(Vector2(p.x, p.z)) + 20.0)
	return fort

## rank: Platz dieses Gebiets unter allen 8, sortiert von gefährlich (0) nach sicher (7) → 3 schwer, 2 mittel, 3 leicht
func region_info(p: Vector3, rank := -1) -> Array:   # [Schwierigkeit, Umgebung] – bewusst ohne Ortsnamen
	var fort := 1e9; var nv := 0; var nf := 0
	for q in realm.places:
		var d: float = Vector2(q["pos"].x, q["pos"].z).distance_to(Vector2(p.x, p.z))
		if q["t"] == "f":
			fort = minf(fort, d)
			if d < 170.0: nf += 1
		elif d < 150.0: nv += 1
	for q in creatures.camps: fort = minf(fort, Vector2(q["pos"].x, q["pos"].z).distance_to(Vector2(p.x, p.z)) + 20.0)
	var parts: Array = []
	if in_lake(p, 40.0): parts.append(tr("Wasser in der Nähe"))
	if Biome.an: parts.push_front(tr(Biome.NM[Biome.bei(p)]))
	parts.append(tr("Dörfer in der Nähe: %d") % nv)
	if nf > 0: parts.append(tr("Burgen in der Nähe: %d") % nf)
	var lvl := ("SCHWER" if fort < 110.0 else ("MITTEL" if fort < 170.0 else "LEICHT")) if rank < 0 else ("SCHWER" if rank <= 2 else ("MITTEL" if rank <= 4 else "LEICHT"))
	return [lvl, "  ·  ".join(parts)]

func _flytest() -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.30; weather.forced = 0
	if OS.get_environment("FLYQ") != "": set_quality(int(OS.get_environment("FLYQ")))   # Aufnahme auf CPU-Grafik: niedrigere Stufe
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	fly_mode(true)
	var c := Camera3D.new(); add_child(c); c.fov = 55.0; c.far = 1500.0; c.current = true
	var UT = load("res://scripts/ui_theme.gd")
	for q in realm.places:   # Schilder: Burg rot, Dorf gold; klein, mit Kontur
		var l := Label3D.new(); l.text = str(q["nm"]); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font = UT.font_title(); l.no_depth_test = true; l.font_size = 48; l.outline_size = 14; l.pixel_size = 0.05; l.fixed_size = false
		l.modulate = Color(1.0, 0.5, 0.4) if q["t"] == "f" else Color(0.86, 0.9, 0.97); l.outline_modulate = Color(0.03, 0.05, 0.1)
		add_child(l); l.global_position = q["pos"] + Vector3(0, 16, 0)
	# Anzeige unten links: Gebiet, Schwierigkeit, Nachbarn
	var hud := CanvasLayer.new(); hud.layer = 90; add_child(hud)
	var box := VBoxContainer.new(); box.position = Vector2(48, 470); hud.add_child(box)
	var t1: Label = UT.title_label("", 40, UT.TEXT); var t2 := Label.new(); var t3 := Label.new()
	for l in [t2, t3]: l.add_theme_font_override("font", UT.font_bold()); l.add_theme_font_size_override("font_size", 18); l.add_theme_constant_override("outline_size", 6); l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	t2.add_theme_color_override("font_color", UT.GOLD); t3.add_theme_color_override("font_color", Color(0.92, 0.88, 0.8))
	for l in [t1, t2, t3]: box.add_child(l)
	box.modulate.a = 0.0
	var at := Vector3.ZERO
	var fly := func(to: Vector3, look: Vector3, dur: float, arc: float):
		var a0 := c.global_position; var l0 := at
		var mid := (a0 + to) * 0.5 + Vector3(0, arc, 0)
		var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_method(func(t: float):
			c.global_position = a0.lerp(mid, t).lerp(mid.lerp(to, t), t); at = l0.lerp(look, t); c.look_at(at), 0.0, 1.0, dur)
		await tw.finished
	var show := func(name: String, p: Vector3):
		var inf := region_info(p)
		t1.text = name; t2.text = inf[0]; t3.text = "Nachbarn: " + inf[1]
		var tw := create_tween(); tw.tween_property(box, "modulate:a", 1.0, 0.6)
	var hide := func(): var tw := create_tween(); tw.tween_property(box, "modulate:a", 0.0, 0.4)
	# Eröffnung: vom Ufer über den See ins Tal
	c.global_position = Vector3(-SIZE * 0.42, 70, SIZE * 0.42); at = Vector3(0, 0, 0); c.look_at(at)
	await get_tree().create_timer(2.5).timeout   # Sicht laden
	print("FLY START ", Engine.get_frames_drawn())
	await fly.call(Vector3(-SIZE * 0.2, 60, SIZE * 0.25), Vector3(SIZE * 0.1, 0, -SIZE * 0.05), 4.0, 0.0)
	print("FLY a")
	var stops := [[PI * 0.5, "SÜD"], [0.0, "OST"]]
	var land := Vector3.ZERO
	for st in stops:
		var p := region_spot(st[0]); print("FLY spot ", p)
		var out := Vector3(p.x, 0, p.z).normalized()
		hide.call()
		await fly.call(p + out * 48.0 + out.cross(Vector3.UP) * 18.0 + Vector3(0, 32, 0), p + Vector3(0, 4, 0), 4.0, 25.0)
		show.call(st[1], p)
		await fly.call(c.global_position + out.cross(Vector3.UP) * 14.0 - out * 6.0, p + Vector3(0, 4, 0), 2.6, 0.0)   # langsames Schweben
		land = p
	hide.call()
	player.global_position = land + Vector3(0, 0.3, 0); player.yaw = 0.0; player.model_yaw = 0.0
	await fly.call(land + Vector3(2.6, 1.6, 4.2), land + Vector3(0, 1.1, 0), 3.6, 6.0)
	await get_tree().create_timer(1.2).timeout
	print("FLY END ", Engine.get_frames_drawn())
	get_tree().quit()

## 3.21 Startwahl + Erwachen + Tod: Ablauf mit Bildern und Prüfungen
## Startwahl-Entwurfsbilder: Überblick, zwei Gebiete, kurzes Kreisen; dann Ende
func _pickshots(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var snap := func(n: String):
		if OS.get_environment("NOUI") == "1" and startwahl._root: startwahl._root.visible = false   # Hintergründe für Entwürfe
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path + n + ".png")
	startwahl.open("neu", func(_p): pass)
	await get_tree().create_timer(6.5).timeout; await snap.call("_1_ueberblick")
	startwahl.step(-1); startwahl.select(4); await get_tree().create_timer(4.0).timeout; await snap.call("_2_sued")
	await get_tree().create_timer(5.0).timeout; await snap.call("_3_kreisen")
	startwahl.step(1); startwahl.select(1); await get_tree().create_timer(0.15).timeout; await snap.call("_4_gleiten")
	await get_tree().create_timer(4.0).timeout; await snap.call("_5_nordost")
	get_tree().quit()

func _pickertest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var ok := func(n: String, c: bool): print("PICK %s %s" % ["OK  " if c else "FEHL", n])
	var snap := func(n: String): get_viewport().get_texture().get_image().save_png(path + n + ".png")
	var got := [Vector3.INF]
	startwahl.open("neu", func(p: Vector3): _set_start(p); got[0] = p)
	await get_tree().create_timer(3.0).timeout; snap.call("_1_ueberblick")
	startwahl.select(4); await get_tree().create_timer(3.6).timeout; snap.call("_2_sued")
	ok.call("Info ohne Ortsnamen: " + startwahl._info.text, not realm.places.any(func(q): return startwahl._info.text.contains(str(q["nm"]))))
	startwahl._begin()
	for t in [[1.0, "_3_seele"], [1.3, "_4_sturz"], [0.7, "_5_einschlag"], [2.4, "_6_aufstehen"]]:
		await get_tree().create_timer(t[0]).timeout; snap.call(t[1])
	var w := 0
	while got[0] == Vector3.INF and w < 100: await get_tree().create_timer(0.1).timeout; w += 1
	await get_tree().create_timer(0.5).timeout; snap.call("_7_spiel")
	ok.call("Start gesetzt", start_set and HUT_POS.distance_to(Vector3(got[0].x, 0, got[0].z)) < 0.1)
	ok.call("Spieler am Startplatz", player.global_position.distance_to(got[0]) < 2.0)
	ok.call("Steuerung und Kamera zurück", player.is_physics_processing() and cam.current and ui.visible)
	ok.call("Zeit normal", is_equal_approx(Engine.time_scale, 1.0))
	ok.call("Start ohne Ausrüstung (Truhen 0)", build.placed.filter(func(p): return int(p["id"]) == 14).is_empty())
	# Tod ohne Bett → Neu beginnen
	surv.hp = 0.0; player_die()
	await get_tree().create_timer(3.0).timeout; snap.call("_8_tod")
	var btns: Array = startwahl._root.find_children("*", "Button", true, false)
	ok.call("ohne Bett nur Neu beginnen (%d Knopf)" % btns.size(), btns.size() == 1)
	(btns[0] as Button).pressed.emit()
	await get_tree().create_timer(1.0).timeout
	startwahl.select(2); await get_tree().create_timer(3.4).timeout
	startwahl._begin()
	w = 0
	while player_dead and w < 120: await get_tree().create_timer(0.1).timeout; w += 1
	ok.call("nach Neu beginnen lebendig (hp %d)" % surv.hp, not player_dead and surv.hp > 50.0)
	# Tod mit Bett → am Bett
	spawn_pos = player.global_position + Vector3(6, 0, 6)
	surv.hp = 0.0; player_die()
	await get_tree().create_timer(3.0).timeout
	btns = startwahl._root.find_children("*", "Button", true, false)
	ok.call("mit Bett zwei Knöpfe", btns.size() == 2)
	(btns[0] as Button).pressed.emit()
	w = 0
	while player_dead and w < 120: await get_tree().create_timer(0.1).timeout; w += 1
	ok.call("am Bett aufgewacht", not player_dead and Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(spawn_pos.x, spawn_pos.z)) < 1.5)
	get_tree().quit()

## Karte offen fotografieren (für Entwürfe)
func _mapshot(path: String) -> void:
	await get_tree().create_timer(3.0).timeout
	map.toggle(); await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()

## Platz am Ufer: Länge der Küste (2-m-Raster) und davon flach genug zum Bauen
func _coasttest() -> void:
	await get_tree().create_timer(2.0).timeout
	var n := 0; var flat := 0; var g := 2.0; var hs := SIZE * 0.5 - 20.0
	for xi in range(int(-hs / g), int(hs / g)):
		for zi in range(int(-hs / g), int(hs / g)):
			var x := xi * g; var z := zi * g; var y := h(x, z)
			if y <= WATER_H + 0.3 or y > WATER_H + 2.5: continue
			if minf(minf(h(x + g, z), h(x - g, z)), minf(h(x, z + g), h(x, z - g))) > WATER_H: continue
			n += 1
			if Vector2(h(x + 2, z) - h(x - 2, z), h(x, z + 2) - h(x, z - 2)).length() * 0.25 < 0.15: flat += 1
	print("COAST Welt %d m, Küste ca. %d m, davon flach %d m, Wracks %d, Festungen/Dörfer %d" % [SIZE, n * g, flat * g, events.wrecks.size(), realm.places.size()])
	get_tree().quit()

## Lade-Film: erste Szene, Überblendung, zweite Szene, fertig
func _loadtest(path: String) -> void:
	await get_tree().create_timer(1.0).timeout
	var ld = load("res://scripts/loading.gd").new(); add_child(ld); ld.setup(true); ld.set_progress(0.37)
	for t in [[1.5, "_1"], [5.8, "_2_blend"], [1.6, "_3"]]:
		await get_tree().create_timer(t[0]).timeout
		get_viewport().get_texture().get_image().save_png(path + t[1] + ".png")
	ld.set_progress(1.0); await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path + "_4_fertig.png")
	get_tree().quit()

## 3.19 Controller: Laufen, Kamera, Springen, Menü-Zeiger, Pause, Touch-Knöpfe aus/an
func _gamepadtest(path: String) -> void:
	await get_tree().create_timer(2.5).timeout
	tod = 0.45; surv.hp = 99999.0; realm._war_t = 1e9; weather.forced = 0
	for k in ["berry", "wood", "stone", "fiber"]: surv.inv[k] = 60
	var ok := func(n: String, c: bool): print("PAD %s %s" % ["OK  " if c else "FEHL", n])
	var mot := func(a: int, v: float): var m := InputEventJoypadMotion.new(); m.axis = a; m.axis_value = v; Input.parse_input_event(m)
	var btn := func(b: int, d: bool): var m := InputEventJoypadButton.new(); m.button_index = b; m.pressed = d; Input.parse_input_event(m)
	var tap := func(b: int): btn.call(b, true); await get_tree().create_timer(0.15).timeout; btn.call(b, false); await get_tree().create_timer(0.3).timeout
	_shot(path + "_1_touch.png")
	var touch_was: bool = touch.on
	var p0: Vector3 = player.global_position
	mot.call(JOY_AXIS_LEFT_Y, -1.0)
	await get_tree().create_timer(1.5).timeout
	mot.call(JOY_AXIS_LEFT_Y, 0.0)
	ok.call("aktiv nach Stick", pad.active)
	ok.call("Touch-Knöpfe aus (vorher an: %s)" % touch_was, not touch.on and not touch.visible)
	ok.call("gelaufen %.1f m" % p0.distance_to(player.global_position), p0.distance_to(player.global_position) > 2.0)
	var y0: float = player.yaw
	mot.call(JOY_AXIS_RIGHT_X, 1.0); await get_tree().create_timer(0.5).timeout; mot.call(JOY_AXIS_RIGHT_X, 0.0)
	ok.call("Kamera gedreht %.2f" % (y0 - player.yaw), y0 - player.yaw > 0.3)
	btn.call(JOY_BUTTON_A, true); await get_tree().create_timer(0.1).timeout
	ok.call("Springen (vy %.1f)" % player.velocity.y, player.velocity.y > 1.0)
	btn.call(JOY_BUTTON_A, false); await get_tree().create_timer(1.0).timeout
	var s0: int = surv.sel
	await tap.call(JOY_BUTTON_RIGHT_SHOULDER)
	ok.call("Schnellleiste weiter", surv.sel == posmod(s0 + 1, surv.hotbar.size()))
	ui.set_prompt("E  Test benutzen"); await get_tree().process_frame
	ok.call("Hinweis zeigt Controller-Taste '%s'" % ui.prompt_keyl.text, ui.prompt_keyl.text == pad.cap("E"))
	_shot(path + "_2_spiel.png")
	await tap.call(JOY_BUTTON_Y)
	ok.call("Inventar offen", ui.open)
	var c0: Vector2 = pad.cur
	mot.call(JOY_AXIS_LEFT_X, 1.0); await get_tree().create_timer(0.4).timeout; mot.call(JOY_AXIS_LEFT_X, 0.0)
	ok.call("Zeiger bewegt %.0f px" % (pad.cur.x - c0.x), pad.cur.x - c0.x > 100.0)
	await get_tree().create_timer(0.3).timeout
	_shot(path + "_3_inventar.png")
	# □/X auf einem Inventar-Feld → Infokarte
	await get_tree().process_frame; await get_tree().process_frame
	var slots: Array = pad.targets().filter(func(c): return c is PanelContainer and (ui.pages[0] as Node).is_ancestor_of(c))
	ok.call("Inventar-Felder als Sprungziele (%d)" % slots.size(), slots.size() > 0)
	if slots.size() > 0:
		pad._move_to((slots[0] as Control).get_global_rect().get_center()); await get_tree().create_timer(0.1).timeout
		await get_tree().process_frame; await get_tree().process_frame
		await tap.call(JOY_BUTTON_X)
		ok.call("□/X zeigt Infos", ui._detail.visible)
	# R1 → Reiter Herstellen; Steuerkreuz springt auf Felder
	await tap.call(JOY_BUTTON_RIGHT_SHOULDER)
	ok.call("R1 wechselt zu Herstellen", ui.tab == 1)
	await get_tree().create_timer(0.2).timeout
	pad._move_to(Vector2(get_viewport().get_visible_rect().size.x * 0.5, 120.0))
	var before: Vector2 = pad.cur
	await tap.call(JOY_BUTTON_DPAD_DOWN)
	var on_t: bool = pad.targets().any(func(c): return (c as Control).get_global_rect().get_center().distance_to(pad.cur) < 1.0)
	ok.call("Steuerkreuz springt auf ein Feld (%.0f px)" % before.distance_to(pad.cur), on_t and before.distance_to(pad.cur) > 1.0)
	# Mehrfach-Herstellen nur mit dem Controller: + drücken, dann Herstellen
	for k in ["wood", "stone", "fiber"]: surv.inv[k] = 60
	ui._fill_panel(); await get_tree().create_timer(0.3).timeout
	var qty := func():   # Zähler des ersten Rezepts mit Mehrfach-Herstellen (frisch suchen: Klicks bauen die Liste neu)
		for st in ui.pages[1].find_children("Qty", "HBoxContainer", true, false):
			if not st.is_queued_for_deletion() and (st as Control).size.x > 4: return st
		return null
	var st0 = qty.call()
	ok.call("Zähler vorhanden", st0 != null)
	if st0:
		var key: String = st0.get_meta("key")
		var rr = surv.recipes.filter(func(r): return r["nm"] == key)[0]
		var ok_k: String = String(rr["out"].keys()[0])
		(ui.pages[1] as ScrollContainer).ensure_control_visible(st0); await get_tree().create_timer(0.2).timeout
		var plus: Button = (qty.call() as Node).get_child(2)
		pad._move_to(plus.get_global_rect().get_center()); await tap.call(JOY_BUTTON_A)
		await tap.call(JOY_BUTTON_A)   # derselbe Zeiger, die Liste wurde neu gebaut: Rollposition muss bleiben
		ok.call("Zähler per ✕/A auf %d (%s)" % [int(ui.craft_qty.get(key, 1)), key], int(ui.craft_qty.get(key, 1)) == 3)
		_shot(path + "_5_zaehler.png")
		var st1: Node = qty.call(); var row: Node = st1.get_parent()
		var go: Button = row.get_child(row.get_child_count() - 1)
		var c0n: int = int(surv.inv.get(ok_k, 0))
		pad._move_to(go.get_global_rect().get_center()); await tap.call(JOY_BUTTON_A)
		var got: int = int(surv.inv.get(ok_k, 0)) - c0n
		ok.call("3× hergestellt per Controller (+%d %s)" % [got, ok_k], got >= 3)
	await tap.call(JOY_BUTTON_B)
	ok.call("Inventar zu", not ui.open)
	await tap.call(JOY_BUTTON_START)
	ok.call("Pause offen", title.mode == "pause")
	_shot(path + "_4_pause.png")
	await tap.call(JOY_BUTTON_B)
	ok.call("Pause zu", title.mode == "")
	# Startgebiet wählen nur mit dem Controller
	startwahl.open("neu", func(_p): pass); await get_tree().create_timer(1.0).timeout
	ok.call("Startwahl gilt als Menü", pad._menu())
	ok.call("Startwahl-Knöpfe als Sprungziele (%d)" % pad.targets().size(), pad.targets().size() >= 9)
	pad._move_to(startwahl._btns[0].get_global_rect().get_center()); await tap.call(JOY_BUTTON_A)
	ok.call("Gebiet per ✕/A gewählt", startwahl._sel == 0 and not startwahl._go.disabled)
	await tap.call(JOY_BUTTON_RIGHT_SHOULDER); await tap.call(JOY_BUTTON_RIGHT_SHOULDER)
	ok.call("R1 blättert weiter (Gebiet %d)" % startwahl._sel, startwahl._sel == 2)
	await tap.call(JOY_BUTTON_LEFT_SHOULDER)
	ok.call("L1 blättert zurück (Gebiet %d)" % startwahl._sel, startwahl._sel == 1)
	ok.call("L1/R1-Hinweis an den Pfeilen sichtbar", ((startwahl._arrows[0] as Button).get_meta("cap") as Label).visible)
	await get_tree().create_timer(3.5).timeout
	_shot(path + "_6_startwahl.png")
	startwahl._root.queue_free(); startwahl._root = null; startwahl._take(false); player.visible = true
	if touch.can:
		var ev := InputEventScreenTouch.new(); ev.position = Vector2(5, 5); ev.pressed = true; Input.parse_input_event(ev)
		await get_tree().create_timer(0.2).timeout
		ok.call("Finger holt Touch-Knöpfe zurück", touch.on and touch.visible and not pad.active)
	get_tree().quit()

## Ladebildschirm-Szenen wie Filmbilder (NOHUD=1, 1920x1080): tiefe Kamera, Abend-/Morgenlicht, Tiefenunschärfe
var _ka_step: Callable   # pro Einzelbild im Ladefilm (Figuren bewegen, Animationen um 1/30 s weiterschalten)

## Animationen dieser Figuren nur noch von Hand weiterschalten (Ladefilm: gleich schnell, egal wie langsam gerendert wird)
static func _ka_manual(nodes: Array) -> Array:
	var aps := []
	for n in nodes:
		for ap in (n as Node).find_children("*", "AnimationPlayer", true, false):
			(ap as AnimationPlayer).callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL; aps.append(ap)
	return aps

func _ka(path: String, from: Vector3, at: Vector3, focus: float, fov := 45.0, near := 0.0) -> void:
	var c := Camera3D.new(); add_child(c); c.fov = fov; c.far = 900.0
	c.global_position = from; c.look_at(at)
	var a := CameraAttributesPractical.new()
	a.dof_blur_far_enabled = true; a.dof_blur_far_distance = focus * 1.6 + 10.0; a.dof_blur_far_transition = focus * 2.5; a.dof_blur_amount = 0.025
	if near > 0.0: a.dof_blur_near_enabled = true; a.dof_blur_near_distance = near; a.dof_blur_near_transition = near * 0.7
	c.attributes = a; c.current = true
	await get_tree().create_timer(0.9).timeout
	if OS.get_environment("KAMOV") == "1":   # Ladefilm-Clip: 135 Einzelbilder einer langsamen Kamerafahrt (→ ffmpeg → .ogv)
		var dv := (at - from); var side := dv.cross(Vector3.UP).normalized()
		# seitliche Fahrt mit leichtem Zurückweichen: nie durch den Helden im Vordergrund hindurch
		var to := from - dv.normalized() * minf(dv.length() * 0.05, 1.2) + side * minf(dv.length() * 0.09, 2.4) + Vector3(0, 0.25, 0)
		Engine.time_scale = 0.05   # Wasser, Wind, Partikel laufen beim langsamen Aufnehmen nicht davon
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
		for k in 135:
			var t := smoothstep(0.0, 1.0, k / 134.0)
			c.global_position = from.lerp(to, t); c.look_at(at)
			if _ka_step.is_valid(): _ka_step.call(k)   # Szene bewegt sich mit (Heer läuft, Bogen wird gespannt)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(path + "_mov_%03d.jpg" % k, 0.92)
		get_tree().quit(); return
	await _shot(path)
	c.queue_free(); cam.current = true

func _keyart(path: String) -> void:
	await get_tree().create_timer(3.0).timeout
	surv.hp = 99999.0; realm._war_t = 1e9; weather.forced = 0
	for c in creatures.list.duplicate(): creatures.remove(c)
	var fs: Array = realm.places.filter(func(q): return q["t"] == "f")
	var vs: Array = realm.places.filter(func(q): return q["t"] == "v")
	var gnd := func(v: Vector3) -> Vector3: return Vector3(v.x, h(v.x, v.z), v.z)
	var go := func(at: Vector3, face: Vector3):   # Spieler hinstellen (lädt die Gegend), Blick zum Ziel
		player.global_position = Vector3(at.x, h(at.x, at.z) + 0.3, at.z); player.velocity = Vector3.ZERO
		var d := face - at; player.yaw = atan2(-d.x, -d.z); player.model_yaw = player.yaw
		await get_tree().create_timer(2.5).timeout
	var pose := func(an: String, tool: String):   # Held einfrieren in einer Haltung
		player.set_tool(tool); await get_tree().create_timer(0.3).timeout
		player.set_physics_process(false); player.model.cur = ""; player.model.play(an, 0.05)
	var free := func():
		player.set_physics_process(true)
		for m in creatures.list.duplicate(): creatures.remove(m)
	var only: String = OS.get_environment("KA")   # einzelne Szene neu aufnehmen
	# 1 Strand am Morgen: gestrandet, die Hütte im Hintergrund
	if only in ["", "strand"]:
		tod = 0.27
		var sea := Vector3.ZERO
		for k in 24:
			var t: Vector3 = HUT_POS + Vector3(0, 0, 30).rotated(Vector3.UP, k * TAU / 24.0)
			if h(t.x, t.z) < WATER_H - 0.5: sea = t; break
		var dir := (HUT_POS - sea).normalized(); dir.y = 0; dir = dir.normalized()
		var shore := sea + dir * 13.0
		while h(shore.x, shore.z) < WATER_H + 0.2 and shore.distance_to(HUT_POS) > 3.0: shore += dir   # trockener Sand
		var sd := dir.cross(Vector3.UP)
		clear_area(shore + dir * 4.0 + sd * 2.0, 7.0)   # keine Baumkrone vor der Kamera
		await go.call(shore, sea)
		await pose.call("Idle", "hand")
		await _ka(path + "_strand.png", gnd.call(shore + dir * 5.6 + sd * 2.4) + Vector3(0, 2.1, 0), gnd.call(shore - dir * 14.0) + Vector3(0, 0.6, 0), 6.0, 42.0)   # Würfelfiguren: weiter weg, Held ganz im Bild
		free.call()
	# 2 Heer vor der Burg im Abendlicht, Held vorn
	if not fs.is_empty() and only in ["", "kampf", "heer"]:
		tod = 0.715
		var c: Vector3 = fs[0]["pos"]
		var out: Vector3 = c + Vector3(0, 0, 1).rotated(Vector3.UP, 0.6) * 48.0
		var dir := (c - out).normalized(); var side := dir.cross(Vector3.UP)
		await go.call(out, c)
		clear_area(out, 18.0); clear_area(out + dir * 18.0, 14.0)
		for k in 12:
			var p: Vector3 = gnd.call(out + dir * (6.0 + (k / 4) * 4.5) + side * ((k % 4) - 1.5) * 3.6 + Vector3(randf() - 0.5, 0, randf() - 0.5))
			var m = creatures.spawn(["soldat", "ritter", "berittener", "soldat"][k % 4] if k != 9 else "katapult", p, {"warn": false, "aggro_r": 0.0})
			m.rotation.y = atan2(dir.x, dir.z)
		await pose.call("Sword_Idle" if player.model.anim.has_animation("Sword_Idle") else "Idle", "sword")
		await get_tree().create_timer(1.0).timeout
		if only in ["", "heer"]:
			await _ka(path + "_heer.png", gnd.call(out - dir * 10.0 + side * 6.0) + Vector3(0, 7.0, 0), out + dir * 14.0 + Vector3(0, 2, 0), 18.0, 45.0)
		if only in ["", "kampf"]:   # Sturmangriff: Held vorn, großes Heer rennt wirklich auf die Kamera zu (sie steht auf der Burgseite)
			for k in 16:   # Verstärkung: hintere Reihen, breiter gefächert (mehr bremst das Aufnehmen stark)
				var p: Vector3 = gnd.call(out + dir * (-1.0 - (k / 6) * 3.2) + side * ((k % 6) - 2.5) * 3.0 + Vector3(randf() - 0.5, 0, randf() - 0.5))
				creatures.spawn(["soldat", "ritter", "soldat", "berittener", "ritter", "soldat"][k % 6], p, {"warn": false, "aggro_r": 0.0})
			clear_area(out + dir * 24.0, 10.0)
			await go.call(out + dir * 17.0 - side * 1.2, c)
			await pose.call("Run" if player.model.anim.has_animation("Run") else "Idle", "sword")
			creatures.set_process(false)
			var kc: Vector3 = gnd.call(out + dir * 25.0 + side * 1.5)
			var army: Array = creatures.list.filter(func(m): return m.kind != "katapult")
			for m in army:
				var d: Vector3 = kc - m.global_position; m.rotation.y = atan2(d.x, d.z) if m.kind in ["ritter", "berittener"] else atan2(-d.x, -d.z)   # alle stürmen auf die Kamera zu (Ritter-Modelle schauen andersherum)
				m._play("run", 0.05, 1.0, true)
			await get_tree().create_timer(0.35).timeout
			for m in creatures.list: m.set_process(false); m.set_physics_process(false)
			var aps := _ka_manual(army + [player.model])
			var spd: Array = army.map(func(_m): return randf_range(0.045, 0.06))   # Meter je Einzelbild (≈1,6 m/s bei 30 Bildern; vordere Reihe endet kurz vor der Kamera)
			_ka_step = func(_k: int):
				for q in army.size():
					var m: Node3D = army[q]; var np: Vector3 = m.global_position + dir * float(spd[q]); np.y = h(np.x, np.z); m.global_position = np
				var pp: Vector3 = player.global_position + dir * 0.03; pp.y = h(pp.x, pp.z) + 0.3; player.global_position = pp
				for ap in aps: (ap as AnimationPlayer).advance(1.0 / 30.0)
			await _ka(path + "_kampf.png", kc + Vector3(0, 1.7, 0), gnd.call(out + dir * 12.0 - side * 0.8) + Vector3(0, 1.3, 0), 10.0, 48.0)
			_ka_step = Callable()
			creatures.set_process(true)
		# Reiter von vorn, tiefe Kamera
		free.call()
	# 3 Dorf am Morgen, Blumen im Vordergrund
	if not vs.is_empty() and only in ["", "dorf"]:
		tod = 0.29
		var c: Vector3 = vs[0]["pos"]
		var out: Vector3 = c + Vector3(1, 0, 0).rotated(Vector3.UP, 0.9) * 24.0
		var dir := (c - out).normalized(); var side := dir.cross(Vector3.UP)
		await go.call(out + side * 30.0, c)   # Held aus dem Bild
		for k in 7: creatures.spawn(["wildschaf", "huhn", "wildschaf", "huhn", "reisender", "huhn", "reisender"][k], gnd.call(out + dir * (5.0 + k * 1.3) + side * ((k % 3) - 1) * 3.0))
		await get_tree().create_timer(1.0).timeout
		await _ka(path + "_dorf.png", gnd.call(out - dir * 2.0) + Vector3(0, 0.9, 0), c + Vector3(0, 2.5, 0), 22.0, 40.0, 1.5)
		free.call()
	# 4 Jagd: Hirsch auf der Lichtung, Held mit gespanntem Bogen
	if only in ["", "jagd"]:
		tod = 0.70
		var b: Vector3 = HUT_POS + Vector3(40, 0, -30)
		await go.call(b, b + Vector3(0, 0, -14))
		clear_area(b + Vector3(0, 0, -7), 8.0)
		var d = creatures.spawn("hirsch", gnd.call(b + Vector3(1.5, 0, -14))); d.rotation.y = PI * 0.5
		if creatures.has_method("set_process"): creatures.set_process(false)
		var jc := b + Vector3(-4.6, 0, 4.6)   # von links hinten: Bogenarm und Bogen sichtbar (Würfelfigur ganz im Bild)
		clear_veg_rect(jc + Vector3(1.0, 0, -1.5), 0.0, 3.0, 3.0)
		for k in 6: clear_area(jc.lerp(b + Vector3(1.5, 0, -14), k / 5.0), 3.5)   # freie Sicht Kamera → Hirsch
		clear_area(b, 5.0); clear_area(jc, 5.0)   # keine Krone über dem Helden
		await pose.call("Bow_Draw", "bow")
		player.model.rotation.y += float(OS.get_environment("KA_YAW")) if OS.has_environment("KA_YAW") else PI * 0.5   # Bogenhaltung steht seitlich: Körper so drehen, dass der Bogen zum Hirsch zeigt
		await get_tree().create_timer(0.6).timeout
		var jap := _ka_manual([player.model])
		(player.model.anim as AnimationPlayer).seek(0.0, true)
		_ka_step = func(_k: int): for ap in jap: (ap as AnimationPlayer).advance(1.0 / 40.0)   # Sehne wird langsam gezogen
		if OS.get_environment("KAMOV") != "1": (player.model.anim as AnimationPlayer).advance(0.9)   # Standbild: Bogen gespannt
		await _ka(path + "_jagd.png", gnd.call(jc) + Vector3(0, 2.0, 0), gnd.call(b + Vector3(1.6, 0, -9)) + Vector3(0, 1.1, 0), 13.0, 42.0, 1.6)   # Held rechts im Bild, Hirsch links dahinter
		_ka_step = Callable()   # über die Schulter: Held links, Hirsch frei
		creatures.set_process(true)
		free.call()
	# 5 Nacht an der Hütte: Fackel in der Hand
	if only in ["", "nacht"]:
		tod = 0.90
		var hp: Vector3 = HUT_POS + Vector3(5, 0, 6)
		await go.call(hp, HUT_POS)
		await pose.call("Idle", "torch")
		var toh: Vector3 = (HUT_POS - hp); toh.y = 0; toh = toh.normalized(); var pr := toh.cross(Vector3.UP)
		await _ka(path + "_nacht.png", gnd.call(hp + toh * 3.6 + pr * 1.8) + Vector3(0, 1.25, 0), hp + Vector3(0, 1.0, 0) - pr * 0.9, 3.8, 42.0)   # von vorn-schräg: Gesicht und Fackel im Licht, Wald und Sterne dahinter
		free.call()
	# 6 Blutmond: Untote kommen, nah und tief
	if not vs.is_empty() and only in ["", "blutmond"]:
		tod = 0.94
		var c: Vector3 = vs[0]["pos"]
		var out: Vector3 = c + Vector3(1, 0, 0).rotated(Vector3.UP, 2.2) * 26.0
		var dir := (c - out).normalized(); var side := dir.cross(Vector3.UP)
		await go.call(out + side * 30.0, c)
		events._blood_start()
		for k in 10:   # Untote ziehen aufs Dorf zu – von hinten gesehen, das Dorf vor rotem Himmel
			var m = creatures.spawn("untoter", gnd.call(out + dir * (2.0 + (k / 3) * 2.6) + side * ((k % 3) - 1) * 2.2 + Vector3(randf() - 0.5, 0, randf() - 0.5)))
			m.rotation.y = atan2(dir.x, dir.z)
		await get_tree().create_timer(1.5).timeout
		events.blood = true
		var up := Vector3.UP
		moon_dir = ((dir - side * 0.62).normalized() * cos(deg_to_rad(17.0)) + up * sin(deg_to_rad(17.0))).normalized()   # Mond über dem Dorf, im Bild
		await get_tree().create_timer(0.3).timeout
		await _ka(path + "_blutmond.png", gnd.call(out - dir * 2.5 + side * 0.8) + Vector3(0, 1.6, 0), c + Vector3(0, 3.0, 0) - side * 4.0, 7.0, 44.0)
		moon_dir = Vector3(-0.56, 0.47, -0.68).normalized()
		events._blood_end()
		free.call()
	# Entwürfe Hauptmenü (nur mit KA=menu_*) und neues Anfangsbild (KA=anfang)
	var CS = load("res://scripts/castle.gd")
	var flag := func(at: Vector3) -> void:   # Wappenfahne an einer Stange in Spielerfarbe
		var st := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 0.04; cy.bottom_radius = 0.05; cy.height = 3.6
		st.mesh = cy; add_child(st); st.global_position = at + Vector3(0, 1.8, 0)
		var b: Node3D = CS.banner(realm.my_col(), 0.8, 1.5); add_child(b); b.global_position = at + Vector3(0.45, 3.4, 0)
	if not fs.is_empty() and only == "menu_a":   # Burg im Morgenrot, Held auf freier Wiese davor
		tod = 0.255
		var c: Vector3 = fs[min(1, fs.size() - 1)]["pos"]
		var out: Vector3 = c + Vector3(0, 0, 1).rotated(Vector3.UP, 2.4) * 66.0
		var dir := (c - out).normalized(); var side := dir.cross(Vector3.UP)
		for t in range(-6, 54, 7): clear_area(out + dir * t, 11.0)   # freie Sicht bis zur Burg
		await go.call(out + dir * 4.0 + side * 0.8, c)
		await pose.call("Idle", "sword")
		await _ka(path + "_menu_a.png", gnd.call(out - side * 1.2) + Vector3(0, 1.7, 0), c + Vector3(0, 7, 0), 160.0, 48.0)
		free.call()
	if only == "menu_b":   # Lagerfeuer unter Sternen mit Gefährten
		tod = 0.91
		var c: Vector3 = fs[0]["pos"] if not fs.is_empty() else HUT_POS
		var p: Vector3 = c + (HUT_POS - c).normalized() * 70.0
		var dir := (c - p).normalized(); dir.y = 0; dir = dir.normalized(); var side := dir.cross(Vector3.UP)
		clear_area(p, 14.0)
		await go.call(p - side * 1.3, p)
		var fire: Node3D = load("res://scripts/pieces.gd").campfire(); add_child(fire); fire.global_position = gnd.call(p)
		var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.6, 0.3); l.light_energy = 4.0; l.omni_range = 10.0; l.shadow_enabled = true
		add_child(l); l.global_position = gnd.call(p) + Vector3(0, 0.8, 0)
		for k in 2:
			var q: Vector3 = gnd.call(p + (side * 1.3 if k == 0 else dir * 1.4))
			var m = creatures.spawn(["soldat", "ritter"][k], q, {"warn": false, "aggro_r": 0.0})
			var d := p - q; m.rotation.y = atan2(d.x, d.z)
		await pose.call("Idle", "hand")
		if creatures.has_method("set_process"): creatures.set_process(false)
		await get_tree().create_timer(1.0).timeout
		await _ka(path + "_menu_b.png", gnd.call(p - dir * 3.4 - side * 0.4) + Vector3(0, 1.9, 0), gnd.call(p + dir * 0.6) + Vector3(0, 0.5, 0), 40.0, 50.0)
		creatures.set_process(true)
		free.call()
	if not fs.is_empty() and only == "menu_c":   # Heer marschiert mit Fahnen auf die Burg zu, Abendrot
		tod = 0.725
		var c: Vector3 = fs[0]["pos"]
		var out: Vector3 = c + Vector3(0, 0, 1).rotated(Vector3.UP, 0.6) * 52.0
		var dir := (c - out).normalized(); var side := dir.cross(Vector3.UP)
		await go.call(out - dir * 2.0 + side * 3.0, c)
		clear_area(out, 18.0); clear_area(out + dir * 16.0, 14.0)
		for k in 16:
			var q: Vector3 = gnd.call(out + dir * (2.0 + (k / 4) * 3.6) + side * ((k % 4) - 1.5) * 2.4)
			var m = creatures.spawn(["soldat", "ritter", "soldat", "berittener"][k % 4], q, {"warn": false, "aggro_r": 0.0})
			m.rotation.y = atan2(dir.x, dir.z)
			if k % 4 == 1 and k < 12: flag.call(q + side * 0.6)
		await pose.call("Sword_Idle" if player.model.anim.has_animation("Sword_Idle") else "Idle", "sword")
		if creatures.has_method("set_process"): creatures.set_process(false)
		await get_tree().create_timer(1.0).timeout
		await _ka(path + "_menu_c.png", gnd.call(out - dir * 7.0 + side * 7.0) + Vector3(0, 4.5, 0), out + dir * 22.0 + Vector3(0, 3, 0), 120.0, 46.0)
		creatures.set_process(true)
		free.call()
	if only == "anfang":   # Blick übers Tal im Morgengrauen (wie beim Startgebiet wählen)
		tod = 0.265
		fly_mode(true)
		var ctr := Vector3.ZERO
		await go.call(ctr + Vector3(0, 0, 60), ctr)
		await get_tree().create_timer(4.0).timeout
		var e0 := Vector3(-SIZE * 0.40, 0, SIZE * 0.40)   # tief am Rand, flach übers Tal (wie die Startwahl)
		await _ka(path + "_anfang.png", Vector3(e0.x, maxf(h(e0.x, e0.z), WATER_H) + 34.0, e0.z), Vector3(0, h(0, 0) + 4.0, 0), 260.0, 46.0)
		fly_mode(false)
	get_tree().quit()

## Bildnisse aller Figuren für die Auswahl (3/4-Ansicht, Licht wie im Studio)
func _portraits(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var sv := SubViewport.new(); sv.size = Vector2i(400, 520); sv.own_world_3d = true; sv.transparent_bg = true; sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(sv)
	var we := WorldEnvironment.new(); var env := Environment.new(); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.64, 0.72); env.ambient_light_energy = 0.45; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; we.environment = env; sv.add_child(we)
	var key := DirectionalLight3D.new(); key.rotation_degrees = Vector3(-35, 40, 0); key.light_energy = 1.25; key.light_color = Color(1.0, 0.9, 0.78); sv.add_child(key)
	var rim := DirectionalLight3D.new(); rim.rotation_degrees = Vector3(-15, 200, 0); rim.light_energy = 1.1; rim.light_color = Color(0.7, 0.8, 1.0); sv.add_child(rim)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.0, 3.4); cam.fov = 31; sv.add_child(cam); cam.look_at(Vector3(0, 0.84, 0))
	for f in PkChar.PLAYER:
		var ch: Character = Character.make({"pk": f[0], "male": not f[0] in ["Elf_Archer", "Queen"], "hair_color": "braun"})
		sv.add_child(ch); ch.rotation.y = 0.5
		for k in 8: await RenderingServer.frame_post_draw
		sv.get_texture().get_image().save_png(path + String(f[0]) + ".png")
		ch.queue_free()
	get_tree().quit()

func _shot_cam(path: String, from: Vector3, at: Vector3) -> void:
	var c := Camera3D.new(); add_child(c); c.global_position = from; c.look_at(at); c.current = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await _shot(path)
	c.queue_free(); cam.current = true

func _look_shot(path: String, from: Vector3, at: Vector3) -> void:
	var c := Camera3D.new(); add_child(c); c.global_position = from; c.look_at(at); c.current = true
	await get_tree().create_timer(0.8).timeout
	await _shot(path)
	c.queue_free(); cam.current = true

## 3.11 Weltereignisse: Meteor, Blutmond, Flüchtlinge, Turnier, Wrack + Schatzkarte, Fundstelle, Museum, Speichern
func _eventtest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.45; surv.hp = 9999.0; realm._war_t = 1e9; weather.forced = 0
	var ev = events
	var pp: Vector3 = player.global_position
	var fwd := Vector3(-sin(player.yaw), 0, -cos(player.yaw))
	var mp := pp + fwd * 45.0; mp.y = h(mp.x, mp.z)
	ev._meteor_start(mp)
	await get_tree().create_timer(1.6).timeout
	_shot(path + "_fall.png")
	await get_tree().create_timer(2.5).timeout
	player.global_position = mp - fwd * 14.0 + Vector3(0, 1, 0); player.pitch = 0.15
	await get_tree().create_timer(1.5).timeout
	_shot(path + "_meteor.png")
	surv.give_tool("pick")
	player.global_position = mp - fwd * 2.5 + Vector3(0, 0.5, 0)
	await get_tree().create_timer(0.5).timeout
	print("EV target am Meteor: ", target_text(find_target(player.global_position, fwd)))
	for i in 6: ev._mine_meteor()
	print("EV meteor star=%d relic=%s" % [surv.count("star"), str(ev.found.has("meteorit"))])
	# Blutmond
	tod = 0.92; ev._blood_start(); ev._blood_wave = 0.0
	await get_tree().create_timer(2.0).timeout
	var wolves: int = creatures.list.filter(func(c): return c.kind == "wolf" and c.raid).size()
	print("EV blutmond raid-wölfe=%d moon=%s" % [wolves, str(moon.light_color)])
	_shot(path + "_blutmond.png")
	ev._blood_end(); tod = 0.45
	# Flüchtlinge
	var n0: int = settlers.wanderers().size()
	ev._refugees(true)
	var refs: Array = settlers.wanderers().filter(func(x): return x.has_meta("refugee"))
	settlers.free_join = true; var why: String = settlers.recruit_cost_ok(); settlers.free_join = false
	print("EV flüchtlinge=%d (vorher %d) kosten='%s'" % [refs.size(), n0, why])
	# Turnier
	var tp := pp + fwd * -60.0
	for k in 5:
		if ev.tourney.is_empty(): ev._tourney_start(tp + Vector3(k * 25.0, 0, -k * 20.0))
	print("EV turnier=", not ev.tourney.is_empty())
	if not ev.tourney.is_empty():
		player.global_position = ev.tourney_herald + Vector3(0, 0.5, 0); player.yaw = ev.tourney["node"].rotation.y + PI; player.pitch = 0.05
		var tn: Node3D = ev.tourney["node"]
		await _look_shot(path + "_turnier.png", tn.to_global(Vector3(-14, 9, 18)), tn.global_position)
		player.yaw = ev.tourney["node"].rotation.y
		surv.add("coin", 50); surv.give_tool("bow")
		ev._bow_start()
		await get_tree().create_timer(1.0).timeout
		await _look_shot(path + "_scheiben.png", tn.to_global(Vector3(-3, 2.5, 13)), tn.to_global(Vector3(-1, 1, -6)))
		surv.select(surv.hotbar.find("bow"))
		for t in ev._targets.duplicate():
			for k in 3: t.take_damage(5.0, player)
		print("EV bogen punkte=%d" % int(ev.tourney["score"]))
		var f0: int = realm.fame
		ev.tourney["t"] = 0.0
		await get_tree().create_timer(0.3).timeout
		ev._duel_start()
		await get_tree().create_timer(1.5).timeout
		_shot(path + "_duell.png")
		ev._duel.take_damage(999.0, player)
		await get_tree().create_timer(0.3).timeout
		print("EV turnier ruhm +%d won=%d" % [realm.fame - f0, int(ev.tourney["won"])])
	# Lanzenreiten auf derselben Bahn
	if not ev.tourney.is_empty():
		var tn2: Node3D = ev.tourney["node"]
		ev.tourney["won"] = 0; surv.add("coin", 20)
		player.global_position = tn2.to_global(Vector3(0, 0.3, 10.0)); ride.mount()
		ev._lance_start()
		await get_tree().create_timer(0.5).timeout
		var ok := 0
		for z in range(10, -12, -1):
			player.global_position = tn2.to_global(Vector3(0, 0.3, float(z))); ev._last_pp = tn2.to_global(Vector3(0, 0.3, float(z) + 1.0))
			if ev.tourney["mode"] == "lanze": ev._lance_tick(0.1)
			if z == 3: await _look_shot(path + "_lanze.png", tn2.to_global(Vector3(-3.5, 2.6, 4)), player.global_position + Vector3(0, 1.8, 0))
		print("EV lanze won=%d" % int(ev.tourney["won"]))
		ride.dismount()
	# Jahrmarkt
	ev._fair_start(pp + fwd * 70.0 + Vector3(30, 0, 0))
	print("EV jahrmarkt=", not ev.fair.is_empty())
	if not ev.fair.is_empty():
		var fnode: Node3D = ev.fair["node"]
		await get_tree().create_timer(1.0).timeout
		await _look_shot(path + "_jahrmarkt.png", fnode.to_global(Vector3(0, 6, 17)), fnode.global_position + Vector3(0, 1.5, 0))
		await _look_shot(path + "_jahrmarkt2.png", fnode.to_global(Vector3(-3, 2.2, 10)), fnode.to_global(Vector3(-3, 1.5, -6)))
		surv.add("coin", 50)
		player.global_position = ev.fair_spots["wheel"] + Vector3(0, 0.5, 0)
		await get_tree().create_timer(0.3).timeout
		print("EV ziel rad: ", target_text(find_target(player.global_position, fwd)))
		var c1: int = surv.count("coin")
		ev._fair_wheel(); ev._fair_lukas()
		await get_tree().create_timer(3.0).timeout
		print("EV rad+lukas münzen %d -> %d, musik=%s" % [c1, surv.count("coin"), sound._cur_music])
		ev._fair_trade(); await get_tree().create_timer(0.5).timeout
		_shot(path + "_haendler.png"); ui.close_window()
	# Gewicht
	surv.add("stone", 120)
	print("EV gewicht %d / %d kg überladen=%s tempo=%.2f" % [int(surv.load_kg()), int(surv.cap()), str(surv.overloaded()), surv.load_factor()])
	ui.toggle(); await get_tree().create_timer(0.6).timeout
	_shot(path + "_inventar.png"); ui.toggle()
	surv.inv["stone"] = 0
	# Wrack → Schatzkarte → Schatz
	print("EV wracks=%d fundstellen=%d" % [ev.wrecks.size(), ev.digs.size()])
	if ev.wrecks.size() > 0:
		var wr: Dictionary = ev.wrecks[0]
		var cp: Vector3 = (wr["node"] as Node3D).get_node("Truhe").global_position
		var land := cp + (cp - (wr["p"] as Vector3)).normalized() * 0.0
		player.set_first_person(true)
		var cam_p: Vector3 = (wr["node"] as Node3D).to_global(Vector3(7, 0, -6)); cam_p.y = maxf(h(cam_p.x, cam_p.z), WATER_H) + 0.5
		player.global_position = cam_p; player.yaw = atan2(-(cp.x - cam_p.x), -(cp.z - cam_p.z)); player.pitch = -0.2
		await _look_shot(path + "_wrack.png", (wr["node"] as Node3D).to_global(Vector3(6, 4, -7)), wr["p"])
		ev.use({"k": "wreck", "i": 0})
		print("EV schatzkarten=%d" % ev.treasures.size())
	if ev.treasures.size() > 0:
		surv.give_tool("spade")
		var c0: int = surv.count("coin")
		ev.use({"k": "x", "i": 0})
		print("EV schatz münzen +%d" % (surv.count("coin") - c0))
	if ev.digs.size() > 0:
		var dg: Dictionary = ev.digs[0]
		player.set_first_person(true)
		player.global_position = dg["p"] + Vector3(3, 1.0, 3); player.yaw = atan2(-(dg["p"].x - player.global_position.x), -(dg["p"].z - player.global_position.z)); player.pitch = -0.35
		await get_tree().create_timer(1.0).timeout
		await _look_shot(path + "_fundstelle.png", dg["p"] + Vector3(3.5, 2.2, 3.5), dg["p"])
		ev.use({"k": "dig", "i": 0})
	print("EV fundstücke=%s" % str(ev.found.keys()))
	# Museum mit allen Stücken
	var q: Vector3 = HUT_POS + Vector3(22, 0, 16); q.y = h(q.x, q.z); clear_area(q, 9.0)
	build.add(61, q, 0.0)
	for k in ev.RELICS: ev.found[k] = 2
	ev._museum_dirty = true
	player.set_first_person(true)
	player.global_position = q + Vector3(0.3, 0.3, 2.6); player.yaw = 0.0; player.pitch = -0.12
	await get_tree().create_timer(2.0).timeout
	_shot(path + "_museum.png")
	print("EV museum-laune=%.1f" % ev.museum_mood())
	player.set_first_person(true); surv.give_tool("sword3"); surv.hotbar[surv.sel] = "sword3"; surv.select(surv.sel)
	player.global_position = q + Vector3(0, 0.5, 14); player.yaw = 0.0
	await get_tree().create_timer(1.0).timeout
	_shot(path + "_sternenklinge.png")
	map.toggle()
	await get_tree().create_timer(1.0).timeout
	_shot(path + "_karte.png")
	map.toggle()
	var sd: Dictionary = ev.save_state()
	ev.load_state(JSON.parse_string(JSON.stringify(sd)))
	print("EV laden: fundstücke=%d schätze=%d wrack0=%s" % [ev.found.size(), ev.treasures.size(), str(ev.wrecks[0]["looted"]) if ev.wrecks.size() > 0 else "-"])
	get_tree().quit()

## Grafik-Prüfung: Boden, Wald, Ufer, Berg, Höhle, Burg, Dorf, Tiere, Leute, Held, Fernsicht, Nacht, Regen, Winter
func _audit(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.42; surv.hp = 99999.0; realm._war_t = 1e9; weather.forced = 0
	var only := OS.get_environment("AU")
	var look := func(nm: String, from: Vector3, at: Vector3) -> void:
		if only != "" and not nm in only.split(","): return
		player.visible = false
		player.global_position = from + Vector3(0, -0.5, 0)
		await get_tree().create_timer(1.6).timeout
		await _look_shot(path + "_" + nm + ".png", from, at)
	var g := func(x: float, z: float) -> Vector3: return Vector3(x, h(x, z), z)
	# Boden und Wald
	var tpos: Vector3 = trees[trees.size() / 2]["t"].origin
	var m: Vector3 = g.call(tpos.x + 14, tpos.z + 6)
	await look.call("boden_nah", m + Vector3(0, 1.6, 0), m + Vector3(4, 0, 1))
	var gt := func(dx: float, dz: float, up: float) -> Vector3: return g.call(tpos.x + dx, tpos.z + dz) + Vector3(0, up, 0)
	await look.call("wald", gt.call(12, 12, 2.0), tpos + Vector3(0, 3, 0))
	await look.call("stamm_nah", tpos + Vector3(2.2, 1.4, 2.2), tpos + Vector3(0, 1.4, 0))
	await look.call("baumkrone", tpos + Vector3(3, 1.6, 3), tpos + Vector3(0, 7, 0))
	# Ufer: vom Startplatz nach außen bis ins Wasser
	var sh := Vector3.ZERO; var dir := Vector3(1, 0, 0.3).normalized()
	for k in 400:
		var q: Vector3 = HUT_POS + dir * float(k)
		if h(q.x, q.z) < WATER_H - 0.3: sh = q; break
	if sh != Vector3.ZERO:
		var land: Vector3 = g.call(sh.x - dir.x * 9.0, sh.z - dir.z * 9.0)
		await look.call("ufer", land + Vector3(0, 1.8, 0), sh + dir * 10.0)
		await look.call("wasser_nah", g.call(sh.x - dir.x * 2.0, sh.z - dir.z * 2.0) + Vector3(0, 1.2, 0), sh + dir * 4.0 + Vector3(0, -0.5, 0))
	# Wrack (Variante C): weit und nah, nach Abbau-Schlägen
	if not events.wrecks.is_empty():
		var wr: Dictionary = events.wrecks[0]; var wp: Vector3 = wr["p"]
		var land := Vector3.ZERO; var bestd := 99.0
		for a in 16:
			var q: Vector3 = wp + Vector3(cos(a * TAU / 16.0), 0, sin(a * TAU / 16.0)) * 12.0
			var dh: float = h(q.x, q.z) - WATER_H
			if dh > 0.3 and dh < bestd: bestd = dh; land = q
		if land == Vector3.ZERO: land = wp + Vector3(12, 0, 0)
		await look.call("wrack", g.call(land.x, land.z) + Vector3(0, 2.4, 0), wp + Vector3(0, 0.6, 0))
		var mid: Vector3 = wp.lerp(land, 0.55)
		await look.call("wrack_nah", g.call(mid.x, mid.z) + Vector3(0, 1.6, 0), wp + Vector3(0, 0.8, 0))
		for c in (wr["node"] as Node3D).get_children():
			if c is MeshInstance3D: print("WRACKTEIL ", c.name, " ", (c as MeshInstance3D).mesh.get_aabb() if (c as MeshInstance3D).mesh else "kein mesh", " vis=", c.visible)
		print("WRACK kisten=", wr["crates"], " truhe_offen=", wr["looted"], " wracks=", events.wrecks.size())
		events._after_storm(); print("WRACK nach Sturm: ", events.wrecks.size(), " kisten=", wr["crates"])
		for k in events.WRECK_CUTS: events._cut_wreck(0)
		print("WRACK abgebaut gone=", wr["gone"], " holz=", surv.count("wood"))
	# Sicht-Wechsel: speichern + Durchsichtig-Werden von Leuten zwischen Kamera und Spieler
	if "sicht" in only.split(","):
		var fp0: bool = player.first_person
		player.toggle_view(); var cf := ConfigFile.new(); cf.load("user://settings.cfg")
		print("SICHT nach Wechsel fp=", player.first_person, " gespeichert=", cf.get_value("view", "fp", null), " (vorher ", fp0, ")")
		player.toggle_view(); cf.load("user://settings.cfg"); print("SICHT zurück fp=", player.first_person, " gespeichert=", cf.get_value("view", "fp", null))
		player.set_first_person(false); player.visible = true
		player.global_position = m + Vector3(0, 0.2, 0); await get_tree().create_timer(1.5).timeout
		var vcam: Camera3D = player.cam; vcam.current = true; player.update_cam(0.016); var mid: Vector3 = vcam.global_position.lerp(player.global_position + Vector3(0, 1.4, 0), 0.5)
		var who: Node3D = null
		for c in creatures.list:
			if is_instance_valid(c) and c.get("human"): who = c; break
		if who:
			who.set_process(false); who.set_physics_process(false)
			for fr in 20:   # Kreaturen-Verwaltung schiebt sonst zurück
				mid = vcam.global_position.lerp(player.global_position + Vector3(0, 1.4, 0), 0.5)
				who.global_position = mid - Vector3(0, 0.9, 0); player.update_cam(0.016); await get_tree().process_frame
			var gi: GeometryInstance3D = who.find_children("*", "GeometryInstance3D", true, false)[0]
			print("SICHT person zwischen kamera und spieler: transparenz=", gi.transparency, " cam=", vcam.name, " ", vcam.global_position, " spieler=", player.global_position, " person=", who.global_position, " in_liste=", creatures.list.has(who), " faded=", player._faded_people.size(), " fp=", player.first_person)
			_shot(path + "_sicht.png")
			await get_tree().create_timer(0.3).timeout
		else: print("SICHT keine Person gefunden")
	# Todesbeutel je Schwierigkeit
	for dv in [0, 1, 2]:
		player_look["dif"] = dv; surv.add("stone", 5, false); surv.give_tool("axe")
		var st0: int = surv.count("stone"); var dropped: bool = events.death_drop(player.global_position)
		print("BEUTEL dif=", dv, " fiel=", dropped, " stein vorher=", st0, " jetzt=", surv.count("stone"), " axt=", surv.owns("axe"), " beutel=", events.bags.size())
		if dropped:
			var sv: Dictionary = events.save_state(); events.load_state(sv)
			events._pick_bag(0); print("BEUTEL aufgehoben stein=", surv.count("stone"), " axt=", surv.owns("axe"), " beutel=", events.bags.size())
	player_look["dif"] = 1
	# Berg: höchster Punkt
	var top := Vector3(0, -99, 0)
	for x in range(-int(SIZE * 0.45), int(SIZE * 0.45), 16):
		for z in range(-int(SIZE * 0.45), int(SIZE * 0.45), 16):
			if h(x, z) > top.y: top = Vector3(x, h(x, z), z)
	await look.call("berg_blick", top + Vector3(0, 2.5, 0), Vector3(0, top.y - 20.0, 0))
	await look.call("berg_nah", top + Vector3(10, 4, 10), top)
	# Fels: steilste Stelle (Felsmaterial im Boden-Shader)
	var stp := Vector3.ZERO; var sbest := 0.0; var sdir := Vector3.ZERO
	for x in range(-int(SIZE * 0.45), int(SIZE * 0.45), 6):
		for z in range(-int(SIZE * 0.45), int(SIZE * 0.45), 6):
			if h(x, z) < WATER_H + 6.0 : continue
			var gx: float = h(x + 2, z) - h(x - 2, z); var gz: float = h(x, z + 2) - h(x, z - 2)
			var sl: float = Vector2(gx, gz).length()
			if sl > sbest: sbest = sl; stp = Vector3(x, h(x, z), z); sdir = Vector3(gx, 0, gz).normalized()
	print("FELS steil=", sbest / 4.0, " bei ", stp)
	var sfrom: Vector3 = stp - sdir * 10.0
	var sg: Vector3 = g.call(sfrom.x, sfrom.z); sg.y = maxf(sg.y, WATER_H + 0.5)
	await look.call("fels", sg + Vector3(0, 1.7, 0), stp + Vector3(0, 1.5, 0))
	# Höhle
	if not caves.caves.is_empty():
		var cv: Dictionary = caves.caves[0]
		var e: Vector3 = cv["ent"]; var f: Vector3 = cv.get("face", Vector3(0, 0, 1))
		var eo: Vector3 = e + f * 11.0; await look.call("hoehle_eingang", g.call(eo.x, eo.z) + Vector3(0, 2.2, 0), e + Vector3(0, 1.5, 0))
		if only == "" or "hoehle_innen" in only:
			caves.enter(0); player.visible = true
			await get_tree().create_timer(2.0).timeout
			await _shot(path + "_hoehle_innen.png")
			caves.leave()
	# Burg und Dorf
	var fs: Array = realm.places.filter(func(p): return p["t"] == "f")
	var vs: Array = realm.places.filter(func(p): return p["t"] == "v")
	if not fs.is_empty():
		var c: Vector3 = fs[0]["pos"]; var gate: Vector3 = fs[0]["gate"]; var o := (gate - c); o.y = 0; o = o.normalized()
		await look.call("burg_weit", gate + o * 45.0 + Vector3(0, 12, 0), c)
		await look.call("burg_tor", gate + o * 10.0 + Vector3(0, 2, 0), gate + Vector3(0, 3, 0))
		await look.call("burg_hof", c + Vector3(3, 2, 3), c + Vector3(-10, 3, -6))
	if not vs.is_empty():
		var v: Vector3 = vs[0]["pos"]
		await look.call("dorf", v + Vector3(26, 9, 18), v)
		await look.call("dorf_gasse", g.call(v.x + 9, v.z + 12) + Vector3(0, 1.7, 0), v + Vector3(0, 1.5, 0))
	# Tiere und Leute in einer Reihe auf freier Wiese
	var row: Vector3 = g.call(HUT_POS.x + 30, HUT_POS.z - 30); clear_area(row, 16.0)
	var made := []
	var lineup := func(nm: String, kinds: Array) -> void:
		if only != "" and not nm in only.split(","): return
		for n in made: if is_instance_valid(n): creatures.remove(n)
		made.clear()
		for i in kinds.size():
			var q: Vector3 = g.call(row.x - (kinds.size() - 1) * 1.6 + i * 3.2, row.z)
			var mm = creatures.spawn(kinds[i], q, {"warn": false, "aggro_r": 0.0})
			if mm:
				mm.global_position = q; mm.rotation.y = 0.0; mm.set_process(false); mm.set_physics_process(false); made.append(mm)
		await get_tree().create_timer(1.0).timeout
		for i in made.size():   # nach dem Einfügen nochmal in die Reihe stellen
			var q: Vector3 = g.call(row.x - (made.size() - 1) * 1.6 + i * 3.2, row.z)
			made[i].global_position = q; made[i].rotation.y = 0.0
		creatures.set_process(false)
		await look.call(nm, g.call(row.x, row.z + 3.0 + kinds.size() * 0.9) + Vector3(0, 1.6, 0), row + Vector3(0, 0.8, 0))
		creatures.set_process(true)
	await lineup.call("tiere", ["hirsch", "fuchs", "huhn", "wildschwein", "wildschaf", "wolf", "hund", "urkeiler"])
	await lineup.call("leute", ["soldat", "ritter", "berittener", "bandit", "reisender", "nordmann", "jarl", "soeldner"])
	await lineup.call("gegner", ["goblin", "untoter", "hoehlenwolf", "steinwaechter", "lich", "herzog"])
	await lineup.call("hunde", ["fuchs", "polarfuchs", "kitfuchs", "hund", "wolf", "polarwolf", "hoehlenwolf"])   # Würfel-Hundeartige (29.12.)
	for n in made: if is_instance_valid(n): creatures.remove(n)
	# Held nah mit Schwert und Schild
	if only == "" or "held" in only:
		surv.add("shield", 1, false); surv.give_tool("sword")
		var si: int = surv.hotbar.find("sword"); if si >= 0: surv.select(si)
		player.visible = true; player.global_position = row; player.yaw = 0.0
		await get_tree().create_timer(1.5).timeout
		await _look_shot(path + "_held.png", row + Vector3(1.2, 1.5, 3.4), row + Vector3(0, 1.0, 0))
	# Fernsicht, Nacht, Regen, Winter
	tod = 0.72; await look.call("abend_fern", top + Vector3(0, 6, 0), Vector3(0, top.y - 30.0, 0)); tod = 0.42
	tod = 0.95; await look.call("nacht_wald", gt.call(10, 10, 2.0), tpos + Vector3(0, 2, 0)); tod = 0.42
	weather.forced = 2; await get_tree().create_timer(2.0).timeout
	await look.call("regen", gt.call(14, 6, 2.2), tpos + Vector3(0, 2, 0)); weather.forced = 0
	seasons.forced = 3; seasons.snow = 1.0; seasons.autumn = 0.0; await get_tree().create_timer(3.0).timeout
	await look.call("winter", gt.call(14, 6, 2.2), tpos + Vector3(0, 2, 0))
	# Laubbaum im Winter aus der Nähe (unter der Krone, Blick nach oben)
	var lt: Vector3 = tpos
	for tr in trees:
		if String(tr["path"]).contains("CommonTree"): lt = (tr["t"] as Transform3D).origin; break
	await look.call("baum_winter_nah", g.call(lt.x + 3.0, lt.z + 2.0) + Vector3(0, 1.6, 0), lt + Vector3(0, 5.5, 0))
	# Übergang Herbst → Winter eingefroren
	seasons.set_process(false)
	for u in [0.3, 0.5]:
		RenderingServer.global_shader_parameter_set("season_snow", u); RenderingServer.global_shader_parameter_set("season_autumn", 1.0 - u)
		await look.call("uebergang_%d" % int(u * 100), gt.call(14, 6, 2.2), tpos + Vector3(0, 2, 0))
	seasons.set_process(true); seasons.forced = 1
	seasons.forced = 2; seasons.snow = 0.0; seasons.autumn = 1.0; await get_tree().create_timer(3.0).timeout
	await look.call("herbst", gt.call(14, 6, 2.2), tpos + Vector3(0, 2, 0)); seasons.forced = -1
	get_tree().quit()

func _tour(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.42; surv.hp = 9999.0; realm._war_t = 1e9
	var shot := func(nm: String):
		await get_tree().create_timer(0.8).timeout
		_shot(path + "_" + nm + ".png")
	# 1) Ego-Sicht: Hand und Waffen
	player.set_first_person(true)
	var p0: Vector3 = HUT_POS + Vector3(6, 0, 10); p0.y = h(p0.x, p0.z) + 0.5
	player.global_position = p0; player.yaw = 0.6; player.pitch = -0.05
	for t in ["hand", "axe", "pick", "wsword", "sword", "bow", "torch", "spear", "musket"]:
		if t != "hand": surv.give_tool(t)
		var si: int = surv.hotbar.find(t)
		if si >= 0: surv.select(si)
		else: player.set_tool(t)
		await shot.call("fp_" + t)
	player.set_tool("hand")
	# 2) Haus außen/innen
	var q: Vector3 = HUT_POS + Vector3(22, 0, 16); q.y = h(q.x, q.z); clear_area(q, 9.0)
	var hs: Dictionary = build.add(55, q, 0.0)
	build.add(18, q + Vector3(-1.5, 0, -1.2), 0.0); build.add(40, q + Vector3(0.8, 0, 0.3), 0.0); build.add(41, q + Vector3(1.6, 0, 0.3), 0.0)
	player.set_first_person(false)
	player.global_position = q + Vector3(-4, 1.2, 9); player.yaw = atan2(-(q.x - player.global_position.x), -(q.z - player.global_position.z)); player.pitch = 0.0
	await shot.call("haus_aussen")
	player.set_first_person(true)
	player.global_position = q + Vector3(0.6, 0.3, 1.6); player.yaw = 0.0; player.pitch = -0.2
	await shot.call("haus_innen")
	# 3) Dorf: Haus innen (Taverne/Wohnhaus), Mauer, Brunnen
	var v: Dictionary = realm.places.filter(func(p): return p["t"] == "v")[0]
	var e: Array = (v.get("hl", []) as Array)[0]
	var hn: Node3D = e[0]
	player.global_position = hn.global_position + hn.global_basis * Vector3(0.3, 0.3, float(e[2]) * 0.5 - 0.9); player.yaw = hn.global_rotation.y; player.pitch = -0.2
	await shot.call("dorfhaus_innen")
	player.set_first_person(false)
	var vw: Vector3 = (v["pos"] as Vector3) + Vector3(0, 0, 34); vw.y = h(vw.x, vw.z) + 1.0
	player.global_position = vw; player.yaw = 0.0; player.pitch = 0.05
	await shot.call("dorf_mauer")
	# 4) Burg nah: Mauer, Turm, Tor
	var f: Dictionary = realm.places.filter(func(p): return p["t"] == "f")[0]
	var g: Vector3 = f["gate"]; var out: Vector3 = (g - f["pos"]); out.y = 0; out = out.normalized()
	player.global_position = g + out * 14.0 + Vector3(0, 1.5, 0); player.yaw = atan2(out.x, out.z); player.pitch = 0.1
	await shot.call("burg_tor")
	player.global_position = (f["pos"] as Vector3) + Vector3(0, 1.5, 0); player.yaw = 1.0; player.pitch = 0.05
	await shot.call("burg_hof")
	# 5) Wald: Bäume, Büsche, Felsen nah
	var tpos: Vector3 = trees[trees.size() / 3]["t"].origin
	player.global_position = tpos + Vector3(5, 1.5, 5); player.yaw = PI * 0.25; player.pitch = -0.05
	await shot.call("wald")
	player.set_first_person(true)
	player.global_position = tpos + Vector3(2.5, 0.5, 2.5); player.pitch = -0.25
	await shot.call("busch_nah")
	# 6) Nacht im Dorf
	tod = 0.95
	player.set_first_person(false)
	player.global_position = vw; player.yaw = 0.0; player.pitch = 0.05
	await shot.call("nacht_dorf")
	player.set_first_person(true)
	player.global_position = hn.global_position + hn.global_basis * Vector3(float(e[1]) * 0.5 + 6.0, 0.0, 1.5)
	player.yaw = hn.global_rotation.y + PI / 2 - 0.25; player.pitch = 0.1
	await shot.call("nacht_haus")
	tod = 0.42
	# 7) UI: Inventar, Herstellen, Bauen, Karte
	for k in {"wood": 30, "stone": 20, "berry": 8, "cmeat": 3, "ibar": 5, "cloth": 4, "wool": 6, "coin": 120}: surv.add(k, 10, false)
	player.global_position = p0
	ui.tab = 0
	if not ui.open: ui.toggle()
	ui._fill_panel()
	await shot.call("ui_inventar")
	ui.tab = 1; ui._fill_panel(); await shot.call("ui_herstellen")
	ui.tab = 2; ui._fill_panel(); await shot.call("ui_bauen")
	ui.toggle()
	map.toggle(); await shot.call("ui_karte"); map.toggle()
	get_tree().quit()

## Eigenheim: alle 8 Stufen über das echte Bausystem, Stellplätze füllen, Abriss prüfen
func _eigentest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.45; _apply_tod()
	var B: Vector3 = HUT_POS + Vector3(-55, 0, -45); B.y = h(B.x, B.z)
	clear_area(B, 26.0); apply_pad([B.x, B.z, 24.0, B.y, 10.0])
	player.global_position = B + Vector3(0, 0, 40); player.visible = false
	for t in research.TECH: if not research.has(String(t[3])): research.done.append(String(t[3]))
	for e in research.ERAS: for n in e[1]: if not research.has(String(n)): research.done.append(String(n))
	print("EIGEN Zeitalter frei: ", research.era_unlocked())
	var p: Dictionary = build.add(67, B, 0.0, {"lv": 1})
	print("EIGEN zweites erlaubt? ", build._check(67, B + Vector3(30, 0, 0)))
	print("EIGEN beds_of=", build.beds_of(p))
	var ids := [5, 16, 14, 42, 45, 7]
	for lv in range(1, 9):
		if lv > 1: build.eigen_upgrade(p)
		var n: Node3D = p["node"]
		var nsl: int = n.get_meta("slots", []).size()
		var k := 0
		while build.eigen_install(p, ids[k % ids.size()]): k += 1
		n = p["node"]
		var ok := 0
		for sl in p["store"]["slots"]: if build._eigen_station(p, sl) >= 0: ok += 1
		var e: Array = House.EIGEN[lv - 1]
		print("EIGEN Stufe %d %s: Plaetze %d, Stationen gefunden %d/%d, Lichter %d" % [lv, e[4], nsl, ok, p["store"]["slots"].size(), n.find_children("*", "Light3D", true, false).size()])
		var big := float(maxi(e[0], e[1]))
		if not (str(lv) in OS.get_environment("EH_LV")) and OS.get_environment("EH_LV") != "": continue
		await _ka(path + "_s%d_aussen.png" % lv, B + Vector3(big * 1.1 + 5, 4.0 + e[3] * 3.0, big * 1.1 + 8), B + Vector3(0, 2.5 + e[3] * 2.0, 0), 12.0, 55.0)
		for fl in e[3] + 1:   # Grundriss je Geschoss: Kamera von oben, alles darüber weggeschnitten (near-Clip)
			var c := Camera3D.new(); add_child(c); c.fov = 50.0; c.far = 200.0
			var hgt := big * 1.25 + 1.5
			c.global_position = n.global_position + Vector3(0.01, 3.12 * fl + 2.7 + hgt, 0.3); c.look_at(n.global_position + Vector3(0, 3.12 * fl, 0))
			c.near = hgt; c.current = true
			await get_tree().create_timer(0.9).timeout
			get_viewport().get_texture().get_image().save_png(path + "_s%d_g%d.png" % [lv, fl]); c.queue_free()
	var cnt: int = build.placed.size()
	build.demolish(build.placed.find(p))
	print("EIGEN Abriss: vorher %d Teile, nachher %d" % [cnt, build.placed.size()])
	get_tree().quit()

## Schmetterlinge in Bewegung prüfen: Sommer, Mittag, Zeitlupe; Kamera folgt einem Falter, dazu eine Übersicht
func _falterbild(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.5; _apply_tod(); seasons.forced = 1; seasons._last = -1
	await get_tree().create_timer(6.0).timeout   # Falter suchen sich Ziele
	var fx = get_node("WinterFX")
	var bi := 0
	for k in fx._bfly.size(): if fx._bst[k]["rest"] <= 0.0: bi = k; break   # einen fliegenden nehmen
	if OS.get_environment("FALTER") != "": bi = int(OS.get_environment("FALTER"))
	var b: Node3D = fx._bfly[bi]
	var c := Camera3D.new(); add_child(c); c.fov = 45.0; c.current = true
	if OS.get_environment("FB_NACHT") == "1":   # Glühwürmchen
		tod = 0.92; _apply_tod(); await get_tree().create_timer(4.0).timeout
		var pp0: Vector3 = player.global_position
		c.global_position = pp0 + Vector3(0, 1.8, 5.5); c.look_at(pp0 + Vector3(0, 0.8, 0))
		await get_tree().create_timer(1.0).timeout
		get_viewport().get_texture().get_image().save_png(path + "_nacht.png")
		print("FALTER Glühwürmchen an: ", fx._ff.emitting); get_tree().quit(); return
	if OS.get_environment("FB_FLOWER") == "1":   # auf einer Blüte sitzenden Falter suchen und aus der Nähe zeigen
		var tot := 0
		for kk in flower_grid: tot += flower_grid[kk].size()
		var fl0 := flower_near(player.global_position, 60.0)
		print("FALTER Blueten gesamt %d, naechste Wiese %s" % [tot, fl0])
		if fl0 != Vector3.INF: player.global_position = fl0 + Vector3(1.5, 0.5, 1.5); for k in fx._bst.size(): fx._bst[k]["new"] = true
		for vi in player.find_children("*", "VisualInstance3D", true, false): (vi as VisualInstance3D).visible = false   # Figur verdeckt sonst die Nahaufnahme
		await get_tree().create_timer(1.0).timeout
		var shots := 0
		for t in 80:
			await get_tree().create_timer(0.4).timeout
			for k in fx._bfly.size():
				var bb: Node3D = fx._bfly[k]
				var fl := flower_near(bb.global_position, 0.2)
				if fx._bst[k]["rest"] > 0.5 and fl != Vector3.INF:
					c.global_position = bb.global_position + Vector3(0.7, 0.35, 0.5); c.look_at(bb.global_position + Vector3(0, -0.08, 0))
					await get_tree().process_frame; await get_tree().process_frame
					get_viewport().get_texture().get_image().save_png(path + "_blume%d.png" % shots); shots += 1
					print("FALTER sitzt auf Bluete ", k, " ", bb.global_position)
					break
			if shots >= 3: break
		print("FALTER Blumen-Landungen fotografiert: ", shots)
		get_tree().quit(); return
	var only_spring := OS.get_environment("FB_SPRING") == "1"
	Engine.time_scale = 0.01   # Zeitlupe: zwischen zwei Bildern vergehen nur wenige ms Spielzeit
	for i in (0 if only_spring else 24):
		var bp := b.global_position
		c.global_position = bp + Vector3(0.55, 0.35, 0.55); c.look_at(bp)
		await get_tree().process_frame; await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(path + "_nah%02d.png" % i)
		print("FALTER %d pos %s fluegel %.2f" % [i, bp, b.get_node("W1").rotation.z])
	Engine.time_scale = 1.0
	var pp: Vector3 = player.global_position
	c.global_position = pp + Vector3(0, 2.2, 5.0); c.look_at(pp + Vector3(0, 0.6, 0))
	for i in (0 if only_spring else 3):
		await get_tree().create_timer(1.2).timeout
		get_viewport().get_texture().get_image().save_png(path + "_weit%d.png" % i)
	seasons.forced = 0; seasons._last = -1   # Frühling: Blüten nah und fern
	await get_tree().create_timer(3.0).timeout
	c.global_position = pp + Vector3(0, 9.0, 14.0); c.look_at(pp + Vector3(0, 2.0, -25.0)); c.fov = 60.0
	await get_tree().create_timer(1.5).timeout
	get_viewport().get_texture().get_image().save_png(path + "_fruehling.png")
	get_tree().quit()

## Obstbäume: Anzahl je Art, nächsten Baum je Art in Sommer und Herbst zeigen, Pflücken prüfen
func _obsttest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.45; _apply_tod()
	var cnt := {}
	for f in orchard.fruit: cnt[f["kind"]] = cnt.get(f["kind"], 0) + 1
	print("OBST Bäume: ", cnt, " von ", trees.size())
	for kind in ([] if OS.get_environment("OB_PIECE") == "1" else ["apple", "pear", "cherry"]):
		var best := -1; var bd := 1e9
		for i in orchard.fruit.size():
			if orchard.fruit[i]["kind"] != kind: continue
			var d: float = trees[orchard.fruit[i]["tree"]]["t"].origin.distance_to(player.global_position)
			if d < bd: bd = d; best = i
		if best < 0: continue
		var o: Vector3 = trees[orchard.fruit[best]["tree"]]["t"].origin
		player.global_position = o + Vector3(0, 0.5, 2.2); player.visible = false
		for si in ([2] if OS.get_environment("OB_HERBST") == "1" else [1, 2]):
			seasons.forced = si; seasons._last = -1
			await get_tree().create_timer(3.0).timeout
			await _ka(path + "_%s_%d.png" % [kind, si], o + Vector3(2.6, 1.7, 3.2), o + Vector3(0, 4.2, 0), 5.0, 60.0)
		var tg := find_target(o + Vector3(0, 0, 1.6), Vector3(0, 0, -1))
		var before: int = surv.count(kind)
		if tg.get("k", "") == "fruit": orchard.harvest(tg["i"])
		print("OBST %s: Ziel %s, Prompt '%s', gepflückt %d, danach pflückbar %s" % [kind, tg.get("k", "-"), orchard.prompt(best), surv.count(kind) - before, orchard.in_front(o + Vector3(0, 0, 1.6), Vector3(0, 0, -1)) >= 0])
	# gepflanzte Obstbäume: Setzling, halb, ausgewachsen (Herbst), dann pflücken
	var B: Vector3 = player.global_position + Vector3(0, 0, -8); B.y = h(B.x, B.z)
	clear_area(B, 9.0)
	seasons.forced = 2; seasons._last = -1
	var ps := []
	for k in 3:
		var q: Vector3 = B + Vector3(-3.0 + k * 3.0, 0, 0); q.y = h(q.x, q.z)
		ps.append(build.add(68 + k, q, 0.0, {}))
	ps[0]["store"]["t0"] = clock; ps[1]["store"]["t0"] = clock - orchard.GROW * 0.5; ps[2]["store"]["t0"] = clock - orchard.GROW
	for q in ps: orchard._grow(q)
	await get_tree().create_timer(2.0).timeout
	await _ka(path + "_gepflanzt.png", B + Vector3(0, 2.2, 8.5), B + Vector3(0, 1.6, 0), 8.0, 50.0)
	for k in 3: print("OBST gepflanzt %d: %s" % [68 + k, orchard.piece_prompt(ps[k])])
	ps[0]["store"]["t0"] = clock - orchard.GROW; ps[1]["store"]["t0"] = clock - orchard.GROW
	for q in ps: orchard._grow(q)
	for k in 2:
		var c0: int = surv.count(["apple", "pear"][k]); orchard.piece_harvest(ps[k])
		print("OBST gepflanzt %d gepflückt %d, danach: %s" % [68 + k, surv.count(["apple", "pear"][k]) - c0, orchard.piece_prompt(ps[k])])
	await _ka(path + "_gepflanzt2.png", B + Vector3(0, 2.2, 8.5), B + Vector3(0, 1.6, 0), 8.0, 50.0)
	get_tree().quit()

## Blätter zwischen Kamera und Figur: Blick durch eine Baumkrone auf einen Punkt dahinter, mit und ohne Ausdünnen
func _kronetest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	tod = 0.45; _apply_tod()
	var best := -1; var bd := 1e9
	for i in trees.size():
		if not String(trees[i]["path"]).contains("CommonTree"): continue
		var dd: float = trees[i]["t"].origin.distance_to(player.global_position)
		if dd < bd: bd = dd; best = i
	var o: Vector3 = trees[best]["t"].origin
	player.global_position = o + Vector3(0, 0.3, 4.0)
	var c := Camera3D.new(); add_child(c); c.fov = 60.0; c.current = true
	c.global_position = o + Vector3(0, 3.6, -3.5); c.look_at(o + Vector3(0, 1.6, 4.0))
	set_process(false)
	for k in 2:
		RenderingServer.global_shader_parameter_set("player_head", (o + Vector3(0, 1.4, 4.0)) if k == 1 else Vector3(0, -1000, 0))
		await get_tree().create_timer(1.2).timeout
		get_viewport().get_texture().get_image().save_png(path + "_%d.png" % k)
	get_tree().quit()

## Palisade → Steinmauer: ohne Forschung abgelehnt, mit Forschung und Stein ersetzt
func _mauertest() -> void:
	await get_tree().create_timer(1.5).timeout
	var q: Vector3 = player.global_position + Vector3(6, 0, 0); q.y = h(q.x, q.z)
	var p: Dictionary = build.add(27, q, 0.7, {})
	var g: Dictionary = build.add(28, q + Vector3(4, 0, 0), 0.7, {})
	print("MAUER Bedingung ohne Stufe/Forschung: ", build.pal_ok())
	research.done.append(build.PIECE_NEED[10]); settlers.stage = 3
	print("MAUER Bedingung Kleinstadt+Steinmetz: ", build.pal_ok())
	build._pal_up(p); build._pal_up(g)
	var nw: Array = build.placed.filter(func(x): return int(x["id"]) in [10, 11] and (x["pos"] as Vector3).distance_to(q) < 4.1)
	print("MAUER ersetzt: Palisade/Tor weg %s, neu %s, Drehung %.2f" % [not build.placed.has(p) and not build.placed.has(g), nw.map(func(x): return int(x["id"])), float(nw[0]["rot"]) if nw.size() else -1.0])
	get_tree().quit()

## Eis bricht: Eisschollen-Splitter und Spritzer an der Einbruchstelle
func ice_break_fx(at: Vector3) -> void:
	var pr := CPUParticles3D.new(); add_child(pr); pr.global_position = Vector3(at.x, WATER_H + 0.05, at.z)
	pr.one_shot = true; pr.amount = 40; pr.lifetime = 1.4; pr.explosiveness = 0.95
	pr.direction = Vector3.UP; pr.spread = 70.0; pr.initial_velocity_min = 1.5; pr.initial_velocity_max = 3.5; pr.gravity = Vector3(0, -9.0, 0)
	pr.angle_max = 360.0; pr.angular_velocity_min = -300.0; pr.angular_velocity_max = 300.0
	var q := BoxMesh.new(); q.size = Vector3(0.14, 0.03, 0.1)
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.85, 0.93, 1.0, 0.85); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.roughness = 0.1
	q.material = m; pr.mesh = q; pr.emitting = true
	get_tree().create_timer(2.0).timeout.connect(pr.queue_free)

## Tauwetter: Spieler steht auf dem Eis, dann taut es → er bricht ein (Meldung + Splitter), schwimmt danach
func _eisbruch() -> void:
	await get_tree().create_timer(1.5).timeout
	seasons.forced = 3; seasons._last = -1
	await get_tree().create_timer(1.0).timeout
	var lake := Vector3.INF
	for k in 4000:
		var q := Vector3(randf_range(-150, 150), 0, randf_range(-150, 150))
		if h(q.x, q.z) < WATER_H - 1.6 and Vector2(q.x, q.z).length() < SIZE * 0.46 - 10.0: lake = q; break
	player.global_position = Vector3(lake.x, WATER_H + 0.3, lake.z); player.velocity = Vector3.ZERO
	await get_tree().create_timer(1.0).timeout
	print("EISBRUCH Winter: schwimmt %s, auf Eis gemerkt %s" % [player.swimming, player._was_on_ice])
	seasons.forced = 0; seasons.snow = 0.6   # Tauwetter
	await get_tree().create_timer(1.5).timeout
	var splitter := get_children().filter(func(c): return c is CPUParticles3D and c.one_shot).size()
	print("EISBRUCH Tauwetter: schwimmt %s, Splitter-Effekt %d, y unter Wasser %.2f" % [player.swimming, splitter, WATER_H - player.global_position.y])
	get_tree().quit()

## Außen-Varianten: sechs gleiche Wohnhäuser nebeneinander
func _variantentest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45; _apply_tod(); player.visible = false
	var B: Vector3 = player.global_position + Vector3(0, 0, -22); B.y = h(B.x, B.z)
	clear_area(B, 22.0); apply_pad([B.x, B.z, 21.0, B.y, 8.0])
	for k in 6:
		var n: Node3D = load("res://scripts/pieces.gd").make(55); add_child(n)
		n.global_position = B + Vector3(-15.0 + k * 6.0, 0, 0); n.rotation.y = PI
	await get_tree().create_timer(1.5).timeout
	await _ka(path + ".png", B + Vector3(0, 6.0, 20.0), B + Vector3(0, 2.0, 0), 20.0, 60.0)
	get_tree().quit()

## Tierspuren im Schnee: nächstes Tier beobachten
func _spurentest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45; _apply_tod(); seasons.forced = 3; seasons._last = -1
	var best = null; var bd := 1e9
	for c in creatures.list:
		var d: float = c.global_position.distance_to(player.global_position)
		if d < bd and c.global_position.y > WATER_H: bd = d; best = c
	player.global_position = best.global_position + Vector3(4, 0.5, 4)
	await get_tree().create_timer(8.0).timeout
	var fx = get_node("WinterFX")
	print("SPUREN Tier %s, Abdrücke sichtbar %d" % [best.kind, Array(fx._paws["age"]).filter(func(a): return a < 40.0).size()])
	player.velocity = Vector3.ZERO
	Input.action_press("move_f"); await get_tree().create_timer(2.5).timeout; Input.action_release("move_f")
	await get_tree().create_timer(0.3).timeout
	var bi: int = (int(fx._boots["i"]) - 1 + fx.N) % fx.N
	var bp: Vector3 = (fx._boots["mm"] as MultiMesh).get_instance_transform(bi).origin
	print("SPUREN Stiefel gesetzt bis Index %d, letzter bei %s (Spieler %s)" % [bi, bp, player.global_position])
	player.visible = false
	await _ka(path + "_stiefel.png", bp + Vector3(1.4, 2.0, 1.8), bp, 3.0, 55.0)
	var li: int = (int(fx._paws["i"]) - 1 + fx.NP) % fx.NP   # zuletzt gesetzter Abdruck
	var cp: Vector3 = (fx._paws["mm"] as MultiMesh).get_instance_transform(li).origin
	await _ka(path + ".png", cp + Vector3(1.6, 2.2, 2.0), cp, 3.0, 55.0)
	get_tree().quit()


## Besatzung: Burg erobern (Test), Wachen/Schützen/Ritter anwerben, Schützen auf die Mauer, Speichern/Laden
func _besatzungtest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	tod = 0.45; _apply_tod()
	var fi := -1
	for i in realm.places.size(): if realm.places[i]["t"] == "f": fi = i; break
	var pl: Dictionary = realm.places[fi]
	realm._conquer(pl)
	surv.add("coin", 500, false); surv.add("ibar", 20, false); surv.add("gbar", 3, false); surv.add("wood", 30, false); surv.add("fiber", 20, false)
	for k in ["gd", "gd", "ar", "ar", "kn"]: realm.hire_garr(pl, k)
	print("BESATZUNG nach Anwerben: ", realm.garr(pl), " Einheiten ", realm.garr_alive().size(), " Mauerplätze ", pl.get("apts", []).size())
	realm.wl_set(pl, true)
	var perched: int = realm.garr_alive().filter(func(e): return e[0].perch > -1e8).size()
	print("BESATZUNG Schützen auf der Mauer: ", perched)
	var sv: Dictionary = realm.save_state()
	realm.load_state(sv)
	print("BESATZUNG nach Laden: ", realm.garr(pl), " Einheiten ", realm.garr_alive().size(), " oben ", realm.garr_alive().filter(func(e): return e[0].perch > -1e8).size())
	player.global_position = pl["pos"] + Vector3(0, 0.5, 30); player.visible = false
	await get_tree().create_timer(2.0).timeout
	await _ka(path + ".png", pl["pos"] + Vector3(0, 16, 34), pl["pos"] + Vector3(0, 4, 0), 30.0, 55.0)
	get_tree().quit()

## Bewohner eroberter Orte: Aufgaben, Ortslager, Wachstum, Waren holen, umziehen, Wache ausbilden, Speichern
func _bewohnertest() -> void:
	await get_tree().create_timer(1.5).timeout
	var fi := -1
	for i in realm.places.size(): if realm.places[i]["t"] == "f": fi = i; break
	var pl: Dictionary = realm.places[fi]
	realm._conquer(pl)
	var rr: Array = realm.residents(pl)
	print("BEWOHNER nach Eroberung: %d (Platz %d)" % [rr.size(), realm.fac_cap(pl)])
	rr[1].set_meta("fk", "wood"); rr[2].set_meta("fk", "coin")
	for i in 20: realm._res_tick()
	print("BEWOHNER Ortslager nach 20 Takten: ", pl.get("wh", {}))
	var st0: int = int(settlers.stock().get("wood", 0))
	realm.send_goods(pl)
	print("BEWOHNER Waren geholt: Lager leer %s, Holz +%d" % [pl.get("wh", {}).is_empty(), int(settlers.stock().get("wood", 0)) - st0])
	pl["wh"] = {"bread": 40}
	for i in 200: realm._res_tick()
	print("BEWOHNER gewachsen auf %d" % realm.residents(pl).size())
	var n0: int = realm.residents(pl).size()
	realm.hire_garr(pl, "gd")
	print("BEWOHNER zur Wache: Bewohner %d → %d, Wachen %d" % [n0, realm.residents(pl).size(), realm.garr(pl)["gd"]])
	var sv: Dictionary = realm.save_state()
	var fks: Array = realm.residents(pl).map(func(q): return q.get_meta("fk", ""))
	realm.load_state(sv)
	var fks2: Array = realm.residents(pl).map(func(q): return q.get_meta("fk", ""))
	print("BEWOHNER nach Laden gleich: %s (%d)" % [fks == fks2, fks2.size()])
	var r = realm.residents(pl)[0]
	realm.res_menu(r, pl)
	await get_tree().process_frame
	var b: Array = ui.find_children("*", "", true, false).filter(func(x): return x is Label and x.text.contains("umziehen"))
	print("BEWOHNER Menü offen, Umzug-Knopf %s" % (b.size() > 0))
	get_tree().quit()

## Menüzeile anklicken: Label mit dem Titel suchen, im selben Eintrag den Knopf drücken
func _click_row(title: String) -> bool:
	for l in ui.find_children("*", "Label", true, false):
		if not l.text.contains(title) or not l.is_visible_in_tree(): continue
		var n: Node = l
		for i in 6:
			n = n.get_parent()
			if n == null: break
			var bs: Array = n.find_children("*", "Button", true, false)
			if bs.size() > 0: bs[0].pressed.emit(); return true
	return false

## Wanderer-Stärken, Wachen-Rüstung, Wegschicken, Soldat versetzen / zur Wache machen
func _soldtest() -> void:
	await get_tree().create_timer(1.5).timeout
	var w = settlers.spawn({"nm": "Wanderer Test", "male": true, "rec": false}, player.global_position + Vector3(2, 0, 2))
	settlers.recruit_pick(w); await get_tree().process_frame
	print("SOLD Stärken-Fenster: %s" % (ui.find_children("*", "Label", true, false).any(func(l): return l.text.contains("Am besten als"))))
	surv.add("bread", 5, false); _click_row("Anwerben"); await get_tree().process_frame
	print("SOLD angeworben: %s" % w.recruited)
	settlers.put("arm", 1); w.set_job(5)
	await get_tree().create_timer(2.0).timeout
	print("SOLD Rüstung angelegt: %s, LP %d" % [w.ga, int(w.hp)])
	settlers.settler_menu(w); await get_tree().process_frame
	_click_row("Wegschicken"); await get_tree().process_frame; _click_row("Ja, wegschicken"); await get_tree().process_frame
	print("SOLD weggeschickt: Wanderer %s, Rüstung im Lager %d" % [not w.recruited and settlers.list.has(w), int(settlers.stock().get("arm", 0))])
	var fs: Array = []
	for i in realm.places.size(): if realm.places[i]["t"] == "f" and fs.size() < 2: fs.append(i)
	for i in fs: realm._conquer(realm.places[i])
	var a: Dictionary = realm.places[fs[0]]; var b: Dictionary = realm.places[fs[1]]
	surv.add("coin", 300, false); surv.add("wood", 30, false); surv.add("fiber", 20, false)
	realm.hire_garr(a, "ar")
	var u = realm.garr_alive()[0][0]
	realm.sol_menu(u); await get_tree().process_frame
	_click_row("Nach %s versetzen" % b["nm"]); await get_tree().process_frame
	print("SOLD versetzt: %s Schützen %d → %s Schützen %d" % [a["nm"], realm.garr(a)["ar"], b["nm"], realm.garr(b)["ar"]])
	var u2 = realm.garr_alive()[0][0]
	var n0: int = settlers.settlers().size()
	realm.sol_menu(u2); await get_tree().process_frame
	_click_row("Wache in deiner Hauptsiedlung"); await get_tree().process_frame
	print("SOLD zur Wache: Siedler %d → %d (Beruf Wache %s), Besatzung %d" % [n0, settlers.settlers().size(), settlers.settlers().any(func(q): return q.job == 5), realm.garr_alive().size()])
	get_tree().quit()

## Säen-Menü, Schildkröte, Waffenstillstand, Wehrpflicht, Hundestufen, Bergmann + Geleitschutz, Abwerben
func _restetest() -> void:
	await get_tree().create_timer(1.5).timeout
	var fp: Vector3 = player.global_position + Vector3(4, 0, 0); fp.y = h(fp.x, fp.z)
	build.add(3, fp, 0.0)
	var f: Dictionary = build.placed.back()
	surv.add("wheat", 2, false); surv.add("carrot", 2, false)
	var m: String = build.field_use(f); await get_tree().process_frame
	var ok := false
	for l in ui.find_children("*", "Label", true, false): if l.text == "Was willst du säen?": ok = true
	_click_row(surv.NM["carrot"]); await get_tree().process_frame
	print("RESTE Säen-Menü %s, gesät: %s" % [ok and m == "", f["store"].get("c", "")])
	# Schildkröte
	realm._spawn_soldier(player.global_position + Vector3(0, 0, 3)); var u = realm.army.back(); realm.set_army_mode(0)
	realm.squads[0]["form"] = 4; realm.squads[0]["o"] = realm.O_FOLLOW
	var h0: float = u.hp; u.take_damage(10.0, null)
	print("RESTE Schildkröte: Schaden %.1f (statt 10)" % (h0 - u.hp))
	# Waffenstillstand
	var fi := -1
	for i in realm.places.size(): if realm.places[i]["t"] == "f": fi = i; break
	diplomacy.declare_war(fi); surv.add("coin", 200, false)
	diplomacy.make_truce(fi)
	print("RESTE Waffenstillstand: feindlich %s (vorher Krieg)" % diplomacy.hostile(fi))
	# Wehrpflicht
	var m0: float = realm.edict_mood(); realm.ed["wpf"] = 1
	print("RESTE Wehrpflicht: Stimmung %.0f → %.0f" % [m0, realm.edict_mood()])
	# Hund
	var dg = creatures.spawn("hund", player.global_position + Vector3(2, 0, -2)); creatures.tame(dg, true)
	for i in 30: creatures.dog_xp(dg, 1.0)
	print("RESTE Hund: Stufe %d, Leben %d" % [dg.get_meta("dlv", 1), int(dg.hp)])
	# Bergmann + Geleitschutz
	caves.caves[0]["seen"] = true
	var mi = settlers.spawn({"nm": "Bergi", "male": true, "rec": true}, caves.caves[0]["door"] + Vector3(3, 0, 0)); mi.set_job(15)
	var es = settlers.spawn({"nm": "Schutzi", "male": true, "rec": true}, caves.caves[0]["door"] + Vector3(4, 0, 0)); es.set_job(16)
	await get_tree().create_timer(8.0).timeout
	print("RESTE Bergmann unten %s, Geleitschutz unten %s" % [mi.cave_t > 0.0, es.cave_t > 0.0])
	mi.cave_t = 0.05; await get_tree().create_timer(0.5).timeout
	print("RESTE Bergmann zurück mit %s, Geleitschutz sichtbar %s" % [mi.carry, es.visible])
	# Abwerben
	var vi := -1
	for i in realm.places.size(): if realm.places[i]["t"] == "v" and not realm.places[i]["own"]: vi = i; break
	var vp: Dictionary = realm.places[vi]
	var bauer = vp["npcs"].filter(func(q): return is_instance_valid(q) and not q.trader and not String(q.nm).begins_with("Vorsteher"))[0]
	for q in settlers.list: if is_instance_valid(q) and q.has_meta("vguard") and q.villager == vp["nm"]: q.position += Vector3(200, 0, 0)
	player.global_position = bauer.position + Vector3(1, 0.5, 0)
	settlers.put("bread", 0)
	es.set_job(0); settlers.list.erase(es); es.queue_free()   # Platz frei machen
	realm.poach(bauer, vp)
	print("RESTE abgeworben: %s (Platz %d/%d, Münzen %d)" % [bauer.recruited, settlers.settlers().size(), settlers.capacity(), surv.count("coin")])
	get_tree().quit()

## Bilder: Schleichen hinter Gegner (?), Ausschalten (3 Momente), Menüs
func _snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func _schleichbild(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	surv.give_tool("knife")
	var o: Vector3 = player.global_position + Vector3(14, 0, 10); o.y = h(o.x, o.z)
	var c = creatures.spawn("bandit", o); c.home = o
	stealth.sneak = true
	_place_player(o + Vector3(0, 0, -3.0))
	player.yaw = PI; player.pitch = -0.25; player.model_yaw = PI
	await _hold(c, o, 0.0, 1.2)
	c.aware = 0.6; stealth._icon(c)
	await _hold(c, o, 0.0, 0.6)
	await _snap(path + "_1.png")
	_place_player(o + Vector3(0, 0, -1.2)); await _hold(c, o, 0.0, 0.3)
	c.aware = 0.0; stealth._icon(c)
	stealth.takedown(c)
	var want := [0.2, 0.4, 0.55, 0.9, 1.3, 1.75, 2.0, 2.3]
	var k := 0; var guard := 0
	while k < want.size() and guard < 6000:
		guard += 1
		await get_tree().process_frame
		var va: AnimationPlayer = c.human.anim if c.human else null
		if va == null or va.current_animation != "td_vic": continue
		if va.current_animation_position >= want[k] or (k == want.size() - 1 and not va.is_playing()):
			await _snap(path + "_td%d.png" % k); k += 1
	# Alarm-Zeichen
	var c2 = creatures.spawn("bandit", o + Vector3(3, 0, 4)); c2.home = c2.position
	c2.aware = 1.2; c2.alert = true; stealth._icon(c2)
	await get_tree().create_timer(1.5).timeout; await _snap(path + "_5.png")
	# Menüs
	var fi := -1
	for i in realm.places.size(): if realm.places[i]["t"] == "f": fi = i; break
	var pl: Dictionary = realm.places[fi]; realm._conquer(pl)
	realm.res_menu(realm.residents(pl)[0], pl); await get_tree().create_timer(0.4).timeout; await _snap(path + "_m1.png"); ui.close_window()
	var w = settlers.spawn({"nm": "Wanderer Hans", "male": true, "rec": false}, player.global_position + Vector3(2, 0, 2))
	settlers.recruit_pick(w); await get_tree().create_timer(0.4).timeout; await _snap(path + "_m2.png"); ui.close_window()
	surv.add("wheat", 2, false); surv.add("carrot", 2, false); surv.add("pumpkin", 1, false)
	var fp: Vector3 = player.global_position + Vector3(4, 0, 0); fp.y = h(fp.x, fp.z)
	build.add(3, fp, 0.0); build.field_use(build.placed.back()); await get_tree().create_timer(0.4).timeout; await _snap(path + "_m3.png"); ui.close_window()
	var u = realm._spawn_soldier(player.global_position + Vector3(2, 0, 0))
	realm.sol_menu(u); await get_tree().create_timer(0.4).timeout; await _snap(path + "_m4.png"); ui.close_window()
	var dg = creatures.spawn("hund", player.global_position + Vector3(2, 0, -2)); creatures.tame(dg, true)
	dog_menu(dg); await get_tree().create_timer(0.4).timeout; await _snap(path + "_m5.png"); ui.close_window()
	get_tree().quit()

## Titel hochkant, dann gedreht (iPhone quer)
func _drehbild(path: String) -> void:
	await get_tree().create_timer(3.0).timeout
	title.show_title(); await get_tree().create_timer(4.0).timeout
	await _snap(path + "_hoch.png")
	get_window().size = Vector2i(1280, 590); await get_tree().create_timer(2.0).timeout
	await _snap(path + "_quer.png")
	get_tree().quit()

## Nachprüfungen: Truppenausbildung im Kampf, Bewohner-Umzug, Abwerben erwischt, Karawane, Kürbis-Sperre
func _pruefetest() -> void:
	await get_tree().create_timer(1.5).timeout
	var o: Vector3 = player.global_position + Vector3(40, 0, -30); o.y = h(o.x, o.z)
	var dmgs := []
	_place_player(o + Vector3(0, 0, -7)); surv.god = true
	for lv in [0, 4]:
		realm.troop["d"] = lv
		var u = realm._spawn_soldier(o); realm.set_army_mode(1)
		var b = creatures.spawn("bandit", o + Vector3(1.2, 0, 0)); b.home = b.position
		b.spec = b.spec.duplicate(); b.spec["dmg"] = 0.0; b.hp = 5000.0; b.aggro = true
		await get_tree().create_timer(8.0).timeout
		dmgs.append(5000.0 - b.hp)
		creatures.remove(b); realm.army.erase(u); creatures.remove(u)
	print("PRUEF Truppenausbildung Schaden: Stufe 0 → %.0f, Stufe 4 → %.0f" % dmgs)
	realm.troop["h"] = 2
	var u2 = realm._spawn_soldier(o); var hh: float = u2.hp; u2.take_damage(30.0, null)
	print("PRUEF Truppenausbildung Leben: 30 Schaden → %.1f" % (hh - u2.hp))
	# Bewohner zieht um
	var fi := -1
	for i in realm.places.size(): if realm.places[i]["t"] == "f": fi = i; break
	var pl: Dictionary = realm.places[fi]; realm._conquer(pl)
	var r = realm.residents(pl)[0]; var n0: int = settlers.settlers().size()
	realm.res_menu(r, pl); await get_tree().process_frame
	_click_row("In die Hauptsiedlung umziehen"); await get_tree().process_frame
	print("PRUEF Umzug: Siedler %d → %d, im Ort noch %d, %s ist Siedler %s" % [n0, settlers.settlers().size(), realm.residents(pl).size(), r.nm, r.recruited])
	# Karawane mit Waren
	var sp: Vector3 = settlers.base() + Vector3(5, 0, 5); sp.y = h(sp.x, sp.z)
	if settlers._stock_piece() == null: build.add(19, sp, 0.0)
	pl["wh"] = {"wood": 12}
	realm.send_goods(pl)
	print("PRUEF Karawane unterwegs: %d, Ortslager leer %s, Lager-Bauteil da %s" % [realm.goods_cars.size(), pl["wh"].is_empty(), settlers._stock_piece() != null])
	if not realm.goods_cars.is_empty():
		var c = realm.goods_cars[0][0]; var w0: int = int(settlers.stock().get("wood", 0))
		c.global_position = settlers.base() + Vector3(2, 0, 0)
		await get_tree().create_timer(0.5).timeout
		print("PRUEF Karawane angekommen: Holz +%d" % (int(settlers.stock().get("wood", 0)) - w0))
	# Kürbis gesperrt
	surv.add("pumpkin", 1, false); surv.add("wheat", 1, false)
	var fp: Vector3 = player.global_position + Vector3(4, 0, 0); fp.y = h(fp.x, fp.z)
	build.add(3, fp, 0.0); var f: Dictionary = build.placed.back()
	build.field_use(f); await get_tree().process_frame
	var pk: Array = ui.find_children("*", "Label", true, false).filter(func(l): return l.text.contains("🔒") and l.is_visible_in_tree())
	var pb: Array = pk[0].get_parent().get_parent().find_children("*", "Button", true, false) if pk.size() > 0 else []
	print("PRUEF Kürbis gesperrt: Schloss %s, Knopf aus %s" % [pk.size() > 0, pb.size() > 0 and pb[0].disabled])
	ui.close_window()
	# Abwerben erwischt
	var vi := -1
	for i in realm.places.size():
		if realm.places[i]["t"] == "v" and not realm.places[i]["own"] and settlers.list.any(func(q): return is_instance_valid(q) and q.has_meta("vguard") and q.villager == realm.places[i]["nm"]): vi = i; break
	if vi < 0:
		for i in realm.places.size(): if realm.places[i]["t"] == "v" and not realm.places[i]["own"]: vi = i; break
		var gq = settlers.spawn({"nm": "Wache Test", "male": true, "rec": false, "look": {"male": true, "role": "wache"}}, realm.places[vi]["pos"] + Vector3(3, 0, 3))
		gq.villager = realm.places[vi]["nm"]; gq.wander_home = realm.places[vi]["pos"]; gq.set_meta("vguard", true); gq.hp = 70.0
	var vp: Dictionary = realm.places[vi]
	var g = settlers.list.filter(func(q): return is_instance_valid(q) and q.has_meta("vguard") and q.villager == vp["nm"])
	var bauer = vp["npcs"].filter(func(q): return is_instance_valid(q) and not q.trader and not String(q.nm).begins_with("Vorsteher"))[0]
	print("PRUEF Dorfwachen in %s: %d" % [vp["nm"], g.size()])
	if g.size() > 0:
		var gg = g[0]
		_place_player(gg.position + Vector3(sin(gg.yaw), 0, cos(gg.yaw)) * 5.0)
		surv.add("coin", 50, false)
		for q in settlers.list: if q.recruited and q.job != 5 and settlers.settlers().size() >= settlers.capacity(): q.set_job(0); settlers.list.erase(q); q.queue_free(); break
		surv.god = false; var hp0: float = surv.hp
		realm.poach(bauer, vp)
		await get_tree().create_timer(4.0).timeout
		print("PRUEF Abwerben erwischt: Wache jagt %s, Bauer bleibt %s, Leben %.0f → %.0f" % [gg.has_meta("chase"), not bauer.recruited, hp0, surv.hp])
	get_tree().quit()

## Schleichen: Sichtkegel, Hindernis, Hören, Alarm, leises Ausschalten
func _hold(c, at: Vector3, yw: float, sec: float) -> void:
	var t := 0.0
	while t < sec:
		c.position = at; c.yaw = yw; c.speed = 0.0
		await get_tree().physics_frame
		t += get_physics_process_delta_time()

func _place_player(p: Vector3) -> void:
	player.global_position = Vector3(p.x, h(p.x, p.z) + 0.1, p.z); player.velocity = Vector3.ZERO

func _schleichtest() -> void:
	await get_tree().create_timer(1.5).timeout
	surv.give_tool("knife")
	var o: Vector3 = player.global_position + Vector3(30, 0, 30)
	o.y = h(o.x, o.z)
	var c = creatures.spawn("bandit", o); c.home = o
	var yw := 0.0   # schaut nach +Z
	stealth.sneak = true
	_place_player(o + Vector3(0, 0, -8))   # hinter ihm
	await _hold(c, o, yw, 2.5)
	print("SCHLEICH hinten, schleichend: Verdacht %.2f, Alarm %s" % [c.aware, c.alert])
	stealth.sneak = false
	_place_player(o + Vector3(0, 0, 9))   # vor ihm
	await _hold(c, o, yw, 1.5)
	print("SCHLEICH vorne 9 m: Verdacht %.2f, Alarm %s" % [c.aware, c.alert])
	# zurücksetzen, Mauer dazwischen
	c.aware = 0.0; c.alert = false; c.aggro = false; c._lost_t = 99.0
	var wp: Vector3 = o + Vector3(0, 0, 4); wp.y = h(wp.x, wp.z)
	build.add(10, wp, 0.0); build.add(10, wp + Vector3(2.4, 0, 0), 0.0); build.add(10, wp + Vector3(-2.4, 0, 0), 0.0)
	await get_tree().physics_frame
	_place_player(o + Vector3(0, 0, 8))
	await _hold(c, o, yw, 2.0)
	print("SCHLEICH hinter Mauer: Verdacht %.2f, Alarm %s" % [c.aware, c.alert])
	for k in 3: build.demolish(build.placed.size() - 1)
	# Hören: rennt hinter ihm vorbei
	c.aware = 0.0; c.alert = false; c._lost_t = 99.0
	_place_player(o + Vector3(0, 0, -7)); player.velocity = Vector3(5, 0, 0)
	c._st_t = 0.0
	creatures.list.has(c)
	var t := 0.0
	while t < 0.5:
		c.position = o; c.yaw = yw; player.velocity = Vector3(5, 0, 0)
		await get_tree().physics_frame; t += get_physics_process_delta_time()
	print("SCHLEICH rennt hinter ihm: Verdacht %.2f (gehört: ≥0,55)" % c.aware)
	# leises Ausschalten
	c.aware = 0.0; c.alert = false; c._lost_t = 99.0; player.velocity = Vector3.ZERO
	var c2 = creatures.spawn("bandit", o + Vector3(6, 0, 0)); c2.home = c2.position
	stealth.sneak = true
	_place_player(o + Vector3(0, 0, -1.2))
	await _hold(c, o, yw, 0.3)
	var tg = stealth.takedown_target()
	print("SCHLEICH Ziel zum Ausschalten: %s" % (tg == c))
	stealth.takedown(c)
	await get_tree().create_timer(3.0).timeout
	print("SCHLEICH Anim: ", c.human.cur if c.human else c.cur_anim, " Zustand ", c.state, " Tempo ", c.human.anim.speed_scale if c.human else 0.0)
	print("SCHLEICH ausgeschaltet: tot %s, Spieler frei %s, Zeit normal %s, Nachbar misstrauisch %.2f" % [not c.alive(), player.cine_t <= 0.0, Engine.time_scale == 1.0, c2.aware])
	get_tree().quit()

## Wache: halten / folgen / Posten; Menü öffnen; wegschicken
func _wachentest() -> void:
	await get_tree().create_timer(1.5).timeout
	var s = settlers.spawn({"nm": "Testwache", "male": true, "rec": true}, player.global_position + Vector3(3, 0, 3))
	s.set_job(5)
	var hp: Vector3 = player.global_position + Vector3(12, 0, 0); hp.y = h(hp.x, hp.z)
	s.gmode = 2; s.hold_pos = hp
	await get_tree().create_timer(8.0).timeout
	print("WACHE halten: Abstand zum Platz %.1f m" % Vector2(s.position.x - hp.x, s.position.z - hp.z).length())
	s.gmode = 1; player.global_position += Vector3(-15, 0, 0)
	await get_tree().create_timer(10.0).timeout
	print("WACHE folgen: Abstand zum Spieler %.1f m" % Vector2(s.position.x - player.global_position.x, s.position.z - player.global_position.z).length())
	s.gmode = 1
	player.global_position = settlers.base() + Vector3(80, 0, 0); player.global_position.y = h(player.global_position.x, player.global_position.z) + 0.5
	await get_tree().create_timer(14.0).timeout
	print("WACHE folgt außerhalb, bleibt Siedler: %s, Abstand zum Gefolge-Platz %.1f m, Gefolge %d/%d" % [settlers.list.has(s) and s.job == 5, s.position.distance_to(realm.follower_slot(s)), realm.follow_n(), realm.army_cap()])
	s.take_damage(40.0, null)
	print("WACHE verletzt: folgt nicht mehr %s" % (s.hurt > 0.0 and s.gmode == 0))
	s.set_job(0)   # Testwache aus dem Weg: sonst nimmt sie den Turm
	# Wachturm: Wache läuft hin, steigt hinauf, schießt, steigt im Rang
	var b0: Vector3 = settlers.base(); player.global_position = b0 + Vector3(0, 0.5, -6)
	var tp := b0 + Vector3(10, 0, 0); tp.y = h(tp.x, tp.z)
	build.add(4, tp, 0.0)
	var g = settlers.list.filter(func(q): return is_instance_valid(q) and q.job == 5 and q != s)
	g = g[0] if g.size() > 0 else null
	if g == null:
		g = settlers.spawn({"nm": "Turmwache", "male": true, "rec": true}, b0 + Vector3(2, 0, 2)); g.set_job(5)
	g.gmode = 0; if diplomacy: diplomacy.follow = false
	await get_tree().create_timer(12.0).timeout
	print("WACHE Turm: oben %s (Höhe über Boden %.1f m)" % [g.perch > -1e8, g.position.y - h(g.position.x, g.position.z)])
	g.xp = 13
	for i in 3:
		var w = creatures.spawn("wolf", tp + Vector3(14 + i, 0, 4)); w.hp = 3.0
	await get_tree().create_timer(10.0).timeout
	print("WACHE Turm: Rang %d (xp %d), schadenmal %.2f" % [g.rank(), g.xp, g.rank_mul()])
	realm.ring = {"r": 26.0, "lv": 2, "c": [b0.x, b0.z]}; realm._ring_build()
	var g2 = settlers.spawn({"nm": "Mauerwache", "male": true, "rec": true}, b0 + Vector3(-3, 0, 3)); g2.set_job(5)
	await get_tree().create_timer(25.0).timeout
	print("WACHE Mauer: %d Posten, auf dem Wehrgang %s (%.1f m hoch)" % [realm.ring_walk.size(), g2.perch > -1e8 and String(g2.post["k"]).begins_with("w"), g2.position.y - h(g2.position.x, g2.position.z)])
	get_tree().quit()

## Gehege-Menü: kaufen, schlachten, verkaufen, herausführen, Hirte
func _gehegetest() -> void:
	await get_tree().create_timer(1.5).timeout
	var q: Vector3 = player.global_position + Vector3(8, 0, 0); q.y = h(q.x, q.z)
	var p: Dictionary = build.add(20, q, 0.0, {})
	surv.add("coin", 200, false)
	farm.menu(p)
	var st: Dictionary = p["store"]
	for k in 5: st["an"] = st.get("an", []) + ["schaf"]
	var m0: int = surv.count("meat")
	st["hirt"] = true; st["br"] = 0.0
	await get_tree().create_timer(1.5).timeout
	print("GEHEGE Hirte: Schafe %d (soll 3), Fleisch im Lager +%d" % [(st["an"] as Array).count("schaf"), int(settlers.stock().get("meat", 0))])
	var c = creatures.spawn("wildschaf", player.global_position + Vector3(-3, 0, 0))
	surv.add("berry", 2, false); lure(c)
	print("GEHEGE angelockt: ", c.has_meta("lured"))
	player.global_position = q + Vector3(0, 0.5, 0)
	await get_tree().create_timer(8.0).timeout
	print("GEHEGE Schaf im Gehege: ", (st["an"] as Array).count("schaf"), " Tier noch da: ", is_instance_valid(c) and creatures.list.has(c), " Abstand ", c.position.distance_to(q) if is_instance_valid(c) else -1.0, " state ", c.state if is_instance_valid(c) else "")
	get_tree().quit()

# ---------------- Tiere anlocken und Hundemenü (Web lure / dogMenu) ----------------
const LURE := {"wildschaf": "schaf", "huhn": "huhn"}
func _food_item() -> String:
	for k in ["berry", "carrot", "wheat", "apple", "pear", "bread"]: if surv.count(k) > 0: return k
	return ""

func lure(c) -> void:
	if not build.placed.any(func(q): return int(q["id"]) == 20): return toast("Baue erst ein Gehege, dann kannst du Tiere hineinführen.")
	var f := _food_item()
	if f == "": return toast("Du brauchst 1 Nahrung (Beeren, Karotte, Weizen …) zum Anlocken.")
	surv.inv[f] -= 1; surv.changed.emit()
	c.set_meta("lured", true); c.state = "idle"
	toast("%s folgt dir! Führe es ins Gehege." % c.spec.get("nm", c.kind))

## Angelockte Tiere, die im Gehege ankommen, werden Gehege-Tiere (jede Sekunde geprüft)
var _lure_t := 0.0
func _lure_tick(dt: float) -> void:
	if creatures == null or build == null or farm == null: return
	_lure_t -= dt
	if _lure_t > 0.0: return
	_lure_t = 1.0
	for c in creatures.list.duplicate():
		if not is_instance_valid(c) or not c.has_meta("lured") or not c.alive(): continue
		for q in build.placed:
			if int(q["id"]) != 20 or (q["pos"] as Vector3).distance_to(c.position) > 6.0: continue   # am Zaun angekommen reicht (Gehege 8×8 m)
			var an: Array = q["store"].get("an", [])
			var kd: String = LURE[c.kind]
			if an.size() >= farm.MAX_AN or (not kd in an and farm.species(an).size() >= farm.MAX_SP): toast("Das Gehege ist voll."); break
			an.append(kd); q["store"]["an"] = an; farm._sync(q, farm._key(q)); creatures.remove(c)
			toast("%s lebt jetzt im Gehege." % farm.KIND[kd]["nm"]); break

func dog_menu(d) -> void:
	var lv := int(d.get_meta("dlv", 1)); var mx: float = creatures.dog_max(d)
	var body: VBoxContainer = ui.window("%s · Stufe %d" % [String(d.spec.get("nm", "Dein Hund")), lv], "_farm", 600.0, ("%d/%d EP · " % [int(d.get_meta("dxp", 0.0)), creatures.dog_need(lv)] if lv < 10 else "max · ") + "Leben %d / %d · wird stärker, wenn er mitkämpft" % [int(d.hp), int(mx)])
	var dm: int = int(d.get_meta("dmode", 0))
	for m in [[0, "Folgt", "Folgt dir und verteidigt dich"], [1, "Bleibt", "Wartet hier und verteidigt die Stelle"], [2, "Angriff", "Greift Feinde in der Nähe von selbst an"], [3, "Passiv", "Folgt dir, kämpft aber nie"]]:
		var mm: int = m[0]
		body.add_child(ui.card_row("_farm", ("✔ " if dm == mm else "") + m[1], m[2], {}, "Wählen", true, func():
			d.set_meta("dmode", mm)
			if mm == 1: d.set_meta("stay", d.position)
			else: d.remove_meta("stay")
			toast("Dein Hund: %s." % m[1]); ui.close_window()))
	var full: bool = d.hp >= mx - 0.1
	var fi := _food_item()
	var can: bool = surv.count("bone") > 0 or (fi != "" and surv.count(fi) >= 2)
	body.add_child(ui.card_row("_farm", "Füttern", "Heilt ihn komplett (1 Knochen oder 2 Nahrung)" if not full else "Er ist schon gesund.", {}, "Füttern", can and not full, func():
		if surv.count("bone") > 0: surv.inv["bone"] -= 1
		else: surv.inv[fi] -= 2
		surv.changed.emit(); d.hp = mx; creatures.dog_xp(d, 1.0); toast("Dein Hund frisst zufrieden und ist wieder fit."); ui.close_window()))


## Test Arbeitsstädte: Erzeugung, Wachen besiegen, plündern/erobern/niederbrennen, Produktion, Palisade, Speichern/Laden, Bilder
func _arbeitstest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var WT = load("res://scripts/worktowns.gd")
	surv.god = true   # Test: nicht sterben
	var ws: Array = realm.places.filter(func(p): return p.has("work"))
	print("ARB Städte: ", ws.size(), " Reiche: ", realm.realms.size())
	for p in ws: print("ARB  %s (%s) Reich %d bei %s Wachen %d" % [p["nm"], p["work"], int(p["realm"]), str(Vector3i(p["pos"])), p["guards"].size()])
	tod = 0.45
	if path != "" and DisplayServer.get_name() != "headless":   # Bilder je Typ
		for kind in ["mine", "wood", "fish", "farm"]:
			var arr := ws.filter(func(p): return p["work"] == kind)
			if arr.is_empty(): continue
			var c: Vector3 = arr[0]["pos"]
			var a0: float = float(arr[0]["a0"])
			var ta: float = {"mine": a0, "wood": a0 + 0.4, "farm": a0 + 0.12, "fish": 0.0}[kind]
			var tg: Vector3 = c + Vector3(cos(ta), 0, sin(ta)) * 9.0
			if kind == "fish": tg = arr[0].get("dock", c)
			var cp := c + (tg - c).normalized() * (6.0 if kind == "farm" else (0.55 * c.distance_to(tg) if kind == "fish" else -3.0))   # vom Ortsplatz auf den Arbeitsplatz schauen
			if kind == "fish":   # von der Seite auf den Steg
				var dd := (tg - c).normalized(); cp = tg - dd * 3.0 + Vector3(-dd.z, 0, dd.x) * 6.0
			player.global_position = Vector3(cp.x, h(cp.x, cp.z) + 0.3, cp.z)
			player.yaw = atan2(-(tg.x - cp.x), -(tg.z - cp.z))
			creatures.process_mode = Node.PROCESS_MODE_DISABLED; settlers.process_mode = Node.PROCESS_MODE_DISABLED   # Bild ohne Kampf/Verdeckung
			for g in creatures.list: if is_instance_valid(g): g.visible = g.position.distance_to(c) > 45.0
			for q in settlers.list: if is_instance_valid(q): q.visible = q.position.distance_to(c) > 45.0
			surv.hp = 100.0
			player.pitch = -0.45; player.cam_dist = 6.0
			await get_tree().create_timer(2.5).timeout
			_shot(path + "_" + kind + ".png")
		creatures.process_mode = Node.PROCESS_MODE_INHERIT; settlers.process_mode = Node.PROCESS_MODE_INHERIT
	var mine: Dictionary = ws.filter(func(p): return p["work"] == "mine")[0]
	var wood: Dictionary = ws.filter(func(p): return p["work"] == "wood")[0]
	var farm: Array = ws.filter(func(p): return p["work"] == "farm")
	# Feind-Lager füllt sich
	for i in 10: WT.tick(realm, 14.0)
	print("ARB Lager Mine nach 140 s: ", mine["stock"])
	# Wachen besiegen → Entscheidung
	for g in mine["guards"].duplicate(): if is_instance_valid(g) and g.alive(): g.die(player)
	await get_tree().process_frame
	print("ARB Mine schutzlos: ", mine.get("open", false), " eigen: ", mine["own"])
	realm.villager_talk(mine["foreman"]); await get_tree().process_frame
	ui.close_window()
	var c0: int = surv.count("coin"); var o0: int = surv.count("ore")
	WT.plunder(realm, mine)
	print("ARB Plündern: +Münzen %d +Erz %d Lager jetzt %s gesperrt %s" % [surv.count("coin") - c0, surv.count("ore") - o0, str(mine["stock"]), str(float(mine["pu"]) > clock)])
	for i in 4: WT.tick(realm, 14.0)
	print("ARB Mine liefert nach Plündern: ", mine["stock"])
	# Holzlager erobern
	for g in wood["guards"].duplicate(): if is_instance_valid(g) and g.alive(): g.die(player)
	await get_tree().process_frame
	WT.conquer(realm, wood)
	print("ARB Holz erobert: eigen %s Arbeiter %d" % [str(wood["own"]), realm.residents(wood).size()])
	for i in 10: WT.tick(realm, 14.0)
	print("ARB Holz-Ortslager nach 140 s: ", wood.get("wh", {}))
	realm.villager_talk(wood["foreman"]); await get_tree().process_frame
	ui.close_window()
	surv.add("wood", 200); surv.add("stone", 50); surv.add("coin", 150)
	WT.start_palisade(realm, wood)
	var steps := 0
	while not wood["pal"].get("done", false) and steps < 200: WT.tick(realm, 14.0); steps += 1
	print("ARB Palisade fertig nach %d Takten (%.0f s), Pfähle-Hindernisse %d" % [steps, steps * 14.0, (wood.get("palobs", []) as Array).size()])
	if path != "" and DisplayServer.get_name() != "headless":
		var c2: Vector3 = wood["pos"]; var cp2 := c2 + Vector3(0, 0, 26)
		player.global_position = Vector3(cp2.x, h(cp2.x, cp2.z) + 0.3, cp2.z); player.yaw = 0.0
		await get_tree().create_timer(2.5).timeout
		_shot(path + "_palisade.png")
	# Gutshof niederbrennen
	if not farm.is_empty():
		var f: Dictionary = farm[0]
		for g in f["guards"].duplicate(): if is_instance_valid(g) and g.alive(): g.die(player)
		await get_tree().process_frame
		WT.burn(realm, f)
		print("ARB Hof verbrannt: %s Bewohner %d Wachen %d" % [str(f["burned"]), f["npcs"].size(), f["guards"].size()])
		if path != "" and DisplayServer.get_name() != "headless":
			var c3: Vector3 = f["pos"]; var a3: float = float(f["a0"]); var cp3 := c3 - Vector3(cos(a3), 0, sin(a3)) * 16.0
			player.global_position = Vector3(cp3.x, h(cp3.x, cp3.z) + 0.3, cp3.z); player.yaw = atan2(-(c3.x - cp3.x), -(c3.z - cp3.z))
			await get_tree().create_timer(3.0).timeout
			_shot(path + "_verbrannt.png")
	# Speichern/Laden
	var sv: Array = WT.save(realm)
	var wi: int = realm.places.find(wood)
	wood["pal"] = {}; wood["stock"] = {}
	WT.load_state(realm, sv)
	print("ARB Laden: Palisade wieder da %s, Mine gesperrt %s" % [str(wood["pal"].get("done", false)), str(float(mine["pu"]) > clock)])
	print("ARB Reichskrieg-Abwehr mit Palisade: Bonus aktiv %s (Index %d)" % [str(wood.get("pal", {}).get("done", false)), wi])
	# Lieferkarren: Feind-Stadt mit voller Kammer schickt Karren samt Wachen; überfallen → Beute
	var ks: Array = ws.filter(func(p): return not p["own"] and not p.get("open", false) and not p.get("burned", false) and WT._cart_goal(realm, p) != null and p["work"] != "fish")
	if not ks.is_empty():
		var kp: Dictionary = ks[0]
		kp["stock"] = {"stone": 20, "ore": 10}; kp["cart_t"] = 0.0; kp["pu"] = -1.0
		WT.tick(realm, 1.0)
		var kc: Dictionary = kp.get("cart", {})
		print("ARB Karren los: %s Wachen %d Lager jetzt %s" % [str(not kc.is_empty()), kc.get("esc", []).size(), str(kp["stock"])])
		if not kc.is_empty():
			var p0: Vector3 = kc["c"].global_position
			player.global_position = p0 + Vector3(0, 60, 0)   # weit weg (Fern-Ticks), damit die Wachen nicht kämpfen
			await get_tree().create_timer(8.0).timeout
			if not is_instance_valid(kc["c"]): print("ARB Karren schon weg"); return
			print("ARB Karren fährt: %.1f m, Wachen dabei %s" % [p0.distance_to(kc["c"].global_position), str(kc["esc"].all(func(e): return e.global_position.distance_to(kc["c"].global_position) < 9.0))])
			var ksv: Dictionary = WT.save(realm)[realm.places.find(kp)]
			print("ARB Speichern zählt Karrenware: ", ksv["st"])
			if path != "" and DisplayServer.get_name() != "headless":
				var cc: Vector3 = kc["c"].global_position; var fw: Vector3 = (kc["c"].home - cc).normalized()
				var fwc: Vector3 = Vector3(sin(kc["c"].yaw), 0, cos(kc["c"].yaw)); cc -= fwc * 1.7
				var pp: Vector3 = cc + Vector3(-fwc.z, 0, fwc.x) * 6.0
				surv.hp = 100.0
				creatures.process_mode = Node.PROCESS_MODE_DISABLED
				player.global_position = Vector3(pp.x, h(pp.x, pp.z) + 0.3, pp.z); player.yaw = atan2(-(cc.x - pp.x), -(cc.z - pp.z)); player.pitch = -0.3
				await get_tree().create_timer(2.0).timeout
				_shot(path + "_karren.png")
				creatures.process_mode = Node.PROCESS_MODE_INHERIT
			player.global_position = kc["c"].global_position + Vector3(3, 0, 0)
			var s0: int = surv.count("stone")
			for e in kc["esc"].duplicate(): e.die(player)
			kc["c"].die(player)
			await get_tree().process_frame; await get_tree().process_frame
			print("ARB Karren überfallen: +Stein %d, Karren weg %s" % [surv.count("stone") - s0, str(not kp.has("cart"))])
	surv.god = false
	print("ARB FERTIG")
	get_tree().quit()

func _bugtest(m: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var t = load("res://scripts/bugtest.gd").new(); add_child(t); await t.run(self, m)
	get_tree().quit()

## Bilder aller Lager (schräg und auf Augenhöhe) und Prüfung, ob Teile schweben: --lagerbild=<pfad>
func _lagerbild(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	if path == "speichern":   # Ladetest: Boden ebnen, speichern, dann mit --lagerbild=laden ohne --seed dieselbe Lage?
		var tf: Dictionary = trees.filter(func(t): return t["alive"])[0]   # genau ein gefällter Baum
		tf["alive"] = false; tf["back"] = clock + 900.0; tf["stump"] = _stump(tf["t"])
		for k in 25:
			var pp := Vector3(cos(k * 2.4) * (30.0 + k * 8.0), 0, sin(k * 2.4) * (30.0 + k * 8.0))
			if h(pp.x, pp.z) > WATER_H + 1.0: apply_pad([pp.x, pp.z, 6.0, snappedf(h(pp.x, pp.z) + 1.0, 0.5)])
		surv.save_game()
	surv.god = true; tod = 0.4; _apply_tod()
	var all := []
	for i in goblins.camps.size(): all.append(["goblin%d" % i, goblins.camps[i]])
	for i in creatures.camps.size(): all.append(["bandit%d" % i, creatures.camps[i]])
	for e in all:
		var c: Vector3 = e[1]["pos"]; var bad := 0
		for n in e[1]["node"].get_children():
			if n is Node3D and n.position.y < 0.6 and absf(h(c.x + n.position.x, c.z + n.position.z) - c.y - n.position.y) > 0.05: bad += 1
		var hs := []
		for k in 48: hs.append(h(c.x + cos(k * TAU / 16.0) * (3.0 + k / 16 * 4.0), c.z + sin(k * TAU / 16.0) * (3.0 + k / 16 * 4.0)))
		var tri := 0
		for m in e[1]["node"].find_children("*", "MeshInstance3D", true, false): if m.mesh: tri += m.mesh.get_faces().size() / 3
		print("LAGER %s bei %s · Teile daneben %d · Boden uneben %.2f m · %d Dreiecke" % [e[0], c, bad, hs.max() - hs.min(), tri])
	if DisplayServer.get_name() != "headless":
		ui.visible = false
		for e in all.slice(0, 2) + all.slice(goblins.camps.size(), goblins.camps.size() + 2):
			var c: Vector3 = e[1]["pos"]; var d := Vector3(0, 0, 1)
			player.global_position = c + Vector3(20, 0, 0); player.global_position.y = h(c.x + 20, c.z) + 0.3
			await get_tree().create_timer(3.0).timeout
			await _shot_cam("%s_%s_schraeg.png" % [path, e[0]], c + d * 15.0 + Vector3(6, 9, 0), c + Vector3(0, 0.5, 0))
			await _shot_cam("%s_%s_auge.png" % [path, e[0]], c + d * 10.0 + Vector3(1.0, 1.9, 0), c + Vector3(0, 1.0, 0))
		for e in [all[0], all[goblins.camps.size()]]:
			var wb: StaticBody3D = e[1]["node"].get_children().filter(func(n): return n is StaticBody3D)[0]; var wz: Vector3 = wb.global_basis.z; var wp := wb.global_position
			await _shot_cam("%s_%s_eingang.png" % [path, e[0]], wp + wz * 4.9 + Vector3(0, 1.7, 0) - wz.cross(Vector3.UP) * 1.6, wp + Vector3(0, 1.2, 0))
			player.global_position = wp + wz * 0.9 + Vector3(0, 0.2, 0); player.yaw = atan2(wz.x, wz.z); player.velocity = Vector3.ZERO; ui.visible = true
			await get_tree().create_timer(2.5).timeout; await _shot("%s_%s_innen.png" % [path, e[0]]); ui.visible = false
	print("LAGER Prüfsumme Wald ", hash(trees.map(func(t): return Vector2i(roundi(t["t"].origin.x * 10), roundi(t["t"].origin.z * 10)))), " weg ", hash(range(trees.size()).filter(func(i): return not trees[i]["alive"])),
		" Orte ", hash(realm.places.map(func(p): return Vector2i(p["pos"].x, p["pos"].z))), " Höhlen ", hash(caves.caves.map(func(c): return Vector2i(c["door"].x, c["door"].z))), " Boden ", hash(range(400).map(func(i): return roundi(h(cos(i) * i * 0.6, sin(i) * i * 0.6) * 100))))
	print("LAGER Stümpfe in der Welt: ", trees.filter(func(t): return not t.get("stump", []).is_empty()).size(), " · Bäume weg: ", trees.filter(func(t): return not t["alive"]).size())
	if OS.has_environment("KD_BODEN"):
		for q in pads: print("PAD ", q)
		for i in 400: print("BODENP %d %.1f %.1f %.2f" % [i, cos(i) * i * 0.6, sin(i) * i * 0.6, h(cos(i) * i * 0.6, sin(i) * i * 0.6)])
	print("LAGER fertig"); get_tree().quit()

## Test Aufträge, Gefangene, Fraktionsbeitritt: --auftragtest[=<bildpfad>]
func _auftragtest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var Q = quests; surv.god = true; tod = 0.35
	var ok := func(n: String, v: bool): print("AUFTRAG %s: %s" % [n, "OK" if v else "FEHLER"])
	var pl: Dictionary = realm.places.filter(func(p): return Q.giver(p) != null)[0]
	var g = Q.giver(pl)
	Q._marks()
	ok.call("Auftraggeber mit Zeichen in jedem Dorf", realm.places.all(func(p): return p["t"] != "v" or p.has("work") or (Q.giver(p) != null and Q.giver(p).has_node("Auftrag"))))
	# annehmen über das echte Gespräch
	realm.villager_talk(g); await get_tree().process_frame
	var gi: int = realm.places.find(pl); var of: Array = Q.offers(gi).duplicate()
	ok.call("zwei verschiedene Aufträge zur Wahl", of.size() == 2 and of[0]["ty"] != of[1]["ty"] and Q.offers(gi) == of)
	if path != "": await get_tree().create_timer(0.5).timeout; await _shot(path + "_wahl.png")
	_click_row(Q.describe(of[1])); await get_tree().process_frame
	ok.call("der gewählte läuft", Q.q.get("ty") == of[1]["ty"] and int(Q.q["p"]) == gi)
	realm.villager_talk(g); await get_tree().process_frame
	_click_row("Auftrag abbrechen"); await get_tree().process_frame
	ok.call("abbrechen ohne Strafe", Q.q.is_empty() and int(diplomacy.rel[gi]) == 10)
	build.placed.append({"id": 31, "pos": Vector3.ZERO, "start": 0})
	var bk := {}
	for k in 300: bk[Q._new("bring")["k"]] = true
	build.placed.pop_back()
	ok.call("Tuch nur mit Weberei, Stahl nicht", bk.has("cloth") and not bk.has("steel"))
	Q.accept(g, {"ty": "band", "n": 3, "b": -99, "p": gi})
	ok.call("zählt erst ab Annahme", not Q.is_done())
	ok.call("annehmen (%s)" % Q.text(), not Q.q.is_empty())
	# bringen: zu wenig, dann genug
	Q.q = {"ty": "bring", "k": "food", "n": 12, "p": gi}
	for f in research.FOODS: surv.inv[f] = 0
	surv.add("bread", 5, false); Q.hand_in()
	ok.call("zu wenig wird nicht angenommen", not Q.q.is_empty() and surv.count("bread") == 5)
	surv.add("cmeat", 8, false); var c0: int = surv.count("coin")
	realm.villager_talk(g); await get_tree().process_frame
	_click_row("Auftrag abgeben"); await get_tree().process_frame
	ok.call("abgeben: +20 Münzen, 12 Nahrung weg", Q.q.is_empty() and surv.count("coin") == c0 + 20 and surv.count("bread") + surv.count("cmeat") == 1)
	ok.call("Beziehung zum Dorf +5", int(diplomacy.rel[gi]) == 15)
	# besiegen
	Q.q = Q._new("hunt"); creatures.kills["wolf"] = int(creatures.kills.get("wolf", 0)) + 2; c0 = surv.count("coin")
	await get_tree().create_timer(1.2).timeout
	ok.call("Raubtiere", Q.q.is_empty() and surv.count("coin") == c0 + 30)
	Q.q = Q._new("band"); creatures.kills["bandit"] = int(creatures.kills.get("bandit", 0)) + 2
	await get_tree().create_timer(1.2).timeout
	ok.call("2 von 3 Banditen reichen nicht", not Q.q.is_empty())
	# Karte, Ziel-Karte und Gespräch als Bild
	Q.q = Q._new("free"); var cg: Dictionary = Q.cages[int(Q.q["id"])]
	if path != "":
		_place_player(g.position + Vector3(0, 0, 3.0)); player.yaw = 0.0
		await get_tree().create_timer(2.0).timeout; await _shot(path + "_dorf.png")
		realm.villager_talk(g); await get_tree().create_timer(0.5).timeout; await _shot(path + "_gespraech.png"); ui.close_window()
		map.toggle(); await get_tree().create_timer(0.5).timeout; await _shot(path + "_karte.png"); map.toggle()
	# Gefangener: erst Wachen, dann frei
	var n0: int = settlers.settlers().size()
	Q.free_captive(cg["npc"])
	ok.call("Wachen zuerst", Q.freed.is_empty())
	var ci: int = int(Q.q["id"])
	for c in creatures.list.duplicate(): if c.position.distance_to(cg["pos"]) < 40.0: creatures.remove(c)
	var out: Vector3 = (creatures.camps[ci]["pos"] - cg["pos"]).normalized()
	if path != "":
		_place_player(cg["pos"] + out * 2.0)
		player.set_physics_process(false); player.visible = false
		await get_tree().create_timer(1.5).timeout
		await _shot_cam(path + "_kaefig_zu.png", cg["pos"] + out * 5.0 + Vector3(2.5, 2.4, 0), cg["pos"] + Vector3(0, 1.1, 0))
		player.visible = true; player.set_physics_process(true)
	Q.free_captive(cg["npc"]); await get_tree().process_frame
	ok.call("befreit, Siedler +1, Auftrag erledigt", Q.freed.has(ci) and settlers.settlers().size() == n0 + 1 and Q.q.is_empty())
	if path != "":
		await get_tree().create_timer(1.5).timeout
		await _shot_cam(path + "_kaefig_auf.png", cg["pos"] + out * 5.0 + Vector3(2.5, 2.4, 0), cg["pos"] + Vector3(0, 1.1, 0))
	# erkunden
	Q.q = Q._new("exp"); var tp: Vector3 = Q.target()
	ok.call("Erkunden hat ein Ziel (%s)" % Q.text(), tp != Vector3.INF)
	_place_player(tp + Vector3(3, 0, 3)); await get_tree().create_timer(1.3).timeout
	ok.call("Erkunden erledigt", Q.q.is_empty())
	# Festung
	Q.q = Q._new("cap"); ok.call("Festung (%s)" % Q.text(), not Q.q.is_empty())
	realm._conquer(realm.places[int(Q.q["id"])]); await get_tree().create_timer(1.3).timeout
	ok.call("Festung erledigt", Q.q.is_empty())
	# Beitritt
	var i: int = realm.places.find(pl)
	diplomacy.allied[i] = true; diplomacy.rel[i] = 79; diplomacy.join(i)
	ok.call("Beitritt erst ab 80", diplomacy.jfac < 0)
	diplomacy.rel[i] = 80; diplomacy.join(i); c0 = surv.count("coin")
	var w0: int = int(settlers.stock().get("wood", 0))
	diplomacy._member_tick(); var same: bool = surv.count("coin") == c0
	creatures.day += 1; diplomacy._member_tick(); diplomacy._member_tick()
	ok.call("Vorräte genau einmal am nächsten Morgen", same and surv.count("coin") == c0 + 5 and int(settlers.stock().get("wood", 0)) == w0 + 4)
	# Menü: Krieg erklären bei schlechter Beziehung
	var box := VBoxContainer.new(); ui.add_child(box)
	var ff: Array = range(realm.places.size()).filter(func(k): return realm.places[k]["t"] == "f" and not realm.places[k]["own"] and int(diplomacy.rel[k]) < 0 and not diplomacy.war.has(k))
	diplomacy.fill(box); await get_tree().process_frame
	ok.call("Krieg erklären bei %d misstrauischen Festungen" % ff.size(), box.find_children("*", "Button", true, false).filter(func(b): return b.text == "Krieg erklären" and not b.is_queued_for_deletion()).size() >= ff.size() and ff.size() > 0)
	var bts: Array = box.find_children("*", "Button", true, false).map(func(b): return b.text)
	ok.call("Heer-Menü vollständig (Ausbildung, Anwerben, Befehle)", bts.any(func(t): return t.contains("Ausbildung")) and bts.filter(func(t): return t.contains("Anwerben")).size() >= 3 and bts.any(func(t): return t.contains("Hier halten")))
	box.queue_free()
	if path != "":
		ui.toggle(); ui.tab = 5; ui._fill_panel()
		await get_tree().create_timer(0.6).timeout; await _shot(path + "_reich.png"); ui.toggle()
	# Speichern → Laden (JSON wie im echten Spielstand), alter Stand ohne Felder
	Q.q = {"ty": "bring", "k": "wood", "n": 15}
	var js = JSON.parse_string(JSON.stringify({"qu": Q.save_state(), "dip": diplomacy.save_state()}))
	Q.q = {}; Q.freed = {}; diplomacy.jfac = -1
	# der befreite Siedler ist normaler Siedler → Käfig-Figur vorher lösen, sonst würde Laden ihn löschen
	cg["npc"] = settlers.spawn({"nm": "Test"}, cg["pos"])
	Q.load_state(js["qu"]); diplomacy.load_state(js["dip"])
	ok.call("Speichern/Laden", Q.q.get("k") == "wood" and Q.text().contains("15") and Q.freed.has(ci) and diplomacy.jfac == i)
	Q.load_state({}); diplomacy.load_state({})
	ok.call("alter Spielstand ohne Felder", Q.q.is_empty() and diplomacy.jfac == -1)
	Q.load_state({"q": {"ty": "cap", "id": 999.0}}); ok.call("ungültiges Ziel verfällt", Q.q.is_empty())
	# Begegnungen
	var B = begegnung
	B.day = creatures.day   # sonst würfelt der neue Tag mitten im Test eine Begegnung
	if B.hurt: B._remove(B.hurt); B.hurt = null
	if B.trader: B._remove(B.trader); B.trader = null
	B.merchant(); ok.call("Händler braucht eine Siedlung", B.trader == null)
	build.placed.append({"id": 2, "pos": player.global_position, "start": 0})
	B.merchant(); build.placed.pop_back(); ok.call("fahrender Händler da", B.trader != null and B.marks().size() == 1)
	if B.trader:
		B.left = {"obs": 1}; surv.add("coin", 100, false); c0 = surv.count("coin"); var o0: int = surv.count("obs")
		B.trade(); await get_tree().process_frame
		if path != "": await get_tree().create_timer(0.5).timeout; await _shot(path + "_haendler.png")
		_click_row("Obsidian"); await get_tree().process_frame
		var bb: Array = ui.find_children("*", "Button", true, false).filter(func(b): return b.text == "1 kaufen · 17")
		ok.call("Ware begrenzt: 1 Obsidian für 17", not bb.is_empty() and bb[-1].disabled and B.left["obs"] == 0 and surv.count("obs") == o0 + 1 and surv.count("coin") == c0 - 17)
		ui.close_window(); B.until = clock - 1.0; await get_tree().create_timer(1.3).timeout
		ok.call("Händler zieht nach 5 Minuten weiter", B.trader == null and B.marks().is_empty())
	B.traveler(); ok.call("verletzter Reisender in der Nähe", B.hurt != null and B.hurt.position.distance_to(player.global_position) < 50.0 and not B.hurt in settlers.wanderers())
	if B.hurt:
		var js2 = JSON.parse_string(JSON.stringify(B.save_state())); B._remove(B.hurt); B.hurt = null
		B.load_state(js2); await get_tree().process_frame
		ok.call("Reisender übersteht Speichern/Laden", B.hurt != null and B.marks().size() == 1)
		if path != "":
			var hp3: Vector3 = B.hurt.position; await get_tree().create_timer(2.5).timeout
			await _shot_cam(path + "_reisender.png", hp3 + Vector3(2.2, 2.0, 2.2), hp3 + Vector3(0, 0.3, 0))
		realm.rank = 9; var s0: int = settlers.settlers().size(); var h1 = B.hurt
		B.help(h1); ok.call("geheilt: schließt sich an", settlers.settlers().size() == s0 + 1 and h1.recruited and B.hurt == null)
		realm.rank = -9; B.traveler(); c0 = surv.count("coin")
		if B.hurt: B.help(B.hurt)
		ok.call("ohne Bett: 25 Münzen", surv.count("coin") == c0 + 25 and settlers.settlers().size() == s0 + 1)
		realm.rank = 0
	B.day = creatures.day; var d0: int = creatures.day
	await get_tree().create_timer(1.2).timeout; ok.call("höchstens eine Begegnung je Tag", B.day == d0)
	# Goblin-Lager
	var L = goblins; await get_tree().create_timer(2.2).timeout
	ok.call("Goblin-Lager besetzt (%d)" % L.camps.size(), L.camps.size() >= 2 and range(L.camps.size()).all(func(i): return L.alive(i) >= 5))
	ok.call("Lager weit weg von Orten und Start", L.camps.all(func(c): return c["pos"].distance_to(HUT_POS) > 70.0 and realm.places.all(func(p): return p["pos"].distance_to(c["pos"]) > 45.0)))
	var gd: float = L.camps.map(func(c): return settlers.base().distance_to(c["pos"])).min()
	var rf: Vector3 = L.raid_from(settlers.base()); ok.call("Überfall kommt aus Richtung des Lagers", rf != Vector3.INF and rf.distance_to(settlers.base()) < 75.0 and L.camps.any(func(c): return c["pos"].distance_to(rf) < gd))
	if path != "":
		var lp3: Vector3 = L.camps[0]["pos"]; player.global_position = lp3 + Vector3(26, 0, 26); player.global_position.y = h(lp3.x + 26, lp3.z + 26) + 0.3
		await get_tree().create_timer(3.0).timeout; await _shot_cam(path + "_goblins.png", lp3 + Vector3(9, 6, 11), lp3 + Vector3(0, 0.6, 0))
	Q.q = {"ty": "gob", "id": 0, "p": gi}; var rl: int = diplomacy.rel[gi]
	var Bt = beute; var gi0: Array = Bt.items.filter(func(it): return it["id"].begins_with("g0_"))
	ok.call("Beute in jedem Lager (%d Stellen)" % Bt.items.size(), gi0.size() >= 3 and creatures.camps.size() + L.camps.size() < Bt.items.size())
	var it0: Dictionary = gi0.filter(func(it): return it["kind"] != "big")[0]; var nd0: Node3D = it0["node"]; var ix: int = Bt.items.find(it0)
	var fr: Vector3 = nd0.global_basis.z   # vom Zelt nach draußen
	await get_tree().physics_frame
	ok.call("Beute im Zelt: von drinnen ja, durch die Rückwand nein", Bt.near(nd0.global_position + fr * 1.2) == ix and Bt.near(nd0.global_position - fr * 1.9) != ix)
	var inv0: int = surv.inv.values().reduce(func(a, b): return a + b, 0); Bt.open(ix)
	ok.call("Beute genommen, danach leer", surv.inv.values().reduce(func(a, b): return a + b, 0) > inv0 and Bt.near(nd0.global_position + fr * 1.2) != ix)
	var lbs = JSON.parse_string(JSON.stringify(Bt.save_state())); Bt.refill("g0"); Bt.load_state(lbs); ok.call("geleerte Beute übersteht Laden", it0["open"])
	# Zelt betreten: von draußen durch den Eingang bis vor die Beute laufen, die Wand hält
	var tb: StaticBody3D = L.camps[0]["node"].get_children().filter(func(n): return n is StaticBody3D)[0]
	var tz: Vector3 = tb.global_basis.z; var go := func(from: Vector3, dir: Vector3) -> Vector3:
		var sp := PhysicsShapeQueryParameters3D.new(); var cp := CapsuleShape3D.new(); cp.radius = 0.35; cp.height = 1.7; sp.shape = cp; sp.collision_mask = 1; sp.exclude = [player.get_rid()]
		sp.transform = Transform3D(Basis(), from + Vector3(0, 1.0, 0)); sp.motion = dir * 3.6
		return from + dir * 3.6 * get_world_3d().direct_space_state.cast_motion(sp)[0]
	var tc := tb.global_position
	ok.call("Zelt begehbar durch den Eingang", go.call(tc + tz * 4.0, -tz).distance_to(tc) < 0.8)
	ok.call("Zeltwand hält von der Seite", go.call(tc + tz.cross(Vector3.UP) * 4.0, -tz.cross(Vector3.UP)).distance_to(tc) > 1.2)
	for gk in L.camps.size():
		c0 = surv.count("coin")
		for o in creatures.list.duplicate():
			if int(o.get_meta("gob", -1)) == gk: o.take_damage(9999.0, player)
		if gk == 1: ok.call("Ausheben: 40 Münzen", L.camps[1]["cl"] == creatures.day and surv.count("coin") >= c0 + 40)
	await get_tree().create_timer(1.3).timeout
	ok.call("Auftrag Goblin-Lager erfüllt, Beziehung +10", Q.q.is_empty() and int(diplomacy.rel[gi]) == rl + 10)
	ok.call("alle Lager leer: kein Überfall", not L.any() and L.raid_from(settlers.base()) == Vector3.INF and Q._new("gob").is_empty())
	var gs = JSON.parse_string(JSON.stringify(L.save_state())); L.camps[0]["cl"] = -1; L.load_state(gs)
	ok.call("Lager überstehen Speichern/Laden", L.camps[0]["cl"] == creatures.day)
	player.global_position = HUT_POS + Vector3(0, 1, 6)
	creatures.day += 9; await get_tree().create_timer(2.2).timeout; ok.call("nach 9 Tagen noch leer", not L.any())
	creatures.day += 1; tod = 0.4; await get_tree().create_timer(2.2).timeout; ok.call("nach 10 Tagen neue Bande, Truhe voll", L.any() and L.alive(0) >= 5 and not it0["open"])
	print("AUFTRAG fertig"); get_tree().quit()

## Test „Stimmige Welt“ (F-Liste vom 25.12.): --stimmigtest
func _stimmigtest() -> void:
	await get_tree().create_timer(1.5).timeout
	surv.god = true; tod = 0.35
	var ok := func(n: String, v: bool): print("STIMMIG %s: %s" % [n, "OK" if v else "FEHLER"])
	var D = diplomacy; var R = realm; var P: Array = R.places
	# 1 Feste nur bei Orten, die nicht verärgert sind
	for i in P.size(): D.rel[i] = -40
	events.fair = {}; events._fair_start(); events.tourney = {}; events._tourney_start()
	ok.call("1 verärgerte Dörfer laden nicht ein", events.fair.is_empty() and events.tourney.is_empty())
	var vi: int = range(P.size()).filter(func(i): return P[i]["t"] == "v")[0]
	D.rel[vi] = 10
	for k in 5:
		if events.fair.is_empty(): events._fair_start()
	ok.call("1 normales Dorf lädt ein", not events.fair.is_empty() and events.fair["nm"] == P[vi]["nm"])
	# 2 Bündnis und Waffenstillstand im Reichskrieg
	var own: Dictionary = P[vi]; own["own"] = true; own["cq"] = -1e9
	var caps: Array = P.map(func(p): return p.get("cap", false))
	for p in P: p["cap"] = p != own   # nur dein Ort bleibt als Ziel (Königsburgen werden übersprungen)
	var tries := func() -> int:
		var n := 0
		for k in 120:
			R.camps = []; R._war_t = 0.0; R._realm_wars(0.1)
			if not R.camps.is_empty() and int(R.camps[0]["ti"]) == vi: n += 1
		R.camps = []; return n
	var n0: int = tries.call()
	for k in R.realms.size():   # je Reich ein verbündeter Ort reicht
		D.allied[range(P.size()).filter(func(i): return int(P[i].get("realm", -1)) == k)[0]] = true
	var n1: int = tries.call(); D.allied = {}
	for i in P.size(): if P[i]["t"] == "f": D.truce[i] = creatures.day + 3
	var n2: int = tries.call(); D.truce = {}
	for i in P.size(): P[i]["cap"] = caps[i]
	ok.call("2 Züge gegen dich: ohne Frieden %d, Bündnis %d, Waffenstillstand %d" % [n0, n1, n2], n0 > 0 and n1 == 0 and n2 == 0)
	var fi: int = range(P.size()).filter(func(i): return P[i]["t"] == "f" and int(P[i]["realm"]) >= 0 and int(P[i]["realm"]) != int(own["realm"]))[0]
	R.camps = [{"k": int(P[fi]["realm"]), "ti": vi, "p": P[fi]["pos"], "units": [], "n": 3}]
	R._camps_tick(0.1); var still: int = R.camps.size()
	D.truce[fi] = creatures.day + 3; R._camps_tick(0.1)
	ok.call("2 Heer kehrt bei Waffenstillstand um", still == 1 and R.camps.is_empty()); D.truce = {}
	# 3 Bittsteller nach Rang
	var has := func(t: String) -> bool: return R._petitions().any(func(e): return e["t"] == t)
	R.rank = 1; var a1: bool = has.call("Ein Baumeister") or has.call("Ein fahrender Ritter") or has.call("Ein Gesandter")
	R.rank = 2; var a2: bool = has.call("Ein Baumeister") and has.call("Ein fahrender Ritter") and not has.call("Ein Gesandter")
	R.rank = 3; ok.call("3 Rang für Baumeister, Ritter, Gesandter", not a1 and a2 and has.call("Ein Gesandter"))
	R._pet_last = "Missernte"; ok.call("3 nicht zweimal derselbe", not has.call("Missernte"))
	# 4 Herzog: Belohnung wie HTML, kein Titel
	R.rank = 2; var c0: int = surv.count("coin"); var g0: int = surv.count("gbar"); var f0: int = R.fame
	var hz = creatures.spawn("herzog", player.global_position + Vector3(20, 0, 0)); hz.set_meta("boss", "herzog"); hz.take_damage(99999.0, player)
	ok.call("4 Herzog: Rang %d, +%d Münzen, +%d Barren, +%d Ruhm" % [R.rank, surv.count("coin") - c0, surv.count("gbar") - g0, R.fame - f0], R.rank == 2 and surv.count("coin") - c0 == 500 and surv.count("gbar") - g0 == 5 and R.fame - f0 == 100)
	# 5 Kriegsbeute, auch wenn anderswo ein Feldzug läuft
	for c in creatures.list.duplicate(): if c.raid: creatures.remove(c)
	var far = creatures.spawn("soldat", player.global_position + Vector3(90, 0, 0)); R._mark_unit(far, own)
	c0 = surv.count("coin"); angriff.wave = {"pl": P[fi], "n": 2, "of": 2, "t": 50.0, "e": 0}; angriff._process(0.1)
	ok.call("5 abgewehrt: +40 Münzen", angriff.wave.is_empty() and surv.count("coin") - c0 == 40)
	creatures.remove(far)
	# 6 Tageslänge und Spieluhr
	var WT = load("res://scripts/worktowns.gd")
	ok.call("6 Tag = %d s" % int(WT.DAY), is_equal_approx(WT.DAY * tod_speed, 1.0))
	var w: Dictionary = P.filter(func(p): return p.has("work"))[0]
	clock = 5000.0; WT.plunder(R, w)
	ok.call("6 geplündert für 3 Tage", is_equal_approx(float(w["pu"]) - clock, 3600.0))
	var js = JSON.parse_string(JSON.stringify({"clk": clock, "wt": WT.save(R)}))
	ok.call("7 Spieluhr im Spielstand", is_equal_approx(float(save_state()["clk"]), clock))
	ok.call("8 Geländeversion im Spielstand", int(save_state()["terr"]) == terr)
	clock = float(js["clk"]); w["pu"] = -1.0; WT.load_state(R, js["wt"]); var p1: float = float(w["pu"]) - clock
	clock = 0.0; WT.load_state(R, js["wt"]); var p2: float = float(w["pu"]) - clock
	ok.call("7 Sperre nach Laden %d s, alter Stand höchstens %d s" % [int(p1), int(p2)], is_equal_approx(p1, 3600.0) and p2 <= 3600.0)
	# 8 Herbsternte
	seasons.forced = 1; var y1: Dictionary = build.field_yield("wheat")
	seasons.forced = 2; var y2: Dictionary = build.field_yield("wheat"); var y3: Dictionary = build.field_yield("wheat", false)
	seasons.forced = -1
	ok.call("8 Herbst: Weizen %d → %d, Fasern gleich, Vorschau gleich" % [y1["wheat"], y2["wheat"]], y2["wheat"] == roundi(y1["wheat"] * 1.25) and y1["fiber"] == y2["fiber"] and y3 == y1)
	# 9 Belagerungen: höchstens alle 2 Tage, „Hart“ täglich, Friedlich nie, Kriegsmodus alle 600 s
	var dif0 = player_look.get("dif", 1); var day0: int = creatures.day; creatures.day = 30; var tod0 := tod
	while settlers.settlers().size() < 4: settlers.spawn({"nm": "T", "male": true, "rec": true}, settlers.base())
	while build.placed.size() < 8: build.add(14, settlers.base() + Vector3(build.placed.size(), 0, 6), 0.0)
	D.allied = {}; D.truce = {}
	for i in P.size(): if P[i]["t"] == "f" and not P[i]["own"]: D.war[i] = true
	var count := func(d: int, wm: bool) -> int:   # Belagerungen in 10 Spieltagen (12000 s)
		player_look["dif"] = d; D.war_mode = wm; R._siege_t = 0.0; R._siege_tod = -1.0; var n := 0
		for k in 12000:
			tod = fposmod(tod + tod_speed, 1.0); R._warn = {}; R._sieges(1.0)
			if not R._warn.is_empty(): n += 1
		return n
	var sn := [count.call(1, false), count.call(2, false), count.call(0, false), count.call(1, true)]
	ok.call("9 Belagerungen in 10 Tagen: Normal %d, Hart %d, Friedlich %d, Kriegsmodus %d" % sn, sn[0] in [4, 5] and sn[1] in [9, 10] and sn[2] == 0 and sn[3] in [19, 20])
	D.war_mode = false; R._warn = {}
	# 10 Goblins auf Friedlich
	var gob := func(d: int) -> int:
		player_look["dif"] = d; creatures._raid_done = {}; tod = 0.95; creatures._was_day = false
		var g1: int = creatures.list.filter(func(c): return c.kind == "goblin").size(); creatures._spawner()
		return creatures.list.filter(func(c): return c.kind == "goblin").size() - g1
	ok.call("10 Goblins: Friedlich keine, Normal ja", gob.call(0) == 0 and gob.call(1) > 0)
	player_look["dif"] = dif0; creatures.day = day0; tod = tod0
	# 11 Forschung ohne Quiz-Fenster, alter Stand mit Feld „quiz“
	research.load_state({"done": ["axe2"], "quiz": {"axe2": 1}}); ui.close_window()
	for q in ["wood", "stone", "fiber", "ibar", "coin", "berry", "hide"]: surv.add(q, 200, false)
	var tq: Array = research.TECH.filter(func(q): return not research.has(String(q[3])) and research.why_not(q) == "" and research.can_pay(research.cost(q)))[0]
	research.research(tq); await get_tree().process_frame
	ok.call("11 Forschung ohne Fenster", research.has("axe2") and research.has(String(tq[3])) and ui.modal == null)
	print("STIMMIG fertig"); get_tree().quit()

## Testbild (KD_BLICK=dorfofen): Kamin im Wohnhaus, Esse in der Schmiede und ein Acker im echten Dorf, je Tag, Nacht und Winter
func _dorfofen(path: String) -> void:
	var dorf: Vector3 = realm.places.filter(func(p): return p["t"] == "v" and not p.has("work"))[0]["pos"]
	var ziele := []   # [Name, Kamera, Blickpunkt]
	var herd: Node3D = null; var esse: Node3D = null; var acker: Node3D = null
	for n in realm.find_children("*", "Node3D", true, false):
		var gp: Vector3 = (n as Node3D).global_position
		if gp.distance_to(dorf) > 45.0: continue
		if herd == null and String(n.name).begins_with("Herd"): herd = n
		if esse == null and String(n.name).begins_with("Esse"): esse = n
		if acker == null and n.has_meta("drape"): acker = n
	for e in [["kamin", herd, 1.6, 1.0, 0.45], ["esse", esse, 1.4, 1.6, 0.7]]:
		if e[1] == null: print("DORFOFEN %s nicht gefunden" % e[0]); continue
		var f: Vector3 = (e[1] as Node3D).global_position; var vor: Vector3 = (e[1] as Node3D).global_transform.basis.z.normalized()
		ziele.append([e[0], f + vor * float(e[2]) + Vector3(0, e[3], 0), f + Vector3(0, e[4], 0)])
	if acker: var ap: Vector3 = acker.global_position; ziele.append(["acker", ap + Vector3(4.5, 3.0, 5.5), ap])
	else: print("DORFOFEN Acker nicht gefunden")
	for lage in [["tag", 0.42, -1], ["nacht", 0.93, -1], ["winter", 0.45, 3]]:
		tod = lage[1]; seasons.forced = lage[2]; seasons._last = -1
		for z in ziele:
			player.global_position = z[1] + Vector3(0, 1, 6); await get_tree().create_timer(1.2).timeout
			await _look_shot(path + "_%s_%s.png" % [z[0], lage[0]], z[1], z[2])

## Vergleichsbilder fürs Gelände: --seed=7 [--gelaende=1] --gelaendebild=<pfad> (Schräg von oben, Boden, Reliefkarte)
func _gelaendebild(path: String) -> void:
	await get_tree().create_timer(3.0).timeout
	while imp and (imp.baking or not _imp_ready): await get_tree().process_frame   # Baum-Bildtafeln fertig, sonst fehlt der ferne Wald
	hud.visible = false; ui.visible = false; goals.card.get_parent().visible = false; player.set_physics_process(false); player.visible = false
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	creatures.process_mode = Node.PROCESS_MODE_DISABLED; tod = 0.42; creatures.day = 5
	if OS.get_environment("KD_BLICK") == "dorfofen": await _dorfofen(path); get_tree().quit(); return
	if OS.get_environment("KD_BLICK") == "schneerand":   # Schneegrenze aus Spielerhöhe (Tag, Schatten-Seite und Gegenlicht)
		var k := 0
		for ang in [0.0, 0.8, 1.6, 2.4, 3.2, 4.0, 4.8, 5.6]:
			var dr := Vector3(cos(ang), 0, sin(ang))
			for st in range(20, 300, 4):
				var q := dr * st
				if Biome.bei(q) == Biome.SCHNEE:
					var c0 := q - dr * 14.0; c0.y = h(c0.x, c0.z) + 1.7
					if h(c0.x, c0.z) < WATER_H + 0.3: break   # nicht unter Wasser filmen
					player.global_position = c0 + Vector3(0, -1.6, 0); await get_tree().create_timer(1.5).timeout
					for yaw in [0.0, 0.9, -0.9]:
						var ziel := q + dr.rotated(Vector3.UP, yaw) * 20.0; ziel.y = h(ziel.x, ziel.z) + 2.0
						await _look_shot(path + "_schnee%d.png" % k, c0, ziel); k += 1
					break
			if k >= 3: break
		get_tree().quit(); return
	# größte Ebene der neuen Fassung suchen (gleiche Stelle in beiden Fassungen), Kamera schaut über sie auf die Hügel
	var t0 := terr; var pg := _pad_grid; terr = 2; _pad_grid = {}
	var c := Vector3.ZERO; var bd := 1e9
	for x in range(-170, 171, 10):
		for z in range(-170, 171, 10):
			if in_lake(Vector3(x, 0, z), 45.0): continue
			var lo := 1e9; var hi := -1e9
			for k in 24:
				var o := Vector2.from_angle(k * TAU / 8.0) * (12.0 + 12.0 * (k / 8)); var y := h(x + o.x, z + o.y); lo = minf(lo, y); hi = maxf(hi, y)
			if hi - lo < bd: bd = hi - lo; c = Vector3(x, h(x, z), z)
	var dir := Vector3.FORWARD; var top := -1e9   # Blickrichtung: dorthin, wo in 90 m Entfernung ein Hügel steht
	for k in 16:
		var o := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 16.0); var q := c + o * 90.0
		if absf(q.x) < 235.0 and absf(q.z) < 235.0 and h(q.x, q.z) > top and not in_lake(c - o * 45.0, 10.0): top = h(q.x, q.z); dir = o
	terr = t0; _pad_grid = pg
	var a: Vector3 = c - dir * 45.0; var b: Vector3 = c + dir * 40.0
	a.y = maxf(h(a.x, a.z), WATER_H) + 14.0; b.y = maxf(h(b.x, b.z), WATER_H)
	player.global_position = Vector3(a.x, h(a.x, a.z) + 0.2, a.z)
	await get_tree().create_timer(2.5).timeout
	await _shot_cam(path + "_bild.png", a, b)
	if OS.has_environment("KD_MEM"): _mem_report()
	if OS.has_environment("KD_SCHWEBE"):
		_schwebe_report()
		if OS.has_environment("KD_SCHWEBE_BILD"):   # Bilder der ersten Treffer (Liste in _schwebe_last)
			var spots := []
			for sb in _schwebe_last:
				if spots.size() >= int(OS.get_environment("KD_SCHWEBE_BILD")): break
				var p3: Vector3 = Vector3(sb[2])
				if spots.any(func(q): return q.distance_to(p3) < 6.0): continue
				spots.append(p3)
			if OS.has_environment("KD_BLICK"):   # bestimmte Stelle ansehen: "x,y,z"
				spots = []
				if OS.get_environment("KD_BLICK") == "fund":   # erste Fundstelle
					for dg in events.digs.slice(0, 2): spots.append(dg["p"] + Vector3(0, 0.5, 0))
				elif OS.get_environment("KD_BLICK") == "tiere":   # Wüsten- und Schneetiere (Kamel, Kit-/Polarfuchs, Polarwolf)
					for kd in ["fuchs", "wolf", "hund", "kitfuchs", "polarfuchs", "polarwolf"]:
						for tc in creatures.list:
							if tc.kind == kd: spots.append(tc.global_position + Vector3(0, 0.6, 0)); tc.set_process(false); tc.set_physics_process(false); break
				elif OS.get_environment("KD_BLICK") == "kaktus":
					for kq in _kakteen.slice(0, 3): spots.append(kq + Vector3(0, 1.0, 0))
				elif OS.get_environment("KD_BLICK") == "acker":   # Äcker in Orten (abgelegte Kanten, Stufen?)
					for fn in get_tree().root.find_children("*", "Node3D", true, false):
						var garten: bool = fn.has_meta("drape") and fn.scale.z < 0.9
						if fn.has_meta("drape") and spots.size() < 4 and (garten or spots.size() >= 2) and not spots.any(func(q): return q.distance_to(fn.global_position) < 30.0): spots.append(fn.global_position)
				else:
					for bq in OS.get_environment("KD_BLICK").split(";"):
						var b3 := bq.split(","); spots.append(Vector3(float(b3[0]), float(b3[1]), float(b3[2])))
			for i in spots.size():
				var q: Vector3 = spots[i]
				player.global_position = q + Vector3(0, 2, 8); await get_tree().create_timer(1.5).timeout
				await _look_shot(path + "_schwebe%d.png" % i, q + Vector3(4.5, 2.5, 5.5), q)
				if OS.has_environment("KD_BLICK"):
					if OS.get_environment("KD_BLICK") == "acker": var ea := q + Vector3(4.0, 0, 3.0); ea.y = h(ea.x, ea.z) + 1.7; await _look_shot(path + "_blick%d_a.png" % i, ea, q)   # aus Augenhöhe
					await _look_shot(path + "_blick%d_b.png" % i, q + Vector3(-9, 6, -3), q)
					await _look_shot(path + "_blick%d_c.png" % i, q + Vector3(2, 10, 12), q)
					if OS.has_environment("KD_HOCH"):   # hoch von oben: Horizont, Ufer, Ränder
						await _look_shot(path + "_blick%d_hoch.png" % i, q + Vector3(0, 90, 150), q)
						await _look_shot(path + "_blick%d_hoch2.png" % i, q + Vector3(0, 45, 60), q)
	print("SPEICHER Programm %d MB · Grafik %d MB (Texturen %d, Puffer %d) · Dreiecke im Bild %d · Zeichenaufrufe %d" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	if vox:   # Nahbild: steilste Stelle in der Nähe, aus Augenhöhe – Blöcke, Grasrand, Pixel
		var sp := a; var sm := 0.0
		for x in range(-40, 41, 4):
			for z in range(-40, 41, 4):
				var q := a + Vector3(x, 0, z); var hq := h(q.x, q.z)
				if hq < WATER_H + 0.3: continue
				var d := absf(h(q.x + 3.0, q.z) - hq) + absf(h(q.x, q.z + 3.0) - hq)
				if d > sm: sm = d; sp = Vector3(q.x, hq, q.z)
		var cf := sp + Vector3(7.0, 0.0, 5.0); cf.y = maxf(h(cf.x, cf.z), WATER_H) + 2.2
		await _shot_cam(path + "_nah.png", cf, sp)
	env.fog_enabled = false
	for m in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false): (m as Node3D).visible = false
	await _shot_cam(path + "_kahl.png", a + Vector3(0, 12, 0) - dir * 12.0, b)
	# Reliefkarte: Farbe = Höhe, Schatten = Hang, Rot = eben genug für ein Haus (12 m, < 1 m Unterschied)
	var N := 512; var img := Image.create(N, N, false, Image.FORMAT_RGB8); var stp := SIZE / N
	var hs := PackedFloat32Array(); hs.resize(N * N)
	for y in N:
		for x in N: hs[y * N + x] = h((x + 0.5) * stp - SIZE * 0.5, (y + 0.5) * stp - SIZE * 0.5)
	var rr := int(round(6.0 / stp)); var ev := 0; var land := 0
	for y in range(rr, N - rr):
		for x in range(rr, N - rr):
			var ch: float = hs[y * N + x]
			if ch < WATER_H: img.set_pixel(x, y, Color(0.25, 0.45, 0.6)); continue
			land += 1; var lo := ch; var hi := ch
			for k in 8:
				var v: float = hs[(y + int(round(sin(k * TAU / 8.0) * rr))) * N + x + int(round(cos(k * TAU / 8.0) * rr))]; lo = minf(lo, v); hi = maxf(hi, v)
			var sh := clampf(0.75 + (hs[y * N + x - 1] - hs[y * N + x + 1] + hs[(y - 1) * N + x] - hs[(y + 1) * N + x]) * -0.35, 0.35, 1.15)
			var col := Color(0.45, 0.55, 0.35).lerp(Color(0.78, 0.7, 0.55), clampf(ch / 18.0, 0.0, 1.0)) * sh
			if hi - lo < 1.0: ev += 1; col = col.lerp(Color(1.0, 0.85, 0.2), 0.55)
			img.set_pixel(x, y, Color(col.r, col.g, col.b))
	img.save_png(path + "_karte.png")
	print("GEL Seed %d Fassung %d · eben %.1f %% · Orte %d (Burgen %d, Dörfer %d, Arbeitsstädte %d) · Höhlen %d · Lager %d · Start %s" % [world_seed, terr, 100.0 * ev / land, realm.places.size(), realm.places.filter(func(p): return p["t"] == "f").size(), realm.places.filter(func(p): return p["t"] == "v" and not p.has("work")).size(), realm.places.filter(func(p): return p.has("work")).size(), caves.caves.size(), creatures.camps.size(), HUT_POS])
	get_tree().quit()

## Boden vergleichen: --bodenbild=<pfad>, Varianten aus KD_BODEN=<ordner>[,<ordner>] (terrain.gdshader + lawn.gdshader), „alt“ = eingebaut
func _bodenbild(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	player.set_physics_process(false); player.visible = false; creatures.process_mode = Node.PROCESS_MODE_DISABLED; tod = 0.42
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	var c := Vector3.ZERO; var bd := 1e9
	for x in range(-180, 181, 10):
		for z in range(-180, 181, 10):
			var q := Vector3(x, 0, z)
			if in_lake(q, 40.0) or realm.places.any(func(p): return Vector2(p["pos"].x - x, p["pos"].z - z).length() < 52.0): continue
			var lo := 1e9; var hi := -1e9; var free := 0
			for k in 24:
				var o := Vector2.from_angle(k * TAU / 8.0) * (8.0 + 9.0 * (k / 8)); var y := h(x + o.x, z + o.y); lo = minf(lo, y); hi = maxf(hi, y)
				if walkable(Vector3(x + o.x, 0, z + o.y)): free += 1
			var sc := hi - lo + (24 - free) * 0.4 + (99.0 if lo < WATER_H + 1.5 else 0.0)
			if sc < bd: bd = sc; c = Vector3(x, h(x, z), z)
	player.global_position = c + Vector3(0, 0.2, 0)
	var views := [["auge", Vector3(0, 1.9, 0), Vector3(-14, 0.2, -10)], ["mittel", Vector3(8, 7.0, 8), Vector3(-12, 0, -10)], ["oben", Vector3(26, 26.0, 26), Vector3(-10, 0, -10)]]
	var t0: Shader = terrain_mat.shader; var l0: Shader = lawns[0][1].shader if not lawns.is_empty() else null
	print("BODEN Stelle ", c, " Rasen-Ringe ", lawns.size(), " Renderer ", RenderingServer.get_current_rendering_method())
	for d in OS.get_environment("KD_BODEN").split(","):
		if d != "alt":
			var ts := Shader.new(); ts.code = FileAccess.get_file_as_string(d + "/terrain.gdshader").replace("shader_type spatial;", "shader_type spatial;\n#define PAINT"); terrain_mat.shader = ts
			var ls := Shader.new(); ls.code = FileAccess.get_file_as_string(d + "/lawn.gdshader"); for l in lawns: l[1].shader = ls
		else:
			terrain_mat.shader = t0; for l in lawns: l[1].shader = l0
		for v in views:
			await get_tree().create_timer(0.8).timeout
			await _shot_cam("%s_%s_%s.png" % [path, d.get_file(), v[0]], c + v[1], c + v[2])
	print("BODEN fertig"); get_tree().quit()

## Test große Welt (nah.gd): Orte aus der Nähe, von weitem und wieder zurück; druckt Ladezeit, Speicher und geladene Netze
func _ortbild(path: String) -> void:
	print("ORT gebaut in %d ms · Speicher %d MB · Knoten %d" % [Time.get_ticks_msec(), OS.get_static_memory_usage() / 1048576, get_tree().get_node_count()])
	await get_tree().create_timer(2.0).timeout
	surv.god = true; tod = 0.4; _apply_tod(); ui.visible = false
	var ziele := []
	for t in ["f", "v"]:
		for pl in realm.places: if pl["t"] == t: ziele.append(pl); break
	for i in ziele.size():
		var c: Vector3 = ziele[i]["pos"]; c.y = h(c.x, c.z)
		player.global_position = c + Vector3(0, 1, 12)
		var zu: Vector3 = (Vector3(HUT_POS.x - c.x, 0, HUT_POS.z - c.z)).normalized()
		for e in [["nah", 26.0, 9.0], ["schraeg", 48.0, 34.0], ["fern", 120.0, 30.0]]:
			var from: Vector3 = c + zu * float(e[1]); from.y = h(from.x, from.z) + float(e[2])
			if DisplayServer.get_name() != "headless": await _look_shot("%s_%d_%s.png" % [path, i, e[0]], from, c + Vector3(0, 5, 0))
			else: await get_tree().create_timer(0.8).timeout
		print("ORT %s · Speicher %d MB%s" % [ziele[i]["nm"], OS.get_static_memory_usage() / 1048576, " · Netze %s" % [Nah.stand()]])
	var c := Camera3D.new(); add_child(c); c.global_position = Vector3(5000, 100, 5000); c.current = true   # weit weg: alles wieder frei?
	await get_tree().create_timer(6.0).timeout
	var weg := 0; var tief := 0.0   # Boden-Kollision: Strahl von oben muss überall um den Spieler h() treffen
	for k in 400:
		var q: Vector3 = player.global_position + Vector3(randf_range(-60, 60), 0, randf_range(-60, 60)); var hy := h(q.x, q.z)
		var t := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, hy + 0.7, q.z), Vector3(q.x, hy - 3.0, q.z)))
		if absf(q.x) > SIZE * 0.5 - 1.0 or absf(q.z) > SIZE * 0.5 - 1.0: continue   # hinter dem Kartenrand ist nichts
		if t.is_empty(): weg += 1; printerr("Loch ", q, " h ", hy)
		elif t["position"].y < hy: tief = maxf(tief, hy - t["position"].y)
	print("ORT Boden: %d von 400 Löcher, höchstens %.2f m zu tief: %s" % [weg, tief, "OK" if weg == 0 and tief < 0.3 else "FEHLER"])
	var fehlt := 0; var da := 0
	for tr in trees:
		var o: Vector3 = tr["t"].origin
		if Vector2(o.x - player.global_position.x, o.z - player.global_position.z).length() > 60.0: continue
		da += 1
		if not is_instance_valid(tr.get("body")) or (tr["body"] as CollisionShape3D).disabled == tr["alive"]: fehlt += 1
	print("ORT Baumstämme: %d nah, %d falsch: %s" % [da, fehlt, "OK" if fehlt == 0 else "FEHLER"])
	var tz := Time.get_ticks_usec()
	for k in 20: get_node("Nah").tick()
	print("ORT Nah.tick %.2f ms" % ((Time.get_ticks_usec() - tz) / 20000.0))
	print("ORT weit weg · Speicher %d MB · Netze %s: %s" % [OS.get_static_memory_usage() / 1048576, Nah.stand(), "OK" if Nah.stand()[1] == 0 else "FEHLER"])
	get_tree().quit()

## Test Biome und Orte: --biomtest (Zahlen) oder --biomtest=<bild> (dazu Bilder aus jedem Gebiet und die Karte)
func _biomtest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var ok := func(t: String, b: bool) -> void: print("BIOM ", t, ": ", "OK" if b else "FEHLER")
	surv.god = true; tod = 0.4; _apply_tod(); ui.visible = false; weather.forced = 0; seasons.forced = 0
	var fl := [0, 0, 0, 0]; var mitte := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]; var land := 0
	for z in range(int(-SIZE / 2) + 8, int(SIZE / 2) - 8, 8):
		for x in range(int(-SIZE / 2) + 8, int(SIZE / 2) - 8, 8):
			if h(x, z) < WATER_H + 0.3: continue
			var k := Biome.k(x, z); fl[k] += 1; land += 1; mitte[k] += Vector3(x, 0, z)
	for k in 4: mitte[k] /= maxf(fl[k], 1.0)
	print("BIOM Flächen ", range(4).map(func(k): return "%s %d %%" % [Biome.NM[k], fl[k] * 100 / land]))
	ok.call("alle vier Gebiete groß genug", fl.all(func(n): return n * 100 / land >= 8))
	var falsch := 0; var zahl := {}
	for tr in trees:
		if not tr["alive"]: continue
		var art: String = String(tr["path"]).get_file().get_slice("_", 0); var o: Vector3 = tr["t"].origin; var k := Biome.k(o.x, o.z)
		zahl[art] = zahl.get(art, 0) + 1
		if (art == "PalmTree" and k != Biome.WUESTE) or (art == "SnowPine" and k != Biome.SCHNEE) or (k == Biome.WUESTE and art in ["CommonTree", "Pine"]): falsch += 1
	print("BIOM Bäume ", zahl); ok.call("Bäume passen zum Gebiet (%d falsch)" % falsch, falsch <= zahl.get("PalmTree", 0) / 20)
	var nm := {}; var nah := 1e9; var arten := {"f": 0, "v": 0, "work": 0}
	for i in realm.places.size():
		var p: Dictionary = realm.places[i]; nm[p["nm"]] = true; arten["work" if p.has("work") else p["t"]] += 1
		for j in i: nah = minf(nah, Vector2(p["pos"].x - realm.places[j]["pos"].x, p["pos"].z - realm.places[j]["pos"].z).length())
	print("BIOM Orte ", arten, " Reiche ", realm.realms.size(), " · geringster Abstand %.0f m" % nah)
	ok.call("Ortsnamen einmalig", nm.size() == realm.places.size())
	ok.call("genug Dörfer", arten["v"] >= arten["f"])
	ok.call("Start im Grasland", Biome.bei(HUT_POS) == Biome.GRAS)
	ok.call("Boden-Shader hat Biome", not vox or (terrain_mat.shader as Shader).code.contains("biome_boden(base"))
	var tiere := {}
	for c in creatures.list:
		if c.spec.has("biom"):
			tiere[c.kind] = tiere.get(c.kind, 0) + 1
	print("BIOM Tiere ", tiere)
	# Klima: Durst in der Wüste, Kälte im Schneeland
	surv.god = false; var durst := []
	for k in [0, 2]:
		player.global_position = _biom_platz(k, mitte[k]); surv.thr = 90.0; surv._tick10(); durst.append(90.0 - surv.thr)
	ok.call("Wüste macht durstig (%.1f statt %.1f)" % [durst[1], durst[0]], durst[1] > durst[0] * 1.9)
	player.global_position = _biom_platz(1, mitte[1]); seasons._process(0.1); ok.call("Schneeland ist kalt", seasons.cold)
	player.global_position = _biom_platz(0, mitte[0]); seasons._process(0.1); ok.call("Grasland ist nicht kalt", not seasons.cold)
	surv.god = true
	if path != "" and DisplayServer.get_name() != "headless":
		while imp and (imp.baking or not _imp_ready): await get_tree().process_frame   # ferne Bäume (Bildtafeln) fertig backen lassen
		for k in (0 if path.ends_with("tiere") else 4):   # …=<pfad>tiere: nur das Tierbild
			var p := _biom_platz(k, mitte[k]); player.global_position = p + Vector3(0, 0.5, 0)
			for e in [["nah", 16.0, 4.0], ["weit", 60.0, 30.0]]:
				var von: Vector3 = p + Vector3(-1, 0, 0.6).normalized() * float(e[1]); von.y = maxf(maxf(h(von.x, von.z), WATER_H), maxf(h((von.x + p.x) * 0.5, (von.z + p.z) * 0.5), p.y)) + float(e[2])
				await _look_shot("%s_%d_%s.png" % [path, k, e[0]], von, p + Vector3(0, 2.5, 0))
		var tp := _biom_platz(2, mitte[2]); player.global_position = tp + Vector3(0, 0.5, 30)   # Tiere nebeneinander: Original und Biome-Art
		var i := 0
		for t in ["fuchs", "polarfuchs", "kitfuchs", "wolf", "polarwolf"]:
			var q := tp + Vector3(i * 1.1 - 2.2, 0, 0); q.y = h(q.x, q.z); i += 1
			var c = creatures.spawn(t, q); creatures.list.erase(c); c.rotation.y = 1.2; c.model.visible = true
		await _look_shot(path + "_tiere.png", Vector3(tp.x, h(tp.x, tp.z + 3.2) + 1.3, tp.z + 3.2), tp + Vector3(0, 0.3, 0))
		map._make_tex(); map.tex.get_image().save_png(path + "_karte.png")
	print("BIOM fertig"); get_tree().quit()

## flache, trockene Stelle eines Gebiets nahe seiner Mitte, abseits von Orten
func _biom_platz(k: int, m: Vector3) -> Vector3:
	for i in 4000:
		var a := i * 2.4; var r := sqrt(i) * SIZE * 0.007; var p := m + Vector3(cos(a), 0, sin(a)) * r
		if absf(p.x) > SIZE * 0.45 or absf(p.z) > SIZE * 0.45 or Biome.bei(p) != k or not walkable(p) or not _grassy(p.x, p.z): continue
		if realm.places.any(func(q): return Vector2(q["pos"].x - p.x, q["pos"].z - p.z).length() < 45.0): continue
		p.y = h(p.x, p.z); return p
	return m

## Bilder eines Volks: Hauptstadt, Dorf und Leute nebeneinander (--volkbild=<pfad>)
func _tv() -> String: return OS.get_environment("KD_VOLK") if OS.get_environment("KD_VOLK") != "" else "rom"   # Volk für die Tests
func _volkbild(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	surv.god = true; tod = 0.42; _apply_tod(); ui.visible = false; weather.forced = 0; seasons.forced = 0
	while imp and (imp.baking or not _imp_ready): await get_tree().process_frame
	var rp: Array = realm.places.filter(func(p): return realm.volk_von(p) == _tv())
	print("VOLK %s: " % _tv(), rp.map(func(p): return "%s (%s)" % [p["nm"], "Hauptstadt" if p.get("cap", false) else ("Arbeit" if p.has("work") else p["t"])]))
	var burg: Dictionary = rp.filter(func(p): return p.get("cap", false))[0]; var df: Array = rp.filter(func(p): return p["t"] == "v" and not p.has("work"))
	if path.ends_with("menue"):   # …=<pfad>menue: nur die Menüs
		title.show_title(); await get_tree().create_timer(2.0).timeout; await _shot(path + "_titel.png")
		title.show_volk(); await get_tree().create_timer(3.0).timeout; await _shot(path + "_volk.png"); print("VOLK fertig"); get_tree().quit(); return
	# Zweistöckiges Haus von vorn und ein Kämpfer mit Schild von der Schildseite (KD_NUR=haus: nur diese beiden)
	var hpl: Vector3 = _biom_platz(2, HUT_POS if not Biome.an else Vector3(cos(Biome._ban[2]), 0, sin(Biome._ban[2])) * SIZE * 0.36); hpl.y = h(hpl.x, hpl.z); player.global_position = hpl + Vector3(3, 1, 12)
	var hw := Node3D.new(); hw.set_meta("volk", _tv()); add_child(hw); var hn: Node3D = load("res://scripts/house.gd").make(6, 6, "plaster", "wohnen", 1); hn.position = hpl; hw.add_child(hn); hn._vary()
	var kr = creatures.spawn("ritter", hpl + Vector3(0, 0, 7), {"volk": _tv(), "herald": Volk.V[_tv()]["col"]}); creatures.list.erase(kr); kr.rotation.y = -1.1
	await get_tree().create_timer(3.0).timeout
	await _look_shot(path + "_haus.png", hpl + Vector3(6, 4.5, 11), hpl + Vector3(0, 2.8, 0))
	var kp: Vector3 = kr.global_position; await _look_shot(path + "_schild.png", kp + Vector3(0, 1.5, 2.6), kp + Vector3(0, 0.9, 0)); creatures.remove(kr); hw.queue_free()
	if OS.get_environment("KD_NUR") == "haus": print("VOLK fertig"); get_tree().quit(); return
	for e in [["burg", burg], ["dorf", df[0] if not df.is_empty() else burg]]:
		var c: Vector3 = e[1]["pos"]; c.y = h(c.x, c.z); player.global_position = c + Vector3(3, 1, 9)
		var d: Vector3 = ((e[1].get("door", c + Vector3(0, 0, 1)) as Vector3) - c); d.y = 0; d = d.normalized()
		for q in [["nah", 17.0, 5.0, 4.0], ["schraeg", 44.0, 30.0, 2.0]]:
			var von: Vector3 = c + d.rotated(Vector3.UP, 0.25) * float(q[1]); von.y = h(von.x, von.z) + float(q[2])
			await _look_shot("%s_%s_%s.png" % [path, e[0], q[0]], von, c + Vector3(0, q[3], 0))
	var p := _biom_platz(2, HUT_POS if not Biome.an else Vector3(cos(Biome._ban[2]), 0, sin(Biome._ban[2])) * SIZE * 0.36); player.global_position = p + Vector3(0, 0.5, 40)
	var i := 0
	for t in [["soldat", {}], ["soldat", {}], ["soldat", {"arms": ["spear"]}], ["ritter", {}], ["berittener", {}]]:
		var o: Dictionary = t[1].duplicate(); o["volk"] = _tv(); o["herald"] = Volk.V[_tv()]["col"]
		var q := p + Vector3(i * 1.5 - 6.0, 0, 0); q.y = h(q.x, q.z); i += 1
		var k = creatures.spawn(t[0], q, o); creatures.list.erase(k); k.rotation.y = 0.35
	for t in [["Bürger", true, "bauer"], ["Bürgerin", false, "bauer"], ["Händler A", true, "bauer"], ["Vorsteher A", true, "koenig"], ["Kaiser", true, "koenig"]]:
		var q := p + Vector3(i * 1.35 - 5.2, 0, 0); i += 1
		var lk := {"male": t[1], "role": t[2]}
		if t[0] == "Vorsteher A": lk["pk_hide"] = "Crown|Cape"
		var k = settlers.spawn({"nm": t[0], "male": t[1], "rec": false, "volk": _tv(), "look": lk}, q); settlers.list.erase(k); k.rotation.y = 0.35
	await _look_shot(path + "_leute.png", Vector3(p.x + 0.4, h(p.x, p.z + 9.0) + 2.0, p.z + 9.0), p + Vector3(0.4, 1.0, 0))
	await _look_shot(path + "_legion.png", Vector3(p.x - 4.2, h(p.x - 4.2, p.z + 4.0) + 1.5, p.z + 4.0), p + Vector3(-4.2, 1.0, 0))
	if laufbahn.start(_tv()):   # Startmodus: Rückblick auf die eigene Figur als Bürger und als Zenturio, dazu die Reich-Seite
		ui.visible = true
		for st in [["buerger", 0], ["zenturio", 230]]:
			if st[1] > 0: laufbahn.verdienst(st[1])
			await get_tree().create_timer(4.0 if st[1] == 0 else 9.0).timeout
			var q: Vector3 = player.global_position; var hp: Vector3 = realm.places[laufbahn.heim]["pos"]; var d := (q - hp); d.y = 0; d = d.normalized()
			player.model_yaw = atan2(d.x, d.z); player.visible = true
			await _look_shot("%s_%s.png" % [path, st[0]], q + d * 4.5 + Vector3(0, 1.7, 0), q + Vector3(0, 0.9, 0))
		var body: VBoxContainer = ui.window("Reich", "_realm", 900.0, "", 640.0); diplomacy.fill(body); await get_tree().create_timer(1.0).timeout; await _shot(path + "_reich.png"); ui.close_window()
		player.global_position += Vector3(0, 0, 0); title.show_title(); await get_tree().create_timer(2.0).timeout; await _shot(path + "_titel.png")
		title.show_volk(); await get_tree().create_timer(3.0).timeout; await _shot(path + "_menue.png"); title.show_slots(); await get_tree().create_timer(3.0).timeout; await _shot(path + "_slots.png")
	print("VOLK fertig"); get_tree().quit()

## Test Volk-Modus: --volktest (Regeln), --volktest=speichern, danach --volktest=laden ohne --seed
func _volktest(art: String) -> void:
	await get_tree().create_timer(1.5).timeout
	var ok := func(t: String, b: bool) -> void: print("VOLK ", t, ": ", "OK" if b else "FEHLER")
	var L = laufbahn; var R = realm
	if art == "echt":   # Weg aus dem Menü: Auswahl → Welt wird neu gebaut → Start im Dorf
		if not Engine.has_meta("vt_echt"):
			Engine.set_meta("vt_echt", true); title._new_game(false, false, _tv()); title.look = {"pk": "Hunter", "male": true, "name": "Test", "ws": 0, "dif": 1}; title._start_new(); return
		ok.call("Neues Spiel aus dem Menü startet als Bürger in %s" % (R.places[L.heim]["nm"] if L.an() else "–"), L.an() and L.rang == 0 and player.global_position.distance_to(R.places[L.heim]["pos"]) < 14.0 and String(Engine.get_meta("volk_new", "")) == "")
		get_tree().quit(); return
	if art == "laden":
		print("VOLK geladen ", L.save_state(), " Trupp ", R.army_alive().size()); ok.call("nach dem Laden noch Zenturio", L.an() and L.rang == 3 and L.ver == 270)
		ok.call("Kleidung geladen", String(player.model.get_meta("pk_p").get("rolle", "")) == "ritter")
		ok.call("Heimat ist noch römisch", L.eigener_ort(R.places[L.heim])); get_tree().quit(); return
	ok.call("ohne Volk-Modus passiert nichts", not L.an() and L.trupp() == 0 and L.save_state().is_empty())
	ok.call("Start als Römer", L.start(_tv()))
	var hm: Dictionary = R.places[L.heim]
	ok.call("Start im eigenen Dorf %s" % hm["nm"], player.global_position.distance_to(hm["pos"]) < 14.0 and start_set and L.rangname() == "Bürger")
	ok.call("eigenes Reich verbündet, ein Feind im Krieg", diplomacy.allied.has(L.heim) and diplomacy.war.size() >= 1 and not diplomacy.war.keys().any(func(i): return L.eigener_ort(R.places[i])))
	# Eigene Soldaten lassen dich in Ruhe, fremde nicht
	var cap: Dictionary = R.places[int(R.realms[L.reich]["cap"])]; var g = cap["guards"][0]
	player.global_position = g.global_position + Vector3(0, 0.3, 2.5); var hp0: float = surv.hp; weather.forced = 0; tod = 0.45
	await get_tree().create_timer(6.0).timeout
	ok.call("eigene Soldaten greifen nicht an (%.0f → %.0f)" % [hp0, surv.hp], surv.hp >= hp0 - 0.5 and not cap["guards"].any(func(c): return is_instance_valid(c) and c.foe == player))
	ok.call("eigene Leute zählen nicht als Feind", creatures._hostiles.all(func(c): return String(c.spec.get("volk", "")) != _tv()))
	var fremd: Dictionary = R.places[diplomacy.war.keys()[0]]; var fg = fremd["guards"][0]; surv.hp = surv.max_hp(); surv.god = true   # nicht sterben, nur sehen, ob sie angreifen
	player.global_position = fg.global_position + Vector3(sin(fg.yaw), 0.1, cos(fg.yaw)) * 3.0; await get_tree().create_timer(7.0).timeout
	ok.call("feindliche Soldaten greifen an", surv.hp < surv.max_hp() or fremd["guards"].any(func(c): return is_instance_valid(c) and (c.aggro or c.aware > 0.5)))
	surv.hp = surv.max_hp(); surv.god = true; player.global_position = hm["pos"] + Vector3(3, 1, 3)
	# Verdienst
	L.auftrag(hm); ok.call("Auftrag im eigenen Ort +18", L.ver == 18)
	var b = creatures.spawn("bandit", player.global_position + Vector3(4, 0, 0)); creatures.died(b, player); creatures.remove(b); ok.call("Bandit +3", L.ver == 21)
	var le = creatures.spawn("soldat", player.global_position + Vector3(4, 0, 0), {"volk": _tv(), "herald": L.farbe()}); creatures.died(le, player); creatures.remove(le); ok.call("eigener Legionär bringt nichts", L.ver == 21)
	L.verdienst(20); ok.call("Legionär mit Schwert, Schild, Rüstung", L.rang == 1 and surv.owns("sword") and surv.owns("shield") and surv.owns("arm2" if L.v == "rom" else "arm") and surv.arm_e() == ("arm2" if L.v == "rom" else "arm"))
	ok.call("Volk-Stärken wirken (Schutz %.2f, Tempo %.2f)" % [surv.arm_f(), L.wert("tempo")], is_equal_approx(surv.arm_f(), (0.35 if L.v == "rom" else 0.55) * float(Volk.V[L.v]["werte"]["schutz"])) and L.wert("tempo") == float(Volk.V[L.v]["werte"]["tempo"]))
	ok.call("trägt jetzt Uniform", String(player.model.get_meta("pk_p").get("rolle", "")) == "wache")
	L.verdienst(270 - L.ver); await get_tree().process_frame
	ok.call("Zenturio führt 5 Mann (%d)" % R.army_alive().size(), L.rang == 3 and R.army_alive().size() == 5 and R.army_alive().all(func(u): return u.spec.get("volk", "") == _tv()))
	if art == "speichern": surv.save_game(); print("VOLK gespeichert"); get_tree().quit(); return
	creatures.day += 1; tod = 0.4; var c0: int = surv.count("coin"); L._process(0.1); ok.call("Sold am Morgen (+%d)" % (surv.count("coin") - c0), surv.count("coin") - c0 == 15)
	R._conquer(fremd); ok.call("eroberte Festung gehört Rom, nicht dir", not fremd["own"] and L.eigener_ort(fremd) and L.ver == 340)
	L.verdienst(1400); ok.call("ohne Thron höchstens Legat", L.rang == 5 and L.bereit_fuer_thron())
	R.villager_talk(cap["king"]); await get_tree().process_frame; ok.call("Audienz beim Kaiser öffnet sich", ui.open != null and ui.open != false); ui.close_window()
	L.kroenen(cap["king"]); ok.call("Kaiser besitzt das ganze Reich", L.herrscher() and R.places.filter(func(p): return L.eigener_ort(p)).all(func(p): return p["own"]))
	var bx := VBoxContainer.new(); add_child(bx); diplomacy.fill(bx); ok.call("Reich-Seite zeigt Laufbahn", bx.get_child_count() > 2)
	for i in 30: await get_tree().process_frame
	print("VOLK fertig"); get_tree().quit()

## Test Feldzüge im Volk-Modus: --volkfeldtest (Regeln), --volkfeldtest=<bild> (dazu Bilder)
func _volkfeldtest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	var ok := func(t: String, b: bool) -> void: print("FELD ", t, ": ", "OK" if b else "FEHLER")
	var L = laufbahn; var R = realm
	tod = 0.42; weather.forced = 0; R._war_t = 1e9; L.start(_tv()); L.verdienst(40); surv.god = true
	if path == "": await _feldschlacht(ok)
	# C: ganzer Feldzug – Ruf, antreten, marschieren, stürmen
	var F = L.feldzug; var bild := path != ""
	var mit := func() -> void:   # Spieler läuft in seiner Lücke mit
		if F.an() and int(F.zug["st"]) != F.WEHR: var q: Vector3 = F.zug["p"]; player.global_position = Vector3(q.x, h(q.x, q.z) + 0.1, q.z)
	player.global_position = R.places[L.heim]["pos"] + Vector3(3, 1, 3); F.zug = {}; F._t = 0.0; tod = 0.42
	await get_tree().create_timer(0.5).timeout
	ok.call("C Reich ruft zum Feldzug", F.an() and int(F.zug["st"]) == F.SAMMELN and F.text() != "" and F.ziel() != Vector3.INF)
	var ver0: int = L.ver; var tp: Dictionary = F.ort(); print("FELD C Ziel %s, %d m, Tor zu %s, Besatzung %d" % [tp["nm"], int((tp["pos"] as Vector3).distance_to(F.zug["p"])), R.gate_closed(tp), tp["guards"].size()])
	var tor_zu: bool = R.gate_closed(tp)   # Teil A schlägt es manchmal schon ein, dann gibt es keinen Block davor
	mit.call(); await get_tree().create_timer(4.0).timeout
	ok.call("C angetreten, %d Mann stehen bereit" % F.zug["u"].size(), F.zug["dabei"] and F.zug["u"].size() == F.mann() and F.zug["u"].all(func(u): return L.eigen(u) and u.foe != player))
	if bild: await _feldbild(path + "_sammeln.png", 7.0, 3.2)
	var sv = JSON.parse_string(JSON.stringify(L.save_state())); L.load_state(sv)
	ok.call("C übersteht Speichern und Laden", F.an() and F.zug["dabei"] and int(F.zug["n"]) == F.mann() and F.zug["p"].distance_to(player.global_position) < 2.0)
	for u in creatures.list.duplicate(): if u.has_meta("fz") and not F.zug["u"].has(u): creatures.remove(u)
	F.zug["t"] = 0.5; await get_tree().create_timer(1.5).timeout; ok.call("C Legion marschiert", int(F.zug["st"]) == F.MARSCH)
	var start: Vector3 = F.zug["p"]; Engine.time_scale = 4.0; var schlacht := false; var block := false; var weit := 0.0; var abst := []
	var cn := 0; var nahe := []
	for i in 1500:
		await get_tree().create_timer(0.5).timeout
		if not F.an(): break
		mit.call(); tod = 0.42; surv.hp = surv.max_hp()
		if int(F.zug["st"]) == F.MARSCH:
			weit = start.distance_to(F.zug["p"]); cn += 1
			if cn % 8 == 0: abst.append(F.zug["u"].map(func(u): return Vector2(u.position.x - F.zug["p"].x, u.position.z - F.zug["p"].z).length()).max())
			if cn == 6 and bild: Engine.time_scale = 1.0; await get_tree().create_timer(2.0).timeout; await _feldbild(path + "_marsch.png", 9.0, 3.5); _feldsprung(tp)
		if int(F.zug["st"]) == F.SCHLACHT:
			if not schlacht: print("FELD C Schlacht beginnt nach %d m, %d Mann" % [int(weit), F.zug["u"].size()])
			schlacht = true; Engine.time_scale = 1.0 if F.dicht() else 4.0   # Block in Echtzeit messen: bei vierfacher Zeit schießen die Männer über ihren Platz hinaus
			if F.dicht():   # Verlauf mitschreiben: wie dicht steht der Block, wie lange hält das Tor
				nahe.append([F.zug["u"].filter(func(u): return is_instance_valid(u) and u.position.distance_to(F.zug["p"]) < 3.5).size(), F.zug["u"].size(), int(float(tp.get("ghp", 100.0)))])
			if F.dicht() and not block and F.zug["u"].filter(func(u): return is_instance_valid(u) and u.position.distance_to(F.zug["p"]) < 3.5).size() >= 5:
				block = true; print("FELD C Schildblock steht vor dem Tor")
				if bild: Engine.time_scale = 1.0; await _feldbild(path + "_tor.png", 7.0, 3.0); await _feldbild(path + "_tor2.png", -6.0, 6.5); Engine.time_scale = 4.0
	Engine.time_scale = 1.0
	print("FELD C größter Abstand zur Reihe (m): ", abst.map(func(x): return snappedf(x, 0.1)))
	print("FELD C Block [am Platz, Mann, Tor] ", nahe)
	ok.call("C Marsch kommt an und die Schlacht beginnt", schlacht); ok.call("C Schildblock vor dem Tor", block or not tor_zu)
	ok.call("C Schildblock hält zusammen", nahe.is_empty() or nahe.filter(func(e): return e[0] * 2 >= e[1]).size() * 4 >= nahe.size() * 3)
	ok.call("C Feldzug endet, Verdienst +%d" % (L.ver - ver0), not F.an() and L.ver >= ver0 + 10)
	print("FELD C Ausgang: ", "SIEG" if L.eigener_ort(tp) else "Niederlage")
	if L.eigener_ort(tp): ok.call("C eroberte Burg ist verbündet und nicht dein Eigentum", diplomacy.allied.has(R.places.find(tp)) and not tp["own"] and not diplomacy.war.has(R.places.find(tp)))
	# D: nicht mitgehen
	player.global_position = R.places[L.heim]["pos"] + Vector3(3, 1, 3); R.camps = []; ver0 = L.ver
	if F.ziele(R.places[L.heim]["pos"]).is_empty(): aufstand.rebell(aufstand.burgen()[0])   # kleine Welt, alles erobert: das nächste Ziel ist ein Aufstand
	ok.call("D nächster Ruf", F.rufen())
	F.zug["p"] += Vector3(0, 0, 0); F.zug["dabei"] = false; F.zug["t"] = 0.0; player.global_position = F.zug["p"] + Vector3(60, 0, 0); player.global_position.y = h(player.global_position.x, player.global_position.z) + 0.3; await get_tree().create_timer(1.0).timeout
	ok.call("D Legion zieht ohne dich, kein Verlust", not F.an() and R.camps.size() == 1 and int(R.camps[0]["k"]) == L.reich and L.ver == ver0)
	for c in R.camps: R._camp_despawn(c)
	R.camps = []
	# E: Ort verteidigen
	var hm: Dictionary = R.places[L.heim]; var fk: int = (L.reich + 1) % R.realms.size(); player.global_position = hm["pos"] + Vector3(3, 1, 3)
	R.camps.append({"k": fk, "ti": L.heim, "p": hm["pos"] + Vector3(70, 0, 0), "units": [], "n": 3}); F.wehr(L.heim, 3); ver0 = L.ver
	ok.call("E Ruf zur Verteidigung", F.an() and int(F.zug["st"]) == F.WEHR); Engine.time_scale = 3.0
	for i in 60:
		await get_tree().create_timer(1.0).timeout
		if not F.an(): break
		player.global_position = hm["pos"] + Vector3(3, 1, 3); surv.hp = surv.max_hp()
		if i > 8:
			for u in (R.battle.get("units", []) as Array).duplicate(): if is_instance_valid(u) and u.alive(): u.take_damage(25.0, player)
	Engine.time_scale = 1.0
	ok.call("E Dorf gehalten, Verdienst +%d" % (L.ver - ver0), not F.an() and L.eigener_ort(hm) and L.ver >= ver0 + 20)
	# F: Legat wählt das Ziel
	L.verdienst(maxi(0, 850 - L.ver)); var bx := VBoxContainer.new(); add_child(bx); F.karte(bx)
	ok.call("F Legat sieht Ziele zur Auswahl (%d)" % (bx.get_child_count() - 1), L.rang == 5 and bx.get_child_count() > 1); bx.queue_free()
	if bild: var body: VBoxContainer = ui.window("Reich", "_realm", 900.0, "", 640.0); diplomacy.fill(body); await get_tree().create_timer(1.0).timeout; await _shot(path + "_reich.png"); ui.close_window()
	player.global_position = hm["pos"] + Vector3(3, 1, 3); ok.call("F Ziel bestimmt, Legion sammelt sich", F.rufen(F.ziele(hm["pos"])[0])); F.zurueckrufen(); ok.call("F zurückgerufen", not F.an())
	print("FELD fertig"); get_tree().quit()

## Bild der Legion von vorn (z > 0) oder hinten (z < 0)
func _feldbild(path: String, z: float, y: float) -> void:
	var F = laufbahn.feldzug; var p: Vector3 = F.zug["p"]; var d: Vector3 = F.zug["dir"]; var v := p + d.rotated(Vector3.UP, 0.45) * z
	v.y = maxf(h(v.x, v.z), h(p.x, p.z)) + y; player.visible = true; player.model_yaw = atan2(d.x, d.z) + PI
	await _look_shot(path, v, p + Vector3(0, 1.0, 0))

## Nur für Bilder: Legion ans Ziel versetzen (der Marsch dauert beim Rendern zu lange)
func _feldsprung(tp: Dictionary) -> void:
	var Z: Dictionary = laufbahn.feldzug.zug; var o: Vector3 = tp["gate"] - tp["pos"]; o.y = 0; o = o.normalized()
	var p: Vector3 = tp["pos"] + o * 66.0; p.y = h(p.x, p.z); Z["p"] = p; Z["dir"] = -o; Z["weg"] = [tp["pos"]]; var i := 0
	for u in Z["u"]: var q: Vector3 = laufbahn.feldzug._reihe(i); u.position = Vector3(q.x, h(q.x, q.z), q.z); i += 1
	player.global_position = p

## Teil A und B: Heere des eigenen Volks an Burg und Dorf
func _feldschlacht(ok: Callable) -> void:
	var L = laufbahn; var R = realm
	var burg: Dictionary = L.feldzug.ziele(R.places[L.heim]["pos"])[0]   # Königsburg nur, wenn es sonst keine fremde gibt
	var out: Vector3 = burg["gate"] - burg["pos"]; out.y = 0; out = out.normalized()
	# A: römisches Heer stürmt eine Burg, Spieler steht daneben
	var p0: Vector3 = burg["gate"] + out * 22.0 + out.cross(Vector3.UP) * 14.0; player.global_position = Vector3(p0.x, h(p0.x, p0.z) + 0.5, p0.z)
	var us := []
	for i in 7:
		var q: Vector3 = burg["gate"] + out * (18.0 + i / 3 * 2.0) + out.cross(Vector3.UP) * (i % 3 - 1) * 2.0; q.y = h(q.x, q.z)
		us.append(creatures.spawn("soldat", q, {"volk": _tv(), "herald": L.farbe()}))
	R._battle_start(burg, L.reich, us)
	Engine.time_scale = 3.0
	var kampf := false; var tor := false
	for i in 80:
		await get_tree().create_timer(3.0).timeout
		kampf = kampf or us.any(func(u): return is_instance_valid(u) and u.alive() and u.foe != null and is_instance_valid(u.foe) and u.foe != player)
		tor = tor or float(burg.get("ghp", 100.0)) < 99.0 or bool(burg.get("gbroken", false))
		if R.battle.is_empty(): break
	print("FELD A Angreifer übrig ", us.filter(func(u): return is_instance_valid(u) and u.alive()).size(), " Tor ", burg.get("ghp"), " Reich ", burg["realm"])
	ok.call("A Legion greift das Tor an", tor); ok.call("A Legion kämpft gegen die Besatzung", kampf)
	# B: Dorf – Dorfwachen und Legionäre kämpfen gegeneinander; ein Treffer daneben macht Kameraden nicht zu Feinden
	Engine.time_scale = 1.0
	var dorf: Dictionary = R.places.filter(func(p): return p["t"] == "v" and not L.eigener_ort(p) and not p.has("work"))[0]
	dorf["stage"] = maxi(1, int(dorf.get("stage", 0))); R._village_guards(dorf)
	player.global_position = dorf["pos"] + Vector3(6, 1, 12); player.global_position.y = h(player.global_position.x, player.global_position.z) + 0.5
	us = []
	for i in 4:
		var q: Vector3 = R._begehbar_bei(dorf["pos"] + Vector3(i * 1.5 - 3.0, 0, 14)); q.y = h(q.x, q.z); us.append(creatures.spawn("soldat", q, {"volk": _tv(), "herald": L.farbe()}))
	R._battle_start(dorf, L.reich, us)
	var gs: Array = settlers.list.filter(func(q): return is_instance_valid(q) and q.has_meta("vguard") and q.villager == dorf["nm"])
	var w0: float = gs.map(func(g): return g.hp).reduce(func(x, y): return x + y, 0.0); var a0: float = us.map(func(u): return u.hp).reduce(func(x, y): return x + y, 0.0)
	var w1 := w0; var a1 := a0
	for i in 60:   # nur solange die Schlacht läuft messen, danach räumt das Spiel die Kämpfer weg
		await get_tree().create_timer(1.0).timeout
		if R.battle.is_empty(): break
		w1 = gs.filter(func(g): return is_instance_valid(g) and g.alive()).map(func(g): return g.hp).reduce(func(x, y): return x + y, 0.0)
		a1 = us.filter(func(u): return is_instance_valid(u) and u.alive()).map(func(u): return u.hp).reduce(func(x, y): return x + y, 0.0)
	if w1 >= w0: for e in us + gs: if is_instance_valid(e): print("FELD B steht: ", e.position - dorf["pos"], " ", e.get("state"), " ", e.get("foe"))
	print("FELD B Wachen %d (%.0f → %.0f)  Legion %.0f → %.0f  Schlacht läuft noch: %s" % [gs.size(), w0, w1, a0, a1, not R.battle.is_empty()])
	ok.call("B Legionäre bekämpfen die Dorfwachen", w1 < w0); ok.call("B Dorfwachen wehren sich", a1 < a0)
	R.battle = {}
	for u in us: if is_instance_valid(u): creatures.remove(u)
	var pp: Vector3 = player.global_position
	var rf = creatures.spawn("soldat", pp + Vector3(2, 0, 0), {"volk": _tv(), "herald": L.farbe()}); var ff = creatures.spawn("soldat", pp + Vector3(-2, 0, 0), {})
	ff.take_damage(1.0, player); ok.call("B Kamerad bleibt Freund, wenn du daneben kämpfst", L.eigen(rf)); creatures.remove(rf); creatures.remove(ff)

## Dorfleben messen: wer will laufen und kommt nicht voran? (--dorftest, KD_ORTE = Zahl der Dörfer)
func _dorftest() -> void:
	await get_tree().create_timer(2.0).timeout
	surv.god = true; weather.forced = 0; Engine.time_scale = 3.0
	var orte: Array = realm.places.filter(func(p): return p["t"] == "v")
	var summe := 0; var lauf := 0; var drin := 0; var probe := 0; var lang := 0; var fest_max := {}
	for pl in orte.slice(0, int(OS.get_environment("KD_ORTE")) if OS.get_environment("KD_ORTE") != "" else 4):
		var c: Vector3 = pl["pos"]; player.global_position = Vector3(c.x + 1.0, h(c.x, c.z) + 14.0, c.z); player.set_physics_process(false); tod = 0.35
		await get_tree().create_timer(3.0).timeout
		while not wege.gitter(c)["fertig"]: await get_tree().process_frame   # auf dem Weg ins Dorf ist es längst fertig
		var leute: Array = settlers.list.filter(func(s): return is_instance_valid(s) and s.villager == pl["nm"])
		var merk := {}; var fest := {}; var bei := {}; var reihe := {}
		for i in 60:   # 60 × 2 s Spielzeit
			await get_tree().create_timer(2.0).timeout; tod = 0.35
			for s in leute:
				if not is_instance_valid(s): continue
				probe += 1
				if not walkable(s.position): drin += 1; bei[s.nm] = "im Hindernis"
				var will: bool = (s.vwork.has("phase") and int(s.vwork["phase"]) in [0, 2]) or (s.vwork.is_empty() and s.state == "go" and Vector2(s.goal.x - s.position.x, s.goal.z - s.position.z).length() > 1.0)
				if s.has_meta("vguard") and creatures.nearest_hostile(s.position, 20.0) != null: will = false   # Wache kämpft gerade
				if not will: reihe[s] = 0
				if will and merk.has(s) and merk[s][1]:
					lauf += 1
					if (merk[s][0] as Vector3).distance_to(s.position) < 0.5:
						summe += 1; fest[s.nm] = int(fest.get(s.nm, 0)) + 1
						reihe[s] = int(reihe.get(s, 0)) + 1
						if reihe[s] == 2: lang += 1
						if OS.has_environment("KD_FEST"):
							var zi: Vector3 = s.goal if s.vwork.is_empty() else (s.vwork["to"] if s.vwork.has("to") and int(s.vwork["phase"]) == 0 else (s.vwork["spot"]["p"] if s.vwork.has("spot") and int(s.vwork["phase"]) == 0 else s.vwork.get("home", s.wander_home)))
							print("DORF fest: ", s.nm, " r ", snappedf(c.distance_to(s.position), 0.1), " Ziel r ", snappedf(c.distance_to(zi), 0.1), " Abstand ", snappedf(s.position.distance_to(zi), 0.1), " Weg ", s._weg.size(), " ", s.vwork.get("k", ""), " ph ", s.vwork.get("phase", "-"), " tempo ", s.speed, " frei ", walkable(zi), " Reihe ", reihe[s], " foe ", s.get("foe") != null, " state ", s.state, " hang ", s._hang_n, " bewegt ", snappedf((merk[s][0] as Vector3).distance_to(s.position), 0.01))
					else: reihe[s] = 0
				merk[s] = [s.position, will]
		fest_max[pl["nm"]] = [leute.size(), fest, bei]
	Engine.time_scale = 1.0
	for k in fest_max: print("DORF ", k, " Leute ", fest_max[k][0], " fest (je 2 s) ", fest_max[k][1], " ", fest_max[k][2])
	var t0 := Time.get_ticks_usec(); var gt: Dictionary = wege.gitter(orte[0]["pos"]); gt["i"] = 0; gt["alt"] = 99.0
	for i in 40: wege._process(0.016)
	var t1 := Time.get_ticks_usec(); for i in 40: wege.weg(orte[0]["pos"], orte[0]["pos"] + Vector3(-14, 0, 6), orte[0]["pos"] + Vector3(15, 0, -9))
	print("DORF Zeit: Raster %.2f ms je Bild (nur beim Aufbau), ein Weg %.2f ms" % [(t1 - t0) / 40000.0, (Time.get_ticks_usec() - t1) / 40000.0])
	print("DORF ERGEBNIS: %d von %d Laufproben ohne Fortschritt (%.1f %%), %d von %d Proben im Hindernis, %d-mal länger als 4 s gestanden" % [summe, lauf, 100.0 * summe / maxf(1.0, lauf), drin, probe, lang])
	get_tree().quit()

## Kleinkram an Häusern: schwebt oder versinkt etwas? (--kramtest) Prüft nach dem Laden und nachdem man wirklich im Dorf war
func _kramtest() -> void:
	await get_tree().create_timer(3.0).timeout
	surv.god = true
	var messen := func(wann: String) -> void:
		var n := 0; var schlecht := []
		for pl in realm.places:
			if pl["t"] != "v": continue
			var kand := []
			for a in (pl["node"] as Node).get_children():
				if a.has_method("add_ramp"):
					for b in a.get_children(): if b.has_meta("aussen"): kand.append(b)
				elif a is Node3D and not a.has_meta("nah") and not a is MultiMeshInstance3D: kand.append(a)
				elif a is MultiMeshInstance3D: kand.append(a)
			for k in kand:
				var kisten := []
				if not (k as Node3D).visible: continue   # kein ebener Fleck: weggelassen
				for m in (k as Node).find_children("*", "GeometryInstance3D", true, false) + ([k] if k is GeometryInstance3D else []):
					if m is MeshInstance3D and (m as MeshInstance3D).mesh: kisten.append([k.name, (m as Node3D).global_transform * (m as MeshInstance3D).mesh.get_aabb()])
					elif m is MultiMeshInstance3D and (m as MultiMeshInstance3D).multimesh and (m as MultiMeshInstance3D).multimesh.mesh:
						var mm := (m as MultiMeshInstance3D).multimesh
						for i in mm.instance_count: kisten.append([String(k.name) + "/" + String(m.name) + "#" + str(i) + " " + mm.mesh.resource_name, (m as Node3D).global_transform * mm.get_instance_transform(i) * mm.mesh.get_aabb()])
				for e in kisten:
					var ab: AABB = e[1]
					if ab.size.length() > 3.0 or ab.size.length() < 0.35 or ab.size.x < 0.01: continue
					if not ["Barrel", "Crate", "Bench", "Bag", "Bucket", "Cart", "Holz", "Klein"].any(func(w): return String(e[0]).contains(w)): continue
					n += 1; var mi := ab.get_center(); var bo := vq(floori(mi.x / VX), floori(mi.z / VX)); var d := ab.position.y - bo
					if d > 0.12 and d < 2.0 or d < -0.35: schlecht.append([d, e[0], pl["nm"], ab.size, mi])
		schlecht.sort_custom(func(x, y): return absf(x[0]) > absf(y[0]))
		print("KRAM ", wann, ": ", n, " Teile, daneben ", schlecht.size())
		for s in schlecht.slice(0, 14): print("KRAM   %.2f m  %s  in %s  Größe %s  bei %s" % s)
	messen.call("nach dem Laden")
	for pl in realm.places.filter(func(p): return p["t"] == "v").slice(0, 5):
		player.global_position = pl["pos"] + Vector3(2, 1, 6); await get_tree().create_timer(5.0).timeout
	messen.call("nach Besuch")
	get_tree().quit()

## Häuser außen und innen ansehen (--hausschau=<pfad>, KD_HAUS="4x6,6x6b,4x4" nur diese, KD_ART=wohnen/taverne/…)
func _hausschau(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	surv.god = true; tod = 0.42; _apply_tod(); ui.visible = false; weather.forced = 0; seasons.forced = 0
	for c in creatures.list.duplicate(): creatures.remove(c)
	var p := _biom_platz(0, HUT_POS); clear_area(p, 24.0); player.visible = false
	var art := OS.get_environment("KD_ART") if OS.get_environment("KD_ART") != "" else "wohnen"
	var i := 0; var hs := []
	for t in (OS.get_environment("KD_HAUS") if OS.get_environment("KD_HAUS") != "" else "4x6,6x6b,4x4").split(","):
		var hn: Node3D = load("res://scripts/house.gd").make(int(t[0]), int(t[2]), "brick" if t.contains("b") else "plaster", art, int(t.get_slice("+", 1)) if t.contains("+") else 0)
		var q := p + Vector3(i * 11.0 - 11.0, 0, 0); q.y = load("res://scripts/house.gd").ground_top(self, q, 0.0, int(t[0]), int(t[2])) + 0.08
		hn.position = q; add_child(hn); hn._vary(); hn.add_ramp(0.1); hs.append([hn, t]); i += 1
		var tri := 0
		for m in hn.find_children("*", "MeshInstance3D", true, false): if (m as MeshInstance3D).mesh: tri += (m as MeshInstance3D).mesh.get_faces().size() / 3
		for m in hn.find_children("*", "MultiMeshInstance3D", true, false): tri += (m as MultiMeshInstance3D).multimesh.mesh.get_faces().size() / 3 * (m as MultiMeshInstance3D).multimesh.instance_count
		var kk := []   # stehen Möbel ineinander? (Grundflächen der Kollisionskisten)
		for cs in hn.find_children("*", "CollisionShape3D", true, false):
			var sb: Node = cs.get_parent()
			if sb is StaticBody3D and sb.collision_layer == 2: kk.append([String(sb.get_parent().name), (hn.global_transform.affine_inverse() * (cs as Node3D).global_transform) * AABB(-(cs as CollisionShape3D).shape.size * 0.5, (cs as CollisionShape3D).shape.size)])
		for x in kk.size():
			for z in range(x + 1, kk.size()):
				var sn: AABB = (kk[x][1] as AABB).intersection(kk[z][1]); if minf(sn.size.x, minf(sn.size.y, sn.size.z)) > 0.06: print("HAUS ineinander ", t, " ", art, ": ", kk[x][0], " + ", kk[z][0], " ", sn.size)
			var kb: AABB = kk[x][1]; if kb.position.y < 1.0 and String(kk[x][0]) != "Barrel" and kb.position.x < -hn.w * 0.5 + 1.55 and kb.end.x > -hn.w * 0.5 + 0.6 and kb.end.z > hn.d * 0.5 - 1.1 and kb.position.z < hn.d * 0.5: print("HAUS vor der Tür: ", t, " ", art, " ", kk[x][0])
		print("HAUS ", t, " innen/außen ohne Hülle: ", tri, " Dreiecke")
	player.global_position = p + Vector3(0, 0.5, 12); await get_tree().create_timer(3.0).timeout
	for e in hs:
		var hn: Node3D = e[0]; var o: Vector3 = hn.global_position; var w2: float = hn.w * 0.5; var d2: float = hn.d * 0.5
		player.global_position = o + Vector3(0, 0.3, d2 + 6.0)
		await _look_shot("%s_%s_aussen.png" % [path, e[1]], o + Vector3(w2 + 3.2, 3.0, d2 + 5.5), o + Vector3(0, 1.9, 0))
		player.global_position = o + Vector3(-w2 + 1.0, 0.3, d2 - 1.2)
		await _look_shot("%s_%s_innen1.png" % [path, e[1]], o + Vector3(-w2 + 0.75, 1.75, d2 - 0.5), o + Vector3(w2 * 0.45, 0.8, -d2 * 0.6))
		if OS.has_environment("KD_FENSTER"):   # hinausschauen, von außen hinein, nachts
			await _look_shot("%s_%s_fa.png" % [path, e[1]], o + Vector3(w2 - 1.0, 1.7, d2 - 1.7), o + Vector3(w2 - 1.0, 1.55, d2 + 6.0))
			await _look_shot("%s_%s_fb.png" % [path, e[1]], o + Vector3(w2 - 0.4, 1.75, d2 + 2.4), o + Vector3(w2 - 1.2, 1.3, 0))
			var alt := tod; tod = 0.93; _apply_tod(); await get_tree().create_timer(0.5).timeout
			await _look_shot("%s_%s_fc.png" % [path, e[1]], o + Vector3(w2 + 2.5, 1.9, d2 + 6.0), o + Vector3(0, 1.4, 0))
			for m in [11.0, 14.0, 17.0, 19.5, 21.5]: await _look_shot("%s_%s_fern%d.png" % [path, e[1], int(m * 2)], o + Vector3(w2, 2.0, d2 + m), o + Vector3(0.5, 1.6, d2))   # Übergang ohne Sprung
			await _look_shot("%s_%s_fd.png" % [path, e[1]], o + Vector3(w2 + 12, 4.0, d2 + 24.0), o + Vector3(0, 1.4, 0))
			await _look_shot("%s_%s_fe.png" % [path, e[1]], o + Vector3(w2 - 0.9, 1.8, d2 - 0.9), o + Vector3(-w2, 1.0, -d2))
			tod = alt; _apply_tod()
		if hn.floors == 0: await _look_shot("%s_%s_innen2.png" % [path, e[1]], o + Vector3(-w2 + 0.9, 1.9, -d2 + 0.7), o + Vector3(w2 * 0.6, 0.7, d2 * 0.4))
		else: await _look_shot("%s_%s_oben.png" % [path, e[1]], o + Vector3(w2 - 0.9, 3.12 + 1.8, -d2 + 0.8), o + Vector3(-w2 * 0.5, 3.12 + 0.6, d2 * 0.5))
	print("HAUS fertig"); get_tree().quit()

## Ein Dorf mit neuen Häusern von mehreren Seiten (--dorfbild=<pfad>)
func _dorfbild(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	surv.god = true; tod = 0.42; _apply_tod(); ui.visible = false; weather.forced = 0; seasons.forced = 0; player.visible = false
	var i := 0
	for pl in realm.places.filter(func(p): return p["t"] == "v" and not p.has("work") and realm.volk_von(p) == OS.get_environment("KD_VOLK")).slice(0, 2):
		var c: Vector3 = pl["pos"]; player.global_position = c + Vector3(2, 1, 6); await get_tree().create_timer(5.0).timeout
		for k in 3:
			var d := Vector3(cos(k * 2.1 + 0.6), 0, sin(k * 2.1 + 0.6)); var v: Vector3 = c + d * [9.0, 15.0, 11.0][k]; v.y = h(v.x, v.z) + [2.0, 6.0, 2.2][k]
			await _look_shot("%s_%d_%d.png" % [path, i, k], v, c - d * 5.0 + Vector3(0, 1.2, 0))
		i += 1
	print("DORFBILD fertig"); get_tree().quit()

## Kamele: Vorkommen, Zähmen, Reiten, Speichern, Gehege, Karawane (--kameltest[=<bild>], Bilder nur mit Grafik)
func _kameltest(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var ok := func(t: String, b: bool) -> void: print("KAMEL ", t, ": ", "OK" if b else "FEHLER")
	surv.god = true; tod = 0.42; _apply_tod(); weather.forced = 0; seasons.forced = 0
	var wild: Array = creatures.list.filter(func(c): return c.kind == "kamel")
	ok.call("wild in der Welt (%d)" % wild.size(), wild.size() >= 3)
	ok.call("alle in der Wüste", wild.filter(func(k): return Biome.bei(k.position) != Biome.WUESTE).is_empty())
	var c = wild[0]; c.set_process(false); var p: Vector3 = c.position
	player.global_position = p + Vector3(2.2, 0.6, 2.2); player.yaw = PI * 0.25; await get_tree().create_timer(4.0).timeout
	if path != "":
		ui.visible = false; player.visible = false; player.set_physics_process(false)
		for o in creatures.list.duplicate(): if o.kind != "kamel": creatures.remove(o)
		await _look_shot(path + "_1wild.png", p + Vector3(4.5, 2.0, 5.0), p + Vector3(0, 1.2, 0)); c.set_process(true); player.visible = true; player.set_physics_process(true)
	surv.inv["carrot"] = 0; surv.inv["wheat"] = 0; surv.inv["berry"] = 0
	creatures.feed_mount(c); ok.call("ohne Futter kein Vertrauen", float(c.get_meta("trust", 0.0)) == 0.0)
	surv.add("carrot", 12, false); var n := 0
	while is_instance_valid(c) and c in creatures.list and n < 12: creatures.feed_mount(c); n += 1
	ok.call("gezähmt nach %d Karotten" % n, ride.free_pos != null and ride.art == "kamel" and n >= 3)
	if is_instance_valid(ride.horse): player.global_position = ride.horse.global_position + Vector3(1.5, 0.4, 0)
	ride.toggle(); ok.call("ohne Sattel kein Reiten", not ride.riding)
	surv.give_tool("saddle"); ride.toggle(); ok.call("aufgesessen", ride.riding and ride.art == "kamel")
	await get_tree().create_timer(0.4).timeout; var p0: Vector3 = player.global_position
	Input.action_press("move_f"); await get_tree().create_timer(1.2).timeout
	if path != "":
		player.set_physics_process(false); ride.ap.pause()
		for k in 3:
			var q: Vector3 = player.global_position; var s := Basis(Vector3.UP, player.model_yaw) * Vector3([3.6, 2.6, -2.0][k], 2.2, [0.2, -3.4, 3.6][k])
			await _look_shot(path + "_2reiten%d.png" % k, q + s, q + Vector3(0, 1.7, 0))
	player.set_physics_process(true); ride.ap.play(); Input.action_release("move_f"); ok.call("reitet (%.1f m)" % p0.distance_to(player.global_position), p0.distance_to(player.global_position) > 2.0)
	if path != "":
		player.set_first_person(true); await get_tree().create_timer(0.6).timeout; await _shot(path + "_3ego.png"); player.set_first_person(false)
	var st: Dictionary = ride.save_state(); ok.call("Spielstand merkt Kamel", st["art"] == "kamel" and st["riding"])
	ride.dismount(); await get_tree().create_timer(0.6).timeout; ok.call("abgesessen, steht bereit", not ride.riding and ride.free_pos != null)
	if path != "": var q2: Vector3 = ride.free_pos; await _look_shot(path + "_4steht.png", q2 + Vector3(3.5, 2.0, 3.5), q2 + Vector3(0, 1.2, 0))
	st["riding"] = false; ride.load_state(JSON.parse_string(JSON.stringify(st))); ok.call("nach dem Laden wieder da", ride.free_pos != null and ride.horse.get_meta("art") == "kamel")
	var alt := JSON.parse_string(JSON.stringify(st)) as Dictionary; alt.erase("art"); ride.load_state(alt); ok.call("alter Stand ohne Feld = Pferd", ride.horse.get_meta("art") == "pferd")
	var z = creatures.spawn("kamel", p); surv.add("carrot", 12, false); n = 0
	while is_instance_valid(z) and z in creatures.list and n < 12: creatures.feed_mount(z); n += 1
	ok.call("zweites Tier kommt ins Inventar", surv.count("a_kamel") == 1)
	var pen := {"id": 20, "pos": p, "rot": 0.0, "store": {}}; build.placed.append(pen); farm.use(pen)
	ok.call("ins Gehege gesetzt", pen["store"].get("an", []) == ["kamel"]); ok.call("aus dem Gehege geholt", farm.take_horse() == "kamel" and pen["store"]["an"].is_empty()); build.placed.erase(pen)
	var kw = creatures.karawane(p); ok.call("Karawane in der Wüste mit Kamel", String(kw.spec["model"]).ends_with("Camel.scn") and kw.model.get_node("Koerper/Sattel").visible)
	var kg = creatures.karawane(Vector3(HUT_POS.x + 8, h(HUT_POS.x + 8, HUT_POS.z), HUT_POS.z)); ok.call("Karawane im Grasland mit Pferd", String(kg.spec["model"]).ends_with("Horse.glb"))
	print("KAMEL fertig"); get_tree().quit()

## Aufstände: --aufstandtest[=<bild>] (KD_VOLK wie beim Volktest)
func _aufstandtest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	var ok := func(t: String, b: bool) -> void: print("AUFSTAND ", t, ": ", "OK" if b else "FEHLER")
	var L = laufbahn; var R = realm; var A = aufstand; surv.god = true; tod = 0.42; weather.forced = 0; R._war_t = 1e9
	if path != "":   # Schilddach gestellt
		ui.visible = false; player.visible = false; player.set_physics_process(false); var g0: Vector3 = R.places.filter(func(p): return p["t"] == "v" and Biome.bei(p["pos"]) == 0)[0]["pos"] + Vector3(0, 0, 26); g0.y = h(g0.x, g0.z); player.global_position = g0 + Vector3(9, 0, 9)
		var us := []
		for i in 12:
			var q := g0 + Vector3((i % 4 - 1.5) * 1.0, 0, -float(i / 4) * 1.05); q.y = h(q.x, q.z); var u = creatures.spawn("soldat", q, {"volk": _tv(), "herald": Volk.V[_tv()]["col"], "arms": ["sword"], "shields": ["scutum"]} if _tv() == "rom" else {"volk": _tv(), "herald": Volk.V[_tv()]["col"]}); u.yaw = 0.0; u.rotation.y = 0.0; us.append(u)
		await get_tree().create_timer(4.0).timeout
		creatures.set_process(false); creatures.set_physics_process(false)
		for i in 12: var u = us[i]; u.speed = 0.0; u._play("idle", 0.0); u.rotation.y = 0.0; var q := g0 + Vector3((i % 4 - 1.5) * 1.0, 0, -float(i / 4) * 1.05); q.y = h(q.x, q.z); u.position = q; aufstand.world.laufbahn.feldzug.SchildMod.an_figur(u, 1 if i < 4 else 2)
		await get_tree().create_timer(2.5).timeout
		await _look_shot(path + "_dach1.png", g0 + Vector3(3.4, 1.2, -1.2), g0 + Vector3(0, 1.4, -0.9)); await _look_shot(path + "_dach2.png", g0 + Vector3(-3.6, 3.3, -3.6), g0 + Vector3(0, 1.4, -0.9)); await _look_shot(path + "_dach3.png", g0 + Vector3(1.2, 1.5, 2.6), g0 + Vector3(0.5, 1.2, 0))
		if OS.has_environment("KD_NUR"): get_tree().quit(); return
		creatures.set_process(true); creatures.set_physics_process(true)
		for u in us: creatures.remove(u)
		ui.visible = true; player.visible = true; player.set_physics_process(true)
	# Eigene Siedlung: ein Dorf fällt ab und lässt sich zurückholen
	var df: Dictionary = R.places.filter(func(p): return p["t"] == "v" and not p.has("work"))[0]; df["own"] = true; df["loy"] = 13; R.ed["tax"] = 2; R.ed["wpf"] = 9; var f0: int = R.fame
	R._loyalty_tick(); ok.call("Dorf sagt sich los, 4 Rebellen, feindlich", not df["own"] and df.get("reb", false) and df["guards"].size() == 4 and diplomacy.hostile(R.places.find(df)) and R.fame == f0 - 15)
	for g in df["guards"].duplicate(): g.take_damage(999.0, player)
	await get_tree().create_timer(0.5).timeout
	ok.call("Rebellen besiegt, Dorf gehört wieder dir", df["own"] and not df.get("reb", false) and not df.has("guards")); df["own"] = false; R.ed["tax"] = 1; R.ed["wpf"] = 0
	# Volk-Modus
	L.start(_tv()); L.verdienst(40); var F = L.feldzug; F._t = 1e9
	var c: Vector3 = R.realms_cap_pos(L.reich); var fz: Array = R.places.filter(func(p): return p["t"] == "f" and not L.eigener_ort(p) and not p.get("cap", false))
	fz.sort_custom(func(a, b): return (a["pos"] as Vector3).distance_to(c) > (b["pos"] as Vector3).distance_to(c))
	var fern: Dictionary = fz[0]; var nah: Dictionary = fz[-1]
	R._set_realm(fern, L.reich, true); R._set_realm(nah, L.reich, true)
	ok.call("frisch erobert: Treue 40", fern["loy"] == 40 and fern["er"]); print("AUFSTAND Ziel fern %.0f, nah %.0f" % [A.treue_ziel(fern), A.treue_ziel(nah)]); ok.call("fern gärt es mehr als nah", A.treue_ziel(fern) < A.treue_ziel(nah))
	var alle: Array = R.places.filter(func(p): return p["t"] == "f" and not L.eigener_ort(p))
	for p in alle: p["realm"] = L.reich   # Reich hat alles erobert: genau hier war früher Schluss
	ok.call("keine Ziele mehr", F.ziele(c).is_empty())
	var n := 0; var ger := -1
	while not A.rebellen_da() and n < 40:
		A.takt(); n += 1
		if ger < 0 and A.burgen().any(func(q): return q.get("ger", false)): ger = n
	var rb: Array = R.places.filter(func(q): return q.get("reb", false)); ok.call("Gerücht nach %d Min, Aufstand nach %d Min" % [ger, n], rb.size() == 1 and ger > 0 and ger < n and n <= 12)
	var pl: Dictionary = rb[0]
	ok.call("Rebellen halten die Burg (%d)" % pl["guards"].size(), pl["guards"].size() >= 5 and pl["guards"].all(func(g): return g.spec["role"] == "bandit") and diplomacy.hostile(R.places.find(pl)) and not L.eigener_ort(pl))
	var sv = JSON.parse_string(JSON.stringify({"rl": R.save_state(), "auf": A.save_state()})); pl.erase("reb"); R.load_state(sv["rl"]); A.load_state(sv["auf"]); ok.call("übersteht Speichern und Laden", pl.get("reb", false) and pl["guards"].size() >= 5 and pl["guards"][0].spec["nm"] == "Rebell")
	player.global_position = R.places[L.heim]["pos"] + Vector3(3, 1, 3); F.zug = {}; F._t = 0.0; await get_tree().create_timer(0.6).timeout
	ok.call("Reich ruft gegen den Aufstand", F.an() and F.ort() == pl)
	if path != "":
		ui.close_window(); ui.visible = false; player.visible = false; var g: Vector3 = pl["pos"]; player.global_position = g + Vector3(2, 1, 2); player.set_physics_process(false); await get_tree().create_timer(6.0).timeout
		for i in pl["guards"].size(): var q: Vector3 = g + Vector3(i * 1.3 - 3.0, 0, 6.0 + (i % 2)); q.y = h(q.x, q.z); pl["guards"][i].position = q; pl["guards"][i].yaw = 0.2; pl["guards"][i].set_process(false); pl["guards"][i].set_physics_process(false)
		await _look_shot(path + "_rebellen.png", g + Vector3(1.5, 2.2, 14.0), g + Vector3(0, 1.0, 6.0)); ui.visible = true; player.visible = true; player.set_physics_process(true)
	F.zug = {}; F._t = 1e9; R._set_realm(pl, L.reich, true); ok.call("zurückerobert: Rebellen weg", not pl.get("reb", false) and L.eigener_ort(pl) and pl["loy"] == 40)
	# Entscheidung als Legat
	L.verdienst(900); surv.add("coin", 100, false); var bx := VBoxContainer.new(); add_child(bx); pl["loy"] = 20; A.karte(bx); ok.call("Legat sieht die Lage und darf entscheiden (%d Zeilen)" % bx.get_child_count(), bx.get_child_count() >= 4); bx.queue_free()
	var m0: int = surv.count("coin"); A.entscheiden(pl, false); ok.call("verhandeln kostet Münzen und wirkt lange", surv.count("coin") == m0 - A.PREIS and pl["kurs"] > 0 and pl["loy"] == 32)
	pl["loy"] = 20; A.entscheiden(pl, true); ok.call("hart: sofort ruhig, gärt weiter", pl["loy"] == 50 and pl["kurs"] < 0)
	L.kroenen(null); await get_tree().process_frame; pl["loy"] = 13; R.ed["tax"] = 2; R.ed["wpf"] = 20; R._loyalty_tick(); ok.call("auch als Herrscher kann eine Burg abfallen", pl.get("reb", false) and not pl["own"])
	print("AUFSTAND fertig"); get_tree().quit()

## Test Leitfaden im Volk-Modus, Mithelfen, gestaffelte Aufträge: --wegtest (Regeln), --wegtest=<bild> (dazu Bilder)
func _wegtest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	var ok := func(t: String, b: bool) -> void: print("WEG ", t, ": ", "OK" if b else "FEHLER")
	var L = laufbahn; var R = realm; var W = L.weg; tod = 0.4; weather.forced = 0; R._war_t = 1e9
	var bild := path != ""
	if bild: RenderingServer.render_loop_enabled = false   # nur die Prüfbilder zeichnen (Server ohne Grafikkarte)
	var foto := func(n: String) -> void:
		if not bild: return
		RenderingServer.render_loop_enabled = true; await get_tree().create_timer(0.7).timeout; for i in 4: await get_tree().process_frame
		await _shot(path + "_" + n + ".png"); RenderingServer.render_loop_enabled = false
	var hin := func(p: Vector3, ab := 1.2) -> void:   # vor ein Ziel stellen und hinschauen
		var von := p + Vector3(0, 0, ab)
		for k in 16:
			var q := p + Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0)) * ab
			if walkable(q): von = q; break
		player.global_position = Vector3(von.x, h(von.x, von.z) + 0.1, von.z); player.velocity = Vector3.ZERO
		player.yaw = atan2(-(p.x - von.x), -(p.z - von.z)); player.model_yaw = player.yaw
	var arten := {}
	for pl in R.places:
		if pl["t"] != "v" or pl.has("work"): continue
		var k := {}
		for sp in pl["spots"]: k[sp["k"]] = int(k.get(sp["k"], 0)) + 1
		arten[pl["nm"]] = k
	print("WEG Plätze ", arten)
	if OS.get_environment("KD_WEG") == "winter":   # nur der Übungsplatz im Schnee
		L.start(_tv()); seasons.forced = 3; seasons._last = -1; seasons.snow = 1.0; await get_tree().create_timer(6.0).timeout
		var wz: Vector3 = (W.platz - R.places[L.heim]["pos"]) * Vector3(1, 0, 1); wz = wz.normalized()
		RenderingServer.render_loop_enabled = true; await _shot_cam(path + "_winter.png", W.platz - wz * 5.5 + Vector3(0, 2.4, 0), W.platz + wz * 1.2 + Vector3(0, 0.8, 0))
		await _shot_cam(path + "_winter2.png", W.platz + wz * 6.0 + Vector3(0, 2.2, 0), W.platz + Vector3(0, 0.8, 0)); get_tree().quit(); return
	# --- normaler Modus: Tag 1 ohne Münzen und Ruhm ---
	var vd: Dictionary = R.places.filter(func(p): return arbeit.moeglich(p))[0]; var vi: int = R.places.find(vd)
	ok.call("ohne Waffe nur bringen und erkunden", quests.stufe() == 0 and quests.offers(vi).size() == 2 and quests.offers(vi).all(func(e): return e["ty"] in ["bring", "exp"]))
	var an: Array = arbeit.angebote(vd); print("WEG Arbeit in ", vd["nm"], " ", an)
	ok.call("drei Arbeiten: Münzen, Essen, Werkzeug", an.size() == 3 and an[0][1][0] == "coin" and surv.EAT.has(an[1][1][0]) and an[2][1][0] in arbeit.WERK)
	var c0: int = surv.count("coin"); var r0: int = int(diplomacy.rel.get(vi, 0)); var f0: int = R.fame
	for a in an:
		ok.call("Arbeit %s beginnt" % a[0], arbeit.beginnen(vd, a[0], a[1]) and arbeit.text() != "" and arbeit.ziel() != Vector3.INF)
		if arbeit.job.get("k") == an[1][0]:
			arbeit.job = JSON.parse_string(JSON.stringify(arbeit.save_state()))["j"]
		for i in 40:
			if not arbeit.an(): break
			hin.call(arbeit.ziel(), 0.4); await get_tree().physics_frame; await get_tree().physics_frame
			target = find_target(player.global_position, -player.global_transform.basis.z)
			if i == 0: ok.call("Aufforderung: " + target_text(target), target.get("k") == "arbeit")
			interact(player)
			if i == 0: await get_tree().create_timer(0.8).timeout; await foto.call("arbeit_" + a[0])
			while player.gather_t > 0.0: await get_tree().physics_frame
			if i == 0 and player.tool_kind in ["bucket", "kiste"]:   # von der Seite, beim Gehen
				if bild:
					var gz: Vector3 = player.global_position; var gm: Vector3 = vd["pos"] + Vector3(0, 0, 4.5); gm.y = h(gm.x, gm.z)
					player.global_position = gm; await get_tree().physics_frame; player.set_physics_process(false); player.rotation = Vector3.ZERO; player.model.rotation.y = 0.6
					player.model.play("Walk_Carry", 0.0, 1.0); RenderingServer.render_loop_enabled = true
					await _shot_cam(path + "_tragen_" + a[0] + ".png", gm + Vector3(-1.2, 1.5, 2.3), gm + Vector3(0, 0.95, 0)); player.set_physics_process(true); player.set_first_person(true); player.yaw = 0.5; RenderingServer.render_loop_enabled = false; await foto.call("ego_" + a[0]); player.set_first_person(false); player.global_position = gz
		ok.call("Arbeit %s erledigt" % a[0], not arbeit.an())
	if OS.get_environment("KD_WEG") == "tragen": get_tree().quit(); return
	ok.call("Lohn: +8 Münzen, Essen, Werkzeug", surv.count("coin") == c0 + 8 and surv.count(an[1][1][0]) >= 3 and surv.owns(an[2][1][0]))
	ok.call("Beziehung +6, Ruhm +3", int(diplomacy.rel[vi]) == r0 + 6 and R.fame == f0 + 3)
	ok.call("heute ist alles getan, morgen wieder", arbeit.angebote(vd).is_empty())
	creatures.day += 1; ok.call("am nächsten Tag gibt es neue Arbeit", arbeit.angebote(vd).size() == 3)
	var npc = vd["npcs"].filter(func(q): return is_instance_valid(q) and not q.trader and quests.giver(vd) != q)[0]
	R.villager_talk(npc); await foto.call("fenster_bewohner"); _click_row("Mithelfen"); await get_tree().process_frame
	ok.call("Fenster Mithelfen", ui.open and ui.modal.find_children("*", "Button", true, false).filter(func(b): return b.text == "Anpacken").size() == 3); await foto.call("fenster_arbeit"); ui.close_window()
	surv.give_tool("spear"); ok.call("mit Speer: leichte Aufträge", quests.stufe() == 1)
	var lt := {}
	for i in 60: quests.off.clear(); for e in quests.offers(vi): lt[e["ty"]] = true
	ok.call("noch keine Banditen und Lager %s" % [lt.keys()], lt.has("dieb") and lt.has("hunt") and not lt.has("band") and not lt.has("free") and not lt.has("gob") and not lt.has("cap"))
	surv.give_tool("shield"); quests.kampf_n = 1; ok.call("Schild und Erfahrung: Banditen", quests.stufe() == 2)
	surv.give_tool("arm"); quests.kampf_n = 3; ok.call("Rüstung und Erfahrung: Lager und Festung", quests.stufe() == 3)
	for t in ["spear", "shield", "arm"]: surv.tools.erase(t)
	surv.eq["armE"] = ""; quests.kampf_n = 0; quests.off.clear()
	# --- Volk-Modus ---
	ok.call("Start als Volk", L.start(_tv()) and W.st == W.ANFANG and is_instance_valid(W.meister))
	var hm: Dictionary = R.places[L.heim]; var vo = W.vorsteher()
	ok.call("Ziel zeigt auf den Vorsteher: " + W.text(), W.ziel().distance_to(vo.global_position) < 3.0)
	await get_tree().create_timer(1.2).timeout; ok.call("Ziel-Karte zeigt die Geschichte", goals.lbl.text == W.text()); await foto.call("start")
	hin.call(vo.global_position, 1.5); await get_tree().process_frame; R.villager_talk(vo); await foto.call("rede_vorsteher")
	_click_row("Ich packe mit an"); await get_tree().process_frame
	ok.call("Hilfe im Dorf: " + arbeit.text(), W.st == W.HELFEN and arbeit.an())
	arbeit.aufhoeren(); ok.call("abgebrochen: Vorsteher gibt neue Arbeit", W.dran(vo)); W._helfen()
	for i in 40:
		if not arbeit.an(): break
		hin.call(arbeit.ziel(), 0.4); arbeit.anpacken()
		while player.gather_t > 0.0: await get_tree().physics_frame
	ok.call("dann zum Waffenmeister: " + W.text(), W.st == W.MEISTER and L.ver > 0)
	ok.call("Aufträge noch ohne Kampf", quests.stufe() == 0)
	hin.call(W.meister.global_position, 1.6); await foto.call("meister"); R.villager_talk(W.meister); await foto.call("rede_meister"); _click_row("Holzschwert nehmen"); await get_tree().process_frame
	ok.call("Holzschwert in der Hand", W.st == W.PUPPE and surv.equipped() == "wsword")
	var pu = creatures.list.filter(func(c): return is_instance_valid(c) and c.has_meta("puppe")); ok.call("zwei Strohpuppen", pu.size() == 2)
	hin.call(pu[0].global_position, 1.35)
	for i in 30:
		if W.st != W.PUPPE: break
		player.start_attack(); if i == 2: await get_tree().create_timer(0.35).timeout; await foto.call("puppe")
		while player.atk_t >= 0.0: await get_tree().physics_frame
		await get_tree().physics_frame
	ok.call("Puppe %d-mal getroffen" % W.TREFFER, W.st == W.DUELL)
	W.duell(); ok.call("Übungskampf läuft", is_instance_valid(W.gegner) and not W.meister.visible)
	hin.call(W.gegner.global_position, 1.6); await get_tree().create_timer(0.8).timeout; await foto.call("duell")
	surv.hp = 24.0; damage_player(30.0, W.gegner); ok.call("verloren: niemand stirbt, neuer Versuch", not player_dead and surv.hp >= 40.0 and W.st == W.DUELL and W.meister.visible)
	W.duell(); W.gegner.take_damage(200.0, player); await get_tree().process_frame
	ok.call("gewonnen: Speer und Schild", W.st == W.MELDEN and surv.owns("spear") and surv.owns("shield") and surv.equipped() == "spear")
	hin.call(vo.global_position, 1.5); R.villager_talk(vo); await foto.call("rede_dieb"); _click_row("Den Dieb stellen"); await get_tree().process_frame
	var dp := W.ziel() as Vector3; ok.call("Dieb %d m vor dem Dorf" % int(dp.distance_to(hm["pos"])), W.st == W.DIEB and dp.distance_to(hm["pos"]) < 106.0)
	var sv = JSON.parse_string(JSON.stringify(L.save_state())); L.load_state(sv); ok.call("übersteht Speichern und Laden", W.st == W.DIEB and W.dz.size() == 2)
	hin.call(dp, 6.0); surv.god = true; await get_tree().create_timer(1.5).timeout
	var di = creatures.list.filter(func(c): return is_instance_valid(c) and c.kind == "dieb"); ok.call("ein einzelner Dieb", di.size() == 1); await foto.call("dieb")
	if bild and di.size() > 0:
		RenderingServer.render_loop_enabled = true; await _shot_cam(path + "_dieb2.png", dp + Vector3(3.5, 0.6, 5.0), dp + Vector3(0.8, -1.2, 0)); RenderingServer.render_loop_enabled = false
	if di.size() > 0: di[0].take_damage(999.0, player)
	await get_tree().create_timer(1.5).timeout; ok.call("Korn und Brief: " + W.text(), W.st == W.BRIEF)
	hin.call(vo.global_position, 1.5); R.villager_talk(vo); await foto.call("rede_brief"); _click_row("Den Eid ablegen"); await get_tree().process_frame
	ok.call("befördert: %s" % L.rangname(), L.rang == 1 and W.st == W.FELDZUG and surv.owns("sword")); await foto.call("eid")
	L.feldzug._t = 0.0; await get_tree().create_timer(1.0).timeout
	ok.call("erster Feldzug gegen die Burg aus dem Brief: " + W.text(), L.feldzug.an() and (W.fb < 0 or int(L.feldzug.zug["ti"]) == W.fb)); await foto.call("feldzug")
	L.feldzug.zug["dabei"] = true; L.feldzug.zug["st"] = L.feldzug.SCHLACHT; L.feldzug._ende(); ok.call("danach: " + W.text(), W.st == W.FERTIG and not W.laeuft())
	ok.call("alte Stände ohne Feld: Geschichte vorbei", (func(): W.load_state({}); return W.st == W.FERTIG).call())
	print("WEG fertig"); get_tree().quit()

## Test neue Ortsverteilung (Fassung 6): --ortetest (Zahlen), --ortetest=<bild> (dazu Bilder von oben und von der Straße)
func _ortetest(path: String) -> void:
	await get_tree().create_timer(1.0).timeout
	var ok := func(t: String, b: bool) -> void: print("ORTE ", t, ": ", "OK" if b else "FEHLER")
	var P: Array = realm.places; var ab := []; var OPL = realm.OP
	for a in P:
		var m := 1e9
		for b in P: if a != b: m = minf(m, Vector2(a["pos"].x - b["pos"].x, a["pos"].z - b["pos"].z).length())
		ab.append(int(m))
	ab.sort(); print("ORTE ", P.size(), " Abstand zum nächsten: ", ab, " Mittel ", ab.reduce(func(x, y): return x + y) / ab.size())
	ok.call("Abstand mindestens 105 m", ab[0] >= 105)
	var stufen := [0, 0, 0]; var eng := 0; var strasse := 0; var wald := 0; var tuer := 0; var see := 0; var hl := 0; var acker := 0; var wand := 0
	for pl in P:
		if not pl.has("mx"): continue
		stufen[int(pl["stage"])] += 1; var c: Vector3 = pl["pos"]
		print("ORTE %s %s (bis %s) Häuser %d/%d Felder %d Bewohner %d Notplätze %d Straßen %d" % [pl["nm"], OPL.groesse(pl), OPL.NM[pl["mx"]], pl["houses"], pl["slots"].size(), pl.get("fields", []).size(), pl["npcs"].size(), pl["layout_fb"], roads.edges.filter(func(e): return e[0] == P.find(pl) or e[1] == P.find(pl)).size()])
		hl += pl["hl"].size()
		for i in pl["slots"].size():
			var a: Array = pl["slots"][i]; var p: Vector3 = c + Vector3(cos(a[0]), 0, sin(a[0])) * float(a[1])
			for j in i:
				var b: Array = pl["slots"][j]; if p.distance_to(c + Vector3(cos(b[0]), 0, sin(b[0])) * float(b[1])) < (maxf(a[2][0], a[2][1]) + maxf(b[2][0], b[2][1])) * 0.5: eng += 1
			if p.distance_to(c) + 3.0 > pl["wallR"] and pl["stage"] > 0: wand += 1
			var ln: Array = pl["lanes"].filter(func(l): return l[0].distance_to(p) < 7.0); if not ln.is_empty() and ln.map(func(l): return l[0].distance_to(l[2])).min() > 6.0: strasse += 1
		for h2 in pl["hl"]:
			var hn: Node3D = h2[0]; var tp: Vector3 = hn.global_transform * Vector3(-h2[1] * 0.5 + 1.0, 0, h2[2] * 0.5 + 1.6); if not walkable(tp): tuer += 1; print("ORTE Tür zu: ", pl["nm"], " ", h2[4], " ", h2[1], "x", h2[2], " ", obstacles.filter(func(o): return Vector2(o[0].x - tp.x, o[0].z - tp.z).length() < float(o[1]) + 0.4) if obstacles.size() > 0 and obstacles[0] is Array else "")
		for f in pl.get("fields", []):
			acker += 1; wald += OPL.baeume(self, f, 9.0); if in_lake(f, 3.0): see += 1
	ok.call("drei Größen %s" % [stufen], stufen.all(func(n): return n > 0)); ok.call("Häuser berühren sich nicht (%d)" % eng, eng == 0); ok.call("jedes Haus höchstens 6 m vom Weg (%d)" % strasse, strasse == 0)
	ok.call("Haustüren frei (%d von %d zu)" % [tuer, hl], tuer == 0); ok.call("Felder ohne Bäume (%d Felder, %d Bäume)" % [acker, wald], wald == 0 and acker > 0 and see == 0); ok.call("Häuser innerhalb der Mauer", wand == 0)
	var OPL2 = load("res://scripts/ortsplan.gd")   # Wege in der Mauer nur an den Toren
	var mauer := func() -> int:
		var durch := 0
		for pl in P:
			if not pl.has("mx") or int(pl["stage"]) < 1: continue
			var ap: float = OPL2.MAUER[pl["stage"]] * cos(PI / OPL2.KANTEN[pl["stage"]])
			for g in 360:
				var pz2: Vector3 = pl["pos"] + Vector3(cos(deg_to_rad(g)), 0, sin(deg_to_rad(g))) * ap
				if roads.mask.get_pixel(int(pz2.x + SIZE * 0.5), int(pz2.z + SIZE * 0.5)).r > 0.5 and (pl["streets"][0] as Array).all(func(q): return Vector2(q.x - pz2.x, q.z - pz2.z).length() > 4.5): durch += 1
		return durch
	ok.call("kein Weg läuft in eine Mauer (%d)" % mauer.call(), mauer.call() == 0)
	if path == "":   # alle Orte wachsen lassen: Häuser, Mauer und Gassen müssen weiter passen
		for pl in P:
			if pl.has("mx"): for st2 in range(int(pl["stage"]) + 1, int(pl["mx"]) + 1): realm._grow_village(pl, st2)
		ok.call("nach dem Wachsen: Wege (%d) und Häuser passen" % mauer.call(), mauer.call() == 0 and P.all(func(pl): return not pl.has("mx") or int(pl["houses"]) == mini(OPL2.HAEUSER[pl["mx"]], pl["slots"].size())))
	var frei := {}   # nichts wächst oder liegt auf Wegen
	var aufweg := func(o: Vector3) -> bool: return roads.mask.get_pixel(clampi(int(o.x + SIZE * 0.5), 0, int(SIZE) - 1), clampi(int(o.z + SIZE * 0.5), 0, int(SIZE) - 1)).r > 0.35
	frei["Bäume"] = trees.filter(func(t): return t["alive"] and aufweg.call(t["t"].origin)).size()
	for r in res: if r["alive"] and aufweg.call(r["t"].origin): frei[r["kind"]] = frei.get(r["kind"], 0) + 1
	for gk in kakteen: for kk in kakteen[gk]: if aufweg.call(kk["t"].origin): frei["Kakteen"] = frei.get("Kakteen", 0) + 1
	for e in deko: for i in e[1].size(): if e[1][i].x < 1e5 and aufweg.call(e[1][i]): frei["Zierpflanzen"] = frei.get("Zierpflanzen", 0) + 1
	ok.call("Wege frei von Pflanzen und Steinen %s" % [frei], frei.values().all(func(n): return n == 0))
	var nass := 0; var durchs := 0; var ohne := 0; var wege := 0; var umweg := 0.0; var t0 := Time.get_ticks_usec()   # Marschwege zwischen allen Orten
	for a in P:
		for b in P:
			if a == b: continue
			wege += 1; var w: Array = roads.route(a["pos"], b["pos"]); if w.size() < 2: ohne += 1; continue
			umweg += roads._len(w) / (a["pos"] as Vector3).distance_to(b["pos"]); var wa := false; var du := false
			for i in range(1, w.size()):
				for q in [w[i], w[i].lerp(w[i - 1], 0.5)]:
					if h(q.x, q.z) < WATER_H: wa = true
					for o in P: if o != a and o != b and Vector2(o["pos"].x - q.x, o["pos"].z - q.z).length() < float(o.get("wallR", o.get("R", 16.0))): du = true
			nass += int(wa); durchs += int(du)
	print("ORTE Wegsuche %.1f ms je Weg, Umweg im Schnitt %.2f-fach" % [(Time.get_ticks_usec() - t0) / 1000.0 / wege, umweg / maxf(1.0, wege - ohne)])
	ok.call("Marschwege: %d, durchs Wasser %d, durch fremde Orte %d, unerreichbar %d" % [wege, nass, durchs, ohne], nass == 0 and durchs == 0 and ohne * 5 <= wege)
	ok.call("alle Orte am Straßennetz", range(P.size()).all(func(i): return roads.edges.any(func(e): return e[0] == i or e[1] == i)))
	ok.call("jedes Reich hat ein Dorf", range(realm.realms.size()).all(func(k): return P.any(func(p): return p.has("mx") and int(p["realm"]) == k)))
	if path != "":
		RenderingServer.render_loop_enabled = false; await get_tree().create_timer(2.0).timeout; RenderingServer.render_loop_enabled = true
		while imp and (imp.baking or not _imp_ready): await get_tree().process_frame
		ui.visible = false; hud.visible = false; tod = 0.45; _apply_tod(); player.set_physics_process(false); player.visible = false; env.fog_enabled = false
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
		for st in 3:
			var l: Array = P.filter(func(p): return p.has("mx") and int(p["stage"]) == st); if l.is_empty(): continue
			var pl: Dictionary = l[0]; var c: Vector3 = pl["pos"]; var u: Vector3 = (pl["door"] - c).normalized()
			player.global_position = c + Vector3(0, 0.2, 0); await get_tree().create_timer(6.0).timeout
			var zr := RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			await _shot_cam(path + "_%d_oben.png" % st, c + Vector3(0.1, OPL.MAUER[pl["mx"]] * 1.9 + 18.0, 0), c)
			for k in 2:
				var li: Array = pl["streets"][0 if k == 0 else 1]; var q: Vector3 = li[li.size() * (12 if k == 0 else 10) / 41 if k == 0 else li.size() - 2]; var z: Vector3 = c if k == 1 else li[li.size() / 2 + 3]
				await _shot_cam(path + "_%d_weg%d.png" % [st, k], Vector3(q.x, h(q.x, q.z) + 2.2, q.z), Vector3(z.x, h(z.x, z.z) + 1.4, z.z))
				print("ORTE Zeichenaufrufe ", OPL.NM[st], " ", RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), " (vorher ", zr, ")")
			if not pl.get("fields", []).is_empty():
				var f: Vector3 = pl["fields"][0]; var o := (f - c).normalized(); await _shot_cam(path + "_%d_feld.png" % st, f + o * 12.0 + Vector3(0, 6.0, 0), f)
	print("ORTE fertig"); get_tree().quit()

## Test Häuser, Brunnen, Wirt: --nutztest[=bild]
func _nutztest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	var ok := func(t: String, b: bool) -> void: print("HAUS ", t, ": ", "OK" if b else "FEHLER")
	tod = 0.85; weather.forced = 0; realm._war_t = 1e9; surv.god = false
	var pl: Dictionary = realm.places.filter(func(p): return p.has("mx") and int(p["stage"]) == 2)[0]; var i: int = realm.places.find(pl); diplomacy.rel[i] = 20; diplomacy.war.erase(i)
	var n := {"bett": 0, "truhe": 0, "herd": 0}; var zu := []; var probe := {}
	for e in pl["hl"]:
		var hn: Node3D = e[0]; if e[4] != "wohnen": continue
		player.global_position = hn.global_position + Vector3(0, 0.3, 0); haus.suchen()
		for m in hn.get_meta("nutz", []):
			# stellt sich wirklich ein Mensch davor: freier Fleck ohne Möbel- und Wandkollision
			var gut := false; var w: Vector3 = hn.global_transform * m[1]
			for k in 24:
				if gut: break
				for r in [0.9, 1.2, 1.5]:
					var q: Vector3 = w + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * r; var l: Vector3 = hn.global_transform.affine_inverse() * q
					if absf(l.x) > e[1] * 0.5 - 0.55 or absf(l.z) > e[2] * 0.5 - 0.55: continue
					var pq := PhysicsShapeQueryParameters3D.new(); var sh := CylinderShape3D.new(); sh.radius = 0.28; sh.height = 0.8; pq.shape = sh; pq.transform.origin = q + Vector3(0, 0.75, 0); pq.collision_mask = 3; pq.exclude = [player.get_rid()]
					if get_world_3d().direct_space_state.intersect_shape(pq, 1).is_empty():
						var z: Dictionary = haus.ziel(q)
						if z.get("art", "") == m[0]: gut = true; n[m[0]] += 1; probe[m[0]] = q; break
			if not gut: zu.append([m[0], e[1], e[2]])
	print("HAUS erreichbar ", n, " unerreichbar ", zu)
	ok.call("Betten, Truhen und Herde erreichbar", n["bett"] > 5 and n["truhe"] > 2 and n["herd"] > 5 and zu.size() * 10 <= n["bett"] + n["truhe"] + n["herd"])
	if probe.size() < 3: print("HAUS fertig"); get_tree().quit(); return
	player.set_physics_process(false)
	player.global_position = probe["truhe"]; haus.suchen(); var tz: Dictionary = find_target(player.global_position, Vector3.FORWARD); ok.call("Aufforderung: " + target_text(tz), tz.get("art") == "truhe")
	haus.benutzen(tz); ok.call("Truhe geht auf", ui.chest_panel != null and ui.chest_panel.visible); ui.chest_p["store"]["wood"] = 7; if path != "": await get_tree().create_timer(1.5).timeout; await _shot(path + "_truhe.png")
	ui.close_chest(); ok.call("Inhalt zählt beim Herstellen", surv.avail("wood") >= 7)
	var sv = JSON.parse_string(JSON.stringify(haus.save_state())); haus.load_state(sv); ok.call("Inhalt übersteht Speichern", int(haus.inhalt(tz["h"]).get("wood", 0)) == 7)
	player.global_position = probe["herd"]; haus.suchen(); tz = find_target(player.global_position, Vector3.FORWARD); surv.add("meat", 2, false)
	ok.call("am Herd kochen", build.near(2, player.global_position))
	if tz.get("art") == "herd": haus.benutzen(tz); ok.call("Herd öffnet Herstellen", ui.open and ui.tab == 1); if path != "": await get_tree().create_timer(1.5).timeout; await _shot(path + "_herd.png")
	if ui.open: ui.toggle()
	player.global_position = probe["bett"]; haus.suchen(); tz = find_target(player.global_position, Vector3.FORWARD); ok.call("Aufforderung: " + target_text(tz), tz.get("art") == "bett")
	for c in creatures.list.duplicate(): if c.kind in ["untoter", "wolf"]: creatures.remove(c)
	haus.benutzen(tz); await get_tree().create_timer(1.6).timeout; ok.call("geschlafen bis zum Morgen", absf(tod - 0.27) < 0.02 and spawn_pos.distance_to(player.global_position) < 0.5)
	diplomacy.war[i] = true; ok.call("im Krieg nicht: " + target_text(tz), not haus.willkommen(pl)); diplomacy.war.erase(i)
	var c: Vector3 = pl["pos"]; player.global_position = Vector3(c.x + 2.2, h(c.x + 2.2, c.z) + 0.1, c.z); for s in settlers.list: if is_instance_valid(s) and s.position.distance_to(c) < 7.0: s.position += Vector3(9, 0, 9)
	surv.give_tool("wsk"); surv.sips["wsk"] = 1; surv.thr = 40.0; tz = find_target(player.global_position, Vector3.LEFT); ok.call("Aufforderung: " + target_text(tz), tz.get("k") == "brunnen")
	surv.drink(); ok.call("getrunken und Schlauch voll", surv.thr == 75.0 and surv.sips["wsk"] == 5)
	surv.thr = 100.0; surv.sips["wsk"] = 2; surv.drink(); ok.call("ohne Durst nur Schlauch füllen", surv.sips["wsk"] == 5)
	ok.call("Wirt vor der Taverne", is_instance_valid(pl.get("wirt"))); var w = pl["wirt"]; player.global_position = w.global_position + Vector3(0, 0.1, 1.5); surv.add("coin", 20, false); surv.hun = 20.0; surv.thr = 30.0
	realm.villager_talk(w); if path != "": await get_tree().create_timer(1.5).timeout; await _shot(path + "_wirt.png")
	ok.call("Fenster des Wirts", ui.open); ui.close_window(); var m0: int = surv.count("coin"); haus.kaufen("soup"); haus.kaufen("met"); ok.call("Eintopf und Met", surv.hun == 88.0 and surv.thr == 90.0 and surv.count("coin") == m0 - 7); print("HAUS ", haus.geruecht(c))
	print("HAUS fertig"); get_tree().quit()

## Test: Hammer über das echte Fenster herstellen, auch mit voller Leiste (--hammertest)
func _hammertest() -> void:
	var ok := func(n: String, b: bool): print("HAMMER ", n, ": ", "OK" if b else "FEHLER")
	await get_tree().create_timer(1.5).timeout
	for modus in ["normal", "volk"]:
		if modus == "volk": laufbahn.start(_tv())
		for voll in [false, true]:
			surv.tools.erase("ham"); surv.gratis = false; surv.inv["wood"] = 2; surv.inv["stone"] = 2
			for i in surv.hotbar.size(): surv.hotbar[i] = "hand" if i == 0 else ("knife" if voll else "")
			surv.select(1); if not ui.panel.visible: ui.toggle()
			ui._fill_craft(); await get_tree().process_frame
			var da := false
			for row in ui.craft_box.get_children():
				if row.find_children("*", "Label", true, false).any(func(l): return l.text in ["Hammer", tr("Hammer")]):
					var bs: Array = row.find_children("*", "Button", true, false); da = true; print("HAMMER Knopf gesperrt ", bs[-1].disabled, " Grund '", surv.recipe_ok(surv.recipes.filter(func(r): return r.get("id", "") == "ham")[0]), "'")
					if not bs[-1].disabled: bs[-1].pressed.emit()
					break
			ok.call("%s, Leiste voll %s: steht in der Liste und wird hergestellt" % [modus, voll], da and surv.owns("ham"))
			ok.call("  kommt in die Hand", surv.auto_tool("ham") and surv.equipped() == "ham")
	print("HAMMER fertig"); get_tree().quit()

## Test Fuhrmann: mitfahren, überspringen, absteigen, Pferd kaufen, Pferd vom Heer (--fahrttest[=bild], KD_VOLK=osm)
func _fahrttest(path: String) -> void:
	var ok := func(n: String, b: bool): print("FAHRT ", n, ": ", "OK" if b else "FEHLER")
	await get_tree().create_timer(1.5).timeout
	if path != "": RenderingServer.render_loop_enabled = false
	laufbahn.start(_tv()); surv.god = true; weather.forced = 0; tod = 0.42; _apply_tod(); surv.inv["coin"] = 200
	var pl: Dictionary = realm.places[laufbahn.heim]
	var ruhe := func():   # keine Feinde in der Nähe, sonst fährt der Fuhrmann nicht
		for c in creatures.list.duplicate(): if is_instance_valid(c) and creatures.hostile_near(c.position, 0.5): creatures.remove(c)
		for f in 3: await get_tree().process_frame
	for q in realm.places: if q.has("mx") and not q.has("fuhr"): fahrt._aufstellen(q)
	var dorf: Array = realm.places.filter(func(q): return q.has("mx")); ok.call("Fuhrmann in jedem Dorf (%d von %d)" % [dorf.filter(func(q): return is_instance_valid(q["fuhr"])).size(), dorf.size()], dorf.all(func(q): return is_instance_valid(q["fuhr"])))
	var npc = pl["fuhr"]; if not is_instance_valid(npc): print("FAHRT fertig"); get_tree().quit(); return
	player.global_position = npc.position + Vector3(sin(npc.yaw), 0.3, cos(npc.yaw)) * 1.6; player.yaw = npc.yaw; await get_tree().create_timer(2.0).timeout
	var z: Array = fahrt.ziele(pl); print("FAHRT Ziele ", z.map(func(e): return [e[0]["nm"], int(e[1]), e[2]])); ok.call("Ziele da", z.size() >= 2)
	ok.call("ansprechbar", find_target(player.global_position, (npc.position - player.global_position).normalized()).get("s") == npc)
	realm.villager_talk(npc); ok.call("Fenster", ui.open)
	var bild := func(nm: String):
		if path == "": return
		var e0: float = Engine.time_scale; Engine.time_scale = 0.05; RenderingServer.render_loop_enabled = true
		for f in 10: await get_tree().process_frame
		await _shot(path + "_%s.png" % nm); RenderingServer.render_loop_enabled = false; Engine.time_scale = e0
	await bild.call("fenster"); ui.close_window()
	var cam := Camera3D.new(); add_child(cam)
	var np: Vector3 = npc.position; cam.global_position = np + Vector3(sin(npc.yaw), 0, cos(npc.yaw)) * 6.0 + Vector3(0, 3.0, 0); cam.look_at(np + Vector3(0, 0.8, 0)); cam.make_current(); player.visible = false
	await bild.call("stand"); player.visible = true; player.cam.make_current()
	# ganze Strecke fahren
	await ruhe.call(); var geld: int = surv.count("coin"); fahrt.los(pl, z[0]); ok.call("bezahlt und eingestiegen", fahrt.an() and surv.count("coin") == geld - int(z[0][2]))
	Engine.time_scale = 4.0; var t0: float = clock; var stamm := 0; var sprung := 0.0; var ly: float = player.global_position.y; var gez := {}; var foto := false
	while fahrt.an() and clock - t0 < float(z[0][1]) / fahrt.TEMPO * 2.0 + 20.0:
		await get_tree().physics_frame
		if not fahrt.an(): break
		var p: Vector3 = fahrt.f["n"].global_position; if clock - t0 > 1.0: sprung = maxf(sprung, absf(player.global_position.y - ly))
		ly = player.global_position.y
		for i in trees.size(): if trees[i]["alive"] and not gez.has(i) and Vector2(trees[i]["t"].origin.x - p.x, trees[i]["t"].origin.z - p.z).length() < 1.2: gez[i] = true; stamm += 1; print("FAHRT Baum ", trees[i]["t"].origin, " Straße ", roads.mask.get_pixel(int(p.x + SIZE * 0.5), int(p.z + SIZE * 0.5)).r)
		if path != "" and not foto and float(fahrt.f["rest"]) < float(z[0][1]) * 0.5:
			foto = true; var w3: Node3D = fahrt.f["n"]; var v3: Vector3 = w3.global_transform * Vector3(0, 0, 1); var h3: Vector3 = w3.global_transform * Vector3(0, 0, -2.6)
			print("FAHRT Foto ", p, " Boden vorn ", h(v3.x, v3.z), " hinten ", h(h3.x, h3.z), " Neigung ", rad_to_deg(w3.rotation.x))
			cam.fov = 60.0; var sx: Vector3 = w3.global_transform.basis.x.normalized(); if not staemme(p + sx * 5.0, 4.0).is_empty(): sx = -sx
			cam.global_position = p + sx * 6.5 + Vector3(0, 1.8, 0); cam.look_at(p + Vector3(0, 0.8, 0)); cam.make_current(); await bild.call("fahrt")
			player.cam.make_current(); await bild.call("sicht")
	Engine.time_scale = 1.0
	print("FAHRT gefahren in %.0f s, Bäume im Weg %d, größter Höhensprung %.2f m" % [clock - t0, stamm, sprung])
	ok.call("angekommen", not fahrt.an() and player.global_position.distance_to(z[0][0]["door"]) < 8.0 and walkable(player.global_position)); ok.call("durch keinen Baum gefahren", stamm == 0); ok.call("fährt ruhig", sprung < 0.45)
	ok.call("Fuhrmann steht wieder da", npc.position.distance_to(npc.wander_home) < 1.5)
	# überspringen und absteigen
	var zi: Array = fahrt.ziele(z[0][0]); var td: float = tod
	await ruhe.call(); fahrt.los(z[0][0], zi[0]); await get_tree().create_timer(1.0).timeout; await ruhe.call()
	surv.hun = 80.0; surv.thr = 80.0; fahrt.ueberspringen(); print("FAHRT nach Überspringen: an ", fahrt.an(), " Abstand ", player.global_position.distance_to(zi[0][0]["door"]), " Hunger ", surv.hun, " Zeit ", td, " → ", tod); ok.call("übersprungen", not fahrt.an() and player.global_position.distance_to(zi[0][0]["door"]) < 8.0 and surv.hun < 80.0 and tod != td)
	var zj: Array = fahrt.ziele(zi[0][0]); await ruhe.call(); fahrt.los(zi[0][0], zj[0]); await get_tree().create_timer(2.0).timeout; fahrt.ende(false); await get_tree().create_timer(0.5).timeout; ok.call("abgestiegen und steht frei", not fahrt.an() and player.is_on_floor())
	# Pferd kaufen und reiten
	surv.inv["coin"] = 100; fahrt.pferd_kaufen(); ok.call("Pferd gekauft", ride.has_horse() and surv.owns("saddle") and surv.count("coin") == 100 - fahrt.PFERD)
	fahrt.pferd_kaufen(); ok.call("kein zweites Pferd", surv.count("coin") == 100 - fahrt.PFERD); ride.toggle(); ok.call("reitet", ride.riding); ride.dismount()
	# Pferd vom Heer ab Rang
	if ride.horse: ride.horse.queue_free(); ride.horse = null
	ride.free_pos = null; surv.tools.erase("saddle") if surv.get("tools") is Dictionary else null
	var ab: int = laufbahn.PFERD_AB[_tv()]; laufbahn.rang = ab - 1; await get_tree().create_timer(0.3).timeout; ok.call("vor Rang %d noch keins" % ab, not ride.has_horse())
	laufbahn.rang = ab; await get_tree().create_timer(0.3).timeout; ok.call("ab %s stellt das Heer ein Pferd" % laufbahn.rangname(), ride.has_horse() and surv.owns("saddle"))
	ok.call("nur einmal", laufbahn.save_state()["pf"] == true)
	print("FAHRT fertig"); get_tree().quit()

## Test Tagesablauf: was tun die Bewohner zu jeder Tageszeit (--alltagtest[=bild], KD_VOLK=osm)
func _alltagtest(path: String) -> void:
	var ok := func(n: String, b: bool): print("ALLTAG ", n, ": ", "OK" if b else "FEHLER")
	await get_tree().create_timer(1.5).timeout
	laufbahn.start(_tv()); surv.god = true; weather.forced = 0; ui.visible = false; hud.visible = false
	var pl: Dictionary = realm.places[laufbahn.heim]; var c: Vector3 = pl["pos"]; var speed0: float = tod_speed; tod_speed = 0.0
	player.set_physics_process(false); player.visible = false; player.global_position = c + Vector3(0, 0.5, 3)
	RenderingServer.render_loop_enabled = false
	while not wege.gitter(c)["fertig"]: await get_tree().process_frame
	var cam := Camera3D.new(); add_child(cam); cam.fov = 75.0; Engine.time_scale = 4.0
	print("ALLTAG Plätze ", pl["spots"].map(func(q): return "%s %s" % [q["k"], "ja" if wege.frei(c, q["p"]) else "nein"]), " Felder ", pl["fields"].map(func(f): return [int(f.distance_to(c)), wege.frei(c, f), wege.frei(c, f + Vector3(2.2, 0, 2.2)), wege.frei(c, f - Vector3(2.2, 0, 2.2))]))
	for z in [["morgens", 0.35], ["mittags", 0.51], ["nachmittags", 0.62], ["abends", 0.75], ["nachts", 0.9], ["frueh", 0.30]]:
		for v in int(absf(float(z[1]) - tod) / 0.02) if z[0] != "morgens" and z[0] != "frueh" else 0: tod = move_toward(tod, z[1], 0.02); await get_tree().process_frame
		tod = z[1]; _apply_tod(); RenderingServer.render_loop_enabled = false; await get_tree().create_timer(50.0).timeout
		var leute: Array = pl["npcs"].filter(func(q): return is_instance_valid(q) and not q.alltag.is_empty() and not q.alltag.has("nein"))
		var n := {"arbeit": 0, "weg": 0, "pause": 0, "drin": 0, "treff": 0}; var berufe := {}
		var dauer := 60 if path == "" else 5
		for m in dauer:
			await get_tree().create_timer(1.0).timeout
			for q in leute:
				if not is_instance_valid(q): continue
				berufe[q.alltag["beruf"]] = true
				if q.asleep: n["drin"] += 1
				elif not q.vwork.is_empty(): n["arbeit" if int(q.vwork["phase"]) == 1 else "weg"] += 1
				elif q.speed > 0.1: n["weg"] += 1
				elif q.alltag.has("da") and q.alltag.get("treff", [null])[0] == q.alltag["da"]: n["treff"] += 1
				else: n["pause"] += 1; if m % 20 == 0: print("ALLTAG  %s %s wartet: %s t %.1f vw %s Ziel %.1f m" % [z[0], q.alltag["beruf"], q.state, q.t, q.vwork.keys(), q.position.distance_to(q._weg_z) if q._weg_z != Vector3.INF else -1.0])
		var g := float(dauer) * leute.size(); var pz := {}
		for k in n: pz[k] = roundi(n[k] * 100.0 / g)
		print("ALLTAG %s (%d Leute, %d Berufe): %s" % [z[0], leute.size(), berufe.size(), pz])
		match z[0]:
			"morgens", "nachmittags": ok.call(z[0] + " wird gearbeitet", pz["arbeit"] >= 45 and pz["pause"] <= 20)
			"frueh": ok.call("morgens wieder draußen", pz["drin"] == 0)
			"nachts": ok.call("nachts alle zu Hause", pz["drin"] >= 98)
			_: ok.call(z[0] + " stehen sie zusammen", pz["treff"] >= 70)
		if path != "" and z[0] != "frueh":
			Engine.time_scale = 1.0; RenderingServer.render_loop_enabled = true
			var ziel: Vector3 = c
			if z[0] == "abends": for e in pl["hl"]: if e[4] == "taverne": ziel = Alltag._vor(self, e, 5.0)
			var u: Vector3 = (pl["door"] - c).normalized()
			var bl: Vector3 = ziel + Vector3(0, 1.6, 0); var bp: Vector3 = ziel + u * 9.0 + Vector3(0, 4.5, 0); var bd := -1.0   # freie Sicht suchen
			for k in 24:
				var d3 := u.rotated(Vector3.UP, k * TAU / 24.0); var weit := 0.0
				while weit < 8.0:
					var m3 := bl + (d3 * 0.85 + Vector3(0, 0.45, 0)) * (weit + 0.5)
					if pl["hl"].any(func(e): return Vector2(e[0].global_position.x - m3.x, e[0].global_position.z - m3.z).length() < maxf(e[1], e[2]) * 0.75 + 0.6): break
					weit += 0.5
				if weit > bd: bd = weit; bp = bl + (d3 * 0.85 + Vector3(0, 0.45, 0)) * weit
			cam.global_position = bp; cam.look_at(ziel + Vector3(0, 0.8, 0)); cam.make_current()
			for f in 12: await get_tree().process_frame
			await _shot(path + "_%s.png" % z[0]); Engine.time_scale = 4.0
	tod_speed = speed0; print("ALLTAG fertig"); get_tree().quit()

## Bilder: Startplatz im Volk-Modus und Straßen auf Augenhöhe (--wegbild=<pfad>)
func _wegbild(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	laufbahn.start(_tv()); tod = 0.42; weather.forced = 0; _apply_tod(); hud.visible = false; ui.visible = false
	var sp: Vector3 = player.global_position; print("WBILD Start ", sp, " Ziel ", target_text(find_target(sp, Vector3.FORWARD)), " eng ", range(8).filter(func(k): return not walkable(sp + Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * 1.5) or player.test_move(player.global_transform.translated(Vector3(0, 0.6, 0)), Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * 1.5)).size())
	var cam := Camera3D.new(); add_child(cam); cam.fov = 70.0; player.set_physics_process(false)
	var bilder := [[sp + (realm.places[laufbahn.heim]["pos"] - sp).normalized() * -6.0 + Vector3(0, 3.0, 0), sp + Vector3(0, 1.2, 0)]]
	var es: Array = roads.edges.duplicate(); es.sort_custom(func(a, b): return a[3] < b[3])
	for e in [es[es.size() / 4], es[es.size() / 2], es[es.size() - 1]]:
		var k: int = e[2].size() / 2; var a: Vector3 = e[2][k]; var b: Vector3 = e[2][mini(k + 12, e[2].size() - 1)]
		bilder.append([Vector3(a.x, h(a.x, a.z) + 3.2, a.z), Vector3(b.x, h(b.x, b.z), b.z)])
	for i in bilder.size():
		RenderingServer.render_loop_enabled = false; player.global_position = bilder[i][0] if i > 0 else sp; await get_tree().create_timer(4.0).timeout
		cam.global_position = bilder[i][0]; cam.look_at(bilder[i][1]); cam.make_current(); RenderingServer.render_loop_enabled = true
		player.visible = i == 0; for f in 12: await get_tree().process_frame
		await _shot(path + "_%d.png" % i)
	print("WBILD fertig"); get_tree().quit()

## Test Versorgung: ganzer Marsch ohne eigenes Essen und ohne Schlauch, gelaufen und übersprungen: --marschtest[=bild], KD_VOLK=osm
func _marschtest(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	var ok := func(t: String, b: bool) -> void: print("VERS ", t, ": ", "OK" if b else "FEHLER")
	var L = laufbahn; var F; var V; tod = 0.3; weather.forced = 0; realm._war_t = 1e9
	ok.call("Start als Volk", L.start(_tv())); F = L.feldzug; V = L.vs; surv.inv = {"coin": 10}
	ok.call("Hauptmann steht am Übungsplatz: " + String(V.hauptmann.nm), is_instance_valid(V.hauptmann) and V.hauptmann.position.distance_to(L.weg.platz) < 5.0)
	surv.hun = 3.0; surv.thr = 3.0; V.schutz(surv); ok.call("vor dem Eid kein Schutz", surv.hun == 3.0)
	L.verdienst(40); L.weg.st = L.weg.FERTIG; surv.tools.erase("wsk"); surv.tools.erase("wsk2")
	ok.call("im Dienst nie unter 25", (func(): surv.hun = 1.0; surv.thr = 0.0; surv._tick10(); return surv.hun >= 25.0 and surv.thr >= 25.0).call())
	V.offen = 1; V._slot = -1; tod = 0.3; V._t = 9.0; V._process(0.0); var o0: int = V.offen; tod = 0.7; V._t = 9.0; V._process(0.0); ok.call("abends neue Ration", V.offen == o0 + 1)
	creatures.day += 4; V._t = 9.0; V._process(0.0); ok.call("höchstens drei bereit (zwei nachholbar)", V.offen == 3)
	V.ration(); ok.call("Ration macht satt", surv.hun == 70.0 and surv.thr == 85.0 and V.offen == 2)
	realm.villager_talk(V.hauptmann); ok.call("Fenster Hauptmann", ui.open); if path != "": await get_tree().create_timer(1.5).timeout; await _shot(path + "_hauptmann.png")
	ui.close_window()
	# --- gelaufener Marsch ohne eigenes Essen ---
	surv.inv = {"coin": 10}; tod = 0.3; F._t = 1e9; ok.call("Heer gerufen", F.rufen()); var ziel: Dictionary = F.ort(); print("VERS Ziel ", ziel["nm"], " ", int((ziel["pos"] as Vector3).distance_to(F.zug["p"])), " m Luftlinie")
	surv.hun = 60.0; surv.thr = 60.0; player.set_physics_process(false); var stand := func(q: Vector3) -> void: player.global_position = Vector3(q.x, h(q.x, q.z) + 0.1, q.z)
	stand.call(F.zug["p"] + Vector3(0, 0, 1.0)); await get_tree().create_timer(2.0).timeout
	ok.call("angetreten: satt und Proviant %d" % int(F.zug.get("pv", -1)), F.zug["dabei"] and surv.hun >= 99.0 and int(F.zug["pv"]) == int(F.zug["n"]) * 2)
	var hp0: float = surv.hp; var mh := 100.0; var mt := 100.0; var rasten := 0; var war := false; var weg := 0.0; var sass := 0; var ts := 0.0; var alt: Vector3 = F.zug["p"]
	if path != "": RenderingServer.render_loop_enabled = false
	Engine.time_scale = 4.0; var gemerkt := false; var kopie := {}; var hpv: float = surv.hp; var ohne := 0.0
	for i in 12000:   # lange Umwege um Wasser und Orte
		if not F.an() or int(F.zug["st"]) == F.SCHLACHT: break
		await get_tree().process_frame; ts += get_process_delta_time(); tod = clampf(tod, 0.3, 0.6)
		for c in creatures.list.duplicate(): if not c.has_meta("fz") and c.spec.get("ai", "") == "hostile" and c.fortress != int(F.zug["ti"]) and c.position.distance_to(player.global_position) < 60.0: creatures.remove(c)
		stand.call(F.zug["p"] + F.zug["dir"] * 0.3); weg += alt.distance_to(F.zug["p"]); alt = F.zug["p"]; mh = minf(mh, surv.hun); mt = minf(mt, surv.thr)
		if surv.hp < hpv - 0.01 and not creatures.list.any(func(c): return is_instance_valid(c) and not c.has_meta("fz") and c.position.distance_to(player.global_position) < 50.0): ohne += hpv - surv.hp   # Verlust ohne Gegner in der Nähe = Hunger, Durst oder Kälte
		hpv = surv.hp
		var r: bool = F.zug.has("rast")
		if r and not war: rasten += 1
		if r and float(F.zug["rast"]) < 7.0:
			sass = maxi(sass, F.zug["u"].filter(func(u): return is_instance_valid(u) and u.has_meta("rast")).size())
			if not gemerkt:
				gemerkt = true; kopie = JSON.parse_string(JSON.stringify(F.save_state()))
				if path != "":
					RenderingServer.render_loop_enabled = true; Engine.time_scale = 0.05; ui.visible = false; hud.visible = false; await get_tree().create_timer(0.05).timeout; var fp: Vector3 = F.zug["p"]; player.visible = false; await _shot_cam(path + "_rast.png", fp + Vector3(4.2, 5.0, 4.6), fp + Vector3(0, 0.3, 0)); ui.visible = true; player.visible = true; Engine.time_scale = 4.0; RenderingServer.render_loop_enabled = false
		war = r
	Engine.time_scale = 1.0
	if F.an(): print("VERS Ende: Stand ", F.zug["st"], ", noch ", int((F.ort()["pos"] as Vector3).distance_to(F.zug["p"])), " m, Wegpunkte ", (F.zug["weg"] as Array).size(), ", bei ", Vector3i(F.zug["p"]))
	print("VERS Marsch ", int(weg), " m in ", int(ts), " s, Rasten ", rasten, ", Hunger min ", snappedf(mh, 0.1), ", Durst min ", snappedf(mt, 0.1), ", saßen ", sass, ", Proviant ", F.zug.get("pv"), "/", F.zug.get("pv0"))
	ok.call("ganzer Marsch ohne eigenes Essen, angekommen", F.an() and int(F.zug["st"]) == F.SCHLACHT); ok.call("Hunger und Durst nie unter 25", mh >= 25.0 and mt >= 25.0); ok.call("kein Leben durch Hunger, Durst oder Kälte verloren (%.1f, im Kampf %.1f)" % [ohne, hp0 - surv.hp - ohne], ohne < 0.1)
	ok.call("Rasten wie geplant", rasten == int(F.zug.get("rz", -1)) and rasten >= 1); ok.call("alle sitzen am Feuer", sass >= int(F.zug["n"]) - 2); ok.call("Proviant richtig abgerechnet", int(F.zug["pv"]) == int(F.zug["pv0"]) - rasten * int(F.zug["n"])); ok.call("Moral voll", V.moral(F.zug) == 1.0)
	ok.call("Rast übersteht Speichern (Proviant, Rasten)", int(kopie.get("pv", -1)) >= 0 and int(kopie.get("rn", 0)) == 1)
	for u in F._truppe(): creatures.remove(u)
	realm.battle = {}; F._ende(); for m in creatures.list.duplicate(): if is_instance_valid(m) and m.has_meta("fz"): creatures.remove(m)
	# --- übersprungen ---
	player.global_position = L.weg.platz + Vector3(0, 0.2, 0); tod = 0.3; F._t = 1e9; surv.inv = {"coin": 10}; surv.hun = 60.0; surv.thr = 60.0
	ok.call("zweiter Feldzug", F.rufen(ziel) if not L.eigener_ort(ziel) else F.rufen()); stand.call(F.zug["p"]); await get_tree().create_timer(1.0).timeout; F.zug["t"] = 0.0; await get_tree().create_timer(0.4).timeout
	ok.call("Marsch läuft", F.an() and int(F.zug["st"]) == F.MARSCH); var t0: float = tod; var pv0 := int(F.zug.get("pv", 0)); V.ueberspringen()
	print("VERS übersprungen: Tageszeit ", snappedf(t0, 0.01), " → ", snappedf(tod, 0.01), ", Hunger ", int(surv.hun), ", Durst ", int(surv.thr), ", Proviant ", F.zug.get("pv"), "/", pv0)
	ok.call("übersprungen: vor der Burg", F.an() and Vector2(F.zug["p"].x - F.ort()["pos"].x, F.zug["p"].z - F.ort()["pos"].z).length() < 80.0); ok.call("Rasten und Proviant verrechnet", int(F.zug["rn"]) == int(F.zug["rz"]) and int(F.zug["pv"]) == pv0 - int(F.zug["rz"]) * int(F.zug["n"])); ok.call("Zeit vergangen, satt geblieben", tod > t0 + 0.02 and surv.hun >= 25.0 and surv.thr >= 25.0 and surv.hun < 100.0)
	F._ende(); for m in creatures.list.duplicate(): if is_instance_valid(m) and m.has_meta("fz"): creatures.remove(m)
	# --- Nachschub (mittlere Ränge) ---
	L.verdienst(maxi(0, int(L.raenge()[2][1]) - L.ver)); ok.call("Rang %s" % L.rangname(), L.rang == 2); surv.inv = {"coin": 0, "bread": 12}; var v0: int = L.ver
	V.annehmen("essen"); ok.call("Aufgabe Essen: " + V.text(), V.hat_essen(10)); V.abgeben(); ok.call("Essen abgegeben", surv.count("bread") == 2 and L.ver == v0 + 12 and surv.count("coin") == 15 and V.auf.is_empty())
	V.annehmen("wasser"); ok.call("Aufgabe Wasser", arbeit.an()); for k in 12: if arbeit.an(): arbeit.getan()
	ok.call("Wasser getragen", V.auf.is_empty() and surv.count("coin") == 30)
	V.annehmen("karren"); ok.call("Aufgabe Karren: " + V.text(), is_instance_valid(V.karren)); Engine.time_scale = 4.0; surv.god = true; var ueb := false
	for i in 16000:
		if V.auf.is_empty(): break
		await get_tree().process_frame
		if is_instance_valid(V.karren): stand.call(V.karren.global_position + Vector3(1.5, 0, 1.5))
		for b in V._raeuber.duplicate(): if is_instance_valid(b) and b.alive(): ueb = true; b.take_damage(99.0, player)
	Engine.time_scale = 1.0; surv.god = false; ok.call("Karren angekommen (Überfall: %s)" % ueb, V.auf.is_empty() and int(V.getan.get("karren", -1)) == int(creatures.day)); ok.call("heute alles erledigt", V.getan.size() == 3)
	# --- Planung ab Legat/Pascha ---
	L.verdienst(maxi(0, int(L.raenge()[5][1]) - L.ver)); ok.call("Rang %s plant selbst" % L.rangname(), V.planer()); surv.inv = {"coin": 100, "bread": 5}; haus.truhen = {"0_0": {"cmeat": 60}}
	var zl: Dictionary = F.ziele(player.global_position)[0]; V.planen(zl); ok.call("Fenster Proviant", ui.open); if path != "": RenderingServer.render_loop_enabled = true; await get_tree().create_timer(1.5).timeout; await _shot(path + "_planung.png")
	ui.close_window(); var k1: int = V.kosten(F.mann(), 1.0); ok.call("2 Essen je Mann (%d)" % k1, k1 == F.mann() * 2); tod = 0.3; V.losziehen(zl, V.kosten(F.mann(), 0.5)); ok.call("halber Proviant aus Inventar und Truhe bezahlt", V.essen_da() == 65 - V.kosten(F.mann(), 0.5) and int(F.zug["pv"]) == V.kosten(F.mann(), 0.5))
	V.mahlzeit(F.zug); ok.call("erste Rast satt", V.moral(F.zug) == 1.0); V.mahlzeit(F.zug); ok.call("zweite Rast hungrig: Moral 75 %, Tempo 75 %", V.moral(F.zug) == 0.75 and V.tempo(F.zug) == 0.75)
	F._ende(); ok.call("alte Stände ohne Feld laden", (func(): V.load_state({}); return V.offen == 1 and V.auf.is_empty()).call())
	print("VERS fertig"); get_tree().quit()
