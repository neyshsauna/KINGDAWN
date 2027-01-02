extends RefCounted
class_name Moebel
## Möbel und Requisiten im Würfelstil (27.12.): von Hand aus Quadern gesetzt statt umgerechneter Modelle. Klare Formen, wenige Dreiecke,
## je Stück ein gemeinsames Netz. Gleiche Namen, Maße und Ausrichtung wie die alten Modelle (Rückseite −Z, Ursprung unten mittig),
## house._prop und Pieces.fit fragen hier zuerst nach. Maße in Sechzehntelmetern.

const S := 0.0625
const H := Color(0.57, 0.42, 0.28); const D := Color(0.38, 0.27, 0.18); const L := Color(0.71, 0.57, 0.40)
const EISEN := Color(0.34, 0.35, 0.38); const STAHL := Color(0.62, 0.64, 0.68); const MESS := Color(0.80, 0.63, 0.28)
const ESSE_ST := Color(0.47, 0.45, 0.43)   # Esse: grauer Feldstein (Schmiede ist rußig, nicht cremefarben)
const TON := Color(0.68, 0.42, 0.29); const LEINEN := Color(0.90, 0.86, 0.77); const STEIN := Color(0.60, 0.57, 0.53)
const TUCH := [Color(0.62, 0.22, 0.18), Color(0.24, 0.38, 0.52), Color(0.34, 0.46, 0.27), Color(0.72, 0.52, 0.22)]
const BUCH := [Color(0.55, 0.18, 0.16), Color(0.20, 0.32, 0.46), Color(0.26, 0.42, 0.28), Color(0.64, 0.48, 0.20), Color(0.40, 0.24, 0.38)]
static var _netz := {}      # Name|innen → [Mesh, Glut-Mesh]
static var _mat_in: StandardMaterial3D
static var _mat_glut: StandardMaterial3D

## Innen: ohne Schnee-Shader (sonst lägen im Winter weiße Hauben auf Tisch und Bett)
static func innen_mat() -> StandardMaterial3D:
	if _mat_in == null:
		_mat_in = StandardMaterial3D.new(); _mat_in.vertex_color_use_as_albedo = true; _mat_in.vertex_color_is_srgb = true; _mat_in.roughness = 0.9; _mat_in.metallic_specular = 0.2
	return _mat_in
static func glut_mat() -> StandardMaterial3D:
	if _mat_glut == null:
		_mat_glut = StandardMaterial3D.new(); _mat_glut.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _mat_glut.vertex_color_use_as_albedo = true; _mat_glut.vertex_color_is_srgb = true
	return _mat_glut

const NAMEN := ["Table_Large", "Tisch_Klein", "Chair_1", "Stool", "Bench", "Bed", "Bed_Twin1", "Nightstand_Shelf", "Cabinet", "Bookcase_2", "Shelf_Simple", "Shelf_Small_Bottles", "Chest_Wood", "Barrel", "Barrel_Apples",
	"Crate_Wooden", "FarmCrate_Apple", "FarmCrate_Carrot", "FarmCrate_Empty", "Bag", "Bucket_Wooden_1", "Bucket_Metal", "Workbench", "Peg_Rack", "Lantern_Wall", "Chandelier", "CandleStick", "CandleStick_Triple", "CandleStick_Stand", "Candle_1",
	"Pot_1", "Mug", "Table_Plate", "Bottle_1", "Carrot", "Book_Stack_1", "BookGroup_Small_1", "Scroll_1", "Table_Knife", "Anvil", "Anvil_Log", "Herd", "Teppich", "Vorhang", "Bild", "Pflanze", "Geschirr", "Kraeuter", "Kleiderhaken", "Holzstapel", "Fell",
	"Theke", "Fassregal", "Esse", "Waffenstaender", "Lagerregal", "Webstuhl", "Stoffregal", "Bottich", "Haeuterahmen", "Strohpuppe"]
static func hat(n: String) -> bool: return Models.vox and n in NAMEN

## art: Farbvariante (Decke, Teppich, Vorhang …)
static func knoten(n: String, innen := true, art := 0) -> Node3D:
	var k := "%s|%s|%d" % [n, innen, art]
	if not _netz.has(k):
		var v := {}; var g := {}
		_form(n, v, g, art)
		var m := _mesh(v, innen_mat() if innen else Vox.mat()); m.resource_name = n
		_netz[k] = [m, _mesh(g, glut_mat()) if not g.is_empty() else null]
	var r := Node3D.new(); r.name = n
	for i in 2:
		if _netz[k][i] == null: continue
		var mi := MeshInstance3D.new(); mi.mesh = _netz[k][i]; mi.set_meta("vox", true); r.add_child(mi)
		if i == 1: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return r

const Vox := preload("res://scripts/vox.gd")
static func _mesh(v: Dictionary, m: Material) -> ArrayMesh:
	var me: ArrayMesh = Vox.mesh_from(v, S, m); me.set_meta("vox", true); return me

## Quader x0..x1 (ausschließlich); br > 0: Bretter dieser Breite entlang der Achse ax bekommen eigene Töne
static func _b(v: Dictionary, x0: int, y0: int, z0: int, x1: int, y1: int, z1: int, c: Color, ax := -1, br := 3) -> void:
	for x in range(x0, x1):
		for y in range(y0, y1):
			for z in range(z0, z1):
				var t := 1.0
				if ax >= 0:
					var a: int = [x, y, z][ax]; var i := floori(float(a) / br)
					t = [1.0, 0.92, 1.06, 0.97][posmod(i * 7 + 3, 4)] * (0.86 if posmod(a, br) == 0 else 1.0)
				v[Vector3i(x, y, z)] = Color(c.r * t, c.g * t, c.b * t)
static func _weg(v: Dictionary, x0: int, y0: int, z0: int, x1: int, y1: int, z1: int) -> void:
	for x in range(x0, x1):
		for y in range(y0, y1):
			for z in range(z0, z1): v.erase(Vector3i(x, y, z))
static func _rund(v: Dictionary, cx: float, cz: float, r: float, y0: int, y1: int, c: Color, hohl := 0.0) -> void:
	for x in range(floori(cx - r) - 1, ceili(cx + r) + 1):
		for z in range(floori(cz - r) - 1, ceili(cz + r) + 1):
			var d := Vector2(x + 0.5 - cx, z + 0.5 - cz).length()
			if d <= r and d >= hohl:
				for y in range(y0, y1): v[Vector3i(x, y, z)] = c

static func _kerze(v: Dictionary, g: Dictionary, x: int, y: int, z: int, h := 3) -> void:
	_b(v, x, y, z, x + 1, y + h, z + 1, Color(0.95, 0.91, 0.80)); g[Vector3i(x, y + h, z)] = Color(1.0, 0.78, 0.30)

static func _buecher(v: Dictionary, x0: int, x1: int, y: int, z0: int, z1: int, hoch: int, s: int) -> void:
	var x := x0; var i := s
	while x < x1:
		var w := 1 + (i * 5) % 2; var h := hoch - (i * 3) % 3
		if i % 6 != 5: _b(v, x, y, z0 + (i % 2), mini(x + w, x1), y + h, z1, BUCH[(i * 7 + s) % BUCH.size()])
		x += w; i += 1

static func _fass(v: Dictionary, deckel: bool) -> void:
	for y in 14:
		var r: float = 5.6 if y in [0, 1, 12, 13] else (6.0 if y in [2, 3, 10, 11] else 6.4); var ring := y in [2, 3, 10, 11]
		for x in range(-7, 7):
			for z in range(-7, 7):
				var d := Vector2(x + 0.5, z + 0.5).length()
				if d > r or (y >= (12 if deckel else 11) and d < r - 1.3): continue
				var daube := posmod(roundi(atan2(z + 0.5, x + 0.5) / TAU * 14.0), 3)
				v[Vector3i(x, y, z)] = EISEN if ring and d > r - 1.4 else ([H, H.darkened(0.12), H.lightened(0.08)][daube] if d > r - 1.4 else L.darkened(0.12))

static func _obst(v: Dictionary, x0: int, z0: int, x1: int, z1: int, y: int, c: Color, c2: Color, s := 2) -> void:
	for x in range(x0, x1 - s + 1, s):
		for z in range(z0, z1 - s + 1, s):
			var h := posmod(x * 5 + z * 3, 4)
			_b(v, x, y, z, x + s, y + (2 if h != 0 else 3), z + s, c if h % 2 == 0 else c2)
			if h == 1: v[Vector3i(x, y + 2, z)] = Color(0.30, 0.48, 0.20)

static func _form(n: String, v: Dictionary, g: Dictionary, art: int) -> void:
	var tu: Color = TUCH[art % TUCH.size()]
	match n:
		"Table_Large":
			_b(v, -14, 11, -7, 14, 13, 7, H, 2, 4)
			_b(v, -12, 9, -5, 12, 11, 5, D); _weg(v, -11, 9, -4, 11, 11, 4)
			for x in [-13, 11]:
				for z in [-6, 4]: _b(v, x, 0, z, x + 2, 11, z + 2, D)
			_b(v, -11, 3, -1, 11, 4, 1, D); _b(v, -13, 3, -4, -11, 4, 4, D); _b(v, 11, 3, -4, 13, 4, 4, D)
		"Tisch_Klein":
			_b(v, -7, 11, -7, 7, 13, 7, H, 2, 4)
			for x in [-6, 4]:
				for z in [-6, 4]: _b(v, x, 0, z, x + 2, 11, z + 2, D)
			_b(v, -5, 9, -6, 5, 11, -5, D); _b(v, -5, 9, 5, 5, 11, 6, D)
		"Chair_1":
			_b(v, -4, 7, -4, 4, 8, 4, H, 0, 4); _b(v, -3, 8, -2, 3, 9, 3, tu)
			for x in [-4, 3]:
				_b(v, x, 0, 3, x + 1, 7, 4, D); _b(v, x, 0, -4, x + 1, 17, -3, D)
			_b(v, -3, 14, -4, 3, 16, -3, H); _b(v, -3, 10, -4, 3, 12, -3, H); _b(v, -3, 3, 3, 3, 4, 4, D)
		"Stool":
			_b(v, -3, 7, -3, 3, 8, 3, H, 0, 3)
			for x in [-3, 2]:
				for z in [-3, 2]: _b(v, x, 0, z, x + 1, 7, z + 1, D)
			_b(v, -2, 3, -3, 2, 4, -2, D); _b(v, -2, 3, 2, 2, 4, 3, D)
		"Bench":
			_b(v, -12, 6, -3, 12, 8, 3, H, 2, 3)
			for x in [-10, 8]: _b(v, x, 0, -3, x + 2, 6, 3, D)
			_b(v, -8, 3, 0, 8, 4, 1, D)
		"Bed", "Bed_Twin1":
			_b(v, -9, 2, -17, 9, 5, 17, H, 1, 3)
			for x in [-9, 7]: _b(v, x, 0, -17, x + 2, 15, -15, D); _b(v, x, 0, 15, x + 2, 9, 17, D)
			_b(v, -7, 5, -17, 7, 14, -16, H, 0, 4); _b(v, -7, 5, 16, 7, 8, 17, H, 0, 4)
			_b(v, -8, 5, -15, 8, 7, 15, LEINEN); _b(v, -6, 7, -14, 6, 9, -9, Color(0.96, 0.94, 0.88)); _b(v, -5, 9, -13, 5, 10, -10, Color(0.96, 0.94, 0.88))
			_b(v, -9, 6, -6, 9, 8, 15, tu); _b(v, -9, 6, -8, 9, 8, -6, LEINEN); _b(v, -9, 3, -5, -8, 6, 14, tu.darkened(0.1)); _b(v, 8, 3, -5, 9, 6, 14, tu.darkened(0.1))
			for z in [-3, 2, 7, 12]: _b(v, -9, 7, z, 9, 8, z + 1, tu.lightened(0.28))
		"Nightstand_Shelf":
			_b(v, -4, 0, -3, 4, 10, 3, H, 1, 5); _b(v, -5, 9, -4, 5, 10, 4, D); _b(v, -3, 5, 3, 3, 8, 4, L); v[Vector3i(0, 6, 4)] = MESS; _weg(v, -3, 1, 0, 3, 4, 3); _b(v, -3, 1, 0, 0, 3, 2, BUCH[1])
		"Cabinet":
			_b(v, -9, 1, -4, 9, 31, 3, H, 0, 4); _b(v, -10, 0, -4, 10, 2, 4, D); _b(v, -10, 30, -4, 10, 32, 5, D)
			for s in [-1, 1]:
				var x0 := -8 if s < 0 else 1
				_b(v, x0, 3, 3, x0 + 7, 16, 4, L, 0, 7); _b(v, x0 + 1, 5, 4, x0 + 6, 14, 5, H); _b(v, x0, 17, 3, x0 + 7, 29, 4, L, 0, 7); _b(v, x0 + 1, 19, 4, x0 + 6, 27, 5, H)
			for y in [9, 22]: v[Vector3i(-2, y, 4)] = MESS; v[Vector3i(1, y, 4)] = MESS
		"Bookcase_2":
			_b(v, -9, 0, -3, 9, 30, -2, D); _b(v, -9, 0, -2, -8, 30, 3, H); _b(v, 8, 0, -2, 9, 30, 3, H)
			for y in [0, 7, 14, 21, 29]: _b(v, -9, y, -2, 9, y + 1, 3, H)
			for i in 3: _buecher(v, -8, 8 - (i * 3) % 7, 8 + i * 7, -2, 2, 5, i * 4 + 1)
			_b(v, -7, 1, -1, 0, 5, 2, L); _b(v, -6, 4, 2, -1, 5, 3, D); _rund(v, 4.0, 0.5, 2.0, 1, 5, TON); _rund(v, 6.0, 0.0, 1.5, 22, 26, TON)
		"Shelf_Simple", "Geschirr":
			_b(v, -9, -1, -3, 9, 0, 2, H, 0, 6)
			for x in [-7, 5]: _b(v, x, -4, -3, x + 2, -1, -2, D); _b(v, x, -2, -2, x + 2, -1, 0, D)
			if n == "Geschirr":
				for i in 3: _b(v, -8 + i * 3, 0, -3, -6 + i * 3, 4, -2, [LEINEN, Color(0.42, 0.56, 0.66), LEINEN][i])
				_rund(v, 3.0, 0.0, 1.6, 0, 3, TON); _rund(v, 6.5, 0.0, 1.6, 0, 4, Color(0.36, 0.48, 0.56)); _b(v, 6, 4, -1, 7, 5, 1, L)
		"Shelf_Small_Bottles":
			for y in [0, 7]:
				_b(v, -8, y - 1, -3, 8, y, 2, H)
				for i in 5: _b(v, -7 + i * 3, y, -1, -5 + i * 3, y + 3, 1, [Color(0.24, 0.42, 0.26), Color(0.52, 0.26, 0.16), Color(0.30, 0.40, 0.50)][(i + y) % 3]); v[Vector3i(-7 + i * 3, y + 3, 0)] = L
			_b(v, -9, -2, -3, -8, 11, 2, D); _b(v, 8, -2, -3, 9, 11, 2, D)
		"Chest_Wood":
			_b(v, -8, 0, -5, 8, 6, 5, H, 1, 3); _b(v, -8, 6, -5, 8, 9, 5, H.darkened(0.08), 2, 4); _b(v, -7, 9, -4, 7, 10, 4, H, 2, 4)
			for x in [-7, 5]: _b(v, x, 0, -6, x + 2, 10, 6, EISEN); _b(v, x, 10, -4, x + 2, 11, 4, EISEN)
			_b(v, -9, 5, -5, 9, 6, 6, D); _b(v, -1, 4, 5, 1, 7, 7, MESS)
		"Barrel": _fass(v, true)
		"Barrel_Apples": _fass(v, false); _obst(v, -4, -4, 4, 4, 11, Color(0.74, 0.18, 0.14), Color(0.66, 0.60, 0.20))
		"Crate_Wooden":
			_b(v, -6, 1, -6, 6, 13, 6, H, 1, 4)
			for x in [-7, 5]:
				for z in [-7, 5]: _b(v, x, 0, z, x + 2, 14, z + 2, D)
			for y in [0, 12]:
				_b(v, -5, y, -7, 5, y + 2, -6, D); _b(v, -5, y, 6, 5, y + 2, 7, D); _b(v, -7, y, -5, -6, y + 2, 5, D); _b(v, 6, y, -5, 7, y + 2, 5, D)
			_b(v, -6, 12, -6, 6, 13, 6, L, 0, 4)
		"FarmCrate_Apple", "FarmCrate_Carrot", "FarmCrate_Empty":
			_b(v, -6, 0, -4, 6, 1, 4, D)
			for y in [1, 4]:
				_b(v, -6, y, -5, 6, y + 2, -4, L); _b(v, -6, y, 4, 6, y + 2, 5, L); _b(v, -7, y, -5, -6, y + 2, 5, H); _b(v, 6, y, -5, 7, y + 2, 5, H)
			for x in [-7, 6]:
				for z in [-5, 4]: _b(v, x, 0, z, x + 1, 7, z + 1, D)
			if n != "FarmCrate_Empty":
				_b(v, -6, 1, -4, 6, 4, 4, Color(0.42, 0.30, 0.18))
				if n == "FarmCrate_Apple": _obst(v, -6, -4, 6, 4, 4, Color(0.74, 0.18, 0.14), Color(0.62, 0.62, 0.22))
				else:
					for i in 6: _b(v, -6 + i * 2, 4, -3, -5 + i * 2, 6, 3, Color(0.88, 0.46, 0.14)); _b(v, -6 + i * 2, 4, 3, -5 + i * 2, 7, 4, Color(0.30, 0.52, 0.22))
		"Bag":
			_rund(v, 0, 0, 4.4, 0, 2, L.darkened(0.12)); _rund(v, 0, 0, 5.0, 2, 6, L.darkened(0.05)); _rund(v, 0, 0, 4.0, 6, 8, L.darkened(0.08)); _rund(v, 0, 0, 1.8, 8, 9, D); _rund(v, 0, 0, 2.6, 9, 11, L)
		"Bucket_Wooden_1", "Bucket_Metal":
			var c := H if n == "Bucket_Wooden_1" else STAHL.darkened(0.15)
			_rund(v, 0, 0, 2.7, 0, 1, c.darkened(0.2)); _rund(v, 0, 0, 3.2, 1, 6, c, 2.0); _rund(v, 0, 0, 3.3, 2, 3, EISEN, 2.0); _rund(v, 0, 0, 2.2, 3, 4, Color(0.34, 0.54, 0.66))
			_b(v, -4, 5, 0, -3, 9, 1, EISEN); _b(v, 3, 5, 0, 4, 9, 1, EISEN); _b(v, -3, 8, 0, 3, 9, 1, EISEN)
		"Workbench":
			_b(v, -13, 12, -6, 13, 14, 6, L, 2, 4)
			for x in [-12, 10]:
				for z in [-5, 3]: _b(v, x, 0, z, x + 2, 12, z + 2, D)
			_b(v, -12, 3, -5, 12, 4, 5, H, 2, 3); _b(v, -9, 4, -3, -3, 8, 3, H); _b(v, 2, 4, -3, 6, 6, 3, L)
			_b(v, 9, 11, 6, 13, 14, 8, EISEN); _b(v, 10, 12, 8, 12, 13, 10, D)   # Schraubstock
			_b(v, -10, 14, -1, -3, 15, 0, D); _b(v, -4, 14, -2, -2, 16, 1, STAHL)   # Hammer
			_b(v, 1, 14, -3, 7, 15, -2, STAHL); _b(v, 7, 14, -4, 9, 15, -1, D)     # Säge
			_b(v, -13, 14, -6, 13, 20, -5, H, 0, 5)
			for i in 4: _b(v, -10 + i * 6, 15, -5, -9 + i * 6, 19, -4, [STAHL, D, EISEN, D][i]); _b(v, -11 + i * 6, 17, -5, -8 + i * 6, 19, -4, [EISEN, STAHL, D, STAHL][i])
		"Peg_Rack":
			_b(v, -8, 0, -2, 8, 3, -1, D)
			for i in 4: _b(v, -7 + i * 4, 1, -1, -6 + i * 4, 2, 1, H)
			_b(v, -7, -6, -1, -6, 1, 0, H); _b(v, -8, -8, -1, -5, -6, 0, STAHL); _b(v, -3, -7, -1, -2, 1, 0, H); _b(v, -4, -7, -1, -1, -5, 0, EISEN); _rund(v, 2.0, -0.5, 0.1, 0, 1, D)
			_b(v, 1, -5, -1, 3, 1, 0, Color(0.72, 0.60, 0.40)); _b(v, 5, -4, -1, 7, 1, 0, TUCH[1])
		"Lantern_Wall":
			_b(v, -1, 0, -2, 1, 5, -1, EISEN); _b(v, -1, 4, -1, 1, 5, 2, EISEN); _b(v, -2, -3, 0, 2, -2, 4, EISEN); _b(v, -2, 2, 0, 2, 3, 4, EISEN); _b(v, -1, 3, 1, 1, 4, 3, EISEN)
			for x in [-2, 1]:
				for z in [0, 3]: _b(v, x, -2, z, x + 1, 2, z + 1, EISEN)
			_b(g, -1, -2, 1, 1, 1, 3, Color(1.0, 0.80, 0.42))
		"Chandelier":
			_b(v, 0, -5, 0, 1, 2, 1, EISEN)
			_rund(v, 0.5, 0.5, 7.5, -8, -6, D, 5.8); _b(v, -6, -8, 0, 7, -7, 1, H); _b(v, 0, -8, -6, 1, -7, 7, H)
			for i in 4: _b(v, [-5, 5, 0, 0][i], -6, [0, 0, -5, 5][i], [-5, 5, 0, 0][i] + 1, -5, [0, 0, -5, 5][i] + 1, EISEN)
			for i in 8: var a := i * TAU / 8.0 + 0.39; _kerze(v, g, floori(0.5 + cos(a) * 6.6), -6, floori(0.5 + sin(a) * 6.6), 2)
		"CandleStick": _b(v, -1, 0, -1, 2, 1, 2, MESS); _b(v, 0, 1, 0, 1, 3, 1, MESS); _kerze(v, g, 0, 3, 0, 2)
		"Candle_1": _b(v, -1, 0, -1, 2, 1, 2, EISEN); _kerze(v, g, 0, 1, 0, 2)
		"CandleStick_Triple": _b(v, -1, 0, -1, 2, 1, 2, MESS); _b(v, 0, 1, 0, 1, 4, 1, MESS); _b(v, -3, 4, 0, 4, 5, 1, MESS); _kerze(v, g, -3, 5, 0, 2); _kerze(v, g, 0, 5, 0, 3); _kerze(v, g, 3, 5, 0, 2)
		"CandleStick_Stand": _b(v, -2, 0, 0, 3, 1, 1, EISEN); _b(v, 0, 0, -2, 1, 1, 3, EISEN); _b(v, 0, 1, 0, 1, 18, 1, EISEN); _b(v, -2, 18, 0, 3, 19, 1, EISEN); _kerze(v, g, -2, 19, 0, 2); _kerze(v, g, 0, 19, 0, 3); _kerze(v, g, 2, 19, 0, 2)
		"Pot_1": _rund(v, 0, 0, 2.0, 0, 1, TON.darkened(0.15)); _rund(v, 0, 0, 2.6, 1, 4, TON); _rund(v, 0, 0, 2.0, 4, 5, TON.darkened(0.1), 1.0)
		"Mug": _rund(v, 0, 0, 1.2, 0, 2, H); v[Vector3i(1, 1, 0)] = D
		"Table_Plate": _rund(v, 0, 0, 2.3, 0, 1, LEINEN); _b(v, -1, 1, -1, 1, 2, 1, Color(0.72, 0.50, 0.26))
		"Bottle_1": _rund(v, 0, 0, 1.2, 0, 3, Color(0.24, 0.42, 0.26)); v[Vector3i(0, 3, 0)] = Color(0.24, 0.42, 0.26); v[Vector3i(0, 4, 0)] = L
		"Carrot": _b(v, -2, 0, 0, 1, 1, 1, Color(0.88, 0.46, 0.14)); _b(v, 1, 0, 0, 3, 1, 1, Color(0.30, 0.52, 0.22))
		"Book_Stack_1": _b(v, -2, 0, -2, 2, 1, 1, BUCH[0]); _b(v, -2, 1, -1, 2, 2, 2, BUCH[1]); _b(v, -1, 2, -1, 2, 3, 1, BUCH[3])
		"BookGroup_Small_1": _buecher(v, -4, 4, 0, -2, 1, 4, 2)
		"Scroll_1": _b(v, -3, 0, -1, 3, 1, 1, Color(0.90, 0.82, 0.62)); _b(v, -4, 0, 0, -3, 1, 1, D); _b(v, 3, 0, 0, 4, 1, 1, D)
		"Table_Knife": _b(v, -3, 0, 0, 1, 1, 1, STAHL); _b(v, 1, 0, 0, 3, 1, 1, D)
		"Anvil_Log": _rund(v, 0, 0, 5.0, 0, 9, D); _rund(v, 0, 0, 4.0, 8, 9, L); _rund(v, 0, 0, 5.2, 6, 7, EISEN, 4.0)
		"Anvil": _b(v, -4, 0, -2, 4, 1, 2, EISEN); _b(v, -2, 1, -1, 2, 3, 1, EISEN); _b(v, -5, 3, -2, 5, 5, 2, EISEN.lightened(0.12)); _b(v, 5, 4, -1, 7, 5, 1, EISEN.lightened(0.12))
		"Herd":   # offener Kamin mit Rauchfang bis unter die Decke; Rückseite −Z an der Wand
			var hoch := 49
			for y in hoch:
				var hx := 10 if y < 20 else (9 if y < 24 else 7); var tz := 12 if y < 20 else (9 if y < 24 else 7)
				for x in range(-hx, hx):
					for z in range(-6, -6 + tz):
						var rand := x == -hx or x == hx - 1 or z == -7 + tz or y == 19 or y == 23
						if not rand and y > 2 and y != 48: continue
						if y >= 2 and y < 15 and x >= -6 and x < 6 and z > -6: continue   # Feueröffnung
						var li := y / 3; var i := (x + z + (li % 2) * 2) / 4 + li * 5
						var t: float = [1.0, 0.88, 1.06, 0.93][posmod(i, 4)] * (0.8 if y % 3 == 0 else 1.0)   # Fuge dunkler
						var sc := Color(0.5, 0.49, 0.47).lerp(Color(0.56, 0.52, 0.46), float(posmod(i * 7, 5)) / 4.0)   # Bruchstein grau, nicht cremefarben
						if y >= 15 and y < 23 and absi(x) < 8 and z > -6 + tz - 3: sc = sc.lerp(Color(0.16, 0.14, 0.13), clampf(1.0 - float(y - 15) / 8.0, 0.0, 1.0) * 0.7)   # Ruß über der Öffnung
						v[Vector3i(x, y, z)] = Color(sc.r * t, sc.g * t, sc.b * t)
			_b(v, -6, 2, -6, 6, 15, -5, Color(0.17, 0.14, 0.13)); _b(v, -7, 2, -5, -6, 15, 5, Color(0.24, 0.20, 0.18)); _b(v, 6, 2, -5, 7, 15, 5, Color(0.24, 0.20, 0.18))
			_b(v, -7, 15, -5, 7, 17, 6, STEIN.darkened(0.12)); _b(v, -11, 20, -6, 11, 22, 8, D)   # Sturz, Kaminsims
			_b(v, -11, 0, 6, 11, 1, 10, STEIN.darkened(0.08))   # Funkenplatte
			for x in range(-6, 6):   # Glutbett über die ganze Breite: helle und dunkelrote Kohlen, dazwischen Asche
				for z in range(-5, 4):
					var hh := absi((x * 73856093) ^ (z * 19349663)) % 7
					if hh == 0: v[Vector3i(x, 2, z)] = Color(0.3, 0.28, 0.27)
					else: g[Vector3i(x, 2, z)] = [Color(1.0, 0.72, 0.28), Color(1.0, 0.45, 0.1), Color(0.75, 0.16, 0.04), Color(0.45, 0.08, 0.03), Color(1.0, 0.58, 0.16), Color(0.9, 0.3, 0.06)][hh - 1]
			for lg in [[-5, 3, -2, 5, 5, 0], [-4, 5, -4, -2, 7, 3], [1, 5, -4, 3, 7, 3]]:   # Scheite: einer quer, zwei schräg darauf; Stirnseiten hell
				_b(v, lg[0], lg[1], lg[2], lg[3], lg[4], lg[5], Color(0.28, 0.18, 0.11)); _b(v, lg[0], lg[1], lg[2], lg[0] + 1, lg[4], lg[5], Color(0.55, 0.4, 0.24))
			for tg in [[-3, 8, 0], [0, 10, -1], [3, 7, 0], [-5, 4, 1], [5, 4, -1], [1, 5, 1]]:   # Flammenzungen: einzeln, nach oben schmaler, leicht schwankend
				for y in range(4, 4 + tg[1]):
					var t := float(y - 4) / float(tg[1]); var br := int(round(lerpf(1.2, 0.0, t)))
					var cx: int = tg[0] + int(round(sin(float(y) * 0.9 + tg[0]) * t * 1.2))
					var fc := Color(1.0, 0.8, 0.32).lerp(Color(1.0, 0.5, 0.1), clampf(t * 1.6, 0.0, 1.0)).lerp(Color(0.9, 0.22, 0.05), clampf(t * 2.2 - 1.2, 0.0, 1.0))
					for fx in range(cx - br, cx + br + 1):
						for fz in range(tg[2] - br, tg[2] + br + 1): g[Vector3i(fx, y, fz)] = fc.darkened(0.12 * (absi(fx - cx) + absi(fz - tg[2])))
			_b(v, 0, 12, -4, 1, 15, -3, EISEN); _rund(v, 0.5, -3.5, 2.2, 9, 12, EISEN)   # Kessel hinten am Haken, die Flammen davor bleiben frei
			_rund(v, -7.0, 2.0, 1.8, 22, 25, TON); _kerze(v, g, 6, 22, 2, 3); _b(v, -2, 22, -4, 3, 28, -3, H); _b(v, -1, 23, -3, 2, 27, -2, TUCH[2])
		"Teppich":
			_b(v, -14, 0, -10, 14, 1, 10, tu); _b(v, -12, 0, -8, 12, 1, 8, tu.lightened(0.35)); _b(v, -11, 0, -7, 11, 1, 7, tu.darkened(0.12))
			for i in range(-2, 3):
				for k in range(-3, 4): _b(v, i * 5 - (3 - absi(k)), 0, k, i * 5 + (4 - absi(k)), 1, k + 1, tu.lightened(0.45) if absi(k) < 2 else MESS)
			for z in range(-10, 10, 2): _b(v, -15, 0, z, -14, 1, z + 1, LEINEN); _b(v, 14, 0, z, 15, 1, z + 1, LEINEN)
		"Fell":
			for x in range(-9, 9):
				for z in range(-12, 12):
					var br := 7.0 if absf(z) < 8 else (8.5 if absf(z) < 11 and absi(x) > 3 else 4.0)
					if absf(x + 0.5) < br: v[Vector3i(x, 0, z)] = Color(0.50, 0.36, 0.24).lightened(0.10 if absi(x) < 2 else 0.0).darkened(0.08 if (x * 3 + z * 5) % 7 == 0 else 0.0)
		"Vorhang":   # an der Wand über dem Fenster (1 m breit), Rückseite −Z
			_b(v, -14, 23, 0, 14, 24, 1, D)
			for i in 5:
				for x in [-13 + i, 12 - i]: _b(v, x, 1 if i < 4 else 6, i % 2, x + 1, 23, 1 + i % 2, tu.darkened(0.12 if i % 2 == 0 else 0.0))
			_b(v, -14, 20, 1, 14, 23, 2, tu.lightened(0.12))
		"Bild":
			_b(v, -6, 0, -1, 6, 9, 0, MESS.darkened(0.15)); _b(v, -5, 1, 0, 5, 8, 1, Color(0.56, 0.72, 0.82)); _b(v, -5, 1, 0, 5, 3, 1, Color(0.36, 0.52, 0.28)); _b(v, -3, 3, 0, 1, 5, 1, Color(0.46, 0.50, 0.44)); _b(v, 2, 5, 0, 4, 7, 1, Color(0.96, 0.86, 0.52))
		"Pflanze":
			_rund(v, 0, 0, 2.0, 0, 3, TON); _rund(v, 0, 0, 1.4, 2, 3, Color(0.28, 0.20, 0.14))
			for p in [[0, 3, 0, 5], [-2, 4, 0, 3], [1, 4, 1, 3], [0, 4, -2, 2], [-1, 5, 1, 3], [1, 5, -1, 2]]: _b(v, p[0], p[1], p[2], p[0] + 1, p[1] + p[3], p[2] + 1, Color(0.30, 0.50, 0.24).lightened(0.05 * p[0]))
			for p in [[0, 8, 0], [-2, 7, 0], [1, 7, 1]]: v[Vector3i(p[0], p[1], p[2])] = [Color(0.86, 0.36, 0.40), Color(0.94, 0.80, 0.36), Color(0.90, 0.88, 0.94), Color(0.62, 0.44, 0.76)][art % 4]
		"Kraeuter":   # hängt an der Stange (Ursprung = Stange)
			_b(v, -12, 0, 0, 12, 1, 1, D)
			for i in 5:
				var x := -10 + i * 5; var c: Color = [Color(0.42, 0.52, 0.30), Color(0.56, 0.46, 0.62), Color(0.90, 0.88, 0.76), Color(0.52, 0.50, 0.26), Color(0.70, 0.30, 0.20)][i]
				_b(v, x, -2, 0, x + 1, 0, 1, L); _b(v, x - 1, -5, -1, x + 2, -2, 2, c); _b(v, x, -7, 0, x + 1, -5, 1, c.darkened(0.15))
		"Kleiderhaken":
			_b(v, -9, 0, -1, 9, 2, 0, D)
			for i in 4: _b(v, -7 + i * 5, 0, 0, -6 + i * 5, 1, 1, EISEN)
			_b(v, -9, -13, 0, -4, 0, 2, Color(0.34, 0.40, 0.30)); _b(v, 0, -9, 0, 4, 0, 1, L); _b(v, 6, -3, 0, 9, 0, 1, Color(0.80, 0.68, 0.40))
		"Theke":   # Rückseite −Z (Wirt), Gäste vorn
			_b(v, -16, 1, -5, 16, 15, 4, H, 0, 5); _b(v, -16, 0, -4, 16, 1, 3, D); _b(v, -17, 15, -6, 17, 17, 6, D.lightened(0.06), 2, 4)
			for x in [-16, -6, 4, 14]: _b(v, x, 1, 4, x + 2, 15, 5, D)
			_weg(v, -14, 3, -5, 14, 13, -1); _b(v, -14, 8, -5, 14, 9, -1, L)
			for i in 6: _rund(v, -11.0 + i * 4, -3.0, 1.2, 9, 12, [TON, LEINEN, H][i % 3])
			for e in [[-12, 1], [-3, -2], [8, 2]]: _rund(v, e[0], e[1], 1.3, 17, 20, L); v[Vector3i(e[0] + 1, 18, e[1])] = D
			_rund(v, 2.0, 1.0, 2.2, 17, 18, LEINEN); _b(v, 1, 18, 0, 4, 19, 2, Color(0.72, 0.50, 0.26)); _kerze(v, g, 13, 17, -1, 3)
		"Fassregal":   # zwei liegende Fässer mit Zapfhahn
			for x0 in [-13, 1]:
				for x in 12:
					for y in 12:
						var d := Vector2(x - 5.5, y - 5.5).length(); if d > 6.0: continue
						for z in range(-6, 6): if d > 4.6 or z in [-5, 4]: v[Vector3i(x0 + x, y + 4, z)] = EISEN if z in [-4, 3] and d > 4.6 else ([H, H.darkened(0.1), H.lightened(0.07)][(x + y) / 2 % 3] if d > 4.6 else L.darkened(0.1))
				_b(v, x0 + 5, 7, 4, x0 + 7, 8, 7, MESS); _b(v, x0 + 5, 8, 6, x0 + 6, 10, 7, D)
			for z in [-5, 3]: _b(v, -14, 0, z, 14, 3, z + 2, D); for x in [-14, -1, 12]: _b(v, x, 3, z, x + 2, 6, z + 2, D)
		"Esse":   # Schmiedefeuer mit Rauchfang; Rückseite −Z
			_b(v, -11, 0, -8, 11, 11, 8, ESSE_ST, 1, 3); _weg(v, -5, 0, 2, 5, 7, 8); _b(v, -5, 0, 2, 5, 7, 3, Color(0.16, 0.14, 0.13))
			_b(v, -11, 11, -8, 11, 13, 8, ESSE_ST.darkened(0.12)); _weg(v, -8, 11, -5, 8, 13, 6); _b(v, -8, 10, -5, 8, 12, 6, Color(0.15, 0.13, 0.12))
			for x in range(-7, 7):   # Kohlen einzeln, in der Mitte gehäuft und am hellsten, außen dunkel und erloschen
				for z in range(-4, 5):
					var dm := Vector2(x + 0.5, z * 1.2).length(); var kk := absi((x * 73856093) ^ (z * 19349663)) % 9
					var hy := 12 + (1 if dm < 3.2 else 0)
					if dm > 5.5 or kk == 0: v[Vector3i(x, 12, z)] = Color(0.12, 0.11, 0.11) if kk % 2 == 0 else Color(0.2, 0.19, 0.18); continue
					var hot := clampf(1.0 - dm / 6.0, 0.0, 1.0) * (0.6 + 0.4 * float(kk % 3) / 2.0)
					var kc := Color(0.35, 0.06, 0.02).lerp(Color(0.95, 0.35, 0.08), clampf(hot * 1.6, 0.0, 1.0)).lerp(Color(1.0, 0.85, 0.45), clampf(hot * 2.0 - 1.0, 0.0, 1.0))
					for y in range(12, hy + 1): g[Vector3i(x, y, z)] = kc
			_b(v, -11, 13, -8, 11, 27, -7, ESSE_ST.darkened(0.2), 1, 3)
			for y in range(27, 49):
				var hx := maxi(5, 12 - (y - 27)); var tz := maxi(9, 16 - (y - 27))
				for x in range(-hx, hx):
					for z in range(-8, -8 + tz):
						if x == -hx or x == hx - 1 or z == -9 + tz or y == 27: v[Vector3i(x, y, z)] = ESSE_ST.darkened(0.10 if (y / 3 + x / 4) % 2 == 0 else 0.0).lerp(Color(0.15, 0.13, 0.12), clampf(0.75 - float(y - 28) / 18.0, 0.0, 0.75) if z == -9 + tz else 0.0) if y > 28 else EISEN   # Haube unten verrußt
			_weg(v, -10, 27, -7, 10, 28, 6)
			_b(v, 11, 6, -4, 16, 11, 4, Color(0.36, 0.23, 0.15)); _b(v, 12, 11, -3, 16, 12, 3, H); _b(v, 16, 8, -1, 20, 10, 1, D); _b(v, 12, 0, -3, 14, 6, 3, D)   # Blasebalg
			_b(v, -10, 13, 3, -9, 14, 12, D); _b(v, -7, 13, 1, -6, 14, 11, EISEN)
		"Strohpuppe":   # Übungspuppe: Pfahl mit Fuß, Strohleib mit Seilen, Querholz als Arme, Sackkopf, alter Holzschild
			var st := Color(0.82, 0.68, 0.36)
			_b(v, -8, 0, -1, 8, 2, 1, D); _b(v, -1, 0, -8, 1, 2, 8, D); _b(v, -1, 2, -1, 1, 22, 1, D)
			for y in range(9, 21):
				var br := 4 if y in [12, 17] else (5 if y > 10 else 4)
				for x in range(-br, br):
					for z in range(-3, 3):
						if absi(x * 2 + 1) > br * 2 - 2 and (z == -3 or z == 2): continue
						v[Vector3i(x, y, z)] = Color(0.46, 0.33, 0.20) if y in [12, 17] else st.darkened([0.0, 0.10, 0.04, 0.16, 0.07][posmod(x * 3 + z * 5 + y, 5)])
			_b(v, -13, 18, -1, 13, 20, 1, H)
			for x in [-13, -12, 11, 12]: _b(v, x, 17, -2, x + 1, 21, 2, st.darkened(0.12))
			for y in range(21, 28):
				var kr := 3 if y in [21, 27] else 4
				for x in range(-kr, kr): for z in range(-3, 3): v[Vector3i(x, y, z)] = Color(0.78, 0.69, 0.53).darkened(0.10 if (x + y + z) % 4 == 0 else 0.0)
			_b(v, -4, 21, -3, 4, 22, 3, Color(0.46, 0.33, 0.20))
			for x in [-3, 1]: _b(v, x, 24, 3, x + 2, 25, 4, Color(0.20, 0.15, 0.12))   # Augen
			for x in range(4, 14): for y in range(14, 24):   # runder Schild, mittig vor dem linken Arm festgebunden
				var q := Vector2(x - 8.5, y - 18.5).length()
				if q > 5.2: continue
				v[Vector3i(x, y, 1)] = EISEN.darkened(0.1) if q > 4.3 else H.darkened([0.0, 0.14, 0.06][posmod(floori(x / 2.0), 3)])
			_b(v, 7, 17, 2, 11, 21, 3, EISEN); _b(v, 8, 18, 3, 10, 20, 4, EISEN)   # Buckel
			for x in [6, 11]: _b(v, x, 17, -2, x + 1, 21, 1, Color(0.46, 0.33, 0.20))   # Seile um Arm und Schild
		"Waffenstaender":
			_b(v, -10, 0, -3, 10, 2, 3, D); _b(v, -10, 0, -3, -8, 18, -1, D); _b(v, 8, 0, -3, 10, 18, -1, D); _b(v, -8, 14, -3, 8, 16, -1, H); _b(v, -8, 7, -3, 8, 8, -1, H)
			for i in 4:
				var x := -6 + i * 4
				if i % 2 == 0: _b(v, x, 5, -1, x + 1, 20, 0, STAHL); _b(v, x - 1, 5, -1, x + 2, 6, 1, MESS); _b(v, x, 2, -1, x + 1, 5, 0, D)
				else: _b(v, x, 2, -1, x + 1, 26, 0, H); _b(v, x - 1, 24, -1, x + 2, 26, 0, STAHL); _b(v, x, 26, -1, x + 1, 29, 0, STAHL)
		"Lagerregal":
			for x in [-14, 12]: _b(v, x, 0, -5, x + 2, 30, -3, D); _b(v, x, 0, 3, x + 2, 30, 5, D)
			for y in [2, 12, 22]: _b(v, -14, y, -5, 14, y + 1, 5, H, 2, 3)
			_b(v, -11, 3, -4, -3, 10, 4, L, 1, 3); _b(v, 0, 3, -3, 10, 9, 4, H.darkened(0.08), 0, 3); _b(v, -11, 13, -3, -2, 17, 4, TUCH[1]); _b(v, -10, 17, -3, -3, 19, 4, TUCH[3])
			for x in [2, 7]: _rund(v, x, 0, 2.4, 13, 18, TON); _rund(v, x, 0, 1.2, 18, 19, D)
			_b(v, -10, 23, -3, 0, 28, 3, L.darkened(0.1)); _rund(v, 6.0, 0, 3.4, 23, 28, L.darkened(0.05)); _rund(v, 6.0, 0, 1.4, 28, 30, D)
		"Webstuhl":
			for x in [-11, 9]: _b(v, x, 0, -7, x + 2, 27, -5, D); _b(v, x, 0, 5, x + 2, 15, 7, D); _b(v, x, 12, -5, x + 2, 14, 5, D); _b(v, x, 3, -5, x + 2, 4, 5, D)
			_b(v, -9, 25, -7, 9, 27, -5, H); _b(v, -9, 12, 5, 9, 14, 7, H); _b(v, -9, 10, -6, 9, 12, -4, H)
			for x in range(-8, 8): for k in 11: v[Vector3i(x, 13 + (0 if k < 6 else k - 6), 4 - k)] = ([Color(0.72, 0.24, 0.20), LEINEN, Color(0.24, 0.40, 0.54), LEINEN][k / 2 % 4] if k < 6 else LEINEN.darkened(0.12 if x % 2 == 0 else 0.0))
			for x in range(-8, 8, 2): _b(v, x, 18, -6, x + 1, 25, -5, LEINEN.darkened(0.1))
			_b(v, -9, 17, -4, 9, 19, -3, D)
		"Stoffregal":
			for x in [-10, 9]: _b(v, x, 0, -4, x + 1, 28, 4, D)
			_b(v, -9, 0, -4, 9, 28, -3, H, 0, 5)
			for y in [1, 10, 19, 27]: _b(v, -9, y, -3, 9, y + 1, 4, H)
			for r in 3:
				for i in 4: var c: Color = [TUCH[0], LEINEN, TUCH[1], TUCH[3], TUCH[2], Color(0.46, 0.28, 0.44)][(r * 4 + i * 5) % 6]; _b(v, -8 + i * 4, 2 + r * 9, -2, -5 + i * 4, 5 + r * 9, 4, c); if (i + r) % 2 == 0: _b(v, -8 + i * 4, 5 + r * 9, -2, -5 + i * 4, 8 + r * 9, 4, c.lightened(0.14))
		"Bottich":
			for y in 11:
				for x in range(-8, 8):
					for z in range(-8, 8):
						var d := Vector2(x + 0.5, z + 0.5).length()
						if d > 7.6 or (d < 6.4 and y > 8): continue
						v[Vector3i(x, y, z)] = (EISEN if y in [2, 8] else [H, H.darkened(0.1), H.lightened(0.06)][posmod(roundi(atan2(z + 0.5, x + 0.5) / TAU * 16.0), 3)]) if d >= 6.4 else [Color(0.44, 0.26, 0.14), Color(0.30, 0.36, 0.22), Color(0.40, 0.52, 0.56)][art % 3]
			_b(v, 2, 9, 1, 3, 17, 2, H)
		"Haeuterahmen":
			for x in [-9, 8]: _b(v, x, 0, -1, x + 1, 27, 1, D); _b(v, x, 0, -4, x + 1, 1, 4, D)
			_b(v, -8, 25, -1, 8, 26, 1, H); _b(v, -8, 4, -1, 8, 5, 1, H)
			for y in range(6, 24):
				var b := 6 if y > 9 and y < 20 else (7 if y in [8, 9, 20, 21] else 4)
				for x in range(-b, b): v[Vector3i(x, y, 0)] = Color(0.74, 0.55, 0.36).darkened(0.12 if absi(x) < 1 else (0.05 if (x + y) % 5 == 0 else 0.0))
			for e in [[-8, 22], [7, 22], [-8, 7], [7, 7], [-8, 14], [7, 14]]: v[Vector3i(e[0], e[1], 0)] = LEINEN; v[Vector3i(e[0] + (1 if e[0] < 0 else -1), e[1], 0)] = LEINEN
		"Holzstapel":
			for r in 3:
				for i in 5 - r: _b(v, -8, r * 3, -8 + r + i * 3 + r / 2, 8, r * 3 + 3, -5 + r + i * 3 + r / 2, [H.darkened(0.25), D, H.darkened(0.32)][(i + r) % 3]); _b(v, -8, r * 3 + 1, -7 + r + i * 3 + r / 2, -7, r * 3 + 2, -6 + r + i * 3 + r / 2, L); _b(v, 7, r * 3 + 1, -7 + r + i * 3 + r / 2, 8, r * 3 + 2, -6 + r + i * 3 + r / 2, L)
