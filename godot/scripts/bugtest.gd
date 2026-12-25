extends Node
## Fehlersuche (25.12.): godot --headless --path . -- --seed=7 --bugtest=place|spalt|tang|menues
## place: Gelände im Haus, Überschneidungen, Bäume in Häusern · spalt: Lücke neben Burgtoren (muss leer sein)
## tang: Modelle mit kaputten Tangenten (weiße Striche) · menues: drückt jeden Knopf aller Reiter (danach auf SCRIPT ERROR achten)
var w

func run(world, m: String) -> void:
	w = world
	await call(m)
	print("BUGTEST ENDE ", m)

func wait(t: float): await get_tree().create_timer(t).timeout

func place() -> void:
	var rows := []
	for pl in w.realm.places:
		for e in pl.get("hl", []):
			var hn: Node3D = e[0]; var wd: float = e[1]; var dd: float = e[2]
			var lo := 1e9; var hi := -1e9
			for ix in 5:
				for iz in 5:
					var q: Vector3 = hn.global_transform * Vector3((ix / 4.0 - 0.5) * wd, 0, (iz / 4.0 - 0.5) * dd)
					var d: float = hn.global_position.y - w.h(q.x, q.z)
					lo = minf(lo, d); hi = maxf(hi, d)
			var dq: Vector3 = hn.global_transform * Vector3(-wd * 0.5 + 1.3, 0, dd * 0.5 + 1.8)
			rows.append([pl["nm"], e[4], hn.global_position, lo, hi, hn.global_position.y - w.h(dq.x, dq.z), hn, wd, dd])
	for r in rows:
		var f := ""
		if r[3] < -0.05: f += " BODEN_IM_HAUS %.2f" % r[3]
		if r[4] > 1.2: f += " STEHT_HOCH %.2f" % r[4]
		if r[5] > 1.3 or r[5] < -0.4: f += " TUER %.2f" % r[5]
		if r[2].y < w.WATER_H + 0.3: f += " IM_WASSER"
		if f != "": print("HAUS ", r[0], " ", r[1], " ", Vector3i(r[2]), f)
	for i in rows.size():
		for j in range(i + 1, rows.size()):
			var a = rows[i]; var b = rows[j]
			if a[2].distance_to(b[2]) > 14.0: continue
			if _ov(a, b): print("UEBERSCHNEIDUNG ", a[0], " ", a[1], " / ", b[1], " ", Vector3i(a[2]), " Abstand %.1f" % a[2].distance_to(b[2]))
	print("Häuser geprüft: ", rows.size())
	var ps: Array = w.realm.places
	for i in ps.size():
		for j in range(i + 1, ps.size()):
			var d: float = Vector2(ps[i]["pos"].x - ps[j]["pos"].x, ps[i]["pos"].z - ps[j]["pos"].z).length()
			if d < 62.0: print("ORTE NAH ", ps[i]["nm"], " / ", ps[j]["nm"], " %.0f m" % d)
	# Figuren in Hindernissen / unter / über Boden
	for q in w.settlers.list + w.creatures.list:
		if not is_instance_valid(q): continue
		var dy: float = q.position.y - w.h(q.position.x, q.position.z)
		var nm: String = str(q.get("nm")) if q.get("nm") != null else str(q.get("kind"))
		if dy < -0.6 or (dy > 1.0 and dy < 2.5) or is_nan(dy): print("FIGUR ", nm, " Höhe über Boden %.2f " % dy, Vector3i(q.position))
	# Bäume in Häusern / auf Straßen
	var nt := 0; var ns := 0
	for t in w.trees:
		if not t["alive"]: continue
		var o: Vector3 = t["t"].origin
		if absf(o.y - w.h(o.x, o.z)) > 0.6: ns += 1
		for r in rows:
			var lq: Vector3 = (r[6] as Node3D).global_transform.affine_inverse() * o
			if absf(lq.x) < r[7] * 0.5 + 0.2 and absf(lq.z) < r[8] * 0.5 + 0.2: nt += 1; print("BAUM IM HAUS ", r[0], " ", Vector3i(o))
	print("Bäume ", w.trees.size(), " in Häusern ", nt, " schwebend/versunken ", ns)
	if w.roads:
		var wet := 0; var tot := 0
		for x in range(-int(w.SIZE / 2) + 2, int(w.SIZE / 2) - 2, 2):
			for z in range(-int(w.SIZE / 2) + 2, int(w.SIZE / 2) - 2, 2):
				if w.roads.mask.get_pixel(int((x + w.SIZE * 0.5) * w.roads.mask.get_width() / w.SIZE), int((z + w.SIZE * 0.5) * w.roads.mask.get_height() / w.SIZE)).r > 0.5:
					tot += 1
					if w.h(x, z) < w.WATER_H - 0.05: wet += 1
		print("Straßenpunkte ", tot, " unter Wasser ", wet)

func _ov(a, b) -> bool:
	for pr in [[a, b], [b, a]]:
		var h1: Node3D = pr[0][6]; var h2: Node3D = pr[1][6]
		for ax in [h1.global_basis.x.normalized(), h1.global_basis.z.normalized()]:
			var am: float = 1e9; var aM: float = -1e9; var bm: float = 1e9; var bM: float = -1e9
			for sx in [-0.5, 0.5]:
				for sz in [-0.5, 0.5]:
					var p1: float = (h1.global_transform * Vector3(sx * pr[0][7], 0, sz * pr[0][8])).dot(ax); am = minf(am, p1); aM = maxf(aM, p1)
					var p2: float = (h2.global_transform * Vector3(sx * pr[1][7], 0, sz * pr[1][8])).dot(ax); bm = minf(bm, p2); bM = maxf(bM, p2)
			if aM <= bm + 0.05 or bM <= am + 0.05: return false
	return true

func spalt() -> void:
	var sp := PhysicsShapeQueryParameters3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.5; sp.shape = cap; sp.collision_mask = 3
	for pl in w.realm.places:
		if not pl.has("gate") or pl["t"] != "f": continue
		var g: Vector3 = pl["gate"]; var out: Vector3 = g - pl["pos"]; out.y = 0; out = out.normalized(); var side := Vector3(-out.z, 0, out.x)
		var frei := []
		for k in range(-40, 41):
			var x := k * 0.2; var ok := true
			for d in 17:
				var q := g + side * x + out * (d * 0.25 - 2.0); q.y = w.h(q.x, q.z) + 1.15
				sp.transform = Transform3D(Basis(), q)
				if not w.get_world_3d().direct_space_state.intersect_shape(sp, 1).is_empty(): ok = false; break
			if ok and absf(x) > 2.2: frei.append(snappedf(x, 0.1))
		print("SPALT ", pl["nm"], " Durchgang neben dem Tor bei x=", frei)

func _bad(m: Mesh) -> Dictionary:
	var r := {}
	for s in m.get_surface_count():
		var a: Array = m.surface_get_arrays(s)
		var N = a[Mesh.ARRAY_NORMAL]; var T = a[Mesh.ARRAY_TANGENT]; var V = a[Mesh.ARRAY_VERTEX]
		if N == null: r["ohneN"] = 1; continue
		for i in N.size():
			var k := ""
			if not N[i].is_finite() or N[i].length() < 0.5: k = "N0"
			elif T != null and T.size() >= i * 4 + 4:
				var t := Vector3(T[i*4], T[i*4+1], T[i*4+2])
				if not t.is_finite(): k = "Tnan"
				elif t.length() < 0.5: k = "T0"
				elif absf(t.normalized().dot(N[i].normalized())) > 0.98: k = "T||N"
				if T[i*4+3] == 0.0: k = "w0"
			if k != "":
				r[k] = r.get(k, 0) + 1
				if not r.has("p"): r["p"] = [V[i], N[i], T.slice(i*4, i*4+4) if T != null else []]
	return r

func tang() -> void:
	var seen := {}; var nb := 0
	for d in ["res://assets/village/", "res://assets/nature/", "res://assets/props/"]:
		if not DirAccess.dir_exists_absolute(d): continue
		for f in DirAccess.get_files_at(d):
			f = f.replace(".import", "")
			if not (f.ends_with(".gltf") or f.ends_with(".glb")) or seen.has(d + f): continue
			seen[d + f] = 1
			var n: Node = (load(d + f) as PackedScene).instantiate()
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				var b := _bad(mi.mesh)
				if not b.is_empty(): nb += 1; print("TANG ", f, " ", b)
			n.free()
	print("Modelle ", seen.size(), " auffällig ", nb)
	var hn = load("res://scripts/house.gd").make(4, 4, "plaster", "wohnen", 0); add_child(hn); await wait(0.2)
	for mi in hn.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh:
			var b := _bad(mi.mesh)
			if not b.is_empty(): print("HAUS ", mi.name, " ", b, " ", mi.mesh.get_surface_count())

func btns() -> Array: return w.ui.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and not b.disabled)

func menues() -> void:   # alle Reiter öffnen und jeden Knopf einmal drücken
	var s = w.surv; s.god = true
	for k in s.NM: if not s.NM.has(k) or not k in ["hand"]: s.add(k, 300, false)
	s.tools.clear(); s.tools["hand"] = 0; s.give_tool("ham"); s.give_tool("axe")
	for id in [2, 5, 14, 16, 19, 35]:
		var q: Vector3 = w.player.global_position + Vector3(8 + id, 0, 6); q.y = w.h(q.x, q.z); w.build.add(id, q, 0.0)
	for k in 4:
		var sp = w.settlers.spawn({"nm": "S%d" % k, "male": k > 1, "rec": true}, w.player.global_position + Vector3(k * 2, 0, -5)); sp.recruited = true; sp.set_job([1, 3, 5, 4][k])
	for pl in w.realm.places:
		if pl["t"] == "f": w.realm._conquer(pl); pl["wh"] = {"wood": 12}; break
	w.realm.fame = 200; w.realm.rank = 3
	for i in 3: w.realm._spawn_soldier(w.player.global_position + Vector3(i, 0, 3))
	var n := 0
	for tb in 6:
		var done := {}
		for rnd in 90:
			w.build.cancel()
			if w.ui.has_method("close_window"): w.ui.close_window()
			w.ui.tab = tb
			if not w.ui.open: w.ui.toggle()
			else: w.ui._fill_panel()
			await get_tree().process_frame
			var b = null
			for c in btns():
				var key: String = c.text + "|" + str(c.get_parent().get_index())
				if not done.has(key): b = c; done[key] = 1; break
			if b == null: break
			print("KLICK ", tb, " '", b.text.left(60), "'"); b.pressed.emit(); n += 1
			await get_tree().process_frame
	print("Knöpfe gedrückt: ", n)
	for st in 5:
		w.weather.state = st; w.weather._process(0.1)
	seed(3); var hit := {}
	for i in 60: w.tod = 0.25; w.weather._left = 0.0; w.weather._process(0.01); hit[w.weather.state] = 1
	print("Wetterzustände durchlaufen: ", hit.keys())

