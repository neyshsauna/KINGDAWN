extends Node3D
## Tierhaltung: Nutztiere (beim Händler gekauft) leben im Gehege, brauchen Futter und liefern Eier, Wolle, Milch.
## Ein Bauer in der Siedlung füttert aus dem Lager und bringt die Erträge ins Lager.
## Pen-Daten liegen im Bauteil (p["store"]): an = [Arten], feed = Futter, pr = {Ertrag: Anzahl}, t = Zeit bis Ertrag je Tier.

const A := "res://assets/animals/"
## Art → Modell, Maßstab, Ertrag, Sekunden je Ertrag, Preis
const KIND := {
	"huhn": {"nm": "Huhn", "model": A + "Chicken.glb", "scale": 0.045, "prod": "egg", "every": 60.0, "price": 10, "walk": "Walk", "idle": "Eating"},
	"schaf": {"nm": "Schaf", "model": A + "Sheep.glb", "scale": 0.2, "prod": "wool", "every": 150.0, "price": 20, "walk": "WalkSlow", "idle": "Idle"},
	"kuh": {"nm": "Kuh", "model": A + "Cow.glb", "scale": 0.28, "prod": "milk", "every": 90.0, "price": 35, "walk": "WalkSlow", "idle": "Idle"},
	"pute": {"nm": "Truthahn", "model": A + "Chicken.glb", "scale": 0.075, "tint": Color(0.36, 0.24, 0.17), "prod": "egg", "every": 120.0, "price": 25, "walk": "Walk", "idle": "Eating"},
	"pferd": {"nm": "Pferd", "model": A + "Horse.glb", "scale": 0.25, "prod": "", "every": 0.0, "price": 60, "walk": "WalkSlow", "idle": "Idle"},
	"kamel": {"nm": "Kamel", "model": A + "Camel.scn", "scale": 1.0, "prod": "", "every": 0.0, "price": 80, "walk": "WalkSlow", "idle": "Idle"},   # nur wild in der Wüste zu zähmen, kein Kauf
}
const FEED := ["wheat", "carrot", "potato", "berry"]
const MAX_AN := 8          # Web v2.12: 8 Tiere, höchstens 3 Arten (je Art ein Abteil)
const MAX_SP := 3
const REITTIER := ["pferd", "kamel"]
const BREED := 480.0       # Nachwuchs alle 8 Min, wenn 2 gleiche Tiere satt sind
const MAX_PR := 8

var world
var vis := {}        # Pen-Schlüssel → Array von Tier-Knoten
var _t := 0.0

func setup(w) -> void:
	world = w

static func item(kind: String) -> String: return "a_" + kind

func _pens() -> Array:
	return world.build.placed.filter(func(p): return int(p["id"]) == 20)

static func species(an: Array) -> Array:
	var out: Array = []
	for k in an:
		if not (k in out): out.append(k)
	return out

## Abteil je Art: 0 vorne (groß), 1 hinten links, 2 hinten rechts → Bereich [xmin, xmax, zmin, zmax]
func _section(p: Dictionary, kind: String) -> Array:
	var i: int = species(p["store"].get("an", [])).find(kind)
	var m: float = {"kuh": 0.55, "pferd": 0.55, "kamel": 0.7, "schaf": 0.2}.get(kind, 0.0)   # große Tiere halten mehr Abstand, sonst steckt der Körper im Zaun
	var s: Array = [[-3.2, 3.2, 0.6, 3.2], [-3.2, -0.6, -3.2, -0.6], [0.6, 3.2, -3.2, -0.6]][clampi(i, 0, 2)]
	return [s[0] + m, s[1] - m, s[2] + m, s[3] - m]

func _key(p: Dictionary) -> String: return "%d_%d" % [int(p["pos"].x * 10), int(p["pos"].z * 10)]

func _farmer() -> bool:
	for s in world.settlers.settlers():
		if s.job == 3: return true
	return false

func _process(dt: float) -> void:
	_t += dt
	_animate(dt)
	if _t < 1.0: return
	var step := _t; _t = 0.0
	var live := {}
	for p in _pens():
		var k := _key(p); live[k] = true
		_tick(p, step)
		_sync(p, k)
	for k in vis.keys():
		if not live.has(k):
			for n in vis[k]: n.queue_free()
			vis.erase(k)

func _tick(p: Dictionary, dt: float) -> void:
	var st: Dictionary = p["store"]
	var an: Array = st.get("an", [])
	if an.is_empty(): return
	var tt: Array = st.get("t", [])
	while tt.size() < an.size(): tt.append(float(KIND[an[tt.size()]]["every"]))
	var pr: Dictionary = st.get("pr", {})
	var farmer := _farmer()
	var si: int = world.seasons.index() if world.seasons else 1
	for i in an.size():
		var kd: Dictionary = KIND[an[i]]
		if kd["prod"] == "": continue
		# Jahreszeit (Web v1.65): Wolle nur im Frühling (×3), Milch/Eier im Winter kaum
		var sf: float = {"wool": [3.0, 0.0, 0.0, 0.0], "milk": [1.25, 1.0, 0.6, 0.2], "egg": [1.3, 1.0, 0.55, 0.15]}.get(kd["prod"], [1.0, 1.0, 1.0, 1.0])[si]
		if sf <= 0.0: continue
		tt[i] = float(tt[i]) - dt * sf
		if tt[i] > 0.0: continue
		# Futter: aus dem Trog, sonst holt der Bauer welches aus dem Lager
		if int(st.get("feed", 0)) <= 0 and farmer:
			for f in FEED:
				if world.settlers.take(f, 1): st["feed"] = 3; break
		if int(st.get("feed", 0)) <= 0: tt[i] = 5.0; continue
		var prod: String = kd["prod"]
		if int(pr.get(prod, 0)) >= MAX_PR and not farmer: tt[i] = 5.0; continue
		st["feed"] = int(st["feed"]) - 1
		tt[i] = float(kd["every"])
		if farmer: world.settlers.put(prod, 1)
		else: pr[prod] = int(pr.get(prod, 0)) + 1
	st["t"] = tt; st["pr"] = pr
	# Nachwuchs: je Art mit ≥ 2 Tieren, Futter im Trog, Platz frei
	st["br"] = float(st.get("br", BREED)) - dt
	if float(st["br"]) <= 0.0:
		st["br"] = BREED
		if st.get("hirt", false):   # Hirte (Web): von jeder Art bleiben 3, der Rest wird Fleisch fürs Lager
			for kd in species(an):
				while an.count(kd) > 3 and not kd in REITTIER:
					an.erase(kd); world.settlers.put("meat", _meat(kd))
			st["an"] = an; _sync(p, _key(p))
		if an.size() < MAX_AN and int(st.get("feed", 0)) > 0:
			for kd in species(an):
				if an.count(kd) >= 2 and not kd in REITTIER:
					an.append(kd); st["an"] = an; st["feed"] = int(st["feed"]) - 1
					if world.player.global_position.distance_to(p["pos"]) < 60.0: world.toast(tr("Nachwuchs im Gehege: ein junges %s!") % tr(String(KIND[kd]["nm"])))
					break

## Was passiert bei E am Gehege?
func action(p: Dictionary) -> String:
	var st: Dictionary = p["store"]
	var an: Array = st.get("an", [])
	var pr: Dictionary = st.get("pr", {})
	for k in pr:
		if int(pr[k]) > 0: return "collect"
	if an.size() < MAX_AN:
		for kd in KIND:
			if world.surv.count(item(kd)) > 0 and (kd in an or species(an).size() < MAX_SP): return "put"
	if not an.is_empty() and int(st.get("feed", 0)) < 10:
		for f in FEED:
			if world.surv.count(f) > 0: return "feed"
	return ""

func text(p: Dictionary) -> String:
	var st: Dictionary = p["store"]
	var an: Array = st.get("an", [])
	var info := tr("Gehege: %d/%d Tiere (%d/%d Arten) · Futter %d") % [an.size(), MAX_AN, species(an).size(), MAX_SP, int(st.get("feed", 0))]
	if world.seasons and world.seasons.index() == 3: info += "  ·  " + tr("Winter: kaum Milch und Eier")
	match action(p):
		"collect": return "E  Erträge einsammeln  ·  " + info
		"put":
			for kd in KIND:
				if world.surv.count(item(kd)) > 0: return "E  %s ins Gehege setzen  ·  %s" % [KIND[kd]["nm"], info]
		"feed": return "E  Füttern (Weizen, Karotten, Rüben oder Beeren)  ·  " + info
	if an.is_empty(): return info + "  ·  Tiere kaufst du beim Dorfhändler"
	if int(st.get("feed", 0)) <= 0: return info + "  ·  Die Tiere hungern – bring Weizen oder Karotten"
	return info

func use(p: Dictionary) -> void:
	var st: Dictionary = p["store"]
	var an: Array = st.get("an", [])
	match action(p):
		"collect":
			var pr: Dictionary = st.get("pr", {})
			for k in pr:
				if int(pr[k]) > 0: world.surv.add(k, int(pr[k]))
			st["pr"] = {}
			if world.sound: world.sound.play("coin")
		"put":
			for kd in KIND:
				if world.surv.count(item(kd)) > 0 and (kd in an or species(an).size() < MAX_SP):
					world.surv.inv[item(kd)] -= 1; world.surv.changed.emit()
					an.append(kd); st["an"] = an
					world.toast("%s lebt jetzt im Gehege. Füttere es, dann gibt es %s." % [KIND[kd]["nm"],
						world.surv.NM.get(KIND[kd]["prod"], "nichts – reite es (Pferd: Taste H)") if KIND[kd]["prod"] != "" else "keinen Ertrag, aber du kannst es reiten (H)"])
					_sync(p, _key(p))
					return
		"feed":
			var n := 0
			for f in FEED:
				while world.surv.count(f) > 0 and int(st.get("feed", 0)) < 10:
					world.surv.inv[f] -= 1; st["feed"] = int(st.get("feed", 0)) + 1; n += 1
			world.surv.changed.emit()
			world.toast("%d Futter in den Trog gelegt." % n)

## Reittier aus einem Gehege holen: Art oder "" (keins da)
func take_horse() -> String:
	for p in _pens():
		var an: Array = p["store"].get("an", [])
		for i in an.size():
			if not an[i] in REITTIER: continue
			var art: String = an[i]
			an.remove_at(i)
			var tt: Array = p["store"].get("t", [])
			if i < tt.size(): tt.remove_at(i)
			_sync(p, _key(p))
			return art
	return ""

func return_horse() -> bool:
	for p in _pens():
		var an: Array = p["store"].get("an", [])
		if an.size() < MAX_AN:
			an.append("pferd"); p["store"]["an"] = an; _sync(p, _key(p)); return true
	return false

# ---------- Darstellung: Tiere laufen im Gehege umher ----------
func _sync(p: Dictionary, k: String) -> void:
	var an: Array = p["store"].get("an", [])
	var list: Array = vis.get(k, [])
	var kinds := list.map(func(n): return n.get_meta("kind"))
	if kinds == an: return
	for n in list: n.queue_free()
	list = []
	for i in an.size():
		var kd: Dictionary = KIND[an[i]]
		var holder := Node3D.new(); holder.set_meta("kind", an[i]); add_child(holder)
		var m: Node3D = (load(kd["model"]) as PackedScene).instantiate()
		var stray := m.find_child("Cylinder", true, false) if String(kd["model"]).ends_with("Chicken.glb") else null   # weißer Hilfszylinder im Huhn-Modell
		if stray: stray.free()
		m.scale = Vector3.ONE * float(kd["scale"]); holder.add_child(m)
		if kd.has("tint"): world.creatures._tint(m, kd["tint"])
		var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
		holder.set_meta("ap", ap)
		holder.set_meta("pen", p)
		var sec: Array = _section(p, an[i])
		var off := Vector3(randf_range(sec[0], sec[1]), 0, randf_range(sec[2], sec[3]))
		holder.set_meta("off", off); holder.set_meta("goal", off); holder.set_meta("wait", randf_range(1.0, 5.0))
		_place(holder)
		if ap and ap.has_animation(kd["idle"]): ap.play(kd["idle"])
		if world.animlod and ap: world.animlod.register(ap, holder)
		list.append(holder)
	vis[k] = list

func _place(n: Node3D) -> void:
	var p: Dictionary = n.get_meta("pen")
	var wp: Vector3 = p["pos"] + (n.get_meta("off") as Vector3).rotated(Vector3.UP, float(p["rot"]))
	wp.y = world.h(wp.x, wp.z)
	n.global_position = wp

func _animate(dt: float) -> void:
	if world.player == null: return
	var pp: Vector3 = world.player.global_position
	for k in vis:
		for n in vis[k]:
			var p: Dictionary = n.get_meta("pen")
			if (p["pos"] as Vector3).distance_to(pp) > 70.0: continue
			var kd: Dictionary = KIND[n.get_meta("kind")]
			var ap: AnimationPlayer = n.get_meta("ap")
			var w: float = n.get_meta("wait")
			if w > 0.0:
				n.set_meta("wait", w - dt)
				if w - dt <= 0.0:
					var sec: Array = _section(p, n.get_meta("kind"))
					n.set_meta("goal", Vector3(randf_range(sec[0], sec[1]), 0, randf_range(sec[2], sec[3])))
					if ap and ap.has_animation(kd["walk"]): ap.play(kd["walk"])
				continue
			var off: Vector3 = n.get_meta("off"); var goal: Vector3 = n.get_meta("goal")
			var d := goal - off
			if d.length() < 0.1:
				n.set_meta("wait", randf_range(3.0, 9.0))
				if ap and ap.has_animation(kd["idle"]): ap.play(kd["idle"])
				continue
			off += d.normalized() * minf(d.length(), 0.6 * dt)
			n.set_meta("off", off)
			n.rotation.y = atan2(d.x, d.z) + float(p["rot"])
			_place(n)


# ---------------- Gehege-Menü (Web: Tier kaufen / verkaufen / herausführen / schlachten / Hirte) ----------------
func _meat(kd: String) -> int: return {"huhn": 1, "pute": 2, "schaf": 3, "kuh": 5, "pferd": 4, "kamel": 5}.get(kd, 1)

func menu(p: Dictionary) -> void:
	var ui = world.ui; var st: Dictionary = p["store"]; var an: Array = st.get("an", [])
	var body: VBoxContainer = ui.window("Gehege · %d/%d Tiere" % [an.size(), MAX_AN], "_farm", 720.0, text(p).replace("E  ", ""))
	var row := func(t: String, d: String, c: Dictionary, ok: bool, f: Callable): body.add_child(ui.card_row("_farm", t, d, c, "Wählen", ok, f))
	var act := action(p)
	if act != "": row.call(text(p).split("  ·  ")[0].replace("E  ", ""), "", {}, true, func(): use(p); ui.close_window())
	body.add_child(ui._section("Tier kaufen", "%d Münzen dabei" % world.surv.count("coin")))
	for kd in KIND:
		if kd == "kamel": continue
		var pr: int = KIND[kd]["price"]
		var nw: bool = kd != "pute" or world.research == null or world.research.has("nw")   # Truthahn erst nach „Seeweg in die Neue Welt“
		var ok: bool = nw and an.size() < MAX_AN and (kd in an or species(an).size() < MAX_SP) and world.surv.count("coin") >= pr
		row.call("%s – %d Münzen%s" % [KIND[kd]["nm"], pr, "" if nw else " 🔒"], "kommt direkt ins Gehege" if nw else "Truthähne stammen aus Amerika – erst nach der Forschung „Seeweg in die Neue Welt“", {"coin": pr}, ok, func():
			world.surv.inv["coin"] -= pr; world.surv.changed.emit(); an.append(kd); st["an"] = an; _sync(p, _key(p))
			world.toast("%s gekauft – es lebt jetzt im Gehege." % KIND[kd]["nm"]); ui.close_window(); menu(p))
	if not an.is_empty():
		body.add_child(ui._section("Deine Tiere", "verkaufen, herausführen oder schlachten"))
		for kd in species(an):
			var n: int = an.count(kd); var sp: int = int(KIND[kd]["price"] * 0.6)
			var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 8); body.add_child(h)
			h.add_child(ui.lbl("%s (%d×)" % [KIND[kd]["nm"], n], 16))
			for a in [["Verkaufen (%d Münzen)" % sp, "sell"], ["Herausführen", "out"], ["Schlachten (%d Fleisch)" % _meat(kd), "kill"]]:
				var b := Button.new(); b.text = a[0]; b.custom_minimum_size = Vector2(0, 44); var mode: String = a[1]
				b.pressed.connect(func():
					an.erase(kd); st["an"] = an
					match mode:
						"sell": world.surv.add("coin", sp)
						"out": world.surv.add(item(kd), 1)
						"kill": world.surv.add("meat", _meat(kd)); if kd in ["schaf", "kuh", "pferd", "kamel"]: world.surv.add("hide", 1)
					world.surv.changed.emit(); _sync(p, _key(p)); ui.close_window(); menu(p))
				h.add_child(b)
	var hb := bool(st.get("hirt", false))
	row.call(("✔ " if hb else "") + "Hirte schlachtet Überzählige", "An: von jeder Art bleiben 3 Tiere, der Rest wird zu Fleisch fürs Lager", {}, true, func():
		st["hirt"] = not hb; world.toast("Hirte: " + ("an" if not hb else "aus")); ui.close_window(); menu(p))
