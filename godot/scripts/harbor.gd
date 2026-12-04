extends Node3D
## Hafen (wie im Original): Bootssteg + Marktstand in der Nähe + Siedlungsstufe Dorf →
## etwa alle 5 Minuten legt ein Handelsschiff am Steg an (90 s). Es verkauft seltene Waren und kauft teurer an.

const GOODS := {"gbar": 30, "steel": 20, "spice": 9, "glass": 8, "cloth": 11, "leather": 13, "pulver": 5, "patr": 7, "saddle": 40}
var world
var ship: Node3D
var state := "away"       # away | come | moor | go
var t := 120.0
var jetty = null          # Bauteil-Dictionary
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var sail: MeshInstance3D

func setup(w) -> void:
	world = w
	ship = _make(); add_child(ship); ship.visible = false

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.8; return m

func _box(sz: Vector3, p: Vector3, m: Material, parent: Node3D) -> void:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = sz; bm.material = m; mi.mesh = bm; mi.position = p; parent.add_child(mi)

func _make() -> Node3D:
	var n := Node3D.new(); n.name = "Handelsschiff"
	var hull := _mat(Color(0.42, 0.26, 0.13)); var deck := _mat(Color(0.62, 0.45, 0.28)); var red := _mat(Color(0.6, 0.12, 0.1))
	_box(Vector3(3.2, 1.3, 9.0), Vector3(0, 0.2, 0), hull, n)
	_box(Vector3(2.9, 0.1, 8.6), Vector3(0, 0.88, 0), deck, n)
	_box(Vector3(2.2, 1.0, 2.0), Vector3(0, 1.4, 3.2), hull, n)                  # Achterkastell
	for sx in [-1, 1]: _box(Vector3(0.08, 0.22, 9.0), Vector3(1.62 * sx, 0.6, 0), red, n)   # Zierleisten
	var bow := MeshInstance3D.new(); var pm := PrismMesh.new(); pm.size = Vector3(3.2, 2.2, 1.3); pm.material = hull
	bow.mesh = pm; bow.rotation = Vector3(-PI / 2, 0, 0); bow.position = Vector3(0, 0.2, -5.1); n.add_child(bow)
	var mast := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.1; cm.bottom_radius = 0.14; cm.height = 8.0; cm.material = hull
	mast.mesh = cm; mast.position = Vector3(0, 4.8, -0.5); n.add_child(mast)
	sail = MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(4.2, 4.6)
	var sm := _mat(Color(0.95, 0.92, 0.82)); sm.cull_mode = BaseMaterial3D.CULL_DISABLED; q.material = sm
	sail.mesh = q; sail.position = Vector3(0, 5.2, -0.3); n.add_child(sail)
	_box(Vector3(0.1, 0.9, 1.4), Vector3(0, 8.4, -0.5), red, n)                  # Wimpel
	var l := OmniLight3D.new(); l.light_color = Color(1, 0.75, 0.45); l.light_energy = 1.2; l.omni_range = 7.0; l.position = Vector3(0, 2.4, 3.2); n.add_child(l)
	return n

func ok() -> Dictionary:
	var b: Vector3 = world.settlers.base()
	var j = null; var m = null
	for p in world.build.placed:
		if int(p["id"]) == 34 and (j == null or (p["pos"] as Vector3).distance_to(b) < (j["pos"] as Vector3).distance_to(b)): j = p
	if j:
		for p in world.build.placed:
			if int(p["id"]) == 9 and (p["pos"] as Vector3).distance_to(j["pos"]) < 60.0: m = p
	return {"j": j, "m": m, "ok": j != null and m != null and world.settlers.stage >= 2}

func _end(p: Dictionary) -> Vector3:
	return p["pos"] + Basis(Vector3.UP, float(p["rot"])) * Vector3(0, 0, -6.0)

func near_ship(pos: Vector3) -> bool:
	return state == "moor" and jetty != null and Vector2(pos.x - _end(jetty).x, pos.z - _end(jetty).z).length() < 4.5

func trade() -> void:
	var dummy := {"nm": "Kapitän des Handelsschiffs", "villager": ""}
	world.realm.trade_open(_Trader.new(dummy), GOODS, 1.3)

class _Trader:
	var nm := ""
	var villager := ""
	func _init(d: Dictionary) -> void: nm = d["nm"]; villager = d["villager"]

func _process(dt: float) -> void:
	t -= dt
	var o := ok()
	match state:
		"away":
			if t <= 0.0:
				t = 60.0
				if o["ok"]:
					jetty = o["j"]
					var rot: float = float(jetty["rot"])
					_to = _end(jetty) + Basis(Vector3.UP, rot) * Vector3(2.6, 0, -2.0)
					_from = _to + Basis(Vector3.UP, rot) * Vector3(0, 0, -40.0)
					_from.y = world.WATER_H - 0.3; _to.y = world.WATER_H - 0.3
					ship.global_position = _from; ship.rotation.y = rot + PI
					ship.visible = true; state = "come"; t = 14.0
					world.toast("Ein Handelsschiff nähert sich deinem Steg!")
		"come":
			var k := clampf(1.0 - t / 14.0, 0.0, 1.0)
			ship.global_position = _from.lerp(_to, 1.0 - pow(1.0 - k, 2.0))
			if t <= 0.0:
				state = "moor"; t = 90.0
				world.toast("Das Handelsschiff liegt am Steg – geh ans Ende und handle mit dem Kapitän (E).")
				world.sound.play("creak", ship.global_position)
		"moor":
			ship.global_position.y = world.WATER_H - 0.3 + sin(world.clock * 0.9) * 0.05
			if t <= 0.0: state = "go"; t = 12.0; world.toast("Das Handelsschiff legt ab.")
		"go":
			var k2 := clampf(1.0 - t / 12.0, 0.0, 1.0)
			ship.global_position = _to.lerp(_from, k2 * k2)
			if t <= 0.0: state = "away"; ship.visible = false; t = 120.0 if world.research.has("compass") else 240.0
	if sail: sail.scale.x = 1.0 + sin(world.clock * 1.3) * 0.04

## Zeile für das Siedlungsmenü
func line() -> String:
	var o := ok()
	if o["ok"]: return "Hafen: ein Handelsschiff kommt etwa alle 5 Minuten" + (" · liegt gerade am Steg!" if state == "moor" else "")
	var miss := []
	if world.settlers.stage < 2: miss.append("Stufe Dorf")
	if o["j"] == null: miss.append("Bootssteg")
	if o["m"] == null: miss.append("Marktstand in der Nähe des Stegs")
	return "Zum Hafen fehlt: " + ", ".join(miss)
