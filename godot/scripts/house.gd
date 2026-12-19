extends Node3D
## Häuser aus dem Medieval Village MegaKit (2-m-Raster, Wände 3,12 m hoch), begehbar.
## Grundriss w × d (4 oder 6 m), Mitte = Ursprung, Tür vorne (+Z) im linken Feld, offen.
## Stil: "plaster" (Fachwerk/Putz) oder "brick" (Bruchstein). Steinsockel reicht in den Boden (Hang).

const V := "res://assets/village/%s.gltf"
const P := "res://assets/props/%s.gltf"
const WALL_H := 3.12

var w := 4
var d := 4
var style := "plaster"
var floors := 0      # Obergeschosse (0–2), je 3,12 m; Treppe innen an der rechten Wand

## Warmes Fensterlicht: ein gemeinsames Material für alle Häuser, main._apply_tod dimmt es tagsüber auf 0
static var _glow: StandardMaterial3D
static func glow() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new(); _glow.albedo_color = Color(0.14, 0.1, 0.07); _glow.roughness = 1.0
		_glow.emission_enabled = true; _glow.emission = Color(1.0, 0.6, 0.26); _glow.emission_energy_multiplier = 0.0
	return _glow

## Winter: Schnee-Overlay auf allen Häusern der Gruppe „dach“ an/aus (seasons.gd ruft das beim Wechsel)
static var _snow: ShaderMaterial
static func snow_roofs(tree: SceneTree, on: bool) -> void:
	if _snow == null: _snow = ShaderMaterial.new(); _snow.shader = load("res://shaders/snowcap.gdshader")
	for hn in tree.get_nodes_in_group("dach"):
		var top: float = (hn.get_meta("half") as Vector3).y - 1.8
		for g in (hn as Node).find_children("*", "GeometryInstance3D", true, false):
			if g is GPUParticles3D or g is CPUParticles3D: continue
			(g as GeometryInstance3D).material_overlay = _snow if on else null
			if on: (g as GeometryInstance3D).set_instance_shader_parameter("min_h", top)

static func make(w_: int, d_: int, style_: String, kind := "", fl := 0) -> Node3D:
	var h := Node3D.new()
	h.set_script(load("res://scripts/house.gd"))
	h.w = w_; h.d = d_; h.style = style_; h.floors = fl
	h.build(kind)
	return h

func build(kind: String) -> void:
	var stone := StandardMaterial3D.new(); stone.albedo_texture = load("res://assets/village/T_RockTrim_BaseColor.png")
	stone.normal_enabled = true; stone.normal_texture = load("res://assets/village/T_RockTrim_Normal.png")
	stone.uv1_triplanar = true; stone.uv1_scale = Vector3(0.5, 0.5, 0.5); stone.roughness = 0.9
	var base := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(w + 0.5, 2.3, d + 0.5)
	bm.material = stone; base.mesh = bm; base.position = Vector3(0, -1.12, 0); add_child(base)
	base.position.y = -1.165   # Sockel-Oberkante (bisher +3 cm) unter die Dielen, sonst scheint Stein durch den Holzboden
	var floor_k := "Floor_WoodDark" if style == "plaster" else "Floor_UnevenBrick"
	for ix in w / 2:
		for iz in d / 2:
			_put(floor_k, Vector3(-w / 2.0 + 1 + ix * 2, 0.02, -d / 2.0 + 1 + iz * 2), 0)
	var wall := "Wall_Plaster_" if style == "plaster" else "Wall_UnevenBrick_"
	var corner := "Corner_Exterior_Wood" if style == "plaster" else "Corner_Exterior_Brick"
	# Seiten: [Mitte der Seite, Drehung, Länge]
	var sides := [[Vector3(0, 0, d / 2.0), 0.0, w], [Vector3(0, 0, -d / 2.0), 180.0, w], [Vector3(-w / 2.0, 0, 0), -90.0, d], [Vector3(w / 2.0, 0, 0), 90.0, d]]
	for lv in floors + 1:
		var y0 := lv * WALL_H
		for si in sides.size():
			var c: Vector3 = sides[si][0] + Vector3(0, y0, 0); var ry: float = sides[si][1]; var L: int = sides[si][2]
			var along := Basis(Vector3.UP, deg_to_rad(ry)) * Vector3.RIGHT
			var n := L / 2
			for k in n:
				var off := -L / 2.0 + 1 + k * 2
				var part := wall + "Straight"
				if si == 0 and k == 0: part = wall + "Door_Flat" if lv == 0 else wall + "Window_Wide_Flat"
				elif si >= 2 and k == n / 2: part = wall + "Window_Wide_Flat"
				elif si == 1 and style == "plaster" and k == n - 1: part = "Wall_Plaster_WoodGrid"
				elif lv > 0 and si == 0 and k == n - 1: part = wall + "Window_Wide_Flat"
				_put(part, c + along * off, ry)
				if part.ends_with("Window_Wide_Flat"):
					_put("Window_Wide_Flat1", c + along * off, ry)
					_put("WindowShutters_Wide_Flat_Open", c + along * off, ry)
					var gq := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(1.02, 1.26); gq.mesh = qm
					gq.material_override = glow(); gq.position = c + along * off + Basis(Vector3.UP, deg_to_rad(ry)) * Vector3(0, 1.73, -0.12)
					gq.rotation_degrees.y = ry; gq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(gq)
		for x in [-w / 2.0, w / 2.0]:
			for z in [-d / 2.0, d / 2.0]:
				_put(corner, Vector3(x, y0, z), 0)
		if lv > 0: _upper_floor(y0, floor_k)
	var top := (floors + 1) * WALL_H
	var roof := "Roof_RoundTiles_%dx%d" % [w, d]
	if ResourceLoader.exists(V % roof): _put(roof, Vector3(0, top, 0), 0)
	else:   # lange Halle: mehrere quadratische Dachstücke hintereinander
		for i in d / w: _put("Roof_RoundTiles_%dx%d" % [w, w], Vector3(0, top, -d / 2.0 + w * (i + 0.5)), 0)
	var gable := "Roof_Front_Brick%d" % w
	_put(gable, Vector3(0, top, d / 2.0), 0)
	_put(gable, Vector3(0, top, -d / 2.0), 180)
	_put("Prop_Chimney", Vector3(w / 2.0 - 0.9, top - 0.4, -d / 2.0 + 0.9), 0)
	var door := _put("Door_1_Flat", Vector3(-w / 2.0 + 0.36, 0, d / 2.0), -100)
	door.scale = Vector3(1.14, 1, 1)
	_collision()
	add_to_group("dach"); set_meta("half", Vector3(w / 2.0, (floors + 1) * WALL_H + 1.5, d / 2.0))
	_interior(kind)
	load("res://scripts/merge.gd").merge(self)

## Obergeschoss: Bodenplatten mit Treppenloch (rechte Wand, hinten), Holzbalken an der Fuge, Treppe vom Geschoss darunter
const STAIR_W := 1.0
func _upper_floor(y0: float, floor_k: String) -> void:
	var sx := w / 2.0 - 0.2 - STAIR_W * 0.5          # Treppe an der rechten Wand
	var run := minf(WALL_H * 1.25, d - 0.75)          # Lauflänge (4-m-Haus: steiler)
	var z0 := -d / 2.0 + 0.35                         # oberes Ende hinten
	var plank := StandardMaterial3D.new(); plank.albedo_texture = load("res://assets/village/T_WoodTrim_BaseColor.png"); plank.uv1_triplanar = true; plank.uv1_scale = Vector3(0.8, 0.8, 0.8)
	# Boden: zwei Platten neben dem Treppenloch (Loch: x sx±0,5, z z0…z0+run)
	var sb := StaticBody3D.new(); add_child(sb)
	var parts := [[Vector3(-STAIR_W * 0.5 - 0.1, y0, 0), Vector3(w - STAIR_W - 0.4, 0.16, d - 0.2)], [Vector3(sx, y0, (z0 + run + d / 2.0) * 0.5), Vector3(STAIR_W, 0.16, maxf(0.2, d / 2.0 - z0 - run - 0.1))]]
	for pt in parts:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = pt[1]; bm.material = plank; mi.mesh = bm; mi.position = pt[0]; add_child(mi)
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = pt[1]; cs.shape = bs; cs.position = pt[0]; sb.add_child(cs)
	# Balkenkranz außen (verdeckt die Fuge der Wandteile)
	var trim := MeshInstance3D.new(); var tm := BoxMesh.new(); tm.size = Vector3(w + 0.36, 0.26, d + 0.36); tm.material = plank; trim.mesh = tm; trim.position = Vector3(0, y0 - 0.02, 0)
	add_child(trim)
	# Treppe: Stufen + schräge Kollision
	var n := 9
	for k in n:
		var st := MeshInstance3D.new(); var sm := BoxMesh.new(); sm.size = Vector3(STAIR_W, 0.14, run / n + 0.04); sm.material = plank; st.mesh = sm
		st.position = Vector3(sx, y0 - WALL_H + (k + 1) * WALL_H / n - 0.07, z0 + run - (k + 0.5) * run / n); add_child(st)
	var rs := CollisionShape3D.new(); var rb := BoxShape3D.new(); rb.size = Vector3(STAIR_W, 0.2, sqrt(run * run + WALL_H * WALL_H)); rs.shape = rb
	var a := Vector3(sx, y0 - WALL_H, z0 + run); var b := Vector3(sx, y0, z0)
	rs.transform = Transform3D(Basis(), (a + b) * 0.5 - Vector3(0, 0.1, 0)).looking_at(b - Vector3(0, 0.1, 0), Vector3.UP)
	sb.add_child(rs)
	# Geländer am Loch
	var rail := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(0.08, 0.9, run - 0.6); rm.material = plank; rail.mesh = rm
	rail.position = Vector3(sx - STAIR_W * 0.5 - 0.05, y0 + 0.45, z0 + (run + 0.6) * 0.5); add_child(rail)
	var rc := CollisionShape3D.new(); var rcb := BoxShape3D.new(); rcb.size = rm.size; rc.shape = rcb; rc.position = rail.position; sb.add_child(rc)
	# Betten oben (Schlafplätze)
	var bed: Node3D = load("res://scripts/pieces.gd").fit("res://assets/furniture/Bed.glb", 1.1, 2.1)
	bed.position = Vector3(-w / 2.0 + 0.8, y0 + 0.08, -d / 2.0 + 1.3); add_child(bed)
	if w >= 6 or d >= 6:
		var b2: Node3D = load("res://scripts/pieces.gd").fit("res://assets/furniture/Bed.glb", 1.1, 2.1)
		b2.position = Vector3(-w / 2.0 + 0.8, y0 + 0.08, d / 2.0 - 1.4); add_child(b2)

## Steinrampe vor der Tür, wenn der Boden tiefer liegt (drop = Höhenunterschied in m)
func add_ramp(drop: float) -> void:
	drop = maxf(drop, 0.05)
	var L := maxf(1.0, drop * 2.6)
	var dc := -w / 2.0 + 1.0
	var ang := atan2(drop, L)
	var stone := StandardMaterial3D.new(); stone.albedo_texture = load("res://assets/village/T_RockTrim_BaseColor.png")
	stone.uv1_triplanar = true; stone.uv1_scale = Vector3(0.6, 0.6, 0.6); stone.roughness = 0.9
	var len := sqrt(L * L + drop * drop)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1.6, 0.3, len + 0.1); bm.material = stone; mi.mesh = bm
	var c := Vector3(dc, -drop * 0.5 - 0.12, d / 2.0 + 0.2 + L * 0.5)
	mi.position = c; mi.rotation.x = ang; add_child(mi)
	var sb := StaticBody3D.new(); add_child(sb)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = bm.size; cs.shape = bs
	cs.position = c; cs.rotation.x = ang; sb.add_child(cs)

func _put(n: String, p: Vector3, ry: float) -> Node3D:
	var s: Node3D = (load(V % n) as PackedScene).instantiate()
	s.position = p; s.rotation_degrees.y = ry
	add_child(s)
	return s

func _prop(n: String, p: Vector3, ry := 0.0) -> Node3D:
	var s: Node3D = (load(P % n) as PackedScene).instantiate()
	s.position = p; s.rotation_degrees.y = ry
	add_child(s)
	return s

## Wände als Boxen (0,4 m dick), vorne Türöffnung im linken Feld (Mitte −w/2+1, ±0,64, 2,2 m hoch)
func _collision() -> void:
	var sb := StaticBody3D.new(); add_child(sb)
	var dc := -w / 2.0 + 1.0
	var H := WALL_H * (floors + 1) + 0.1; var hy := H * 0.5
	var boxes := [
		[Vector3(0, hy, -d / 2.0), Vector3(w + 0.2, H, 0.4)],
		[Vector3(-w / 2.0, hy, 0), Vector3(0.4, H, d + 0.2)], [Vector3(w / 2.0, hy, 0), Vector3(0.4, H, d + 0.2)],
		[Vector3((dc + 0.64 + w / 2.0) * 0.5, 1.6, d / 2.0), Vector3(w / 2.0 - dc - 0.64, 3.2, 0.4)],
		[Vector3((-w / 2.0 + dc - 0.64) * 0.5, 1.6, d / 2.0), Vector3(dc - 0.64 + w / 2.0, 3.2, 0.4)],
		[Vector3(dc, 2.7, d / 2.0), Vector3(1.28, 1.0, 0.4)],
	]
	if floors > 0: boxes.append([Vector3(0, WALL_H + (H - WALL_H) * 0.5, d / 2.0), Vector3(w + 0.2, H - WALL_H, 0.4)])
	boxes.append([Vector3(0, -0.13, 0), Vector3(w, 0.3, d)])   # fester Hausboden (am Hang lag das Gelände darunter → man sank ein)
	for b in boxes:
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = b[1]; cs.shape = bs; cs.position = b[0]; sb.add_child(cs)

## Gebäude v2 (Test, Nutzer 18.12.): nur mit HAUS=2 und nur Wohnhaus 4×6 ohne Obergeschoss. Variante 0–2 (Bauer, Handwerker, Gelehrter).
static var V2 := OS.get_environment("HAUS") != "1"   # Standard seit 3.48; HAUS=1 = alte Einrichtung
static var v2_variant := -1
static var _v2_n := 0

func _interior(kind: String) -> void:
	var hw := w / 2.0 - 0.6; var hd := d / 2.0 - 0.6
	if V2 and kind == "wohnen" and floors == 0: return _wohnen_v2()
	if kind == "thronsaal": return _throne_room(hw, hd)
	if kind == "museum": return _museum(hw, hd)
	_cozy(hw, hd, kind)
	match kind:
		"lager":
			_prop("Crate_Wooden", Vector3(hw - 0.3, 0, -hd + 0.3), 10); _prop("Crate_Wooden", Vector3(hw - 0.3, 0.9, -hd + 0.3), 35)
			_prop("Barrel", Vector3(-hw + 0.3, 0, -hd + 0.2)); _prop("Barrel", Vector3(-hw + 1.1, 0, -hd + 0.2))
			_prop("FarmCrate_Apple", Vector3(hw - 0.2, 0, 0.2), 90); _prop("Bag", Vector3(-hw + 0.3, 0, 0.5))
		"taverne":
			_prop("Table_Large", Vector3(0.6, 0, -0.6), 90)
			for z in [-1.6, -0.6, 0.4]: _prop("Stool", Vector3(-0.2, 0, z)); _prop("Stool", Vector3(1.4, 0, z))
			_prop("Barrel", Vector3(-hw + 0.2, 0, -hd + 0.2)); _prop("Barrel", Vector3(-hw + 0.2, 0, -hd + 1.0)); _prop("Mug", Vector3(0.6, 0.81, -0.6))
		"schmiede":
			_prop("Anvil_Log", Vector3(0.6, 0, -0.4), 30); _prop("Anvil", Vector3(0.6, 0.55, -0.4), 30); _prop("WeaponStand", Vector3(-hw + 0.2, 0, -hd + 0.3), 0)
			_prop("Whetstone", Vector3(hw - 0.4, 0, 0.4), 90)
		"werkstatt":
			_prop("Workbench", Vector3(0.3, 0, -hd + 0.3)); _prop("Barrel", Vector3(-hw + 0.3, 0, 0.3)); _prop("Bucket_Wooden_1", Vector3(hw - 0.3, 0, 0.5))
		"weberei":   # Garn (Seilrollen), Stoffbahnen, Arbeitstisch
			_prop("Workbench", Vector3(0.3, 0, -hd + 0.3)); _prop("Banner_1_Cloth", Vector3(-hw + 0.25, 0.0, -0.2), 90)
			_prop("Rope_1", Vector3(0.0, 0.92, -hd + 0.3)); _prop("Rope_2", Vector3(0.6, 0.92, -hd + 0.3)); _prop("Rope_3", Vector3(hw - 0.3, 0, 0.6))
			_prop("Stool", Vector3(0.3, 0, -hd + 1.1)); _prop("Bag", Vector3(-hw + 0.4, 0, 0.9))
		"gerberei":   # Gerbbottiche (Fässer + Eimer), Häute am Haken, Messer
			_prop("Barrel", Vector3(-hw + 0.3, 0, -hd + 0.3)); _prop("Barrel", Vector3(-hw + 1.05, 0, -hd + 0.3)); _prop("Barrel", Vector3(-hw + 0.3, 0, -hd + 1.05))
			_prop("Bucket_Wooden_1", Vector3(-hw + 1.0, 0, -hd + 1.1)); _prop("Workbench", Vector3(hw - 0.4, 0, 0.0), -90)
			_prop("Table_Knife", Vector3(hw - 0.4, 0.92, 0.1), 30); _prop("Rope_2", Vector3(hw - 0.4, 0, 1.0)); _prop("Banner_2_Cloth", Vector3(0.6, 0.0, -hd + 0.15), 0)
		"schneiderei":   # Schneiderpuppe, Zuschnitt-Tisch mit Stoff und Messer, Schrank
			_prop("Table_Large", Vector3(0.5, 0, -0.5), 90); _prop("Banner_1_Cloth", Vector3(0.5, 0.82, -0.5), 90)
			_prop("Table_Knife", Vector3(0.7, 0.83, -0.1), 60); _prop("Dummy", Vector3(-hw + 0.5, 0, -hd + 0.5), 30)
			_prop("Cabinet", Vector3(hw - 0.2, 0, 0.9), -90); _prop("Stool", Vector3(-0.3, 0, -0.5))
		"wohnen":
			_prop("Table_Large", Vector3(0.4, 0, 0.2), 90); _prop("Chair_1", Vector3(-0.4, 0, 0.2), 90); _prop("Chest_Wood", Vector3(-hw + 0.2, 0, -hd + 0.2))
			if floors == 0:   # mit Obergeschoss stehen die Betten oben, hier ist die Treppe
				var bed: Node3D = load("res://scripts/pieces.gd").fit("res://assets/furniture/Bed.glb", 1.1, 2.1)
				bed.position = Vector3(hw - 0.2, 0, -hd + 0.6); add_child(bed)


## Wohnlich statt leer: Deckenbalken, Teppich, Wandlaterne, Regal mit Kram (alle Hausarten außer Thronsaal)
func _cozy(hw: float, hd: float, kind: String) -> void:
	var beam := StandardMaterial3D.new(); beam.albedo_color = Color(0.27, 0.17, 0.1); beam.roughness = 0.95
	for lv in floors + 1:
		var yb := lv * WALL_H + WALL_H - 0.12
		for i in w / 2 + 1:
			var x := -w / 2.0 + 0.3 + i * (w - 0.6) / float(w / 2)
			var bx := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.16, 0.2, d - 0.3); bm.material = beam
			bx.mesh = bm; bx.position = Vector3(x, yb, 0); add_child(bx)
	var rugc := {"wohnen": Color(0.48, 0.16, 0.12), "taverne": Color(0.38, 0.22, 0.1)}
	if kind in rugc:
		var rug := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(minf(2.2, w - 1.4), 0.02, minf(1.6, d - 1.8))
		var mat := StandardMaterial3D.new(); mat.albedo_color = rugc[kind]; mat.roughness = 1.0
		var tr_ := mat.duplicate() as StandardMaterial3D; tr_.albedo_color = Color(0.85, 0.7, 0.35)
		rm.material = mat; rug.mesh = rm; rug.position = Vector3(0.3, 0.035, 0.2); add_child(rug)
		var rim := MeshInstance3D.new(); var im := BoxMesh.new(); im.size = rm.size + Vector3(0.12, -0.005, 0.12); im.material = tr_
		rim.mesh = im; rim.position = rug.position - Vector3(0, 0.004, 0); add_child(rim)
	_prop("Lantern_Wall", Vector3(w / 2.0 - 1.75, 1.95, d / 2.0 - 0.22), 180)   # an der Vorderwand neben der Tür (vorher am Seitenfenster)
	match kind:
		"wohnen":
			_prop("Shelf_Simple", Vector3(-0.4, 1.4, -d / 2.0 + 0.25), 0)
			_prop("BookGroup_Small_1", Vector3(-0.6, 1.42, -d / 2.0 + 0.25), 0); _prop("Pot_1", Vector3(-0.1, 1.42, -d / 2.0 + 0.25))
			_prop("CandleStick", Vector3(0.4, 0.81, 0.2)); _prop("Table_Plate", Vector3(0.6, 0.81, 0.5))
		"taverne":
			_prop("Shelf_Small_Bottles", Vector3(hw + 0.3, 1.3, -hd + 0.6), -90); _prop("CandleStick_Triple", Vector3(0.6, 0.81, -1.1))
		"schmiede", "werkstatt", "weberei", "gerberei", "schneiderei":
			_prop("Peg_Rack", Vector3(w / 2.0 - 0.9, 1.6, -d / 2.0 + 0.22), 0); _prop("Bucket_Metal", Vector3(-hw + 0.3, 0, -hd + 1.2))   # Rückwand über der Werkbank (vorher im Fensterrahmen)
		"lager":
			_prop("Rope_1", Vector3(0.2, 0, -hd + 0.2)); _prop("Bag", Vector3(hw - 0.4, 0, 1.0))

## Museum: 12 Sockel mit Glashauben an den Wänden; events.gd stellt die Fundstücke hinein (Meta „vitrines“)
func _museum(hw: float, hd: float) -> void:
	_cozy(hw, hd, "museum")
	var stone := StandardMaterial3D.new(); stone.albedo_color = Color(0.7, 0.66, 0.6); stone.roughness = 0.8
	var glass := StandardMaterial3D.new(); glass.albedo_color = Color(0.8, 0.9, 1.0, 0.18); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05; glass.metallic = 0.3
	var red := StandardMaterial3D.new(); red.albedo_color = Color(0.45, 0.08, 0.07); red.roughness = 1.0
	var spots := []
	for z in [-hd + 0.3, -hd + 1.7, -hd + 3.1, -hd + 4.5]:
		spots.append(Vector3(-hw + 0.1, 0, z)); spots.append(Vector3(hw - 0.1, 0, z))
	for x in [-1.2, 0.0, 1.2]: spots.append(Vector3(x, 0, -hd + 0.05))
	spots.append(Vector3(0, 0, 0.6))
	var tops := []
	for p in spots:
		var ped := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.5, 0.9, 0.5); ped.mesh = bm; ped.material_override = stone
		ped.position = p + Vector3(0, 0.45, 0); add_child(ped)
		var cap := MeshInstance3D.new(); var cb := BoxMesh.new(); cb.size = Vector3(0.56, 0.05, 0.56); cap.mesh = cb; cap.material_override = red
		cap.position = p + Vector3(0, 0.92, 0); add_child(cap)
		var gl := MeshInstance3D.new(); var gb := BoxMesh.new(); gb.size = Vector3(0.48, 0.55, 0.48); gl.mesh = gb; gl.material_override = glass
		gl.position = p + Vector3(0, 1.22, 0); gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(gl)
		tops.append(p + Vector3(0, 0.95, 0))
	set_meta("vitrines", tops)
	var run := MeshInstance3D.new(); var rb := BoxMesh.new(); rb.size = Vector3(1.4, 0.03, d - 2.0); run.mesh = rb; run.material_override = red
	run.position = Vector3(0, 0.04, 0.4); add_child(run)

## Thronsaal: Podest mit Thron hinten, roter Läufer von der Tür, Säulen, Wappenbanner (Gruppe „wappen“), Feuerschalen
func _throne_room(hw: float, hd: float) -> void:
	var P := load("res://scripts/pieces.gd")
	var stone := StandardMaterial3D.new(); stone.albedo_color = Color(0.62, 0.6, 0.56); stone.roughness = 0.85
	var red := StandardMaterial3D.new(); red.albedo_color = Color(0.5, 0.07, 0.07); red.roughness = 1.0
	var gold := StandardMaterial3D.new(); gold.albedo_color = Color(0.85, 0.66, 0.25); gold.metallic = 0.8; gold.roughness = 0.35
	var addm := func(m: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.position = pos; add_child(mi); return mi
	# Podest (zwei Stufen) mit Kollision, damit man hinaufgeht
	var sb := StaticBody3D.new(); add_child(sb)
	for st in [[Vector3(4.6, 0.22, 2.6), Vector3(0, 0.11, -hd + 1.3)], [Vector3(3.2, 0.22, 1.8), Vector3(0, 0.33, -hd + 0.9)]]:
		var bm := BoxMesh.new(); bm.size = st[0]; addm.call(bm, stone, st[1])
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = st[0]; cs.shape = bs; cs.position = st[1]; sb.add_child(cs)
	var th: Node3D = P.throne(); th.position = Vector3(0, 0.44, -hd + 0.8); th.scale = Vector3.ONE * 1.25; add_child(th)
	var crown := TorusMesh.new(); crown.inner_radius = 0.2; crown.outer_radius = 0.28; addm.call(crown, gold, Vector3(0, 3.0, -hd + 0.55))
	# Läufer: Mitte zum Podest und von der Tür (links vorn) her
	var run := BoxMesh.new(); run.size = Vector3(1.6, 0.03, d - 3.6); addm.call(run, red, Vector3(0, 0.04, 0.9))
	var side := BoxMesh.new(); side.size = Vector3(absf(-w / 2.0 + 1.0) + 0.8, 0.03, 1.4); addm.call(side, red, Vector3((-w / 2.0 + 1.0) * 0.5, 0.045, d / 2.0 - 1.4))
	for x in [-0.82, 0.82]:
		var trim := BoxMesh.new(); trim.size = Vector3(0.06, 0.035, d - 3.6); addm.call(trim, gold, Vector3(x, 0.045, 0.9))
	# Säulen und Wappenbanner an den Seitenwänden
	for zi in 3:
		var z: float = -hd + 3.2 + zi * 3.0
		for sx in [-1.0, 1.0]:
			var col := CylinderMesh.new(); col.top_radius = 0.28; col.bottom_radius = 0.34; col.height = WALL_H
			addm.call(col, stone, Vector3(sx * (hw - 0.5), WALL_H * 0.5, z))
			var cap := BoxMesh.new(); cap.size = Vector3(0.8, 0.2, 0.8); addm.call(cap, stone, Vector3(sx * (hw - 0.5), WALL_H - 0.1, z))
			var ban := QuadMesh.new(); ban.size = Vector2(0.9, 1.6)
			var bi: MeshInstance3D = addm.call(ban, red, Vector3(sx * (w / 2.0 - 0.22), 1.75, z + 1.5))
			bi.rotation.y = -sx * PI / 2.0; bi.add_to_group("wappen")
			var rod := CylinderMesh.new(); rod.top_radius = 0.025; rod.bottom_radius = 0.025; rod.height = 1.05
			var ri: MeshInstance3D = addm.call(rod, gold, Vector3(sx * (w / 2.0 - 0.24), 2.58, z + 1.5)); ri.rotation.x = PI / 2.0
	# Großes Banner hinter dem Thron
	var bb := QuadMesh.new(); bb.size = Vector2(1.6, 2.4)
	var bbi: MeshInstance3D = addm.call(bb, red, Vector3(0, 2.15, -d / 2.0 + 0.22)); bbi.add_to_group("wappen")
	# Feuerschalen links und rechts vom Podest
	for sx in [-1.0, 1.0]:
		var bp := Vector3(sx * 1.75, 0.44, -hd + 1.4)
		var stand := CylinderMesh.new(); stand.top_radius = 0.32; stand.bottom_radius = 0.12; stand.height = 0.9
		addm.call(stand, gold, bp + Vector3(0, 0.45, 0))
		var fire := GPUParticles3D.new(); fire.amount = 24; fire.lifetime = 0.7; fire.position = bp + Vector3(0, 0.95, 0)
		var pm := ParticleProcessMaterial.new(); pm.direction = Vector3.UP; pm.spread = 15.0; pm.initial_velocity_min = 0.6; pm.initial_velocity_max = 1.2
		pm.gravity = Vector3(0, 0.6, 0); pm.scale_min = 0.6; pm.scale_max = 1.0; pm.color = Color(1.0, 0.55, 0.15)
		fire.process_material = pm
		var fq := QuadMesh.new(); fq.size = Vector2(0.22, 0.22)
		var fm := StandardMaterial3D.new(); fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		fm.albedo_color = Color(1.0, 0.6, 0.2); fm.vertex_color_use_as_albedo = true; fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var gt := GradientTexture2D.new(); gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(0.5, 0.0)
		var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, 1)); gr.set_color(1, Color(1, 1, 1, 0)); gt.gradient = gr
		fm.albedo_texture = gt; fq.material = fm
		fire.draw_pass_1 = fq; add_child(fire)
		var li := OmniLight3D.new(); li.light_color = Color(1.0, 0.65, 0.3); li.light_energy = 1.6; li.omni_range = 7.0; li.position = bp + Vector3(0, 1.4, 0)
		add_child(li)

## Wohnhaus v2 (Hütte 4×4, Wohnhaus 4×6, Steinhaus 6×6): Herd unter dem Kamin mit warmem Licht, Schlafecke, Esstisch,
## Regal, Laterne an der Tür, Laufweg Tür → Raummitte frei; außen Trittstein, Bank, Fass, Brennholz.
## Je Haus eine von drei Einrichtungen (Bauer, Handwerker, Gelehrter).
func _wohnen_v2() -> void:
	var v := v2_variant if v2_variant >= 0 else _v2_n % 3
	_v2_n += 1
	var F := 0.02; var W2 := w / 2.0; var D2 := d / 2.0; var small := d < 6
	var stone := StandardMaterial3D.new(); stone.albedo_texture = load("res://assets/village/T_RockTrim_BaseColor.png"); stone.uv1_triplanar = true; stone.uv1_scale = Vector3(0.8, 0.8, 0.8); stone.roughness = 0.95
	var hearth := MeshInstance3D.new(); var hb := BoxMesh.new(); hb.size = Vector3(1.0, 0.34, 0.85); hb.material = stone
	hearth.mesh = hb; hearth.position = Vector3(W2 - 0.7, F + 0.17, -D2 + 0.7); add_child(hearth)
	_prop("Pot_1", Vector3(W2 - 0.7, F + 0.34, -D2 + 0.7), 20)   # Kessel verdoppelte die Dreiecke des Hauses
	var fire := OmniLight3D.new(); fire.light_color = Color(1.0, 0.6, 0.3); fire.light_energy = 1.4; fire.omni_range = 5.5 + (1.0 if w > 4 else 0.0); fire.omni_attenuation = 1.4
	fire.shadow_enabled = false; fire.position = Vector3(W2 - 0.8, 0.9, -D2 + 1.1); add_child(fire)   # ein Licht je Haus, ohne Schatten (günstig)
	fire.distance_fade_enabled = true; fire.distance_fade_begin = 22.0; fire.distance_fade_length = 6.0   # nur nahe Häuser leuchten (Leistung)
	var bed: Node3D = load("res://scripts/pieces.gd").fit("res://assets/furniture/Bed.glb", 1.1, 2.1)
	bed.position = Vector3(-W2 + 0.8, F, -D2 + 1.3); add_child(bed)
	_prop("Nightstand_Shelf", Vector3(-W2 + 1.65, F, -D2 + 0.4), 0); _prop("Candle_1", Vector3(-W2 + 1.65, F + 0.62, -D2 + 0.4))
	var tc: Vector3   # Tischmitte
	if small:   # Hütte: Tisch quer, zwei Stühle
		tc = Vector3(0.6, F, 0.9); _prop("Table_Large", tc, 0)
		_prop("Chair_1", tc + Vector3(0, 0, 0.75), 180); _prop("Chair_1", tc + Vector3(0, 0, -0.75), 0)
	else:
		tc = Vector3(W2 - 1.05, F, D2 - 2.1); _prop("Table_Large", tc, 90)
		_prop("Bench", tc + Vector3(-0.8, 0, 0), 90); _prop("Chair_1", tc + Vector3(0, 0, 1.25), 180)
	_prop("Table_Plate", tc + Vector3(-0.15, 0.81, -0.3)); _prop("Mug", tc + Vector3(0.15, 0.81, 0.3)); _prop("CandleStick", tc + Vector3(0.1, 0.81, 0))
	_prop("Shelf_Simple", Vector3(0.2, 1.5, -D2 + 0.22), 0); _prop("Pot_1", Vector3(0.0, 1.52, -D2 + 0.22)); _prop("Bottle_1", Vector3(0.45, 1.52, -D2 + 0.22))
	_prop("Lantern_Wall", Vector3(W2 - 1.75, 1.95, D2 - 0.22), 180)
	if w > 4:   # Steinhaus: mehr Platz → Schrank, Kronleuchter, zweites Bett
		_prop("Cabinet", Vector3(-W2 + 0.4, F, D2 - 1.3), 90); _prop("Chandelier", Vector3(0, WALL_H - 0.15, 0))
		_prop("Bed_Twin1", Vector3(-W2 + 2.2, F, -D2 + 1.2), 0)
	var rugc: Color = [Color(0.42, 0.18, 0.12), Color(0.24, 0.3, 0.38), Color(0.36, 0.34, 0.16)][v]
	var rug := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(1.2, 0.02, 1.3) if small else Vector3(1.4, 0.02, 1.9)
	var rmat := StandardMaterial3D.new(); rmat.albedo_color = rugc; rmat.roughness = 1.0; rm.material = rmat
	rug.mesh = rm; rug.position = Vector3(-0.35, F + 0.015, 0.4 if not small else 0.6); add_child(rug)
	match v:
		0:   # Bauer: Vorräte
			_prop("Chest_Wood", Vector3(-W2 + 0.8, F, -D2 + 2.65)); _prop("FarmCrate_Carrot", Vector3(W2 - 0.5, F, D2 - 0.6), 10)
			_prop("Barrel_Apples", Vector3(W2 - 1.55, F, -D2 + 0.45)); _prop("Carrot", tc + Vector3(-0.2, 0.81, 0.35), 40)
		1:   # Handwerker: Werkzeug
			if small: _prop("Crate_Wooden", Vector3(-W2 + 0.8, F, -D2 + 2.6), 15)
			else: _prop("Workbench", Vector3(-W2 + 0.7, F, -D2 + 2.85), 90)
			_prop("Peg_Rack", Vector3(W2 - 0.8, 1.5, D2 - 0.2), 180); _prop("Whetstone", Vector3(W2 - 1.55, F, -D2 + 0.45), 30)
		2:   # Gelehrter: Bücher und Kerzen
			_prop("Chest_Wood", Vector3(-W2 + 0.8, F, -D2 + 2.65)); _prop("Bookcase_2", Vector3(W2 - 0.35, F, D2 - (0.9 if small else 1.6)), -90)
			_prop("Book_Stack_1", tc + Vector3(0.2, 0.81, -0.35)); _prop("Scroll_1", tc + Vector3(-0.2, 0.81, 0.3), 30); _prop("CandleStick_Stand", Vector3(W2 - 1.55, F, -D2 + 0.45))
	# außen: Trittstein vor der Tür, Bank, Fass, Brennholz an der rechten Wand
	var step := MeshInstance3D.new(); var sb := BoxMesh.new(); sb.size = Vector3(1.3, 0.3, 0.6); sb.material = stone
	step.mesh = sb; step.position = Vector3(-W2 + 1.0, -0.08, D2 + 0.45); add_child(step)
	_prop("Bench", Vector3(W2 - 1.0, 0, D2 + 0.55), 0); _prop("Barrel", Vector3(W2 - 0.15, 0, D2 + 0.5), 25)
	var bark := StandardMaterial3D.new(); bark.albedo_color = Color(0.4, 0.28, 0.18); bark.roughness = 1.0
	for i in 9:
		var lg := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.11; cm.bottom_radius = 0.12; cm.height = 1.1; cm.radial_segments = 7; cm.material = bark
		lg.mesh = cm; lg.position = Vector3(W2 + 0.2 + (i % 3) * 0.23 + (int(i / 3) % 2) * 0.11, 0.12 + int(i / 3) * 0.2, -D2 + 1.4)
		lg.rotation_degrees = Vector3(90, 0, 0); add_child(lg)   # liegen längs der Wand
