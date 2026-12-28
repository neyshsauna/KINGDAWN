extends RefCounted
class_name VoxChar
## Würfelfiguren (26.12.): Körper aus Würfeln (0,055 m), jeder Würfel fest an einem Knochen des vorhandenen PK-Skeletts.
## Alle Animationen (Laufen, Hacken, Schwert, Bogen, Reiten …) und Werkzeug-Knochen bleiben, nur das Aussehen ist neu.
## Raster: x = links(+)/rechts(−), y = hoch, z = vorn(+). Füße bei y = 0, Kopf oben bei ~1,65 m (vor Größe sc).

const PX := 0.055
const SKIN := [Color(0.95, 0.78, 0.62), Color(0.88, 0.68, 0.52), Color(0.76, 0.55, 0.38), Color(0.56, 0.38, 0.25), Color(0.38, 0.25, 0.17)]
const HAIRC := [Color(0.12, 0.09, 0.07), Color(0.26, 0.16, 0.1), Color(0.45, 0.28, 0.15), Color(0.72, 0.56, 0.3), Color(0.62, 0.28, 0.14), Color(0.6, 0.6, 0.6)]
const EYES := [Color(0.25, 0.38, 0.6), Color(0.32, 0.22, 0.13), Color(0.28, 0.46, 0.3), Color(0.42, 0.45, 0.48)]   # blau, braun, grün, grau
## Baukasten (Charakter-Erstellung, 27.12.): Frisuren, Bärte, Körperbau, Kleidungsfarben
const FRISUREN := ["kurz", "seite", "lang", "zopf", "locken", "dutt", "irokese", "glatze"]
const BAERTE := ["", "stoppeln", "schnauz", "kinn", "voll", "lang"]
const KLEID := [Color(0.62, 0.55, 0.42), Color(0.55, 0.2, 0.17), Color(0.22, 0.34, 0.55), Color(0.27, 0.42, 0.24), Color(0.45, 0.3, 0.52), Color(0.68, 0.52, 0.2), Color(0.3, 0.3, 0.32), Color(0.85, 0.82, 0.74)]
const STEEL := Color(0.62, 0.64, 0.68)
const CHAIN := Color(0.5, 0.52, 0.55)
static var _mat: StandardMaterial3D
static var _knochen := {}   # Name → [Nummer, Versatz zur Vorlage]
static var _skin: Skin

## Figur bauen bzw. neu einkleiden. p = PK-Optionen (pk, sc, hue, skin, hair, seed), st = Ausrüstung (arm, hat, coat, boot, shb, c1, c2)
static func make(skel: Skeleton3D, p: Dictionary, st := {}) -> MeshInstance3D:
	for n in skel.get_children():
		if String(n.name) == "VoxBody": skel.remove_child(n); n.queue_free()
	if _knochen.is_empty():   # alle Figuren haben dasselbe Skelett: Ruhelagen und Bindung einmal lesen, danach ohne Knoten bauen
		_skin = Skin.new()
		for i in skel.get_bone_count():
			var bn := skel.get_bone_name(i); var g := skel.get_bone_global_rest(i)
			var off: Vector3 = g.origin - REF[bn] if REF.has(bn) else Vector3.ZERO
			if bn.begins_with("thigh") or bn.begins_with("shin") or bn.begins_with("foot"): off.y = 0.0   # Füße bleiben am Boden
			_knochen[bn] = [i, off]; _skin.add_named_bind(bn, g.affine_inverse())
	var mi := MeshInstance3D.new(); mi.name = "VoxBody"; mi.layers = 1 | 512   # 512: Hauslicht (house._licht)
	mi.skin = _skin
	if _mat == null:
		_mat = StandardMaterial3D.new(); _mat.vertex_color_use_as_albedo = true; _mat.vertex_color_is_srgb = true; _mat.roughness = 0.9
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	skel.add_child(mi); mi.skeleton = NodePath("..")
	mi.set_meta("sicht", 160.0)   # weiter weg blenden creatures.gd/settlers.gd Figuren ganz aus
	Nah.add([mi], _netz.bind(p.duplicate(), st.duplicate()))
	return mi

## Läuft im Hintergrund-Faden (nah.gd): nur feste Daten, keine Knoten
static func _netz(p: Dictionary, st: Dictionary) -> Array:
	var v := {}   # Vector3i → [Farbe, Knochenname]
	_body(v, _outfit(p, st))
	return [_mesh(v)]

# ---------- Aussehen aus Rolle/Modell + Ausrüstung ----------
static func _outfit(p: Dictionary, st: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new(); rng.seed = int(p.get("seed", 1))
	var pk := String(p.get("pk", "Hunter"))
	var hue := 0.0 if p.get("hue") == null else float(p["hue"]) / 360.0
	var tint := func(c: Color) -> Color: return Color.from_hsv(fposmod(c.h + hue, 1.0), c.s, c.v) if hue != 0.0 else c
	var o := {"skin": SKIN[rng.randi() % 3] if p.get("skin") == null else (p["skin"] as Color),
		"hair": HAIRC[rng.randi() % HAIRC.size()] if p.get("hair") == null else (p["hair"] as Color),
		"hairst": ["kurz", "kurz", "seite", "lang", "glatze"][rng.randi() % 5], "beard": rng.randf() < 0.45 and pk != "Queen" and pk != "Elf_Archer",
		"shirt": tint.call(Color(0.78, 0.71, 0.56)), "vest": null, "pants": tint.call(Color(0.36, 0.33, 0.24)), "boot": Color(0.33, 0.22, 0.14),
		"belt": Color(0.24, 0.15, 0.09), "sleeve": true, "skirt": null, "apron": null, "hat": "", "helm": "", "armor": "", "tabard": null, "tab2": null,
		"robe": null, "trim": null, "mask": null, "ears": false, "short": false, "cape": null}
	if p.has("hairst"): o["hairst"] = String(p["hairst"])
	if p.has("beardst"): o["beard"] = String(p["beardst"]) == "voll"; o["beardst"] = String(p["beardst"])
	if p.has("eyes"): o["eyes"] = EYES[clampi(int(p["eyes"]), 0, EYES.size() - 1)]
	o["build"] = int(p.get("build", 1)); o["female"] = p.get("female", false)
	match pk:
		"Spieler":   # eigene Figur aus dem Baukasten: schlichte Tunika in der gewählten Farbe, Hose, Gürtel, Wickelschuhe
			var kc: Color = KLEID[clampi(int(p.get("cloth", 0)), 0, KLEID.size() - 1)]
			o["shirt"] = kc; o["pants"] = Color(0.34, 0.28, 0.2) if kc.v > 0.3 else Color(0.4, 0.33, 0.24); o["boot"] = Color(0.36, 0.24, 0.15)
			if o["female"]: o["skirt"] = kc.darkened(0.12); o["skirt_y"] = 3
			var z := int(st.get("z", 2))   # Fortschrittsstufe (fortschritt-design.md): 0 Lumpen … 4 Samt, Pelz, Gold
			o["zustand"] = z
			if z == 0:
				var fade := kc.lerp(Color(0.5, 0.45, 0.37), 0.55)
				o["shirt"] = fade; o["pants"] = Color(0.42, 0.36, 0.28); o["belt"] = Color(0.6, 0.5, 0.32); o["boot"] = Color(0.56, 0.49, 0.37)
				if o["female"]: o["skirt"] = fade.darkened(0.1)
			elif z == 1:
				o["shirt"] = kc.lerp(Color(0.74, 0.68, 0.55), 0.35); o["belt"] = Color(0.36, 0.24, 0.14)
				if o["female"]: o["skirt"] = (o["shirt"] as Color).darkened(0.12)
			elif z >= 3:
				o["shirt"] = Color.from_hsv(kc.h, minf(kc.s * 1.18, 1.0), kc.v); o["tallboot"] = true; o["boot"] = Color(0.26, 0.17, 0.1)
				o["saum"] = st.get("c1", Color(0.85, 0.7, 0.3)) if z == 3 else Color(0.86, 0.68, 0.26)
				if z == 4: o["cape"] = st.get("c1", Color(0.5, 0.1, 0.12)); o["pelz"] = true; o["hat"] = "krone"
		"Hunter", "Elf_Archer":
			o["shirt"] = tint.call(Color(0.32, 0.45, 0.24)); o["pants"] = Color(0.38, 0.29, 0.18); o["vest"] = Color(0.42, 0.28, 0.16)
			if pk == "Elf_Archer": o["ears"] = true; o["hat"] = "kapuze"; o["hoodc"] = Color(0.24, 0.36, 0.2); o["hairst"] = "lang"; o["hair"] = Color(0.82, 0.7, 0.42)
		"Blacksmith":
			o["shirt"] = tint.call(Color(0.62, 0.52, 0.4)); o["apron"] = Color(0.3, 0.2, 0.13); o["sleeve"] = false; o["beard"] = true
		"Queen":
			o["skirt"] = tint.call(Color(0.62, 0.22, 0.2)); o["shirt"] = Color(0.88, 0.84, 0.74); o["vest"] = tint.call(Color(0.5, 0.16, 0.15)); o["hairst"] = "zopf"; o["beard"] = false
		"Knight":   # Wache: Kettenhemd, Wappenrock, Eisenhut
			o["armor"] = "kette"; o["tabard"] = Color(0.2, 0.3, 0.6); o["tab2"] = Color(0.9, 0.78, 0.3); o["helm"] = "eisenhut"
		"Knight_01", "Knight_03", "Paladin":
			o["armor"] = "platte"; o["tabard"] = Color(0.6, 0.15, 0.13) if pk != "Paladin" else Color(0.92, 0.9, 0.84); o["tab2"] = Color(0.92, 0.8, 0.3); o["helm"] = "topfhelm"
		"Knight_02":
			o["armor"] = "platte"; o["helm"] = "topfhelm"; o["tabard"] = null
		"King":
			o["robe"] = Color(0.55, 0.1, 0.12); o["trim"] = Color(0.95, 0.93, 0.88); o["hat"] = "krone"; o["beard"] = true; o["cape"] = Color(0.55, 0.1, 0.12)
		"Poacher", "Scavenger", "Thug":
			o["shirt"] = tint.call(Color(0.28, 0.25, 0.22)); o["pants"] = Color(0.22, 0.2, 0.18); o["vest"] = Color(0.32, 0.22, 0.14); o["mask"] = Color(0.18, 0.16, 0.15); o["hat"] = "kapuze" if rng.randf() < 0.5 else ""
		"Army_Footman_Red", "Army_Knight_Red", "Army_Captain_Red":
			o["armor"] = "kette"; o["tabard"] = Color(0.66, 0.14, 0.12); o["tab2"] = Color(0.95, 0.95, 0.9); o["helm"] = "nasal"; o["beard"] = true
		"Wizard", "Necromancer":
			o["robe"] = Color(0.2, 0.28, 0.55) if pk == "Wizard" else Color(0.14, 0.12, 0.16); o["trim"] = Color(0.85, 0.72, 0.3) if pk == "Wizard" else Color(0.45, 0.2, 0.55)
			o["hat"] = "spitz" if pk == "Wizard" else "kapuze"; o["beard"] = pk == "Wizard"; o["hair"] = Color(0.75, 0.75, 0.75) if pk == "Wizard" else o["hair"]
		"Dwarf_Warrior":
			o["armor"] = "kette"; o["helm"] = "nasal"; o["beard"] = true; o["short"] = true; o["hair"] = Color(0.62, 0.28, 0.14)
		"Basic_Goblin", "Goblin_Warrior", "Goblin_Archer":
			o["kind"] = "goblin"; o["skin"] = [Color(0.42, 0.58, 0.24), Color(0.36, 0.52, 0.26), Color(0.50, 0.60, 0.27)][rng.randi() % 3]
			o["shirt"] = Color(0.42, 0.33, 0.22); o["vest"] = Color(0.33, 0.23, 0.14); o["pants"] = Color(0.34, 0.27, 0.19); o["sleeve"] = false
			if pk == "Goblin_Warrior": o["armor"] = "leder"; o["helm"] = "nasal"
			if pk == "Goblin_Archer": o["hat"] = "kapuze"; o["hoodc"] = Color(0.36, 0.27, 0.17)
		"Skeleton", "Skeleton_Archer", "Skeleton_Lich":
			o["kind"] = "skelett"; o["skin"] = Color(0.80, 0.77, 0.66)
			if pk == "Skeleton_Archer": o["hat"] = "kapuze"; o["hoodc"] = Color(0.24, 0.21, 0.19)
			if pk == "Skeleton_Lich": o["robe"] = Color(0.17, 0.12, 0.22); o["trim"] = Color(0.45, 0.24, 0.58); o["hat"] = "krone"; o["cape"] = Color(0.13, 0.09, 0.17)
		"Rock_Golem", "Earth_Golem", "Iron_Golem":
			o["kind"] = "golem"; o["skin"] = {"Rock_Golem": Color(0.50, 0.49, 0.47), "Earth_Golem": Color(0.44, 0.34, 0.24), "Iron_Golem": Color(0.46, 0.48, 0.52)}[pk]
	if o.has("kind"): o["beard"] = false; o["hairst"] = "keins"; o["beardst"] = ""
	if o["female"]: o["beard"] = false; o["beardst"] = ""
	if rng.randf() < 0.25 and o["vest"] == null and pk in ["Hunter", "Blacksmith"]: o["vest"] = Color(0.4, 0.27, 0.16)
	# Ausrüstung des Spielers/Bewohners (Wear-Zustand)
	var arm := String(st.get("arm", ""))
	if arm == "arm": o["armor"] = "leder"
	elif arm == "arm2": o["armor"] = "kette" if o["armor"] != "platte" else "platte"; o["helm"] = o["helm"] if o["helm"] != "" else "eisenhut"
	if arm != "" and st.has("c1"): o["tabard"] = st["c1"]; o["tab2"] = st.get("c2", Color(0.9, 0.8, 0.3))
	if st.get("coat", false) and arm == "": o["vest"] = Color(0.38, 0.25, 0.16); o["coat"] = true
	if st.get("hat", false): o["hat"] = "stroh"; o["helm"] = ""
	if st.get("boot", false): o["boot"] = Color(0.26, 0.17, 0.1); o["tallboot"] = true
	if String(st.get("shb", "")) != "": o["shield"] = String(st["shb"])
	Volk.tracht(o, p, st, rng)   # Völker: eigene Kleidung (volk.gd)
	o["rng"] = rng
	return o

## Kleidung je Fortschrittsstufe (nur eigene Figur ohne Rüstung): Risse, Flicken, Fußwickel, Schmutz … Saum, Pelzkragen
static func _zustand(v: Dictionary, o: Dictionary, rng: RandomNumberGenerator) -> void:
	var z: int = o["zustand"]; var skin: Color = o["skin"]
	var r2 := RandomNumberGenerator.new(); r2.seed = rng.seed + 77
	var aussen := func(k: Vector3i) -> bool:   # Würfel liegt außen (mindestens eine Seite frei)
		for d in DIRS: if not v.has(k + d): return true
		return false
	if z == 0:
		for k in v.keys():
			var bn: String = v[k][1]
			if bn.begins_with("shin") and k.y >= 2 and k.y <= 4:   # Hose bis unters Knie zerrissen, Wade nackt
				v[k][0] = _j(r2, skin, 0.02) if (k.y < 4 or r2.randf() < 0.5) else v[k][0]
			elif (bn.begins_with("shin") or bn.begins_with("foot")) and k.y <= 1:   # Fußwickel: Stoffbahnen mit Schnur
				v[k][0] = Color(0.34, 0.27, 0.18) if (k.y + k.z) % 3 == 0 else _j(r2, o["boot"], 0.05)
			elif bn.begins_with("upper_arm") or bn.begins_with("forearm"):
				var ax := absi(k.x) if k.x >= 0 else absi(k.x) - 1
				if ax >= 7 and v[k][0] != skin and (ax >= 8 or r2.randf() < 0.5): v[k][0] = _j(r2, skin, 0.02)   # Ärmel abgerissen
			if bn in ["spine001", "spine003", "spine"] and k.y >= 9 and k.y <= 19 and aussen.call(k):
				var q := r2.randf()
				if k.y == 9 and q < 0.4: v.erase(k); continue   # ausgefranster Saum
				if q < 0.04: v[k][0] = _j(r2, skin.darkened(0.1), 0.02)   # Loch, Haut sichtbar
				elif q < 0.16 and k.y <= 14: v[k][0] = (v[k][0] as Color).lerp(Color(0.3, 0.24, 0.17), 0.4)   # Dreck, vor allem unten
		var fell := func(x: int, y: int, z: int) -> Array: return [_j(r2, Color(0.47, 0.37, 0.26), 0.07).lightened(0.12 if (x + y + z) % 3 == 0 else 0.0), "spine003"]
		for x in range(0, 5):   # Fellrest über der linken Schulter, vorn und hinten herabhängend, mit Bastschnur
			v[Vector3i(x, 20, 0)] = fell.call(x, 20, 0); v[Vector3i(x, 20, -1)] = fell.call(x, 20, -1)
			for y in range(16 + absi(x - 2), 20):
				v[Vector3i(x, y, 2)] = fell.call(x, y, 2); v[Vector3i(x, y, -3)] = fell.call(x, y, -3)
		for y in range(12, 20): v[Vector3i(-3 + (19 - y) / 2, y, 2)] = [Color(0.62, 0.52, 0.32), "spine003"]   # Schnur quer über die Brust
	elif z == 1:
		for q in [[Vector3i(0, 6, 2), "thighL"], [Vector3i(1, 6, 2), "thighL"], [Vector3i(-3, 16, -3), "spine003"], [Vector3i(-2, 16, -3), "spine003"], [Vector3i(-3, 15, -3), "spine003"], [Vector3i(-2, 15, -3), "spine003"]]:
			var k: Vector3i = q[0] + Vector3i(0, 0, -1 if q[0].z > 0 else 1)
			if v.has(k): v[k] = [Color(0.45, 0.3, 0.17), q[1]]   # Lederflicken auf Knie und Rücken
		for k in v.keys():
			if String(v[k][1]) in ["spine001", "spine003"] and k.y >= 9 and k.y <= 19 and aussen.call(k) and r2.randf() < 0.07: v[k][0] = (v[k][0] as Color).darkened(0.12)   # abgetragen
	elif z >= 3 and o.has("saum"):
		var sc: Color = o["saum"]
		for k in v.keys():
			var bn: String = v[k][1]
			if (bn == "spine001" and k.y == 9) or (bn == "spine003" and k.y == 19 and (k.z == 1 or k.z == -2)): v[k][0] = sc   # Saum und Kragen
			elif (bn.begins_with("upper_arm")) and (absi(k.x) == 9 or absi(k.x) == 8) and v[k][0] != skin: v[k][0] = sc   # Ärmelborte
		if o.get("pelz", false):   # Hermelin-Kragen um Hals und Schultern
			for x in range(-5, 5):
				for zz in range(-3, 3):
					if absi(x) <= 2 and zz >= -1 and zz <= 1: continue
					v[Vector3i(x, 20, zz)] = [Color(0.12, 0.11, 0.1) if (x * 3 + zz * 5) % 7 == 0 else Color(0.94, 0.92, 0.87), "spine003"]

# ---------- Körper ----------
static func _put(v: Dictionary, x0: int, x1: int, y0: int, y1: int, z0: int, z1: int, col, bone: String) -> void:
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			for z in range(z0, z1 + 1): v[Vector3i(x, y, z)] = [col.call(x, y, z) if col is Callable else col, bone]

static func _j(rng: RandomNumberGenerator, c: Color, a := 0.04) -> Color:
	var k := 1.0 + rng.randf_range(-a, a); return Color(c.r * k, c.g * k, c.b * k)

static func _body(v: Dictionary, o: Dictionary) -> void:
	var rng: RandomNumberGenerator = o["rng"]
	var skin: Color = o["skin"]; var hair: Color = o["hair"]
	var armor: String = o["armor"]
	var cloth := func(c: Color) -> Callable:   # Stoff mit leichter Körnung, Kette mit Ringmuster, Platte mit Glanzkanten
		return func(x: int, y: int, z: int) -> Color:
			if armor == "kette": return CHAIN.lightened(0.12) if (x + y + z) % 2 == 0 else CHAIN.darkened(0.08)
			if armor == "platte": return STEEL.lightened(0.15) if (y % 4 == 0) else _j(rng, STEEL, 0.03)
			if armor == "leder": return _j(rng, Color(0.45, 0.29, 0.16), 0.05).darkened(0.1 if y % 3 == 0 else 0.0)
			if armor == "segment" and y >= 11: return STEEL.lightened(0.16) if y % 2 == 0 else STEEL.darkened(0.22)   # Schienenpanzer
			return _j(rng, c, 0.04)
	var shirt: Color = o["shirt"]; var pants: Color = o["pants"]; var boot: Color = o["boot"]
	var tall: bool = o.get("tallboot", false)
	var robe = o["robe"]
	var bh := 3 if tall else 2   # Stiefelhöhe
	# Beine: Schienbein y 0..4, Oberschenkel 5..8; links x 0..3, rechts −4..−1, Fuß ragt vorn 1 Würfel vor
	for side in [[0, 3, "L"], [-4, -1, "R"]]:
		var pc := func(x: int, y: int, z: int) -> Color:
			if y < bh: return _j(rng, boot, 0.03).lightened(0.1 if y == bh - 1 and tall else 0.0)
			if armor == "platte": return STEEL.lightened(0.12) if y == 5 else _j(rng, STEEL.darkened(0.05), 0.03)
			if robe != null: return _j(rng, robe as Color, 0.03)
			return _j(rng, pants, 0.04)
		_put(v, side[0], side[1], 0, 4, -2, 1, pc, "shin" + side[2])
		_put(v, side[0], side[1], 5, 8, -2, 1, pc, "thigh" + side[2])
		_put(v, side[0], side[1], 0, 0, 2, 2, _j(rng, boot.darkened(0.05)), "foot" + side[2])
	# Rumpf: unten y 9..13 (spine001), oben 14..19 (spine003); x −4..3, z −2..1
	var top: Callable = cloth.call(shirt if robe == null else robe as Color)
	_put(v, -4, 3, 9, 13, -2, 1, top, "spine001")
	_put(v, -4, 3, 14, 19, -2, 1, top, "spine003")
	if int(o.get("build", 1)) == 2:   # kräftig: breiterer Rumpf, Bauch
		_put(v, -5, -5, 9, 19, -2, 1, top, "spine003"); _put(v, 4, 4, 9, 19, -2, 1, top, "spine003")
		_put(v, -3, 2, 10, 14, 2, 2, top, "spine001")
	if o.get("female", false):   # Frau: angedeutete Brust, schmalere Taille
		_put(v, -3, 2, 16, 17, 2, 2, top, "spine003")
		for x in [-4, 3]:
			for y in range(11, 14):
				for z in range(-2, 2): v.erase(Vector3i(x, y, z))
	if o["vest"] != null and armor == "":   # Weste/Mantel vorn offen, Hemd in der Mitte sichtbar
		var vc := func(x: int, y: int, z: int) -> Color: return _j(rng, o["shirt"], 0.03) if (z == 1 and x >= -1 and x <= 0) else _j(rng, o["vest"], 0.04)
		_put(v, -4, 3, 10, 13, -2, 1, vc, "spine001"); _put(v, -4, 3, 14, 19, -2, 1, vc, "spine003")
	if o["apron"] != null:
		_put(v, -3, 2, 6, 17, 2, 2, func(x, y, z): return _j(rng, o["apron"], 0.04), "spine001")
		for k in v.keys():
			if k.z == 2 and k.y >= 14 and v[k][1] == "spine001": v[k][1] = "spine003"
	if o["skirt"] != null:   # Rock an der Hüfte bis übers Knie
		_put(v, -5, 4, int(o.get("skirt_y", 4)), 10, -3, 2, func(x, y, z): return Color(0.45, 0.29, 0.16) if (armor == "segment" and z == 2 and x % 2 == 0 and y >= 7) else _j(rng, o["skirt"], 0.04).darkened(0.12 if x % 3 == 0 else 0.0), "spine")
		for k in v.keys():
			if v[k][1].begins_with("thigh") and absi(k.x) < 5 and k.z > -3 and k.z < 2 and k.x > -5 and k.x < 4 and k.y >= int(o.get("skirt_y", 4)): v.erase(k)
	if robe != null:   # Gewand bis zu den Knöcheln, Saum in Akzentfarbe
		_put(v, -5, 4, 1, 9, -3, 2, func(x, y, z): return (o["trim"] as Color) if y == 1 else _j(rng, robe, 0.03).darkened(0.1 if x % 3 == 0 else 0.0), "spine")
		_put(v, -1, 0, 9, 19, 2, 2, o["trim"], "spine003")
		for k in v.keys():
			if (v[k][1].begins_with("thigh") or v[k][1].begins_with("shin")) and k.y >= 1: v.erase(k)   # Beine im Gewand
	if o["tabard"] != null:   # Wappenrock vorn/hinten mit Kreuz in der Zweitfarbe
		var tc: Color = o["tabard"]; var t2: Color = o["tab2"]
		var tb := func(x: int, y: int, z: int) -> Color:
			if x >= -1 and x <= 0 and y >= 9: return t2
			if y >= 14 and y <= 15: return t2
			return _j(rng, tc, 0.03)
		for z in [2, -3]:
			_put(v, -3, 2, 6, 13, z, z, tb, "spine001"); _put(v, -3, 2, 14, 18, z, z, tb, "spine003")
	# Gürtel mit Schnalle
	var zs := int(o.get("zustand", 3))
	var schnalle: Color = Color(0.85, 0.7, 0.3) if zs >= 3 else (Color(0.55, 0.56, 0.58) if zs >= 1 else o["belt"])
	_put(v, -4, 3, 10, 10, -2, 1, func(x, y, z): return schnalle if (z == 1 and x == 0) else o["belt"], "spine001")
	# Arme: Oberarm x 4..8 (upper_arm), Unterarm 9..11 (forearm), Hand 12..13 (hand); y 15..18, z −2..1
	for side in [1, -1]:
		var s := "L" if side == 1 else "R"
		var ac := func(x: int, y: int, z: int) -> Color:
			var ax := absi(x if side == 1 else -x - 1)
			if ax >= 12: return _j(rng, skin, 0.02) if armor != "platte" else STEEL.darkened(0.1)   # Hand / Handschuh
			if armor == "platte": return STEEL.lightened(0.15) if ax == 4 or ax == 9 else _j(rng, STEEL, 0.03)
			if armor == "kette": return CHAIN.lightened(0.12) if (x + y + z) % 2 == 0 else CHAIN.darkened(0.08)
			if armor == "segment" and ax <= 6: return STEEL.lightened(0.16) if ax % 2 == 0 else STEEL.darkened(0.22)
			if robe != null: return (o["trim"] as Color) if ax == 11 else _j(rng, robe as Color, 0.03)
			if not o["sleeve"] and ax >= 6: return _j(rng, skin, 0.02)
			if ax >= 10 and not o.get("coat", false): return _j(rng, skin, 0.02)   # Ärmel bis über den Ellbogen
			if o.get("coat", false) or (o["vest"] != null and false): return _j(rng, o["vest"], 0.03)
			if armor == "leder": return _j(rng, Color(0.45, 0.29, 0.16), 0.05)
			return _j(rng, shirt, 0.04)
		var a0 := 4 if side == 1 else -9; var a1 := 8 if side == 1 else -5
		var f0 := 9 if side == 1 else -12; var f1 := 11 if side == 1 else -10
		var h0 := 12 if side == 1 else -14; var h1 := 13 if side == 1 else -13
		var slim: bool = o.get("female", false) or int(o.get("build", 1)) == 0   # schlank: Arme 3 statt 4 Würfel dick
		var thick: bool = int(o.get("build", 1)) == 2
		_put(v, a0, a1, 15, 18 if not slim else 17, -2 if not slim else -1, 1, ac, "upper_arm" + s)
		_put(v, f0, f1, 15, 18 if not slim else 17, -2 if not slim else -1, 1, ac, "forearm" + s)
		_put(v, h0, h1, 15, 18 if not slim else 17, -1, 1, ac, "hand" + s)
		if thick: _put(v, a0, a1, 15, 18, 2, 2, ac, "upper_arm" + s)
		if armor == "platte":   # Schulterplatte
			_put(v, a0 - (0 if side == 1 else 1), a1 - (2 if side == 1 else 1), 19, 19, -3, 2, STEEL.lightened(0.1), "upper_arm" + s)
	# Hals + Kopf: y 20..29 (spine006), x −5..4, z −5..4
	_put(v, -2, 1, 20, 20, -1, 1, _j(rng, skin.darkened(0.08)), "spine006")
	_put(v, -5, 4, 21, 30, -5, 4, func(x, y, z): return _j(rng, skin, 0.015), "spine006")
	if o.has("kind"): _monster(v, o, rng)
	else: _face(v, o, rng); _hair(v, o, rng)
	_head_gear(v, o, rng)
	if o.get("shield", "") != "":   # Schild auf dem Rücken
		var sc: Color = Color(0.5, 0.34, 0.2) if o["shield"] == "shield" else (o["tabard"] if o["tabard"] != null else Color(0.55, 0.15, 0.14))
		_put(v, -4, 3, 10, 18, -4, -4, func(x, y, z): return Color(0.4, 0.4, 0.42) if (x == -4 or x == 3 or y == 10 or y == 18) else _j(rng, sc, 0.04), "spine003")
	if o["cape"] != null:
		_put(v, -5, 4, 6, 19, -3, -3, func(x, y, z): return _j(rng, o["cape"], 0.03).darkened(0.1 if x % 3 == 0 else 0.0), "spine003")
	if o.has("zustand") and armor == "" and robe == null: _zustand(v, o, rng)
	if o.get("orden", false):   # hohe Ränge: Ehrenscheiben auf der Brust
		for q in [Vector3i(-3, 16, 2), Vector3i(2, 16, 2), Vector3i(-1, 14, 2), Vector3i(0, 14, 2)]: v[q] = [Color(0.9, 0.72, 0.3), "spine003"]
	if o["short"]:   # Zwerg: Beine kürzer wirken lassen (Stiefel höher, Bauch breiter)
		_put(v, -5, 4, 11, 16, -3, 2, top, "spine001")

static func _face(v: Dictionary, o: Dictionary, rng: RandomNumberGenerator) -> void:
	var z := 4   # Gesichtsseite
	var eye: Color = o["eyes"] if o.has("eyes") else [Color(0.25, 0.35, 0.55), Color(0.3, 0.22, 0.14), Color(0.3, 0.45, 0.3)][rng.randi() % 3]
	for e in [[-3, -2], [2, 1]]:   # Augen: außen weiß, innen Iris
		v[Vector3i(e[0], 25, z)] = [Color(0.95, 0.95, 0.93), "spine006"]; v[Vector3i(e[1], 25, z)] = [eye, "spine006"]
		for xx in e: v[Vector3i(xx, 26, z)] = [(o["hair"] as Color).darkened(0.2), "spine006"]   # Brauen
	v[Vector3i(-1, 24, z + 1)] = [(o["skin"] as Color).darkened(0.1), "spine006"]; v[Vector3i(0, 24, z + 1)] = [(o["skin"] as Color).darkened(0.06), "spine006"]   # Nase
	for x in range(-1, 1): v[Vector3i(x, 22, z)] = [(o["skin"] as Color).darkened(0.35).lerp(Color(0.55, 0.2, 0.2), 0.4 if not o.get("female", false) else 0.7), "spine006"]   # Mund
	if o.get("female", false):   # Wimpern außen, Wangen etwas rosig
		v[Vector3i(-4, 26, z)] = [(o["hair"] as Color).darkened(0.35), "spine006"]; v[Vector3i(3, 26, z)] = [(o["hair"] as Color).darkened(0.35), "spine006"]
		for e in [-4, 3]: v[Vector3i(e, 23, z)] = [(o["skin"] as Color).lerp(Color(0.85, 0.45, 0.42), 0.25), "spine006"]
	if o["ears"]:
		for s in [5, -6]: v[Vector3i(s, 25, 0)] = [o["skin"], "spine006"]; v[Vector3i(s, 26, -1)] = [o["skin"], "spine006"]
	if o["beard"]:
		var bc := (o["hair"] as Color).darkened(0.05)
		for x in range(-5, 5):
			for y in range(21, 24):
				if y == 22 and (x == -1 or x == 0): continue   # Mund frei
				if y == 23 and x > -3 and x < 2: continue
				v[Vector3i(x, y, z)] = [_j(rng, bc, 0.05), "spine006"]
		for x in range(-3, 3): v[Vector3i(x, 20, z)] = [_j(rng, bc, 0.05), "spine006"]
	elif String(o.get("beardst", "")) in ["stoppeln", "kinn", "lang"]:
		var bc2 := (o["hair"] as Color).darkened(0.05)
		match String(o["beardst"]):
			"stoppeln":   # Dreitagebart: Haut am Kiefer gesprenkelt dunkler
				for x in range(-5, 5):
					for y in range(21, 24):
						if (y == 22 and (x == -1 or x == 0)) or (y == 23 and x > -3 and x < 2): continue
						if (x * 7 + y * 3) % 3 != 0: v[Vector3i(x, y, z)] = [(o["skin"] as Color).lerp(bc2, 0.45), "spine006"]
			"kinn":   # Kinnbart mit Schnauzer
				for x in range(-3, 3): v[Vector3i(x, 23, z)] = [_j(rng, bc2, 0.05), "spine006"]
				for x in range(-2, 2):
					v[Vector3i(x, 21, z)] = [_j(rng, bc2, 0.05), "spine006"]; v[Vector3i(x, 20, z)] = [_j(rng, bc2, 0.05), "spine006"]
				v[Vector3i(-1, 19, z)] = [_j(rng, bc2, 0.05), "spine006"]; v[Vector3i(0, 19, z)] = [_j(rng, bc2, 0.05), "spine006"]
			"lang":   # langer Bart bis auf die Brust (hängt am Kopf, schwingt mit)
				for x in range(-5, 5):
					for y in range(21, 24):
						if y == 22 and (x == -1 or x == 0): continue
						if y == 23 and x > -3 and x < 2: continue
						v[Vector3i(x, y, z)] = [_j(rng, bc2, 0.05), "spine006"]
				for y in range(14, 21):
					var wd := 4 - maxi(0, (17 - y)) if y < 17 else 4
					for x in range(-wd, wd): v[Vector3i(x, y, z)] = [_j(rng, bc2, 0.05).darkened(0.06 if (x + y) % 3 == 0 else 0.0), "spine006"]
	elif o.get("schnauz", false) or String(o.get("beardst", "")) == "schnauz":   # Schnurrbart
		for x in range(-3, 3): v[Vector3i(x, 23, z)] = [_j(rng, (o["hair"] as Color).darkened(0.05), 0.05), "spine006"]
	if o["mask"] != null:
		for x in range(-5, 5):
			for y in range(21, 24): v[Vector3i(x, y, z)] = [_j(rng, o["mask"], 0.04), "spine006"]

## Goblins, Skelette, Golems: Körper umformen und eigenes Gesicht
static func _monster(v: Dictionary, o: Dictionary, rng: RandomNumberGenerator) -> void:
	var sk: Color = o["skin"]; var dark := Color(0.07, 0.06, 0.06); var z := 4
	var head := func(x: int, y: int, zz: int, c: Color) -> void: v[Vector3i(x, y, zz)] = [c, "spine006"]
	match String(o["kind"]):
		"goblin":
			for e in [[-3, -2], [2, 1]]:   # gelbe Augen, dunkle Brauen
				head.call(e[0], 25, z, Color(0.95, 0.82, 0.25)); head.call(e[1], 25, z, Color(0.55, 0.12, 0.08))
				for xx in e: head.call(xx, 26, z, sk.darkened(0.45))
			for zz in range(5, 8): head.call(-1, 24 - int(zz > 6), zz, sk.darkened(0.08)); head.call(0, 24 - int(zz > 6), zz, sk.darkened(0.05))   # lange Nase
			for x in range(-3, 3): head.call(x, 22, z, dark)
			head.call(-3, 23, z + 1, Color(0.90, 0.87, 0.74)); head.call(2, 23, z + 1, Color(0.90, 0.87, 0.74))   # Hauer
			for k in 5:   # spitze, waagrechte Ohren
				for y in range(24, 27 - k / 2):
					for zz in [-1, 0]: head.call(5 + k, y + k / 2, zz, _j(rng, sk, 0.04)); head.call(-6 - k, y + k / 2, zz, _j(rng, sk, 0.04))
		"skelett":
			var robe: bool = o["robe"] != null
			for k in v.keys():
				var b: String = v[k][1]
				if b == "spine006":
					if k.y == 20 and (absi(k.x * 2 + 1) > 1): v.erase(k)
					continue
				var on := true
				if b.begins_with("upper_arm") or b.begins_with("forearm"): on = robe or (k.y in [16, 17] and k.z in [-1, 0])
				elif b.begins_with("hand"): on = k.y in [16, 17]
				elif b.begins_with("thigh") or b.begins_with("shin"): on = (k.x in [1, 2, -3, -2]) and k.z in [-1, 0]
				elif not robe:   # Rumpf: Wirbelsäule, Rippen, Becken
					var spine: bool = k.x in [-1, 0] and k.z in [-2, -1]
					on = spine or (k.y >= 13 and k.y % 2 == 1 and (absi(k.x * 2 + 1) >= 5 or k.z in [-2, 1])) or (k.y in [9, 10] and absi(k.x * 2 + 1) <= 5) or k.y == 19
				if not on: v.erase(k); continue
				if not robe or b.begins_with("hand"): v[k][0] = _j(rng, sk.darkened(0.12 if b.begins_with("spine") else 0.0), 0.05)
			var glow := Color(0.35, 0.95, 0.45) if robe else dark
			for e in [[-3, -2], [1, 2]]:
				for xx in e: head.call(xx, 25, z, glow); head.call(xx, 26, z, dark)
			for xx in [-1, 0]: head.call(xx, 24, z, dark)
			for x in range(-3, 3): head.call(x, 22, z, sk.darkened(0.1) if posmod(x, 2) else dark)   # Zähne
			for s in [4, -5]:   # schmaler Kiefer
				for zz in range(-5, 5): v.erase(Vector3i(s, 21, zz)); v.erase(Vector3i(s, 22, zz))
		"golem":
			for side in [1, -1]:   # breite Schultern und Fäuste
				var s := "L" if side == 1 else "R"
				_put(v, 3 if side == 1 else -9, 8 if side == 1 else -4, 14, 21, -4, 3, sk, "upper_arm" + s)
				_put(v, 11 if side == 1 else -15, 14 if side == 1 else -12, 13, 19, -3, 3, sk, "hand" + s)
			_put(v, -6, 5, 11, 20, -4, 3, sk, "spine003")
			for k in v.keys():
				var crack := hash(Vector3i(floori(k.x / 3.0), floori(k.y / 3.0), floori(k.z / 3.0)))
				var c := sk.darkened(0.16) if crack % 4 == 0 else (sk.lightened(0.07) if crack % 4 == 1 else sk)
				if k.y > 17 and crack % 5 == 0: c = Color(0.33, 0.43, 0.20)   # Moos
				v[k][0] = _j(rng, c, 0.05)
			for xx in [-3, -2, 1, 2]: head.call(xx, 25, z, Color(1.0, 0.62, 0.15)); head.call(xx, 26, z + 1, sk.darkened(0.3))
			for x in range(-3, 3): head.call(x, 22, z, dark)

static func _hair(v: Dictionary, o: Dictionary, rng: RandomNumberGenerator) -> void:
	var st: String = o["hairst"]
	if o["helm"] in ["topfhelm"]: return
	var hc: Color = o["hair"]
	if st == "irokese":   # Seiten kurz rasiert (Haut mit Haarschatten), hoher Kamm in der Mitte vom Stirn bis Nacken
		var shave := (o["skin"] as Color).lerp(hc, 0.3)
		for x in range(-5, 5):
			for z in range(-5, 5): v[Vector3i(x, 31, z)] = [_j(rng, shave, 0.03), "spine006"]
		for z in range(-6, 5):
			for y in range(31, 37 - (2 if z < -4 or z > 2 else 0)):
				for x in [-1, 0]: v[Vector3i(x, y, z)] = [_j(rng, hc, 0.06).darkened(0.08 if y == 31 else 0.0), "spine006"]
		for y in range(26, 31):
			for x in [-1, 0]: v[Vector3i(x, y, -6)] = [_j(rng, hc, 0.06), "spine006"]
		return
	if st == "glatze":   # Haarkranz hinten und an den Seiten
		for x in range(-5, 5):
			for y in range(24, 28): v[Vector3i(x, y, -6)] = [_j(rng, hc, 0.06), "spine006"]
		for s in [5, -6]:
			for z in range(-5, 1):
				for y in range(24, 28): v[Vector3i(s, y, z)] = [_j(rng, hc, 0.06), "spine006"]
		return
	var cap := 32 if (o["helm"] == "" and o["hat"] in ["", "krone"]) else 27   # unter Hut/Helm kein Haar über der Krempe
	var h := func(x: int, y: int, z: int) -> void: if y <= cap: v[Vector3i(x, y, z)] = [_j(rng, hc, 0.06), "spine006"]
	for x in range(-5, 5):
		for z in range(-5, 5): h.call(x, 31, z)   # Oberkopf eine Lage drauf
		for y in range(24 if st != "kurz" else 26, 31): h.call(x, y, -6)   # Hinterkopf
	for x in range(-5, 5): h.call(x, 30, 4); h.call(x, 30, 5) if rng.randf() < 0.4 else null   # Stirnfransen
	for s in [5, -6]:
		for z in range(-5, 3):
			for y in range(26 if st in ["kurz", "dutt", "pferd"] else 22, 31): h.call(s, y, z)   # Dutt/Pferdeschwanz: Seiten straff zurück
	if st == "seite":
		for x in range(-5, -1): h.call(x, 29, 4)
	if st == "lang" or st == "zopf":
		for x in range(-5, 5):
			for y in range(18, 24): h.call(x, y, -6)
	if st == "zopf":
		for y in range(13, 18): h.call(-1, y, -7); h.call(0, y, -7)
	if st == "locken":   # Locken: unregelmäßige Lage obendrauf, Seiten bis zum Kinn, kleine Büschel
		for x in range(-6, 6):
			for z in range(-6, 5):
				if (x * 5 + z * 3) % 4 != 0: h.call(x, 32 if cap >= 32 else 31, z) if cap > 31 else null
		for s2 in [5, -6]:
			for z in range(-6, 3):
				for y in range(21, 31): if (y + z) % 3 != 0: h.call(s2 + (1 if s2 > 0 else -1), y, z) if (y + z * 2) % 4 == 0 else h.call(s2, y, z)
		for x in range(-5, 5):
			for y in range(21, 31): h.call(x, y, -7) if (x + y) % 3 == 0 else null
	if st == "dutt":   # Haar straff nach hinten, Knoten am Hinterkopf
		for x in range(-2, 2):
			for y in range(27, 31):
				for z in [-7, -8]: h.call(x, y, z)
	if st == "pferd":   # Pferdeschwanz
		for y in range(19, 29): h.call(-1, y, -7); h.call(0, y, -7)

static func _head_gear(v: Dictionary, o: Dictionary, rng: RandomNumberGenerator) -> void:
	var put := func(x: int, y: int, z: int, c: Color) -> void: v[Vector3i(x, y, z)] = [c, "spine006"]
	match String(o["helm"]):
		"eisenhut":   # Kesselhut mit breiter Krempe
			for x in range(-6, 6):
				for z in range(-6, 6):
					put.call(x, 29, z, STEEL.darkened(0.12))
					if x >= -5 and x <= 4 and z >= -5 and z <= 4: put.call(x, 30, z, STEEL); put.call(x, 31, z, STEEL.lightened(0.08))
			for x in range(-7, 7):
				for z in [-7, 6]: put.call(x, 28, z, STEEL.darkened(0.2))
			for z in range(-7, 7):
				for x in [-7, 6]: put.call(x, 28, z, STEEL.darkened(0.2))
		"nasal":   # Spangenhelm mit Nasenschutz
			for x in range(-6, 6):
				for z in range(-6, 6):
					for y in range(27, 32):
						if absi(x * 2 + 1) >= 11 or absi(z * 2 + 1) >= 11 or y == 31: put.call(x, y, z, STEEL if y != 27 else STEEL.darkened(0.2))
			put.call(-1, 26, 5, STEEL); put.call(0, 26, 5, STEEL); put.call(-1, 25, 5, STEEL); put.call(0, 25, 5, STEEL)
		"galea":   # römischer Helm: Kappe, Wangenklappen, Nackenschutz, roter Kamm
			var br := Color(0.74, 0.60, 0.32)
			for x in range(-6, 6):
				for z in range(-6, 6):
					for y in range(27, 32):
						if absi(x * 2 + 1) >= 11 or absi(z * 2 + 1) >= 11 or y == 31: put.call(x, y, z, STEEL.lightened(0.06) if y != 27 else br)
			for x in range(-6, 6): put.call(x, 27, 6, br)   # Stirnschirm
			for y in range(21, 27):
				for z in [2, 3, 4]:
					for x in [-6, 5]: if y >= 23 or z == 3: put.call(x, y, z, STEEL.darkened(0.06))
			for x in range(-6, 6):
				for y in range(23, 27): put.call(x, y, -6, STEEL.darkened(0.1))
				put.call(x, 23, -7, STEEL.darkened(0.16))
			var kr := Color(0.72, 0.12, 0.10)
			if o.get("kamm", "") != "":
				for i in range(-6, 6):
					for y in range(32, 35 if absi(i * 2 + 1) < 9 else 34):
						for d in [-1, 0]: put.call(i if o["kamm"] == "quer" else d, y, d if o["kamm"] == "quer" else i, _j(rng, kr, 0.06))
		"boerk":   # Janitscharen-Mütze: Goldband, hoher weißer Filz, der hinten auf den Nacken fällt
			var wf := Color(0.94, 0.92, 0.86); var gb := Color(0.86, 0.68, 0.26)
			for x in range(-6, 6):
				for z in range(-6, 6):
					for y in range(27, 30):
						if absi(x * 2 + 1) >= 11 or absi(z * 2 + 1) >= 11: put.call(x, y, z, gb if y != 28 else Color(0.70, 0.16, 0.13))
			for x in range(-5, 5):
				for y in range(30, 38):
					for z in range(-5, 5 - (y - 30) / 3): put.call(x, y, z, _j(rng, wf, 0.03))
				for y in range(20, 37):
					for z in [-7, -6]: put.call(x, y, z, _j(rng, wf.darkened(0.05), 0.03).darkened(0.07 if x % 3 == 0 else 0.0))
			for y in range(28, 35): put.call(-1, y, 6 if y < 30 else 5, gb); put.call(0, y, 6 if y < 30 else 5, gb)   # Löffelhalter vorn
		"spitzhelm":   # Stahlhelm mit Turbanwulst, Nasenschutz und Kettengeflecht
			for x in range(-6, 6):
				for z in range(-6, 6):
					var ra := Vector2(x + 0.5, z + 0.5).length()
					for y in range(27, 30): if absi(x * 2 + 1) >= 11 or absi(z * 2 + 1) >= 11: put.call(x, y, z, _j(rng, Color(0.93, 0.90, 0.83), 0.04).darkened(0.08 if (x + z + y) % 3 == 0 else 0.0))
					for y in range(30, 40): if ra < 7.0 - (y - 30) * 0.68: put.call(x, y, z, STEEL.lightened(0.10 if (x + 6) % 3 == 0 else 0.0) if y != 30 else Color(0.86, 0.68, 0.26))
			for y in range(24, 28): put.call(-1, y, 6 if y == 27 else 5, STEEL); put.call(0, y, 6 if y == 27 else 5, STEEL)
			for y in range(20, 27):
				for x in range(-6, 6): put.call(x, y, -6, CHAIN.lightened(0.1) if (x + y) % 2 == 0 else CHAIN)
				for z in range(-5, 2):
					for x in [-6, 5]: put.call(x, y, z, CHAIN.lightened(0.1) if (z + y) % 2 == 0 else CHAIN)
			for y in range(40, 43): put.call(0, y, 0, Color(0.86, 0.68, 0.26))
		"topfhelm":   # geschlossener Helm mit Sehschlitz und Atemlöchern
			for x in range(-6, 6):
				for z in range(-6, 6):
					for y in range(20, 32):
						if absi(x * 2 + 1) >= 11 or absi(z * 2 + 1) >= 11 or y == 31:
							var c := STEEL.lightened(0.1) if y == 31 else _j(rng, STEEL, 0.03)
							if z == 5 and y == 25 and x != -1 and x != 0: c = Color(0.06, 0.06, 0.07)   # Sehschlitz
							if z == 5 and x >= -1 and x <= 0 and y >= 21: c = STEEL.lightened(0.2)   # Mittelgrat
							if z == 5 and y == 22 and (x == -3 or x == 2): c = Color(0.08, 0.08, 0.09)
							put.call(x, y, z, c)
	match String(o["hat"]):
		"stroh":
			var sc := Color(0.86, 0.74, 0.42)
			for x in range(-8, 8):
				for z in range(-8, 8):
					if Vector2(x + 0.5, z + 0.5).length() < 8.0: put.call(x, 30, z, _j(rng, sc, 0.06))
			for x in range(-5, 5):
				for z in range(-5, 5):
					put.call(x, 31, z, _j(rng, sc, 0.05)); put.call(x, 32, z, _j(rng, sc.darkened(0.05), 0.05))
			for x in range(-5, 5): put.call(x, 31, 5, Color(0.55, 0.22, 0.16))   # Hutband
		"kapuze":
			var kc: Color = o.get("hoodc", o["robe"] if o["robe"] != null else (o["vest"] if o["vest"] != null else o["shirt"]))
			for x in range(-6, 6):
				for z in range(-6, 5):
					for y in range(20, 33):
						var shell := absi(x * 2 + 1) >= 11 or z == -6 or y == 32
						if shell and not (z >= 3 and y < 29 and absi(x * 2 + 1) < 11): put.call(x, y, z, _j(rng, kc, 0.04).darkened(0.05))
			for x in range(-5, 5): put.call(x, 31, 5, _j(rng, kc, 0.04))   # Kapuzenrand über der Stirn
		"turban", "turban_gross":
			var tc: Color = o.get("turbanc", Color(0.93, 0.90, 0.83)); var g := 1 if o["hat"] == "turban_gross" else 0
			for x in range(-8, 8):
				for z in range(-8, 8):
					var ra := Vector2(x + 0.5, z + 0.5).length()
					for y in range(28, 34 + g * 2):
						var rm: float = [6.6, 7.4, 7.4, 6.8, 5.6, 4.0][y - 28] if g == 0 else [6.6, 7.6, 8.2, 8.2, 7.6, 6.4, 5.0, 3.4][y - 28]
						if ra < rm and (y > 30 or absi(x * 2 + 1) >= 11 or absi(z * 2 + 1) >= 11): put.call(x, y, z, _j(rng, tc, 0.03).darkened(0.12 if (x + z + y * 2) % 4 == 0 else 0.0))   # gewickelte Falten
			for x in range(-2, 2):
				for z in range(-2, 2): put.call(x, 34 + g * 2, z, Color(0.66, 0.14, 0.13))   # rote Kappe in der Mitte
			if g == 1:   # Sultan: Edelstein mit Federbusch
				for x in range(-1, 1):
					put.call(x, 30, 8, Color(0.86, 0.68, 0.26)); put.call(x, 31, 8, Color(0.10, 0.55, 0.40)); put.call(x, 32, 8, Color(0.86, 0.68, 0.26))
					for y in range(33, 40): put.call(x, y, 7 if y < 37 else 6, Color(0.95, 0.94, 0.90) if y % 2 == 0 else Color(0.84, 0.82, 0.76))
		"kappe":   # kleine runde Filzkappe
			var kf: Color = Color(0.62, 0.14, 0.12) if o["vest"] == null or (o["vest"] as Color).r < 0.5 else Color(0.16, 0.30, 0.34)
			for x in range(-6, 6):
				for z in range(-6, 6):
					for y in range(28, 33):
						if Vector2(x + 0.5, z + 0.5).length() < (8.2 if y < 32 else 5.6) and (y >= 31 or absi(x * 2 + 1) >= 11 or absi(z * 2 + 1) >= 11): put.call(x, y, z, _j(rng, kf, 0.04) if y != 28 else Color(0.86, 0.68, 0.26))
		"lorbeer":
			for x in range(-6, 6):
				for z in range(-6, 6):
					if (absi(x * 2 + 1) >= 11 or absi(z * 2 + 1) >= 11) and not (z == 5 and absi(x * 2 + 1) < 3): put.call(x, 28 + (x + z + 12) % 2, z, _j(rng, Color(0.80, 0.68, 0.26), 0.08))
		"krone":
			var gc := Color(0.95, 0.78, 0.28)
			for x in range(-5, 5):
				for z in range(-5, 5):
					if absi(x * 2 + 1) >= 9 or absi(z * 2 + 1) >= 9:
						put.call(x, 31, z, gc)
						if (x + z) % 3 == 0: put.call(x, 32, z, gc); put.call(x, 33, z, gc.lightened(0.1))
			put.call(-1, 31, 5, Color(0.75, 0.1, 0.15)); put.call(0, 31, 5, Color(0.15, 0.3, 0.75))
		"spitz":
			var wc: Color = o["robe"]
			for y in range(30, 42):
				var r := int(round(7.0 * (1.0 - (y - 30) / 12.0))) + (2 if y == 30 else 0)
				for x in range(-r, r):
					for z in range(-r, r):
						if Vector2(x + 0.5, z + 0.5 - (y - 30) * 0.15).length() < r: put.call(x, y, z - int((y - 30) * 0.15), _j(rng, wc if y != 31 else (o["trim"] as Color), 0.04))

# ---------- Netz mit Skin (jeder Würfel 1 Knochen) ----------
## Knochen-Ruhelage der Vorlage (Hunter), für die das Raster gezeichnet ist; andere Modelle (König, Zwerg …) haben Arme/Kopf woanders → Teile mitschieben
const REF := {"thighL": Vector3(0.15, 0.49, -0.01), "shinL": Vector3(0.15, 0.26, 0.02), "footL": Vector3(0.15, 0.06, -0.01), "thighR": Vector3(-0.15, 0.49, -0.01), "shinR": Vector3(-0.15, 0.26, 0.02), "footR": Vector3(-0.15, 0.06, -0.01),
	"spine": Vector3(0, 0.45, -0.04), "spine001": Vector3(0, 0.63, -0.01), "spine003": Vector3(0, 0.92, 0), "spine006": Vector3(0, 1.1, 0.02),
	"upper_armL": Vector3(0.23, 0.97, -0.02), "forearmL": Vector3(0.49, 0.95, -0.06), "handL": Vector3(0.64, 0.94, -0.03), "upper_armR": Vector3(-0.23, 0.97, -0.02), "forearmR": Vector3(-0.49, 0.95, -0.06), "handR": Vector3(-0.64, 0.94, -0.03)}
const DIRS := [Vector3i(1,0,0), Vector3i(-1,0,0), Vector3i(0,1,0), Vector3i(0,-1,0), Vector3i(0,0,1), Vector3i(0,0,-1)]
const SHADE := [0.9, 0.9, 1.0, 0.7, 0.96, 0.84]
static func _mesh(v: Dictionary) -> ArrayMesh:
	# 27.12. Leistung: gleiche Nachbarflächen (Farbe gerundet, gleicher Knochen) zu Rechtecken zusammenfassen
	var st := SurfaceTool.new(); st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := [{}, {}, {}, {}, {}, {}]
	var offs := {}
	for p in v:
		var e: Array = v[p]; var c: Color = e[0]; var bn: String = e[1]
		var kn: Array = _knochen.get(bn, _knochen["spine"])
		var b: int = kn[0]; var off: Vector3 = kn[1]
		offs[b] = off
		var cq := Color(roundf(c.r * 48.0) / 48.0, roundf(c.g * 48.0) / 48.0, roundf(c.b * 48.0) / 48.0)
		for d in 6:
			var q: Vector3i = p + DIRS[d]
			if v.has(q) and v[q][1] == bn: continue   # Fläche zu anderem Knochen bleibt: keine Löcher an Gelenken
			var sl: int = p.x if d < 2 else (p.y if d < 4 else p.z)
			var u: int = p.y if d < 2 else (p.z if d < 4 else p.x)
			var w: int = p.z if d < 2 else (p.x if d < 4 else p.y)
			faces[d][Vector3i(sl, u, w)] = [cq, b]
	for d in 6:
		var fd: Dictionary = faces[d]
		var n := Vector3(DIRS[d])
		var av: Vector3; var bv: Vector3
		if d < 2: av = Vector3(0, 1, 0); bv = Vector3(0, 0, 1)
		elif d < 4: av = Vector3(0, 0, 1); bv = Vector3(1, 0, 0)
		else: av = Vector3(1, 0, 0); bv = Vector3(0, 1, 0)
		var nax := n.abs(); var pos := 1 if d % 2 == 0 else 0
		var used := {}
		for k in fd:
			if used.has(k): continue
			var e: Array = fd[k]
			var W := 1
			while not used.has(Vector3i(k.x, k.y + W, k.z)) and fd.get(Vector3i(k.x, k.y + W, k.z), []) == e: W += 1
			var H := 1; var ok := true
			while ok:
				for i in W:
					var kk := Vector3i(k.x, k.y + i, k.z + H)
					if used.has(kk) or fd.get(kk, []) != e: ok = false; break
				if ok: H += 1
			for j in H:
				for i in W: used[Vector3i(k.x, k.y + i, k.z + j)] = true
			var base := nax * float(k.x + pos) + av * float(k.y) + bv * float(k.z)
			var qs := [base * PX, (base + av * W) * PX, (base + av * W + bv * H) * PX, (base + bv * H) * PX]
			if n.dot((qs[1] - qs[0]).cross(qs[2] - qs[0])) > 0: qs.reverse()
			var c: Color = e[0]; var b: int = e[1]; var off: Vector3 = offs[b]
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(c.r * SHADE[d], c.g * SHADE[d], c.b * SHADE[d])); st.set_normal(n)
				st.set_bones(PackedInt32Array([b, 0, 0, 0])); st.set_weights(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
				st.add_vertex(qs[i] + off)
	return st.commit()

static func _is_hair(c: Color, hc: Color) -> bool:   # Würfel gehört zum Haar (Farbe nahe der Haarfarbe, ±Körnung)
	return absf(c.r - hc.r) < 0.09 and absf(c.g - hc.g) < 0.09 and absf(c.b - hc.b) < 0.09
