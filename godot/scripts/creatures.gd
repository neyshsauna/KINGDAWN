extends Node3D
## Alle Lebewesen der Welt: Wild, Wölfe, Banditenlager, Untote (nachts), Goblin-Überfälle.
## Werte angelehnt an die Browser-Version (Kingdawn 1.43).

const Creature := preload("res://scripts/creature.gd")
const Pieces := preload("res://scripts/pieces.gd")
const A := "res://assets/animals/"
const N := "res://assets/npc/"
const P := "res://assets/props/"

## Arten. scale/rot wurden im Testbild ausgemessen (tools: --creaturetest).
var SPEC := {
	"hirsch": {"nm": "Hirsch", "models": [A + "Doe.glb", A + "Stag.glb"], "scale": 0.28, "rot": 0.0, "height": 1.4, "hp": 30, "ai": "passive",
		"walk": 1.3, "run": 8.5, "walk_anim": 0.35, "flee_r": 15.0, "roam": 26.0, "carcass": true,
		"loot": {"meat": [2, 3], "hide": [1, 2], "bone": [0, 1]}, "anims": {"walk": "Run", "run": "Run"}},
	"fuchs": {"nm": "Fuchs", "model": A + "Fox.glb", "fuss": 1.78, "scale": 0.17, "rot": 0.0, "height": 0.5, "hp": 12, "ai": "passive",
		"walk": 1.2, "run": 7.0, "flee_r": 10.0, "roam": 20.0, "carcass": true, "loot": {"hide": 1, "meat": [0, 1]}},
	"huhn": {"nm": "Wildhuhn", "model": A + "Chicken.glb", "scale": 0.045, "rot": 0.0, "height": 0.45, "hp": 5, "ai": "passive",
		"walk": 0.7, "run": 3.6, "flee_r": 5.0, "roam": 10.0, "carcass": true, "loot": {"meat": 1, "fiber": [0, 1]}},
	"wildschwein": {"nm": "Wildschwein", "model": A + "Pig.glb", "scale": 0.14, "rot": 0.0, "height": 0.8, "hp": 45, "ai": "defensive",
		"tint": Color(0.36, 0.25, 0.19), "walk": 1.1, "run": 6.0, "dmg": 9, "reach": 1.4, "atk_cd": 1.4, "atk_len": 0.7, "hit_at": 0.3,
		"leash": 30.0, "roam": 18.0, "carcass": true, "loot": {"meat": [3, 4], "hide": [1, 2], "bone": [0, 1]}},
	"wildschaf": {"nm": "Wildschaf", "model": A + "Sheep.glb", "scale": 0.2, "rot": 0.0, "height": 0.9, "hp": 22, "ai": "passive",
		"walk": 0.9, "run": 5.5, "flee_r": 9.0, "roam": 16.0, "carcass": true, "loot": {"meat": [1, 2], "wool": [2, 3], "hide": [0, 1]}},
	"wolf": {"nm": "Wolf", "model": A + "Wolf.glb", "scale": 0.1, "rot": 90.0, "height": 0.8, "hp": 35, "ai": "hostile",
		"walk": 1.6, "run": 6.8, "run_anim": 1.8, "dmg": 8, "reach": 1.5, "atk_cd": 1.3, "atk_len": 0.6, "hit_at": 0.25, "aggro_r": 13.0,
		"leash": 45.0, "roam": 24.0, "carcass": true, "hunts": ["hirsch", "huhn", "wildschaf"], "loot": {"hide": 2, "meat": 1, "bone": [0, 1]},
		"anims": {"attack": "Walking"}},
	# Tiere der Biome (Namen aus der HTML-Fassung); shortcut: umgefärbte Fuchs-/Wolf-Modelle, bis es Würfeltiere gibt
	"polarfuchs": {"nm": "Polarfuchs", "biom": 1, "model": A + "Fox.glb", "fuss": 1.78, "scale": 0.16, "rot": 0.0, "height": 0.5, "hp": 12, "ai": "passive", "fell": "polar",
		"walk": 1.2, "run": 7.0, "flee_r": 10.0, "roam": 20.0, "carcass": true, "loot": {"hide": 1, "meat": [0, 1]}},
	"kamel": {"nm": "Kamel", "biom": 2, "model": A + "Camel.scn", "scale": 1.0, "rot": 0.0, "height": 2.2, "hp": 60, "ai": "passive",
		"walk": 1.3, "run": 6.0, "flee_r": 4.0, "roam": 16.0, "carcass": true, "loot": {"hide": 3, "meat": [4, 6]}},
	"polarwolf": {"nm": "Polarwolf", "biom": 1, "model": A + "Wolf.glb", "scale": 0.11, "rot": 90.0, "height": 0.85, "hp": 40, "ai": "hostile", "fell": "polar",
		"walk": 1.6, "run": 6.8, "run_anim": 1.8, "dmg": 9, "reach": 1.5, "atk_cd": 1.3, "atk_len": 0.6, "hit_at": 0.25, "aggro_r": 13.0,
		"leash": 45.0, "roam": 24.0, "carcass": true, "hunts": ["polarfuchs", "wildschaf"], "loot": {"hide": 2, "meat": 1, "bone": [0, 1]}, "anims": {"attack": "Walking"}},
	"kitfuchs": {"nm": "Kitfuchs", "biom": 2, "model": A + "Fox.glb", "fuss": 1.78, "scale": 0.13, "rot": 0.0, "height": 0.4, "hp": 10, "ai": "passive", "fell": "sand",
		"walk": 1.2, "run": 7.4, "flee_r": 11.0, "roam": 22.0, "carcass": true, "loot": {"hide": 1, "meat": [0, 1]}},
	"bandit": {"nm": "Bandit", "role": "bandit", "arms": ["club", "knife", "baxe", "bsword", "spear"], "shields": ["", "", "", "round"], "shield_col": Color(0.4, 0.3, 0.2), "height": 1.8, "hp": 45,
		"ai": "hostile", "walk": 1.6, "run": 4.6, "dmg": 8, "reach": 1.7, "atk_cd": 1.9, "atk_len": 1.0, "hit_at": 0.5, "aggro_r": 15.0,
		"leash": 32.0, "roam": 8.0, "warn": true, "loot": {"coin": [4, 12], "meat": [0, 1], "arw": [0, 3]}},
	"soldat": {"nm": "Soldat", "role": "wache", "arms": ["spear", "sword", "baxe", "mace", "spear"], "shields": ["kite", "kite", ""], "height": 1.8, "hp": 55, "ai": "hostile", "walk": 1.6, "run": 4.4,
		"dmg": 9, "reach": 1.7, "atk_cd": 1.8, "atk_len": 1.0, "hit_at": 0.5, "aggro_r": 14.0, "leash": 22.0, "roam": 7.0, "warn": true,
		"loot": {"coin": [6, 14], "ibar": [0, 1], "arw": [0, 2]}},
	"ritter": {"nm": "Ritter", "role": "ritter", "arms": ["sword", "gsword", "mace"], "shields": ["kite", "kite", ""], "height": 1.85, "hp": 95, "ai": "hostile", "walk": 1.5, "run": 4.0,
		"dmg": 13, "reach": 1.8, "atk_cd": 2.0, "atk_len": 1.1, "hit_at": 0.55, "aggro_r": 13.0, "leash": 20.0, "roam": 4.0, "warn": true,
		"loot": {"coin": [25, 40], "ibar": [1, 3]}},
	"untoter": {"nm": "Skelett", "pk": ["Skeleton", "Skeleton", "Skeleton_Archer"], "arms": ["sword", "club", "knife", "mace"], "height": 1.8, "hp": 30,
		"ai": "hostile", "walk": 1.0, "run": 2.3, "dmg": 7, "reach": 1.5, "atk_cd": 1.8, "atk_len": 1.0, "hit_at": 0.45, "aggro_r": 20.0,
		"leash": 120.0, "roam": 10.0, "burn": true, "blood": Color(0.2, 0.3, 0.12), "loot": {"bone": [0, 2]},
		"anims": {"run": "Walk"}, "run_anim": 1.4},
	"goblin": {"nm": "Goblin", "pk": ["Basic_Goblin", "Goblin_Warrior", "Goblin_Archer"], "arms": ["club", "knife", "baxe"], "scale": 0.8, "height": 1.4, "hp": 25,
		"ai": "hostile", "walk": 1.8, "run": 5.4, "dmg": 6, "reach": 1.4, "atk_cd": 1.3, "atk_len": 0.8, "hit_at": 0.4, "aggro_r": 18.0,
		"leash": 200.0, "roam": 10.0, "blood": Color(0.25, 0.4, 0.1), "loot": {"coin": [1, 6], "ore": [0, 1]}},
	"hoehlenwolf": {"nm": "Höhlenwolf", "model": A + "Wolf.glb", "scale": 0.14, "rot": 90.0, "height": 1.0, "hp": 50, "ai": "hostile", "tint": Color(0.32, 0.28, 0.26),
		"walk": 1.6, "run": 6.0, "run_anim": 1.6, "dmg": 10, "reach": 1.7, "atk_cd": 1.3, "atk_len": 0.6, "hit_at": 0.25, "aggro_r": 14.0,
		"leash": 30.0, "roam": 6.0, "carcass": true, "loot": {"hide": 3, "meat": 2, "bone": [1, 2]}, "anims": {"attack": "Walking"}},
	# Bosse der Geschichte
	"kraehe": {"nm": "Banditenkönig Krähe", "boss": true, "role": "bandit", "arms": ["baxe"], "scale": 1.12, "cloth": Color(0.12, 0.1, 0.12), "a": Color(0.18, 0.16, 0.2),
		"height": 2.0, "hp": 180, "ai": "hostile", "walk": 1.6, "run": 4.6, "dmg": 13, "reach": 1.9, "atk_cd": 1.6, "atk_len": 1.0, "hit_at": 0.5,
		"aggro_r": 16.0, "leash": 30.0, "roam": 4.0, "warn": true, "loot": {"coin": 40, "ibar": 2}},
	"steinwaechter": {"nm": "Der Steinwächter", "boss": true, "pk": ["Rock_Golem"], "scale": 1.45, "h_attack": "Punch_Cross", "height": 2.8, "hp": 320,
		"ai": "hostile", "walk": 1.0, "run": 2.6, "dmg": 18, "reach": 2.5, "atk_cd": 2.2, "atk_len": 1.3, "hit_at": 0.65, "aggro_r": 13.0,
		"leash": 30.0, "roam": 3.0, "warn": true, "loot": {"obs": 8, "gold": 8}},
	"urkeiler": {"nm": "Der Urkeiler", "boss": true, "model": A + "Pig.glb", "scale": 0.36, "rot": 0.0, "tint": Color(0.2, 0.14, 0.1), "height": 1.7, "hp": 260,
		"ai": "hostile", "walk": 1.2, "run": 7.2, "dmg": 16, "reach": 2.2, "atk_cd": 1.8, "atk_len": 0.8, "hit_at": 0.35, "aggro_r": 18.0,
		"leash": 60.0, "roam": 14.0, "warn": true, "carcass": true, "loot": {"hide": 12, "meat": 10, "bone": 6}},
	"herzog": {"nm": "Der Schwarze Herzog", "boss": true, "role": "ritter", "arms": ["gsword"], "scale": 1.25, "cloth": Color(0.08, 0.07, 0.09), "a": Color(0.16, 0.15, 0.18), "trim": Color(0.6, 0.1, 0.1),
		"height": 2.3, "hp": 450, "ai": "hostile", "walk": 1.5, "run": 4.2, "dmg": 20, "reach": 2.1, "atk_cd": 1.7, "atk_len": 1.1, "hit_at": 0.55,
		"aggro_r": 30.0, "leash": 400.0, "roam": 4.0, "warn": true, "loot": {"coin": 150, "gbar": 3}},
	"hund": {"nm": "Streunender Hund", "model": A + "Dog.glb", "scale": 0.2, "rot": 0.0, "height": 0.7, "hp": 40, "ai": "passive",
		"walk": 1.3, "run": 6.5, "flee_r": 3.0, "roam": 14.0, "dmg": 9, "reach": 1.4, "atk_cd": 1.1, "atk_len": 0.5, "hit_at": 0.25, "carcass": false,
		"loot": {}, "anims": {"attack": "Walking"}},
	"lich": {"nm": "Skelett-Lich", "boss": true, "pk": ["Skeleton_Lich"], "arms": ["gsword"], "scale": 1.35, "height": 2.5,
		"hp": 340, "ai": "hostile", "walk": 1.2, "run": 3.0, "dmg": 17, "reach": 2.0, "atk_cd": 1.7, "atk_len": 1.0, "hit_at": 0.45, "aggro_r": 16.0,
		"leash": 30.0, "roam": 4.0, "warn": true, "blood": Color(0.4, 0.2, 0.6), "loot": {"coin": 80, "gbar": 3, "obs": 5, "bone": 6},
		"anims": {"run": "Walk"}, "run_anim": 1.3},
	"f_ramm": {"nm": "Rammbock", "build": "ram", "height": 3.0, "hp": 240, "ai": "ram", "walk": 0.0, "run": 0.0, "roam": 0.0, "dmg": 0, "loot": {"wood": 8}},
	"f_blide": {"nm": "Blide", "build": "blide", "height": 6.0, "hp": 260, "ai": "siege", "walk": 0.0, "run": 0.0, "roam": 0.0, "fire_cd": 14.0, "hits": 2, "dmg": 0, "loot": {"wood": 12}},
	"f_kanone": {"nm": "Kanone", "build": "cannon", "height": 2.0, "hp": 220, "ai": "siege", "walk": 0.0, "run": 0.0, "roam": 0.0, "fire_cd": 10.0, "hits": 2, "dmg": 0, "loot": {"ibar": 3}},
	"katapult": {"nm": "Katapult", "build": "catapult", "height": 3.0, "hp": 160, "ai": "siege", "walk": 0.0, "run": 0.0, "roam": 0.0, "fire_cd": 9.0,
		"blood": Color(0.45, 0.32, 0.2), "loot": {"wood": [6, 10], "ibar": [0, 1]}},
	"berittener": {"nm": "Berittener Ritter", "role": "ritter", "horse": true, "arms": ["sword", "mace", "spear"], "shields": ["kite"], "height": 2.6, "hp": 150,
		"ai": "hostile", "walk": 2.4, "run": 7.5, "dmg": 15, "reach": 2.4, "atk_cd": 1.8, "atk_len": 1.0, "hit_at": 0.5, "aggro_r": 18.0, "leash": 40.0,
		"roam": 14.0, "warn": true, "loot": {"coin": [30, 50], "ibar": [1, 3]}},
	"zielscheibe": {"nm": "Zielscheibe", "build": "target", "height": 1.5, "hp": 9999, "ai": "dummy", "walk": 0.0, "run": 0.0, "roam": 0.0, "loot": {}},
	"strohpuppe": {"nm": "Strohpuppe", "build": "puppe", "height": 1.6, "hp": 9999, "ai": "dummy", "walk": 0.0, "run": 0.0, "roam": 0.0, "loot": {}},
	"waffenmeister": {"nm": "Waffenmeister", "role": "wache", "arms": ["wsword"], "height": 1.8, "hp": 60, "ai": "duel", "walk": 1.5, "run": 3.4,
		"dmg": 5, "reach": 1.7, "atk_cd": 2.3, "atk_len": 1.1, "hit_at": 0.55, "aggro_r": 30.0, "leash": 60.0, "roam": 1.0, "warn": true, "loot": {}},
	"dieb": {"nm": "Dieb", "role": "bandit", "arms": ["knife"], "height": 1.75, "hp": 30, "ai": "hostile", "walk": 1.5, "run": 4.0, "dmg": 5, "reach": 1.6, "atk_cd": 2.2, "atk_len": 1.0, "hit_at": 0.5,
		"aggro_r": 11.0, "leash": 26.0, "roam": 3.0, "warn": true, "loot": {"coin": [3, 8]}},
	"turnierritter": {"nm": "Turnierritter", "role": "ritter", "arms": ["sword"], "shields": ["kite"], "height": 1.85, "hp": 110, "ai": "duel", "walk": 1.5, "run": 3.8,
		"dmg": 9, "reach": 1.8, "atk_cd": 2.1, "atk_len": 1.1, "hit_at": 0.55, "aggro_r": 22.0, "leash": 40.0, "roam": 2.0, "warn": true, "loot": {}},
	"reisender": {"nm": "Reisender", "role": "bauer", "height": 1.75, "hp": 40, "ai": "caravan", "walk": 1.35, "run": 1.35, "roam": 0.0, "loot": {"coin": [1, 4]}},
	"karawane": {"nm": "Karawane", "model": A + "Horse.glb", "scale": 0.25, "rot": 0.0, "height": 1.7, "hp": 90, "ai": "caravan",
		"walk": 2.2, "run": 2.2, "roam": 0.0, "loot": {}},
	"verbuendeter": {"nm": "Verbündeter Krieger", "role": "wache", "arms": ["sword", "spear", "mace"], "shields": ["kite"], "herald": Color(0.2, 0.32, 0.62), "height": 1.8, "hp": 70,
		"ai": "ally", "walk": 1.8, "run": 4.6, "dmg": 11, "reach": 1.8, "atk_cd": 1.6, "atk_len": 1.0, "hit_at": 0.5, "roam": 8.0, "loot": {}},
	"speertraeger": {"nm": "Speerträger", "role": "wache", "arms": ["spear"], "shields": ["kite"], "herald": Color(0.2, 0.32, 0.62), "height": 1.8, "hp": 80,
		"ai": "ally", "walk": 1.8, "run": 4.4, "dmg": 9, "reach": 2.4, "atk_cd": 1.7, "atk_len": 1.0, "hit_at": 0.5, "roam": 8.0, "vs_horse": 2.5, "loot": {}},
	"bogenschuetze": {"nm": "Bogenschütze", "role": "wache", "arms": ["bow"], "shields": [""], "herald": Color(0.2, 0.32, 0.62), "height": 1.8, "hp": 45,
		"ai": "ally", "walk": 1.9, "run": 4.8, "dmg": 8, "reach": 1.6, "range": 28.0, "atk_cd": 2.4, "atk_len": 1.0, "hit_at": 0.5, "roam": 8.0, "loot": {}},
	"nordmann": {"nm": "Nordmann", "role": "nordmann", "arms": ["baxe", "baxe", "spear", "sword"], "shields": ["round", "round", "round", ""], "height": 1.9, "hp": 55,
		"ai": "hostile", "walk": 1.6, "run": 4.5, "dmg": 10, "reach": 1.8, "atk_cd": 1.8, "atk_len": 1.0, "hit_at": 0.5, "aggro_r": 15.0, "leash": 14.0,
		"roam": 5.0, "warn": true, "loot": {"coin": [4, 10], "ibar": [0, 1], "fish": [0, 2]}},
	"jarl": {"nm": "Jarl Ragnar", "boss": true, "role": "nordmann", "arms": ["gsword"], "scale": 1.3, "cloth": Color(0.5, 0.12, 0.08), "trim": Color(0.92, 0.72, 0.3), "jarl": true,
		"height": 2.4, "hp": 380, "ai": "hostile", "walk": 1.5, "run": 4.0, "dmg": 18, "reach": 2.2, "atk_cd": 1.8, "atk_len": 1.1, "hit_at": 0.55,
		"aggro_r": 14.0, "leash": 12.0, "roam": 3.0, "warn": true, "loot": {"coin": 150, "gbar": 3}},
	"soeldner": {"nm": "Söldner des Herzogs", "role": "wache", "arms": ["sword", "baxe", "mace", "spear"], "shields": ["kite", ""], "herald": Color(0.12, 0.1, 0.12), "height": 1.8, "hp": 60,
		"ai": "hostile", "walk": 1.6, "run": 4.4, "dmg": 10, "reach": 1.7, "atk_cd": 1.8, "atk_len": 1.0, "hit_at": 0.5, "aggro_r": 30.0, "leash": 400.0,
		"roam": 6.0, "warn": true, "loot": {"coin": [5, 12]}},
}

var world
var list: Array = []
var camps: Array = []        # {pos, alive, cleared, node}
var day := 1
var _night_spawned := 0
var _spawn_t := 0.0
var _was_day := true
var kills := {}

func setup(w) -> void:
	world = w
	# Untote: Laufen statt Schlurfen-Rennen
	_spawn_wildlife()
	_build_camps()

var rng_fixed := RandomNumberGenerator.new()
func _rand_spot(min_d: float, max_d: float, center: Vector3, tries := 40, fixed := false) -> Vector3:
	for i in tries:
		var a := (rng_fixed.randf() if fixed else randf()) * TAU
		var r := lerpf(min_d, max_d, rng_fixed.randf() if fixed else randf())
		var p := center + Vector3(cos(a) * r, 0, sin(a) * r)
		var half: float = world.SIZE * 0.5 - 8.0
		if absf(p.x) > half or absf(p.z) > half: continue
		if world.walkable(p) and not world.in_lake(p, 10.0):
			p.y = world.h(p.x, p.z); return p
	return Vector3.INF

func spawn(kind: String, pos: Vector3, opts := {}) -> Node3D:
	var c := Node3D.new()
	c.set_script(Creature)
	add_child(c)
	var sp: Dictionary = SPEC[kind]
	if not opts.is_empty(): sp = sp.duplicate(); sp.merge(opts, true); Volk.kampf(sp, kind)
	c.setup(world, self, kind, sp, pos)
	if SPEC[kind].has("tint"): _tint(c.model, SPEC[kind]["tint"])
	if SPEC[kind].has("fell"): _fell(c.model, SPEC[kind]["fell"])
	if SPEC[kind].get("burn", false): c.burn = true
	# ferne Figuren sind nur noch Punkte → nicht zeichnen (spart viele Zeichenaufrufe, v. a. Nordmänner über dem See)
	var vr: float = 140.0 if SPEC[kind].get("boss", false) else 80.0
	for m in c.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).visibility_range_end = vr; (m as GeometryInstance3D).visibility_range_end_margin = 8.0
	list.append(c)
	return c

## Fell der Biome-Tiere: Würfelfarben umfärben, Helligkeitsstufen bleiben, sehr dunkle Würfel (Augen, Nase) auch
static var _fell_cache := {}
func _fell(n: Node3D, art: String) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		var key := [mi.mesh, art]
		if not _fell_cache.has(key):
			var neu := ArrayMesh.new()
			for si in mi.mesh.get_surface_count():
				var a: Array = mi.mesh.surface_get_arrays(si)
				if a[Mesh.ARRAY_COLOR] == null: neu = null; break   # kein Würfelnetz → Original lassen
				var cs: PackedColorArray = a[Mesh.ARRAY_COLOR]
				for i in cs.size():
					var v := cs[i].get_luminance()
					if v < 0.1: continue
					var t := smoothstep(0.12, 0.6, v)
					cs[i] = Color(0.62, 0.66, 0.72).lerp(Color(0.88, 0.90, 0.93), t) if art == "polar" else Color(0.62, 0.46, 0.28).lerp(Color(0.86, 0.74, 0.52), t)
				a[Mesh.ARRAY_COLOR] = cs
				neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); neu.surface_set_material(si, mi.mesh.surface_get_material(si))
			_fell_cache[key] = neu
		if _fell_cache[key]: mi.mesh = _fell_cache[key]

func _tint(n: Node3D, col: Color) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null: continue
			var nm := mat.duplicate() as StandardMaterial3D
			var lum: float = mat.albedo_color.get_luminance()
			nm.albedo_color = col * (0.55 + lum * 0.9)
			m.set_surface_override_material(s, nm)

const WILD := {"hirsch": 9, "fuchs": 4, "huhn": 6, "wildschwein": 4, "wildschaf": 6, "hund": 3}
const WILD_BIOM := {"polarfuchs": 4, "kitfuchs": 5, "kamel": 6}   # nur in Welten mit Biomen
## In welchen Gebieten eine Art lebt (HTML: jede Art nur in ihrem Gebiet; Waldtiere auch im Dschungel, Wildschafe auch im Schnee)
func _heimat(k: String, p: Vector3) -> bool:
	var b := Biome.bei(p)
	if SPEC[k].has("biom"): return b == int(SPEC[k]["biom"])
	return b == Biome.GRAS or b == Biome.DSCHUNGEL or (b == Biome.SCHNEE and k == "wildschaf")
func wild() -> Dictionary:
	if not Biome.an: return WILD
	var d := WILD.duplicate(); d.merge(WILD_BIOM); return d
const HERD := {"hirsch": 3, "wildschaf": 3, "huhn": 3, "hund": 1, "kamel": 3}
func _spawn_wildlife() -> void:
	var c: Vector3 = world.HUT_POS
	var W := wild()
	for k in W:
		var n: int = roundi(W[k] * world.area_f() * (0.25 if SPEC[k].has("biom") else 1.0))   # ein Gebiet ist etwa ein Viertel der Welt
		var tries := 0
		while n > 0 and tries < 30 * world.area_f():
			tries += 1
			var hp := _rand_spot(28.0, world.SIZE * 0.45, c)
			if hp == Vector3.INF or not _heimat(k, hp): continue
			for j in mini(int(HERD.get(k, 1)), n):
				var p := hp + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
				if not world.walkable(p) or not _heimat(k, p): p = hp
				spawn(k, Vector3(p.x, world.h(p.x, p.z), p.z)); n -= 1
	# Wolfsrudel weit weg vom Start
	for pack in roundi(2 * world.area_f()):
		var hp := _rand_spot(95.0, world.SIZE * 0.48, c)
		if hp == Vector3.INF or Biome.bei(hp) == Biome.WUESTE: continue
		for j in 3:
			spawn("polarwolf" if Biome.bei(hp) == Biome.SCHNEE else "wolf", hp + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))

func _count(kind: String) -> int:
	var n := 0
	for c in list:
		if c.kind == kind and c.alive() and c.cave < 0: n += 1
	return n

# ---------------- Banditenlager ----------------
func _build_camps() -> void:
	var c: Vector3 = world.HUT_POS
	rng_fixed.seed = 4711 + world.world_seed
	for k in roundi(2 * world.area_f()):
		var p := _rand_spot(90.0, world.SIZE * 0.46, c, 80, true)
		if p == Vector3.INF: continue
		var ok := true
		for o in camps:
			if o["pos"].distance_to(p) < 70.0: ok = false
		if not ok: continue
		p = level_camp(p)
		var node := _camp_props(p)
		var cp := {"pos": p, "cleared": false, "node": node, "n": 0}
		camps.append(cp)
		for j in 3 + k % 2:
			var bp := p + Vector3(0, 0, randf_range(3.2, 4.5)).rotated(Vector3.UP, randf() * TAU)   # ums Feuer, nicht hinein
			if not world.walkable(bp): bp = p
			var b = spawn("bandit", Vector3(bp.x, world.h(bp.x, bp.z), bp.z))
			b.camp = camps.size() - 1
			cp["n"] += 1

## Lagerplatz einebnen: Mitte aufs Blockraster, ganze Fläche auf eine Blockhöhe – sonst schweben Stämme über den Stufen.
## 6. Wert im Pad = vom Weltaufbau erzeugt, wird nicht gespeichert (entsteht beim Laden neu)
const CAMP_R := 14.0
func level_camp(p: Vector3) -> Vector3:
	p = p.snapped(Vector3.ONE * 1.0)
	var hh := 0.0
	for k in 16: hh += world.h(p.x + cos(k * TAU / 16.0) * 6.0, p.z + sin(k * TAU / 16.0) * 6.0) / 16.0
	hh = maxf(snappedf(hh, 0.5), world.WATER_H + 0.7)
	world.apply_pad([p.x, p.z, CAMP_R, hh, world.pad_edge_for(p.x, p.z, CAMP_R, hh), 1.0])
	p.y = world.h(p.x, p.z)
	return p

## Banditen- oder Goblinlager aus Würfelteilen (vox_camp.gd), je Lager anders (eigener Zufall aus der Lage).
## Acht feste Plätze ums Feuer, damit nichts ineinander steht: hinten Käfig/Totem, vorn Zugang, links/rechts Beute und Waffen, schräg die Zelte.
const CAGE_SPOT := Vector3(0, 0, -6.5)
const Vc := preload("res://scripts/vox_camp.gd")
func _camp_props(p: Vector3, gob := false) -> Node3D:
	var root := Node3D.new(); add_child(root)
	root.position = p
	var r := RandomNumberGenerator.new(); r.seed = hash(Vector2i(int(p.x), int(p.z)))
	world.clear_area(p, 15.0)
	root.add_child(Vc.fire())
	if r.randf() < 0.7: root.add_child(Vc.piece("pot"))
	# Käfigstelle genauso bestimmen wie quests._make_cage (erste begehbare von 8 Drehungen)
	var turn := 0
	for k in 8:
		if world.walkable(p + CAGE_SPOT.rotated(Vector3.UP, TAU * k / 8.0)): turn = k; break
	var at := func(slot: float, d: float) -> Vector3:   # Platz: 0 = Käfig, 4 = Zugang, dazwischen im Uhrzeigersinn; auf halbe Blöcke gerastet
		return (Vector3(0, 0, -d).rotated(Vector3.UP, TAU * (turn + slot) / 8.0)).snapped(Vector3.ONE * 0.5)
	var put := func(n: Node3D, lp: Vector3, ry := 0.0) -> bool:   # nur auf festem Boden
		if world.in_lake(p + lp, 1.5): n.free(); return false
		n.position = Vector3(lp.x, world.h(p.x + lp.x, p.z + lp.z) - p.y, lp.z); n.rotation.y = snappedf(ry, PI * 0.5); root.add_child(n); return true
	var to_fire := func(lp: Vector3) -> float: return atan2(-lp.x, -lp.z)
	# Sitzstämme an drei Seiten des Feuers, der Zugang bleibt frei
	for k in [0, 2, 6]:
		var sp: Vector3 = at.call(k, 2.5)
		put.call(Vc.piece("log", r.randi() % 4), sp, to_fire.call(sp))
	# Zelte schräg ums Feuer, Eingang zur Mitte
	var slots := [1, 3, 5, 7]; var nt := 3 if gob else 2 + r.randi() % 3
	for k in 4: slots.append(slots.pop_at(r.randi() % (4 - k)))
	var loot := []   # [Art, Knoten] für lagerbeute.gd
	var loot_put := func(k: String, lp: Vector3, ry: float, kind := "") -> void:
		var n := Vc.piece(k); n.set_meta("nomerge", true)
		n.position = Vector3(lp.x, world.h(p.x + lp.x, p.z + lp.z) - p.y, lp.z); n.rotation.y = snappedf(ry, PI * 0.5); root.add_child(n)
		var sb := StaticBody3D.new(); sb.collision_layer = 2; sb.collision_mask = 0; var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
		bx.size = Vector3(0.9, 0.7, 0.7); cs.shape = bx; cs.position.y = 0.35; sb.add_child(cs); n.add_child(sb)
		loot.append([kind if kind != "" else k, n])
	for sl in slots.slice(0, nt):
		var tp: Vector3 = at.call(sl, 9.5)
		var ry := snappedf(to_fire.call(tp) + r.randf_range(-0.2, 0.2), PI * 0.5)
		var tk := "hut" if gob else "tent"
		if world.in_lake(p + tp, 2.5): continue
		put.call(Vc.piece(tk, r.randi() % 4), tp, ry)
		var fl := Vc.piece("floor_" + tk); fl.scale.y = 0.15; put.call(fl, tp, ry)
		var wl := Vc.walls(tk); wl.position = Vector3(tp.x, world.h(p.x + tp.x, p.z + tp.z) - p.y, tp.z); wl.rotation.y = ry; root.add_child(wl)
		var loc := func(x: float, z: float) -> Vector3: return tp + Vector3(x, 0, z).rotated(Vector3.UP, ry)
		if gob:
			for a in range(1, 9): world.add_obstacle(p + loc.call(sin(a * TAU / 9.0) * 2.0, cos(a * TAU / 9.0) * 2.0), 0.55)   # Figuren gehen außen herum oder durch den Eingang
		else:
			for z in [-2.0, -0.7, 0.7, 2.0]: for sx in [-1, 1]: world.add_obstacle(p + loc.call(sx * 2.0, z), 0.6)
			world.add_obstacle(p + loc.call(0.0, -2.4), 0.8)
		var ls := 1.0 if r.randf() < 0.5 else -1.0
		put.call(Vc.piece("fur", r.randi() % 3), loc.call(ls * 0.95, -0.2), ry)
		if not gob: put.call(Vc.piece("fur", r.randi() % 3), loc.call(-ls * 0.95, 0.7), ry)
		loot_put.call(["chest", "crate", "sack"][r.randi() % 3], loc.call(-ls * 0.45, -1.45 if not gob else -1.15), ry)
		root.set_meta("tents", root.get_meta("tents", []) + [p + tp])
	for sl in slots.slice(nt): put.call(Vc.piece("fur", r.randi() % 3), at.call(sl, 5.0), r.randf() * TAU)
	# Beute: Truhe vorn, Kisten, Fässer und Säcke dahinter
	var side := 2 if r.randf() < 0.5 else 6
	var lp: Vector3 = at.call(side, 6.5); var cp: Vector3 = at.call(side, 5.0)
	loot_put.call("chest", cp, to_fire.call(cp), "big" if gob else "chest")
	root.set_meta("loot", loot)
	var q := lp.cross(Vector3.UP).normalized()
	for k in 3:
		var kind: String = ["crate", "barrel", "sack"][(k + r.randi() % 2) % 3]
		var kp: Vector3 = (lp + q * (k - 1) * 1.0).snapped(Vector3.ONE * 0.5)
		if put.call(Vc.piece(kind, r.randi() % 3), kp) and kind == "crate" and r.randf() < 0.5:
			var top := Vc.piece("sack", r.randi() % 3); top.position = root.get_child(-1).position + Vector3(0, 0.75, 0); root.add_child(top)
	world.add_obstacle(p + lp, 1.3)
	# Waffen und Feuerholz gegenüber
	var wp: Vector3 = at.call(8 - side, 5.0)
	if put.call(Vc.piece("rack"), wp, to_fire.call(wp)): world.add_obstacle(p + wp, 0.7, 0.45, 1.4)
	var hp: Vector3 = at.call(8 - side, 7.5)
	if put.call(Vc.piece("pile"), hp, to_fire.call(hp)): world.add_obstacle(p + hp, 1.0, 0.7, 0.8)
	# Rücken: Palisade; Zugang: Fackeln (Banditen) oder Schädelpfähle (Goblins)
	var w := at.call(2, 1.0).normalized() as Vector3
	if gob or r.randf() < 0.5:
		for k in [-1, 1]:
			var pp: Vector3 = at.call(0, 11.0) + (w * 1.5 * k)
			put.call(Vc.piece("stakes", r.randi() % 3), pp, to_fire.call(at.call(0, 11.0)))
	for k in [-1, 1]: put.call(Vc.piece("spike", 0) if gob else Vc.torch(), (at.call(4, 10.5) + w * 2.0 * k).snapped(Vector3.ONE * 0.5), to_fire.call(at.call(0, 9.0)))
	if gob:
		var tq: Vector3 = at.call(0, 6.0); put.call(Vc.piece("totem"), tq, to_fire.call(tq)); world.add_obstacle(p + tq, 0.7, 0.45, 3.0)
		put.call(Vc.piece("bones", r.randi() % 3), at.call(0.6, 4.0), r.randf() * TAU)
		for k in [-1, 1]: put.call(Vc.torch(), (tq + w * 2.0 * k).snapped(Vector3.ONE * 0.5))
	world.add_obstacle(p, 1.0)
	load("res://scripts/merge.gd").merge(root)
	for m in root.find_children("*", "GeometryInstance3D", true, false): (m as GeometryInstance3D).visibility_range_end = 180.0
	return root

# ---------------- Laufzeit ----------------
const AnimLod := preload("res://scripts/anim_lod.gd")
var _far_t := 0.0
func _process(dt: float) -> void:
	if world.player == null: return
	var pp: Vector3 = world.player.global_position
	_far_t += dt
	var far_tick := _far_t > 0.5
	if far_tick: _far_t = 0.0
	for c in list.duplicate():
		if not is_instance_valid(c): continue
		var d: float = Vector2(c.position.x - pp.x, c.position.z - pp.z).length()
		if absf(c.position.y - pp.y) > 40.0: d = 999.0     # Höhle ↔ Oberfläche
		var vis := d < 160.0
		if c.visible != vis: c.visible = vis
		AnimLod.apply(c, d, dt)
		if d < 35.0: c.tick(dt, true)
		elif d < 90.0:   # Mittelfeld: jedes 2. Bild (versetzt), halbiert die KI-Last im Handy-Browser
			if (Engine.get_process_frames() + c.get_instance_id()) % 2 == 0: c.tick(minf(dt * 2.0, 0.1), true)
		elif far_tick: c.tick(0.5, false)
	_spawn_t += dt
	if _spawn_t > 3.0:
		_spawn_t = 0.0; _spawner()

func _spawner() -> void:
	var is_day: bool = world.is_day()
	if is_day and not _was_day:
		day += 1; _night_spawned = 0
	_was_day = is_day
	var pp: Vector3 = world.player.global_position
	# Nachts: Untote (Anfängerschutz: in der 1. Nacht höchstens 2)
	if not is_day and not world.player_dead and world.surv.dif() > 0:   # Friedlich: keine Untoten
		var maxz := (mini(2 + day, 7) + (2 if world.surv.dif() == 2 else 0)) * (2 if world.events and world.events.blood else 1)   # Blutmond: doppelt
		if _count("untoter") < maxz and _night_spawned < maxz + 2 and randf() < 0.5:
			var p := _rand_spot(26.0, 42.0, pp)
			if p != Vector3.INF and p.distance_to(world.HUT_POS) > 10.0:
				spawn("untoter", p); _night_spawned += 1
				if _night_spawned == 1: world.toast("Es ist Nacht – Untote streifen umher. Bleib in der Nähe deines Feuers oder schlaf im Bett.")
	# Wild nachfüllen (weit weg vom Spieler)
	var W := wild()
	for k in W:
		if _count(k) < int(W[k] * 0.7):
			var p := _rand_spot(70.0, 130.0, pp)
			if p != Vector3.INF and _heimat(k, p): spawn(k, p)
	# Goblin-Überfall: ab Tag 4, nachts, alle 2 Nächte
	if not is_day and day >= 4 and day % 2 == 0 and not _raid_done.has(day) and world.surv.dif() > 0:   # Friedlich: keine Überfälle
		_raid_done[day] = true
		var p: Vector3 = world.goblins.raid_from(raid_goal(self))   # kein besetztes Lager mehr = kein Überfall
		if p != Vector3.INF:
			for i in mini(2 + day / 3, 6):
				var g = spawn("goblin", p + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))
				g.raid = true
			world.toast("Goblins greifen an! Sie kommen auf dein Lager zu.")

var _raid_done := {}
func raid_goal(_c) -> Vector3:
	if _c.has_meta("btgoal"): return _c.get_meta("btgoal")
	return world.settlers.base() if world.settlers else world.HUT_POS

## Raster (2 m) der lebenden Tiere, einmal pro Bild: separate() prüft nur die Nachbarzellen statt aller Tiere (vorher jedes Tier gegen jedes)
var _grid := {}
var _hostiles := []   # lebende Feinde, einmal pro Bild (nearest_hostile wird von jeder Figur jedes Bild gefragt)
var _grid_f := -1
func _grid_build() -> void:
	_grid_f = Engine.get_process_frames(); _grid.clear(); _hostiles.clear()
	for o in list:
		if not is_instance_valid(o) or not o.alive(): continue
		if o.spec.get("ai", "") == "hostile" and not _kam(o): _hostiles.append(o)
		var k := Vector2i(floori(o.position.x * 0.5), floori(o.position.z * 0.5))
		if _grid.has(k): (_grid[k] as Array).append(o)
		else: _grid[k] = [o]

func separate(c, np: Vector3) -> Vector3:
	if _grid_f != Engine.get_process_frames(): _grid_build()
	var cx := floori(np.x * 0.5); var cz := floori(np.z * 0.5)
	for gx in range(cx - 1, cx + 2):
		for gz in range(cz - 1, cz + 2):
			var cell = _grid.get(Vector2i(gx, gz))
			if cell == null: continue
			for o in cell:
				if o == c or not is_instance_valid(o): continue
				var d := Vector2(np.x - o.position.x, np.z - o.position.z)
				var l := d.length()
				if l < 0.9 and l > 0.001:
					var weg := Vector3(d.x, 0, d.y) / l * (0.9 - l) * 0.5
					np += weg
					if c.speed > 0.3: np += Vector3(-weg.z, 0, weg.x)   # Gegenverkehr: beide weichen zur selben Seite aus statt sich festzuschieben
	var pp: Vector3 = world.player.global_position
	var dp := Vector2(np.x - pp.x, np.z - pp.z)
	if dp.length() < 0.8 and dp.length() > 0.001: np += Vector3(dp.x, 0, dp.y) / dp.length() * (0.8 - dp.length())
	return np

func near_prey(c, r: float) -> Variant:
	if c.has_meta("prey"):
		var pr = c.get_meta("prey")
		if is_instance_valid(pr) and pr.alive(): return pr
	var hunts: Array = c.spec.get("hunts", [])
	var best = null; var bd := r
	if c.has_meta("btf") and world.realm.gate_closed(world.realm.places[int(c.get_meta("btf"))]): return null   # erst das Tor, die Besatzung ist hinter der Mauer
	if c.has_meta("btf"):   # Heer stürmt eine Burg: kämpft gegen deren Besatzung
		var fpl: Dictionary = world.realm.places[int(c.get_meta("btf"))]
		for g in fpl.get("guards", []):
			if is_instance_valid(g) and g.alive():
				var d1: float = c.position.distance_to(g.position)
				if d1 < bd + 40.0: bd = d1; best = g
		return best
	if c.fortress >= 0 and world.realm and not world.realm.battle.is_empty() and world.realm.battle["pl"] == world.realm.places[c.fortress]:
		for u in world.realm.battle["units"]:   # Besatzung verteidigt die Burg gegen das fremde Heer
			if is_instance_valid(u) and u.alive():
				var d2: float = c.position.distance_to(u.position)
				if d2 < bd + 30.0: bd = d2; best = u
		if best: return best
	if c.has_meta("bt"):   # Heer eines Reichs: kämpft gegen die Dorfwachen des Ziels
		for s in world.settlers.list:
			if is_instance_valid(s) and s.alive() and s.has_meta("vguard") and s.villager == String(c.get_meta("bt")):
				var d0: float = c.position.distance_to(s.position)
				if d0 < bd + 30.0: bd = d0; best = s
		if c.has_meta("btown"):   # greift deinen Ort an: dein Trupp zählt mit
			for u in world.realm.army_alive():
				if c.position.distance_to(u.position) < bd: bd = c.position.distance_to(u.position); best = u
		return best
	# Feinde greifen auch dein Heer an
	if world.realm and (c.fortress < 0 or (world.diplomacy and world.diplomacy.hostile(c.fortress))):
		for u in world.realm.army:
			if is_instance_valid(u) and u.alive():
				var du: float = c.position.distance_to(u.position)
				if du < bd: bd = du; best = u
	# Feinde greifen auch Siedler an
	if world.settlers:
		for s in world.settlers.settlers():
			if s.asleep or not s.alive(): continue
			var d: float = c.position.distance_to(s.position)
			if d < bd: bd = d; best = s
	if best: return best
	if hunts.is_empty(): return null
	for o in list:
		if o == c or not o.alive() or not (o.kind in hunts): continue
		var d: float = c.position.distance_to(o.position)
		if d < bd: bd = d; best = o
	return best

## Getroffen → Nachbarn derselben Gruppe greifen mit an
func alarm(c) -> void:
	for o in list:
		if o == c or not o.alive() or (_kam(o) and not _kam(c)): continue
		if o.kind == c.kind and o.position.distance_to(c.position) < 16.0 and o.spec.get("ai", "") != "passive":
			o.aggro = true; o.aware = 1.2; o.alert = true; o.last_seen = world.player.global_position

## Soldat deines Volks (Volk-Modus)
func _kam(c) -> bool: return world.laufbahn != null and world.laufbahn.eigen(c)
## Deine Schläge und Pfeile gehen an Kameraden vorbei, solange ihr zusammen kämpft
func _mitkaempfer(c) -> bool: return _kam(c) and (c.has_meta("fz") or not world.realm.battle.is_empty())

func died(c, by) -> void:
	if world.story: world.story.on_death(c, by)
	if c.fortress >= 0 and world.realm: world.realm.guard_died(c)
	if world.laufbahn: world.laufbahn.besiegt(c, by)
	if is_instance_valid(by) and "spec" in by and by.spec.get("ai", "") == "pet": dog_xp(by, 5.0 if c.spec.get("role", "") != "" else 4.0)
	if by == world.player:
		kills[c.kind] = int(kills.get(c.kind, 0)) + 1
		if world.skills: world.skills.gain("kill", clampi(int(c.max_hp / 4.0), 2, 60))
	if c.has_meta("gob"): world.goblins.died(int(c.get_meta("gob")))
	if c.camp >= 0 and c.camp < camps.size():
		var cp: Dictionary = camps[c.camp]
		var alive_n := 0
		for o in list:
			if o.camp == c.camp and o.alive(): alive_n += 1
		if alive_n == 0 and not cp["cleared"]:
			cp["cleared"] = true
			world.surv.add("coin", 25); world.surv.add("ibar", 2); world.surv.add("arw", 6)
			world.toast("Banditenlager ausgehoben! Du findest Münzen, Eisen und Pfeile in ihren Kisten.")
			if world.events and randf() < 0.6: world.events.new_treasure()

## Reittier zähmen (HTML tameHorse): aus der Hand füttern, bis es vertraut. Danach steht es als Reittier bereit oder wartet auf ein Gehege
const FUTTER := [["carrot", 30.0, "Karotte"], ["wheat", 22.0, "Weizen"], ["berry", 12.0, "Beeren"]]
func feed_mount(c) -> void:
	for f in FUTTER:
		if world.surv.count(f[0]) <= 0: continue
		world.surv.inv[f[0]] -= 1; world.surv.changed.emit()
		var v: float = minf(100.0, float(c.get_meta("trust", 0.0)) + f[1] * randf_range(0.75, 1.25)); c.set_meta("trust", v)
		world.sound.play("cloth", c.global_position + Vector3(0, 1.5, 0), -4.0, 1.2)
		if v < 100.0: c.home = c.position; c.goal = c.position; return world.toast(tr("%s frisst %s aus deiner Hand. Vertrauen: %d %%") % [tr(String(c.spec["nm"])), tr(f[2]), int(v)])
		var p: Vector3 = c.global_position; var art: String = c.kind; var yw: float = c.yaw; remove(c)
		if world.ride.stall(art, p, yw): world.toast(tr("Das Kamel vertraut dir jetzt! Mit einem Sattel (Werkbank) kannst du es reiten (H)."))
		else: world.surv.add(world.farm.item(art), 1); world.toast(tr("Das Kamel vertraut dir jetzt! Du hast schon ein Reittier draußen – setz das Kamel in ein Gehege."))
		return
	world.toast(tr("Kamele fressen Karotten, Weizen oder Beeren. Du hast nichts dabei."))

## Karawane; in der Wüste ziehen Kamele statt Pferde
func karawane(p: Vector3, opts := {}) -> Node3D:
	var o := opts.duplicate()
	if Biome.bei(p) == Biome.WUESTE: o.merge({"model": A + "Camel.scn", "scale": 1.0, "height": 2.2, "sattel": true})
	return spawn("karawane", p, o)

## Hund mit Knochen zähmen: folgt dem Spieler und beißt Feinde in seiner Nähe
func tame(c, quiet := false) -> void:
	c.spec = c.spec.duplicate(); c.spec["ai"] = "pet"; c.spec["nm"] = "Dein Hund"
	c.state = "idle"
	if not quiet:
		world.toast("Der Hund frisst den Knochen und folgt dir jetzt! Er beißt Feinde in deiner Nähe.")
		world.sound.play("growl", c.global_position, -10.0, 1.6)

## Hundestufen (Web dogMax/dogXN/dogXP): Stufe 1–10, mehr Leben (+37,5 %) und stärkerer Biss (+25 %) je Stufe
func dog_max(c) -> float: return 40.0 * (1.0 + 0.375 * (int(c.get_meta("dlv", 1)) - 1))
func dog_need(lv: int) -> int: return 8 + lv * 6
func dog_xp(c, n: float) -> void:
	var lv := int(c.get_meta("dlv", 1))
	if lv >= 10: return
	var xp: float = float(c.get_meta("dxp", 0.0)) + n
	if xp >= dog_need(lv):
		xp -= dog_need(lv); lv += 1; c.set_meta("dlv", lv)
		c.spec["hp"] = dog_max(c); c.hp = dog_max(c)
		world.toast("🐕 Dein Hund ist jetzt Stufe %d! Mehr Leben und stärkerer Biss." % lv)
	c.set_meta("dxp", xp)

func remove(c) -> void:
	list.erase(c)
	c.queue_free()

## Lebewesen direkt vor dem Spieler (für Angriff/Ausnehmen)
func in_front(pos: Vector3, fwd: Vector3, reach: float, want_dead := false) -> Variant:
	var best = null; var bs := -1e9
	for c in list:
		if not is_instance_valid(c): continue
		if want_dead != (c.state == "carcass"): continue
		if not want_dead and not c.alive(): continue
		if c.has_meta("army") or c.spec.get("ai", "") == "ally" or _mitkaempfer(c): continue   # eigene Soldaten nicht anvisieren
		var d := Vector3(c.position.x - pos.x, 0, c.position.z - pos.z)
		var l := d.length()
		if l > reach + float(c.spec.get("height", 1.0)) * 0.3: continue
		var dot := d.normalized().dot(Vector3(fwd.x, 0, fwd.z).normalized()) if l > 0.2 else 1.0
		if dot < 0.35: continue
		var s := dot * 2.0 - l
		if s > bs: bs = s; best = c
	return best

## Alle Lebewesen in einem Kegel treffen (Schwerthieb)
func hit_cone(pos: Vector3, fwd: Vector3, reach: float, dmg: float, by) -> int:
	var n := 0
	for c in list.duplicate():
		if not is_instance_valid(c) or not c.alive(): continue
		var d := Vector3(c.position.x - pos.x, 0, c.position.z - pos.z)
		var l := d.length()
		if l > reach + 0.4: continue
		if l > 0.3 and d.normalized().dot(Vector3(fwd.x, 0, fwd.z).normalized()) < 0.4: continue
		if c.has_meta("army") or c.spec.get("ai", "") in ["ally", "pet"] or _mitkaempfer(c): continue   # eigene Leute nicht treffen
		c.take_damage(dmg, by); n += 1
	return n

## Pfeil: erstes Lebewesen nahe der Flugbahn
func hit_point(p: Vector3, r: float) -> Variant:
	for c in list:
		if not is_instance_valid(c) or not c.alive() or c.has_meta("army") or _mitkaempfer(c): continue
		var hgt: float = float(c.spec.get("height", 1.0))
		var cp: Vector3 = c.position
		if Vector2(p.x - cp.x, p.z - cp.z).length() < r + hgt * 0.25 and p.y > cp.y - 0.2 and p.y < cp.y + hgt + 0.2:
			return c
	return null

func nearest_hostile(p: Vector3, r: float) -> Variant:
	if _grid_f != Engine.get_process_frames(): _grid_build()
	var best = null; var bd := r
	for c in _hostiles:
		if is_instance_valid(c) and c.alive():
			var d: float = c.position.distance_to(p)
			if d < bd: bd = d; best = c
	return best

## Wild für Jäger-Siedler (nicht schon von einem anderen Jäger verfolgt)
func find_game(center: Vector3, r: float, hunter) -> Variant:
	var best = null; var bd := r
	for c in list:
		if not (c.alive() or c.state == "carcass") or c.spec.get("ai", "") == "hostile": continue
		if c.get_meta("hunter", null) != null and c.get_meta("hunter") != hunter and is_instance_valid(c.get_meta("hunter")): continue
		var d: float = c.position.distance_to(center)
		if d < bd: bd = d; best = c
	if best: best.set_meta("hunter", hunter)
	return best

func hostile_near(p: Vector3, r: float) -> bool:
	for c in list:
		if c.alive() and c.spec.get("ai", "") == "hostile" and c.position.distance_to(p) < r and not _kam(c): return true
	return false

func save_state() -> Dictionary:
	var cs := []
	for cp in camps: cs.append(cp["cleared"])
	var pets := 0; var dogs := []
	for c in list:
		if c.spec.get("ai", "") == "pet" and c.alive(): pets += 1; dogs.append([int(c.get_meta("dlv", 1)), float(c.get_meta("dxp", 0.0)), int(c.get_meta("dmode", 0))])
	return {"day": day, "camps": cs, "kills": kills, "pets": pets, "dogs": dogs}

func load_state(d: Dictionary) -> void:
	day = int(d.get("day", 1)); kills = d.get("kills", {})
	var dg: Array = d.get("dogs", [])
	for k in int(d.get("pets", 0)):
		var pp: Vector3 = world.player.global_position + Vector3(1.5 + k, 0, 1.0)
		var h = spawn("hund", Vector3(pp.x, world.h(pp.x, pp.z), pp.z)); tame(h, true)
		if k < dg.size():
			h.set_meta("dlv", int(dg[k][0])); h.set_meta("dxp", float(dg[k][1])); h.set_meta("dmode", int(dg[k][2]))
			h.spec["hp"] = dog_max(h); h.hp = dog_max(h)
	var cs: Array = d.get("camps", [])
	for i in mini(cs.size(), camps.size()):
		if cs[i]:
			camps[i]["cleared"] = true
			for c in list.duplicate():
				if c.camp == i: remove(c)
