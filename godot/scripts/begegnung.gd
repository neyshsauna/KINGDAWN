extends Node
## Begegnungen am Morgen (Web merchant/traveler): ab Tag 2 höchstens eine je Tag.
## 22 %: fahrender Händler mit seltenen Waren, 5 Minuten in der Siedlung. 15 %: verletzter Reisender in deiner Nähe.
## Gespeichert unter world.save_state()["bg"] (fehlt in alten Ständen → heute kommt niemand mehr).

const STAY := 300.0
const RARE := {"obs": [17, 3], "sword": [34, 1], "arm": [38, 1], "axe": [11, 2], "pick": [13, 2], "glass": [8, 6], "saddle": [36, 1], "star": [60, 2]}   # Ware → [Preis, Menge]

var world
var day := -1            # Tag, an dem zuletzt gewürfelt wurde
var trader = null
var until := 0.0
var left := {}           # Ware → Rest beim Händler
var hurt = null
var _t := 0.0

func setup(w) -> void: world = w

func _process(dt: float) -> void:
	_t += dt
	if _t < 1.0 or (world.title and world.title.mode != "") or world.player_dead: return
	_t = 0.0
	if trader != null and (not is_instance_valid(trader) or world.clock > until): _leave()
	if hurt != null and not is_instance_valid(hurt): hurt = null
	var d: int = world.creatures.day
	if day < 0: day = d
	if day == d or not world.is_day(): return
	day = d
	if d >= 2: morning(randf())

func morning(r: float) -> void:
	if r < 0.22: merchant()
	elif r < 0.37: traveler()

# ---------------- Fahrender Händler ----------------
func merchant() -> void:
	if trader != null or not world.build.find_any(2): return   # ohne Feuerstelle gibt es noch keine Siedlung
	var p := Vector3.INF
	for far in [9.0, 16.0, 30.0]:   # Siedlung am See oder eng bebaut: weiter außen suchen
		if p == Vector3.INF: p = world.creatures._rand_spot(5.0, far, world.settlers.base())
	if p == Vector3.INF: return
	left = {}
	for k in RARE: if randf() < 0.55: left[k] = RARE[k][1]
	if left.is_empty(): left["obs"] = RARE["obs"][1]
	trader = world.settlers.spawn({"nm": "Fahrender Händler", "male": true, "rec": false, "look": {"male": true, "hair": "SimpleParted", "hair_color": "grau", "role": "gelehrter"}}, p)
	trader.villager = "_mer"; trader.trader = true
	until = world.clock + STAY
	world.sound.ui("ok")
	world.toast("Ein fahrender Händler ist in deiner Siedlung – seltene Waren, nur für kurze Zeit!")

func trade() -> void:
	var ex := {}
	for k in left: ex[k] = RARE[k][0]
	world.realm.trade_open(trader, ex, 1.0, left)

func _leave() -> void:
	if is_instance_valid(trader): _remove(trader); world.toast("Der fahrende Händler zieht weiter.")
	trader = null

func _remove(s) -> void:
	world.settlers.list.erase(s); s.queue_free()

# ---------------- Verletzter Reisender ----------------
func traveler() -> void:
	if hurt != null: return
	for i in 150:   # eben genug zum Liegen, sonst ragt er aus dem Hang
		var p: Vector3 = world.creatures._rand_spot(30.0, 44.0, world.player.global_position)
		if p == Vector3.INF or not world.events._flat(p, 1.2, 0.35): continue
		var male := randf() < 0.5
		_lay({"nm": (world.settlers.NAMES_M if male else world.settlers.NAMES_F).pick_random(), "male": male, "rec": false}, p)
		world.sound.ui("ok")
		world.toast("In der Nähe liegt ein verletzter Reisender (Zeichen im Kompass). Hilf ihm!")
		return

func _lay(d: Dictionary, p: Vector3) -> void:
	world.clear_veg_rect(p, 0.0, 1.8, 1.8)   # sonst liegt er unter einem Farn
	hurt = world.settlers.spawn(d, p); hurt.villager = "_hurt"

func help(s) -> void:
	hurt = null
	s.villager = ""; s.wander_home = s.position; s.anim = ""
	world.skills.gain("quest", 20)
	if world.settlers.settlers().size() < world.settlers.capacity():
		s.recruited = true; s.set_job(0); s.wander_home = world.settlers.base()
		world.toast(tr("Du hast %s verarztet. Aus Dankbarkeit schließt er sich dir an!" if s.male else "Du hast %s verarztet. Aus Dankbarkeit schließt sie sich dir an!") % s.nm)
	else:
		world.surv.add("coin", 25, false)
		world.toast(tr("%s dankt dir mit 25 Münzen. Für einen neuen Siedler fehlt ein Schlafplatz.") % s.nm)
	world.sound.ui("ok"); world.surv.save_game()

## Zeichen für Kompass und Karte: [Lage, Symbol, Farbe, Name]
func marks() -> Array:
	var out := []
	if is_instance_valid(hurt): out.append([hurt.position, "_hp", Color(1.0, 0.45, 0.4), "Verletzter Reisender"])
	if is_instance_valid(trader): out.append([trader.position, "_scales", Color(1.0, 0.8, 0.35), "Fahrender Händler"])
	return out

# ---------------- Speichern ----------------
# shortcut: der Händler selbst wird nicht gespeichert (bleibt nur 5 Minuten, wie im Web) – nachrüsten, falls er länger bleiben soll
func save_state() -> Dictionary:
	var o := {"d": day}
	if is_instance_valid(hurt): o["h"] = hurt.save()
	return o

func load_state(d: Dictionary) -> void:
	day = int(d.get("d", -1))
	if d.has("h"):
		var e: Dictionary = d["h"]
		if e.has("pos"): e["rec"] = false; _lay(e, Vector3(e["pos"][0], 0, e["pos"][1]))
