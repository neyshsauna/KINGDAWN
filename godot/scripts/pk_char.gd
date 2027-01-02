class_name PkChar
extends Character
## Comic-Figuren aus dem Web-Spiel (assets/pk/*.scn, gebaut von tools/pk_build.gd).
## Gleiche Schnittstelle wie Character (skel, anim, cur, play), damit Spieler, Siedler und Gegner
## sie ohne Umbau nutzen: UAL-Animationsnamen werden auf die Web-Clips abgebildet, und die
## Knochen „hand_r“/„lowerarm_l“ gibt es als Zusatzknochen in derselben Ausrichtung wie beim UAL-Skelett.

const PK_DIR := "res://assets/pk/"
## Web-Farbpaletten (SK = Haut, HC = Haare, PKHU = Farbton-Verschiebungen der Dorfbewohner)
const SK := [Color8(0xf1, 0xc9, 0xa5), Color8(0xd9, 0xa8, 0x82), Color8(0xb9, 0x80, 0x56), Color8(0x8a, 0x5a, 0x3a), Color8(0x5a, 0x3a, 0x26)]
const HAIR := {"schwarz": Color8(0x15, 0x11, 0x0e), "dunkelbraun": Color8(0x3a, 0x24, 0x18), "braun": Color8(0x7a, 0x4a, 0x24),
	"blond": Color8(0xc8, 0xa0, 0x50), "rot": Color8(0xb0, 0x4a, 0x28), "grau": Color8(0x9a, 0x9a, 0x9a)}
const HUES := [null, null, 25, -25, 90, 180, 250]
## UAL-Name → Web-Clip (Rest: idle)
const MAP := {"Walk": "walk", "Walk_Formal": "walk", "Swim_Fwd": "walk", "Jog_Fwd": "run", "Sprint": "run", "Walk_Carry": "carry",
	"TreeChopping": "chop", "Farm_Harvest": "farm", "Farm_Watering": "farm", "Farm_PlantSeed": "farm", "Crouch_Idle": "farm", "Fixing_Kneeling": "fix",
	"Sword_Attack": "sword", "Sword_Regular_A": "sword", "Sword_Regular_B": "sword", "Sword_Regular_C": "sword", "Sword_Heavy": "sword",
	"Punch_Jab": "punch", "Punch_Cross": "punch", "Melee_Hook": "punch", "Death01": "death", "Death02": "death",
	"Hit_Chest": "hit", "Hit_Head": "hit", "Driving": "ride", "Sitting_Idle": "ride", "Sitting_Talking": "ride",
	"Interact": "interact", "Spell_Simple_Shoot": "interact", "OverhandThrow": "interact", "Pistol_Shoot": "bow",   # Schuss = Arm nach vorn im Anschlag
	"Bow_Shoot": "bow", "Bow_Draw": "bow", "Zombie_Idle": "fold",
	"Sneak_Walk": "sneak_walk", "Sneak_Idle": "sneak_idle", "TD_Attack": "td_att", "TD_Victim": "td_vic", "Spear_Thrust": "spear_stoss", "Sword_Block": "block",
	"Punch_R": "punch_r", "Hieb_0": "hieb0", "Hieb_1": "hieb1", "Hieb_2": "hieb2", "Zwei_0": "zwei0", "Zwei_1": "zwei1", "Zwei_2": "zwei2", "Sword_Heavy_Combo": "sword"}   # eigene Clips (pk_anim.gd)
## Rollen (outfits.gd) → [Modelle, Größe, versteckte Teile]
const ROLE_PK := {"gestrandet": [["Hunter"], 1.0, "Hat"], "bauer": [["Blacksmith", "Hunter", "Hunter"], 1.0, "Hat"],
	"baeuerin_rot": [["Queen"], 1.12, "Crown|Cape"], "waldlaeufer": [["Hunter"], 1.0, ""], "wache": [["Knight"], 0.92, ""],
	"ritter": [["Knight_01", "Knight_03"], 0.95, ""], "ritter_platte": [["Knight_02"], 1.0, ""], "koenig": [["King"], 1.15, ""],
	"bandit": [["Poacher", "Scavenger", "Thug"], 1.0, ""], "nordmann": [["Army_Footman_Red", "Army_Knight_Red", "Army_Captain_Red"], 1.0, ""],
	"gelehrter": [["Wizard"], 0.9, ""], "schmied": [["Blacksmith"], 1.0, ""]}

## Spielerfiguren wie im Web (PCH): [Modell, Name, Größe, versteckte Teile]
const PLAYER := [["Elf_Archer", "Elfe", 0.9, ""], ["Dwarf_Warrior", "Zwerg", 1.0, ""], ["Paladin", "Paladin", 0.95, ""], ["Knight_01", "Ritter", 0.9, ""],
	["Wizard", "Zauberer", 0.8, ""], ["Hunter", "Jäger", 0.95, ""], ["Blacksmith", "Schmied", 1.0, ""], ["Queen", "Bürgerin", 1.12, "Crown|Cape"], ["Necromancer", "Nekromant", 0.9, ""]]

static var LOOK2 := OS.get_environment("LOOK") != "1"   # Grafik v2, Standard seit 3.39
static var _tex_cache := {}

## Optionen aus einem Character-Dictionary (role/male/hair_color/pk/...) in Web-Optionen übersetzen
static func from_look(o: Dictionary) -> Dictionary:
	var r: Array = ROLE_PK.get(String(o.get("role", "bauer")), ROLE_PK["bauer"])
	var names: Array = r[0]
	if not o.get("male", true) and String(o.get("role", "")) in ["bauer", "gestrandet"]: names = ["Queen"]
	var p := {"pk": String(o.get("pk", names.pick_random())), "sc": float(r[1]), "hide": String(r[2])}
	if not o.has("role"):   # Spieler: Figur aus der Charakter-Erstellung (alte Spielstände ohne „pk“ → Jäger)
		var f: Array = PLAYER.filter(func(q): return q[0] == String(o.get("pk", "Hunter"))).front() if PLAYER.any(func(q): return q[0] == String(o.get("pk", "Hunter"))) else PLAYER[5]
		p = {"pk": f[0], "sc": f[2], "hide": f[3]}
	if not o.has("role") and o.has("k_frisur"):   # Würfel-Baukasten (Charakter-Erstellung 27.12.): eigenes Aussehen statt fester Figur
		var fem := not bool(o.get("male", true))
		p = {"pk": "Spieler", "sc": 0.96 if fem else 1.0, "hide": "", "female": fem, "build": int(o.get("k_bau", 1)),
			"skin": VoxChar.SKIN[clampi(int(o.get("k_haut", 1)), 0, VoxChar.SKIN.size() - 1)], "eyes": int(o.get("k_augen", 0)),
			"hairst": String(o.get("k_frisur", "kurz")), "beardst": "" if fem else String(o.get("k_bart", "")), "cloth": int(o.get("k_kleid", 0)),
			"seed": int(o.get("k_seed", 7))}
		if o.has("hair_color"): p["hair"] = HAIR.get(String(o["hair_color"]), null)
		return p
	if p["pk"] == "Queen": p["hide"] = "Crown|Cape"   # auch wenn die Rolle „Hat“ versteckt – sonst trugen Bäuerinnen Krone
	if p["pk"] == "Queen": p["sc"] = 1.12
	if String(o.get("volk", "")) != "": p["volk"] = o["volk"]; p["rolle"] = String(o.get("rolle", o.get("role", "bauer"))); p["vorsteher"] = o.get("vorsteher", false)
	if String(o.get("role", "")) in ["bauer", "gestrandet", "baeuerin_rot", "schmied"]:
		p["hue"] = HUES.pick_random(); p["skin"] = [null, SK[0], SK[2], SK[3]].pick_random()
	elif String(o.get("role", "")) == "bandit": p["hue"] = [null, null, -20, 20, 200].pick_random()
	if o.has("hair_color"): p["hair"] = HAIR.get(String(o["hair_color"]), null)
	for k in ["hue", "skin", "hair", "sc", "hide", "sat"]:
		if o.has("pk_" + k): p[k] = o["pk_" + k]
	return p

func build(o: Dictionary) -> void:
	opts = o
	var p: Dictionary = o if o.has("pk") and o.has("sc") else from_look(o)   # fertige Web-Optionen (Gegner) oder Look (Spieler, Siedler)
	set_meta("pk_p", p)   # für wear.gd (Umfärbung mit gleichem Hautton/Farbton)
	var name_: String = String(p["pk"])
	var sc: PackedScene = load(PK_DIR + ("Hunter" if Models.vox else name_) + ".scn")   # Würfelstil: alle auf dem Hunter-Skelett (Würfelraster passt genau), Aussehen kommt aus VoxChar
	if sc == null: sc = load(PK_DIR + "Hero.scn")
	var body: Node3D = sc.instantiate(); add_child(body)
	skel = body.find_child("Skeleton3D", true, false)
	anim = body.find_child("AnimationPlayer", true, false)
	body.scale = Vector3.ONE * float(p.get("sc", 1.0))
	var hide := RegEx.new()
	if String(p.get("hide", "")) != "": hide.compile(String(p["hide"]))
	var tb: Texture2D = null
	for mi in skel.find_children("*", "MeshInstance3D", false, false):
		var m := mi as MeshInstance3D
		if hide.is_valid() and hide.search(String(m.name)): m.queue_free(); continue
		var src := m.mesh.surface_get_material(0) as StandardMaterial3D
		var hair := String(m.get_meta("kind", "")) == "hair" and p.get("hair") != null
		var key := {"hue": p.get("hue"), "skin": p.get("skin"), "sat": p.get("sat")} if not hair else {"hair": p.get("hair")}
		var tex := _tex(src.albedo_texture, key)
		var mat := src.duplicate() as StandardMaterial3D
		mat.albedo_texture = tex
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON; mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		if LOOK2:   # v2: helle Rüstung/Stoff nicht ausbrennen (weich statt Toon-Stufe), leichter Randschein trennt die Figur vom Hintergrund
			mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY; mat.albedo_color = Color(0.84, 0.83, 0.8) * (0.86 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0)   # Web: einfacher Renderer zeigt helle Rüstung greller
			mat.rim_enabled = true; mat.rim = 0.35; mat.rim_tint = 0.6
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Zusatzknochen wie beim UAL-Skelett (T-Pose, gleiche Achsen) → Werkzeug-/Waffen-Offsets passen weiter
	for e in [["hand_r", "handR", Quaternion(0, 0, 0.707107, 0.707107)], ["lowerarm_l", "forearmL", Quaternion(0.011178, -0.011177, -0.707018, 0.707018)]]:
		var par := skel.find_bone(String(e[1]))
		var i := skel.get_bone_count(); skel.add_bone(String(e[0])); skel.set_bone_parent(i, par)
		var rest := Transform3D(skel.get_bone_global_rest(par).basis.inverse() * Basis(e[2] as Quaternion), Vector3.ZERO)
		if e[0] == "hand_r": rest.basis = rest.basis * Basis(Vector3.RIGHT, -PI / 2) * Basis.from_scale(Vector3.ONE * 1.3)   # Web-Hände ohne Handgelenk-Knick: Griff quer zum Unterarm (getestet), Werkzeug etwas kräftiger wie im Web
		skel.set_bone_rest(i, rest); skel.set_bone_pose(i, rest)
	if Models.vox:   # Würfelstil: Comic-Körper weg, Würfelkörper an dieselben Knochen
		if not p.has("seed"): p = p.duplicate(); p["seed"] = randi(); set_meta("pk_p", p)
		for mi in skel.find_children("*", "MeshInstance3D", false, false): mi.queue_free()
		VoxChar.make(skel, p)
	load("res://scripts/pk_anim.gd").install(self)   # eigene Clips VOR dem ersten Abspielen: Alle Figuren teilen sich die Liste, und wächst sie, während jemand läuft, stürzt Godot 4.5 ab
	play("Idle", 0.0)
	anim.seek(randf() * 2.0, true)

## Textur einfärben wie pkTex im Web (Farbton der Kleidung, Hautton, Haarfarbe); Ergebnis wird geteilt
static func _tex(src: Texture2D, k: Dictionary) -> Texture2D:
	if k.values().all(func(v): return v == null): return src
	var key := str(src.resource_path, k)
	if _tex_cache.has(key): return _tex_cache[key]
	var im := src.get_image(); im.decompress()
	if im.get_width() > 256: im.resize(256, 256, Image.INTERPOLATE_NEAREST)
	var sk = k.get("skin"); var hr = k.get("hair"); var hue = k.get("hue"); var sat := float(k.get("sat", 1.0) if k.get("sat") != null else 1.0)
	var mono = k.get("mono")   # Rüstung (Web pkTex mono): Kleidung einfarbig in Leder/Eisen, Muster bleibt als Helligkeit
	for y in im.get_height():
		for x in im.get_width():
			var c := im.get_pixel(x, y)
			var h := c.h * 360.0; var s := c.s; var v := c.v
			var out = null
			if hr != null:
				out = Color.from_hsv((hr as Color).h, minf(1.0, (hr as Color).s * (1.0 if s > 0.1 else 0.3) + 0.05), minf(1.0, (hr as Color).v * (0.4 + v * 0.9)))
			elif h >= 14 and h <= 38 and s > 0.25 and s < 0.68 and v > 0.72:
				if sk != null:
					var f := v / 0.99
					out = Color(minf(1, (sk as Color).r * f * c.r / 0.99), minf(1, (sk as Color).g * f * c.g / 0.67 * 0.98), minf(1, (sk as Color).b * f * c.b / 0.42 * 0.96))
			elif mono != null and s > 0.2 and v > 0.12 and (h < 12 or h > 48):
				out = Color.from_hsv(float(mono[0]) / 360.0, float(mono[1]), minf(1.0, v * float(mono[2])))
			elif hue != null and s > 0.2 and v > 0.45 and (h < 12 or h > 48):   # dunkle Töne (Haare, Bärte, Leder) bleiben
				out = Color.from_hsv(fposmod(h + float(hue), 360.0) / 360.0, minf(1.0, s * sat), v * (0.88 if sat > 1.0 else 1.0))
			if out != null: im.set_pixel(x, y, Color(out.r, out.g, out.b, c.a))
	var t := ImageTexture.create_from_image(im)
	_tex_cache[key] = t
	return t

func play(n: String, blend := 0.2, speed := 1.0) -> void:
	var k: String = MAP.get(n, "idle")
	if not anim.has_animation(k): k = "idle"
	if cur != k:
		anim.play(k, blend, speed)
		_item_pose(k)
		cur = k
	else: anim.speed_scale = speed

## Gegenstände mit Lage je Haltung (Meta „poses“: Animation → Drehung, „_“ = sonst), z. B. Bogen beim Spannen
## um 90° gedreht (sonst Kantenansicht wie ein Stock), Spaten beim Graben mit dem Blatt nach unten
func item_neu(c: Node3D) -> void:   # frisch in die Hand genommen: gleich die Lage der laufenden Bewegung
	if c and c.get_meta("poses", {}).get(cur) is Transform3D: c.transform = c.get_meta("poses")[cur]
func _item_pose(k: String) -> void:
	for ba in skel.get_children():
		if not ba is BoneAttachment3D: continue
		for c in ba.get_children():
			if c.has_meta("poses"):
				var ps: Dictionary = c.get_meta("poses")
				var z = ps.get(k, ps["_"])
				if z is Vector3: (c as Node3D).rotation_degrees = z; continue
				if cur == "" or not is_inside_tree(): (c as Node3D).transform = z; continue
				if c.has_meta("ptw") and (c.get_meta("ptw") as Tween).is_valid(): (c.get_meta("ptw") as Tween).kill()
				var tw := (c as Node3D).create_tween(); c.set_meta("ptw", tw); tw.tween_property(c, "transform", z, 0.06 if k in ["sword", "punch", "chop", "bow", "hieb0", "hieb1", "hieb2", "zwei0", "zwei1", "zwei2"] else 0.14)   # mit der Bewegung überblenden statt springen
