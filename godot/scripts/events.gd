extends Node3D
## Weltereignisse und Fundorte (3.11): Meteor, Blutmond, Turnier, Flüchtlinge, Schatzkarten,
## Ausgrabungen + Museum, Schiffswracks. Gespeichert unter world.save_state()["ev"].

## Fundstücke fürs Museum: [Name, Zeit, Wissen] – das Spiel soll nebenbei etwas beibringen
const RELICS := {
	"faustkeil": ["Faustkeil", "Altsteinzeit", "Faustkeile gehören zu den ältesten Werkzeugen der Menschheit – die ersten sind rund 1,7 Millionen Jahre alt. Sie wurden aus Feuerstein geschlagen."],
	"mammut": ["Mammut-Stoßzahn", "Eiszeit", "Wollhaarmammuts lebten in der Eiszeit auch in Mitteleuropa. Die letzten überlebten auf einer Insel im Nordpolarmeer bis vor etwa 4000 Jahren."],
	"pfeil": ["Feuerstein-Pfeilspitze", "Mittelsteinzeit", "Pfeil und Bogen gibt es seit über 10 000 Jahren. Ötzi, der Mann aus dem Eis, trug vor 5300 Jahren Bogen und Pfeile bei sich."],
	"ammonit": ["Versteinerter Ammonit", "Erdmittelalter", "Ammoniten waren Tintenfisch-Verwandte mit Spiralschale. Sie starben vor 66 Millionen Jahren zusammen mit den Dinosauriern aus."],
	"gefaess": ["Bandkeramik-Gefäß", "Jungsteinzeit", "Mit dem Ackerbau wurden die Menschen sesshaft. Die ersten Bauern Mitteleuropas verzierten ihre Tontöpfe vor rund 7500 Jahren mit Bändern – daher der Name."],
	"beil": ["Bronzebeil", "Bronzezeit", "Bronze ist eine Mischung aus Kupfer und etwas Zinn. Sie ist härter als reines Kupfer – in Mitteleuropa begann die Bronzezeit vor gut 4000 Jahren."],
	"scheibe": ["Bronzene Sternenscheibe", "Bronzezeit", "Die Himmelsscheibe von Nebra ist etwa 3600 Jahre alt. Sie zeigt Sonne, Mond und Sterne und gilt als älteste bekannte konkrete Darstellung des Himmels."],
	"bernstein": ["Bernsteinkette", "Bronzezeit", "Bernstein ist versteinertes Baumharz. Über weite Handelswege wurde er von der Ostsee bis ans Mittelmeer getauscht."],
	"amphore": ["Römische Amphore", "Römerzeit", "In Amphoren transportierten die Römer Wein, Olivenöl und Fischsoße. Die spitze Unterseite ließ sich gut in Sand oder Gestelle stecken."],
	"rune": ["Runenstein", "Wikingerzeit", "Runen waren die Schrift der Germanen. Das jüngere Runenalphabet der Wikinger hatte nur 16 Zeichen."],
	"siegel": ["Wachssiegel", "Mittelalter", "Im Mittelalter konnten nur wenige schreiben. Ein Siegel aus Wachs bestätigte eine Urkunde – so wie heute eine Unterschrift."],
	"meteorit": ["Meteorit", "aus dem All", "Die meisten Meteoriten sind Gestein. Eisenmeteoriten bestehen vor allem aus Eisen und Nickel und waren früher wertvoller als Gold."],
}
const DIG_RELICS := ["faustkeil", "mammut", "pfeil", "ammonit", "gefaess", "beil", "scheibe", "bernstein", "amphore", "rune", "siegel"]

var world
var found := {}            # Fundstück → 1 gefunden, 2 im Museum
var digs: Array = []       # {p, done, seen}
var wrecks: Array = []     # {p, ry, looted, seen, node, crates, cut, age, gone, obs}
# Wracks (Variante C): Truhe je Spieler einmal, Treibgut-Kisten für alle (füllen sich nach Stürmen),
# nach Gewittern strandet ein neues Wrack, alte verrotten nach WRECK_DAYS Tagen, mit Axt/Hammer abbauen.
const WRECK_DAYS := 14
const WRECK_MAX := 6
const WRECK_CUTS := 5
var _wx_last := 0
# Todesbeutel: je nach Schwierigkeit fallen Sachen am Todesort in einen Beutel (BAG_TIME Sekunden, auf der Karte)
const BAG_TIME := 1200.0
var bags: Array = []        # {p, inv, tools, t, node}
var _tod_last := 0.0
var treasures: Array = []  # [x, z] – offene Schatzkarten
var meteor := {}           # {p, ore, smoke, node}
var blood := false
var tourney := {}          # {p, nm, left, node, mode, score, t}
var _t := {"met": 1500.0, "tour": 2400.0, "ref": 900.0, "fair": 3000.0}
var fair := {}             # {p, nm, left, node, npcs, wheel, puck}
var fair_spots := {}       # Art → Weltposition (Händler, Glücksrad, Hau den Lukas)
var _lance: Node3D
var _was_day := true
var _blood_wave := 0.0
var _duel = null
var _targets: Array = []
var _museum_dirty := true
var _mt := 0.0

func setup(w) -> void:
	world = w
	_gen_sites()

# ---------------- Fundorte erzeugen (fest je Welt) ----------------
func _gen_sites() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = int(world.world_seed) * 977 + 31
	var half: float = world.SIZE * 0.5 - 20.0
	var n_dig := int(8 * clampf(world.area_f() / 2.5, 1.0, 3.0))
	var tries := 0
	while digs.size() < n_dig and tries < 2000:
		tries += 1
		var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		if not _free(p, 30.0): continue
		p.y = world.h(p.x, p.z)
		if p.y < world.WATER_H + 0.6: continue
		digs.append({"p": p, "done": false, "seen": false})
	# Wracks: flaches Ufer, landseitig trocken, seeseitig tief
	for k in 3:
		var w := _wreck_site(rng)
		if w.is_empty(): break
		wrecks.append(w)
	for wr in wrecks: wr["node"] = _wreck_model(wr)

## freier Uferplatz für ein Wrack (Bug zeigt zum Wasser); leer, wenn keiner gefunden
func _wreck_site(rng: RandomNumberGenerator) -> Dictionary:
	var half: float = world.SIZE * 0.5 - 20.0
	for tries in 6000:
		var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		var y: float = world.h(p.x, p.z)
		if y < world.WATER_H - 0.7 or y > world.WATER_H + 0.1: continue
		var best := -1.0; var dir := Vector3.ZERO
		for a in 12:
			var dv := Vector3(cos(a * TAU / 12.0), 0, sin(a * TAU / 12.0))
			var dd: float = world.WATER_H - world.h(p.x + dv.x * 6.0, p.z + dv.z * 6.0)
			if dd > best: best = dd; dir = dv
		if best < 1.0 or not _free(p, 50.0): continue
		var ok := true
		for wr in wrecks:
			if not wr.get("gone", false) and (wr["p"] as Vector3).distance_to(p) < 90.0: ok = false
		if not ok: continue
		p.y = y
		return {"p": p, "ry": atan2(dir.x, dir.z) + 0.6, "looted": false, "seen": false, "node": null, "crates": 2, "cut": 0, "age": 0.0, "gone": false}
	return {}

func _free(p: Vector3, r: float) -> bool:
	if p.distance_to(world.HUT_POS) < 45.0: return false
	if world.realm:
		for pl in world.realm.places:
			if (pl["pos"] as Vector3).distance_to(p) < r + 25.0: return false
	if world.creatures:
		for c in world.creatures.camps:
			if (c["pos"] as Vector3).distance_to(p) < r: return false
	if world.caves:
		for cv in world.caves.caves:
			if (cv["door"] as Vector3).distance_to(p) < 20.0: return false
	return true

# ---------------- Modelle ----------------
static func _m(c: Color, rough := 0.85, emis := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough
	if emis > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = emis
	return m

static func _bx(par: Node3D, sz: Vector3, m: Material, p: Vector3, r := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = sz; mi.mesh = b; mi.material_override = m
	mi.position = p; mi.rotation = r; par.add_child(mi); return mi

func _wreck_model(wr: Dictionary) -> Node3D:
	var N := load("res://scripts/norse.gd")
	var n := Node3D.new(); n.name = "Wrack"; add_child(n)
	var p: Vector3 = wr["p"]
	var rng := RandomNumberGenerator.new(); rng.seed = int(p.x * 13.0 + p.z * 7.0)
	# Lage am Hang: Heck (−z) liegt auf dem Strand, Bruchstelle (+z) im Wasser; Neigung folgt dem Ufer
	var fz := Vector3(sin(float(wr["ry"])), 0, cos(float(wr["ry"])))
	var hb: float = maxf(world.h(p.x - fz.x * 4.5, p.z - fz.z * 4.5), world.WATER_H - 0.4)
	var hf: float = maxf(world.h(p.x + fz.x * 3.0, p.z + fz.z * 3.0), world.WATER_H - 0.6)
	n.position = Vector3(p.x, (hb + hf) * 0.5 - 0.3, p.z); n.rotation = Vector3(atan2(hb - hf, 7.5), float(wr["ry"]), 0.3)   # auf der Seite, etwas im Sand
	n.scale = Vector3.ONE * 1.35   # Handelsschiff, kein Ruderboot
	# Rumpf wie das Langschiff, aber hinten abgebrochen und mit eingeschlagenen Planken
	var L := 11.0; var NS := 18; var NG := 7; var cut_i := 13
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	for i in NS + 1:
		var t := float(i) / NS; var z := lerpf(-L / 2, L / 2, t); var sv := sin(PI * t)
		var w := 1.55 * pow(sv, 0.55); var dep := 1.05 * pow(sv, 0.35) + 0.05; var top := 0.9 + 0.9 * pow(absf(2.0 * t - 1.0), 5.0)
		var row := []
		for j in NG + 1:
			var a := lerpf(-PI / 2, PI / 2, float(j) / NG)
			row.append([Vector3(w * sin(a), top - dep * cos(a), z), Vector2(t * 3.0, float(j) / NG)])
		pts.append(row)
	var holes := {}
	for k in 7: holes[Vector2i(rng.randi_range(3, cut_i - 1), rng.randi_range(4, NG - 1))] = true
	for i in cut_i:
		for j in NG:
			if holes.has(Vector2i(i, j)): continue
			if i == cut_i - 1 and j >= NG - 2 - (j % 2): continue   # gezackte Bruchkante
			var q := [pts[i][j], pts[i + 1][j], pts[i + 1][j + 1], pts[i][j + 1]]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_uv(q[idx][1]); st.add_vertex(q[idx][0])
	st.generate_normals()
	var hull := MeshInstance3D.new(); hull.mesh = st.commit(); hull.material_override = N.mat("hull"); n.add_child(hull)
	# Spanten ragen aus dem abgebrochenen Teil
	for i in [cut_i - 1, cut_i + 1, cut_i + 3]:
		var t := float(i) / NS; var z := lerpf(-L / 2, L / 2, t); var sv := sin(PI * t)
		var w := 1.55 * pow(sv, 0.55)
		for sgn in [-1.0, 1.0]:
			if i > cut_i and sgn > 0: continue
			n.add_child(N._box(Vector3(0.14, 1.5, 0.16), "dark", Vector3(sgn * w * 0.75, 0.55, z), Vector3(0, 0, sgn * 0.5)))
	n.add_child(N._box(Vector3(2.0, 0.08, 6.0), "dark", Vector3(0, 0.45, -1.5)))   # Deck
	n.add_child(N._box(Vector3(0.22, 1.9, 0.24), "dark", Vector3(0, 1.7, -L / 2 - 0.1), Vector3(-0.5, 0, 0)))   # Steven
	# Mast: Stumpf und abgebrochener Rest im Sand, zerrissenes Segel daran
	n.add_child(N._cyl(0.12, 1.4, "dark", Vector3(0, 1.1, -0.3)))
	var mast: MeshInstance3D = N._cyl(0.1, 5.5, "dark", Vector3(2.6, 0.2, 1.8), Vector3(1.45, 0.6, 0.0)); n.add_child(mast)
	var sm := SurfaceTool.new(); sm.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sw := 14; var sh := 9; var srng := RandomNumberGenerator.new(); srng.seed = 41
	var tear := func(xx: int, yy: int) -> bool:   # ausgefranste Risse: Lücken vom unteren Rand und ein Loch
		return (yy >= sh - 1 - int(abs(sin(xx * 1.7)) * 3.0)) or Vector2(xx - 9, yy - 4).length() < 1.6
	for yy in sh:
		for xx in sw:
			if tear.call(xx, yy) or srng.randf() < 0.04: continue
			var c := [Vector2(xx, yy), Vector2(xx + 1, yy), Vector2(xx + 1, yy + 1), Vector2(xx, yy + 1)]
			for idx in [0, 1, 2, 0, 2, 3]:
				var v: Vector2 = c[idx]
				var dirt: float = clampf(v.y / sh, 0.0, 1.0)
				sm.set_color(Color(1.0, 1.0, 1.0).lerp(Color(0.62, 0.55, 0.45), dirt * 0.8))   # unten nass und schmutzig
				sm.set_uv(Vector2(v.x / sw, v.y / sh) * 2.0)
				# Falten: lange Wellen quer, kleine Knitter
				sm.add_vertex(Vector3(v.x * 0.26, -v.y * 0.24 + sin(v.x * 0.55) * 0.12, sin(v.x * 0.45 + v.y * 0.3) * 0.32 + sin(v.x * 1.9) * 0.05 + v.y * v.y * 0.012))
	sm.generate_normals()
	var lin := StandardMaterial3D.new(); lin.albedo_texture = load("res://assets/village/T_Plaster_BaseColor.png")   # gemaltes Leinen
	lin.albedo_color = Color(0.92, 0.86, 0.74); lin.vertex_color_use_as_albedo = true; lin.roughness = 1.0; lin.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sail := MeshInstance3D.new(); sail.mesh = sm.commit(); sail.material_override = lin
	sail.position = Vector3(1.3, 0.9, 0.6); sail.rotation = Vector3(-1.2, 0.5, 0.25); n.add_child(sail)
	# Truhe im Rumpf (je Spieler einmal), Treibgut-Kisten am Strand (für alle, füllen sich nach Stürmen)
	var P := load("res://scripts/pieces.gd")
	var ch: Node3D = P.chest(); ch.position = Vector3(0.1, 0.55, -2.2); ch.rotation.z = -0.3; ch.name = "Truhe"; n.add_child(ch)
	_wreck_crates(wr, n)
	# lose Planken und Fässer auf dem Sand / im Wasser
	for i in 5:
		var a := rng.randf() * TAU; var r := rng.randf_range(4.0, 7.0)
		var pl: MeshInstance3D = N._box(Vector3(0.28, 0.06, rng.randf_range(1.2, 2.4)), "wood", Vector3.ZERO, Vector3(0, rng.randf() * TAU, 0))
		add_child(pl); var q: Vector3 = p + Vector3(cos(a) * r, 0, sin(a) * r)
		pl.global_position = Vector3(q.x, maxf(world.h(q.x, q.z), world.WATER_H - 0.03) + 0.03, q.z); pl.reparent(n)
	for i in 2:
		var bar: Node3D = P.fit("res://assets/props/Barrel.gltf", 0.7, 0.7); add_child(bar)
		var a := rng.randf() * TAU; var q: Vector3 = p + Vector3(cos(a) * 5.5, 0, sin(a) * 5.5)
		bar.global_position = Vector3(q.x, maxf(world.h(q.x, q.z), world.WATER_H - 0.35) + 0.3, q.z); bar.rotation = Vector3(1.5, a, 0); bar.reparent(n)
	world.add_obstacle(p, 2.4); wr["obs"] = world.obstacles.back()
	return n

## Treibgut-Kisten neben dem Wrack (so viele wie noch übrig)
func _wreck_crates(wr: Dictionary, n: Node3D) -> void:
	for c in n.get_children(): if String(c.name).begins_with("Kiste"): c.queue_free()
	var P := load("res://scripts/pieces.gd")
	var p: Vector3 = wr["p"]
	for i in int(wr.get("crates", 0)):
		var cr: Node3D = P.fit("res://assets/props/Crate_Wooden.gltf", 0.8, 0.8); cr.name = "Kiste%d" % i; add_child(cr)
		var a := float(wr["ry"]) + 1.9 + i * 0.9; var q: Vector3 = p + Vector3(sin(a) * 4.2, 0, cos(a) * 4.2)
		cr.global_position = Vector3(q.x, world.h(q.x, q.z) - 0.05, q.z); cr.rotation = Vector3(0, a, 0.08 * (i * 2 - 1)); cr.reparent(n)

## Kleiner Erdhügel mit Steinkreis und herausragenden Knochen/Scherben
func _dig_model(d: Dictionary) -> Node3D:
	var n := Node3D.new(); n.name = "Fundstelle"; add_child(n); n.position = d["p"]
	world.clear_area(d["p"], 3.0); world.clear_veg_rect(d["p"], 0.0, 3.5, 3.5); world.no_grass(d["p"], Vector2(2.5, 2.5))
	var earth := _m(Color(0.36, 0.26, 0.17), 1.0)
	var mound := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 1.1; sp.height = 0.7; mound.mesh = sp
	mound.material_override = earth; mound.position.y = -0.05; mound.scale = Vector3(1.0, 1.0, 0.8); n.add_child(mound)
	var st := _m(Color(0.55, 0.53, 0.5), 0.9)
	for i in 7:
		var a := i * TAU / 7.0
		_bx(n, Vector3(0.28, 0.22, 0.22), st, Vector3(cos(a) * 1.45, 0.05, sin(a) * 1.25), Vector3(0, a, 0.3))
	var bone := _m(Color(0.88, 0.84, 0.74), 0.7)
	_bx(n, Vector3(0.08, 0.08, 0.55), bone, Vector3(0.2, 0.32, 0.1), Vector3(0.7, 0.4, 0))
	_bx(n, Vector3(0.2, 0.04, 0.14), _m(Color(0.6, 0.32, 0.2)), Vector3(-0.3, 0.3, -0.2), Vector3(0.3, 0.9, 0.2))
	var stick := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.025; cm.bottom_radius = 0.025; cm.height = 1.2
	stick.mesh = cm; stick.material_override = _m(Color(0.5, 0.36, 0.22)); stick.position = Vector3(1.0, 0.5, 0.7); n.add_child(stick)
	var flag := MeshInstance3D.new(); var fq := QuadMesh.new(); fq.size = Vector2(0.3, 0.2); flag.mesh = fq
	var fm := _m(Color(0.85, 0.2, 0.15)); fm.cull_mode = BaseMaterial3D.CULL_DISABLED; flag.material_override = fm
	flag.position = Vector3(1.15, 1.0, 0.7); n.add_child(flag)
	return n

# ---------------- Laufzeit ----------------
func _process(dt: float) -> void:
	if world.player == null or world.player_dead: return
	var pp: Vector3 = world.player.global_position
	_mt += dt
	if _mt > 0.5:
		_mt = 0.0
		for d in digs:   # Fundstellen erst zeigen, wenn man in der Nähe war (sie bleiben dann auf der Karte)
			if not d["done"] and not d.has("node") and (d["p"] as Vector3).distance_to(pp) < 90.0: d["node"] = _dig_model(d)
			if not d["seen"] and (d["p"] as Vector3).distance_to(pp) < 30.0:
				d["seen"] = true; world.toast("Eine alte Fundstelle! Mit dem Spaten kannst du hier graben.")
		for wr in wrecks:
			if wr.get("gone", false): continue
			if not wr["seen"] and (wr["p"] as Vector3).distance_to(pp) < 40.0:
				wr["seen"] = true; world.toast("Ein Schiffswrack am Ufer! Vielleicht ist die Truhe noch da.")
		if world.weather:
			var ws: int = world.weather.state
			if _wx_last == 3 and ws != 3: _after_storm()
			_wx_last = ws
		if world.tod < _tod_last - 0.5:   # neuer Tag: Wracks altern, sehr alte verrotten (nicht vor den Augen des Spielers)
			for wr in wrecks:
				if wr.get("gone", false): continue
				wr["age"] = float(wr.get("age", 0.0)) + 1.0
				if wr["age"] > WRECK_DAYS and (wr["p"] as Vector3).distance_to(pp) > 80.0: _wreck_gone(wr)
		_tod_last = world.tod
	for k in _t: _t[k] -= dt
	for i in range(bags.size() - 1, -1, -1):   # Beutel verrotten nach BAG_TIME
		bags[i]["t"] = float(bags[i]["t"]) - dt
		if bags[i]["t"] <= 0.0:
			if bags[i]["node"] and is_instance_valid(bags[i]["node"]): (bags[i]["node"] as Node3D).queue_free()
			bags.remove_at(i); world.toast(tr("Dein Beutel am Todesort ist verloren."))
	# Meteor: alle 30–50 Min Spielzeit, nachts besonders schön
	if _t["met"] <= 0.0:
		_t["met"] = randf_range(1800.0, 3000.0)
		if meteor.is_empty(): _meteor_start()
	if not meteor.is_empty():
		meteor["smoke"] = float(meteor["smoke"]) - dt
		if float(meteor["smoke"]) <= 0.0 and meteor.has("fx") and is_instance_valid(meteor["fx"]): (meteor["fx"] as GPUParticles3D).emitting = false
	# Turnier: alle 40–60 Min, solange du eine Burg oder ein befreundetes Dorf hast
	if _t["tour"] <= 0.0:
		_t["tour"] = randf_range(2400.0, 3600.0)
		if tourney.is_empty(): _tourney_start()
	if not tourney.is_empty(): _tourney_tick(dt)
	# Jahrmarkt: alle 50–70 Min bei einem Dorf, das dir nicht feindlich ist
	if _t["fair"] <= 0.0:
		_t["fair"] = randf_range(3000.0, 4200.0)
		if fair.is_empty(): _fair_start()
	if not fair.is_empty():
		fair["left"] = float(fair["left"]) - dt
		if float(fair["left"]) <= 0.0: _fair_close()
	# Flüchtlinge: alle 25–40 Min, wenn deine Siedlung ein Lagerfeuer hat
	if _t["ref"] <= 0.0:
		_t["ref"] = randf_range(1500.0, 2400.0)
		_refugees()
	# Blutmond: jede 7. Nacht ab Nacht 6 (Friedlich: nie)
	var day: bool = world.is_day()
	if not day and _was_day:
		var n: int = world.creatures.day
		if n >= 6 and n % 7 == 6 and world.surv.dif() > 0: _blood_start()
	if day and not _was_day and blood: _blood_end()
	_was_day = day
	if blood: _blood_tick(dt)

# ---------------- Meteor ----------------
func _meteor_start(at := Vector3.INF) -> void:
	var p := at
	if p == Vector3.INF:
		for i in 30:
			p = world.creatures._rand_spot(70.0, 170.0, world.player.global_position)
			if p != Vector3.INF and _free(p, 20.0): break
			p = Vector3.INF
	if p == Vector3.INF: return
	meteor = {"p": p, "ore": 6, "smoke": 420.0}
	# Feuerball aus dem Himmel (2,4 s), dann Einschlag
	var ball := Node3D.new(); add_child(ball)
	var core := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 1.2; sp.height = 2.4; core.mesh = sp
	var cm := _m(Color(1.0, 0.65, 0.3), 0.5, 8.0); cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; core.material_override = cm; ball.add_child(core)
	var tail: Node3D = load("res://scripts/player.gd").flame(Vector3.ZERO, 14.0); ball.add_child(tail)
	var lt := OmniLight3D.new(); lt.light_color = Color(1.0, 0.6, 0.3); lt.light_energy = 6.0; lt.omni_range = 60.0; ball.add_child(lt)
	var from := p + Vector3(-160, 220, -90)
	ball.global_position = from
	var tw := create_tween(); tw.tween_property(ball, "global_position", p + Vector3(0, 0.5, 0), 2.4).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): ball.queue_free(); _impact())
	world.toast("Eine Sternschnuppe – nein, ein Meteor! Er stürzt irgendwo ins Tal …")

func _impact(quiet := false) -> void:
	var p: Vector3 = meteor["p"]
	world.clear_area(p, 6.0)
	var dist: float = p.distance_to(world.player.global_position)
	if not quiet:
		if world.weather: world.weather.flash = 0.9
		world.sound.play("cannon", p, 8.0, 0.5)
		get_tree().create_timer(clampf(dist / 340.0, 0.0, 1.5)).timeout.connect(func():
			var a := AudioStreamPlayer.new(); a.stream = load("res://assets/sound/thunder1.ogg"); a.volume_db = linear_to_db(maxf(world.sound.vol_sfx, 0.001)) - 2.0 * (dist / 60.0)
			add_child(a); a.play(); a.finished.connect(a.queue_free)
			world.player.shake(clampf(1.2 - dist / 200.0, 0.15, 0.8)))
	var n := Node3D.new(); n.name = "Meteor"; add_child(n); n.position = p
	world.clear_veg_rect(p, 0.0, 5.5, 5.5); world.no_grass(p, Vector2(5.0, 5.0))
	# Krater: dunkler Ring, aufgeworfene Brocken, glühender Stein in der Mitte
	var crater := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 4.6; cy.bottom_radius = 3.4; cy.height = 0.3; cy.radial_segments = 20
	crater.mesh = cy; crater.material_override = _m(Color(0.12, 0.1, 0.09), 1.0); crater.position.y = -0.1; n.add_child(crater)
	var rk := _m(Color(0.3, 0.27, 0.25), 0.9)
	for i in 14:
		var a := i * TAU / 14.0 + randf() * 0.3
		_bx(n, Vector3(randf_range(0.4, 0.9), randf_range(0.3, 0.6), randf_range(0.4, 0.8)), rk, Vector3(cos(a) * 4.8, 0.15, sin(a) * 4.8), Vector3(randf(), a, randf()))
	var stone := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.9; sm.height = 1.5; stone.mesh = sm
	stone.material_override = _m(Color(0.16, 0.15, 0.2), 0.6); stone.position.y = 0.35; stone.scale = Vector3(1.2, 0.9, 1.0); n.add_child(stone)
	for i in 6:   # leuchtende Adern aus Sternenerz
		var a := i * TAU / 6.0
		_bx(n, Vector3(0.1, 0.5, 0.06), _m(Color(0.35, 0.7, 1.0), 0.3, 5.0), Vector3(cos(a) * 0.75, 0.45, sin(a) * 0.6), Vector3(0.3, a, 0.4))
	var glow := OmniLight3D.new(); glow.light_color = Color(0.4, 0.7, 1.0); glow.light_energy = 2.0; glow.omni_range = 9.0; glow.position.y = 1.2; n.add_child(glow)
	meteor["fx"] = _smoke_column(n)
	meteor["node"] = n
	world.add_obstacle(p, 1.3)
	if quiet: (meteor["fx"] as GPUParticles3D).emitting = false; return
	world.toast("Der Meteor ist eingeschlagen – die Rauchsäule siehst du von weitem. Mit der Spitzhacke kommst du an das Sternenerz.")

## Hohe Rauchsäule, die man über das ganze Tal sieht
func _smoke_column(par: Node3D) -> GPUParticles3D:
	var f := GPUParticles3D.new(); f.amount = 60; f.lifetime = 9.0; f.local_coords = false
	f.visibility_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 70, 40))
	var pm := ParticleProcessMaterial.new(); pm.direction = Vector3.UP; pm.spread = 8.0
	pm.initial_velocity_min = 4.0; pm.initial_velocity_max = 6.0; pm.gravity = Vector3(0.6, 0.3, 0.2)
	pm.scale_min = 1.0; pm.scale_max = 1.6
	var sc := Curve.new(); sc.add_point(Vector2(0, 0.4)); sc.add_point(Vector2(1, 2.2)); var ct := CurveTexture.new(); ct.curve = sc; pm.scale_curve = ct
	var gr := Gradient.new(); gr.set_color(0, Color(0.25, 0.22, 0.2, 0.8)); gr.set_color(1, Color(0.5, 0.48, 0.46, 0.0))
	var gt := GradientTexture1D.new(); gt.gradient = gr; pm.color_ramp = gt
	f.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(4.5, 4.5)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.vertex_color_use_as_albedo = true
	var rt := GradientTexture2D.new(); rt.fill = GradientTexture2D.FILL_RADIAL; rt.fill_from = Vector2(0.5, 0.5); rt.fill_to = Vector2(0.5, 0.0)
	var rg := Gradient.new(); rg.set_color(0, Color(1, 1, 1, 1)); rg.set_color(1, Color(1, 1, 1, 0)); rt.gradient = rg
	m.albedo_texture = rt; q.material = m; f.draw_pass_1 = q
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.position.y = 1.0; par.add_child(f)
	return f

func _mine_meteor() -> void:
	if not world.surv.auto_tool("pick"): return world.toast("Ohne Spitzhacke geht das nicht. Stell eine her (Tab).")
	world.player.start_attack()
	world.sound.play("metal", meteor["p"], 0.0, 0.8)
	world._chips(meteor["p"] + Vector3(0, 0.8, 0), world.player.global_position, 10, Color(0.4, 0.7, 1.0))
	world.surv.wear("pick")
	world.surv.add("star", 1)
	meteor["ore"] = int(meteor["ore"]) - 1
	if int(meteor["ore"]) == 3 and not found.has("meteorit"): _relic("meteorit")
	if int(meteor["ore"]) <= 0:
		world.toast("Der Meteor ist abgebaut. Sternenerz: Händler zahlen gut – oder schmiede an der Werkbank eine Sternenklinge.")
		var n = meteor.get("node")
		if n and is_instance_valid(n):
			for c in n.get_children():
				if c is OmniLight3D: c.queue_free()
		meteor["done"] = true

# ---------------- Blutmond ----------------
func _blood_start() -> void:
	blood = true; _blood_wave = 8.0
	world.ui.banner("Blutmond!", "Untote und Wölfe ziehen heute Nacht gegen deine Siedlung.", "_bloodmoon", Color(0.95, 0.3, 0.25))

func _blood_end() -> void:
	blood = false
	world.realm.fame += 5
	world.ui.banner("Der Blutmond ist vorbei", "Du hast die Nacht überstanden. +5 Ruhm", "_sun")

func _blood_tick(dt: float) -> void:
	_blood_wave -= dt
	if _blood_wave > 0.0: return
	_blood_wave = randf_range(35.0, 55.0)
	var base: Vector3 = world.settlers.base()
	var p: Vector3 = world.creatures._rand_spot(45.0, 65.0, base)
	if p == Vector3.INF: return
	for i in 3:
		var w = world.creatures.spawn("wolf", p + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))
		w.raid = true; w.aggro = true
	for i in 2 + world.surv.dif():
		var u = world.creatures.spawn("untoter", p + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)))
		u.raid = true

## Licht: roter Mond, rötlicher Nebel (nach Tageszeit und Wetter, aus main._apply_tod)
func apply(env: Environment) -> void:
	var night: float = clampf(1.0 - world.sun.light_energy / 1.2, 0.0, 1.0)
	if blood:
		world.moon.light_color = Color(1.0, 0.25, 0.18)
		env.fog_light_color = env.fog_light_color.lerp(Color(0.45, 0.07, 0.05), 0.6 * night)
		env.ambient_light_color = env.ambient_light_color.lerp(Color(0.55, 0.18, 0.15), 0.4 * night)
	else:
		world.moon.light_color = Color(0.55, 0.68, 1.0)

# ---------------- Flüchtlinge ----------------
func _refugees(force := false) -> void:
	if not force and not world.build.find_any(2): return
	var base: Vector3 = world.settlers.base()
	var p: Vector3 = world.creatures._rand_spot(14.0, 22.0, base)
	if p == Vector3.INF: return
	var from: String = "einem niedergebrannten Dorf"
	if world.realm and not world.realm.places.is_empty(): from = String(world.realm.places.pick_random()["nm"])
	var n := randi_range(2, 4)
	for i in n:
		var male := randf() < 0.5
		var nm: String = (world.settlers.NAMES_M if male else world.settlers.NAMES_F).pick_random()
		var s = world.settlers.spawn({"nm": nm, "male": male, "rec": false}, p + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)))
		s.set_meta("refugee", true)
	world.ui.banner("Flüchtlinge", tr("%d Menschen aus %s bitten um Aufnahme – sprich sie an (ohne Essen-Kosten).") % [n, tr(from)], "_person")

# ---------------- Turnier ----------------
func _tourney_start(force_at = null) -> void:
	var host = null
	if force_at == null:
		var cands: Array = world.realm.places.filter(func(q): return q["own"])
		if cands.is_empty(): cands = world.realm.places.filter(func(q): return q["t"] == "v" and int(q.get("rel", 50)) >= 50)
		if cands.is_empty(): return
		host = cands.pick_random()
	var c: Vector3 = force_at if force_at != null else host["pos"]
	var p := _meadow(c, force_at != null)
	if p == Vector3.INF: _t["tour"] = 300.0; return   # kein Platz gefunden: in 5 Min nochmal
	var ry := atan2(c.x - p.x, c.z - p.z)
	world.no_grass(p, Vector2(9.0, 12.0), ry)
	var nm: String = String(host["nm"]) if host else "deiner Siedlung"
	tourney = {"p": p, "nm": nm, "left": 1200.0, "node": _tourney_model(p, c), "mode": "", "score": 0, "t": 0.0, "won": 0}
	world.ui.banner("Turnier!", tr("Bei %s wird ein Turnier ausgetragen – Bogenschießen und Schwertkampf um Ruhm.") % tr(nm), "_target")

## Freie, ebene Wiese außerhalb der Mauern suchen (erst nah, dann weiter weg), einebnen und roden.
## So haben Turnier und Jahrmarkt immer Platz, egal wie voll das Dorf ist.
func _meadow(c: Vector3, forced: bool) -> Vector3:
	for i in 200:
		var a := randf() * TAU; var r := randf_range(32.0, 40.0 + i * 0.4)
		var q := c + Vector3(cos(a) * r, 0, sin(a) * r)
		if not (_flat(q, 12.0, 2.5) and world.walkable(q) and not world.in_lake(q, 12.0) and _free(q, 0.0 if forced else -20.0)): continue
		if not tourney.is_empty() and q.distance_to(tourney["p"]) < 35.0: continue
		if not fair.is_empty() and q.distance_to(fair["p"]) < 35.0: continue
		q.y = snappedf(world.h(q.x, q.z), 0.05)
		world.apply_pad([q.x, q.z, 13.0, q.y])   # bleibt danach als ebene Wiese
		world.clear_area(q, 17.0); world.clear_veg_rect(q, 0.0, 15.0, 15.0)
		return q
	return Vector3.INF

## Höhenunterschied im Kreis (Mitte + 2 Ringe) unter max_d? Nicht im Wasser.
func _flat(p: Vector3, r: float, max_d: float) -> bool:
	var lo := 1e9; var hi := -1e9
	for k in 25:
		var rr := r * (0.0 if k == 0 else (0.5 if k <= 12 else 1.0))
		var q := p + Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0)) * rr
		var y: float = world.h(q.x, q.z)
		if y < world.WATER_H + 0.4: return false
		lo = minf(lo, y); hi = maxf(hi, y)
	return hi - lo < max_d

func _tourney_model(p: Vector3, host: Vector3) -> Node3D:
	var n := Node3D.new(); n.name = "Turnierplatz"; add_child(n); n.position = p
	n.rotation.y = atan2(host.x - p.x, host.z - p.z)
	var P := load("res://scripts/pieces.gd")
	var Castle := load("res://scripts/castle.gd")
	var col: Color = world.realm.my_col()
	var sand := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(16, 22); sand.mesh = pl
	sand.material_override = _m(Color(0.62, 0.52, 0.36), 1.0); sand.position.y = 0.04; n.add_child(sand)
	var fence := _m(Color(0.45, 0.3, 0.18))
	for sx in [-8.0, 8.0]:   # Schranken an den Seiten
		for z in range(-10, 11, 4): _bx(n, Vector3(0.14, 1.0, 0.14), fence, Vector3(sx, 0.5, z))
		_bx(n, Vector3(0.1, 0.1, 21.0), fence, Vector3(sx, 0.9, 0)); _bx(n, Vector3(0.1, 0.1, 21.0), fence, Vector3(sx, 0.5, 0))
	# Tribüne mit Dach und Bannern
	var st := Node3D.new(); st.position = Vector3(-11.5, 0, 0); n.add_child(st)
	for i in 3: _bx(st, Vector3(2.0 - i * 0.6, 0.4, 8.0), fence, Vector3(0.3 * i, 0.2 + 0.4 * i, 0))
	for z in [-3.8, 3.8]: _bx(st, Vector3(0.18, 3.2, 0.18), fence, Vector3(-0.8, 1.6, z))
	var roof := _bx(st, Vector3(2.6, 0.1, 8.4), _m(col.darkened(0.2), 1.0), Vector3(0.1, 3.2, 0), Vector3(0, 0, 0.2))
	roof.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	for z in [-2.5, 0.0, 2.5]:
		var b: Node3D = Castle.banner(col, 0.9, 1.8); b.position = Vector3(1.4, 2.9, z); b.rotation.y = PI / 2; st.add_child(b)
	# Zelte der Teilnehmer
	for i in 2:
		var tent := MeshInstance3D.new(); var cn := CylinderMesh.new(); cn.top_radius = 0.05; cn.bottom_radius = 1.7; cn.height = 2.6; cn.radial_segments = 10
		tent.mesh = cn; tent.material_override = _m([Color(0.85, 0.82, 0.72), col.lightened(0.2)][i], 1.0); tent.position = Vector3(11.5, 1.3, -5.0 + i * 10.0); n.add_child(tent)
		var fl: Node3D = Castle.banner(col, 0.4, 0.7); fl.position = Vector3(11.5, 2.7, -5.0 + i * 10.0); n.add_child(fl)
	# Herold am Eingang (Ansprechpunkt) + Zielscheiben am Ende der Bahn
	var post: Node3D = Castle.banner(Color(0.85, 0.66, 0.25), 0.6, 1.2); post.position = Vector3(-6.5, 1.6, 10.5); n.add_child(post)
	_bx(n, Vector3(0.1, 2.6, 0.1), fence, Vector3(-6.5, 1.3, 10.5))
	tourney_herald = n.to_global(Vector3(-6.5, 0, 9.6))
	var lt: Node3D = P.torch(true); lt.position = Vector3(-5.6, 0, 10.5); n.add_child(lt)
	return n
var tourney_herald := Vector3.INF

func _tourney_tick(dt: float) -> void:
	tourney["left"] = float(tourney["left"]) - dt
	if tourney["mode"] == "bogen":
		tourney["t"] = float(tourney["t"]) - dt
		if float(tourney["t"]) <= 0.0: _bow_end()
	if tourney["mode"] == "lanze": _lance_tick(dt)
	if float(tourney["left"]) <= 0.0 and tourney["mode"] == "":
		_tourney_close()

func _tourney_close() -> void:
	var n = tourney.get("node")
	if n and is_instance_valid(n): n.queue_free()
	tourney = {}; tourney_herald = Vector3.INF
	for t in _targets:
		if is_instance_valid(t): world.creatures.remove(t)
	_targets.clear()

func herald_menu() -> void:
	var ui = world.ui
	var body: VBoxContainer = ui.window("Turnier", "_target", 760.0, tr("Ausrichter: %s · Startgeld je 10 Münzen") % tr(String(tourney["nm"])))
	var coins: int = world.surv.count("coin")
	var won: int = int(tourney["won"])
	body.add_child(ui.card_row("bow", "Bogenschießen", "60 Sekunden, drei Scheiben in 12, 16 und 20 m. Jeder Treffer zählt, weiter weg zählt doppelt. Pfeile bekommst du gestellt.",
		{}, "Antreten", coins >= 10 and world.surv.owns("bow") and won & 1 == 0, func(): ui.close_window(); _bow_start(), "Bogen nötig" if not world.surv.owns("bow") else ("gewonnen" if won & 1 else "")))
	body.add_child(ui.card_row("sword", "Schwertkampf", "Zweikampf gegen den Turnierritter – bis einer aufgibt. Niemand stirbt: wer fast besiegt ist, scheidet aus.",
		{}, "Antreten", coins >= 10 and won & 2 == 0, func(): ui.close_window(); _duel_start(), "gewonnen" if won & 2 else ""))
	var horse: bool = world.ride and world.ride.riding and world.ride.vehicle == "horse"
	body.add_child(ui.card_row("a_pferd", "Lanzenreiten", "Reite mit eingelegter Lanze die Bahn entlang und triff alle drei Quintanen – im Galopp, in 45 Sekunden.",
		{}, "Antreten", coins >= 10 and horse and won & 4 == 0, func(): ui.close_window(); _lance_start(), "gewonnen" if won & 4 else ("hoch zu Pferd herkommen" if not horse else "")))

# Bogenschießen
func _bow_start() -> void:
	world.surv.inv["coin"] -= 10; world.surv.add("arw", 12, false); world.surv.changed.emit()
	var n: Node3D = tourney["node"]
	for i in 3:
		var tp: Vector3 = n.to_global(Vector3(-4.0 + i * 3.0, 0, 9.6 - 12.0 - i * 4.0))   # 12, 16, 20 m vom Herold
		tp.y = world.h(tp.x, tp.z)
		var t = world.creatures.spawn("zielscheibe", tp)
		t.set_meta("ziel", 2 if i == 2 else 1); t.rotation.y = n.rotation.y
		_targets.append(t)
	world.player.global_position = tourney_herald + Vector3(0, 0.3, 0)
	world.player.yaw = n.rotation.y
	tourney["mode"] = "bogen"; tourney["score"] = 0; tourney["t"] = 60.0
	world.toast("Los! 60 Sekunden – triff die Scheiben (Bogen in die Hand: Zahl in der Leiste).")

func target_hit(t) -> void:
	if tourney.get("mode", "") != "bogen" or not world.surv.equipped() in ["bow", "xbow"]: return
	tourney["score"] = int(tourney["score"]) + int(t.get_meta("ziel"))
	world.sound.play("drop", t.global_position + Vector3(0, 1.2, 0), 2.0, 1.4)
	world.toast(tr("Treffer! Punkte: %d") % int(tourney["score"]))

func _bow_end() -> void:
	tourney["mode"] = ""
	for t in _targets:
		if is_instance_valid(t): world.creatures.remove(t)
	_targets.clear()
	var s: int = int(tourney["score"])
	if s >= 8:
		tourney["won"] = int(tourney["won"]) | 1
		world.realm.fame += 15; world.surv.add("coin", 40)
		world.ui.banner("Sieg im Bogenschießen!", tr("%d Punkte – +15 Ruhm, 40 Münzen") % s, "_trophy")
	else:
		world.realm.fame += 2
		world.ui.banner("Bogenschießen vorbei", tr("%d Punkte – für den Sieg brauchst du 8. +2 Ruhm") % s, "_target", Color(0.8, 0.75, 0.6))

# Schwertkampf
func _duel_start() -> void:
	world.surv.inv["coin"] -= 10; world.surv.changed.emit()
	var n: Node3D = tourney["node"]
	var kp: Vector3 = n.to_global(Vector3(0, 0, -4.0)); kp.y = world.h(kp.x, kp.z)
	_duel = world.creatures.spawn("turnierritter", kp, {"herald": Color(0.55, 0.12, 0.1)})
	_duel.set_meta("duel", true); _duel.aggro = true; _duel.home = kp
	world.player.global_position = n.to_global(Vector3(0, 0.3, 4.0)); world.player.yaw = n.rotation.y
	tourney["mode"] = "duell"
	world.toast("Der Turnierritter grüßt dich mit erhobenem Schwert. Kämpft!")

func duel_end(player_won: bool) -> void:
	if tourney.get("mode", "") != "duell": return
	tourney["mode"] = ""
	if _duel and is_instance_valid(_duel):
		var d = _duel; _duel = null
		d.spec = d.spec.duplicate(); d.spec["ai"] = "passive"; d.aggro = false; d.state = "idle"
		get_tree().create_timer(6.0).timeout.connect(func(): if is_instance_valid(d): world.creatures.remove(d))
	if player_won:
		tourney["won"] = int(tourney["won"]) | 2
		world.realm.fame += 20; world.surv.add("coin", 60)
		world.ui.banner("Sieg im Schwertkampf!", "Der Ritter gibt auf. +20 Ruhm, 60 Münzen", "_trophy")
	else:
		world.surv.hp = maxf(world.surv.hp, 25.0); world.surv.changed.emit()
		world.realm.fame += 3
		world.ui.banner("Ausgeschieden", "Der Ritter war heute stärker. +3 Ruhm fürs Antreten", "_swords", Color(0.8, 0.75, 0.6))

# Lanzenreiten (Quintane): drei Holzfiguren mit Schild auf der Mittelachse der Bahn; wer im Galopp (> 6 m/s)
# mit der Lanze vorbeireitet (≤ 1,8 m), trifft – der Arm der Figur dreht sich.
var _quint: Array = []
var _last_pp := Vector3.ZERO
func _lance_start() -> void:
	world.surv.inv["coin"] -= 10; world.surv.changed.emit()
	var n: Node3D = tourney["node"]
	_quint.clear()
	for i in 3:
		var q := Node3D.new(); n.add_child(q); q.position = Vector3(1.2 if i % 2 == 0 else -1.2, 0, 6.0 - i * 6.0)
		var wood := _m(Color(0.42, 0.28, 0.16))
		_bx(q, Vector3(0.22, 2.0, 0.22), wood, Vector3(0, 1.0, 0))
		var arm := Node3D.new(); arm.name = "Arm"; arm.position.y = 2.0; q.add_child(arm)
		_bx(arm, Vector3(1.8, 0.14, 0.14), wood, Vector3(0, 0, 0))
		var sh := _bx(arm, Vector3(0.08, 0.8, 0.6), _m(world.realm.my_col()), Vector3(-0.9, -0.2, 0))
		sh.rotation.y = 0.0
		_bx(arm, Vector3(0.3, 0.3, 0.3), _m(Color(0.25, 0.22, 0.2)), Vector3(0.9, -0.1, 0))   # Gegengewicht
		_quint.append({"n": q, "hit": false})
	_lance = Node3D.new()
	var lm := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.025; cm.bottom_radius = 0.06; cm.height = 3.2
	lm.mesh = cm; lm.material_override = _m(Color(0.85, 0.75, 0.5)); lm.rotation.x = -PI / 2; lm.position = Vector3(0, 0, -1.1); _lance.add_child(lm)
	var tip := MeshInstance3D.new(); var tc := CylinderMesh.new(); tc.top_radius = 0.0; tc.bottom_radius = 0.06; tc.height = 0.25
	tip.mesh = tc; tip.material_override = _m(Color(0.7, 0.72, 0.76), 0.3); tip.rotation.x = -PI / 2; tip.position = Vector3(0, 0, -2.8); _lance.add_child(tip)
	_lance.top_level = true   # folgt der rechten Hand (vorher schwebte sie auf Kopfhöhe neben der Figur)
	world.player.add_child(_lance); _lance_follow()
	tourney["mode"] = "lanze"; tourney["score"] = 0; tourney["t"] = 45.0
	_last_pp = world.player.global_position
	world.toast("Lanze eingelegt! Galoppiere (Sprint) an den drei Quintanen vorbei.")

## Lanze liegt in der rechten Faust, eingelegt nach vorn (Griff 0,5 m vor dem hinteren Ende)
func _lance_follow() -> void:
	if not (_lance and is_instance_valid(_lance)): return
	var hb = world.player.model.skel.get_node_or_null("Hand")
	var hp: Vector3 = (hb as Node3D).global_position if hb else world.player.global_position + Vector3(0, world.ride.SADDLE_H + 0.9, 0)
	_lance.global_transform = Transform3D(Basis(Vector3.UP, world.player.model_yaw) * Basis(Vector3.RIGHT, -0.08), hp)

func _lance_tick(dt: float) -> void:
	tourney["t"] = float(tourney["t"]) - dt
	_lance_follow()
	var pp: Vector3 = world.player.global_position
	var v: float = pp.distance_to(_last_pp) / maxf(dt, 0.001); _last_pp = pp
	for q in _quint:
		if q["hit"]: continue
		var qp: Vector3 = (q["n"] as Node3D).global_position
		if Vector2(qp.x - pp.x, qp.z - pp.z).length() < 1.8 and v > 6.0:
			q["hit"] = true; tourney["score"] = int(tourney["score"]) + 1
			var arm: Node3D = (q["n"] as Node3D).get_node("Arm")
			create_tween().tween_property(arm, "rotation:y", arm.rotation.y + TAU * 1.5, 1.2).set_ease(Tween.EASE_OUT)
			world.sound.play("metal", qp + Vector3(0, 2, 0), 4.0, 0.9)
			world.toast(tr("Getroffen! %d von 3") % int(tourney["score"]))
	if int(tourney["score"]) >= 3 or float(tourney["t"]) <= 0.0 or not world.ride.riding: _lance_end()

func _lance_end() -> void:
	tourney["mode"] = ""
	if _lance and is_instance_valid(_lance): _lance.queue_free()
	for q in _quint:
		if is_instance_valid(q["n"]): (q["n"] as Node3D).queue_free()
	_quint.clear()
	var s: int = int(tourney["score"])
	if s >= 3:
		tourney["won"] = int(tourney["won"]) | 4
		world.realm.fame += 20; world.surv.add("coin", 50)
		world.ui.banner("Sieg im Lanzenreiten!", "Alle drei Quintanen getroffen. +20 Ruhm, 50 Münzen", "_trophy")
	else:
		world.realm.fame += 2
		world.ui.banner("Lanzenreiten vorbei", tr("%d von 3 getroffen – im Galopp und dicht vorbei! +2 Ruhm") % s, "a_pferd", Color(0.8, 0.75, 0.6))

# ---------------- Jahrmarkt ----------------
## Vor den Mauern eines Dorfs: Maibaum, Stände mit Waren, Wimpelketten, Glücksrad, „Hau den Lukas“, Feuer mit Kessel,
## Besucher und Festmusik. Gibt seltene Waren und kleine Spiele.
func _fair_start(force_at = null) -> void:
	var host = null
	if force_at == null:
		var cands: Array = world.realm.places.filter(func(q): return q["t"] == "v" and (q["own"] or int(q.get("rel", 50)) >= 30))
		if cands.is_empty(): return
		host = cands.pick_random()
	var c: Vector3 = force_at if force_at != null else host["pos"]
	var p := _meadow(c, force_at != null)
	if p == Vector3.INF: _t["fair"] = 300.0; return
	var nm: String = String(host["nm"]) if host else "deiner Siedlung"
	fair = {"p": p, "nm": nm, "left": 1500.0, "node": null, "npcs": []}
	fair["node"] = _fair_model(p, c)
	for i in 5:
		var male := randf() < 0.5
		var a := i * TAU / 5.0 + 0.3
		var sp: Vector3 = p + Vector3(cos(a) * 5.0, 0, sin(a) * 5.0)
		var s = world.settlers.spawn({"nm": (world.settlers.NAMES_M if male else world.settlers.NAMES_F).pick_random(), "male": male, "rec": false}, sp)
		s.villager = "_fair"
		fair["npcs"].append(s)
	world.ui.banner("Jahrmarkt!", tr("Bei %s ist Jahrmarkt – seltene Waren, Glücksrad und „Hau den Lukas“.") % tr(nm), "_coin")

func _fair_model(p: Vector3, host: Vector3) -> Node3D:
	var n := Node3D.new(); n.name = "Jahrmarkt"; add_child(n); n.position = p
	n.rotation.y = atan2(host.x - p.x, host.z - p.z)
	var P := load("res://scripts/pieces.gd")
	var PR := "res://assets/props/"
	var cols := [Color(0.85, 0.2, 0.15), Color(0.95, 0.75, 0.2), Color(0.2, 0.45, 0.8), Color(0.25, 0.6, 0.3), Color(0.9, 0.9, 0.85)]
	# Maibaum mit Kranz und Bändern
	var wood := _m(Color(0.62, 0.48, 0.32))
	var pole := MeshInstance3D.new(); var pc := CylinderMesh.new(); pc.top_radius = 0.09; pc.bottom_radius = 0.16; pc.height = 9.0
	pole.mesh = pc; pole.material_override = wood; pole.position.y = 4.5; n.add_child(pole)
	var wreath := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 0.6; tm.outer_radius = 0.85
	wreath.mesh = tm; wreath.material_override = _m(Color(0.2, 0.45, 0.18)); wreath.position.y = 8.2; n.add_child(wreath)
	for i in 8:
		var rb := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.12, 4.0); rb.mesh = q
		var rm := _m(cols[i % cols.size()], 1.0); rm.cull_mode = BaseMaterial3D.CULL_DISABLED; rb.material_override = rm
		var a := i * TAU / 8.0
		rb.position = Vector3(cos(a) * 1.0, 6.3, sin(a) * 1.0); rb.rotation = Vector3(0, -a, 0.35); n.add_child(rb)
	# Stände im Halbkreis, mit Waren
	var goods := ["Barrel_Apples", "FarmCrate_Apple", "FarmCrate_Carrot", "Pot_1"]
	for i in 4:
		var a := PI * 0.15 + i * PI * 0.25 + PI
		var sp := Vector3(cos(a) * 9.0, 0, sin(a) * 9.0)
		var st: Node3D = P.fit(PR + ("Stall_Empty.gltf" if i % 2 == 0 else "Stall_Cart_Empty.gltf"), 3.0, 2.0)
		st.position = sp; st.rotation.y = -a - PI / 2; n.add_child(st)
		var gd: Node3D = P.fit(PR + goods[i] + ".gltf", 0.8, 0.8); gd.position = sp * 0.86 + Vector3(0, 0.0, 0); gd.rotation.y = -a; n.add_child(gd)
		var bn: Node3D = load("res://scripts/castle.gd").banner(cols[i], 0.5, 0.9); bn.position = sp * 1.08 + Vector3(0, 3.0, 0); n.add_child(bn)
	# Wimpelketten vom Maibaum zu den Ständen
	for i in 4:
		var a := PI * 0.15 + i * PI * 0.25 + PI
		var to := Vector3(cos(a) * 9.0, 2.8, sin(a) * 9.0); var fr := Vector3(0, 6.0, 0)
		for k in 9:
			var t := (k + 0.5) / 9.0
			var fp := fr.lerp(to, t) - Vector3(0, sin(t * PI) * 0.8, 0)
			var fl := MeshInstance3D.new(); var pm := PrismMesh.new(); pm.size = Vector3(0.32, 0.38, 0.01); fl.mesh = pm
			fl.material_override = _m(cols[k % cols.size()], 1.0); fl.position = fp; fl.rotation = Vector3(PI, -a, 0); n.add_child(fl)
	# Glücksrad (rechts) und „Hau den Lukas“ (links), Feuer mit Kessel, Bänke
	var wheel := Node3D.new(); wheel.position = Vector3(6.5, 0, 4.0); n.add_child(wheel)
	_bx(wheel, Vector3(0.15, 1.8, 0.15), wood, Vector3(0, 0.9, 0))
	var disc := Node3D.new(); disc.name = "Rad"; disc.position = Vector3(0, 1.8, 0.12); wheel.add_child(disc)
	for k in 8:
		var seg := MeshInstance3D.new(); var sm := CylinderMesh.new(); sm.top_radius = 0.0; sm.bottom_radius = 0.75; sm.height = 0.05; sm.radial_segments = 3
		seg.mesh = sm; seg.material_override = _m(cols[k % cols.size()]); seg.rotation = Vector3(PI / 2, 0, k * TAU / 8.0); seg.scale = Vector3(0.55, 1, 1)
		seg.position = Vector3(cos(k * TAU / 8.0 + PI / 2) * 0.3, sin(k * TAU / 8.0 + PI / 2) * 0.3, 0); disc.add_child(seg)
	var hub := MeshInstance3D.new(); var hm := CylinderMesh.new(); hm.top_radius = 0.1; hm.bottom_radius = 0.1; hm.height = 0.1
	hub.mesh = hm; hub.material_override = _m(Color(0.85, 0.66, 0.25), 0.4); hub.rotation.x = PI / 2; disc.add_child(hub)
	_bx(wheel, Vector3(0.06, 0.25, 0.06), _m(Color(0.1, 0.1, 0.1)), Vector3(0, 2.62, 0.16))   # Zeiger
	fair["wheel"] = disc
	var luk := Node3D.new(); luk.position = Vector3(-6.5, 0, 4.0); n.add_child(luk)
	_bx(luk, Vector3(1.0, 0.25, 1.0), _m(Color(0.35, 0.25, 0.16)), Vector3(0, 0.12, 0))
	_bx(luk, Vector3(0.28, 5.0, 0.14), _m(Color(0.9, 0.86, 0.76)), Vector3(0, 2.7, -0.3))
	for k in 5: _bx(luk, Vector3(0.32, 0.06, 0.16), _m(cols[k]), Vector3(0, 1.0 + k * 0.9, -0.22))
	var bell := MeshInstance3D.new(); var bsp := SphereMesh.new(); bsp.radius = 0.22; bsp.height = 0.3; bell.mesh = bsp
	bell.material_override = _m(Color(0.9, 0.72, 0.3), 0.3); bell.position = Vector3(0, 5.35, -0.3); luk.add_child(bell)
	var puck := _bx(luk, Vector3(0.22, 0.14, 0.2), _m(Color(0.2, 0.2, 0.22), 0.4), Vector3(0, 0.45, -0.18))
	fair["puck"] = puck
	var fire: Node3D = P.campfire(); fire.position = Vector3(0, 0, 6.5); n.add_child(fire)
	var pot: Node3D = P.fit(PR + "Pot_1.gltf", 0.5, 0.5); pot.position = Vector3(0, 0.35, 6.5); n.add_child(pot)
	for sx in [-2.2, 2.2]:
		var b: Node3D = P.fit(PR + "Bench.gltf", 1.6, 0.5); b.position = Vector3(sx, 0, 6.5); b.rotation.y = PI / 2; n.add_child(b)
	var wag: Node3D = P.fit("res://assets/village/Prop_Wagon.gltf", 2.0, 3.6); wag.position = Vector3(10.5, 0, 3.0); wag.rotation.y = 0.4; n.add_child(wag)
	fair_spots = {"trader": n.to_global(Vector3(0, 0, -8.0)), "wheel": n.to_global(Vector3(6.5, 0, 5.0)), "lukas": n.to_global(Vector3(-6.5, 0, 5.0))}
	return n

func _fair_close() -> void:
	for s in fair.get("npcs", []):
		if is_instance_valid(s): world.settlers.list.erase(s); s.queue_free()
	var n = fair.get("node")
	if n and is_instance_valid(n): n.queue_free()
	fair = {}; fair_spots = {}

func fair_near(p: Vector3) -> bool: return not fair.is_empty() and p.distance_to(fair["p"]) < 30.0

## Gespräche der Besucher
const FAIR_TALK := ["„Hast du schon am Glücksrad gedreht?“", "„Der Met ist heute besonders süß!“", "„Beim Lukas hat noch keiner die Glocke geläutet.“",
	"„Der Händler hat Gewürze aus fernen Ländern dabei.“", "„Morgen ziehen die Gaukler weiter.“"]
func fair_talk(s) -> void: world.toast("%s: %s" % [s.nm, tr(FAIR_TALK.pick_random())])

func _fair_trade() -> void:
	var tr_ := {"nm": "Fahrender Händler", "villager": ""}
	world.realm.trade_open(tr_, {"spice": 8, "glass": 7, "saddle": 36, "met": 5, "cake": 24, "honey": 4, "gbar": 32, "star": 60}, 1.15)

func _fair_wheel() -> void:
	if world.surv.count("coin") < 8: return world.toast("Ein Dreh kostet 8 Münzen.")
	world.surv.inv["coin"] -= 8; world.surv.changed.emit()   # im Schnitt verliert man etwas – wie auf jedem echten Jahrmarkt
	var disc: Node3D = fair["wheel"]
	var r := randf()
	var tw := create_tween(); tw.tween_property(disc, "rotation:z", disc.rotation.z + TAU * randf_range(3.0, 5.0), 2.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	world.sound.play("click2", disc.global_position, 0.0, 1.2)
	tw.tween_callback(func():
		if r < 0.35: world.surv.add("bread", 3); world.toast("Glücksrad: 3 Brote!")
		elif r < 0.6: world.surv.add("coin", 10); world.toast("Glücksrad: 10 Münzen!")
		elif r < 0.75: world.surv.add("met", 1); world.surv.add("honey", 2); world.toast("Glücksrad: Met und Honig!")
		elif r < 0.87: world.surv.add("coin", 30); world.ui.banner("Hauptgewinn!", "30 Münzen vom Glücksrad", "_coin")
		elif r < 0.96: new_treasure()
		else:
			var k := _relic_random()
			if k == "": world.surv.add("coin", 25); world.toast("Glücksrad: 25 Münzen!"))

func _fair_lukas() -> void:
	if world.surv.count("coin") < 3: return world.toast("Ein Schlag kostet 3 Münzen.")
	world.surv.inv["coin"] -= 3; world.surv.changed.emit()
	world.player.start_attack()
	var hammer: bool = world.surv.equipped() in ["ham", "whammer"]
	var pw := clampf(randf_range(0.35, 0.95) + 0.05 * int(world.skills.lv.get("kampf", 0)) + (0.12 if hammer else 0.0), 0.0, 1.0)
	var puck: Node3D = fair["puck"]
	var top := 0.45 + pw * 4.75
	var tw := create_tween(); tw.tween_property(puck, "position:y", top, 0.45).set_ease(Tween.EASE_OUT)
	tw.tween_property(puck, "position:y", 0.45, 0.6).set_ease(Tween.EASE_IN)
	world.sound.play("metal", puck.global_position, 2.0, 0.8)
	get_tree().create_timer(0.45).timeout.connect(func():
		if pw >= 0.97:
			world.sound.play("metal", puck.global_position + Vector3(0, 4.8, 0), 6.0, 1.8)
			world.surv.add("coin", 20); world.realm.fame += 2
			world.ui.banner("Die Glocke läutet!", "Stärkster des Jahrmarkts: 20 Münzen, +2 Ruhm", "_trophy")
		else: world.toast(tr("Kraft: %d %% – fast! Mit dem Hammer haut man stärker.") % int(pw * 100)))

# ---------------- Schatzkarten, Graben, Wracks ----------------
## Karte gefunden: ein Ort mit X kommt auf die Karte
func new_treasure() -> void:
	var p := Vector3.INF
	for i in 60:
		var half: float = world.SIZE * 0.5 - 25.0
		var q := Vector3(randf_range(-half, half), 0, randf_range(-half, half))
		if world.walkable(q) and not world.in_lake(q, 8.0) and _free(q, 15.0): p = q; break
	if p == Vector3.INF: return
	treasures.append([p.x, p.z])
	world.ui.banner("Eine Schatzkarte!", "Das X ist jetzt auf deiner Karte (M). Grab dort mit dem Spaten.", "_xmark")

func _dig(kind: String, i: int) -> void:
	if not world.surv.auto_tool("spade"): return world.toast("Zum Graben brauchst du einen Spaten (Tab → Herstellen).")
	world.player.start_attack()
	world.surv.wear("spade")
	var at: Vector3 = world.player.global_position + Vector3(0, 0.3, 0)
	world._chips(at, at + Vector3.UP, 12, Color(0.4, 0.3, 0.2))
	world.sound.play("drop", at, 0.0, 0.7)
	if kind == "x":
		treasures.remove_at(i)
		var P := load("res://scripts/pieces.gd")
		var ch: Node3D = P.chest(); add_child(ch); ch.global_position = at + world.player.global_transform.basis.z * -1.4; ch.global_position.y = world.h(ch.global_position.x, ch.global_position.z)
		get_tree().create_timer(40.0).timeout.connect(ch.queue_free)
		var c := randi_range(40, 90)
		world.surv.add("coin", c); world.surv.add("gbar", randi_range(1, 2))
		if randf() < 0.5: world.surv.add("gold", randi_range(2, 4))
		var rel := _relic_random()
		world.ui.banner("Schatz gefunden!", tr("%d Münzen und Gold") % c + ("" if rel == "" else " · " + tr("dazu: %s") % tr(RELICS[rel][0])), "_chest")
	else:
		digs[i]["done"] = true
		if digs[i].has("node") and is_instance_valid(digs[i]["node"]): digs[i]["node"].queue_free()
		var rel := _relic_random()
		if rel == "":
			world.surv.add("bone", 2); world.surv.add("stone", 3)
			world.toast("Nur Knochen und Steine – alle Fundstücke von hier hast du schon.")

func _relic_random() -> String:
	var left: Array = DIG_RELICS.filter(func(k): return not found.has(k))
	if left.is_empty(): return ""
	var k: String = left.pick_random()
	_relic(k)
	return k

func _relic(k: String) -> void:
	found[k] = 1
	_museum_dirty = true
	var r: Array = RELICS[k]
	world.ui.banner(r[0], tr("Fundstück (%s) – stell es im Museum aus!") % tr(r[1]), "r_" + k)
	world.toast(tr("Wusstest du? ") + tr(r[2]))

func _open_wreck(i: int) -> void:
	var wr: Dictionary = wrecks[i]
	wr["looted"] = true
	world.sound.play("creak", wr["p"], 0.0, 0.9)
	var c := randi_range(15, 35)
	world.surv.add("coin", c); world.surv.add("cloth", randi_range(1, 3)); world.surv.add("ibar", randi_range(0, 2))
	if randf() < 0.5: world.surv.add("spice", randi_range(1, 3))
	world.toast(tr("In der Truhe: %d Münzen, Tuch und Eisen.") % c)
	if randf() < 0.65 or i == 0: new_treasure()
	# Nachts lauern dort manchmal Untote
	if not world.is_day() and world.surv.dif() > 0:
		for k in 2: world.creatures.spawn("untoter", (wr["p"] as Vector3) + Vector3(randf_range(-6, 6), 0, randf_range(3, 7)))

## Treibgut-Kiste: gehört allen; nach dem nächsten Sturm liegen wieder Kisten da
func _open_crate(i: int, node: Node3D) -> void:
	var wr: Dictionary = wrecks[i]
	wr["crates"] = maxi(0, int(wr["crates"]) - 1)
	if is_instance_valid(node): node.queue_free()
	world.sound.play("creak", wr["p"], -3.0, 1.2)
	var r := randi() % 4
	match r:
		0: world.surv.add("wood", randi_range(3, 5)); world.toast(tr("Treibgut: nasses Holz."))
		1: world.surv.add("cloth", 1); world.surv.add("wood", 2); world.toast(tr("Treibgut: ein Stück Segeltuch und Holz."))
		2: world.surv.add("coin", randi_range(5, 12)); world.toast(tr("Treibgut: ein paar Münzen in einem Beutel."))
		_: world.surv.add("berry", randi_range(2, 4)); world.surv.add("wood", 1); world.toast(tr("Treibgut: etwas Proviant."))

## Abbauen mit Axt oder Hammer: WRECK_CUTS Schläge, Holz bei jedem Schlag, am Ende Tuch und Eisen; danach ist das Wrack weg
func _cut_wreck(i: int) -> void:
	var wr: Dictionary = wrecks[i]
	wr["cut"] = int(wr["cut"]) + 1
	world.sound.play("chop", (wr["p"] as Vector3) + Vector3(0, 1, 0), -2.0, 0.85)
	world.surv.add("wood", randi_range(3, 4))
	if wr["node"]: var tw := create_tween(); tw.tween_property(wr["node"], "position:y", (wr["node"] as Node3D).position.y - 0.08, 0.15)
	if int(wr["cut"]) < WRECK_CUTS: return
	world.surv.add("cloth", randi_range(2, 4)); world.surv.add("ibar", randi_range(1, 2))
	world.toast(tr("Wrack abgebaut: Holz, Segeltuch und Eisenbeschläge."))
	_wreck_gone(wr)

func _wreck_gone(wr: Dictionary) -> void:
	wr["gone"] = true
	if wr["node"] and is_instance_valid(wr["node"]): (wr["node"] as Node3D).queue_free()
	wr["node"] = null
	if wr.has("obs"): world.remove_obstacles([wr["obs"]]); wr.erase("obs")

## Nach einem Gewitter: neues Wrack an einem freien Ufer, Kisten an allen Wracks wieder voll
func _after_storm() -> void:
	for wr in wrecks:
		if wr.get("gone", false): continue
		wr["crates"] = 2
		if wr["node"]: _wreck_crates(wr, wr["node"])
	if wrecks.filter(func(w): return not w.get("gone", false)).size() >= WRECK_MAX: return
	var rng := RandomNumberGenerator.new(); rng.randomize()
	var w := _wreck_site(rng)
	if w.is_empty(): return
	w["node"] = _wreck_model(w); wrecks.append(w)
	world.toast(tr("Nach dem Sturm ist ein Schiff an der Küste gestrandet."))

## Tod: Friedlich nichts · Normal Rohstoffe/Essen/Münzen · Hart zusätzlich Werkzeuge und Rüstung. Gibt zurück, ob etwas fiel.
func death_drop(pos: Vector3) -> bool:
	var sv = world.surv
	var d: int = sv.dif()
	if d <= 0: return false
	var b := {"p": pos, "inv": sv.inv.duplicate(), "tools": {}, "t": BAG_TIME, "node": null}
	sv.inv.clear()
	if d >= 2:
		for t in sv.tools.keys():
			if t != "hand": b["tools"][t] = sv.tools[t]
		sv.tools = {"hand": 0}
		for i in sv.hotbar.size(): sv.hotbar[i] = "hand" if i == 0 else ""
		sv.sel = 0
	if (b["inv"] as Dictionary).is_empty() and (b["tools"] as Dictionary).is_empty(): return false
	b["node"] = _bag_model(pos); bags.append(b)
	sv.changed.emit()
	return true

func _bag_model(pos: Vector3) -> Node3D:
	var P := load("res://scripts/pieces.gd")
	var n: Node3D = P.fit("res://assets/props/Bag.gltf", 0.7, 0.7); add_child(n)
	n.global_position = Vector3(pos.x, world.h(pos.x, pos.z), pos.z)
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.85, 0.45); l.light_energy = 1.2; l.omni_range = 3.0; l.position.y = 0.8; n.add_child(l)   # findet man auch nachts
	return n

func _pick_bag(i: int) -> void:
	var b: Dictionary = bags[i]
	var sv = world.surv
	for k in b["inv"]: sv.add(k, int(b["inv"][k]), false)
	for t in b["tools"]:
		sv.tools[t] = b["tools"][t]
		if not t in sv.NOHOT and not t in sv.hotbar:
			var e: int = sv.hotbar.find("")
			if e >= 0: sv.hotbar[e] = t
	if b["node"] and is_instance_valid(b["node"]): (b["node"] as Node3D).queue_free()
	bags.remove_at(i)
	sv.changed.emit()
	world.toast(tr("Du hast deinen Beutel wieder."))

# ---------------- Museum ----------------
func museum_menu(p: Dictionary) -> void:
	var ui = world.ui
	var shown := found.values().count(2)
	var body: VBoxContainer = ui.window("Museum", "_museum", 820.0, tr("%d von %d Fundstücken ausgestellt · jedes bringt Ruhm, Besucher und Münzen") % [shown, RELICS.size()], 640.0)
	for k in RELICS:
		var r: Array = RELICS[k]
		var st := int(found.get(k, 0))
		if st == 0:
			body.add_child(ui.card_row("_lock", "??? (" + tr(r[1]) + ")", "Noch nicht gefunden. Fundstellen, Schatzkarten und Meteore bringen Fundstücke.", {}, "", false, func(): pass))
		else:
			body.add_child(ui.card_row("r_" + k, tr(r[0]) + " · " + tr(r[1]), tr(r[2]), {}, "Ausstellen" if st == 1 else "", st == 1, func():
				found[k] = 2; _museum_dirty = true
				world.realm.fame += 4; world.surv.add("coin", 15)
				world.toast(tr("%s ausgestellt: +4 Ruhm, 15 Münzen Eintritt.") % tr(r[0]))
				museum_menu(p), "ausgestellt" if st == 2 else ""))

## Zufriedenheit der Siedler: +1 je 2 ausgestellte Stücke (max. +6)
func museum_mood() -> float:
	if world.settlers.find_piece(61) == null: return 0.0
	return minf(6.0, floorf(found.values().count(2) / 2.0))

## Ausgestellte Stücke als leuchtende Symbole in den Vitrinen
func _museum_refresh() -> void:
	_museum_dirty = false
	for p in world.build.placed:
		if int(p["id"]) != 61 or not is_instance_valid(p["node"]): continue
		var hn: Node3D = p["node"]
		var hs: Array = [hn] + hn.find_children("*", "Node3D", true, false)
		hs = hs.filter(func(x): return x.has_meta("vitrines"))
		if hs.is_empty(): continue
		var house: Node3D = hs[0]
		var old := house.get_node_or_null("Exponate")
		if old: old.free()
		var ex := Node3D.new(); ex.name = "Exponate"; house.add_child(ex)
		var spots: Array = house.get_meta("vitrines")
		var i := 0
		for k in RELICS:
			if int(found.get(k, 0)) != 2 or i >= spots.size(): continue
			var s := Sprite3D.new(); s.texture = load("res://assets/ui/icons/r_%s.png" % k); s.pixel_size = 0.0034
			s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; s.shaded = false; s.position = spots[i] + Vector3(0, 0.32, 0); ex.add_child(s)
			i += 1

# ---------------- Ziel / Benutzen / Karte ----------------
func spot_near(pos: Vector3) -> Dictionary:
	if not meteor.is_empty() and meteor.has("node") and not meteor.get("done", false) and pos.distance_to(meteor["p"]) < 3.2: return {"k": "meteor"}
	if tourney_herald != Vector3.INF and pos.distance_to(tourney_herald) < 2.6 and tourney.get("mode", "") == "": return {"k": "herald"}
	for k in fair_spots:
		if pos.distance_to(fair_spots[k]) < 2.4: return {"k": "fair_" + k}
	for i in wrecks.size():
		var wr: Dictionary = wrecks[i]
		if wr.get("gone", false) or wr["node"] == null: continue
		var wn: Node3D = wr["node"]
		if not wr["looted"] and pos.distance_to(wn.get_node("Truhe").global_position) < 2.4: return {"k": "wreck", "i": i}
		for c in wn.get_children():
			if String(c.name).begins_with("Kiste") and pos.distance_to((c as Node3D).global_position) < 2.0: return {"k": "wcrate", "i": i, "n": c}
		if pos.distance_to(wr["p"]) < 4.2 and world.surv.equipped() in ["axe", "axe2", "hammer"]: return {"k": "wcut", "i": i}
	for i in bags.size():
		if pos.distance_to(bags[i]["p"]) < 2.4: return {"k": "bag", "i": i}
	for i in treasures.size():
		if Vector2(treasures[i][0] - pos.x, treasures[i][1] - pos.z).length() < 3.0: return {"k": "x", "i": i}
	for i in digs.size():
		if not digs[i]["done"] and pos.distance_to(digs[i]["p"]) < 2.6: return {"k": "dig", "i": i}
	return {}

func spot_text(s: Dictionary) -> String:
	match s["k"]:
		"meteor": return tr("E  Sternenerz abbauen (noch %d)") % int(meteor["ore"])
		"herald": return tr("E  Beim Turnier-Herold anmelden")
		"fair_trader": return tr("E  Beim fahrenden Händler kaufen")
		"fair_wheel": return tr("E  Glücksrad drehen (5 Münzen)")
		"fair_lukas": return tr("E  Hau den Lukas (3 Münzen)")
		"wreck": return tr("E  Truhe im Wrack öffnen")
		"wcrate": return tr("E  Treibgut-Kiste öffnen")
		"bag": return tr("E  Deinen Beutel aufheben (noch %d Min.)") % ceili(float(bags[int(s["i"])]["t"]) / 60.0)
		"wcut": return tr("E  Wrack abbauen (%d/%d)") % [int(wrecks[int(s["i"])]["cut"]), WRECK_CUTS]
		"x": return tr("E  Am X der Schatzkarte graben (Spaten)")
		"dig": return tr("E  An der Fundstelle graben (Spaten)")
	return ""

func use(s: Dictionary) -> void:
	match s["k"]:
		"meteor": _mine_meteor()
		"herald": herald_menu()
		"fair_trader": _fair_trade()
		"fair_wheel": _fair_wheel()
		"fair_lukas": _fair_lukas()
		"wreck": _open_wreck(int(s["i"]))
		"wcrate": _open_crate(int(s["i"]), s["n"])
		"bag": _pick_bag(int(s["i"]))
		"wcut": _cut_wreck(int(s["i"]))
		"x", "dig": _dig(s["k"], int(s["i"]))

func map_marks() -> Array:
	var out := []
	for d in digs:
		if d["seen"] and not d["done"]: out.append([d["p"], "_dig", Color(0.75, 0.6, 0.4), "Fundstelle"])
	for wr in wrecks:
		if wr["seen"] and not wr.get("gone", false): out.append([wr["p"], "_wreck", Color(0.6, 0.5, 0.35) if wr["looted"] else Color(0.9, 0.75, 0.4), "Wrack"])
	for b in bags: out.append([b["p"], "_xmark", Color(1.0, 0.85, 0.4), "Dein Beutel"])
	for t in treasures: out.append([Vector3(t[0], 0, t[1]), "_xmark", Color(0.95, 0.2, 0.15), "Schatz"])
	if not meteor.is_empty() and meteor.has("node") and not meteor.get("done", false): out.append([meteor["p"], "_meteor", Color(1.0, 0.6, 0.3), "Meteor"])
	if not tourney.is_empty(): out.append([tourney["p"], "_target", Color(1.0, 0.85, 0.3), "Turnier"])
	if not fair.is_empty(): out.append([fair["p"], "_coin", Color(1.0, 0.75, 0.3), "Jahrmarkt"])
	return out

func _physics_process(_dt: float) -> void:
	if _museum_dirty and world.build: _museum_refresh()
	if tourney.get("mode", "") == "duell" and (_duel == null or not is_instance_valid(_duel) or not _duel.alive()): duel_end(true)

# ---------------- Speichern ----------------
func save_state() -> Dictionary:
	var dg := []
	for d in digs: dg.append(int(d["done"]) + 2 * int(d["seen"]))
	var wk := []
	for w in wrecks: wk.append({"p": [w["p"].x, w["p"].y, w["p"].z], "ry": w["ry"], "l": w["looted"], "s": w["seen"], "c": w.get("crates", 2), "k": w.get("cut", 0), "a": w.get("age", 0.0), "g": w.get("gone", false)})
	var mt := {}
	if not meteor.is_empty() and meteor.has("node"): mt = {"p": [meteor["p"].x, meteor["p"].z], "ore": meteor["ore"], "done": meteor.get("done", false)}
	var bg := []
	for b in bags: bg.append({"p": [b["p"].x, b["p"].y, b["p"].z], "inv": b["inv"], "tools": b["tools"], "t": b["t"]})
	return {"f": found, "d": dg, "w": wk, "x": treasures, "m": mt, "t": _t, "bags": bg}

func load_state(d: Dictionary) -> void:
	found = {}
	for k in d.get("f", {}): found[k] = int(d["f"][k])
	var dg: Array = d.get("d", [])
	for i in mini(dg.size(), digs.size()):
		digs[i]["done"] = int(dg[i]) & 1 == 1; digs[i]["seen"] = int(dg[i]) & 2 == 2
	var wk: Array = d.get("w", [])
	if not wk.is_empty() and wk[0] is Dictionary:   # neue Form: alle Wracks samt Sturm-Wracks
		for w in wrecks: _wreck_gone(w)
		wrecks.clear()
		for e in wk:
			var w := {"p": Vector3(e["p"][0], e["p"][1], e["p"][2]), "ry": float(e["ry"]), "looted": bool(e["l"]), "seen": bool(e["s"]), "node": null,
				"crates": int(e["c"]), "cut": int(e["k"]), "age": float(e["a"]), "gone": bool(e["g"])}
			if not w["gone"]: w["node"] = _wreck_model(w)
			wrecks.append(w)
	treasures = d.get("x", [])
	for b in bags: if b["node"] and is_instance_valid(b["node"]): (b["node"] as Node3D).queue_free()
	bags.clear()
	for e in d.get("bags", []):
		var bp := Vector3(e["p"][0], e["p"][1], e["p"][2])
		var inv := {}; for k in e["inv"]: inv[k] = int(e["inv"][k])
		bags.append({"p": bp, "inv": inv, "tools": e["tools"], "t": float(e["t"]), "node": _bag_model(bp)})
	for k in d.get("t", {}): _t[k] = float(d["t"][k])
	var mt: Dictionary = d.get("m", {})
	if not mt.is_empty() and not mt.get("done", false):
		var p := Vector3(mt["p"][0], 0, mt["p"][1]); p.y = world.h(p.x, p.z)
		meteor = {"p": p, "ore": int(mt["ore"]), "smoke": 0.0}
		_impact(true)   # Krater nach dem Laden ohne Knall wieder hinstellen
	_museum_dirty = true
