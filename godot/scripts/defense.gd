extends Node3D
## Verteidigung der Siedlung (Original-Bauteile mit Wirkung):
##  29 Spießfalle   – verletzt Feinde, die darüberlaufen
##  51 Elektrozaun  – mit Strom (Generator/Solar in 22 m) schlägt er Feinde zurück
##   4 Wachturm     – ist eine Wache in der Siedlung, schießt sie von oben Pfeile
##  49 Kanone       – feuert alle 5 s auf Feinde bis 32 m (Flächenschaden)
##  52 Radar        – zeigt Feinde bis 140 m auf der Karte und warnt vor Angriffen
##  50 Pumpenhaus   – Felder in 25 m wachsen schneller (in build.grow_time)

var world
var _t := 0.0
var cd := {}             # Bauteil-Schlüssel → Abklingzeit
var radar_marks: Array = []
var _radar_warned := false

func setup(w) -> void:
	world = w

func _key(p: Dictionary) -> String: return "%d_%d_%d" % [int(p["id"]), int(p["pos"].x * 10), int(p["pos"].z * 10)]

func _guards() -> int:
	var n := 0
	for s in world.settlers.settlers():
		if s.job == 5: n += 1
	return n

func has_radar() -> bool:   # Radar arbeitet nur mit Strom
	for p in world.build.placed:
		if int(p["id"]) == 52 and world.build._powered(p): return true
	return false

func pump_near(pos: Vector3) -> bool:
	for p in world.build.placed:
		if int(p["id"]) == 50 and (p["pos"] as Vector3).distance_to(pos) < 25.0 and world.build._powered(p): return true
	return false

func _process(dt: float) -> void:
	for k in cd.keys(): cd[k] = float(cd[k]) - dt
	_t += dt
	if _t < 0.25: return
	_t = 0.0
	var hostile: Array = world.creatures.list.filter(func(c): return c.alive() and c.spec.get("ai", "") == "hostile" and not world.creatures._kam(c))
	radar_marks.clear()
	if has_radar():
		var base: Vector3 = world.settlers.base()
		var near := false
		for c in hostile:
			if c.position.distance_to(base) < 120.0:
				radar_marks.append(c.position)
				if c.position.distance_to(base) < 90.0 and c.fortress < 0: near = true
		if near and not _radar_warned:
			_radar_warned = true
			world.toast("Radar: Feinde nähern sich der Siedlung!")
			world.sound.ui("error")
		elif not near: _radar_warned = false
	if hostile.is_empty(): return
	var guards := _guards()
	for p in world.build.placed:
		var id := int(p["id"])
		if not (id in [29, 51, 4, 49]): continue
		var k := _key(p)
		if float(cd.get(k, 0.0)) > 0.0: continue
		var pos: Vector3 = p["pos"]
		match id:
			29:
				for c in hostile:
					if c.position.distance_to(pos) < 1.3:
						c.take_damage(7.0, p["node"]); cd[k] = 1.0
			51:
				if not world.build._powered(p): continue
				var ax := Vector3(1, 0, 0).rotated(Vector3.UP, float(p["rot"]))
				for c in hostile:
					var d: Vector3 = c.position - pos; d.y = 0
					var along := d.dot(ax)
					if absf(along) < 2.2 and (d - ax * along).length() < 1.4:
						c.take_damage(14.0, p["node"]); cd[k] = 1.2
						world.sound.play("zap", c.position + Vector3(0, 1, 0), -2.0)
						world.fx_hit(c.position + Vector3(0, 1.0, 0), Color(0.55, 0.8, 1.0))
			4:
				continue   # Web towG: eine Wache steigt selbst hinauf und schießt (settler._post)
				var top := pos + Vector3(0, 5.2, 0)
				var ar: bool = world.research.has("arch")   # Forschung Bogenschützen: weiter und schneller
				var c = _nearest(hostile, pos, 36.0 if ar else 26.0)
				if c:
					_arrow(top, c, 12.0); cd[k] = 2.6 / minf(2.0, float(guards)) * (0.7 if ar else 1.0)
			49:
				var c = _nearest(hostile, pos, 32.0)
				if c:
					cd[k] = 5.0
					var muzzle := pos + Vector3(0, 1.1, 0)
					world.sound.play("cannon", muzzle, 4.0)
					world.fx_smoke(muzzle)
					var at: Vector3 = c.position
					get_tree().create_timer(0.35).timeout.connect(func():
						world.fx_smoke(at + Vector3(0, 0.3, 0))
						for o in world.creatures.list:
							if o.alive() and o.spec.get("ai", "") == "hostile" and o.position.distance_to(at) < 3.5:
								o.take_damage(55.0, p["node"]))

func _nearest(arr: Array, pos: Vector3, r: float) -> Variant:
	var best = null; var bd := r
	for c in arr:
		var d: float = c.position.distance_to(pos)
		if d < bd: bd = d; best = c
	return best

## Pfeil vom Wachturm: fliegt sichtbar zum Ziel und trifft
func _arrow(from: Vector3, c, dmg: float, by = null) -> void:
	var a := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.012; cm.bottom_radius = 0.012; cm.height = 0.75
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.55, 0.4, 0.25); cm.material = m
	a.mesh = cm; add_child(a); a.global_position = from
	var to: Vector3 = c.position + Vector3(0, float(c.spec.get("height", 1.6)) * 0.6, 0)
	a.look_at(to, Vector3.UP); a.rotate_object_local(Vector3.RIGHT, PI / 2)
	world.sound.play("cloth", from, -6.0, 1.6)
	var tw := create_tween(); tw.tween_property(a, "global_position", to, from.distance_to(to) / 35.0)
	tw.tween_callback(func():
		if is_instance_valid(c) and c.alive():
			c.take_damage(dmg, a)
			if not c.alive() and is_instance_valid(by): by.add_xp(4)   # Web wXP: Wache steigt im Rang
		a.queue_free())
