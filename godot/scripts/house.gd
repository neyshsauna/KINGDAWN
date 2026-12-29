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
static var _snow_immer: ShaderMaterial
static func snow_roofs(tree: SceneTree, on: bool) -> void:
	_winter = on
	if _snow == null: _snow = ShaderMaterial.new(); _snow.shader = load("res://shaders/snowcap.gdshader")
	if _snow_immer == null:   # Schneeland: das ganze Jahr verschneit
		_snow_immer = ShaderMaterial.new(); var sh := Shader.new(); sh.code = _snow.shader.code.replace("global uniform float season_snow;", "const float season_snow = 1.0;"); _snow_immer.shader = sh
	for hn in tree.get_nodes_in_group("dach"):
		var bk := Biome.bei((hn as Node3D).global_position); var an := bk == Biome.SCHNEE or (on and bk == Biome.GRAS); var ds := _snow_immer if bk == Biome.SCHNEE else _snow
		var top: float = (hn.get_meta("half") as Vector3).y - 1.8
		for g in (hn as Node).find_children("*", "GeometryInstance3D", true, false):
			if g is GPUParticles3D or g is CPUParticles3D: continue
			(g as GeometryInstance3D).material_overlay = ds if an else null
			if an: (g as GeometryInstance3D).set_instance_shader_parameter("min_h", top)
		var ic: Node = (hn as Node).get_node_or_null("Eiszapfen")
		if an and ic == null and "w" in hn:
			var icn := _icicles(hn)
			if icn: (hn as Node).add_child(icn)
		elif not an and ic: ic.queue_free()

static var _winter := false   # letzter Stand aus snow_roofs (Shader-Werte sind nur im Editor lesbar)
static func snow_roofs_one(hn: Node3D) -> void:
	var bk := Biome.bei(hn.global_position); var on := bk == Biome.SCHNEE or (_winter and bk == Biome.GRAS)
	var top: float = (hn.get_meta("half") as Vector3).y - 1.8
	for g in hn.find_children("*", "GeometryInstance3D", true, false):
		if g is GPUParticles3D or g is CPUParticles3D: continue
		(g as GeometryInstance3D).material_overlay = (_snow_immer if bk == Biome.SCHNEE else _snow) if on else null
		if on: (g as GeometryInstance3D).set_instance_shader_parameter("min_h", top)

## Eiszapfen an beiden Traufen (Dach fällt zu den Langseiten ±X ab): eine MultiMesh je Haus, nur aus der Nähe
static var _ice_mesh: CylinderMesh
static func _icicles(hn) -> MultiMeshInstance3D:
	if _ice_mesh == null:
		_ice_mesh = CylinderMesh.new(); _ice_mesh.top_radius = 0.045; _ice_mesh.bottom_radius = 0.0; _ice_mesh.height = 1.0; _ice_mesh.radial_segments = 5; _ice_mesh.rings = 1
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.86, 0.93, 1.0, 0.93); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.08; m.metallic_specular = 0.9; m.rim_enabled = true; m.rim = 0.4; _ice_mesh.material = m
	if Volk.flach(Volk.von(hn)): return null
	# Traufe aus dem echten Dach ablesen: Ziegel-Mesh, äußerste Kante unten (Flachdach/ohne Ziegel: keine Eiszapfen)
	var rb := AABB(); var found := false
	for mi in (hn as Node).find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		for i in m3.mesh.get_surface_count():
			var sm := m3.get_active_material(i) as StandardMaterial3D
			if sm and sm.albedo_texture and ("RoundTiles" in sm.albedo_texture.resource_path or "roof" in sm.albedo_texture.resource_path or "thatch" in sm.albedo_texture.resource_path):
				var bb := _rel(m3, hn) * m3.mesh.get_aabb(); rb = bb if not found else rb.merge(bb); found = true
	if not found: return null
	var hw: float = maxf(absf(rb.position.x), absf(rb.end.x)) - 0.08; var hd: float = minf(absf(rb.position.z), absf(rb.end.z)) - 0.1; var y: float = rb.position.y + 0.05
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _ice_mesh
	var per := int(hd * 2.0 / 0.22); mm.instance_count = per * 2
	var rng := RandomNumberGenerator.new(); rng.seed = int(hn.w * 31 + hn.d * 7 + hn.floors)
	for sd in 2:
		for i in per:
			var L := rng.randf_range(0.12, 0.55) * (0.4 if rng.randf() < 0.3 else 1.0)
			var t := Transform3D(Basis().scaled(Vector3(1, L, 1)), Vector3((hw if sd == 0 else -hw), y - L * 0.5, -hd + (i + rng.randf_range(0.2, 0.8)) * 0.22))
			mm.set_instance_transform(sd * per + i, t)
	var mi := MultiMeshInstance3D.new(); mi.name = "Eiszapfen"; mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 45.0
	return mi

static func make(w_: int, d_: int, style_: String, kind := "", fl := 0) -> Node3D:
	var h := Node3D.new()
	h.set_script(load("res://scripts/house.gd"))
	h.w = w_; h.d = d_; h.style = style_; h.floors = fl
	eigen_build = kind == "eigen"
	h.build(kind)
	return h

func build(kind: String) -> void:
	var stone := StandardMaterial3D.new(); stone.albedo_texture = load("res://assets/village/T_RockTrim_BaseColor.png")
	stone.normal_enabled = true; stone.normal_texture = load("res://assets/village/T_RockTrim_Normal.png")
	stone.uv1_triplanar = true; stone.uv1_scale = Vector3(0.5, 0.5, 0.5); stone.roughness = 0.9
	var vx := Models.vox and style != "fabrik"   # Würfelstil: Außenhülle kommt aus vox_house.gd (in _vary, mit Standort-Zufall)
	var floor_k := "Floor_WoodDark" if style == "plaster" else "Floor_UnevenBrick"
	if not vx:
		var base := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(w + 0.5, 3.6, d + 0.5)   # tief genug für Hanglagen
		bm.material = stone; base.mesh = bm; base.position = Vector3(0, -1.12, 0); add_child(base)
		base.position.y = -1.815   # Sockel-Oberkante (bisher +3 cm) unter die Dielen, sonst scheint Stein durch den Holzboden
		for ix in w / 2:
			for iz in d / 2:
				_put(floor_k, Vector3(-w / 2.0 + 1 + ix * 2, 0.02, -d / 2.0 + 1 + iz * 2), 0)
	var wall := "Wall_Plaster_" if style == "plaster" else "Wall_UnevenBrick_"
	var corner := "Corner_Exterior_Wood" if style == "plaster" else "Corner_Exterior_Brick"
	# Seiten: [Mitte der Seite, Drehung, Länge]
	var sides := [[Vector3(0, 0, d / 2.0), 0.0, w], [Vector3(0, 0, -d / 2.0), 180.0, w], [Vector3(-w / 2.0, 0, 0), -90.0, d], [Vector3(w / 2.0, 0, 0), 90.0, d]]
	for lv in floors + 1:
		var y0 := lv * WALL_H
		if not vx:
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
						if style != "fabrik": _put("WindowShutters_Wide_Flat_Open", c + along * off, ry)   # Fabrik: Stahlfenster ohne Läden
						var gq := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(1.02, 1.26); gq.mesh = qm
						gq.material_override = glow(); gq.position = c + along * off + Basis(Vector3.UP, deg_to_rad(ry)) * Vector3(0, 1.73, -0.12)
						gq.rotation_degrees.y = ry; gq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(gq)
			for x in [-w / 2.0, w / 2.0]:
				for z in [-d / 2.0, d / 2.0]:
					_put(corner, Vector3(x, y0, z), 0)
		if lv > 0: _upper_floor(y0, floor_k)
	var top := (floors + 1) * WALL_H
	if not vx:
		var roof := "Roof_RoundTiles_%dx%d" % [w, d]
		if style == "fabrik": _shed_roof(top, stone)   # Werke der Industriezeit: Flachdach mit Sheds statt Ziegeldach
		elif ResourceLoader.exists(V % roof): _put(roof, Vector3(0, top, 0), 0)
		else:   # lange Halle: mehrere quadratische Dachstücke hintereinander
			for i in d / w: _put("Roof_RoundTiles_%dx%d" % [w, w], Vector3(0, top, -d / 2.0 + w * (i + 0.5)), 0)
		if style != "fabrik":
			var gable := "Roof_Front_Brick%d" % w
			_put(gable, Vector3(0, top, d / 2.0), 0)
			_put(gable, Vector3(0, top, -d / 2.0), 180)
			_put("Prop_Chimney", Vector3(w / 2.0 - 0.9, top - 0.4, -d / 2.0 + 0.9), 0)
		var door := _put("Door_1_Flat", Vector3(-w / 2.0 + 0.36, 0, d / 2.0), -100)
		door.scale = Vector3(1.14, 1, 1)
	_collision()
	add_to_group("dach"); set_meta("half", Vector3(w / 2.0, (floors + 1) * WALL_H + 1.5, d / 2.0))
	_interior(kind)
	_split_inside()
	load("res://scripts/merge.gd").merge(self)
	if Models.vox:
		for c in get_children():
			if c.has_meta("aussen"): load("res://scripts/merge.gd").merge(c)
	if style == "fabrik": _redbrick()

## Obergeschoss: Bodenplatten mit Treppenloch (rechte Wand, hinten), Holzbalken an der Fuge, Treppe vom Geschoss darunter
const STAIR_W := 1.0
func _upper_floor(y0: float, floor_k: String) -> void:
	var sx := w / 2.0 - 0.2 - STAIR_W * 0.5          # Treppe an der rechten Wand
	var run := minf(WALL_H * 1.25, d - 0.75)          # Lauflänge (4-m-Haus: steiler)
	var z0 := -d / 2.0 + 0.35                         # oberes Ende hinten
	var plank := StandardMaterial3D.new(); plank.albedo_texture = load("res://assets/village/T_FloorPlanks_BaseColor.png"); plank.uv1_triplanar = true; plank.uv1_scale = Vector3(0.45, 0.9, 0.9)   # nur das Dielenband des Holz-Atlas (vorher hell gestreift)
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
		var ri := MeshInstance3D.new(); var rmh := BoxMesh.new(); rmh.size = Vector3(STAIR_W, WALL_H / n, 0.04); rmh.material = plank; ri.mesh = rmh   # Setzstufe: keine Lücken
		ri.position = Vector3(sx, y0 - WALL_H + (k + 0.5) * WALL_H / n, z0 + run - k * run / n - 0.02); add_child(ri)
	var hyp0 := sqrt(run * run + WALL_H * WALL_H)
	for ox in [-STAIR_W * 0.5 - 0.04, STAIR_W * 0.5 + 0.04]:   # Wangen links/rechts tragen die Stufen
		var wg := MeshInstance3D.new(); var wb := BoxMesh.new(); wb.size = Vector3(0.08, 0.32, hyp0); wb.material = plank; wg.mesh = wb
		var wa := Vector3(sx + ox, y0 - WALL_H, z0 + run); var wz := Vector3(sx + ox, y0, z0)
		wg.transform = Transform3D(Basis(), (wa + wz) * 0.5 - Vector3(0, 0.12, 0)).looking_at(wz - Vector3(0, 0.12, 0), Vector3.UP); add_child(wg)
	var rs := CollisionShape3D.new(); var rb := BoxShape3D.new(); rb.size = Vector3(STAIR_W, 0.2, sqrt(run * run + WALL_H * WALL_H)); rs.shape = rb
	var a := Vector3(sx, y0 - WALL_H, z0 + run); var b := Vector3(sx, y0, z0)
	rs.transform = Transform3D(Basis(), (a + b) * 0.5 - Vector3(0, 0.1, 0)).looking_at(b - Vector3(0, 0.1, 0), Vector3.UP)
	sb.add_child(rs)
	# Geländer am Loch
	var rail := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(0.08, 0.9, run - 0.6); rm.material = plank; rail.mesh = rm
	rail.position = Vector3(sx - STAIR_W * 0.5 - 0.05, y0 + 0.45, z0 + (run + 0.6) * 0.5); add_child(rail)
	var rc := CollisionShape3D.new(); var rcb := BoxShape3D.new(); rcb.size = rm.size; rc.shape = rcb; rc.position = rail.position; sb.add_child(rc)
	# Betten oben (Schlafplätze) – nicht im Eigenheim: dort wohnt nur der Spieler, oben sind Stellplätze
	if eigen_build: return
	var bed: Node3D = load("res://scripts/pieces.gd").fit("res://assets/furniture/Bed.glb", 1.1, 2.1)
	bed.position = Vector3(-w / 2.0 + 0.8, y0 + 0.08, -d / 2.0 + 1.3); add_child(bed); solid(bed); _nutz("bett", bed.position)
	if w >= 6 or d >= 6:
		var b2: Node3D = load("res://scripts/pieces.gd").fit("res://assets/furniture/Bed.glb", 1.1, 2.1)
		b2.position = Vector3(-w / 2.0 + 0.8, y0 + 0.08, d / 2.0 - 1.4); add_child(b2); solid(b2)
	if not Models.vox: return
	# Schlafkammer einrichten: Treppenloch, Austritt hinten und der Gang in der Mitte bleiben frei
	var W := w / 2.0 - 0.375; var Z := d / 2.0 - 0.375; var y := y0 + 0.08; var f := _v2_n % 4
	_prop("Bild", Vector3(-W + 0.08, y + 1.55, -Z + 0.7), 90); _prop("Vorhang", Vector3(w / 2.0 - 1.0, y + 0.88, Z - 0.02), 180, f)
	_prop("Chest_Wood", Vector3(-W + 0.38, y, -0.05 if d >= 6 else Z - 0.6), 90)
	if d >= 6:   # im 4-m-Haus reicht das Treppenloch bis vorn
		_prop("Tisch_Klein", Vector3(W - 0.55, y, Z - 0.5)); _prop("Stool", Vector3(W - 1.3, y, Z - 0.5)); _prop("CandleStick", Vector3(W - 0.4, y + 0.8125, Z - 0.4)); _prop("Book_Stack_1", Vector3(W - 0.75, y + 0.8125, Z - 0.5))
	if w >= 6:
		_prop("Cabinet", Vector3(-0.45, y, -Z + 0.3)); _prop("Teppich", Vector3(-0.5, y, 0.5), 90, f); _prop("Kleiderhaken", Vector3(0.0, y + 1.75, Z - 0.05), 180)

## Höchster Boden unter dem gedrehten Grundriss und vor der Tür: darauf steht der Fußboden, sonst ragt Gelände ins Haus
static func ground_top(world, gp: Vector3, rot: float, wd: float, dd: float) -> float:
	var top := -1e9
	for ix in 5:
		for iz in 5:
			var q := Vector3((ix / 4.0 - 0.5) * (wd + 0.4), 0, (iz / 4.0 - 0.5) * (dd + 0.4)).rotated(Vector3.UP, rot)
			top = maxf(top, world.h(gp.x + q.x, gp.z + q.z))
	for z in [1.0, 1.8]:
		var q := Vector3(-wd * 0.5 + 1.3, 0, dd * 0.5 + z).rotated(Vector3.UP, rot)
		top = maxf(top, world.h(gp.x + q.x, gp.z + q.z))
	return top

## Steinrampe vor der Tür, wenn der Boden tiefer liegt (drop = Höhenunterschied in m)
func add_ramp(drop: float) -> void:
	# Steinstufen vor der Tür (statt einer langen Rampe); begehbar bleibt eine unsichtbare Schräge
	drop = maxf(drop, 0.05)
	var dc := -w / 2.0 + 1.0
	if Models.vox:   # Würfelstufen (0,25 m) statt glatter Steinblöcke
		var v := {}; var nst := maxi(1, int(ceil(drop / 0.25)))
		for k in nst:
			for i in range(-3, 3):
				for y in range(-nst - 2, -k):
					v[Vector3i(i, y, k)] = Color(0.6, 0.58, 0.54).darkened(0.1 if (i + y + k) % 3 == 0 else 0.0)
		var vm := MeshInstance3D.new(); vm.mesh = Vox.mesh_from(v, 0.25, Vox.mat())
		vm.position = Vector3(dc, 0.0, d / 2.0 + 0.125)
		add_child(vm)
		var sb0 := StaticBody3D.new(); add_child(sb0)
		var L0 := 0.25 * nst + 0.1; var ang0 := atan2(drop, L0)
		var cs0 := CollisionShape3D.new(); var bs0 := BoxShape3D.new(); bs0.size = Vector3(1.5, 0.3, sqrt(L0 * L0 + drop * drop)); cs0.shape = bs0
		cs0.position = Vector3(dc, -drop * 0.5 - 0.17, d / 2.0 + 0.125 + L0 * 0.5); cs0.rotation.x = ang0; sb0.add_child(cs0)
		return
	var stone := StandardMaterial3D.new(); stone.albedo_texture = load("res://assets/village/T_RockTrim_BaseColor.png")
	stone.uv1_triplanar = true; stone.uv1_scale = Vector3(0.9, 0.9, 0.9); stone.roughness = 0.95; stone.albedo_color = Color(0.82, 0.79, 0.74)
	var n := clampi(int(ceil(drop / 0.2)), 1, 8)
	var sd := 0.34
	for k in n:
		var top := -drop * float(k) / float(n) - 0.02
		var hh := top + drop + 0.25
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1.5 - k * 0.04, hh, sd + 0.02); bm.material = stone; mi.mesh = bm
		mi.position = Vector3(dc, top - hh * 0.5, d / 2.0 + 0.05 + sd * (k + 0.5)); add_child(mi)
	var L := sd * n + 0.1
	var ang := atan2(drop, L); var len := sqrt(L * L + drop * drop)
	var c := Vector3(dc, -drop * 0.5 - 0.17, d / 2.0 + 0.05 + L * 0.5)
	var sb := StaticBody3D.new(); add_child(sb)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(1.5, 0.3, len); cs.shape = bs
	cs.position = c; cs.rotation.x = ang; sb.add_child(cs)

## Benutzbare Möbel merken (haus.gd): die Netze werden später zusammengefasst, deshalb nur Art und Platz
const NUTZ := {"Bed": "bett", "Bed_Twin1": "bett", "Chest_Wood": "truhe", "Cabinet": "truhe", "Herd": "herd"}
func _nutz(art: String, p: Vector3) -> void: set_meta("nutz", get_meta("nutz", []) + [[art, p]])

func _put(n: String, p: Vector3, ry: float) -> Node3D:
	var s: Node3D = (load(V % n) as PackedScene).instantiate()
	s.position = p; s.rotation_degrees.y = ry
	add_child(s)
	return s

const SOLID := ["Table_Large", "Table_Small", "Bookcase_2", "Cabinet", "Workbench", "Chest_Wood", "Barrel", "Barrel_Apples", "Nightstand_Shelf", "Bench", "Dummy", "Herd", "Bed", "Bed_Twin1", "Tisch_Klein", "Theke", "Fassregal", "Esse", "Waffenstaender", "Lagerregal", "Webstuhl", "Stoffregal", "Bottich", "Haeuterahmen", "Stool"]
func _prop(n: String, p: Vector3, ry := 0.0, art := 0) -> Node3D:
	var s: Node3D = Moebel.knoten(n, true, art) if Moebel.hat(n) else (load(P % n) as PackedScene).instantiate()
	s.position = p; s.rotation_degrees.y = ry
	add_child(s)
	if n in SOLID: solid(s)
	if NUTZ.has(n): _nutz(NUTZ[n], p)
	return s

func _draussen(n: String, p: Vector3, ry := 0.0) -> Node3D:   # Möbel vor dem Haus: Tageslicht statt Innenlicht
	if not Moebel.hat(n): return _prop(n, p, ry)
	var s := Moebel.knoten(n, false); s.position = p; s.rotation_degrees.y = ry; add_child(s); solid(s)
	return s

## Möbel-Kollision: Kiste um das Möbelstück, eigene Ebene 2 (Spieler stößt an, die Kamera nicht)
func solid(s: Node3D) -> void:
	var bb := AABB(); var first := true
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		var b := _rel(m3, s) * m3.mesh.get_aabb()
		bb = b if first else bb.merge(b); first = false
	if first or bb.size.y < 0.25: return
	var sb := StaticBody3D.new(); sb.collision_layer = 2; sb.collision_mask = 0
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = bb.size * Vector3(0.9, 1.0, 0.9); cs.shape = bx; cs.position = bb.get_center()
	sb.add_child(cs); s.add_child(sb)

static func _rel(n: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D(); var c: Node = n
	while c != null and c != root:
		if c is Node3D: t = (c as Node3D).transform * t
		c = c.get_parent()
	return t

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
static var eigen_build := false
static var eigen_lv := 1          # Eigenheim: Stufe (1–8), vor make() setzen
static var eigen_used: Array = []  # Eigenheim: belegte Stellplätze [x, z, rot, id] (lokal)
static var _v2_n := 0

func _interior(kind: String) -> void:
	var hw := w / 2.0 - 0.6; var hd := d / 2.0 - 0.6
	if kind == "eigen": return _eigen()
	if V2 and kind == "wohnen" and floors == 0: return _wohnen_v2()
	if Models.vox and style != "fabrik" and kind in ["wohnen", "taverne", "schmiede", "lager", "werkstatt", "weberei", "gerberei", "schneiderei"]: return _werkraum(kind)
	if kind == "thronsaal": return _throne_room(hw, hd)
	if kind == "museum": return _museum(hw, hd)
	_cozy(hw, hd, kind)
	for lv in floors + 1: _licht(Vector3(0.2, lv * WALL_H + 2.1, 0))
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
				bed.position = Vector3(hw - 0.2, 0, -hd + 0.6); add_child(bed); solid(bed); _nutz("bett", bed.position)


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
	var f1 := _v2_n % 4; var f2 := (_v2_n * 3 + 1) % 4   # Stofffarben
	_v2_n += 1
	var W := w / 2.0 - 0.375; var Z := d / 2.0 - 0.375; var small := d < 6; var gross := w > 4   # Innenmaße (halb)
	_prop("Herd", Vector3(W - 0.66, 0, -Z + 0.4)); _licht(Vector3(0.1, 2.0, -0.2))
	# Schlafecke hinten links
	_prop("Bed", Vector3(-W + 0.6, 0, -Z + 1.1), 0, f1); _prop("Bild", Vector3(-W + 0.08, 1.55, -Z + 0.7), 90)
	if not small:
		_prop("Nightstand_Shelf", Vector3(-W + 1.5, 0, -Z + 0.28)); _prop("Candle_1", Vector3(-W + 1.5, 0.63, -Z + 0.28))
	if gross:   # zweites Bett und Schrank
		_prop("Bed_Twin1", Vector3(-W + 2.42, 0, -Z + 1.1), 0, f2); _prop("Cabinet", Vector3(-W + 0.3, 0, 1.0), 90); _prop("Chandelier", Vector3(0.6, 2.95, 0.5))
	# Essplatz am rechten Fenster
	var tc: Vector3; var y := 0.8125
	if small:
		tc = Vector3(W - 0.5, 0, 0.62); _prop("Tisch_Klein", tc); _prop("Stool", tc + Vector3(-0.72, 0, 0.1)); _prop("Stool", tc + Vector3(0, 0, 0.62))
		_prop("Table_Plate", tc + Vector3(-0.2, y, -0.1)); _prop("Mug", tc + Vector3(0.1, y, 0.2)); _prop("CandleStick", tc + Vector3(0.2, y, -0.2))
	else:
		tc = Vector3(W - (0.62 if not gross else 1.35), 0, 0.55); _prop("Table_Large", tc, 90)
		_prop("Bench", tc + Vector3(-0.72, 0, 0), 90); _prop("Chair_1", tc + Vector3(0, 0, 1.15), 180, f2)
		if gross: _prop("Bench", tc + Vector3(0.72, 0, 0), 90); _prop("Chair_1", tc + Vector3(0, 0, -1.15), 0, f2)
		for e in [["Table_Plate", -0.2, -0.45], ["Table_Plate", -0.2, 0.35], ["Mug", 0.12, -0.3], ["Mug", 0.12, 0.45], ["CandleStick", 0.05, 0.02]]: _prop(e[0], tc + Vector3(e[1], y, e[2]))
	_prop("Teppich" if v != 0 else "Fell", Vector3(-0.35 if not gross else -0.6, 0, 0.35 if not small else 0.75), 90, f1)
	# Wände: Geschirr, Kräuter, Vorhänge, Haken an der Tür
	_prop("Geschirr", Vector3(0.05 if not gross else 0.6, 1.5, -Z + 0.2) if not small else Vector3(-W + 0.2, 1.5, -0.05), 0 if not small else 90)
	_prop("Kraeuter", Vector3(W - 0.75, 2.72, -Z + 1.35))
	var fz := 0.0 if not small else 1.0   # Mitte der Seitenfenster
	for e in [[Vector3(W - 0.02, 0.88, fz), -90], [Vector3(-W + 0.02, 0.88, fz), 90], [Vector3(w / 2.0 - 1.0, 0.88, Z - 0.02), 180]]: _prop("Vorhang", e[0], e[1], f2)
	_prop("Pflanze", Vector3(w / 2.0 - 1.0 + 0.3, 1.02, Z - 0.1), 0, f1)
	_prop("Kleiderhaken", Vector3(0.02, 1.75, Z - 0.05), 180) if gross else _prop("Lantern_Wall", Vector3(0.0, 1.9, Z - 0.12), 180)
	# Je Haus ein anderer Bewohner
	var links := Vector3(-W + 0.38, 0, 0.45 if not small else 0.85); var vorn := Vector3(W - 0.5, 0, Z - 0.45)
	match v:
		0:   # Bauer: Vorräte
			if not small: _prop("Chest_Wood", links if not gross else Vector3(-W + 0.38, 0, 0.0 - 0.35), 90)
			if not small: _prop("Barrel_Apples", vorn); _prop("FarmCrate_Carrot", vorn + Vector3(-0.85, 0, 0.1)); _prop("Bag", vorn + Vector3(0.05, 0, -0.8) if gross else vorn + Vector3(-0.85, 0.45, 0.1))
		1:   # Handwerker: Werkbank unter dem linken Fenster
			if not small: _prop("Workbench", Vector3(-W + 0.42, 0, 0.35) if not gross else Vector3(W - 1.0, 0, Z - 0.42), 90 if not gross else 180); _prop("Crate_Wooden", vorn if not gross else Vector3(-0.2, 0, Z - 0.5), 8)
			_prop("Peg_Rack", Vector3(-W + 0.12, 1.75, -0.4 if small else 1.75), 90)
		2:   # Gelehrter: Bücher
			if not small: _prop("Bookcase_2", Vector3(-W + 0.22, 0, 1.25) if not gross else Vector3(W - 0.22, 0, Z - 0.9), 90 if not gross else -90); _prop("Chest_Wood", vorn + Vector3(-0.1 if not gross else -1.2, 0, 0.05), 180)
			_prop("Book_Stack_1", tc + Vector3(0.15, y, -0.6 if not small else -0.05)); _prop("Scroll_1", tc + Vector3(-0.1, y, 0.7 if not small else 0.3), 30)
	if not small: _prop("Holzstapel", Vector3(W - 1.62, 0, -Z + 0.45), 90) if gross else null
	# außen: Trittstein vor der Tür; Bank und Fass stehen nebeneinander, Brennholz an der rechten Wand
	var bn := Moebel.knoten("Bench", false); bn.position = Vector3(w / 2.0 - 1.05, 0, d / 2.0 + 0.5); add_child(bn); solid(bn)
	var br := Moebel.knoten("Barrel", false); br.position = Vector3(w / 2.0 + 0.62, 0, d / 2.0 - 0.7); add_child(br); solid(br)
	var holz := Moebel.knoten("Holzstapel", false); holz.name = "Holz"; holz.position = Vector3(w / 2.0 + 0.65, 0, -d / 2.0 + 1.4); add_child(holz)
	for a in [bn, br, holz]:   # steht draußen auf dem Gelände: realm._house_fx / settle_aussen sucht einen ebenen Fleck
		a.set_meta("aussen", true); a.set_meta("nomerge", Models.vox)

## Arbeitsgebäude und mehrstöckige Wohnhäuser (Treppe an der rechten Wand): Möbel an den Wänden, Laufweg von der Tür frei
func _werkraum(kind: String) -> void:
	var W := w / 2.0 - 0.375; var Z := d / 2.0 - 0.375; var small := d < 6; var gross := w > 4; var y := 0.8125
	for lv in floors + 1: _licht(Vector3(0.1, lv * WALL_H + 2.0, -0.2))
	_prop("Lantern_Wall", Vector3(0.0, 1.9, Z - 0.12), 180)
	var hr := Vector3(W, 0, -Z); var hl := Vector3(-W, 0, -Z); var vr := Vector3(W, 0, Z)   # Ecken: hinten rechts/links, vorn rechts
	match kind:
		"wohnen":
			_prop("Herd", hl + Vector3(0.66, 0, 0.4)); _prop("Geschirr", hl + Vector3(1.95, 1.5, 0.2) if gross else Vector3(-W + 0.2, 1.5, 1.6 if not small else 0.9), 0 if gross else 90)
			var tc := Vector3(-W + (0.55 if not gross else 1.6), 0, 0.2 if not small else -0.05)
			_prop("Table_Large" if not small else "Tisch_Klein", tc, 90); _prop("Mug", tc + Vector3(0.1, y, 0.2)); _prop("Table_Plate", tc + Vector3(-0.1, y, -0.15)); _prop("CandleStick", tc + Vector3(0.12, y, -0.02))
			if not small: _prop("Bench", tc + Vector3(0.7, 0, 0), 90)
			if gross: _prop("Bench", tc + Vector3(-0.72, 0, 0), 90); _prop("Bookcase_2", Vector3(-W + 0.22, 0, Z - 1.75), 90); _prop("Cabinet", hl + Vector3(2.75, 0, 0.3))
			_prop("Vorhang", Vector3(-W + 0.02, 0.88, 0.0 if not small else 1.0), 90, _v2_n % 4); _v2_n += 1
		"taverne":
			_prop("Herd", hr + Vector3(-0.66, 0, 0.4)); _prop("Fassregal", hl + Vector3(0.95, 0, 0.4)); _prop("Shelf_Small_Bottles", hl + Vector3(2.4 if gross else 0.95, 1.55, 0.2))
			_prop("Theke", hl + Vector3(1.05, 0, 1.75))
			if gross:
				var t1 := vr + Vector3(-1.0, 0, -2.45); _prop("Table_Large", t1, 90); _prop("Bench", t1 + Vector3(-0.72, 0, 0), 90); _prop("Stool", t1 + Vector3(0.68, 0, -0.35)); _prop("Stool", t1 + Vector3(0.68, 0, 0.4))
				for e in [["Mug", 0.1, -0.5], ["Mug", -0.2, 0.3], ["Table_Plate", 0.1, 0.45], ["CandleStick_Triple", 0.0, 0.0]]: _prop(e[0], t1 + Vector3(e[1], y, e[2]))
				var t2 := vr + Vector3(-1.05, 0, -0.62); _prop("Tisch_Klein", t2); _prop("Stool", t2 + Vector3(-0.72, 0, 0)); _prop("Stool", t2 + Vector3(0.72, 0, 0)); _prop("Mug", t2 + Vector3(0.15, y, 0.1)); _prop("CandleStick", t2 + Vector3(-0.15, y, -0.1))
				_prop("Chandelier", Vector3(0.4, 2.95, 0.3))
			else: _prop("Tisch_Klein", vr + Vector3(-0.5, 0, -0.9)); _prop("Stool", vr + Vector3(-1.2, 0, -0.9)); _prop("Mug", vr + Vector3(-0.5, y, -0.9))
			_prop("Bild", Vector3(-W + 0.08, 1.6, 0.5 if small else 1.6), 90)
		"schmiede":
			_prop("Esse", hr + Vector3(-1.35 if not small else -1.3, 0, 0.52)); _prop("Anvil_Log", Vector3(0.45, 0, 0.1 if small else -0.6)); _prop("Anvil", Vector3(0.45, 0.5625, 0.1 if small else -0.6), 90)
			_prop("Waffenstaender", Vector3(W - 0.24, 0, 0.12 if small else 0.4), -90); _prop("Bottich" if gross else "Bucket_Wooden_1", Vector3(-W + 0.55, 0, -0.35 if small else -0.6), 0, 2); _prop("Peg_Rack", Vector3(-W + 0.12, 1.7, 0.0), 90)
			if not small: _prop("Workbench", vr + Vector3(-0.95, 0, -0.42), 180); _prop("Crate_Wooden", hl + Vector3(0.5, 0, 0.5), 8)
			else: _prop("Barrel", vr + Vector3(-0.45, 0, -0.45))
		"lager":
			_prop("Lagerregal", hl + Vector3(0.95, 0, 0.35)); _prop("Lagerregal", Vector3(W - 0.35, 0, 0.55 if not small else 0.35), -90)
			_prop("Crate_Wooden", hr + Vector3(-0.5, 0, 0.5), 6); _prop("Crate_Wooden", hr + Vector3(-0.52, 0.875, 0.5), 22)
			if not small: _prop("Barrel", vr + Vector3(-0.45, 0, -0.42)); _prop("Barrel", hr + Vector3(-0.45, 0, 1.45)); _prop("Bag", Vector3(-W + 0.4, 0, -0.9)); _prop("Bag", Vector3(-W + 0.4, 0, -0.2), 40); _prop("FarmCrate_Apple", Vector3(-W + 0.4, 0, 0.6), 90); _prop("FarmCrate_Carrot", vr + Vector3(-1.35, 0, -0.35))
			if gross: _prop("Crate_Wooden", Vector3(0.2, 0, -0.6), 12); _prop("FarmCrate_Empty", Vector3(0.2, 0.875, -0.6), 30)
		"werkstatt":
			_prop("Workbench", hr + Vector3(-0.95, 0, 0.42)); _prop("Peg_Rack", hr + Vector3(-0.95, 1.75, 0.12)); _prop("Holzstapel", hl + Vector3(0.6, 0, 0.55), 90)
			_prop("Stool", hr + Vector3(-0.95, 0, 1.15)); _prop("Barrel", vr + Vector3(-0.45, 0, -0.45)); _prop("Bucket_Wooden_1", Vector3(-W + 0.35, 0, 0.0 if small else -0.6))
			if not small: _prop("Workbench", Vector3(W - 0.42, 0, 0.6), -90); _prop("Crate_Wooden", Vector3(-W + 0.5, 0, 0.3), 5)
		"weberei":
			_prop("Webstuhl", hr + Vector3(-0.75, 0, 0.55)); _prop("Stool", hr + Vector3(-0.75, 0, 1.3)); _prop("Stoffregal", hl + Vector3(0.7, 0, 0.3)); _prop("FarmCrate_Empty", vr + Vector3(-0.5, 0, -0.4))
			if not small: _prop("Webstuhl", Vector3(W - 0.55, 0, 0.55), -90); _prop("Chest_Wood", Vector3(-W + 0.38, 0, 0.1), 90)
			_prop("Teppich" if gross else "Kleiderhaken", Vector3(-0.6, 0, 0.6) if gross else Vector3(-W + 0.05, 1.75, 0.0), 0 if gross else 90, 1)
		"gerberei":
			_prop("Bottich", hl + Vector3(0.55, 0, 0.55), 0, 0); _prop("Bottich", hl + Vector3(1.6, 0, 0.55), 0, 1); _prop("Haeuterahmen", Vector3(W - 0.3, 0, 0.35), -90); _prop("Workbench" if not small else "Barrel", vr + Vector3(-0.95, 0, -0.42) if not small else vr + Vector3(-0.45, 0, -0.42), 180)
			_prop("Bucket_Wooden_1", Vector3(-W + 0.35, 0, -0.35 if not small else 0.0))
			if not small: _prop("Haeuterahmen", hr + Vector3(-0.3, 0, 1.0), -90); _prop("Bottich", Vector3(-W + 0.55, 0, 0.4), 0, 2)
		"schneiderei":
			_prop("Stoffregal", hl + Vector3(0.7, 0, 0.3)); var tc := Vector3(W - 0.62, 0, 0.2 if not small else -0.7); _prop("Table_Large", tc, 90); _prop("Table_Knife", tc + Vector3(0.1, y, 0.3), 60); _prop("Stool", tc + Vector3(-0.72, 0, 0))
			_prop("Kleiderhaken", Vector3(-W + 0.05, 1.75, 0.0), 90); _prop("Chest_Wood", vr + Vector3(-0.6, 0, -0.35), 180)
			if not small: _prop("Stoffregal", hr + Vector3(-0.7, 0, 0.3)); _prop("Teppich", Vector3(-0.5, 0, 0.5), 90, 3)

## Ein warmes Licht je Haus, ohne Schatten. Trifft nur Innenräume und Figuren (eigene Lichtebene), scheint also nicht durch die Wand auf die Wiese
const INNEN_EBENE := 512
func _licht(p: Vector3, e := 1.5) -> void:
	var li := OmniLight3D.new(); li.light_color = Color(1.0, 0.86, 0.68); li.light_energy = e; li.omni_range = maxf(w, d) * 0.75 + 1.5; li.omni_attenuation = 0.8
	li.light_cull_mask = INNEN_EBENE; li.shadow_enabled = false; li.position = p; add_child(li)
	li.distance_fade_enabled = true; li.distance_fade_begin = 22.0; li.distance_fade_length = 6.0

## Fensterscheiben: durchsichtig, leicht getönt nach Tageszeit (main._apply_tod)
static var _scheibe: ShaderMaterial
static func scheibe() -> ShaderMaterial:
	if _scheibe == null: _scheibe = ShaderMaterial.new(); _scheibe.shader = load("res://shaders/scheibe.gdshader")
	return _scheibe

## ---------- Eigenheim (nur für den Spieler, Siedler schlafen hier nicht) ----------
## Stufe = Zeitalter. Eingerichtet (Bett, Truhe, Herd, ab Stufe 2 Tisch), dazu Stellplätze für Werkbank, Ofen, Truhe, Regal …
const EIGEN := [   # [Breite, Tiefe, Stil, Obergeschosse, Name, Kosten zum Ausbauen AUF diese Stufe, Stellplätze]
	[4, 4, "plaster", 0, "Hütte", {"wood": 15, "fiber": 6}, 1],
	[4, 6, "plaster", 0, "Holzhaus", {"wood": 30, "stone": 12}, 2],
	[6, 6, "plaster", 0, "Fachwerkhaus", {"wood": 45, "stone": 25, "ibar": 4}, 3],
	[6, 6, "brick", 1, "Steinhaus", {"stone": 70, "wood": 30, "ibar": 8}, 4],
	[6, 12, "brick", 1, "Herrenhaus", {"stone": 90, "glass": 8, "cloth": 6, "gold": 3}, 7],
	[6, 12, "brick", 2, "Stadthaus", {"brick": 60, "plank": 30, "steel": 6}, 8],
	[6, 12, "brick", 2, "Villa mit Strom", {"brick": 30, "steel": 12, "glass": 12}, 9],
	[6, 12, "brick", 2, "Modernes Haus", {"steel": 20, "glass": 20, "plank": 20}, 10],
]

## Stellplätze (lokal, 1,7 × 1,0 m): an den Wänden entlang, frei von Bett, Truhe, Herd, Tisch, Tür und Treppe; belegte bleiben
static func eigen_slots(lv: int, used: Array) -> Array:
	var e: Array = EIGEN[lv - 1]; var W2 := float(e[0]) / 2.0; var D2 := float(e[1]) / 2.0; var fl := int(e[3])
	var obs := [Rect2(-W2, -D2, 1.45, 2.45), Rect2(-W2 + 0.2, -D2 + 2.25, 1.2, 0.85), Rect2(W2 - 1.3, D2 - 1.45, 1.3, 1.45), Rect2(-W2 + 0.3, D2 - 1.7, 1.8, 1.7)]
	if lv >= 3: obs.append(Rect2(0.3 - 1.4, D2 - 3.4, 2.8, 2.4))
	if lv >= 3: obs.append(Rect2(-W2 + 1.35, -D2, 0.65, 0.75))
	if fl > 0: obs.append(Rect2(W2 - 1.35, -D2, 1.35, 5.0))
	if lv >= 5: obs.append(Rect2(-W2, D2 - 4.75, 0.7, 1.1))
	if lv >= 8: obs.append(Rect2(-W2, D2 - 6.55, 0.75, 1.1))
	var out := []
	var rect := func(x: float, z: float, r: float) -> Rect2:
		return Rect2(x - 0.85, z - 0.5, 1.7, 1.0) if absf(r) < 1.0 else Rect2(x - 0.5, z - 0.85, 1.0, 1.7)
	var up := [Rect2(W2 - 1.35, -D2, 1.35, 4.7), Rect2(W2 - 2.6, -D2, 1.3, 1.7), Rect2(-W2, D2 - 1.9, 0.75, 1.4), Rect2(W2 - 2.7, D2 - 2.5, 2.7, 2.5)]   # Obergeschoss: Treppenloch, Austritt, Regal, Sitzecke
	for u in used:
		var k := int(u[4]) if u.size() > 4 else 0
		out.append([float(u[0]), float(u[1]), float(u[2]), k]); (obs if k == 0 else up).append(rect.call(float(u[0]), float(u[1]), float(u[2])).grow(0.08))
	var walls := [[0.0, -D2 + 0.62, 1, 0.0], [-W2 + 0.62, 0.0, 0, 90.0], [W2 - 0.62, 0.0, 0, -90.0]]   # Rückwand, links, rechts
	var jobs := []
	for k in fl + 1:
		for wl in walls: jobs.append([wl, k])
	for jb in jobs:
		var wl: Array = jb[0]; var k: int = jb[1]
		if k > 0 and obs != up: obs = up
		var t := -maxf(W2, D2)
		while t <= maxf(W2, D2) and out.size() < int(e[6]):
			var x: float = t if wl[2] == 1 else wl[0]; var z: float = wl[1] if wl[2] == 1 else t
			var rc: Rect2 = rect.call(x, z, wl[3])
			var ok := rc.position.x >= -W2 + 0.1 and rc.end.x <= W2 - 0.1 and rc.position.y >= -D2 + 0.1 and rc.end.y <= D2 - 0.1
			for o in obs: if ok and (o as Rect2).intersects(rc): ok = false
			if ok:
				out.append([x, z, wl[3], k]); obs.append(rc.grow(0.08)); t += 1.8
			else: t += 0.1
	return out

func _eigen() -> void:
	var lv := eigen_lv; var F := 0.02; var W2 := w / 2.0; var D2 := d / 2.0
	var stone := StandardMaterial3D.new(); stone.albedo_texture = load("res://assets/village/T_RockTrim_BaseColor.png"); stone.uv1_triplanar = true; stone.uv1_scale = Vector3(0.8, 0.8, 0.8); stone.roughness = 0.95
	var bed: Node3D = load("res://scripts/pieces.gd").fit("res://assets/furniture/Bed.glb", 1.1, 2.1)
	bed.position = Vector3(-W2 + 0.8, F, -D2 + 1.3); add_child(bed); solid(bed); set_meta("bed", bed.position + Vector3(0.9, 0, 0.4)); _nutz("bett", bed.position)
	_prop("Chest_Wood", Vector3(-W2 + 0.8, F, -D2 + 2.65))
	var hearth := MeshInstance3D.new(); var hb := BoxMesh.new(); hb.size = Vector3(1.0, 0.34, 0.85); hb.material = stone   # Herd vorne rechts (hinten rechts steht die Treppe)
	hearth.mesh = hb; hearth.position = Vector3(W2 - 0.7, F + 0.17, D2 - 0.9); add_child(hearth); _nutz("herd", hearth.position); _prop("Pot_1", Vector3(W2 - 0.7, F + 0.34, D2 - 0.9), 20)
	var fire := OmniLight3D.new(); fire.light_color = Color(1.0, 0.6, 0.3) if lv < 7 else Color(1.0, 0.9, 0.75); fire.light_energy = 1.4; fire.omni_range = 6.0 + w * 0.3
	fire.light_cull_mask = INNEN_EBENE   # scheint nicht durch die Wand auf die Wiese
	fire.shadow_enabled = false; fire.position = Vector3(W2 - 1.0, 1.0 if lv < 7 else WALL_H - 0.4, D2 - 1.4 if lv < 7 else 0.0); add_child(fire)
	fire.distance_fade_enabled = true; fire.distance_fade_begin = 22.0; fire.distance_fade_length = 6.0
	_prop("Lantern_Wall", Vector3(W2 - 1.75, 1.95, D2 - 0.22), 180)
	if lv >= 3:   # Esstisch (im 4-m-Haus ist dafür kein Platz neben den Stellplätzen)
		var tc := Vector3(0.3, F, D2 - 2.2); _prop("Table_Large", tc, 0)
		_prop("Chair_1", tc + Vector3(-0.5, 0, 0.75), 180); _prop("Chair_1", tc + Vector3(0.5, 0, -0.75), 0)
		_prop("Mug", tc + Vector3(0.2, 0.81, 0.1)); _prop("CandleStick", tc + Vector3(-0.3, 0.81, 0))
	if lv >= 3: _prop("Nightstand_Shelf", Vector3(-W2 + 1.65, F, -D2 + 0.4), 0); _prop("Candle_1", Vector3(-W2 + 1.65, F + 0.62, -D2 + 0.4))
	if lv >= 4: _prop("Chandelier", Vector3(0.3, WALL_H - 0.15, D2 - 2.2))
	if lv >= 5:   # Herrenhaus: Wohnbereich vorne, Trophäen
		_prop("Shield_Wooden", Vector3(-W2 + 0.22, 1.8, D2 - 2.0), 90); _prop("Sword_Bronze", Vector3(-W2 + 0.22, 1.7, D2 - 3.0), 90)
		_prop("Bookcase_2", Vector3(-W2 + 0.4, F, D2 - 4.2), 90)
	var rug := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(1.6 if w > 4 else 1.2, 0.02, 1.3)
	var rmat := StandardMaterial3D.new(); rmat.albedo_color = Color(0.44, 0.2, 0.14) if lv < 5 else Color(0.22, 0.26, 0.4); rmat.roughness = 1.0; rm.material = rmat
	rug.mesh = rm; rug.position = Vector3(-0.3, F + 0.015, 0.2 if d <= 6 else 0.0)
	if Models.vox: _prop("Teppich", rug.position - Vector3(0, 0.015, 0), 90, 0 if lv < 5 else 1)
	else: add_child(rug)
	if lv >= 7:   # Strom: Deckenlampen (Glühbirne + kaltweißes Licht)
		var bm := StandardMaterial3D.new(); bm.emission_enabled = true; bm.emission = Color(1.0, 0.92, 0.75); bm.emission_energy_multiplier = 3.0; bm.albedo_color = Color(1, 0.95, 0.85)
		for zz in ([-2.5, 2.5] if d > 6 else [0.0]):
			var b := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.09; sm.height = 0.18; sm.material = bm; b.mesh = sm
			b.position = Vector3(-0.4, WALL_H - 0.35, zz); add_child(b)
	if lv >= 8:   # Elektronik: Radio und Fernseher (schlichte Formen, Bildschirm leuchtet)
		var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.12, 0.11, 0.1); dark.roughness = 0.5
		var scr := StandardMaterial3D.new(); scr.emission_enabled = true; scr.emission = Color(0.35, 0.55, 0.75); scr.emission_energy_multiplier = 1.5; scr.albedo_color = Color(0.1, 0.15, 0.2)
		for it in [[Vector3(0.9, 0.55, 0.42), Vector3(-W2 + 0.45, F + 0.28, D2 - 6.0), dark], [Vector3(0.8, 0.5, 0.06), Vector3(-W2 + 0.45, F + 0.86, D2 - 6.0), scr], [Vector3(0.45, 0.28, 0.2), Vector3(0.3, F + 0.95, D2 - 2.4), dark]]:
			var bx := MeshInstance3D.new(); var bb := BoxMesh.new(); bb.size = it[0]; bb.material = it[2]; bx.mesh = bb; bx.position = it[1]; add_child(bx)
			if it[2] == scr: bx.rotation_degrees.y = 90
	for k in range(1, floors + 1):   # Obergeschosse: Arbeitszimmer mit Regal, Sitzecke, Teppich, Wandlampe
		var y := k * WALL_H + 0.08
		_prop("Bookcase_2", Vector3(-W2 + 0.4, y, D2 - 1.2), 90)
		var sc := Vector3(W2 - 1.4, y, D2 - 1.3); _prop("Table_Large", sc, 90); _prop("Chair_1", sc + Vector3(-0.9, 0, 0), 90); _prop("CandleStick", sc + Vector3(0, 0.81, 0))
		_prop("Lantern_Wall", Vector3(0.0, y + 1.9, D2 - 0.22), 180)
		var ur := MeshInstance3D.new(); var um := BoxMesh.new(); um.size = Vector3(1.8, 0.02, 2.4); um.material = rmat; ur.mesh = um; ur.position = Vector3(-0.6, y + 0.05, 0.6 if d > 6 else 0.4)
		if Models.vox: _prop("Teppich", Vector3(ur.position.x, y, ur.position.z), 90, k % 4); _licht(Vector3(-0.2, y + 2.0, 0))
		else: add_child(ur)
	# außen: jede Stufe sieht man von draußen
	var aus := [_draussen("Bench", Vector3(W2 - 1.0, 0, D2 + 0.55), 0)]
	if lv >= 2: aus.append(_draussen("Barrel", Vector3(W2 + 0.62, 0, D2 - 0.7), 25))   # neben der Bank steckte es in ihr
	if lv >= 4: _prop("Lantern_Wall", Vector3(-W2 + 2.1, 2.3, D2 + 0.22), 0)
	if lv >= 5: aus.append(_draussen("Barrel_Apples", Vector3(W2 + 0.62, 0, D2 - 2.4)))
	for a in aus: a.set_meta("aussen", true); a.set_meta("nomerge", Models.vox)
	var pole := StandardMaterial3D.new(); pole.albedo_color = Color(0.3, 0.22, 0.15); pole.roughness = 0.9
	var met := StandardMaterial3D.new(); met.albedo_color = Color(0.35, 0.36, 0.38); met.metallic = 0.6; met.roughness = 0.45
	if lv >= 6:   # Stadthaus: Gartenzaun vorne
		for i in 7:
			var fp := MeshInstance3D.new(); var fb := BoxMesh.new(); fb.size = Vector3(0.09, 2.9, 0.09); fb.material = pole; fp.mesh = fb
			fp.position = Vector3(W2 - 0.2 - i * 0.55, -0.55, D2 + 1.6); add_child(fp)   # Pfosten, Mast und Laterne reichen 2 m in den Boden: am Hang schwebt nichts
		var rl := MeshInstance3D.new(); var rb := BoxMesh.new(); rb.size = Vector3(3.5, 0.08, 0.05); rb.material = pole; rl.mesh = rb; rl.position = Vector3(W2 - 1.85, 0.7, D2 + 1.6); add_child(rl)
	if lv >= 7:   # Strom: Holzmast mit Leitung zur Hauswand, Laterne mit Glühbirne
		var top := (floors + 1) * WALL_H
		var mp := MeshInstance3D.new(); var mc := CylinderMesh.new(); mc.top_radius = 0.1; mc.bottom_radius = 0.13; mc.height = top + 3.2; mc.material = pole; mp.mesh = mc
		mp.position = Vector3(W2 + 2.2, (top + 1.2) * 0.5 - 1.0, D2 - 1.0); add_child(mp)
		var ca := MeshInstance3D.new(); var cb := BoxMesh.new(); cb.size = Vector3(0.1, 0.1, 1.1); cb.material = pole; ca.mesh = cb; ca.position = Vector3(W2 + 2.2, top + 1.0, D2 - 1.0); add_child(ca)
		var wire := MeshInstance3D.new(); var wm := CylinderMesh.new(); wm.top_radius = 0.015; wm.bottom_radius = 0.015; wm.height = 2.25; wm.material = met; wire.mesh = wm
		wire.position = Vector3(W2 + 1.1, top + 0.5, D2 - 1.0); wire.rotation_degrees.z = 64; add_child(wire)
		var bulb := StandardMaterial3D.new(); bulb.emission_enabled = true; bulb.emission = Color(1.0, 0.9, 0.7); bulb.emission_energy_multiplier = 4.0
		var lp := MeshInstance3D.new(); var lc := CylinderMesh.new(); lc.top_radius = 0.05; lc.bottom_radius = 0.07; lc.height = 4.6; lc.material = met; lp.mesh = lc
		lp.position = Vector3(-W2 - 0.6, 0.3, D2 + 1.2); add_child(lp)
		var lb := MeshInstance3D.new(); var ls := SphereMesh.new(); ls.radius = 0.14; ls.height = 0.28; ls.material = bulb; lb.mesh = ls; lb.position = Vector3(-W2 - 0.6, 2.7, D2 + 1.2); add_child(lb)
	if lv >= 8:   # Elektronik: Antenne auf dem Dachfirst
		var ant := Node3D.new(); ant.position = Vector3(W2 + 0.18, (floors + 1) * WALL_H - 1.2, -D2 + 1.0); add_child(ant)   # an der Seitenwand, ragt über die Traufe
		for it in [[Vector3(0.05, 4.2, 0.05), Vector3(0, 2.1, 0)], [Vector3(0.03, 0.03, 1.2), Vector3(0, 3.7, 0)], [Vector3(0.03, 0.03, 0.9), Vector3(0, 3.95, 0)], [Vector3(0.03, 0.03, 1.5), Vector3(0, 3.45, 0)]]:
			var am := MeshInstance3D.new(); var ab := BoxMesh.new(); ab.size = it[0]; ab.material = met; am.mesh = ab; am.position = it[1]; ant.add_child(am)
	# Stellplätze: goldener Rahmen am Boden für jeden freien Platz
	var gold := StandardMaterial3D.new(); gold.albedo_color = Color(0.95, 0.75, 0.3, 0.75); gold.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var slots := eigen_slots(lv, eigen_used)
	set_meta("slots", slots)
	for i in range(eigen_used.size(), slots.size()):
		var sl: Array = slots[i]
		var fr := Node3D.new(); fr.position = Vector3(sl[0], F + 0.025 + int(sl[3]) * WALL_H + (0.08 if int(sl[3]) > 0 else 0.0), sl[1]); fr.rotation_degrees.y = sl[2]; add_child(fr)
		for side in [[Vector3(0, 0, -0.5), Vector3(1.7, 0.01, 0.05)], [Vector3(0, 0, 0.5), Vector3(1.7, 0.01, 0.05)], [Vector3(-0.85, 0, 0), Vector3(0.05, 0.01, 1.0)], [Vector3(0.85, 0, 0), Vector3(0.05, 0.01, 1.0)]]:
			var m := MeshInstance3D.new(); var bx := BoxMesh.new(); bx.size = side[1]; bx.material = gold; m.mesh = bx; m.position = side[0]
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; fr.add_child(m)

## Sheddach: Betonplatte mit Brüstung, Glasbänder schräg nach vorn, Blechrücken (typische Fabrikhalle)
func _shed_roof(top: float, stone: Material) -> void:
	var tin := StandardMaterial3D.new(); tin.albedo_color = Color(0.42, 0.45, 0.47); tin.metallic = 0.6; tin.roughness = 0.5
	var glass := StandardMaterial3D.new(); glass.albedo_color = Color(0.45, 0.6, 0.66); glass.metallic = 0.3; glass.roughness = 0.08
	var add_box := func(sz: Vector3, m: Material, pos: Vector3, rx := 0.0) -> void:
		var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = sz; b.material = m; mi.mesh = b; mi.position = pos; mi.rotation.x = rx; add_child(mi)
	add_box.call(Vector3(w + 0.3, 0.3, d + 0.3), stone, Vector3(0, top + 0.12, 0))
	for sd in [[Vector3(w + 0.3, 0.55, 0.22), Vector3(0, top + 0.55, d / 2.0 + 0.04)], [Vector3(w + 0.3, 0.55, 0.22), Vector3(0, top + 0.55, -d / 2.0 - 0.04)],
			[Vector3(0.22, 0.55, d + 0.3), Vector3(w / 2.0 + 0.04, top + 0.55, 0)], [Vector3(0.22, 0.55, d + 0.3), Vector3(-w / 2.0 - 0.04, top + 0.55, 0)]]:
		add_box.call(sd[0], stone, sd[1])
	var n := maxi(1, int(d / 2))
	for i in n:   # je Shed: senkrechte Blechwand hinten, Glas schräg nach vorn abfallend
		var z0 := -d / 2.0 + 0.3 + i * (d - 0.6) / n; var L := (d - 0.6) / n
		add_box.call(Vector3(w - 0.5, 1.0, 0.08), tin, Vector3(0, top + 0.77, z0 + 0.04))
		var hyp := sqrt(L * L + 0.9 * 0.9)
		add_box.call(Vector3(w - 0.5, 0.06, hyp), glass, Vector3(0, top + 0.72, z0 + L * 0.5), -atan2(-0.9, L))
		for x in [-(w - 0.5) / 2.0, 0.0, (w - 0.5) / 2.0]: add_box.call(Vector3(0.07, 0.08, hyp), tin, Vector3(x, top + 0.76, z0 + L * 0.5), -atan2(-0.9, L))

## Fabrik: Mauerwerk rotbraun einfärben (Industrie-Backstein statt Bruchstein)
static var _red_cache := {}
func _redbrick() -> void:
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		for i in m3.mesh.get_surface_count():
			var sm := m3.get_active_material(i) as StandardMaterial3D
			if sm == null or sm.albedo_texture == null: continue
			var tp := sm.albedo_texture.resource_path
			var tint := Color(0.86, 0.5, 0.4) if "UnevenBrick" in tp else (Color(0.42, 0.47, 0.46) if "WoodTrim" in tp else (Color(0.92, 0.9, 0.84) if "RockTrim" in tp else Color(0, 0, 0, 0)))
			if tint.a == 0.0: continue   # Backstein rot, Holz → gestrichener Stahl (Türen, Rahmen), Ecksteine → Beton
			if not _red_cache.has(sm):
				var r := sm.duplicate() as StandardMaterial3D; r.albedo_color = tint
				if "WoodTrim" in tp: r.metallic = 0.35; r.roughness = 0.55
				_red_cache[sm] = r
			m3.set_surface_override_material(i, _red_cache[sm])

## Leistung: alles im Inneren (Möbel, Böden, Einrichtung) in einen eigenen Knoten, getrennt zusammengefasst
## und nur bis 24 m gezeichnet – von weiter weg verdecken Wände und Dach es ohnehin.
const INSIDE_RANGE := 24.0
func _split_inside() -> void:
	var inn := Node3D.new(); inn.name = "Innen"; inn.set_meta("nomerge", true)
	var top := (floors + 1) * WALL_H
	for c in get_children():
		if not (c is Node3D) or c.has_meta("nomerge") or c is Light3D: continue
		var p: Vector3 = (c as Node3D).position
		if absf(p.x) < w / 2.0 - 0.35 and absf(p.z) < d / 2.0 - 0.35 and p.y < top - 0.2 and not String(c.name).contains("Chimney"):
			if c is MeshInstance3D or c.get_child_count() > 0: c.reparent(inn, false)
	if inn.get_child_count() == 0: inn.free(); return
	add_child(inn)
	load("res://scripts/merge.gd").merge(inn)
	for g in inn.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visibility_range_end = INSIDE_RANGE; (g as GeometryInstance3D).visibility_range_end_margin = 3.0
		(g as GeometryInstance3D).layers = 1 | INNEN_EBENE
		g.set_meta("vr", INSIDE_RANGE)   # Grenze bleibt, auch wenn Sichtweite global gesetzt wird

## Außen-Varianten: gleiche Häuser sehen nicht mehr gleich aus – Putzfarbe, Dachziegel und Holz je Standort
## leicht anders getönt (fest über die Position, also nach dem Laden gleich). Geteilte Materialien je Ton → Zusammenfassen bleibt.
const PLASTER_T := [Color(0.78, 0.72, 0.62), Color(0.8, 0.7, 0.54), Color(0.72, 0.62, 0.5), Color(0.7, 0.68, 0.64), Color(0.76, 0.64, 0.54)]   # erdig: gebrochenes Weiß, Ocker, Lehm
const ROOF_T := [Color(1, 1, 1), Color(0.86, 0.74, 0.68), Color(0.72, 0.72, 0.78), Color(1.06, 0.88, 0.72)]
const WOOD_T := [Color(0.5, 0.42, 0.36), Color(0.44, 0.38, 0.34), Color(0.56, 0.46, 0.38)]   # dunkleres, verwittertes Fachwerk
const STONE_T := [Color(0.62, 0.6, 0.55), Color(0.56, 0.55, 0.52), Color(0.66, 0.61, 0.54)]
static var _var_cache := {}
## Dachdeckung je Haus (CC0-Texturen von Poly Haven): Stroh, Holzschindeln, alte Ziegel; null = Original-Ziegel getönt
const ROOFS := [["thatch_roof_angled", 0.45, Color(0.74, 0.66, 0.52)], ["roof_slates_02", 0.5, Color(0.8, 0.74, 0.68)], ["roof_09", 0.55, Color(0.7, 0.6, 0.55)]]
static var _roof_cache := {}
static func _roof_mat(k: int) -> Material:
	var i := 0 if k < 5 else (1 if k < 8 else 2)   # 50 % Stroh, 30 % Schindeln, 20 % alte Ziegel
	if _roof_cache.has(i): return _roof_cache[i]
	var r: Array = ROOFS[i]; var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/village/ph/%s_diff.jpg" % r[0]); m.normal_enabled = true
	m.normal_texture = load("res://assets/village/ph/%s_nor.jpg" % r[0]); m.normal_scale = 1.2
	m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * float(r[1]); m.roughness = 0.95; m.albedo_color = r[2]
	_roof_cache[i] = m
	return m
var _varied := false
func _ready() -> void:
	if style != "fabrik" and not _varied: call_deferred("_vary")

func _vary() -> void:
	if _varied or not is_inside_tree(): return
	_varied = true
	var o := global_position
	var hsh := absi(int(floor(o.x * 3.1)) * 73856093 ^ int(floor(o.z * 3.1)) * 19349663)
	if Models.vox:
		load("res://scripts/vox_house.gd").build(self, hsh)
		if _snow != null: snow_roofs_one(self)   # Winter schon aktiv → Schnee auch auf die neue Hülle
		return
	var roof_m: Material = _roof_mat(hsh % 10)
	var tints := {"Plaster": PLASTER_T[hsh % 5], "RoundTiles": ROOF_T[(hsh / 5) % 4], "WoodTrim": WOOD_T[(hsh / 20) % 3], "Brick": STONE_T[(hsh / 60) % 3], "RockTrim": STONE_T[(hsh / 60) % 3]}
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		for i in m3.mesh.get_surface_count():
			var sm := m3.get_active_material(i) as BaseMaterial3D   # auch ORMMaterial3D (Putz, Felsband)
			if sm == null or sm.albedo_texture == null: continue
			if roof_m and "RoundTiles" in sm.albedo_texture.resource_path:
				m3.set_surface_override_material(i, roof_m); continue
			for key in tints:
				if not (key in sm.albedo_texture.resource_path): continue
				var t: Color = tints[key]
				if t == Color(1, 1, 1): break
				var ck := "%d_%s" % [sm.get_instance_id(), t.to_html()]
				if not _var_cache.has(ck):
					var nm := sm.duplicate() as BaseMaterial3D; nm.albedo_color = sm.albedo_color * t; _var_cache[ck] = nm
				m3.set_surface_override_material(i, _var_cache[ck])
				break
