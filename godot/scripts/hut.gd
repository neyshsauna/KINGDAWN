class_name Hut
extends Node3D
## Starthütte aus dem Medieval Village MegaKit (2-m-Raster, Wände 3,12 m hoch).
## Grundriss 4 × 4 m, Mitte = Ursprung, Tür vorne (+Z). Kollision: Wände als Boxen, Türöffnung frei.

const V := "res://assets/village/%s.gltf"
const WALL_H := 3.12

var door: Node3D
var door_open := false

func build() -> void:
	add_to_group("dach"); set_meta("half", Vector3(2.0, WALL_H + 1.5, 2.0))
	# Steinfundament (reicht 1,2 m in den Boden, damit die Hütte am Hang nicht schwebt)
	var base := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(4.5, 1.3, 4.5)
	var stone := StandardMaterial3D.new(); stone.albedo_texture = load("res://assets/village/T_RockTrim_BaseColor.png")
	stone.normal_enabled = true; stone.normal_texture = load("res://assets/village/T_RockTrim_Normal.png")
	stone.uv1_triplanar = true; stone.uv1_scale = Vector3(0.5, 0.5, 0.5); stone.roughness = 0.9
	bm.material = stone; base.mesh = bm; base.position = Vector3(0, -0.665, 0); add_child(base)
	# Boden
	for x in [-1, 1]:
		for z in [-1, 1]:
			_put("Floor_WoodDark", Vector3(x, 0.02, z), 0)
	# Wände: je Seite 2 Segmente; Wand-Teil ist ±1 m breit, Außenseite = +Z (lokal)
	var sides := [[Vector3(0, 0, 2), 0.0], [Vector3(0, 0, -2), 180.0], [Vector3(-2, 0, 0), -90.0], [Vector3(2, 0, 0), 90.0]]
	for si in sides.size():
		var c: Vector3 = sides[si][0]; var ry: float = sides[si][1]
		var along := Basis(Vector3.UP, deg_to_rad(ry)) * Vector3.RIGHT
		for k in [-1, 1]:
			var kind := "Wall_Plaster_Straight"
			if si == 0 and k == -1: kind = "Wall_Plaster_Door_Flat"
			elif si >= 2 and k == 1: kind = "Wall_Plaster_Window_Wide_Flat"
			elif si == 1 and k == 1: kind = "Wall_Plaster_WoodGrid"
			_put(kind, c + along * k, ry)
			if kind == "Wall_Plaster_Window_Wide_Flat":
				_put("Window_Wide_Flat1", c + along * k, ry)
				_put("WindowShutters_Wide_Flat_Open", c + along * k, ry)
	# Fachwerk-Eckpfosten
	for x in [-2, 2]:
		for z in [-2, 2]:
			_put("Corner_Exterior_Wood", Vector3(x, 0, z), 0)
	# Dach + Giebel vorne/hinten
	_put("Roof_RoundTiles_4x4", Vector3(0, WALL_H, 0), 0)
	_put("Roof_Front_Brick4", Vector3(0, WALL_H, 2), 0)
	_put("Roof_Front_Brick4", Vector3(0, WALL_H, -2), 180)
	_put("Prop_Chimney", Vector3(1.1, WALL_H - 0.4, -1.1), 0)
	# Tür (dreht um ihre Angel)
	door = _put("Door_1_Flat", Vector3(-1.64, 0, 2.0), 0)  # Angel links an der Öffnung
	door.scale = Vector3(1.14, 1.0, 1.0)  # Tür 1,12 m → Öffnung 1,28 m
	door.set_meta("nomerge", true)
	# Deko vor dem Haus
	_put("Prop_Crate", Vector3(1.0, 0, 3.0), 15)
	_put("Prop_WoodenFence_Single", Vector3(3.4, 0, 3.2), 90)
	_put("Prop_WoodenFence_Single", Vector3(3.4, 0, 1.15), 90)
	_collision()
	load("res://scripts/merge.gd").merge(self)

func _put(n: String, p: Vector3, ry: float) -> Node3D:
	var s: Node3D = (load(V % n) as PackedScene).instantiate()
	s.position = p; s.rotation_degrees.y = ry
	add_child(s)
	return s

## Wände als Boxen (0,4 m dick), vorne zwei Stücke mit 1,2-m-Türöffnung
func _collision() -> void:
	var sb := StaticBody3D.new(); add_child(sb)
	var boxes := [
		[Vector3(0, 1.6, -2), Vector3(4.2, 3.2, 0.4)], [Vector3(-2, 1.6, 0), Vector3(0.4, 3.2, 4.2)], [Vector3(2, 1.6, 0), Vector3(0.4, 3.2, 4.2)],
		# Türöffnung laut Modell: x −1,64 … −0,36 (Wandsegment-Mitte −1, Öffnung ±0,64), 2,2 m hoch
		[Vector3(0.82, 1.6, 2), Vector3(2.36, 3.2, 0.4)], [Vector3(-1.92, 1.6, 2), Vector3(0.56, 3.2, 0.4)], [Vector3(-1.0, 2.7, 2), Vector3(1.28, 1.0, 0.4)],
	]
	for b in boxes:
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = b[1]; cs.shape = bs; cs.position = b[0]; sb.add_child(cs)
	door_body = CollisionShape3D.new(); var db := BoxShape3D.new(); db.size = Vector3(1.28, 2.2, 0.12); door_body.shape = db
	door_body.position = Vector3(-1.0, 1.1, 2.0); sb.add_child(door_body)

var door_body: CollisionShape3D

## Tür öffnen/schließen (E in der Nähe)
func toggle_door() -> void:
	door_open = not door_open
	var w = get_parent()
	if w and w.get("sound"): w.sound.play("door" if door_open else "doorclose", global_position, -4.0)
	var tw := create_tween()
	tw.tween_property(door, "rotation_degrees:y", -100.0 if door_open else 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	door_body.disabled = door_open

func door_world() -> Vector3:
	return to_global(Vector3(-1.0, 1.0, 2.0))
