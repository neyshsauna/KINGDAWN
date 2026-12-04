extends Node
## Überleben: Inventar, Werkzeuge mit Haltbarkeit, Hunger/Durst/Leben/Ausdauer, Herstellen, Speichern.
## Regeln und Rezepte 1:1 aus der Browser-Version (Kingdawn 1.43):
##   alle 10 s Hunger −1,6 und Durst −2,2; Hunger < 40 → isst automatisch; Leben +4 wenn beides > 30, −4 wenn eins leer
##   Steinwerkzeuge halten 60 Schläge; Beerenbusch +2 Beeren +1 Faser (40 s Pause); Kiesel +1 Stein; Pilze +1

signal changed
const SAVE := "user://kingdawn_save.json"   # Platz 1 (alte Spielstände); weitere: path()
## Drei Spielstand-Plätze; der zuletzt gespielte steht in user://slot.txt
static func slot() -> int:
	if Engine.has_meta("slot"): return int(Engine.get_meta("slot"))
	var f := FileAccess.open("user://slot.txt", FileAccess.READ)
	var s := clampi(int(f.get_as_text()) if f else 1, 1, 3)
	Engine.set_meta("slot", s)
	return s
static func set_slot(s: int) -> void:
	Engine.set_meta("slot", s)
	var f := FileAccess.open("user://slot.txt", FileAccess.WRITE)
	if f: f.store_string(str(s))
static func path(s := -1) -> String:
	var k := s if s > 0 else slot()
	return SAVE if k <= 1 else "user://kingdawn_save_%d.json" % k
## Schwierigkeit 0 Friedlich, 1 Normal, 2 Hart (aus der Charakter-Erstellung)
func dif() -> int: return int(world.player_look.get("dif", 1)) if world else 1
const SAVE_VERSION := 1

## Namen (Deutsch) für Rohstoffe und Gegenstände
const NM := {
	"wood": "Holz", "stone": "Stein", "fiber": "Fasern", "berry": "Beeren", "mush": "Pilze", "meat": "Rohes Fleisch",
	"cmeat": "Gegrilltes Fleisch", "fish": "Fisch", "cfish": "Bratfisch", "hide": "Fell", "ore": "Eisenerz", "coal": "Kohle",
	"gold": "Golderz", "ibar": "Eisenbarren", "gbar": "Goldbarren", "obs": "Obsidian", "wool": "Wolle", "potato": "Rüben",
	"bpot": "Gebratene Rüben", "carrot": "Karotten", "wheat": "Weizen", "flour": "Mehl", "bread": "Brot", "egg": "Eier",
	"milk": "Milch", "arw": "Pfeile", "ration": "Dörrfleisch", "soup": "Gemüsesuppe", "roast": "Braten", "omelet": "Omelett",
	"cake": "Kürbiskuchen", "pumpkin": "Kürbis", "honey": "Honig", "met": "Met", "bone": "Knochen",
	"hand": "Hand", "axe": "Steinaxt", "pick": "Steinspitzhacke", "ham": "Hammer", "knife": "Jagdmesser", "rod": "Angel",
	"coin": "Münzen", "patr": "Patronen", "pulver": "Schwarzpulver", "cloth": "Tuch", "leather": "Leder", "garb": "Kleidung",
	"arm": "Lederrüstung", "arm2": "Eisenrüstung", "shield": "Holzschild", "shield2": "Eisenschild", "hat": "Strohhut", "coat": "Wollmantel",
	"bnd": "Verband", "wsk": "Wasserschlauch", "spear": "Speer", "sword2": "Obsidianschwert", "gsword": "Zweihänder", "whammer": "Kriegshammer",
	"xbow": "Armbrust", "saddle": "Sattel", "seed_w": "Weizensaat",
	"boat": "Ruderboot", "plank": "Bretter", "brick": "Ziegel", "steel": "Stahl", "spice": "Gewürze", "glass": "Glas", "musket": "Muskete", "rifle": "Gewehr", "repeat": "Repetiergewehr",
	"a_huhn": "Huhn (lebend)", "a_schaf": "Schaf (lebend)", "a_kuh": "Kuh (lebend)", "a_pferd": "Pferd",
	"star": "Sternenerz", "sword3": "Sternenklinge", "a_pute": "Truthahn (lebend)",
	"spade": "Spaten", "wsword": "Holzschwert", "club": "Stachelkeule", "torch": "Fackel", "bow": "Bogen", "sword": "Eisenschwert",
}
## Nährwerte (Original EAT)
var EAT := {}
var recipes: Array = []

var inv := {}            # Rohstoffe und Essen: Schlüssel → Anzahl
var tools := {"hand": 0} # Werkzeuge/Waffen: Schlüssel → Haltbarkeit (0 = unbegrenzt)
var hotbar: Array = ["hand", "", "", "", "", "", "", "", ""]
var sel := 0
var hp := 100.0
var hun := 100.0
var thr := 100.0
var sta := 100.0
var _tick := 0.0
var buff_t := 0.0          # Braten: +50 % Schaden
## Ausrüstung, die nicht in die Werkzeugleiste gehört
const NOHOT := ["arm", "arm2", "shield", "shield2", "hat", "coat", "wsk", "wsk2", "saddle", "boat"]
var _save_t := 0.0
var world   # main.gd

const DUR := {"axe": 60, "pick": 60, "ham": 80, "knife": 80, "spade": 60, "rod": 80, "wsword": 80, "club": 90, "spear": 170, "whammer": 220, "gsword": 260}

func _ready() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/original_rezepte.json"))
	recipes = d["CRR"]; EAT = d["EAT"]
	recipes.append({"id": "sword3", "ic": "⚔", "nm": "Sternenklinge", "ds": "Aus Meteoriten-Erz geschmiedet: die stärkste Klinge", "c": {"star": 4, "ibar": 2, "gbar": 1}, "cat": "war", "wb": 1})
	recipes.append({"id": "boat", "ic": "⛵", "nm": "Ruderboot", "ds": "Zum Rudern über den großen See (zur Nordmänner-Insel). Am Ufer: E = zu Wasser lassen", "c": {"wood": 20, "hide": 2}, "cat": "misc", "wb": 1})

func _process(dt: float) -> void:
	_tick += dt; _save_t += dt
	buff_t = maxf(0.0, buff_t - dt)
	if _tick >= 10.0:
		_tick -= 10.0; _tick10()
	if _save_t >= 60.0:
		_save_t = 0.0; save_game()

## Alle 10 Sekunden (wie im Original)
func _tick10() -> void:
	hun = maxf(0.0, hun - 1.6 * (1.4 if world and world.seasons and world.seasons.cold else 1.0) * [0.7, 1.0, 1.25][dif()])
	if hun < 40.0:
		for k in ["berry", "mush", "carrot", "milk", "ration", "cfish", "cmeat", "bpot", "bread"]:
			if int(inv.get(k, 0)) > 0:
				eat(k, true); break
	thr = maxf(0.0, thr - 2.2)
	if hun <= 0.0: _msg("Du verhungerst! Such Nahrung – Beeren und Pilze wachsen überall.")
	if thr <= 0.0: _msg("Du verdurstest! Trink am See (E am Ufer).")
	var d := 0.0
	if hun > 30.0 and thr > 30.0: d = 8.0 if world and world.research and world.research.has("med") else 4.0
	elif hun <= 0.0 or thr <= 0.0: d = -4.0
	hp = clampf(hp + d, 1.0, max_hp())
	changed.emit()

# ---------- Inventar ----------
func count(k: String) -> int: return int(inv.get(k, 0))

func add(k: String, n: int, show := true) -> void:
	inv[k] = count(k) + n
	if show and n > 0 and world: world.pickup_note(k, n)
	if k == "coin" and n > 0 and world and world.sound: world.sound.play("coin", null, -6.0)
	changed.emit()

## Truhen im Umkreis von 12 m zählen beim Herstellen und Bauen mit (wie im Web-Original)
func near_chests() -> Array:
	var out: Array = []
	if world == null or world.build == null or world.player == null: return out
	var pp: Vector3 = world.player.global_position
	for p in world.build.placed:
		if int(p["id"]) == 19 and (p["pos"] as Vector3).distance_to(pp) < 12.0 and p.get("store") is Dictionary: out.append(p["store"])
	return out

func avail(k: String) -> int:
	var n := count(k)
	if k == "coin": return n
	for st in near_chests(): n += int(st.get(k, 0))
	return n

func has_cost(c: Dictionary) -> bool:
	for k in c:
		if count(k) < int(c[k]) and avail(k) < int(c[k]): return false
	return true

func pay(c: Dictionary) -> void:
	for k in c:
		var need := int(c[k]) - count(k)
		inv[k] = maxi(0, count(k) - int(c[k]))
		if need <= 0 or k == "coin": continue
		for st in near_chests():
			var take := mini(need, int(st.get(k, 0)))
			if take > 0:
				st[k] = int(st[k]) - take; need -= take
				if int(st[k]) <= 0: st.erase(k)
			if need <= 0: break

func owns(t: String) -> bool: return tools.has(t)

func equipped() -> String: return String(hotbar[sel]) if String(hotbar[sel]) != "" else "hand"

func select(i: int) -> void:
	sel = clampi(i, 0, hotbar.size() - 1); changed.emit()
	if world: world.on_equip(equipped())

## Werkzeug in die Hand nehmen, falls vorhanden (wie autoT im Original)
func auto_tool(t: String) -> bool:
	var i := hotbar.find(t)
	if i < 0: return false
	if sel != i: select(i)
	return true

## Abnutzung: 1 Schlag
func wear(t: String) -> void:
	if not tools.has(t) or int(tools[t]) <= 0: return
	tools[t] = int(tools[t]) - 1
	if int(tools[t]) == 8: _msg("%s ist fast kaputt." % NM.get(t, t))
	if int(tools[t]) <= 0:
		tools.erase(t)
		var i := hotbar.find(t)
		if i >= 0: hotbar[i] = ""
		_msg("%s ist zerbrochen! Stell eine neue her (Tab → Herstellen)." % NM.get(t, t))
		select(0)
	changed.emit()

## Reparatur: halbe Herstellkosten (aufgerundet), volle Haltbarkeit
func repair_cost(t: String) -> Dictionary:
	for r in recipes:
		if String(r.get("id", "")) == t:
			var c := {}
			for k in r["c"]: c[k] = int(ceil(int(r["c"][k]) * 0.5))
			return c
	return {}

func repair(t: String) -> void:
	var c := repair_cost(t)
	if c.is_empty() or not tools.has(t) or int(tools[t]) >= int(DUR.get(t, 0)): return
	if not has_cost(c): return _msg("Für die Reparatur fehlt Material.")
	pay(c); tools[t] = int(DUR.get(t, 0))
	_msg("Repariert: " + String(NM.get(t, t)))
	if world and world.sound: world.sound.ui("ok")
	changed.emit()

func give_tool(t: String) -> void:
	tools[t] = DUR.get(t, 0)
	if t == "bnd":
		tools.erase(t); hp = minf(max_hp(), hp + 35.0); _msg("Verband angelegt: +35 Leben."); changed.emit(); return
	if t in NOHOT: changed.emit(); return
	if hotbar.find(t) < 0:
		var free := hotbar.find("")
		if free >= 0: hotbar[free] = t
	changed.emit()

# ---------- Essen & Trinken ----------
func eat(k: String, auto := false) -> void:
	if count(k) <= 0 or not EAT.has(k): return
	if not auto and hun >= 99.0:
		_msg("Du bist satt."); return
	inv[k] = count(k) - 1
	hun = minf(100.0, hun + float(EAT[k]))
	if k == "roast": buff_t = 300.0; _msg("Braten: 5 Minuten +50 % Schaden!")
	if k == "omelet": hp = minf(max_hp(), hp + 30.0)
	if k == "soup": thr = minf(100.0, thr + 50.0)
	_msg(("Du isst: " if auto else "Gegessen: ") + NM.get(k, k) + ".")
	changed.emit()

func drink() -> void:
	if thr >= 97.0:
		_msg("Du hast gerade keinen Durst."); return
	thr = minf(100.0, thr + 35.0)
	_msg("Frisches Wasser – Durst gestillt.")
	changed.emit()

# ---------- Herstellen ----------
## Ohne Werkbank/Ofen/Forschung nur die einfachen Rezepte; Kochen erst am Lagerfeuer (Etappe 2)
func recipe_ok(r: Dictionary) -> String:
	var pp: Vector3 = world.player.global_position if world and world.player else Vector3.ZERO
	if r.has("up"): return "Verbesserung"
	if r.has("need") and not (world and world.research and world.research.has(String(r["need"]))): return "braucht Forschung"
	if r.get("wb", 0) and not world.build.near(5, pp): return "an der Werkbank"
	if r.get("furn", 0) and not world.build.near(16, pp): return "am Schmelzofen"
	if r.get("cat", "") == "food" and not world.build.near(2, pp): return "am Lagerfeuer"
	if r.get("cat", "") == "mill" and not world.build.near(21, pp): return "an der Mühle"
	return ""

func max_hp() -> float: return world.skills.max_hp() if world and world.get("skills") else 100.0

func craft(r: Dictionary) -> void:
	if recipe_ok(r) != "": return
	if not has_cost(r["c"]): return _msg("Dafür fehlt Material.")
	if r.has("id") and owns(String(r["id"])) and DUR.has(String(r["id"])) == false: return _msg("Hast du schon.")
	pay(r["c"])
	if world and world.get("skills"): world.skills.gain("craft")
	if r.get("furn", 0) and r.has("out") and world and world.build.queue_smelt(r):
		changed.emit(); return
	if r.has("out"):
		for k in r["out"]: add(String(k), int(r["out"][k]), false)
	elif r.has("id"):
		give_tool(String(r["id"]))
	_msg("Hergestellt: " + String(r["nm"]))
	if world and world.sound: world.sound.ui("ok")
	changed.emit()

func _msg(t: String) -> void:
	if world: world.toast(t)

# ---------- Speichern / Laden ----------
func save_game() -> void:
	if not world: return
	var d := {"v": SAVE_VERSION, "inv": inv, "tools": tools, "hotbar": hotbar, "sel": sel, "hp": hp, "hun": hun, "thr": thr,
		"world": world.save_state(), "look": world.player_look}
	var f := FileAccess.open(path(), FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(d))

func load_game() -> bool:
	if not FileAccess.file_exists(path()): return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(path()))
	if typeof(d) != TYPE_DICTIONARY: return false
	inv = d.get("inv", {}); tools = d.get("tools", {"hand": 0}); hotbar = d.get("hotbar", hotbar)
	for k in inv: inv[k] = int(inv[k])
	for k in tools: tools[k] = int(tools[k])
	sel = int(d.get("sel", 0)); hp = float(d.get("hp", 100)); hun = float(d.get("hun", 100)); thr = float(d.get("thr", 100))
	if world: world.load_state(d.get("world", {}))
	changed.emit()
	return true
