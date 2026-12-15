extends Node
## Belagerung: Katapult (Gegner-Figur mit KI "siege") schleudert Steine auf deine Bauteile und Leute.
## Jedes Bauteil hält 3 Treffer aus (Mauern/Palisaden 5), dann stürzt es ein. Wer das Katapult zerstört, beendet den Beschuss.

var world
const WALLS := [8, 9, 10, 23, 24, 29, 30, 31, 32, 33, 46, 47, 48, 50]   # Palisaden/Mauern/Tore/Türme halten mehr aus

func setup(w) -> void:
	world = w

## Katapult-Modell: Rahmen, Achse, Wurfarm (Name "Arm" → wird animiert), Gegengewicht, Räder
static func catapult() -> Node3D:
	var N := load("res://scripts/norse.gd")
	var n := Node3D.new()
	for x in [-0.8, 0.8]:
		n.add_child(N._box(Vector3(0.22, 0.22, 3.2), "dark", Vector3(x, 0.45, 0)))
		n.add_child(N._box(Vector3(0.2, 1.9, 0.2), "dark", Vector3(x, 1.3, 0.2), Vector3(-0.15, 0, 0)))
		for z in [-1.2, 1.2]:
			var w: MeshInstance3D = N._cyl(0.42, 0.14, "dark", Vector3(x * 1.18, 0.42, z), Vector3(0, 0, PI / 2), 12); n.add_child(w)
	for z in [-1.4, 1.4]: n.add_child(N._box(Vector3(1.8, 0.18, 0.18), "dark", Vector3(0, 0.45, z)))
	n.add_child(N._cyl(0.07, 1.9, "iron", Vector3(0, 2.15, 0.2), Vector3(0, 0, PI / 2)))
	var arm := Node3D.new(); arm.name = "Arm"; arm.position = Vector3(0, 2.15, 0.2); n.add_child(arm)
	arm.add_child(N._box(Vector3(0.18, 0.18, 3.4), "wood", Vector3(0, 0, -0.9)))
	arm.add_child(N._box(Vector3(0.7, 0.7, 0.7), "stone", Vector3(0, -0.2, 0.85)))
	var cup: MeshInstance3D = N._box(Vector3(0.5, 0.15, 0.5), "dark", Vector3(0, 0.1, -2.5)); arm.add_child(cup)
	arm.rotation.x = 0.55
	return n

## Abschuss: Arm schnellt hoch, Stein fliegt in hohem Bogen zum Ziel
func fire(cat) -> void:
	var tgt := _target(cat.global_position)
	if tgt == Vector3.INF: return
	var arm: Node3D = cat.model.find_child("Arm", true, false)
	if arm:
		var tw := create_tween(); tw.tween_property(arm, "rotation:x", -1.1, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.6); tw.tween_property(arm, "rotation:x", 0.55, 2.2)
	world.sound.play("chop", cat.global_position + Vector3(0, 2, 0), 2.0, 0.6)
	var rock := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.28; sm.height = 0.5; sm.radial_segments = 8; sm.rings = 5
	sm.material = load("res://scripts/pieces.gd")._mat("stone"); rock.mesh = sm; add_child(rock)
	var a: Vector3 = cat.global_position + Vector3(0, 4.0, 0)
	var dist := a.distance_to(tgt); var dur := clampf(dist / 18.0, 1.2, 3.0)
	var t := 0.0
	rock.global_position = a
	while t < dur and is_instance_valid(rock):
		await get_tree().process_frame
		t += get_process_delta_time()
		var k := t / dur
		rock.global_position = a.lerp(tgt, k) + Vector3(0, sin(k * PI) * dist * 0.35, 0)
		rock.rotation += Vector3(0.2, 0.13, 0)
	if is_instance_valid(rock): rock.queue_free()
	_impact(tgt, int(cat.spec.get("hits", 1)))

func _target(from: Vector3) -> Vector3:
	var best := Vector3.INF; var bd := 1e9
	for p in world.build.placed:
		var d: float = (p["pos"] as Vector3).distance_to(from)
		if d < 75.0 and d < bd: bd = d; best = p["pos"]
	var pp: Vector3 = world.player.global_position
	if pp.distance_to(from) < 60.0 and (best == Vector3.INF or randf() < 0.3): best = pp
	return best + Vector3(randf_range(-1.5, 1.5), 0.2, randf_range(-1.5, 1.5)) if best != Vector3.INF else best

func _impact(at: Vector3, hits := 1) -> void:
	world.fx_hit(at + Vector3(0, 0.5, 0), Color(0.45, 0.4, 0.35)); world.fx_smoke(at)
	world.sound.play("hit", at, 4.0, 0.5)
	if world.player.global_position.distance_to(at) < 3.0: world.damage_player(18.0, null)
	if world.player.global_position.distance_to(at) < 20.0: world.player.shake(0.35)
	for i in range(world.build.placed.size() - 1, -1, -1):
		var p: Dictionary = world.build.placed[i]
		if (p["pos"] as Vector3).distance_to(at) > 2.8 or int(p["start"]) == 1: continue
		for k in hits: damage_piece(world.build.placed.find(p))
		break

## Ein Treffer an einem Bauteil (Katapult, Kanone, feindlicher Rammbock); Zaun/Tor kannst du mit E flicken
func damage_piece(i: int) -> void:
	if i < 0 or i >= world.build.placed.size(): return
	var p: Dictionary = world.build.placed[i]
	p["dmg"] = int(p.get("dmg", 0)) + 1
	var stone: bool = int(p["id"]) == 56 or String(p["store"].get("st", "")) == "brick"   # Steinhaus hält mehr aus
	if int(p["dmg"]) >= (8 if p["store"].get("fg", false) else (6 if stone else (5 if WALLS.has(int(p["id"])) or int(p["id"]) in [27, 28, 11, 12, 15] else 3))):
		(p["node"] as Node3D).queue_free(); world.build.placed.remove_at(i)
		world.toast("%s wurde von Angreifern zerstört!" % world.build.pname(p["id"]))
	elif int(p["id"]) in [27, 28, 10, 11, 12, 15]: world.toast(tr("%s beschädigt (%d) – mit E und Holz flicken") % [tr(world.build.pname(int(p["id"]))), int(p["dmg"])])
