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
		for x in [-w / 2.0, w / 2.0]:
			for z in [-d / 2.0, d / 2.0]:
				_put(corner, Vector3(x, y0, z), 0)
		if lv > 0: _upper_floor(y0, floor_k)
	var top := (floors + 1) * WALL_H
	var roof := "Roof_RoundTiles_%dx%d" % [w, d]
	_put(roof, Vector3(0, top, 0), 0)
	var gable := "Roof_Front_Brick%d" % w
	_put(gable, Vector3(0, top, d / 2.0), 0)
	_put(gable, Vector3(0, top, -d / 2.0), 180)
	_put("Prop_Chimney", Vector3(w / 2.0 - 0.9, top - 0.4, -d / 2.0 + 0.9), 0)
	var door := _put("Door_1_Flat", Vector3(-w / 2.0 + 0.36, 0, d / 2.0), -100)
	door.scale = Vector3(1.14, 1, 1)
	_collision()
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

func _interior(kind: String) -> void:
	var hw := w / 2.0 - 0.6; var hd := d / 2.0 - 0.6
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
		"wohnen":
			_prop("Table_Large", Vector3(0.4, 0, 0.2), 90); _prop("Chair_1", Vector3(-0.4, 0, 0.2), 90); _prop("Chest_Wood", Vector3(-hw + 0.2, 0, -hd + 0.2))
			if floors == 0:   # mit Obergeschoss stehen die Betten oben, hier ist die Treppe
				var bed: Node3D = load("res://scripts/pieces.gd").fit("res://assets/furniture/Bed.glb", 1.1, 2.1)
				bed.position = Vector3(hw - 0.2, 0, -hd + 0.6); add_child(bed)
