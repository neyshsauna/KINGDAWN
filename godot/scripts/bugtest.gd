extends Node
## Fehlersuche (25.12.): godot --headless --path . -- --seed=7 --bugtest=place|spalt|tang|menues|dauer|fuellen|neu|titel|speer|anfang|fest|boden|steck|steinbruch
## Hinweis: ohne Grafik (--headless) stürzt Godot beim Weltaufbau großer Welten etwa bei jedem 8. Lauf ab (Netze auf mehreren Threads, nur im Dummy-Treiber; mit Vulkan 0×). Dann einfach neu starten.
## titel: alle Titelfenster in Handygröße – jeder Knopf muss auf dem Bildschirm liegen, Ego-Hand unsichtbar
## dauer: 5-fache Zeit durch alle Orte und Jahreszeiten (Lecks, verlorene Figuren) · fuellen, dann neu im selben Spielstandordner: Spielstand vor/nach dem Laden vergleichen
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
	for pl in w.realm.places:   # zusammengefasste Netze dürfen nicht über den Ort hinausreichen (falsche Koordinaten)
		for m in (pl["node"] as Node3D).find_children("*", "MeshInstance3D", true, false):
			if m.mesh == null: continue
			var ab: AABB = m.global_transform * m.get_aabb(); var c: Vector3 = pl["pos"]
			var weit := maxf(maxf(absf(ab.position.x - c.x), absf(ab.end.x - c.x)), maxf(absf(ab.position.z - c.z), absf(ab.end.z - c.z)))
			if weit > 75.0: print("NETZ WEIT WEG ", pl["nm"], " ", m.name, " %d m" % weit)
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

func dauer() -> void:
	w.surv.god = true; Engine.time_scale = 5.0
	var ps: Array = w.realm.places; var i := 0; var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 230000:
		var pl: Dictionary = ps[(i * 7) % ps.size()]; i += 1
		w._place_player(pl["pos"] + Vector3(6, 0, 6)); w.creatures.day += 1   # Jahreszeiten schnell durchlaufen
		w.tod = [0.4, 0.75, 0.98, 0.2][i % 4]
		for k in 3:
			await wait(8.0)
			var a := randf() * TAU; w._place_player(pl["pos"] + Vector3(cos(a), 0, sin(a)) * randf_range(5, 45))
		for q in w.settlers.list + w.creatures.list:
			if is_instance_valid(q) and (not q.position.is_finite() or absf(q.position.x) > w.SIZE * 0.5 + 5.0 or absf(q.position.z) > w.SIZE * 0.5 + 5.0 or q.position.y < w.h(q.position.x, q.position.z) - 3.0): print("DAUER verlorene Figur ", q.name, " ", q.position)
		if i % 6 == 0: print("DAUER Orte ", i, " Tag ", w.creatures.day, " Kreaturen ", w.creatures.list.size(), " Siedler ", w.settlers.list.size(), " Knoten ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " Waisen ", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), " MB ", int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0))

func fuellen() -> void:
	var s = w.surv
	for k in ["wood", "stone", "ibar", "coin", "bread", "arw"]: s.add(k, 50, false)
	for t in ["axe", "pick", "ham", "sword", "bow", "knife"]: s.give_tool(t)
	var b: Vector3 = w.player.global_position + Vector3(12, 0, 12); var i := 0
	for id in [2, 14, 16, 18, 3, 20, 21, 55, 30, 34, 45, 5, 12, 27]:
		var q := b + Vector3((i % 4) * 12.0, 0, (i / 4) * 12.0); q.y = w.h(q.x, q.z); i += 1; w.build.add(id, q, PI * 0.5 * (i % 4))
	for k in 4:
		var sp = w.settlers.spawn({"nm": "S%d" % k, "male": k > 1, "rec": true}, b + Vector3(k * 2, 0, -5)); sp.recruited = true; sp.set_job([1, 3, 5, 4][k])
	for pl in w.realm.places:
		if pl["t"] == "f": w.realm._conquer(pl); pl["wh"] = {"wood": 12, "bread": 9}; w.realm.send_goods(pl); w.realm.hire_garr(pl, "gd"); break
	w.quests.q = w.quests._new("hunt"); w.realm.fame = 33
	await wait(3.0); s.save_game(); DirAccess.copy_absolute(s.path(), "user://A.json")
func neu() -> void:
	w.surv.save_game(); var A = JSON.parse_string(FileAccess.get_file_as_string("user://A.json")); var B = JSON.parse_string(FileAccess.get_file_as_string(w.surv.path())); _vgl(A, B, "")
func _vgl(a, b, p: String) -> void:
	if a is Dictionary and b is Dictionary:
		for k in a: if not b.has(k): print("NEU fehlt ", p, "/", k, " = ", str(a[k]).left(80))
		for k in b:
			if not a.has(k): print("NEU dazu ", p, "/", k, " = ", str(b[k]).left(80))
			else: _vgl(a[k], b[k], p + "/" + str(k))
	elif a is Array and b is Array:
		if a.size() != b.size(): print("NEU Länge ", p, " ", a.size(), " → ", b.size(), " ", str(a).left(90), " → ", str(b).left(90))
		else: for i in a.size(): _vgl(a[i], b[i], p + "[%d]" % i)
	elif a is float and b is float:
		if absf(a - b) > maxf(8.0, absf(a) * 0.1): print("NEU Zahl ", p, " ", a, " → ", b)
	elif a != b: print("NEU anders ", p, " ", str(a).left(60), " → ", str(b).left(60))

func nix() -> void: pass   # nur Weltaufbau, zum Suchen seltener Abstürze beim Laden

func titel() -> void:
	var T = w.title; var S = w.surv; w.touch.on = true
	S.save_game(); var js := FileAccess.get_file_as_string(S.path())
	for k in [1, 2, 3]: S.write_save(js, k)
	var schlecht := 0; var bild := OS.get_environment("KD_TITELBILD")
	for gr in [Vector2i(2576, 1185), Vector2i(1334, 750), Vector2i(2388, 1668)]:   # großes iPhone, kleines iPhone, iPad
		get_tree().root.size = gr; w.apply_opts()
		for f in ["show_title", "_confirm_new", "show_volk", "show_testwelt", "show_slots", "show_create", "show_options", "show_achievements", "show_credits", "show_import", "show_log", "show_pause"]:
			if f in ["show_options", "show_credits"]: T.call(f, "title")
			else: T.call(f)
			await wait(1.2)
			var vs: Vector2 = T.root.get_viewport_rect().size; var n := 0
			for b in T.root.find_children("*", "BaseButton", true, false):
				if not b.is_visible_in_tree(): continue
				var u: Node = b; while u != T.root and not (u is ScrollContainer): u = u.get_parent()
				if u is ScrollContainer: b = u   # im Rollfeld: das Feld selbst muss sichtbar sein
				var r: Rect2 = b.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, b.size); n += 1
				if not Rect2(Vector2.ZERO, vs).grow(1.0).encloses(r): schlecht += 1; print("TITEL ", gr, " ", f, " außerhalb: ", b.name, " ", b.get("text"), " ", r)
			if n == 0: schlecht += 1; print("TITEL ", gr, " ", f, " ohne Knopf")
			w.player.set_first_person(true); w.player.set_tool("pick"); await wait(0.3)
			if w.player._vm and w.player._vm.visible: schlecht += 1; print("TITEL ", f, " Ego-Hand sichtbar")
			if bild != "" and gr.x == 2576: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [bild, f])
	for k in ["sword", "axe", "pick", "ham", "spear", "rod"]:   # Griff nie auf null zurückgesetzt (sonst Waffe verkehrt herum)
		if load("res://scripts/weapons.gd").hold(Node3D.new(), k).rotation_degrees.is_zero_approx(): schlecht += 1; print("TITEL Griff verkehrt: ", k)
	print("TITEL Fehler: ", schlecht)

## speer: geht der Speer in irgendeiner Bewegung durch Kopf, Rumpf oder Boden?
func speer() -> void:
	await wait(2.0)
	var p: Vector3 = w.player.global_position + Vector3(0, 0, -6); p.y = w.h(p.x, p.z)
	var m = w.creatures.spawn("speertraeger", p, {"warn": false, "aggro_r": 0.0}); m.set_process(false); m.set_physics_process(false)
	var sk: Skeleton3D = m.model.skel; var ap: AnimationPlayer = m.model.anim; var sp: Node3D; var schlecht := 0
	for n in m.find_children("*", "Node3D", true, false):
		if n.get_parent() is BoneAttachment3D and n.get_parent().bone_name == "hand_r": sp = n
	var ort := func(b: String) -> Transform3D: return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))
	for an in ["idle", "walk", "run", "attack", "hit"]:
		m._play(an, 0.0, 1.0, true); var f := 0
		for kk in 12:
			ap.seek(kk / 12.0 * ap.current_animation_length, true); sk.force_update_all_bone_transforms()
			var st: Transform3D = ort.call("hand_r") * sp.transform; var a := st * Vector3(0, -0.72, 0); var b := st * Vector3(0, 1.58, 0)
			var hals: Vector3 = ort.call("spine006").origin; var kopf := hals + Vector3(0, 0.22, 0)
			var c := Geometry3D.get_closest_points_between_segments(a, b, ort.call("spine").origin, hals)
			if kopf.distance_to(Geometry3D.get_closest_point_to_segment(kopf, a, b)) < 0.36 or c[0].distance_to(c[1]) < 0.21 or minf(a.y, b.y) < m.global_position.y - 0.05:
				f += 1; print("  SPEER %s Bild %d: Kopf %.2f Rumpf %.2f Boden %.2f" % [an, kk, kopf.distance_to(Geometry3D.get_closest_point_to_segment(kopf, a, b)), c[0].distance_to(c[1]), minf(a.y, b.y) - m.global_position.y])
		print("SPEER ", an, " Haltung ", sp.rotation_degrees, " Berührungen ", f, " von 12"); schlecht += f
	print("SPEER Fehler: ", schlecht)

## anfang: Kommt man ohne Werkzeug zu einer Axt (Wald, Schnee, Wüste, an jedem Ort)? Sind Felsen fest?
func anfang() -> void:
	await wait(2.0)
	var pl = w.player; var schlecht := 0; w.surv.god = true; w.creatures.process_mode = Node.PROCESS_MODE_DISABLED
	var aeste: Array = w.res.filter(func(r): return r["kind"] == "ast" and r["alive"]); var kiesel: Array = w.res.filter(func(r): return r["kind"] == "kiesel" and r["alive"])
	var zahl := func(l: Array, p: Vector3, m: float) -> int: return l.filter(func(r): return Vector2(r["t"].origin.x - p.x, r["t"].origin.z - p.z).length() < m).size()
	print("ANFANG Äste ", aeste.size(), " Kiesel ", kiesel.size())
	for o in w.realm.places:
		var a: int = zahl.call(aeste, o["pos"], 45.0); var k: int = zahl.call(kiesel, o["pos"], 45.0)
		if a < 5 or k < 5: schlecht += 1; print("ANFANG wenig bei ", o["nm"], " Biom ", Biome.bei(o["pos"]), ": Äste ", a, " Kiesel ", k)
	var rng := RandomNumberGenerator.new(); rng.seed = 3; var leer := [0, 0, 0, 0]; var n := [0, 0, 0, 0]
	for i in 400:
		var p := Vector3(rng.randf_range(-0.42, 0.42) * w.SIZE, 0, rng.randf_range(-0.42, 0.42) * w.SIZE)
		if not w.walkable(p): continue
		var b: int = Biome.bei(p); n[b] += 1
		if zahl.call(aeste, p, 40.0) < 4: leer[b] += 1
	print("ANFANG Stellen mit unter 4 Ästen in 40 m (Gras, Schnee, Wüste, Dschungel): ", leer, " von ", n)
	# echter Ablauf: zwei Äste und zwei Kiesel aufheben, Axt herstellen
	w.surv.inv = {}; w.surv.tools = {"hand": 0}; w.surv.sel = 0
	for l in [aeste, kiesel]:
		for i in 2:
			var o: Vector3 = l[i * 7]["t"].origin; pl.global_position = Vector3(o.x, w.h(o.x, o.z + 1.0) + 0.1, o.z + 1.0); pl.velocity = Vector3.ZERO; await wait(0.3)
			var tg: Dictionary = w.find_target(pl.global_position, Vector3(0, 0, -1)); w.target = tg
			if tg.get("k") != "res": schlecht += 1; print("ANFANG kein Ziel: ", tg); continue
			w.gather_done(w.res[tg["i"]]["kind"], tg["i"])
	print("ANFANG Inventar ", w.surv.inv); w.surv.craft(w.surv.recipes.filter(func(r): return r.get("id", "") == "axe")[0])
	if not w.surv.owns("axe"): schlecht += 1; print("ANFANG keine Axt")
	# Felsen: aus vier Richtungen dagegenlaufen, danach mit der Spitzhacke erreichbar
	var fe: Array = w.res.filter(func(r): return r["kind"] == "fels" and r["alive"] and w.walkable(r["t"].origin + Vector3(0, 0, 4))); var durch := 0; var fern := 0; var zahlf := 0
	for i in mini(24, fe.size()):
		var t: Transform3D = fe[i * int(fe.size() / 24.0)]["t"]; var s: float = t.basis.get_scale().x; var ri := Vector3(1, 0, 0).rotated(Vector3.UP, i * 1.3)
		var st: Vector3 = t.origin + ri * (0.8 * s + 1.2); st.y = w.h(st.x, st.z) + 0.1; pl.global_position = st; pl.velocity = Vector3.ZERO; await get_tree().physics_frame; await get_tree().physics_frame
		if absf(w.h(t.origin.x, t.origin.z) - w.h(st.x, st.z)) > 0.4: continue
		zahlf += 1
		var nah := 99.0
		for k in 90:
			pl.velocity = Vector3(-ri.x * 4.0, -2.0, -ri.z * 4.0); pl.move_and_slide(); await get_tree().physics_frame
			if pl.global_position.y < t.origin.y + 0.6 * s: nah = minf(nah, Vector2(pl.global_position.x - t.origin.x, pl.global_position.z - t.origin.z).length())
		if nah < 0.75 * s: durch += 1; print("ANFANG durch Fels: Größe ", s, " Abstand ", nah)
		pl.global_position = t.origin + ri * (0.8 * s + 0.5); var tg: Dictionary = w.find_target(pl.global_position, -ri)
		if tg.get("k") != "res" and tg.get("k") != "tree": fern += 1; print("ANFANG Felsen verdeckt von ", tg)
	print("ANFANG Felsen ", zahlf, " · durchgelaufen ", durch, " · nicht erreichbar ", fern); schlecht += durch + fern
	print("ANFANG Fehler: ", schlecht)

## fest: Woran stößt man sich nicht, obwohl es ein Hindernis für Bewohner ist (Brunnen, Stände, Kisten …)?
func fest() -> void:
	await wait(2.0); w.surv.god = true; w.creatures.process_mode = Node.PROCESS_MODE_DISABLED; w.player.set_physics_process(false)
	var ges := {}; var sum := 0
	var arten := {}
	for o in w.realm.places:
		var art: String = String(o["t"]) + ("w" if o.has("work") else "") + String(w.realm.volk_von(o))
		if int(arten.get(art, 0)) >= 2: continue
		arten[art] = int(arten.get(art, 0)) + 1
		var c: Vector3 = o["pos"]; w.player.global_position = Vector3(c.x, w.h(c.x, c.z) + 14.0, c.z); await wait(5.0)
		var sp: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
		var teile := []
		for n in (o["node"] as Node).find_children("*", "GeometryInstance3D", true, false):
			if n.is_visible_in_tree() and n is MeshInstance3D and n.mesh: teile.append([n, n.global_transform * n.get_aabb()])
		for ob in w.obstacles:
			if Vector2(ob[0].x - c.x, ob[0].z - c.z).length() > 45.0 or ob[1] <= 0.0: continue
			var q := PhysicsShapeQueryParameters3D.new(); var cy := CylinderShape3D.new(); cy.radius = ob[1] * 0.8; cy.height = 0.8; q.shape = cy
			q.transform.origin = Vector3(ob[0].x, w.h(ob[0].x, ob[0].z) + 0.95, ob[0].z); q.collision_mask = w.player.collision_mask
			sum += 1
			if not sp.intersect_shape(q, 1).is_empty(): continue
			var best := ""; var bv := 1e9
			for t in teile:
				if (t[1] as AABB).grow(0.05).has_point(q.transform.origin) and (t[1] as AABB).get_volume() < bv: bv = (t[1] as AABB).get_volume(); best = str((o["node"] as Node).get_path_to(t[0])).left(70)
			var k := "%s r%.1f %s" % [art, ob[1], best]; ges[k] = int(ges.get(k, 0)) + 1
	for k in ges: print("FEST ohne Körper: ", ges[k], "x ", k)
	print("FEST Hindernisse ", sum, " · ohne Körper ", ges.values().reduce(func(a, b): return a + b, 0))

## boden: ablegen, dazulegen, aufheben, Werkzeug mit Zustand, Speichern/Laden, im Haus, am Wasser
func boden() -> void:
	await wait(2.0); w.surv.god = true; w.creatures.process_mode = Node.PROCESS_MODE_DISABLED
	var B = w.boden; var s = w.surv; var pl = w.player; var f := 0
	var ok := func(t: String, b: bool) -> void:
		if not b: f += 1
		print("BODEN ", t, ": ", "OK" if b else "FEHLER")
	pl.set_physics_process(false); s.inv = {"wood": 30, "stone": 5, "berry": 3}; s.give_tool("axe"); s.tools["axe"] = 17; s.tier["axe"] = 2; s.select(maxi(0, s.hotbar.find("axe")))
	ok.call("1 Holz ablegen", B.ablegen("wood", 1) and s.count("wood") == 29 and B.items.size() == 1)
	ok.call("Rest wird dazugelegt", B.ablegen("wood", 29) and s.count("wood") == 0 and B.items.size() == 1 and int(B.items[0]["n"]) == 30)
	ok.call("Axt ablegen, Hand leer", B.ablegen("axe") and not s.owns("axe") and s.equipped() == "hand" and B.items.size() == 2)
	ok.call("Hand und nichts gehen nicht", not B.ablegen("hand") and not B.ablegen("gem"))
	ok.call("liegt auf dem Boden", B.items.all(func(it): return absf(float(it["p"].y) - w.h(it["p"].x, it["p"].z)) < 0.3))
	var d: Array = JSON.parse_string(JSON.stringify(B.save_state())); B.load_state(d); ok.call("Speichern und Laden", B.items.size() == 2 and int(B.items[0]["n"]) == 30)
	var a: float = pl.model_yaw; var fwd := Vector3(sin(a), 0, cos(a))
	for i in 2:
		var tg: Dictionary = w.find_target(pl.global_position, (B.items[0]["p"] - pl.global_position).normalized())
		ok.call("Ziel: " + w.target_text(tg), tg.get("k") == "boden")
		if tg.get("k") == "boden": B.aufheben(tg["i"])
	ok.call("alles wieder da, Axt mit Zustand und Stufe", s.count("wood") == 30 and s.owns("axe") and int(s.tools["axe"]) == 17 and s.tier_of("axe") == 2 and B.items.is_empty())
	s.leicht = false; var kg: float = s.load_kg(); B.ablegen("wood", 30); ok.call("Gewicht sinkt", s.load_kg() < kg)
	for k in s.NM: if k != "hand": var m: ArrayMesh = B._modell(k); if m == null or m.get_surface_count() == 0: f += 1; print("BODEN Modell fehlt ", k)
	print("BODEN Fehler: ", f)

## steck: wer läuft in Dörfern, Burgen und Werkstädten auf der Stelle? Vormittag, Abend, Nacht, Morgen; auch Wachen
func steck() -> void:
	await wait(2.0); w.surv.god = true; w.weather.forced = 0; w.player.set_physics_process(false); w.player.visible = false; Engine.time_scale = 3.0
	var arten := {}; var summe := 0; var nur := OS.get_environment("KD_ART")
	for o in w.realm.places:
		var art: String = String(o["t"]) + ("w" if o.has("work") else ""); if int(arten.get(art, 0)) >= (2 if art == "v" else 1) or (nur != "" and nur != art): continue
		arten[art] = int(arten.get(art, 0)) + 1
		var c: Vector3 = o["pos"]; w.player.global_position = Vector3(c.x, w.h(c.x, c.z) + 25.0, c.z); w.tod = 0.35; await wait(8.0)
		for zeit in [0.35, 0.8, 0.97, 0.27]:
			var alt := {}; var steht := {}; var lauf := 0; var fest := 0; var drin := 0; var wo := []; w.tod = zeit
			for i in 24:
				await wait(2.0); w.tod = zeit
				for x in w.settlers.list + w.creatures.list:
					if not is_instance_valid(x) or not x.visible or x.position.distance_to(c) > 45.0: continue
					if x.perch < -1e8 and not w.walkable(x.position): drin += 1
					var an: String = x.anim if "anim" in x else ""
					if x.speed > 0.3 or an in ["Walk", "Jog_Fwd", "Walk_Carry"]:
						lauf += 1
						if alt.has(x) and alt[x].distance_to(x.position) < 0.6:
							fest += 1; steht[x] = int(steht.get(x, 0)) + 1
							if int(steht[x]) == 3: summe += 1; wo.append("%s r%.0f st %s vw %s" % [x.get("nm") if x.get("nm") else x.get("kind"), x.position.distance_to(c), x.state, (x.vwork.get("spot", {}) as Dictionary).get("k", "-") if "vwork" in x else "-"])
						else: steht[x] = 0
					alt[x] = x.position
			print("STECK ", o["nm"], " (", art, ") Zeit ", zeit, " · Laufproben ", lauf, " · am Fleck ", fest, " · im Hindernis ", drin, " · hängt über 6 s: ", wo.slice(0, 8))
	Engine.time_scale = 1.0; print("STECK Fehler: ", summe)

## steinbruch: Siedler mit Beruf Steinmetz baut die (jetzt festen) Felsen ab und kommt überall heran
func steinbruch() -> void:
	await wait(2.0); w.surv.god = true; w.weather.forced = 0; Engine.time_scale = 4.0; w.player.set_physics_process(false)
	var fe: Array = w.res.filter(func(r): return r["kind"] == "fels" and r["alive"] and w.walkable(r["t"].origin + Vector3(0, 0, 3.5)) and w.walkable(r["t"].origin + Vector3(3.5, 0, 0))); var gut := 0; var n := 0
	var b: Vector3 = w.settlers.base(); fe.sort_custom(func(x, y): return x["t"].origin.distance_to(b) < y["t"].origin.distance_to(b))   # wie im Spiel: Felsen rund um die Siedlung, dort gilt die Wegsuche
	for i in mini(8, fe.size()):
		var r: Dictionary = fe[i]; var o: Vector3 = r["t"].origin; w.player.global_position = o + Vector3(0, 12, 0); await wait(1.0)
		var x = w.settlers.spawn({"nm": "Test%d" % i, "male": true, "rec": true}, o + Vector3(6, 0, 5)); x.set_job(2); x.task = {"k": "rock", "i": w.res.find(r), "n": 0}; n += 1
		for k in 60:
			await wait(1.0); w.tod = 0.4
			if not r["alive"] or int(r["hp"]) < 6 or not x.carry.is_empty(): gut += 1; break
			if x.task.is_empty() or x.task.get("k") != "rock": x.task = {"k": "rock", "i": w.res.find(r), "n": 0}
		if gut < i + 1 - (n - 1 - gut) and r["alive"] and int(r["hp"]) >= 6: print("STEIN nicht erreicht: Größe ", r["t"].basis.get_scale().x, " Abstand ", x.position.distance_to(o), " state ", x.state)
		x.queue_free(); w.settlers.list.erase(x)
	Engine.time_scale = 1.0; print("STEIN abgebaut ", gut, " von ", n)

## Karte: echte Fingereingaben – laufen gesperrt, Zoom, Verschieben, Markieren, Löschen, ✕, Speichern
func karte() -> void:
	await wait(2.0); w.surv.god = true; w.touch.on = true; var M = w.map; var pl = w.player
	var ok := func(n: String, b: bool): print("KARTE ", n, ": ", "OK" if b else "FEHLER")
	var tip := func(i: int, p: Vector2, an: bool): var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = an; w.get_viewport().push_input(e, true)
	var zieh := func(i: int, p: Vector2): var e := InputEventScreenDrag.new(); e.index = i; e.position = p; w.get_viewport().push_input(e, true)
	tip.call(0, Vector2(120, 400), true); zieh.call(0, Vector2(120, 320)); await wait(0.5); ok.call("vorher läuft der Stick", w.touch.stick_id == 0)
	M.toggle(); await wait(0.3); var p0: Vector3 = pl.global_position; ok.call("Stick losgelassen", w.touch.stick_id == -1)
	if M.feld.size.x < 10.0: M.feld.position = Vector2(300, 60); M.feld.size = Vector2(490, 490); M.knopf = {"zu": Rect2(1000, 10, 44, 44), "plus": Rect2(730, 400, 48, 48), "1": Rect2(600, 10, 44, 44)}   # ohne Bildschirm wird nicht gezeichnet
	var c: Vector2 = M.feld.position + M.feld.size * 0.5
	tip.call(0, Vector2(120, 400), true); zieh.call(0, Vector2(120, 300)); await wait(1.0); tip.call(0, Vector2(120, 300), false)
	ok.call("Figur bleibt stehen", Vector2(pl.global_position.x - p0.x, pl.global_position.z - p0.z).length() < 0.05 and w.touch.stick_id == -1)
	tip.call(1, c + Vector2(-50, 0), true); tip.call(2, c + Vector2(50, 0), true); zieh.call(2, c + Vector2(150, 0)); tip.call(2, c + Vector2(150, 0), false); tip.call(1, c + Vector2(-50, 0), false)
	ok.call("zwei Finger zoomen (%.2f), keine Markierung" % M.zoom, absf(M.zoom - 2.0) < 0.05 and M.wp.is_empty())
	M.mitte = Vector2.ZERO; tip.call(1, c, true); zieh.call(1, c + Vector2(-80, 0)); tip.call(1, c + Vector2(-80, 0), false); ok.call("ziehen verschiebt", M.mitte.x > 10.0 and M.wp.is_empty())
	tip.call(1, (M.knopf["1"] as Rect2).get_center(), true); tip.call(1, (M.knopf["1"] as Rect2).get_center(), false); tip.call(1, c, true); tip.call(1, c, false)
	ok.call("antippen markiert mit gewähltem Zeichen", M.wp.size() == 1 and M.wp[0][2] == 1 and Vector2(M.wp[0][0], M.wp[0][1]).distance_to(M.mitte) < 0.2)
	var sv = JSON.parse_string(JSON.stringify(w.save_state())); ok.call("Markierung im Spielstand", sv["wp"].size() == 1)
	tip.call(1, c + Vector2(5, 0), true); tip.call(1, c + Vector2(5, 0), false); ok.call("nochmal antippen löscht", M.wp.is_empty())
	var z0: float = M.zoom; tip.call(1, (M.knopf["plus"] as Rect2).get_center(), true); tip.call(1, (M.knopf["plus"] as Rect2).get_center(), false); ok.call("Plus zoomt, setzt nichts", M.zoom > z0 and M.wp.is_empty())
	tip.call(1, (M.knopf["zu"] as Rect2).get_center(), true); tip.call(1, (M.knopf["zu"] as Rect2).get_center(), false); ok.call("✕ schließt", not M.visible)
	await wait(0.2); tip.call(3, Vector2(120, 400), true); ok.call("danach geht der Stick wieder", w.touch.stick_id == 3); tip.call(3, Vector2(120, 400), false)
	M.toggle(); w.ui.toggle(); await wait(0.2); ok.call("anderes Fenster schließt die Karte", not M.visible and w.ui.open); w.ui.toggle()
	print("KARTE fertig"); w.get_tree().quit()

## Gelände ebnen, während Kacheln kommen und gehen (danach auf „array_index“ und Absturz achten)
func kacheln() -> void:
	await wait(1.0); w.surv.god = true; w.player.set_physics_process(false); var S: float = w.SIZE * 0.5 - 40.0; var n := 0
	for r in 40:
		var p := Vector3(randf_range(-S, S), 0, randf_range(-S, S)); w.player.global_position = Vector3(p.x, w.h(p.x, p.z) + 1.0, p.z)
		for k in 6:
			for i in randi_range(1, 12): await get_tree().process_frame
			w.level_here(p.x + randf_range(-30, 30), p.z + randf_range(-30, 30), 2.2, true); n += 1
	print("KACHELN ", n, " mal geebnet: OK")
	get_tree().quit()

## Marsch: Knöpfe „Automatisch“ und „Überspringen“ mit echten Fingern
func marschknopf() -> void:
	await wait(2.0); w.surv.god = true; w.touch.on = true; w.touch.visible = true; var L = w.laufbahn; var F = L.feldzug
	var ok := func(n: String, b: bool): print("MKNOPF ", n, ": ", "OK" if b else "FEHLER")
	var tip := func(k: String):
		w.touch._layout(); if not w.touch.btns.has(k): return
		for an in [true, false]: var e := InputEventScreenTouch.new(); e.index = 4; e.position = w.touch.btns[k][0]; e.pressed = an; w.get_viewport().push_input(e, true)
	L.start("rom"); L.verdienst(40); F._t = 1e9; await wait(0.5); w.touch._layout(); ok.call("ohne Marsch keine Knöpfe", not w.touch.btns.has("skip"))
	ok.call("Feldzug", F.rufen()); var p: Vector3 = F.zug["p"]; w.player.global_position = Vector3(p.x, w.h(p.x, p.z) + 0.3, p.z); await wait(1.5); F.zug["t"] = 0.0; await wait(0.5)
	w.touch._layout(); ok.call("Knöpfe beim Marsch da", F.marsch() and w.touch.btns.has("skip") and w.touch.btns.has("auto"))
	tip.call("auto"); ok.call("Automatik an", F.auto); var a: Vector3 = F.zug["p"]; var weit := 0.0; Engine.time_scale = 3.0
	for i in 30: await wait(1.0); weit = maxf(weit, F._fern(F._reihe_spieler())) if F.marsch() and i > 2 else weit
	Engine.time_scale = 1.0; ok.call("30 s mitgelaufen (%d m), größter Abstand zum Platz %.1f m" % [int(a.distance_to(F.zug["p"])), weit], F.auto and a.distance_to(F.zug["p"]) > 30.0 and weit < 6.0)
	Input.action_press("move_f"); await wait(0.2); Input.action_release("move_f"); ok.call("selbst steuern beendet die Automatik", not F.auto)
	var z0: float = (F.ort()["pos"] as Vector3).distance_to(F.zug["p"]); tip.call("skip"); await wait(0.3); ok.call("Überspringen: %d m → %d m" % [int(z0), int((F.ort()["pos"] as Vector3).distance_to(F.zug["p"]))], (F.ort()["pos"] as Vector3).distance_to(F.zug["p"]) < 80.0)
	print("MKNOPF fertig"); w.get_tree().quit()

## Ego-Hand: nach Werkzeug- und Sichtwechseln bleibt nichts an der Kamera hängen
func egohand() -> void:
	await wait(1.5); var pl = w.player; pl.set_first_person(false); await wait(0.5); var n0: int = pl.cam.get_child_count()
	pl.set_first_person(true); await wait(0.3)
	for k in ["axe", "sword", "hand", "pick", "bow", "axe"]: pl.set_tool(k); pl._vm_build(); await wait(0.3)
	print("EGO Ego-Sicht: ", pl.cam.get_child_count() - n0, " Teile (Hand, Arm, Ärmel, Spur): ", "OK" if pl.cam.get_child_count() - n0 == 4 else "FEHLER")
	pl.set_first_person(false); await wait(0.5)
	print("EGO Sicht von hinten: ", pl.cam.get_child_count() - n0, " Reste: ", "OK" if pl.cam.get_child_count() == n0 else "FEHLER"); w.get_tree().quit()

## Ego-Kampf mit Schwert und Schild (ego_kampf.gd): Modell, wechselnde Hiebe, gemerkter Klick, Taumeln, Abstand, Volltreffer, Blocken
func egokampf() -> void:
	var ok := func(n: String, b: bool): print("EKAMPF ", n, ": ", "OK" if b else "FEHLER")
	var tr: SceneTree = w.get_tree(); var p = w.player; var s = w.surv
	w.tod = 0.45; s.god = true; w.weather.forced = 0
	for t in ["sword", "gsword", "shield"]: s.give_tool(t)
	var o: Vector3 = p.global_position
	for k in 400:   # ebener, freier Fleck
		var q := o + Vector3(cos(k * 0.7), 0, sin(k * 0.7)) * (6.0 + k * 0.3)
		var frei := true
		for d in 9: var e := q + Vector3(cos(d * 0.7), 0, sin(d * 0.7)) * (0.0 if d == 0 else 4.0); frei = frei and w.walkable(e) and absf(w.h(e.x, e.z) - w.h(q.x, q.z)) < 0.3
		if frei: o = q; break
	var hin := func(): p.global_position = Vector3(o.x, w.h(o.x, o.z) + 0.1, o.z); p.yaw = 0.0; p.pitch = -0.05
	var nimm := func(t: String): for i in s.hotbar.size(): if s.hotbar[i] == t: s.sel = i; w.on_equip(t); return
	var feind := func(ab: float):
		for c in w.creatures.list.duplicate(): if is_instance_valid(c) and c.position.distance_to(o) < 30.0: w.creatures.remove(c)
		var c = w.creatures.spawn("bandit", Vector3(o.x, w.h(o.x, o.z - ab), o.z - ab)); c.hp = 9999.0; c.home = o; return c
	nimm.call("sword"); print("EKAMPF in der Hand ", s.equipped(), " Leiste ", s.hotbar)
	p.set_first_person(true); hin.call(); for i in 12: await tr.physics_frame
	ok.call("Schwert mit eigenem Hieb und Spur", p._vm_art == "klinge" and is_instance_valid(p._vm_spur))
	ok.call("Schild und linker Arm in der Ego-Sicht", is_instance_valid(p._vm_l) and is_instance_valid(p._vm_larm))
	# Hiebe, gemerkter Klick, Schaden
	var c = feind.call(1.9); await tr.physics_frame; var hp: float = c.hp; var hb := []; var maxt := 0.0; var gleich := 0; var letzte := -1.0; var starts := 0
	p.start_attack(); starts = 1; hb.append(p.hieb_n); var gedrueckt := 1; var z0: float = w.clock
	for i in 400:
		await tr.physics_frame
		if p.atk_t >= 0.0 and letzte > p.atk_t: starts += 1; hb.append(p.hieb_n)
		letzte = p.atk_t
		if p.atk_t > 0.35 and gedrueckt < 4 and not p.atk_merk: p._act(); gedrueckt += 1
		maxt = maxf(maxt, c.taumel)
		if p.atk_t < 0.0: break
	print("EKAMPF Hiebe ", hb, " Schaden ", hp - c.hp, " Taumeln höchstens ", snappedf(maxt, 0.01), " in ", snappedf(w.clock - z0, 0.01), " s")
	ok.call("vier Klicks hintereinander, vier Schläge", starts == 4)
	ok.call("Hiebe wechseln, dritter von oben", hb.size() == 4 and hb[0] != hb[1] and hb[2] == 2 and hb[3] != 2)
	ok.call("drei Treffer plus Volltreffer", hp - c.hp > 18.0 * 4.4)
	ok.call("Gegner taumelt, beim Volltreffer länger", maxt > 0.5)
	# schwere Waffe: dritter Treffer muss gehen
	nimm.call("gsword"); hin.call(); for i in 10: await tr.physics_frame
	c = feind.call(1.9); await tr.physics_frame; p.combo = 0; var voll := false
	for n in 3:
		hin.call(); c.position = Vector3(o.x, w.h(o.x, o.z - 1.9), o.z - 1.9); p.start_attack(); if p.hieb_n == 2: voll = true
		for i in 200: await tr.physics_frame; if p.atk_t < 0.0: break
	ok.call("Großschwert: Volltreffer beim dritten Treffer", voll)
	var clips := []   # auch von außen drei verschiedene Hiebe (Besitzer 02.01.: „auch in Third Person kontrolliert?“)
	for t in ["sword", "gsword"]:
		nimm.call(t); for n3 in 3: p.hieb_n = [1, 0, 0][n3]; p._hieb_zeit = w.clock if n3 == 1 else -9.0; p.combo = 2 if n3 == 2 else 0; p._last_hit = w.clock; p.atk_t = -1.0; p.start_attack(); clips.append(p.model.cur)
	p.atk_t = -1.0; p.combo = 0
	ok.call("von außen: %s" % [clips], clips == ["hieb0", "hieb1", "hieb2", "zwei0", "zwei1", "zwei2"])
	# Abstand und Blocken
	nimm.call("sword"); hin.call(); c = feind.call(6.0); c.alert = true; c.aware = 1.0; var sum := 0.0; var n := 0; var nah := 99.0; var an := 0; var weit := 0.0
	for i in 480:
		await tr.physics_frame; hin.call()
		if i > 200: var d := Vector2(c.position.x - o.x, c.position.z - o.z).length(); sum += d; n += 1; nah = minf(nah, d); weit = maxf(weit, d); an += 1 if c.state == "attack" else 0
	print("EKAMPF Abstand im Mittel ", snappedf(sum / n, 0.01), " m, am nächsten ", snappedf(nah, 0.01), " m, am weitesten ", snappedf(weit, 0.01), " m, im Angriff ", an, " von ", n, ", jetzt ", c.state)
	ok.call("Gegner hält Abstand, greift aber an", sum / n > 1.7 and sum / n < 2.3 and an > n * 0.8)
	s.god = false; s.hp = 100.0; p._vm_stoss = 0.0; p.blocking = true; w.damage_player(10.0, c); var mit: float = 100.0 - s.hp; var st: float = p._vm_stoss
	s.hp = 100.0; p.blocking = false; w.damage_player(10.0, c); var ohne: float = 100.0 - s.hp; s.hp = 100.0; s.god = true
	ok.call("Blocken: Schild zuckt, weniger Schaden (%.1f statt %.1f)" % [mit, ohne], st > 0.9 and mit < ohne * 0.6)
	p.set_first_person(false); for i in 5: await tr.process_frame
	var rest := 0
	for k in p.cam.get_children(): if not k.is_queued_for_deletion(): rest += 1
	ok.call("Sicht von hinten: nichts hängt an der Kamera", rest == 0)

## Testwelt (testwelt.gd), mit --testwelt=kampf starten: Feld, Ausrüstung, Feinde, Nachschub, Tod ohne Verlust, kein Spielstand angefasst
func testwelt() -> void:
	var ok := func(n: String, b: bool): print("TESTW ", n, ": ", "OK" if b else "FEHLER")
	var T = w.testwelt; var s = w.surv; var p = w.player; var S = s.path()
	var f := FileAccess.open(S, FileAccess.WRITE); f.store_string("{\"probe\": 1}"); f.close()   # fremder Spielstand darf sich nicht ändern
	s.save_game(); s.save_hand()
	ok.call("Spielstand unberührt", FileAccess.get_file_as_string(S) == "{\"probe\": 1}")
	var sp: Vector2 = w.ground_span(T.mitte.x - 17.0, T.mitte.z - 17.0, T.mitte.x + 17.0, T.mitte.z + 17.0)
	ok.call("Feld eben (%.2f m)" % (sp.y - sp.x), sp.y - sp.x < 0.1)
	ok.call("Schwert in der Hand, Leiste voll", s.equipped() == "sword" and not s.hotbar.has(""))
	ok.call("alle Waffen und Pfeile da", (T.LEISTE + T.WAFFEN).all(func(t): return t == "hand" or s.owns(t)) and s.count("arw") > 50)
	ok.call("Spieler im Feld", absf(p.global_position.x - T.mitte.x) < 17.0 and absf(p.global_position.z - T.mitte.z) < 17.0 and absf(p.global_position.y - T.mitte.y) < 0.6)
	ok.call("drei Feinde warten", T.lebend() == 3)
	var schwebt := 0; var nb := 0
	for tr in w.trees:
		if not tr["alive"] or Vector2(tr["t"].origin.x - T.mitte.x, tr["t"].origin.z - T.mitte.z).length() > 60.0: continue
		nb += 1; var g: float = w.h(tr["t"].origin.x, tr["t"].origin.z); var fern: float = 0.0
		if tr.has("imp"): fern = ((tr["imp"][2] as Transform3D).origin.y - float(w.imp.info[tr["path"]][1]) * tr["t"].basis.get_scale().y) - g if w.imp else 0.0
		if tr["t"].origin.y - g > 0.3 or fern > 0.3: schwebt += 1; print("  Baum ", String(tr["path"]).get_file(), " Abstand ", snappedf(Vector2(tr["t"].origin.x - T.mitte.x, tr["t"].origin.z - T.mitte.z).length(), 0.1), " Lage ", snappedf(tr["t"].origin.y - g, 0.01), " nah ", snappedf((tr["parts"][0][0] as MultiMesh).get_instance_transform(tr["parts"][0][1]).origin.y - g, 0.01), " fern ", snappedf(fern, 0.01))
	ok.call("kein Baum schwebt (%d von %d)" % [schwebt, nb], schwebt == 0)
	var stoert := []
	for x in range(-16, 17, 2): for z in range(-16, 17, 2):
		var g: Dictionary = w.find_target(T.mitte + Vector3(x, 0.1, z), Vector3(0, 0, -1)); if not g.is_empty() and g.get("k", "") != "creature": stoert.append([x, z, g.get("k", "")])
	ok.call("nichts fängt den Angriffsknopf ab %s" % [stoert], stoert.is_empty())
	await wait(4.0); ok.call("Start ist ruhig (%.0f von %.0f, %s)" % [s.hp, s.max_hp(), T.feinde.map(func(c): return [c.state, snappedf(c.position.distance_to(p.global_position), 0.1)])], s.hp >= s.max_hp() and T.feinde.all(func(c): return c.state != "attack"))
	for c in T.feinde: c.take_damage(999.0, p)
	ok.call("alle besiegt", T.lebend() == 0)
	await wait(T.PAUSE + 1.0); ok.call("neue Feinde kommen", T.lebend() == 3)
	for k in T.FEINDE:
		T.art = k; T.zahl = 2; T.welle(); await wait(0.3)
		ok.call("Feind " + k, T.lebend() == 2 and T.feinde.all(func(c): return c.is_inside_tree() and absf(c.position.y - T.mitte.y) < 0.6))
	T.art = "bandit"; T.still = true; s.hp = s.max_hp(); T.welle(); T.feinde[0].position = p.global_position + Vector3(0, 0, -1.5); await wait(3.0)
	ok.call("Stillstehen: kein Schaden (%.0f von %.0f)" % [s.hp, s.max_hp()], s.hp >= s.max_hp()); T.still = false; T.welle(); T.feinde[0].position = p.global_position + Vector3(0, 0, -2.0); await wait(6.0)
	ok.call("Angreifen: Schaden (%d)" % int(s.hp), s.hp < s.max_hp())
	var t0: int = s.tools.size(); w.player_die(); await wait(4.0)
	ok.call("nach dem Tod wieder am Start, nichts verloren", not w.player_dead and s.hp >= s.max_hp() and s.tools.size() == t0 and p.global_position.distance_to(T.mitte + Vector3(0, 0, T.H - 4.0)) < 2.0)
	for x in ["", "shield2"]: T.schild = x; T._schutz(); ok.call("Schild „%s“" % x, s.owns("shield") == false and s.owns("shield2") == (x == "shield2"))
	T.open(); await wait(0.5); ok.call("Auswahlfenster offen", w.ui.open); w.ui.close_window()
	ok.call("Spielstand immer noch unberührt", FileAccess.get_file_as_string(S) == "{\"probe\": 1}")
	var platten := []   # vergessene Hilfskörper in Tiermodellen (weiße Bodenplatte unter dem Hirsch)
	for k in ["hirsch", "huhn", "wildschwein", "wildschaf"]:
		for i in 6:
			var c = w.creatures.spawn(k, T.mitte); if c.model.find_children("*", "MeshInstance3D", true, false).any(func(m): return m.skin == null and m.get_parent().get_class() != "BoneAttachment3D"): platten.append(k)
			w.creatures.remove(c)
	ok.call("Tiere ohne Bodenplatte %s" % [platten], platten.is_empty())

## Ruckler beim Waffenwechsel: Zeit je Wechsel in ms, erste und zweite Runde (beide Sichten)
func wechsel() -> void:
	var p = w.player; var s = w.surv
	for ego in [true, false]:
		p.set_first_person(ego); await wait(0.5)
		for runde in 3:
			var z := []
			for i in s.hotbar.size():
				var t0 := Time.get_ticks_usec(); s.select(i); var a := Time.get_ticks_usec() - t0
				var mx := 0; for k in 6: var t1 := Time.get_ticks_usec(); await get_tree().process_frame; mx = maxi(mx, Time.get_ticks_usec() - t1)
				z.append("%s %.1f+%.1f" % [s.hotbar[i], a / 1000.0, mx / 1000.0])
			print("WECHSEL ", "Ego " if ego else "hinten ", runde, ": ", ", ".join(z))
