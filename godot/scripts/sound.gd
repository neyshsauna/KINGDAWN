extends Node
## Klänge und Musik (alle CC0, siehe assets/LIZENZEN.txt).
## play("chop", pos) spielt einen Klang im Raum; ui("click") ohne Raum; Musik wechselt je nach Ort/Tageszeit.

const D := "res://assets/sound/"
const SETS := {
	"step": ["footstep00", "footstep01", "footstep02", "footstep03", "footstep04"],
	"chop": ["chop"], "hit": ["knifeSlice", "knifeSlice2"], "swing": ["drawKnife1", "drawKnife2"], "coin": ["handleCoins"],
	"door": ["doorOpen_1"], "doorclose": ["doorClose_1"], "page": ["bookFlip1"], "drop": ["dropLeather"], "cloth": ["cloth1"],
	"metal": ["metalPot1"], "click2": ["metalClick"], "creak": ["creak1"], "treefall": ["treefall"],
	"hieb": ["hieb1", "hieb2", "hieb3"], "treffer": ["treffer1", "treffer2"], "schild": ["schild1", "schild2"],   # selbst erzeugt (tools/klaenge_kampf.py)
	"bird": ["bird1", "bird2", "bird3", "bird4"],
	"growl": ["growl1", "growl3", "growl5", "growl7", "growl9", "growl12"],
}
var world
var cache := {}
var pool: Array = []
var music: AudioStreamPlayer
var fire: AudioStreamPlayer3D
var vol_sfx := 1.0
var vol_music := 0.6
var _cur_music := ""
var _step_t := 0.0
# Umgebung: Wind/Grillen/Ufer als überblendete Schleifen, Vogelrufe tagsüber im Raum verteilt
var amb := {}
var _amb_t := 0.0
var _water := 0.0
var _bird_t := 3.0

func setup(w) -> void:
	world = w
	for i in 12:
		var p := AudioStreamPlayer3D.new(); p.unit_size = 6.0; p.max_distance = 45.0; p.bus = "Master"
		add_child(p); pool.append(p)
	music = AudioStreamPlayer.new(); add_child(music)
	music.finished.connect(func(): music.play())
	fire = AudioStreamPlayer3D.new(); fire.stream = _load("fire_loop"); fire.unit_size = 3.0; fire.max_distance = 14.0; add_child(fire)
	if fire.stream: (fire.stream as AudioStreamOggVorbis).loop = true
	for k in ["amb_wind", "amb_night", "amb_water"]:
		var a := AudioStreamPlayer.new(); a.stream = _load(k); a.volume_db = -80.0; add_child(a)
		if a.stream: (a.stream as AudioStreamOggVorbis).loop = true
		amb[k] = a
	var cf := ConfigFile.new()
	if cf.load("user://settings.cfg") == OK:
		vol_sfx = float(cf.get_value("audio", "sfx", 1.0)); vol_music = float(cf.get_value("audio", "music", 0.6))

func _load(n: String) -> AudioStream:
	if cache.has(n): return cache[n]
	var s: AudioStream = null
	for ext in [".ogg", ".wav"]:
		if ResourceLoader.exists(D + n + ext): s = load(D + n + ext); break
	cache[n] = s
	return s

func play(kind: String, pos = null, vol_db := 0.0, pitch := 1.0) -> void:
	if vol_sfx <= 0.01: return
	var names: Array = SETS.get(kind, [kind])
	var st := _load(String(names.pick_random()))
	if st == null: return
	var p: AudioStreamPlayer3D = null
	for q in pool:
		if not q.playing: p = q; break
	if p == null: p = pool[0]
	p.stream = st
	p.global_position = pos if pos != null else world.player.global_position + Vector3(0, 1.5, 0)
	p.volume_db = vol_db + linear_to_db(vol_sfx)
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.play()

func ui(kind: String, db := -4.0) -> void:
	var map := {"click": "ui_click_001", "ok": "ui_confirmation_001", "error": "ui_error_004", "select": "ui_select_001", "hover": "metalClick", "open": "ui_open_001", "close": "ui_close_001"}
	var st := _load(map.get(kind, kind))
	if st == null or vol_sfx <= 0.01: return
	var a := AudioStreamPlayer.new(); a.stream = st; a.volume_db = linear_to_db(vol_sfx) + db; add_child(a); a.play()
	a.finished.connect(a.queue_free)

func set_volumes(sfx: float, mus: float) -> void:
	vol_sfx = sfx; vol_music = mus
	music.volume_db = linear_to_db(maxf(vol_music, 0.001)) - 6.0
	var cf := ConfigFile.new(); cf.load("user://settings.cfg")
	cf.set_value("audio", "sfx", sfx); cf.set_value("audio", "music", mus); cf.save("user://settings.cfg")

func _process(dt: float) -> void:
	if world == null or world.player == null: return
	# Musik: in der Siedlung tagsüber Fest-Musik, sonst Wald
	var pp: Vector3 = world.player.global_position
	var want := "music_forest"
	if world.build.find_any(2) and pp.distance_to(world.settlers.base()) < 35.0 and world.is_day(): want = "music_feast"
	if world.events and world.events.fair_near(pp): want = "music_feast"
	if want != _cur_music:
		_cur_music = want
		music.stream = _load(want)
		music.volume_db = linear_to_db(maxf(vol_music, 0.001)) - 6.0
		if vol_music > 0.01: music.play()
	# Feuerknistern am nächsten Lagerfeuer
	var best = null; var bd := 14.0
	for p in world.build.placed:
		if int(p["id"]) == 2:
			var d: float = pp.distance_to(p["pos"])
			if d < bd: bd = d; best = p
	if best:
		fire.global_position = best["pos"] + Vector3(0, 0.5, 0)
		fire.volume_db = linear_to_db(maxf(vol_sfx, 0.001)) - 4.0
		if not fire.playing: fire.play()
	elif fire.playing: fire.stop()
	_ambience(dt, pp)
	# Schritte
	var v: Vector3 = world.player.velocity
	var hs := Vector2(v.x, v.z).length()
	if hs > 0.8 and world.player.is_on_floor():
		_step_t -= dt * hs
		if _step_t <= 0.0:
			_step_t = 1.25
			play("step", pp, -14.0)

func _ambience(dt: float, pp: Vector3) -> void:
	var cave: bool = world.caves != null and world.caves.current >= 0
	_amb_t -= dt
	if _amb_t <= 0.0:   # Wassernähe grob abtasten (8 Punkte im Ring), zweimal pro Sekunde reicht
		_amb_t = 0.5
		var n := 0
		for i in 8:
			var o := Vector2(12.0, 0).rotated(TAU * i / 8.0)
			if world.h(pp.x + o.x, pp.z + o.y) < world.WATER_H: n += 1
		_water = n / 8.0
	var day: bool = world.is_day()
	var alt := clampf((pp.y - 4.0) / 10.0, 0.0, 1.0)   # oben am Hang mehr Wind
	var want := {
		"amb_wind": 0.0 if cave else (0.35 + 0.45 * alt) * (1.0 if day else 0.7),
		"amb_night": 0.0 if cave or day else 0.55,
		"amb_water": 0.0 if cave else 0.75 * _water,
	}
	for k in amb:
		var a: AudioStreamPlayer = amb[k]
		var lin := db_to_linear(a.volume_db)
		lin = move_toward(lin, float(want[k]) * vol_sfx, dt * 0.25)
		a.volume_db = linear_to_db(maxf(lin, 0.0001))
		if lin > 0.001 and not a.playing and a.stream: a.play()
		elif lin <= 0.001 and a.playing: a.stop()
	if day and not cave:
		_bird_t -= dt
		if _bird_t <= 0.0:
			_bird_t = randf_range(2.5, 7.0)
			var o := Vector2(randf_range(10.0, 25.0), 0).rotated(randf() * TAU)
			var bp := Vector3(pp.x + o.x, 0, pp.z + o.y); bp.y = world.h(bp.x, bp.z) + 6.0
			if bp.y > world.WATER_H + 1.0: play("bird", bp, -6.0)
