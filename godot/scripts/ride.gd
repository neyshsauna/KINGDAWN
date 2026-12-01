extends Node3D
## Reiten: Pferd beim Händler kaufen, ins Gehege setzen, Sattel herstellen.
## H (oder Knopf „Pferd“): Pferd rufen / aufsitzen / absitzen. Shift = Galopp.
## Abgestiegen bleibt das Pferd stehen; mit H daneben wieder aufsitzen.

const HORSE := "res://assets/animals/Horse.glb"
const SCALE := 0.25
const SADDLE_H := 0.92

var world
var riding := false
var horse: Node3D            # Modell (unter dem Spieler beim Reiten, sonst frei in der Welt)
var ap: AnimationPlayer
var free_pos = null          # Vector3, wenn das Pferd frei herumsteht

func setup(w) -> void:
	world = w

func _make() -> void:
	if horse: return
	horse = Node3D.new(); horse.name = "Pferd"
	var m: Node3D = (load(HORSE) as PackedScene).instantiate()
	m.scale = Vector3.ONE * SCALE; horse.add_child(m)
	ap = m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap: ap.play("Idle")

func has_horse() -> bool:
	return riding or free_pos != null or _pen_horse()

func _pen_horse() -> bool:
	for p in world.build.placed:
		if int(p["id"]) == 20 and "pferd" in p["store"].get("an", []): return true
	return false

func near_free(r := 4.0) -> bool:
	return free_pos != null and (free_pos as Vector3).distance_to(world.player.global_position) < r

func prompt() -> String:
	if riding: return ""
	if near_free(): return "H  Aufsitzen"
	return ""

## H gedrückt
func toggle() -> void:
	if world.player_dead: return
	if riding: dismount(); return
	if not world.surv.owns("saddle"):
		if has_horse(): world.toast("Zum Reiten brauchst du einen Sattel (Tab → Herstellen an der Werkbank: 5 Fell, 3 Holz).")
		else: world.toast("Du hast kein Pferd. Kauf eins beim Dorfhändler und setz es ins Gehege.")
		return
	if near_free():
		mount(); return
	if free_pos != null:
		# Pfiff: das freie Pferd kommt herbei
		free_pos = null
		mount(); world.toast("Pfiff! Dein Pferd kommt angetrabt.")
		return
	if world.farm.take_horse():
		mount(); world.toast("Pfiff! Dein Pferd kommt aus dem Gehege.")
		return
	world.toast("Du hast kein Pferd. Kauf eins beim Dorfhändler und setz es ins Gehege.")

func mount() -> void:
	_make()
	if horse.get_parent(): horse.get_parent().remove_child(horse)
	var pl = world.player
	pl.add_child(horse)
	horse.position = Vector3.ZERO
	riding = true; free_pos = null
	pl.model.position.y = SADDLE_H
	pl.cam_dist = maxf(pl.cam_dist, 4.6)
	world.sound.play("cloth", pl.global_position + Vector3(0, 1, 0), -2.0, 0.8)

func dismount() -> void:
	var pl = world.player
	riding = false
	pl.model.position = Vector3.ZERO
	pl.cam_dist = minf(pl.cam_dist, 3.2)
	var at: Vector3 = pl.global_position
	pl.remove_child(horse); world.add_child(horse)
	horse.global_position = Vector3(at.x, world.h(at.x, at.z), at.z)
	horse.rotation.y = pl.model_yaw + PI
	free_pos = horse.global_position
	# Spieler steigt seitlich ab
	var side := Basis(Vector3.UP, pl.model_yaw) * Vector3(1.1, 0, 0)
	pl.global_position = at + side + Vector3(0, 0.3, 0)
	if ap: ap.play("Idle")

## Tempo-Faktor für den Spieler
func speed(sprint: bool) -> float:
	return 11.5 if sprint else 5.2

func animate(hs: float, model_yaw: float) -> void:
	if not riding or horse == null: return
	horse.rotation.y = model_yaw + PI
	# Reiter sitzt mittig im Sattel (Versatz in Blickrichtung des Pferdes)
	world.player.model.position = Vector3(0, SADDLE_H, 0) + Basis(Vector3.UP, model_yaw) * Vector3(0, 0, -0.28)
	if ap == null: return
	var a := "Idle" if hs < 0.3 else ("Walk" if hs < 6.5 else "Run")
	if ap.current_animation != a: ap.play(a, 0.25)
	ap.speed_scale = 1.0 if a == "Idle" else clampf(hs / (4.0 if a == "Walk" else 10.0), 0.6, 1.6)

func save_state() -> Dictionary:
	var p = world.player.global_position if riding else free_pos
	return {"out": [p.x, p.y, p.z] if p != null else [], "riding": riding}

func load_state(d: Dictionary) -> void:
	var o: Array = d.get("out", [])
	if o.size() == 3:
		_make(); world.add_child(horse)
		free_pos = Vector3(o[0], o[1], o[2]); horse.global_position = free_pos
		if bool(d.get("riding", false)): mount()
