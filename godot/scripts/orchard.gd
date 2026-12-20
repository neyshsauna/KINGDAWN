extends Node
## Obstbäume (Nutzer 20.12.): ein Teil der Laubbäume trägt Äpfel, Birnen oder Kirschen.
## Frühling Blüte (Blätter-Shader), Sommer kleine grüne Früchte, Herbst reif und pflückbar (E), Winter kahl.
## Gepflückte Bäume tragen im nächsten Jahr wieder. Früchte hängen an echten Blattpunkten außen an der Krone.

const KINDS := {
	"apple": {"nm": "Apfelbaum", "verb": "Äpfel pflücken", "n": 42, "r": 0.1, "col": Color(0.86, 0.08, 0.05), "give": [3, 5]},
	"pear": {"nm": "Birnbaum", "verb": "Birnen pflücken", "n": 30, "r": 0.095, "col": Color(0.9, 0.74, 0.16), "give": [3, 4]},
	"cherry": {"nm": "Kirschbaum", "verb": "Kirschen pflücken", "n": 75, "r": 0.05, "early": true, "col": Color(0.62, 0.02, 0.07), "give": [5, 8]},
}
const SHARE := 22   # Prozent der Laubbäume (CommonTree) mit Obst

var world
var fruit := []          # je Obstbaum: {"tree": Index in world.trees, "kind", "inst": [[MultiMesh, idx, Transform3D]], "picked": bool}
var by_tree := {}        # Baumindex → Index in fruit
var _season := -1
var _meshes := {}

func setup(w) -> void:
	world = w
	var cells := {}   # [kind, Zelle] → Transformliste
	var cand_cache := {}
	for i in world.trees.size():
		var tr: Dictionary = world.trees[i]
		var path: String = tr["path"]
		if not path.contains("CommonTree"): continue
		var o: Vector3 = tr["t"].origin
		var hsh := absi(int(o.x * 73.0) * 31 + int(o.z * 37.0) * 17) % 1000
		if hsh >= SHARE * 10 or o.y < world.WATER_H + 0.5: continue
		var kind: String = ["apple", "apple", "pear", "cherry"][hsh % 4]
		if not cand_cache.has(path): cand_cache[path] = _hang_points(path)
		var pts: Array = cand_cache[path]
		if pts.is_empty(): continue
		var rng := RandomNumberGenerator.new(); rng.seed = hsh * 7919 + i
		var f := {"tree": i, "kind": kind, "inst": [], "picked": false}
		var key := [kind, Vector2i(floori(o.x / 32.0), floori(o.z / 32.0))]
		if not cells.has(key): cells[key] = []
		var n: int = KINDS[kind]["n"]
		for k in n:
			var hp: Array = pts[rng.randi() % pts.size()]
			var lp: Vector3 = hp[0] + (hp[1] as Vector3) * 0.05
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.15))
			var xf: Transform3D = tr["t"] * Transform3D(Basis(), lp)
			xf.basis = b   # Frucht nicht mit dem Baum mitskalieren: echte Größe
			cells[key].append([xf, fruit.size()])
			if kind == "cherry":   # Kirschen hängen paarweise
				var x2 := xf; x2.origin += b.x * 0.07; cells[key].append([x2, fruit.size()])
		fruit.append(f); by_tree[i] = fruit.size() - 1
	for key in cells:
		var kind: String = key[0]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _mesh(kind)
		mm.instance_count = cells[key].size()
		for j in cells[key].size():
			var e: Array = cells[key][j]
			mm.set_instance_transform(j, e[0]); fruit[e[1]]["inst"].append([mm, j, e[0]])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 70.0; mi.visibility_range_end_margin = 8.0
		add_child(mi)

## Aufhängepunkte: Blatt-Vertices außen und eher unten an der Krone (Position, Normale) im Modellraum
func _hang_points(path: String) -> Array:
	var out := []
	for part in Models.parts(path):
		var m: Mesh = part[0]; var xf: Transform3D = part[1]
		for s in m.get_surface_count():
			var mat := m.surface_get_material(s)
			if not (mat is ShaderMaterial and String((mat as ShaderMaterial).shader.resource_path).contains("leaves")): continue
			var arr := m.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var c := Vector3.ZERO
			for v in vs: c += v
			c /= maxf(1.0, vs.size())
			var lo := 1e9; var hi := -1e9
			for v in vs: lo = minf(lo, v.y); hi = maxf(hi, v.y)
			for j in range(0, vs.size(), 3):
				var v: Vector3 = vs[j]; var nn: Vector3 = ns[j] if j < ns.size() else Vector3.UP
				var out_dir := Vector3(v.x - c.x, 0, v.z - c.z)
				if out_dir.length() < 0.6: continue
				if v.y > lo + (hi - lo) * 0.62: continue   # obere Krone: dort hängen kaum Früchte sichtbar
				if nn.dot(out_dir.normalized()) < 0.25: continue
				out.append([xf * v, (xf.basis * nn).normalized()])
	return out

## Fruchtform: Drehkörper (Apfel mit Delle, Birne bauchig unten, Kirsche rund) + Stiel; Farbe reift per Shader
func _mesh(kind: String) -> ArrayMesh:
	if _meshes.has(kind): return _meshes[kind]
	var r: float = KINDS[kind]["r"]
	var prof := []   # [Höhe, Radius] von unten nach oben
	match kind:
		"apple": prof = [[-0.92, 0.0], [-0.85, 0.42], [-0.6, 0.88], [-0.2, 1.0], [0.25, 0.97], [0.6, 0.78], [0.8, 0.45], [0.7, 0.0]]
		"pear": prof = [[-0.9, 0.0], [-0.82, 0.62], [-0.5, 0.98], [-0.1, 0.9], [0.3, 0.6], [0.7, 0.42], [1.05, 0.25], [1.2, 0.0]]
		_: prof = [[-1.0, 0.0], [-0.8, 0.6], [-0.3, 1.0], [0.3, 0.98], [0.8, 0.6], [0.95, 0.0]]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG := 10
	for i in prof.size() - 1:
		for s in SEG:
			var a0 := TAU * s / SEG; var a1 := TAU * (s + 1) / SEG
			var p := [prof[i], prof[i + 1]]
			var q := []
			for pr in p:
				for a in [a0, a1]: q.append(Vector3(cos(a) * pr[1] * r, pr[0] * r, sin(a) * pr[1] * r))
			for v in [q[0], q[2], q[1], q[1], q[2], q[3]]:
				st.set_uv(Vector2(0, 0)); st.add_vertex(v)
	var top: float = prof[prof.size() - 1][0] * r
	var sw := 0.006; var sh := r * 0.9 if kind != "cherry" else 0.09
	for s in 4:   # Stiel (Vierkant), UV.x = 1 markiert ihn für die Stielfarbe
		var a0 := TAU * s / 4.0; var a1 := TAU * (s + 1) / 4.0
		var b0 := Vector3(cos(a0) * sw, top - 0.005, sin(a0) * sw); var b1 := Vector3(cos(a1) * sw, top - 0.005, sin(a1) * sw)
		var lean := Vector3(0.012, 0, 0) if kind != "cherry" else Vector3(0.025, 0, 0)
		for v in [b0, b1, b0 + Vector3(0, sh, 0) + lean, b1, b1 + Vector3(0, sh, 0) + lean, b0 + Vector3(0, sh, 0) + lean]:
			st.set_uv(Vector2(1, 0)); st.add_vertex(v)
	st.generate_normals()
	var m := st.commit()
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/fruit.gdshader")
	sm.set_shader_parameter("ripe_col", KINDS[kind]["col"]); sm.set_shader_parameter("early", KINDS[kind].get("early", false))
	m.surface_set_material(0, sm)
	_meshes[kind] = m
	return m

func _process(_dt: float) -> void:
	if world == null or world.seasons == null: return
	var si: int = world.seasons.index()
	if si != _season:
		if si == 0 and _season != -1:   # neues Jahr: alle Bäume tragen wieder
			for i in fruit.size(): _show(i, true)
			for p in world.build.placed: if int(p["id"]) in PIECE: p["store"]["picked"] = false; _piece_fruit(p)
		_season = si
	if Engine.get_process_frames() % 30 == 0:   # gepflanzte Obstbäume wachsen
		for p in world.build.placed:
			if int(p["id"]) in PIECE: _grow(p)
	# gefällte / nachgewachsene Bäume
	if Engine.get_process_frames() % 60 == 0:
		for i in fruit.size():
			var alive: bool = world.trees[fruit[i]["tree"]]["alive"]
			var shown: bool = alive and not fruit[i]["picked"]
			if fruit[i].get("vis", true) != shown: _set_vis(i, shown)

func _show(i: int, on: bool) -> void:
	fruit[i]["picked"] = not on
	_set_vis(i, on and world.trees[fruit[i]["tree"]]["alive"])

func _set_vis(i: int, on: bool) -> void:
	fruit[i]["vis"] = on
	for e in fruit[i]["inst"]:
		(e[0] as MultiMesh).set_instance_transform(e[1], e[2] if on else Transform3D(Basis().scaled(Vector3.ZERO), (e[2] as Transform3D).origin))

## Obstbaum vor dem Spieler (Index in fruit) oder -1
func in_front(pos: Vector3, fwd: Vector3) -> int:
	var ti: int = world.tree_in_front(pos, fwd)
	if ti < 0 or not by_tree.has(ti): return -1
	var fi: int = by_tree[ti]
	return fi if not fruit[fi]["picked"] and world.seasons.index() == _ripe(fi) else -1   # sonst normaler Baum (fällen)

## Reifezeit: Kirschen im Sommer, Äpfel und Birnen im Herbst
func _ripe(fi: int) -> int:
	return 1 if KINDS[fruit[fi]["kind"]].get("early", false) else 2

func prompt(fi: int) -> String:
	var k: Dictionary = KINDS[fruit[fi]["kind"]]
	if world.seasons.index() == _ripe(fi): return "E  %s" % k["verb"]
	return "%s – die Früchte sind noch nicht reif" % k["nm"]

func harvest(fi: int) -> void:
	if world.seasons.index() != _ripe(fi): world.toast("Noch nicht reif."); return
	var kind: String = fruit[fi]["kind"]; var g: Array = KINDS[kind]["give"]
	var n := randi_range(g[0], g[1]) * (2 if world.skills.roll("sammel") else 1)
	world.surv.add(kind, n); world.skills.gain("gather")
	_show(fi, false)

func save_state() -> Array:
	var out := []
	for i in fruit.size(): if fruit[i]["picked"]: out.append(i)
	return out

func load_state(a: Array) -> void:
	for i in a: if int(i) < fruit.size(): _show(int(i), false)

# ---------- Gepflanzte Obstbäume (Bauernhof → Apfel-/Birn-/Kirschbaum): wachsen in ~15 min zum vollen Baum ----------
const PIECE := {68: "apple", 69: "pear", 70: "cherry"}
const GROW := 900.0
const TREE := "res://assets/nature/CommonTree_2.gltf"

func make_tree(id: int, st: Dictionary) -> Node3D:
	var kind: String = PIECE[id]
	var n := Node3D.new()
	var t := Node3D.new(); t.name = "Baum"; t.set_meta("nomerge", true); n.add_child(t)   # wächst: nicht zusammenfassen
	for part in Models.parts(TREE):
		var mi := MeshInstance3D.new(); mi.mesh = part[0]; mi.transform = part[1]; t.add_child(mi)
	var pts: Array = _hang_points(TREE)
	var rng := RandomNumberGenerator.new(); rng.seed = int(st.get("seed", randi()))
	st["seed"] = rng.seed
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _mesh(kind)
	var xs := []
	for k in int(KINDS[kind]["n"] * 0.8):
		var hp: Array = pts[rng.randi() % pts.size()]
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), hp[0] + (hp[1] as Vector3) * 0.05)
		xs.append(xf)
		if kind == "cherry": var x2 := xf; x2.origin += xf.basis.x * 0.07; xs.append(x2)
	mm.instance_count = xs.size()
	for j in xs.size(): mm.set_instance_transform(j, xs[j])
	var fm := MultiMeshInstance3D.new(); fm.name = "Obst"; fm.multimesh = mm; fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.add_child(fm)   # wächst mit dem Baum
	n.set_meta("fruit_xs", xs)
	return n

func _grow(p: Dictionary) -> void:
	var st: Dictionary = p["store"]
	if not st.has("t0"): st["t0"] = world.clock
	var g := clampf((world.clock - float(st["t0"])) / GROW, 0.0, 1.0)
	var t: Node3D = (p["node"] as Node3D).get_node_or_null("Baum")
	if t == null: return
	var sc := lerpf(0.18, 0.72, g)   # Setzling → kleiner Obstbaum (kleiner als Waldbäume: Früchte erreichbar)
	if absf(t.scale.x - sc) > 0.002: t.scale = Vector3.ONE * sc
	_piece_fruit(p)

func _piece_fruit(p: Dictionary) -> void:
	var t: Node3D = (p["node"] as Node3D).get_node_or_null("Baum")
	if t == null: return
	var fm := t.get_node_or_null("Obst") as MultiMeshInstance3D
	var on: bool = t.scale.x > 0.7 and not p["store"].get("picked", false)
	if fm and fm.visible != on: fm.visible = on

func piece_prompt(p: Dictionary) -> String:
	var kind: String = PIECE[int(p["id"])]; var k: Dictionary = KINDS[kind]
	var t: Node3D = (p["node"] as Node3D).get_node_or_null("Baum")
	if t and t.scale.x < 0.7: return "%s – wächst noch (%d %%)" % [k["nm"], int((t.scale.x - 0.18) / 0.54 * 100.0)]
	if p["store"].get("picked", false): return "%s – schon abgeerntet, trägt im nächsten Jahr wieder" % k["nm"]
	var ripe := 1 if k.get("early", false) else 2
	return ("E  %s" % k["verb"]) if world.seasons.index() == ripe else "%s – die Früchte sind noch nicht reif" % k["nm"]

func piece_harvest(p: Dictionary) -> void:
	var kind: String = PIECE[int(p["id"])]; var k: Dictionary = KINDS[kind]
	var t: Node3D = (p["node"] as Node3D).get_node_or_null("Baum")
	var ripe := 1 if k.get("early", false) else 2
	if t == null or t.scale.x < 0.7: world.toast("Der Baum ist noch zu jung."); return
	if p["store"].get("picked", false) or world.seasons.index() != ripe: world.toast("Gerade gibt es nichts zu pflücken."); return
	var g: Array = k["give"]
	world.surv.add(kind, randi_range(g[0], g[1]) + 1); world.skills.gain("gather")
	p["store"]["picked"] = true; _piece_fruit(p)
