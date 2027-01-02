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
## Spielstand lesen. Ist die Datei beschädigt (App mitten im Speichern beendet), wird die Sicherung davor zurückgeholt.
static func read_save(s := -1) -> Variant:
	var p := path(s)
	if not FileAccess.file_exists(p): return null
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	if d is Dictionary: return d
	DirAccess.copy_absolute(p, p + ".defekt")   # nie wegwerfen: evtl. noch von Hand zu retten
	d = JSON.parse_string(FileAccess.get_file_as_string(p + ".bak")) if FileAccess.file_exists(p + ".bak") else null
	if d is Dictionary: DirAccess.copy_absolute(p + ".bak", p); return d
	return null
## Spielstand samt Sicherung löschen
static func remove_save(s := -1) -> void:
	for e in ["", ".bak"]:
		if FileAccess.file_exists(path(s) + e): DirAccess.remove_absolute(path(s) + e)
## Erst vollständig daneben schreiben, dann austauschen: der alte Stand bleibt heil, bis der neue fertig ist
static func write_save(js: String, s := -1) -> bool:
	var p := path(s)
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f == null: return false
	var ok := f.store_string(js)
	f.close()
	if not ok: return false
	if FileAccess.file_exists(p): DirAccess.copy_absolute(p, p + ".bak")
	return DirAccess.rename_absolute(p + ".tmp", p) == OK
## Schwierigkeit 0 Friedlich, 1 Normal, 2 Hart (aus der Charakter-Erstellung)
func dif() -> int: return int(world.player_look.get("dif", 1)) if world else 1
const SAVE_VERSION := 1

## Namen (Deutsch) für Rohstoffe und Gegenstände
const NM := {"wsk2": "Großer Wasserschlauch", "meal": "Eintopf", "scar": "Dampfwagen", 
	"wood": "Holz", "stone": "Stein", "fiber": "Fasern", "berry": "Beeren", "apple": "Äpfel", "pear": "Birnen", "cherry": "Kirschen", "mush": "Pilze", "meat": "Rohes Fleisch",
	"cmeat": "Gegrilltes Fleisch", "fish": "Fisch", "cfish": "Bratfisch", "hide": "Fell", "ore": "Eisenerz", "coal": "Kohle",
	"gold": "Golderz", "ibar": "Eisenbarren", "gbar": "Goldbarren", "obs": "Obsidian", "wool": "Wolle", "potato": "Rüben",
	"bpot": "Gebratene Rüben", "carrot": "Karotten", "wheat": "Weizen", "flour": "Mehl", "bread": "Brot", "egg": "Eier",
	"milk": "Milch", "arw": "Pfeile", "ration": "Dörrfleisch", "soup": "Gemüsesuppe", "roast": "Braten", "omelet": "Omelett",
	"cake": "Kürbiskuchen", "pumpkin": "Kürbis", "honey": "Honig", "met": "Met", "bone": "Knochen",
	"hand": "Hand", "axe": "Steinaxt", "pick": "Steinspitzhacke", "ham": "Hammer", "knife": "Jagdmesser", "rod": "Angel",
	"coin": "Münzen", "patr": "Patronen", "pulver": "Schwarzpulver", "cloth": "Tuch", "leather": "Leder", "garb": "Kleidung",
	"arm": "Lederrüstung", "arm2": "Eisenrüstung", "shield": "Holzschild", "shield2": "Eisenschild", "hat": "Strohhut", "coat": "Wollmantel", "boot": "Wanderstiefel", "amu": "Glücksamulett",
	"bnd": "Verband", "wsk": "Wasserschlauch", "spear": "Speer", "sword2": "Obsidianschwert", "gsword": "Zweihänder", "whammer": "Kriegshammer",
	"xbow": "Armbrust", "saddle": "Sattel", "seed_w": "Weizensaat",
	"boat": "Ruderboot", "plank": "Bretter", "brick": "Ziegel", "steel": "Stahl", "spice": "Gewürze", "glass": "Glas", "musket": "Muskete", "rifle": "Gewehr", "repeat": "Repetiergewehr",
	"a_huhn": "Huhn (lebend)", "a_schaf": "Schaf (lebend)", "a_kuh": "Kuh (lebend)", "a_pferd": "Pferd", "a_kamel": "Kamel",
	"star": "Sternenerz", "sword3": "Sternenklinge", "a_pute": "Truthahn (lebend)",
	"spade": "Spaten", "wsword": "Holzschwert", "club": "Stachelkeule", "torch": "Fackel", "bow": "Bogen", "sword": "Eisenschwert",
}
## Tragkraft wie im Original (WT/WTT/CAP/capW/load/LDF): Rohstoffe je Stück, Werkzeuge je Teil, Grundlast 150 kg
const WT := {"plank": 0.6, "brick": 0.8, "steel": 1.5, "fiber": 0.1, "berry": 0.1, "apple": 0.15, "pear": 0.15, "cherry": 0.05, "mush": 0.1, "meat": 0.5, "cmeat": 0.4, "bpot": 0.3,
	"ration": 0.4, "milk": 0.5, "wool": 0.3, "egg": 0.1, "wheat": 0.3, "flour": 0.4, "bread": 0.3, "carrot": 0.2, "potato": 0.3, "pumpkin": 2.0,
	"soup": 0.5, "roast": 0.6, "cake": 0.5, "omelet": 0.3, "honey": 0.3, "met": 0.5, "bone": 0.3, "wood": 1.0, "stone": 2.0, "ore": 2.5,
	"coal": 1.0, "ibar": 2.0, "gold": 3.0, "gbar": 3.0, "obs": 2.0, "hide": 0.6, "seed_w": 0.05, "coin": 0.02, "fish": 0.5, "cfish": 0.4,
	"cloth": 0.4, "leather": 0.6, "garb": 1.0, "glass": 0.5, "spice": 0.2, "arw": 0.05, "patr": 0.05, "pulver": 0.2, "bnd": 0.1, "star": 3.0}
const WTT := {"wsword": 1.0, "club": 2.5, "spear": 2.5, "whammer": 4.5, "gsword": 5.0, "xbow": 3.5, "axe": 2.0, "pick": 3.0, "ham": 1.5,
	"sword": 3.0, "sword2": 2.5, "sword3": 2.5, "bow": 1.2, "torch": 0.6, "saddle": 4.0, "arm": 6.0, "arm2": 10.0, "shield": 3.0, "shield2": 5.0,
	"knife": 0.5, "spade": 2.0, "rod": 1.0, "musket": 4.5, "rifle": 4.0, "repeat": 4.5, "coat": 2.0, "hat": 0.3, "wsk": 1.0, "wsk2": 1.0}
const CAP := 150.0
var carry_t := 0.0         # Kürbiskuchen: 8 Min +60 kg
var _over_said := false
func cap() -> float:
	var c := CAP
	if world and world.get("skills"): c += 10.0 * int(world.skills.lv.get("trag", 0))
	if world and world.get("research") and world.research.has("cart"): c += 75.0   # Forschung „Lastenträger“
	if carry_t > 0.0: c += 60.0
	return c
func load_kg() -> float:
	if leicht: return 0.0
	var w := 0.0
	for k in inv: w += int(inv[k]) * float(WT.get(k, 0.0))
	for t in tools: w += float(WTT.get(t, 0.0))
	return roundf(w)
## Tempo-Faktor: bis zur Tragkraft 1, darüber schnell langsamer (mind. 35 %)
func load_factor() -> float:
	var l := load_kg() / cap()
	return 1.0 if l <= 1.0 else maxf(0.35, 1.0 - (l - 1.0) * 1.6)
func overloaded() -> bool: return load_kg() > cap()

## Nährwerte (Original EAT)
var EAT := {}
var recipes: Array = []

var inv := {}            # Rohstoffe und Essen: Schlüssel → Anzahl
var tools := {"hand": 0} # Werkzeuge/Waffen: Schlüssel → Haltbarkeit (0 = unbegrenzt)
var hotbar: Array = ["hand", "", "", "", "", "", "", "", ""]
var sel := 0
var hp := 100.0
var god := false   # Admin: kein Schaden, kein Hunger/Durst
var gratis := false   # Admin: Bauen und Herstellen kostet nichts
var leicht := false   # Admin: Gewicht zählt nicht
var hun := 100.0
var thr := 100.0
var sta := 100.0
var _tick := 0.0
var buff_t := 0.0          # Braten: +50 % Schaden
## Ausrüstung, die nicht in die Werkzeugleiste gehört
const NOHOT := ["arm", "arm2", "shield", "shield2", "hat", "coat", "wsk", "wsk2", "saddle", "boat", "boot", "amu"]
## Angelegte Kleidung wie im Original (S.armE/hatX/coatX/shX/bootX): Rüstung zum Durchschalten, Rest an/ab
var eq := {"armE": "", "hatX": false, "coatX": false, "shX": false, "bootX": false}
func arm_e() -> String: return String(eq["armE"]) if owns(String(eq["armE"])) else ""
func hat_on() -> bool: return owns("hat") and not eq["hatX"]
func coat_on() -> bool: return owns("coat") and not eq["coatX"]
func boot_on() -> bool: return owns("boot") and not eq["bootX"]
func shield_k() -> String: return ("shield2" if owns("shield2") else "shield") if (owns("shield") or owns("shield2")) and not eq["shX"] else ""
## Schadensfaktor der angelegten Rüstung (Eisen 0.35, Leder 0.55)
func arm_f() -> float: return {"arm2": 0.35, "arm": 0.55}.get(arm_e(), 1.0) * (world.laufbahn.wert("schutz") if world.laufbahn else 1.0)
## Glücksamulett: +15 % Holz, Stein & Erz (Rest als Zufall wie im Original gB)
func amu(n: int) -> int:
	if not owns("amu"): return n
	var v := n * 1.15
	return int(v) + (1 if randf() < fmod(v, 1.0) else 0)
var _save_t := 0.0
var world   # main.gd

var tier := {}             # Werkzeugstufe: axe/pick → 2 Eisen, 3 Obsidian (fehlt = 1 Stein)
var sips := {}             # Wasserschlauch: verbleibende Schlucke
const TIER_DUR := [60, 160, 420]
const SIPS := {"wsk": 5, "wsk2": 10}
func tier_of(t: String) -> int: return int(tier.get(t, 1)) if tools.has(t) else 0
func dur_max(t: String) -> int: return TIER_DUR[tier_of(t) - 1] if tier.has(t) else int(DUR.get(t, 0))
const DUR := {"axe": 60, "pick": 60, "ham": 80, "knife": 80, "spade": 60, "rod": 80, "wsword": 80, "club": 90, "spear": 170, "whammer": 220, "gsword": 260}

func _ready() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/original_rezepte.json"))
	recipes = d["CRR"]; EAT = d["EAT"]; EAT.merge({"apple": 14, "pear": 14, "cherry": 7})   # Obstbäume
	recipes.append({"id": "sword3", "ic": "⚔", "nm": "Sternenklinge", "ds": "Aus Meteoriten-Erz geschmiedet: die stärkste Klinge", "c": {"star": 4, "ibar": 2, "gbar": 1}, "cat": "war", "wb": 1})
	recipes.append({"id": "boat", "ic": "⛵", "nm": "Ruderboot", "ds": "Zum Rudern über den großen See (zur Nordmänner-Insel). Am Ufer: E = zu Wasser lassen", "c": {"wood": 20, "hide": 2}, "cat": "misc", "wb": 1})

func _process(dt: float) -> void:
	_tick += dt; _save_t += dt
	buff_t = maxf(0.0, buff_t - dt)
	carry_t = maxf(0.0, carry_t - dt)
	if _tick >= 10.0:
		_tick -= 10.0; _tick10()
	if _save_t >= 60.0:
		_save_t = 0.0; save_game()

## Alle 10 Sekunden (wie im Original)
func _tick10() -> void:
	if world and world.player_dead: return   # im Todesmenü weder heilen noch essen
	if overloaded() and not _over_said:
		_over_said = true
		_msg(tr("Du bist überladen (%d / %d kg) und wirst langsamer. Lagere Sachen in einer Truhe oder im Lager ein.") % [int(load_kg()), int(cap())])
	elif not overloaded(): _over_said = false
	if god: hun = 100.0; thr = 100.0; sta = 100.0; hp = max_hp(); return
	hun = maxf(0.0, hun - 1.6 * (1.4 if world and world.seasons and world.seasons.cold else 1.0) * [0.7, 1.0, 1.25][dif()])
	if hun < 40.0:
		for k in ["berry", "cherry", "apple", "pear", "mush", "carrot", "ration", "cfish", "cmeat", "bpot", "bread"]:   # Milch nicht: Zutat für Omelett/Kuchen
			if int(inv.get(k, 0)) > 0:
				eat(k, true); break
	var summer: bool = world != null and world.seasons != null and world.seasons.index() == 1 and world.is_day()
	var hitze: float = (0.7 if hat_on() else 1.3) if summer else 1.0   # Sommerhitze: mehr Durst, Strohhut schützt
	if world and Biome.bei(world.player.global_position) == Biome.WUESTE and (world.caves == null or world.caves.current < 0):   # Wüste wie in HTML (thrF)
		hitze = (2.4 if world.is_day() else 1.3) * (0.55 if hat_on() else 1.0)
	thr = maxf(0.0, thr - 2.2 * hitze)
	if world and world.laufbahn: world.laufbahn.vs.schutz(self)   # im Dienst verhungert niemand
	if thr < 35.0:   # Wasserschlauch: automatisch ein Schluck
		for k in ["wsk2", "wsk"]:
			if owns(k) and int(sips.get(k, 0)) > 0:
				sips[k] = int(sips[k]) - 1; thr = minf(100.0, thr + 30.0)
				_msg(tr("Schluck aus dem Wasserschlauch (noch %d)") % int(sips[k])); break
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
		if int(p["id"]) in [14, 19] and (p["pos"] as Vector3).distance_to(pp) < 12.0 and p.get("store") is Dictionary: out.append(p["store"])
	for e in world.haus._nah: if e[0].get_meta("nutz").any(func(m): return m[0] == "truhe") and world.haus.willkommen(e[1]): out.append(world.haus.inhalt(e[0]))
	return out

func avail(k: String) -> int:
	var n := count(k)
	if k == "coin": return n
	for st in near_chests(): n += int(st.get(k, 0))
	return n

func has_cost(c: Dictionary) -> bool:
	if gratis: return true
	for k in c:
		if count(k) < int(c[k]) and avail(k) < int(c[k]): return false
	return true

func pay(c: Dictionary) -> void:
	if gratis: return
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
	if hotbar.find(t) < 0 and not in_leiste(t): return false
	var i := hotbar.find(t)
	if sel != i: select(i)
	return true

## Werkzeug aus dem Inventar in die Leiste legen; ist sie voll, tauscht es mit dem gewählten Platz (die Hand auf Platz 1 bleibt)
func in_leiste(t: String) -> bool:
	if not owns(t) or t in NOHOT: return false
	if hotbar.find(t) >= 0: return true
	var i := hotbar.find("")
	hotbar[i if i >= 0 else (sel if sel > 0 else hotbar.size() - 1)] = t
	changed.emit(); return true

## Abnutzung: 1 Schlag
func wear(t: String) -> void:
	if not tools.has(t) or int(tools[t]) <= 0: return
	tools[t] = int(tools[t]) - 1
	if int(tools[t]) == 8: _msg("%s ist fast kaputt." % NM.get(t, t))
	if int(tools[t]) <= 0:
		tools.erase(t); tier.erase(t)
		var i := hotbar.find(t)
		if i >= 0: hotbar[i] = ""
		_msg("%s ist zerbrochen! Stell eine neue her (Tab → Herstellen)." % NM.get(t, t))
		select(0)
	changed.emit()

## Reparatur: halbe Herstellkosten (aufgerundet), an der Schmiede nur ein Viertel; volle Haltbarkeit (je Werkzeugstufe)
func repair_cost(t: String) -> Dictionary:
	var f: float = 0.25 if world and world.player and world.build.near(30, world.player.global_position) else 0.5
	for r in recipes:
		var hit: bool = String(r.get("id", "")) == t if not tier.has(t) else (String(r.get("up", "")) == t and int(r.get("t", 0)) == tier_of(t))
		if hit:
			var c := {}
			for k in r["c"]: c[k] = int(ceil(int(r["c"][k]) * f))
			return c
	return {}

func repair(t: String) -> void:
	var c := repair_cost(t)
	if c.is_empty() or not tools.has(t) or int(tools[t]) >= dur_max(t): return
	if not has_cost(c): return _msg("Für die Reparatur fehlt Material.")
	pay(c); tools[t] = dur_max(t)
	_msg("Repariert: " + String(NM.get(t, t)))
	if world and world.sound: world.sound.ui("ok")
	changed.emit()

func give_tool(t: String) -> void:
	tools[t] = DUR.get(t, 0); tier.erase(t)
	if t in ["arm", "arm2"] and (arm_e() == "" or t == "arm2"): eq["armE"] = t   # neue (bessere) Rüstung gleich anlegen
	if SIPS.has(t): sips[t] = SIPS[t]
	if t == "bnd":
		tools.erase(t); hp = minf(max_hp(), hp + 35.0); _msg("Verband angelegt: +35 Leben."); changed.emit(); return
	if t in NOHOT: changed.emit(); return
	if hotbar.find(t) < 0:
		var free := hotbar.find("")
		if free >= 0: hotbar[free] = t
		else: _msg("Leiste voll: Tippe das Werkzeug im Inventar an, um es zu tauschen.")
	changed.emit()

# ---------- Essen & Trinken ----------
func eat(k: String, auto := false) -> void:
	if count(k) <= 0 or not EAT.has(k): return
	if not auto and hun >= 99.0:
		_msg("Du bist satt."); return
	inv[k] = count(k) - 1
	hun = minf(100.0, hun + float(EAT[k]))
	if k == "roast": buff_t = 300.0; _msg("Braten: 5 Minuten +50 % Schaden!")
	if k == "cake": carry_t = 480.0; _msg("Kürbiskuchen: 8 Minuten +60 kg Tragkraft!")
	if k == "omelet": hp = minf(max_hp(), hp + 30.0)
	if k == "soup": thr = minf(100.0, thr + 50.0)
	_msg(("Du isst: " if auto else "Gegessen: ") + NM.get(k, k) + ".")
	changed.emit()

func drink() -> void:
	var leer: Array = SIPS.keys().filter(func(k): return owns(k) and int(sips.get(k, 0)) < int(SIPS[k]))
	if thr >= 97.0 and not leer.is_empty():   # nur den Schlauch füllen
		for k in leer: sips[k] = SIPS[k]
		_msg("Wasserschlauch aufgefüllt."); changed.emit(); return
	if thr >= 97.0:
		_msg("Du hast gerade keinen Durst."); return
	thr = minf(100.0, thr + 35.0)
	for k in SIPS: if owns(k): sips[k] = SIPS[k]   # Wasserschläuche nachfüllen
	_msg("Frisches Wasser – Durst gestillt." if leer.is_empty() else "Durst gestillt, Wasserschlauch aufgefüllt.")
	changed.emit()

# ---------- Herstellen ----------
## Ohne Werkbank/Ofen/Forschung nur die einfachen Rezepte; Kochen erst am Lagerfeuer (Etappe 2)
func recipe_ok(r: Dictionary) -> String:
	var pp: Vector3 = world.player.global_position if world and world.player else Vector3.ZERO
	if r.has("up"):
		var b: String = String(r["up"])
		if not owns(b): return tr("braucht %s") % NM.get(b, b)
		if tier_of(b) >= int(r["t"]): return "Hast du schon"
		if tier_of(b) < int(r["t"]) - 1: return "erst die Eisen-Stufe"
	if r.has("need") and not (world and world.research and world.research.has(String(r["need"]))): return "braucht Forschung"
	if r.get("wb", 0) and not world.build.near(5, pp) and not world.build.near(30, pp): return "an der Werkbank oder Schmiede"
	if r.get("furn", 0) and not world.build.near(16, pp): return "am Schmelzofen"
	if r.get("cat", "") == "food" and not world.build.near(2, pp): return "am Lagerfeuer"
	if r.get("cat", "") == "mill" and not world.build.near(21, pp): return "an der Mühle"
	return ""

func repairable() -> Array: return tools.keys().filter(func(t): return int(tools[t]) > 0 and int(tools[t]) < dur_max(t) and not repair_cost(t).is_empty())

func max_hp() -> float: return world.skills.max_hp() if world and world.get("skills") else 100.0

## Wie oft geht das Rezept gerade? Werkzeuge nur einmal (ein zweites ersetzt nur das erste), Material auch aus Truhen in der Nähe
func max_craft(r: Dictionary) -> int:
	if recipe_ok(r) != "": return 0
	if r.has("id"):
		if owns(String(r["id"])) and not DUR.has(String(r["id"])): return 0
		return 1 if has_cost(r["c"]) else 0
	var m := 99
	if gratis: return m
	for k in r["c"]: m = mini(m, maxi(count(k), avail(k)) / maxi(int(r["c"][k]), 1))
	return m

func craft(r: Dictionary, n := 1) -> void:
	var can := max_craft(r)
	if can <= 0 or n <= 1: return _craft_one(r, false)
	n = mini(n, can)
	for i in n: _craft_one(r, true)
	_msg("Hergestellt: %d× %s" % [n, String(r["nm"])])
	if world and world.sound: world.sound.ui("ok")
	changed.emit()

func _craft_one(r: Dictionary, quiet: bool) -> void:
	if recipe_ok(r) != "": return
	if not has_cost(r["c"]): return _msg("Dafür fehlt Material.")
	if r.has("id") and owns(String(r["id"])) and DUR.has(String(r["id"])) == false: return _msg("Hast du schon.")
	pay(r["c"])
	if world and world.get("skills"): world.skills.gain("craft")
	if r.get("furn", 0) and r.has("out") and world and world.build.queue_smelt(r):
		if not quiet: changed.emit()
		return
	if r.has("up"):   # Werkzeug verbessern: Stufe + volle Haltbarkeit der neuen Stufe
		var b: String = String(r["up"]); tier[b] = int(r["t"]); tools[b] = TIER_DUR[int(r["t"]) - 1]
	elif r.get("cons", 0):   # sofort gegessen (Eintopf)
		hun = minf(100.0, hun + 60.0); thr = minf(100.0, thr + 40.0)
	elif r.has("out"):
		for k in r["out"]: add(String(k), int(r["out"][k]), false)
	elif r.has("id"):
		give_tool(String(r["id"]))
	if quiet: return
	_msg("Hergestellt: " + String(r["nm"]))
	if world and world.sound: world.sound.ui("ok")
	changed.emit()

func _msg(t: String) -> void:
	if world: world.toast(t)

# ---------- Speichern / Laden ----------
func save_game() -> void:
	if not world or Engine.has_meta("testwelt"): return   # Testwelt: Spielstände nie anfassen
	var d := {"v": SAVE_VERSION, "inv": inv, "tools": tools, "tier": tier, "sips": sips, "hotbar": hotbar, "sel": sel, "eq": eq, "hp": hp, "hun": hun, "thr": thr,
		"world": world.save_state(), "look": world.player_look, "ts": int(Time.get_unix_time_from_system())}
	var js := JSON.stringify(d)
	if not write_save(js): _msg("Speichern fehlgeschlagen – ist der Speicher voll?")
	if OS.has_feature("web"):   # Kopie ins Claude-Konto (Browser-Speicher der App wird geleert)
		JavaScriptBridge.eval("window.kdCloud&&kdCloud.save(%d,%s,%d)" % [slot(), JSON.stringify(js), int(d["ts"])], true)

## Web: Cloud-Spielstände holen, wenn sie neuer sind als die lokalen. true = etwas geändert
static func cloud_pull(tree: SceneTree) -> bool:
	if not OS.has_feature("web"): return false
	for i in 100:   # bis ~10 s auf die Seite warten
		if bool(JavaScriptBridge.eval("!!(window.kdCloud&&kdCloud.done)", true)): break
		await tree.create_timer(0.1, true).timeout
	var meta = JSON.parse_string(str(JavaScriptBridge.eval("JSON.stringify(window.kdCloud?kdCloud.meta:{})", true)))
	if not meta is Dictionary: return false
	var changed := false
	for k in [1, 2, 3]:
		if not meta.has(str(k)): continue
		var ct := int(meta[str(k)].get("t", 0)); var lt := -1
		if FileAccess.file_exists(path(k)):
			var ld = JSON.parse_string(FileAccess.get_file_as_string(path(k)))
			lt = int(ld.get("ts", 0)) if ld is Dictionary else -1
		if ct <= lt: continue
		var txt := str(JavaScriptBridge.eval("kdCloud.get(%d)" % k, true))
		if not JSON.parse_string(txt) is Dictionary: continue   # unvollständig → lokal lassen
		var f := FileAccess.open(path(k), FileAccess.WRITE)
		if f: f.store_string(txt); f.close(); changed = true
	return changed

## Von Hand speichern (Menü): mit Rückmeldung
func save_hand() -> void:
	save_game(); _msg("In der Testwelt wird nichts gespeichert." if Engine.has_meta("testwelt") else "Gespeichert.")

func load_game() -> bool:
	if Engine.has_meta("testwelt"): return false
	var d = read_save()
	if typeof(d) != TYPE_DICTIONARY: return false
	inv = d.get("inv", {}); tools = d.get("tools", {"hand": 0}); hotbar = d.get("hotbar", hotbar)
	for k in inv: inv[k] = int(inv[k])
	for k in tools: tools[k] = int(tools[k])
	tier = d.get("tier", {}); sips = d.get("sips", {})
	eq = {"armE": "", "hatX": false, "coatX": false, "shX": false, "bootX": false}
	var e: Dictionary = d.get("eq", {})
	for k in e: if eq.has(k): eq[k] = e[k]
	if not e.has("armE"): eq["armE"] = "arm2" if owns("arm2") else ("arm" if owns("arm") else "")   # alte Stände: beste Rüstung angelegt
	sel = int(d.get("sel", 0)); hp = float(d.get("hp", 100)); hun = float(d.get("hun", 100)); thr = float(d.get("thr", 100))
	if world: world.load_state(d.get("world", {}))
	if hp <= 0.0 and world:   # im Todesmenü gespeichert und App geschlossen: am Bett bzw. Startplatz aufwachen
		hp = 60.0; hun = maxf(hun, 40.0); thr = maxf(thr, 40.0)
		var q: Vector3 = world.spawn_pos if world.spawn_pos != Vector3.INF else world.HUT_POS + Vector3(4.5, 0, 3.0)
		world.player.global_position = Vector3(q.x, world.h(q.x, q.z) + 0.3, q.z)
	changed.emit()
	return true
