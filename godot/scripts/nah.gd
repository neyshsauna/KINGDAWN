extends Node
class_name Nah
## Große Welt (27.12.): schwere Würfel-Netze (Burgen, Mauern, Häuser) gibt es nur in der Nähe des Spielers.
## Der Knoten mit Kollision und Spiellogik ist immer da; sein Netz baut ein Hintergrund-Faden, sobald man sich nähert,
## und weit weg wird der Speicher wieder frei. mk darf NUR feste Daten lesen (läuft nicht im Hauptfaden).

const VOR := 45.0      # so weit vor der Sichtgrenze wird gebaut
const WEG := 90.0      # erst so weit dahinter wieder freigeben (kein Hin und Her an der Grenze)
const SOFORT := 55.0   # Schnellreise/Laden: was so nah ist, darf nicht fehlen → sofort fertigbauen
const FAEDEN := 2
static var aktiv := false   # setzt main.gd am Anfang des Weltaufbaus
static var _alle: Array = []   # {mi: Array[MeshInstance3D], mk: Callable → Array[Mesh], task, out, da, r}
var _t := 0.0
var _letzt := Vector3.INF
var _sprung := 0

static func add(mis: Array, mk: Callable, r := 0.0) -> void:   # r = Umkreis des Netzes (große Mauern)
	for m in mis: m.set_meta("nah", true)
	var m0: Node3D = mis[0]
	# Sofort bauen: außerhalb des Spiels (Werkzeuge), eigene Vorschaufenster und Umkleiden direkt vor der Kamera
	var jetzt := not aktiv
	if aktiv and m0.is_inside_tree():
		var vp := m0.get_viewport(); var cam := vp.get_camera_3d()
		jetzt = vp != m0.get_tree().root or (cam != null and cam.global_position.distance_to(m0.global_position) - r < SOFORT)
	if jetzt:
		var netze: Array = mk.call()
		for i in mis.size(): mis[i].mesh = netze[i]
		if not aktiv or m0.get_viewport() != m0.get_tree().root: return   # bleibt für immer, wird nicht verwaltet
	_alle.append({"mi": mis, "mk": mk, "task": -1, "out": [], "da": jetzt, "r": r, "spaeter": 0, "von": 0})

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS   # auch bei Pause und im Titelbild

func _exit_tree() -> void:   # Weltwechsel: laufende Aufgaben abwarten, Liste leeren
	for e in _alle: if e["task"] >= 0: WorkerThreadPool.wait_for_task_completion(e["task"])
	_alle.clear(); aktiv = false

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.2; tick()

static func _bau(e: Dictionary) -> void: e["out"] = (e["mk"] as Callable).call()

static func _fertig(e: Dictionary) -> void:
	WorkerThreadPool.wait_for_task_completion(e["task"]); e["task"] = -1
	if is_instance_valid(e["mi"][0]):
		for i in e["mi"].size(): e["mi"][i].mesh = e["out"][i]
		e["da"] = true
	e["out"] = []

func tick() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var cp := cam.global_position; var jetzt := Time.get_ticks_msec()
	if cp.distance_to(_letzt) > 25.0: _sprung = jetzt   # Schnellreise: alles neu prüfen
	_letzt = cp
	var lauf := 0; var will: Array = []; var rest: Array = []
	for e in _alle:
		if e["spaeter"] > jetzt and e["von"] >= _sprung: rest.append(e); continue   # weit weg: erst wieder prüfen, wenn man da sein könnte
		if e["task"] >= 0:
			if WorkerThreadPool.is_task_completed(e["task"]): _fertig(e)
			else: lauf += 1
		var m = e["mi"][0]
		if not is_instance_valid(m):
			if e["task"] >= 0: rest.append(e)   # abgerissen, Aufgabe läuft noch
			continue
		rest.append(e)
		if not (m as Node3D).is_inside_tree(): continue
		var gp: Vector3 = (m.get_parent() as Node3D).global_position
		if m.get_viewport() != get_viewport(): gp = cp   # Vorschaufenster: immer da
		var d := Vector2(gp.x - cp.x, gp.z - cp.z).length() - float(e["r"])
		var sicht: float = m.get_meta("sicht") if m.has_meta("sicht") else (m.visibility_range_end if m.visibility_range_end > 0.0 else 260.0)
		if e["da"]:
			if d > sicht + WEG:
				for x in e["mi"]: x.mesh = null
				e["da"] = false
		elif d < sicht + VOR: will.append([d, e])
		else: e["von"] = jetzt; e["spaeter"] = jetzt + int(minf((d - sicht - VOR) / 35.0, 20.0) * 1000.0)   # höchstens 35 m/s aufeinander zu
	_alle = rest
	will.sort_custom(func(a, b): return a[0] < b[0])
	for w in will:
		var e: Dictionary = w[1]
		if w[0] < SOFORT:
			if e["task"] < 0: e["task"] = WorkerThreadPool.add_task(_bau.bind(e), true)
		elif e["task"] < 0 and lauf < FAEDEN:
			e["task"] = WorkerThreadPool.add_task(_bau.bind(e)); lauf += 1
	for w in will:
		if w[0] < SOFORT: _fertig(w[1])

## Für Tests: [Einträge, geladen]
static func stand() -> Array: return [_alle.size(), _alle.filter(func(e): return e["da"]).size()]
