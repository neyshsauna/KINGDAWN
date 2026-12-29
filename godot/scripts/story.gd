extends Node3D
## Geschichte (nach Kingdawn 1.43):
##  Akt 1 – Eriks Tagebuch: Seite 1 in der Hütte → Seite 2 in der alten Ruine → Banditenkönig „Krähe“ →
##          Steinwächter in der Höhle → Urkeiler in der Wildnis → Herz des Berges (doppelte Barren).
##  Akt 3 – Die Krone von Kingdawn: Stadt → Thron → Dampfmaschine → Heer des Schwarzen Herzogs → König.

const PAGES := [
	["Der Anfang", "Wer das liest, wohnt jetzt in meiner Hütte. Ich heiße Erik und war der Schmied dieses Tals. Seit die Banditen gekommen sind, verschwinden Menschen. Ich habe Hinweise in der alten Ruine versteckt – falls mir etwas zustößt. Such dort nach meiner zweiten Seite. – E."],
	["Die Krähe", "Die Banditen gehorchen einem König, der sich „Krähe“ nennt. Er sucht das Herz des Berges – einen Kristall, der Eisen in der Glut doppelt wachsen lässt. In falschen Händen macht er ihn unbesiegbar. Ich gehe in sein Lager und hole mir zurück, was er mir gestohlen hat. Wenn ich nicht zurückkomme … sei mutiger als ich."],
	["Brief der Krähe", "(Ein Brief, den der Banditenkönig bei sich trug:) „Der Schmied ist uns entwischt und in die tiefe Höhle geflohen. Soll ihn der Steinwächter zermalmen – dann holen wir uns das Herz von seinem Leichnam.“"],
	["Im Bauch des Berges", "Ich habe das Herz gefunden, aber der Wächter hat mich schwer verletzt. Ich fliehe in die Wildnis. Dort jagt mich etwas Riesiges – ein Keiler, größer als jedes Tier, das ich je gesehen habe. Die Kraft des Herzens zieht ihn an. Vielleicht ist das mein letzter Eintrag."],
	["Das Erbe", "Du hast es geschafft. Bei dem Urkeiler lag Eriks Beutel – und darin das Herz des Berges, warm wie Glut. Erik hat das Tal nicht verlassen, er hat es beschützt bis zum Ende. Jetzt ist es dein Tal. (Belohnung: Herz des Berges – Schmelzofen und Fabrik liefern doppelte Barren.)"],
]
## Zufallswelt ohne Starthütte: Eriks Tagebuch liegt im Wrack-Lager
const PAGE1_CAMP := "Wer das liest, ist hier gestrandet wie ich damals. Ich heiße Erik und war der Schmied dieses Tals. Seit die Banditen gekommen sind, verschwinden Menschen. Ich habe Hinweise in der alten Ruine versteckt – falls mir etwas zustößt. Such dort nach meiner zweiten Seite. – E."
func _page_text(nr: int) -> String: return PAGE1_CAMP if nr == 1 and world.hut == null else String(PAGES[nr - 1][1])
func _stg(i: int) -> String: return "Lies Eriks Tagebuch (es liegt bei deinem Startplatz)" if i == 0 and world.hut == null else String(STG[i])
const STG := ["Lies Eriks Tagebuch in der Hütte", "Finde Eriks zweite Seite in der alten Ruine", "Besiege den Banditenkönig „Krähe“ in seinem Lager",
	"Stelle dich dem Steinwächter in der Höhle (Fackel mitnehmen!)", "Jage den Urkeiler in der Wildnis", "Eriks Geschichte ist abgeschlossen"]
const A2T := ["Akt 2: Baue ein Ruderboot (Werkbank: 20 Holz, 2 Fell)", "Akt 2: Rudere zur Nordmänner-Insel und besiege Jarl Ragnar"]
const A3T := ["Akt 3: Mach deine Siedlung zur Stadt", "Akt 3: Baue einen Thron", "Akt 3: Erforsche die Dampfmaschine", "Akt 3: Schlag den Schwarzen Herzog zurück!"]

var world
var st := 0
var pages: Array = []
var bosses := {}           # erledigte Bosse
var heart := false
var a3 := -1               # −1 = Akt 3 noch nicht begonnen
var a2_told := false
var island := Vector3.ZERO
var ruin := Vector3.ZERO
var bear_p := Vector3.ZERO
var page_objs := {}        # Seitennummer → Node3D in der Welt
var _t := 0.0
var _a3_warn := -1.0
var boss_bar: ProgressBar
var boss_lbl: Label
var lbl: Label

func setup(w) -> void:
	world = w
	var rng := RandomNumberGenerator.new(); rng.seed = 777 + world.world_seed
	ruin = _site(rng, 45.0, 75.0, 30.0)
	bear_p = _site(rng, 90.0, 135.0, 40.0)
	_build_ruin()
	var ic: Vector2 = world.ISLE_V if world.lake2 else world.LAKE
	island = Vector3(ic.x, world.h(ic.x, ic.y), ic.y)
	_build_island()
	var cl := CanvasLayer.new(); cl.layer = 2; add_child(cl)
	lbl = Label.new(); lbl.position = Vector2(16, 196)
	lbl.add_theme_font_size_override("font_size", 16); lbl.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK); lbl.add_theme_constant_override("outline_size", 6)
	cl.add_child(lbl)
	var bx := VBoxContainer.new(); bx.set_anchors_preset(Control.PRESET_CENTER_TOP); bx.position = Vector2(-260, 18); bx.custom_minimum_size = Vector2(520, 0)
	cl.add_child(bx)
	var UT = load("res://scripts/ui_theme.gd")
	boss_lbl = Label.new(); boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; boss_lbl.add_theme_font_size_override("font_size", 22)
	boss_lbl.add_theme_font_override("font", UT.font_title()); boss_lbl.add_theme_color_override("font_color", UT.GOLD)
	boss_lbl.add_theme_color_override("font_outline_color", Color.BLACK); boss_lbl.add_theme_constant_override("outline_size", 6); bx.add_child(boss_lbl)
	boss_bar = ProgressBar.new(); boss_bar.custom_minimum_size = Vector2(520, 16); boss_bar.show_percentage = false
	boss_bar.add_theme_stylebox_override("fill", UT.bar_fill("boss")); boss_bar.custom_minimum_size = Vector2(520, 18); bx.add_child(boss_bar)
	bx.visible = false; boss_bar.set_meta("box", bx)

func _site(rng: RandomNumberGenerator, r0: float, r1: float, avoid: float) -> Vector3:
	for k in 4000:
		var a := rng.randf() * TAU; var r := rng.randf_range(r0, r1)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var y: float = world.h(p.x, p.z)
		if y < world.WATER_H + 1.5 or y > 12.0 or world.in_lake(p, 8.0): continue
		var g := Vector2(world.h(p.x + 1, p.z) - world.h(p.x - 1, p.z), world.h(p.x, p.z + 1) - world.h(p.x, p.z - 1)).length() * 0.5
		if g > 0.35: continue
		var ok := true
		for pl in world.realm.places:
			if (pl["pos"] as Vector3).distance_to(p) < maxf(avoid + 15.0, float(pl.get("rad", 0.0)) + 30.0): ok = false
		for cp in world.creatures.camps:
			if Vector2(cp["pos"].x, cp["pos"].z).distance_to(Vector2(p.x, p.z)) < avoid: ok = false
		if not ok: continue
		p.y = y
		return p
	return Vector3(60, world.h(60, -60), -60)

## Alte Ruine: zerbrochene Mauern, Säulen, Geröll
func _build_ruin() -> void:
	var n := Node3D.new(); n.name = "Ruine"; add_child(n)
	world.clear_area(ruin, 10.0)
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/paint.gdshader")
	sm.set_shader_parameter("col", Color(0.66, 0.63, 0.57)); sm.set_shader_parameter("moss", 0.6)
	var rng := RandomNumberGenerator.new(); rng.seed = 31
	var walls := [[Vector3(-4, 0, -4), Vector3(8, 2.6, 0.7), 0.0], [Vector3(-4.3, 0, 0), Vector3(0.7, 1.7, 7.0), 0.0],
		[Vector3(3.5, 0, -1.5), Vector3(0.7, 3.2, 4.0), 0.0], [Vector3(1.5, 0, 3.8), Vector3(3.0, 1.1, 0.7), 0.0]]
	for wl in walls:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = wl[1]; bm.material = sm; mi.mesh = bm
		var p: Vector3 = ruin + wl[0]
		p.y = world.h(p.x, p.z) + (wl[1] as Vector3).y * 0.5 - 0.3
		mi.position = p; mi.rotation = Vector3(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.1, 0.1), rng.randf_range(-0.04, 0.04)); n.add_child(mi)
		var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = wl[1]; cs.shape = bs; b.add_child(cs)
		b.transform = mi.transform; n.add_child(b)
	for k in 4:
		var cp := ruin + Vector3(-2.0 + k * 1.6, 0, -2.6)
		var hgt: float = [3.6, 1.4, 2.6, 0.9][k]
		var cm := CylinderMesh.new(); cm.top_radius = 0.32; cm.bottom_radius = 0.38; cm.height = hgt; cm.material = sm
		var mi := MeshInstance3D.new(); mi.mesh = cm; mi.position = Vector3(cp.x, world.h(cp.x, cp.z) + hgt * 0.5 - 0.1, cp.z); n.add_child(mi)
	for k in 7:
		var rp := ruin + Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5))
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(rng.randf_range(0.4, 0.9), rng.randf_range(0.3, 0.6), rng.randf_range(0.4, 0.9)); bm.material = sm
		mi.mesh = bm; mi.position = Vector3(rp.x, world.h(rp.x, rp.z) + 0.15, rp.z); mi.rotation = Vector3(rng.randf(), rng.randf() * TAU, rng.randf()); n.add_child(mi)
	load("res://scripts/merge.gd").merge(n)
	world.add_obstacle(ruin, 5.5)

## Nordmänner-Lager: Langhaus (Zelt), Feuer, Banner, Palisaden-Reste
## Nordmänner-Dorf: großes Langhaus des Jarls, zwei Wohnhäuser, Palisade mit Tor und Türmen, Steg mit Langschiff,
## zweites Schiff am Strand, Runenstein, Trockengestelle, Waffenständer, Fackeln. (Alte Welten: kleines Lager.)
var isle_root: Node3D
func _iso(lp: Vector3) -> Vector3:   # lokale Inselkoordinate → Welt (y auf Boden)
	var w: Vector3 = island + _ib * Vector3(lp.x, 0, lp.z)
	w.y = world.h(w.x, w.z)
	return w
var _ib := Basis()
func _iput(n: Node3D, lp: Vector3, ry := 0.0, dy := 0.0) -> Node3D:
	var w := _iso(lp)
	isle_root.add_child(n); n.global_position = w + Vector3(0, dy, 0); n.global_rotation.y = _ib.get_euler().y + ry
	return n

func _build_island() -> void:
	if not world.lake2: return _build_island_old()
	var N := load("res://scripts/norse.gd")
	var land := Vector3(-island.x, 0, -island.z).normalized()          # Richtung Landestelle (zum Start hin)
	_ib = Basis(Vector3.UP, atan2(land.x, land.z))
	isle_root = Node3D.new(); isle_root.name = "Nordinsel"; add_child(isle_root); isle_root.global_position = island
	world.clear_area(island, 16.0)
	# Küste in Richtung Landestelle suchen
	var shore := 14.0
	while shore < 40.0 and world.h(_iso(Vector3(0, 0, shore)).x, _iso(Vector3(0, 0, shore)).z) > world.WATER_H + 0.1: shore += 0.5
	# Häuser
	for hd in [[Vector3(-4.5, 0, -3.0), 0.0, 16.0, 7.5, true], [Vector3(6.5, 0, -4.5), 0.12, 10.0, 5.5, false], [Vector3(7.5, 0, 5.0), PI / 2 + 0.1, 9.0, 5.0, false]]:
		var lh: Node3D = N.longhouse(hd[2], hd[3], hd[4])
		var lp: Vector3 = hd[0]
		var top := -1e9
		for o in [Vector3(-2, 0, -4), Vector3(2, 0, -4), Vector3(-2, 0, 4), Vector3(2, 0, 4)]:
			var q := _iso(lp + Basis(Vector3.UP, hd[1]) * o); top = maxf(top, q.y)
		_iput(lh, lp, hd[1]); lh.global_position.y = top + 0.1
		if world.vox:   # Würfelstil: Boden unter dem Langhaus auf eine Blockhöhe ebnen statt über dem tiefen Hangteil zu schweben
			var lc := _iso(lp); lh.global_position.y = world.level_here(lc.x, lc.z, maxf(hd[2], hd[3]) * 0.5 + 0.8)
		var wc := _iso(lp)
		world.no_grass(wc, Vector2(hd[3] / 2 + 0.6, hd[2] / 2 + 0.6), _ib.get_euler().y + hd[1])
		var ax: Vector3 = (_ib * Basis(Vector3.UP, hd[1])) * Vector3(0, 0, 1)
		for k in range(-2, 3): world.add_obstacle(wc + ax * (hd[2] / 5.0) * k, hd[3] * 0.55)
	# Palisade mit Tor zur Landestelle, Tortürme
	var R := 13.0
	for k in 24:
		var a := TAU * k / 24.0
		if absf(wrapf(a, -PI, PI)) < 0.33: continue
		var lp := Vector3(sin(a) * R, 0, cos(a) * R)
		var seg: Node3D = load("res://scripts/pieces.gd").palisade()
		_iput(seg, lp, a + PI / 2, -0.35)
		seg.scale.x = 1.05
		var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(3.6, 3.0, 0.5)
		cs.shape = bs; cs.position.y = 1.5; body.add_child(cs); seg.add_child(body)
	for sx in [-1.0, 1.0]:
		var tw: Node3D = load("res://scripts/pieces.gd").tower()
		_iput(tw, Vector3(sx * 3.9, 0, R + 0.4), 0.0, -0.2)
		world.add_obstacle(_iso(Vector3(sx * 3.9, 0, R + 0.4)), 1.8)
		var tc: Node3D = load("res://scripts/pieces.gd").torch(false); _iput(tc, Vector3(sx * 2.6, 0, R + 1.6))
	var wt: Node3D = load("res://scripts/pieces.gd").tower(); _iput(wt, Vector3(-9.0, 0, -8.5)); world.add_obstacle(_iso(Vector3(-9.0, 0, -8.5)), 1.8)
	# Platz: großes Feuer, Kessel, Runenstein, Banner, Fackeln
	var fire: Node3D = load("res://scripts/pieces.gd").campfire(); _iput(fire, Vector3(1.0, 0, 6.5)); fire.scale = Vector3.ONE * 1.5
	world.add_obstacle(_iso(Vector3(1.0, 0, 6.5)), 1.0)
	var caul: Node3D = load("res://scripts/pieces.gd").fit("res://assets/props/Cauldron.gltf", 0.9, 0.9); _iput(caul, Vector3(2.6, 0, 7.6))
	var rs: Node3D = N.runestone(); _iput(rs, Vector3(5.5, 0, R + 4.5), 0.4); world.add_obstacle(_iso(Vector3(5.5, 0, R + 4.5)), 0.9)
	for t in [Vector3(-2.5, 0, 9.5), Vector3(4.0, 0, 3.0), Vector3(-8.5, 0, 6.0)]:
		var tc: Node3D = load("res://scripts/pieces.gd").torch(false); _iput(tc, t)
	for bp in [Vector3(-1.6, 0, 5.6), Vector3(-7.4, 0, 5.6)]:
		var pole: MeshInstance3D = N._cyl(0.06, 4.0, "dark", Vector3(0, 2.0, 0)); var bn := Node3D.new(); bn.add_child(pole)
		var q := QuadMesh.new(); q.size = Vector2(0.9, 1.6)
		var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.55, 0.1, 0.07); fm.cull_mode = BaseMaterial3D.CULL_DISABLED; q.material = fm
		var fl := MeshInstance3D.new(); fl.mesh = q; fl.position = Vector3(0.5, 3.1, 0); bn.add_child(fl)
		_iput(bn, bp)
	# Handwerk: Trockengestelle, Waffenständer, Fässer, Kisten
	_iput(N.drying_rack(), Vector3(-9.5, 0, 1.0), 1.2)
	_iput(N.drying_rack(), Vector3(9.5, 0, -0.5), -1.3)
	_iput(N.weapon_rack(), Vector3(-1.0, 0, 7.8), PI)
	_iput(N.weapon_rack(), Vector3(9.0, 0, 9.6), -0.8)
	var props := [["Barrel", Vector3(-8.6, 0, 3.4), 0.7], ["Barrel", Vector3(-9.3, 0, 4.1), 0.7], ["Crate_Wooden", Vector3(4.2, 0, 10.5), 0.9],
		["Crate_Wooden", Vector3(5.0, 0, 11.1), 0.8], ["Barrel", Vector3(1.5, 0, shore - 1.5), 0.7], ["Crate_Wooden", Vector3(-1.4, 0, shore - 2.0), 0.9]]
	for pr in props:
		var o: Node3D = load("res://scripts/pieces.gd").fit("res://assets/props/%s.gltf" % pr[0], pr[2], pr[2]); _iput(o, pr[1], randf() * TAU)
	# Steg und Langschiffe
	var jt: Node3D = load("res://scripts/pieces.gd").jetty()
	_iput(jt, Vector3(0, 0, shore + 2.5), 0.0); jt.global_position.y = world.WATER_H + 0.12
	var ship: Node3D = N.longship(true)
	_iput(ship, Vector3(3.6, 0, shore + 7.0), 0.05); ship.global_position.y = world.WATER_H - 0.35
	var ship2: Node3D = N.longship(false)
	_iput(ship2, Vector3(-11.0, 0, shore - 1.0), -0.9); ship2.global_position.y = world.WATER_H - 0.05; ship2.rotation.x = -0.04
	world.add_obstacle(_iso(Vector3(-11.0, 0, shore - 1.0)), 3.0)
	load("res://scripts/merge.gd").merge(isle_root)
	for m in isle_root.find_children("*", "GeometryInstance3D", true, false):
		if (m as GeometryInstance3D).visibility_range_end > 0.0: continue   # eigene Nah-Fassung (vox_items) behalten
		(m as GeometryInstance3D).visibility_range_end = 230.0
	# Fackel-/Feuerlichter nur aus der Nähe (Handy: Lichter sind teuer)
	for l in isle_root.find_children("*", "Light3D", true, false):
		(l as Light3D).distance_fade_enabled = true; (l as Light3D).distance_fade_begin = 45.0; (l as Light3D).distance_fade_length = 10.0
	for pz in isle_root.find_children("*", "CPUParticles3D", true, false):
		(pz as GeometryInstance3D).visibility_range_end = 90.0

## Spawnplätze der Nordmänner (lokal) und des Jarls
const NORSE_AT := [Vector3(-3.0, 0, 14.5), Vector3(3.0, 0, 14.5), Vector3(3.0, 0, 5.0), Vector3(-1.5, 0, 8.5), Vector3(5.0, 0, 8.0),
	Vector3(-8.0, 0, 2.5), Vector3(8.0, 0, 1.0), Vector3(1.5, 0, 17.5), Vector3(-2.5, 0, 18.0), Vector3(-6.0, 0, 9.5)]

func _build_island_old() -> void:
	var n: Node3D = world.creatures._camp_props(island)
	n.name = "Nordinsel"
	var pole := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.06; cm.bottom_radius = 0.07; cm.height = 4.5
	var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.4, 0.27, 0.15); cm.material = wm; pole.mesh = cm; pole.position = Vector3(2.5, 2.25, -2.5); n.add_child(pole)
	var flag := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(1.4, 0.9)
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.15, 0.25, 0.6); fm.cull_mode = BaseMaterial3D.CULL_DISABLED; q.material = fm
	flag.mesh = q; flag.position = Vector3(3.2, 4.0, -2.5); n.add_child(flag)
	for k in 9:
		var a := TAU * k / 9.0
		if k == 2: continue                                  # Lücke zum Anlanden
		var pp := Vector3(cos(a), 0, sin(a)) * 6.5
		var post := MeshInstance3D.new(); var pm := CylinderMesh.new(); pm.top_radius = 0.12; pm.bottom_radius = 0.16; pm.height = 1.8; pm.material = wm
		post.mesh = pm; post.position = pp + Vector3(0, world.h(island.x + pp.x, island.z + pp.z) - island.y + 0.7, 0); n.add_child(post)

func _spawn_norse() -> void:
	if bosses.has("jarl"): return
	for c in world.creatures.list:
		if c.kind in ["nordmann", "jarl"]: return
	if not world.lake2:
		for k in 5:
			var a := TAU * k / 5.0 + 0.3
			var p := island + Vector3(cos(a), 0, sin(a)) * 3.5
			p.y = world.h(p.x, p.z)
			world.creatures.spawn("nordmann", p)
		var j0 = world.creatures.spawn("jarl", island + Vector3(0, 0, -1.5))
		j0.set_meta("boss", "jarl")
		return
	for lp in NORSE_AT:
		var p := _iso(lp)
		if p.y < world.WATER_H + 0.3: continue
		var n = world.creatures.spawn("nordmann", p)
		n.home = p
	var jp := _iso(Vector3(-4.5, 0, 7.2))
	var j = world.creatures.spawn("jarl", jp)
	j.home = jp
	j.set_meta("boss", "jarl")

# ---------- Tagebuchseiten ----------
func _page_pos(nr: int) -> Vector3:
	match nr:
		1: return world.start_xf() * Vector3(0, 0.05, 0.35)
		2: return Vector3(ruin.x + 1.0, world.h(ruin.x + 1.0, ruin.z - 1.0) + 0.05, ruin.z - 1.0)
	return Vector3.INF

func _make_page(nr: int, at: Vector3) -> void:
	if page_objs.has(nr) or nr in pages: return
	var g := Node3D.new(); add_child(g); g.global_position = at
	var cover := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.46, 0.08, 0.34)
	var m1 := StandardMaterial3D.new(); m1.albedo_color = Color(0.35, 0.2, 0.09); bm.material = m1; cover.mesh = bm; cover.position.y = 0.04; g.add_child(cover)
	var pg := MeshInstance3D.new(); var pm := BoxMesh.new(); pm.size = Vector3(0.42, 0.02, 0.3)
	var m2 := StandardMaterial3D.new(); m2.albedo_color = Color(0.95, 0.9, 0.78); m2.emission_enabled = true; m2.emission = Color(1, 0.9, 0.6); m2.emission_energy_multiplier = 0.4
	pm.material = m2; pg.mesh = pm; pg.position.y = 0.09; g.add_child(pg)
	var l := OmniLight3D.new(); l.light_color = Color(1, 0.85, 0.5); l.light_energy = 0.8; l.omni_range = 2.5; l.position.y = 0.5; g.add_child(l)
	page_objs[nr] = g

func page_near(pos: Vector3) -> int:
	for nr in page_objs:
		var d: Vector3 = (page_objs[nr] as Node3D).global_position - pos; d.y = 0
		if d.length() < 1.5: return nr
	return -1

func read_page(nr: int) -> void:
	if page_objs.has(nr): page_objs[nr].queue_free(); page_objs.erase(nr)
	if not (nr in pages): pages.append(nr)
	st = maxi(st, nr)
	world.sound.play("page")
	show_page(nr)
	if st >= 5 and not heart:
		heart = true
	_spawn_stage()

func show_page(nr: int) -> void:
	var ui = world.ui
	var panel := PanelContainer.new(); panel.add_theme_stylebox_override("panel", ui.box(Color(0.93, 0.87, 0.72, 0.98), Color(0.45, 0.3, 0.15), 10, 3))
	panel.custom_minimum_size = Vector2(760, 0); ui.add_child(panel)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); panel.add_child(v)
	v.add_child(ui.lbl("Eriks Tagebuch · Seite %d/5 – %s" % [nr, PAGES[nr - 1][0]], 24, Color(0.35, 0.18, 0.05)))
	var t: Label = ui.lbl(_page_text(nr), 19, Color(0.18, 0.12, 0.06)); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size = Vector2(720, 0); v.add_child(t)
	v.add_child(ui.lbl(("Nächstes Ziel: " + _stg(mini(5, st))) if st < 5 else "Geschichte abgeschlossen!", 17, Color(0.3, 0.2, 0.5)))
	var ok := Button.new(); ok.text = "Weiter"; ok.custom_minimum_size = Vector2(0, 50); v.add_child(ok)
	ui.open = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.modal = panel
	ok.pressed.connect(func(): panel.queue_free(); ui.open = false; ui._cap(true))
	await get_tree().process_frame
	if is_instance_valid(panel): panel.position = (ui.get_viewport().get_visible_rect().size - panel.size) / 2.0

## Was für die aktuelle Stufe in der Welt liegen/leben muss
func _spawn_stage() -> void:
	if st == 0: _make_page(1, _page_pos(1))
	if st == 1: _make_page(2, _page_pos(2))
	if st == 2 and not bosses.has("kraehe") and not _boss_alive("kraehe"):
		var cp: Vector3 = world.creatures.camps[0]["pos"] if world.creatures.camps.size() > 0 else ruin
		var b = world.creatures.spawn("kraehe", Vector3(cp.x + 1.5, world.h(cp.x + 1.5, cp.z), cp.z))
		b.set_meta("boss", "kraehe")
	if st == 4 and not bosses.has("urkeiler") and not _boss_alive("urkeiler"):
		var b = world.creatures.spawn("urkeiler", bear_p)
		b.set_meta("boss", "urkeiler")

func _boss_alive(id: String) -> bool:
	for c in world.creatures.list:
		if c.get_meta("boss", "") == id and c.alive(): return true
	return false

## Höhle betreten: in Höhle 0 wartet der Steinwächter (Stufe 3), in Höhle 1 der Skelett-Lich
func on_cave(i: int) -> void:
	if i == 1 and not bosses.has("lich") and not _boss_alive("lich"):
		var c1: Vector3 = world.caves.caves[1]["c"]
		var l = world.creatures.spawn("lich", c1 + Vector3(0, 0, -8.0))
		l.cave = 1; l.burn = false; l.home = c1 + Vector3(0, 0, -8.0); l.set_meta("boss", "lich")
		world.toast("Ein Skelett-Lich ist erschienen! Er ist stark – aber wertvoll.")
	if i == 0 and st == 3 and not bosses.has("steinwaechter") and not _boss_alive("steinwaechter"):
		var c: Vector3 = world.caves.caves[0]["c"]
		var b = world.creatures.spawn("steinwaechter", c + Vector3(0, 0, -8.0))
		b.cave = 0; b.home = c + Vector3(0, 0, -8.0); b.set_meta("boss", "steinwaechter")

func on_death(c, _by) -> void:
	var id: String = c.get_meta("boss", "")
	if id == "": return
	bosses[id] = true
	var at: Vector3 = c.global_position
	match id:
		"kraehe":
			world.toast("Der Banditenkönig Krähe ist besiegt! Er trug einen Brief bei sich …")
			_drop_page(3, at)
		"steinwaechter":
			world.toast("Der Steinwächter zerfällt! +8 Obsidian, +8 Golderz. Dazwischen liegt eine Tagebuchseite …")
			_drop_page(4, at)
		"urkeiler":
			world.toast("Der Urkeiler ist besiegt! Bei ihm liegt Eriks Beutel …")
			_drop_page(5, at)
		"jarl":
			_banner("Sieg!", "Jarl Ragnar ist besiegt! Die Nordmänner geben die Insel auf. +150 Münzen, +3 Gold.")
		"herzog":
			a3 = 4
			# Web a3Win: 500 Münzen, 5 Goldbarren, 100 Ruhm, kein Titel – den gibt es nur am Thron (150 Münzen + 3 Barren sind schon seine Beute)
			world.surv.add("coin", 350); world.surv.add("gbar", 2); world.realm.fame += 100
			_banner("Sieg!", "Der Schwarze Herzog ist besiegt! +500 Münzen, +5 Goldbarren, +100 Ruhm." + (" Lass dich an deinem Thron krönen." if world.realm.rank < 5 else ""))
	world.surv.save_game()

func _drop_page(nr: int, at: Vector3) -> void:
	var y: float = at.y + 0.05
	_make_page(nr, Vector3(at.x, y, at.z))

# ---------- Akt 3 ----------
func _a3_tick() -> void:
	if st >= 5 and not a2_told:
		a2_told = true
		_banner("Akt 2: Die Nordmänner", "Fischer erzählen von einer Insel im großen See – dort hausen Nordmänner mit ihrem Jarl. Bau dir an der Werkbank ein Ruderboot.")
	if a3 < 0:
		if st >= 5 and bosses.has("jarl"):
			a3 = 0
			_banner("Akt 3: Die Krone von Kingdawn", "Ein Bote bringt schlechte Nachricht: Der Schwarze Herzog will das ganze Tal unterwerfen. Mach deine Siedlung stark genug, um ihm zu trotzen.")
		return
	if a3 == 0 and world.settlers.stage >= 4:
		a3 = 1; world.toast("Deine Siedlung ist eine Stadt! Jetzt braucht sie einen Herrschersitz – bau einen Thron.")
	elif a3 == 1 and world.build.find_any(35):
		a3 = 2; world.toast("Der Thron steht. Mit der Kraft der Dampfmaschine kannst du dich rüsten – erforsche sie.")
	elif a3 == 2 and world.research.has("steam"):
		a3 = 3; _a3_warn = 60.0
		_banner("Der Schwarze Herzog marschiert!", "In einer Minute steht sein Heer vor deiner Stadt. Besetze Mauern und Türme!")
	elif a3 == 3 and _a3_warn > 0.0:
		_a3_warn -= 1.0
		if _a3_warn <= 0.0: _army()
	elif a3 == 3 and _a3_warn <= 0.0 and not _boss_alive("herzog") and not bosses.has("herzog"):
		_a3_warn = 300.0
		world.toast("Der Herzog ist entkommen und sammelt neue Truppen – in 5 Minuten greift er wieder an.")

func _army() -> void:
	var base: Vector3 = world.settlers.base()
	var a := randf() * TAU
	var from := base + Vector3(cos(a), 0, sin(a)) * 70.0
	from.x = clampf(from.x, -150, 150); from.z = clampf(from.z, -150, 150)
	world.toast("Das Heer des Schwarzen Herzogs greift an!")
	world.sound.play("growl", from)
	for k in 9:
		var p := from + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
		p.y = world.h(p.x, p.z)
		var c = world.creatures.spawn("herzog" if k == 0 else "soeldner", p)
		c.raid = true
		if k == 0: c.set_meta("boss", "herzog")

func _banner(title: String, text: String) -> void:
	world.toast(title + " – " + text)
	world.sound.ui("open")

# ---------- Anzeige ----------
func target() -> Variant:
	match st:
		0: return world.start_xf().origin
		1: return ruin
		2: return world.creatures.camps[0]["pos"] if world.creatures.camps.size() > 0 else null
		3: return world.caves.caves[0]["door"] if world.caves.caves.size() > 0 else null
		4: return bear_p
	if not bosses.has("jarl"): return island
	return null

func line() -> String:
	if world.diplomacy and world.diplomacy.war_mode: return "Kriegsmodus: Erobere alle feindlichen Festungen (%d/%d)" % [world.realm.own_f(), world.diplomacy._forts()]
	if st < 5: return "Geschichte: " + _stg(st)
	if not bosses.has("jarl"): return A2T[1 if world.surv.owns("boat") else 0]
	if a3 >= 0 and a3 < 4: return A3T[a3]
	return ""

func _process(dt: float) -> void:
	# Boss-Leiste: nächster Boss in 35 m
	var bx: Control = boss_bar.get_meta("box")
	var best = null
	var pp: Vector3 = world.player.global_position
	for c in world.creatures.list:
		if c.get_meta("boss", "") != "" and c.alive() and c.global_position.distance_to(pp) < 25.0: best = c
	bx.visible = best != null and world.ui.visible
	if best:
		boss_lbl.text = "%s  ·  %d/%d" % [best.spec["nm"], maxi(0, int(best.hp)), int(best.max_hp)]
		boss_bar.max_value = best.max_hp; boss_bar.value = maxf(0.0, best.hp)
	_t += dt
	if _t < 1.0: return
	_t = 0.0
	lbl.text = line().replace("Geschichte: ", "")
	_a3_tick()

func save_state() -> Dictionary:
	return {"st": st, "pages": pages, "bosses": bosses, "heart": heart, "a3": a3, "a2": a2_told}

func load_state(d: Dictionary) -> void:
	st = int(d.get("st", 0)); pages = d.get("pages", []).map(func(x): return int(x)); bosses = d.get("bosses", {})
	heart = bool(d.get("heart", false)); a3 = int(d.get("a3", -1)); a2_told = bool(d.get("a2", false))
	for nr in page_objs.keys(): page_objs[nr].queue_free()
	page_objs.clear()

## Nach dem Laden bzw. beim Start: Welt passend zur Stufe füllen
func start() -> void:
	_spawn_stage()
	_spawn_norse()
	# heruntergefallene Seiten, die noch nicht gelesen wurden (Boss tot, Seite liegt)
	if st == 2 and bosses.has("kraehe"): _make_page(3, world.creatures.camps[0]["pos"] + Vector3(1.5, 0.05, 0))
	if st == 3 and bosses.has("steinwaechter"): _make_page(4, world.caves.caves[0]["c"] + Vector3(0, 0.05, -8.0))
	if st == 4 and bosses.has("urkeiler"): _make_page(5, bear_p + Vector3(0, 0.05, 0))
