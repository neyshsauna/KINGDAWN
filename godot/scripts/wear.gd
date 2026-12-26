extends RefCounted
## Kleidung an den Comic-Figuren (PkChar) wie im Original (HTML pkArmTex/tabAtt/hatMesh/pkWear/shBack), ausgearbeitet:
## Alle Teile sind Hüllen über dem Körper (Körperfläche im Bereich kopiert, nach außen geschoben, Saum geschlossen)
## und damit für jede Figur passend; frei hängender Stoff (Schöße) schwingt mit Becken und Beinen.
## - Rüstung: Kleidung der Figur in Leder- bzw. Eisenton umgefärbt (wie Web), darüber Wams bzw. Brustpanzer,
##   Schulterstücke (Leder: Kappe + Armschützer, Eisen: zwei gestaffelte Platten), Wappenrock mit deinem Wappen und Schößen, Gürtel mit Goldschnalle.
## - Strohhut: Kopf, Band und hängende Krempe, auf die Kopfform der Figur angepasst (Helm/Krone/Mütze werden ausgeblendet).
## - Wollmantel: Oberteil mit Ärmeln und Umschlag bis zum Handgelenk, Schöße bis unters Knie (vorn Schlitz), Gürtel, Fellkragen, Knöpfe.
## - Wanderstiefel: Füße lederbraun mit umgeschlagenem Schaft.
## - Schild auf dem Rücken, wenn er gerade nicht in der Hand ist.
## Maße kommen aus dem Modell selbst (Ruhepose), deshalb sitzt alles bei jeder Figur und Größe.
## st = {"arm": ""|"arm"|"arm2", "hat": bool, "coat": bool, "boot": bool, "shb": ""|"shield"|"shield2", "c1": Color, "c2": Color, "crest": Texture2D}

const Armor := preload("res://scripts/armor.gd")
const ARMM := {"arm": [26.0, 0.52, 0.7], "arm2": [212.0, 0.06, 1.02]}   # Web: Farbton, Sättigung, Helligkeit der Umfärbung
const COAT := Color(0.38, 0.25, 0.16)   # Wollmantel: kräftiges Walnussbraun (heller wirkt im Licht wie Pappe)
const BOOT := Color(0.3, 0.2, 0.13)
const LEATHER := Color(0.4, 0.25, 0.14)
const HEADWEAR := ["Hat", "Helmet", "Crown"]
const HELM_HEADS := ["Knight_01", "Knight_02", "Knight_03", "Army_Knight_Red", "Paladin"]   # Kopf IST der Helm → kein Strohhut darüber
static var _shader: Shader
static var _canvas: Array = []

static func apply(ch, st: Dictionary) -> void:
	if ch == null or ch.skel == null or not ch.has_meta("pk_p"): return
	var key := String(st.get("k", "")) if st.has("k") else str(st)
	if ch.has_meta("wear_key") and String(ch.get_meta("wear_key")) == key: return
	ch.set_meta("wear_key", key)
	if Models.vox: VoxChar.make(ch.skel, ch.get_meta("pk_p"), st); return   # Würfelstil: Ausrüstung als Würfel-Schichten
	for n in ch.skel.get_children():
		if String(n.name).begins_with("Wear"): ch.skel.remove_child(n); n.queue_free()
	if String(ch.get_meta("pk_p")["pk"]) in HELM_HEADS: st = st.duplicate(); st["hat"] = false
	var fit := _fit(ch)
	if not ch.has_meta("w_weights"): ch.set_meta("w_weights", _weights(ch))
	_body(ch, st, fit)
	for mi in ch.skel.find_children("*", "MeshInstance3D", false, false):   # Strohhut ersetzt Helm, Krone, Mütze
		if String(mi.name) in HEADWEAR: (mi as MeshInstance3D).visible = not st.get("hat", false)
	var arm: String = st.get("arm", "")
	if st.get("boot", false): _boots(ch, fit)
	if st.get("coat", false) and arm == "": _coat(ch, fit)
	if arm != "": _armor(ch, fit, st, arm)
	# Mantel und Rüstung zusammen: die Rüstung bestimmt das Bild (wie Web, dort färbt die Rüstung alles um) – der Mantel wärmt darunter
	if st.get("hat", false): _hat(ch, fit)
	if String(st.get("shb", "")) != "": _shield_back(ch, fit, st)

# --- Maße aus dem Modell -------------------------------------------------------
static func _bone(sk: Skeleton3D, n: String) -> Vector3:
	var i := sk.find_bone(n)
	return sk.get_bone_global_rest(i).origin if i >= 0 else Vector3.ZERO

## Punkte des Körpers (Ruhepose, Skelettraum); Haare/Kopfbedeckung getrennt für die Kopfform
static func _fit(ch) -> Dictionary:
	var sk: Skeleton3D = ch.skel
	var body := PackedVector3Array(); var head := PackedVector3Array(); var hair := PackedVector3Array()
	for mi in sk.find_children("*", "MeshInstance3D", false, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or String(m.name) == "Cape": continue
		var v: PackedVector3Array = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var xf := m.transform
		var is_head := String(m.get_meta("kind", "")) == "hair" or String(m.name) in HEADWEAR
		for p in v:
			var q := xf * p
			if is_head: head.append(q)
			else: body.append(q)
			if String(m.get_meta("kind", "")) == "hair": hair.append(q)
	var f := {"body": body, "head": head, "tris": _tris(sk)}
	f["sh"] = _bone(sk, "shoulderL").y
	f["pv"] = _bone(sk, "spine").y
	f["belt"] = _bone(sk, "spine001").y
	f["kn"] = _bone(sk, "shinL").y
	f["ne"] = _bone(sk, "spine006").y
	f["el"] = absf(_bone(sk, "forearmL").x)
	f["wr"] = absf(_bone(sk, "handL").x) + 0.03   # Handgelenk (Bündchen liegt knapp hinter dem Handknochen): Ärmel enden hier, die Hand bleibt Haut
	f["ua"] = _bone(sk, "upper_armL")
	f["zc"] = _bone(sk, "spine003").z   # Mitte des Rumpfs von vorn nach hinten
	# Rumpfbreite unter den Armen (Arme liegen in der T-Pose waagrecht auf Schulterhöhe)
	var arm_y: float = f["ua"].y
	var hw := 0.0
	var y0 := lerpf(float(f["belt"]), arm_y, 0.35); var y1 := lerpf(float(f["belt"]), arm_y, 0.75)
	for p in body:
		if p.y > y0 and p.y < y1 and absf(p.x) < float(f["ua"].x) * 1.05: hw = maxf(hw, absf(p.x))
	f["hw"] = maxf(hw, 0.08)
	# Kopf: oberste Punkte (Körper inkl. Kopf, Haare) → Krone und Breite des Schädeldachs
	var skull := body + hair   # Hut sitzt auf Haaren/Kapuze, nicht darin
	var top := -1e9
	for p in skull: if absf(p.x) < 0.2 and p.y > float(f["ne"]): top = maxf(top, p.y)
	f["htop"] = top
	var hx := 0.0; var hz0 := 1e9; var hz1 := -1e9
	for p in skull:
		if p.y > top - 0.16 and p.y < top - 0.03 and p.y > float(f["ne"]): hx = maxf(hx, absf(p.x)); hz0 = minf(hz0, p.z); hz1 = maxf(hz1, p.z)
	f["hx"] = maxf(hx, 0.08); f["hz0"] = hz0; f["hz1"] = hz1
	# Arm- und Schienbeinstärke
	var ary := 0.0; var arz := 0.0; var ua: Vector3 = f["ua"]
	for p in body:
		if p.x > ua.x + 0.03 and p.x < ua.x + 0.12 and absf(p.y - ua.y) < 0.15: ary = maxf(ary, absf(p.y - ua.y)); arz = maxf(arz, absf(p.z - ua.z))
	f["ar"] = clampf(maxf(ary, arz), 0.035, 0.11)
	var sr := 0.0; var shin := _bone(sk, "shinL"); var bot := float(f["kn"]) * 0.55
	for p in body:
		if absf(p.y - bot) < 0.03 and p.x > 0.0: sr = maxf(sr, Vector2(p.x - shin.x, p.z - shin.z).length())
	f["sr"] = clampf(sr, 0.04, 0.2)
	return f

## Dreiecke des Körpers (ohne Haare, Kopfbedeckung, Umhang) in einem Raster nach x/y für schnelle Strahlen von vorn/hinten
const CELL := 0.04
static func _tris(sk: Skeleton3D) -> Dictionary:
	var pts := PackedVector3Array(); var grid := {}
	for mi in sk.find_children("*", "MeshInstance3D", false, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or String(m.name) == "Cape" or String(m.get_meta("kind", "")) == "hair" or String(m.name) in HEADWEAR: continue
		var arr: Array = (m.get_meta("w_mesh0") if m.has_meta("w_mesh0") else m.mesh).surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var ix = arr[Mesh.ARRAY_INDEX]
		var n: int = ix.size() if ix != null else v.size()
		for t in range(0, n, 3):
			var a: Vector3 = m.transform * v[ix[t] if ix != null else t]; var b: Vector3 = m.transform * v[ix[t + 1] if ix != null else t + 1]; var c: Vector3 = m.transform * v[ix[t + 2] if ix != null else t + 2]
			var k := pts.size(); pts.append(a); pts.append(b); pts.append(c)
			for gx in range(floori(minf(a.x, minf(b.x, c.x)) / CELL), floori(maxf(a.x, maxf(b.x, c.x)) / CELL) + 1):
				for gy in range(floori(minf(a.y, minf(b.y, c.y)) / CELL), floori(maxf(a.y, maxf(b.y, c.y)) / CELL) + 1):
					var key := Vector2i(gx, gy)
					if not grid.has(key): grid[key] = PackedInt32Array()
					grid[key].append(k)
	return {"p": pts, "g": grid}

## vorderste (s = 1) bzw. hinterste (s = −1) Körperoberfläche bei Höhe y und Breite x (Strahl gegen die Dreiecke)
static func _edge(f: Dictionary, y: float, x: float, s: float) -> float:
	var T: Dictionary = f["tris"]; var P: PackedVector3Array = T["p"]
	var best := -1e9 if s > 0.0 else 1e9
	var lst = T["g"].get(Vector2i(floori(x / CELL), floori(y / CELL)))
	if lst != null:
		for k in lst:
			var a := P[k]; var b := P[k + 1]; var c := P[k + 2]
			var d := (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
			if absf(d) < 1e-9: continue
			var l1 := ((b.y - c.y) * (x - c.x) + (c.x - b.x) * (y - c.y)) / d
			var l2 := ((c.y - a.y) * (x - c.x) + (a.x - c.x) * (y - c.y)) / d
			var l3 := 1.0 - l1 - l2
			if l1 < -1e-4 or l2 < -1e-4 or l3 < -1e-4: continue
			var z := l1 * a.z + l2 * b.z + l3 * c.z
			best = maxf(best, z) if s > 0.0 else minf(best, z)
	if absf(best) < 1e8: return best
	return _edge_v(f, y, x, s)

static func _edge_v(f: Dictionary, y: float, x: float, s: float) -> float:
	var best := -1e9 if s > 0.0 else 1e9
	for win in [Vector2(0.035, 0.05), Vector2(0.07, 0.1), Vector2(0.12, 0.18)]:
		for p in f["body"]:
			if absf(p.y - y) < win.x and absf(p.x - x) < win.y and absf(p.x) < float(f["hw"]) * 1.15:
				best = maxf(best, p.z) if s > 0.0 else minf(best, p.z)
		if absf(best) < 1e8: return best
	return 0.12 * s

# --- Körperfarbe (Rüstung, Mantel, Stiefel) -----------------------------------
static func _body(ch, st: Dictionary, _f: Dictionary) -> void:
	var p: Dictionary = ch.get_meta("pk_p")
	var arm: String = st.get("arm", "")
	for mi in ch.skel.find_children("*", "MeshInstance3D", false, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or String(m.get_meta("kind", "")) == "hair" or String(m.name).begins_with("Wear") or m.is_queued_for_deletion(): continue
		if not m.has_meta("w_mat0"): m.set_meta("w_mat0", m.material_override)
		var mat0: StandardMaterial3D = m.get_meta("w_mat0")
		if mat0 == null: continue
		if arm == "": m.material_override = mat0; continue
		var sm0 := m.mesh.surface_get_material(0) as StandardMaterial3D
		var src: Texture2D = sm0.albedo_texture if sm0 and sm0.albedo_texture else mat0.albedo_texture   # Original-Textur (ohne Umfärbung)
		if src == null: continue
		# Web pkArmTex: übrige Kleidung (Ärmel, Hose) im Ton der Rüstung – Leder braun, Eisen als Kettenhemd-Grau
		var mm := mat0.duplicate() as StandardMaterial3D
		mm.albedo_texture = PkChar._tex(src, {"hue": 0, "skin": p.get("skin"), "sat": p.get("sat"), "mono": ARMM[arm]})
		if arm == "arm2": mm.metallic = 0.2; mm.roughness = 0.6   # Kettenhemd: nur leichter Glanz, sonst spiegelt der helle Himmel weiß
		m.material_override = mm

# --- Anhängen an Knochen ---------------------------------------------------------
## Netz (im Skelettraum gebaut) an die Figur hängen: jede Ecke übernimmt die Knochen-Gewichte der nächsten Körperstelle
## → Stoff, Gürtel, Kragen, Hut und Schulterstücke biegen sich genau wie der Körper darunter (kein Durchstechen beim Gehen).
static func _attach(ch, _bone: String, mesh: ArrayMesh, mat: Material, nm: String) -> MeshInstance3D:
	var sk: Skeleton3D = ch.skel
	var W: Dictionary = ch.get_meta("w_weights")
	var arr: Array = mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones := PackedInt32Array(); bones.resize(v.size() * 4)
	var wts := PackedFloat32Array(); wts.resize(v.size() * 4)
	for i in v.size():
		var k := _nearest(W, v[i])
		for j in 4:
			bones[i * 4 + j] = W["b"][k * 4 + j]; wts[i * 4 + j] = W["w"][k * 4 + j]
	arr[Mesh.ARRAY_BONES] = bones; arr[Mesh.ARRAY_WEIGHTS] = wts
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new(); mi.name = "Wear" + nm; mi.mesh = am; mi.material_override = mat
	mi.skin = W["skin"]
	sk.add_child(mi); mi.skeleton = NodePath("..")
	return mi

## Knochen-Gewichte aller Körperteile (Ruhepose), Indizes auf die Bindungen des Haupt-Netzes umgerechnet; Raster für Nächste-Nachbarn
const WCELL := 0.06
static func _weights(ch) -> Dictionary:
	var sk: Skeleton3D = ch.skel
	var skin: Skin = null
	for mi in sk.find_children("*", "MeshInstance3D", false, false):
		if (mi as MeshInstance3D).skin and (skin == null or String(mi.name) == "Body"): skin = (mi as MeshInstance3D).skin
	var names := {}
	for k in skin.get_bind_count(): names[String(skin.get_bind_name(k))] = k
	var P := PackedVector3Array(); var B := PackedInt32Array(); var Wt := PackedFloat32Array(); var grid := {}
	for mi in sk.find_children("*", "MeshInstance3D", false, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or String(m.name) == "Cape" or String(m.name).begins_with("Wear") or m.skin == null: continue
		var arr: Array = (m.get_meta("w_mesh0") if m.has_meta("w_mesh0") else m.mesh).surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var bi = arr[Mesh.ARRAY_BONES]; var bw = arr[Mesh.ARRAY_WEIGHTS]
		if bi == null or bw == null: continue
		var per: int = bi.size() / v.size()
		var remap := PackedInt32Array()
		for k in m.skin.get_bind_count(): remap.append(int(names.get(String(m.skin.get_bind_name(k)), 0)))
		for i in v.size():
			var q := m.transform * v[i]
			var idx := P.size(); P.append(q)
			for j in 4:
				B.append(remap[bi[i * per + j]] if j < per else 0); Wt.append(bw[i * per + j] if j < per else 0.0)
			var key := Vector3i(floori(q.x / WCELL), floori(q.y / WCELL), floori(q.z / WCELL))
			if not grid.has(key): grid[key] = PackedInt32Array()
			grid[key].append(idx)
	return {"p": P, "b": B, "w": Wt, "g": grid, "skin": skin}

static func _nearest(W: Dictionary, q: Vector3) -> int:
	var P: PackedVector3Array = W["p"]; var g: Dictionary = W["g"]
	var c := Vector3i(floori(q.x / WCELL), floori(q.y / WCELL), floori(q.z / WCELL))
	var best := 0; var bd := 1e9
	for r in 4:   # Ring um Ring suchen, bis etwas gefunden ist
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				for dz in range(-r, r + 1):
					if maxi(absi(dx), maxi(absi(dy), absi(dz))) != r: continue
					var lst = g.get(c + Vector3i(dx, dy, dz))
					if lst == null: continue
					for i in lst:
						var d := P[i].distance_squared_to(q)
						if d < bd: bd = d; best = i
		if bd < 1e8 and r >= 1: break
	return best

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st

static func _done(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals(); st.generate_tangents(); return st.commit()

static func _mat(c: Color, rough := 0.9, metal := 0.0, cull := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal
	m.rim_enabled = true; m.rim = 0.3; m.rim_tint = 0.6
	if not cull: m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## Gitter aus Zeilen von Punkten (je Zeile gleich viele) als Fläche
static func _grid(st: SurfaceTool, rows: Array, v0: float, v1: float, flip := false) -> void:
	for i in rows.size() - 1:
		var A: Array = rows[i]; var B: Array = rows[i + 1]
		var n := A.size()
		for k in n - 1:
			var u0 := float(k) / (n - 1); var u1 := float(k + 1) / (n - 1)
			var va := lerpf(v0, v1, float(i) / (rows.size() - 1)); var vb := lerpf(v0, v1, float(i + 1) / (rows.size() - 1))
			var q := [[A[k], Vector2(u0, va)], [A[k + 1], Vector2(u1, va)], [B[k + 1], Vector2(u1, vb)], [B[k], Vector2(u0, vb)]]
			for j in ([0, 1, 2, 0, 2, 3] if not flip else [0, 2, 1, 0, 3, 2]):
				st.set_uv(q[j][1]); st.add_vertex(q[j][0])

static func _box(st: SurfaceTool, c: Vector3, s: Vector3) -> void:
	var h := s * 0.5
	var P := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	for fc in [[4, 5, 6, 7], [1, 0, 3, 2], [5, 1, 2, 6], [0, 4, 7, 3], [7, 6, 2, 3], [0, 1, 5, 4]]:
		for j in [0, 1, 2, 0, 2, 3]:
			st.set_uv(Vector2(float(j % 2), float(j / 2) * 0.5)); st.add_vertex(c + P[fc[j]])

## Hemdfarbe am Unterarm der Figur (Ruhepose, Oberseite zwischen Ellbogen und Handgelenk) für den Ego-Ärmel
static func sleeve_col(ch, fallback: Color) -> Color:
	if ch == null or ch.skel == null: return fallback
	var sk: Skeleton3D = ch.skel
	var q: Vector3 = (_bone(sk, "forearmL") * 0.7 + _bone(sk, "handL") * 0.3) + Vector3(0, 0.06, 0)
	for mi in sk.find_children("*", "MeshInstance3D", false, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or String(m.name) != "Body": continue
		var mat := (m.get_meta("w_mat0") if m.has_meta("w_mat0") else m.material_override) as StandardMaterial3D
		if mat == null or mat.albedo_texture == null: return fallback
		var arr: Array = m.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var best := 0; var bd := 1e9
		for i in v.size():
			var d := v[i].distance_squared_to(q)
			if d < bd: bd = d; best = i
		var img := mat.albedo_texture.get_image()
		if img == null: return fallback
		if img.is_compressed(): img.decompress()
		var t := uv[best]
		return img.get_pixel(clampi(int(t.x * img.get_width()), 0, img.get_width() - 1), clampi(int(t.y * img.get_height()), 0, img.get_height() - 1))
	return fallback

# --- Kleidung als Hülle über dem Körper ---------------------------------------------------
## Statt aufgesetzter Platten: die Körperoberfläche wird im gewünschten Bereich kopiert, ein Stück nach außen geschoben
## und mit Saum (sichtbare Stoff-/Lederdicke) geschlossen. Dadurch sitzt jedes Teil wie angezogen, bei jeder Figur.
static var _dtex := {}
static func _tex_d(k: String) -> Texture2D:
	if not _dtex.has(k): _dtex[k] = load("res://assets/materials/D_%s_Normal.png" % k)
	return _dtex[k]

## Körper (Ruhepose) verschweißt und einmal unterteilt, mit glatten Normalen – Grundlage aller Hüllen
static func _surf(ch) -> Dictionary:
	if ch.has_meta("w_surf"): return ch.get_meta("w_surf")
	var P := PackedVector3Array(); var T := PackedInt32Array(); var idx := {}
	for mi in ch.skel.find_children("*", "MeshInstance3D", false, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or String(m.get_meta("kind", "")) == "hair" or String(m.name) in HEADWEAR or String(m.name) == "Cape" or String(m.name).begins_with("Wear"): continue
		var arr: Array = m.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix = arr[Mesh.ARRAY_INDEX]
		var loc := PackedInt32Array(); loc.resize(v.size())
		for i in v.size():
			var q := m.transform * v[i]
			var k := Vector3i(roundi(q.x * 800.0), roundi(q.y * 800.0), roundi(q.z * 800.0))
			if not idx.has(k): idx[k] = P.size(); P.append(q)
			loc[i] = idx[k]
		var n: int = ix.size() if ix != null and ix.size() > 0 else v.size()
		for i in range(0, n, 3):
			var a: int = loc[ix[i] if ix != null and ix.size() > 0 else i]
			var b: int = loc[ix[i + 1] if ix != null and ix.size() > 0 else i + 1]
			var c: int = loc[ix[i + 2] if ix != null and ix.size() > 0 else i + 2]
			if a != b and b != c and a != c: T.append_array([a, b, c])
	# eine Unterteilung (jedes Dreieck → 4): feinere, rundere Kanten an Saum und Gürtel
	var mid := {}; var T2 := PackedInt32Array()
	var em := func(a: int, b: int) -> int:
		var k := Vector2i(mini(a, b), maxi(a, b))
		if not mid.has(k): mid[k] = P.size(); P.append((P[a] + P[b]) * 0.5)
		return mid[k]
	for i in range(0, T.size(), 3):
		var a := T[i]; var b := T[i + 1]; var c := T[i + 2]
		var ab: int = em.call(a, b); var bc: int = em.call(b, c); var ca: int = em.call(c, a)
		T2.append_array([a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca])
	var N := PackedVector3Array(); N.resize(P.size())
	for i in range(0, T2.size(), 3):
		var fn := (P[T2[i + 1]] - P[T2[i]]).cross(P[T2[i + 2]] - P[T2[i]])
		for j in 3: N[T2[i + j]] += fn
	for i in N.size(): N[i] = N[i].normalized() if N[i].length() > 1e-9 else Vector3.UP
	# Normalen zeigen nach außen? (Wicklung des Modells) – sonst umdrehen
	var c0 := Vector3.ZERO
	for q in P: c0 += q
	c0 /= maxf(1.0, P.size())
	var out := 0.0
	for i in range(0, P.size(), 7): out += N[i].dot(P[i] - c0)
	var S := {"p": P, "t": T2, "n": N, "flip": out < 0.0}
	if out < 0.0:
		for i in N.size(): N[i] = -N[i]
		S["n"] = N
	ch.set_meta("w_surf", S)
	return S

## Hülle: Dreiecke, deren Mitte pred(Mitte) erfüllt, um d nach außen; Saum an allen offenen Kanten.
## uvf(Punkt, Normale) → UV; rim = Helligkeit des Saums (Vertex-Farbe)
static func _shell(ch, pred: Callable, d: float, uvf: Callable, rim := 0.55, dfn := Callable()) -> ArrayMesh:
	var S := _surf(ch)
	var P: PackedVector3Array = S["p"]; var T: PackedInt32Array = S["t"]; var N: PackedVector3Array = S["n"]
	var flip: bool = S["flip"]
	var sel := PackedInt32Array(); var ec := {}
	var ins := {}   # Ecke → liegt im Bereich?
	var isin := func(v: int) -> bool:
		if not ins.has(v): ins[v] = pred.call(P[v])
		return ins[v]
	for i in range(0, T.size(), 3):
		var n_in := int(isin.call(T[i])) + int(isin.call(T[i + 1])) + int(isin.call(T[i + 2]))
		if n_in == 0: continue
		sel.append(i)
		for j in 3:
			var a := T[i + j]; var b := T[i + (j + 1) % 3]
			var k := Vector2i(mini(a, b), maxi(a, b))
			ec[k] = int(ec.get(k, 0)) + 1
	# Ecken außerhalb auf die Bereichsgrenze ziehen (Halbierung entlang der Kanten) → glatte, gerade Säume statt Zacken
	var Q := {}; var QN := {}
	var acc := {}
	for k in ec:
		var a: int = k.x; var b: int = k.y
		var ia: bool = isin.call(a); var ib: bool = isin.call(b)
		if ia == ib: continue
		var o := b if ia else a; var iv := a if ia else b
		var lo := 0.0; var hi := 1.0   # 0 = innen, 1 = außen
		for it in 7:
			var m := (lo + hi) * 0.5
			if pred.call(P[iv].lerp(P[o], m)): lo = m
			else: hi = m
		if not acc.has(o): acc[o] = [Vector3.ZERO, Vector3.ZERO, 0]
		acc[o][0] += P[iv].lerp(P[o], lo); acc[o][1] += N[iv].lerp(N[o], lo); acc[o][2] += 1
	for o in acc:
		Q[o] = acc[o][0] / float(acc[o][2]); QN[o] = (acc[o][1] as Vector3).normalized()
	if sel.is_empty(): return null
	var st := _st()
	var pos := func(i: int) -> Vector3: return Q[i] if Q.has(i) else P[i]
	var nor := func(i: int) -> Vector3: return QN[i] if QN.has(i) else N[i]
	var off := func(i: int) -> Vector3: return pos.call(i) + nor.call(i) * (dfn.call(P[i]) if dfn.is_valid() else d)
	var order := [0, 1, 2] if flip else [0, 2, 1]   # Godot: Vorderseite im Uhrzeigersinn
	for i in sel:
		for j in order:
			var vi := T[i + j]; var o: Vector3 = off.call(vi); var nn: Vector3 = nor.call(vi)
			st.set_color(Color.WHITE); st.set_normal(nn); st.set_uv(uvf.call(o, nn)); st.add_vertex(o)
	# Saum: von der Außenhaut zurück auf den Körper → man sieht die Dicke, nirgends schaut Körper durch einen Spalt
	var rc := Color(rim, rim, rim)
	for i in sel:
		for j in 3:
			var a := T[i + j]; var b := T[i + (j + 1) % 3]
			if int(ec[Vector2i(mini(a, b), maxi(a, b))]) != 1: continue
			var oa: Vector3 = off.call(a); var ob: Vector3 = off.call(b)
			var na: Vector3 = nor.call(a); var nb: Vector3 = nor.call(b)
			var ia: Vector3 = pos.call(a) + na * d * 0.05; var ib: Vector3 = pos.call(b) + nb * d * 0.05
			var en := ((na + nb) * 0.5).normalized()
			var q := [oa, ob, ib, ia]
			for k in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]:   # beidseitig
				st.set_color(rc); st.set_normal(en); st.set_uv(uvf.call(q[k], en)); st.add_vertex(q[k])
	st.generate_tangents()
	return st.commit()

## UV für kachelnde Stoff-/Leder-/Metallstruktur: Projektion entlang der Hauptrichtung der Normale
static func _uv_tile(q: Vector3, n: Vector3, k := 3.0) -> Vector2:
	var a := n.abs()
	if a.x >= a.y and a.x >= a.z: return Vector2(q.z, -q.y) * k
	if a.z >= a.y: return Vector2(q.x, -q.y) * k
	return Vector2(q.x, q.z) * k

static func _cloth(c: Color, kind: String, rough := 0.9, metal := 0.0, ns := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.vertex_color_use_as_albedo = true
	m.roughness = rough; m.metallic = metal; m.metallic_specular = 0.4
	m.normal_enabled = true; m.normal_texture = _tex_d(kind); m.normal_scale = ns
	m.rim_enabled = true; m.rim = 0.25; m.rim_tint = 0.6
	if kind == "Metall": m.roughness_texture = load("res://assets/materials/D_Metall_Rauheit.png"); m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	return m

static func _put(ch, mesh: ArrayMesh, mat: Material, nm: String) -> void:
	if mesh: _attach(ch, "", mesh, mat, nm)

## Für frei hängenden Stoff (Schöße, Rockteile): oben fest am Becken, nach unten zunehmend am Oberschenkel der jeweiligen Seite
## → schwingt beim Gehen mit dem Bein mit, statt sich an zufällig nächste Körperstellen zu heften.
static func _put_hang(ch, mesh: ArrayMesh, mat: Material, nm: String, y0: float, y1: float) -> void:
	if mesh == null: return
	var W: Dictionary = ch.get_meta("w_weights")
	var skin: Skin = W["skin"]
	var bi := {}
	for k in skin.get_bind_count(): bi[String(skin.get_bind_name(k))] = k
	var hip: int = bi.get("spine", 0); var tl: int = bi.get("thighL", hip); var tr_: int = bi.get("thighR", hip)
	var arr: Array = mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones := PackedInt32Array(); bones.resize(v.size() * 4)
	var wts := PackedFloat32Array(); wts.resize(v.size() * 4)
	for i in v.size():
		var t := clampf((y0 - v[i].y) / maxf(0.01, y0 - y1), 0.0, 1.0)
		var side := clampf(absf(v[i].x) / 0.08, 0.0, 1.0)   # in der Mitte beide Beine halb, außen ganz das eigene
		var leg := t * 0.75
		var own := leg * (0.5 + 0.5 * side); var other := leg * 0.5 * (1.0 - side)
		bones[i * 4] = hip; wts[i * 4] = 1.0 - own - other
		bones[i * 4 + 1] = tl if v[i].x > 0 else tr_; wts[i * 4 + 1] = own
		bones[i * 4 + 2] = tr_ if v[i].x > 0 else tl; wts[i * 4 + 2] = other
		bones[i * 4 + 3] = hip; wts[i * 4 + 3] = 0.0
	arr[Mesh.ARRAY_BONES] = bones; arr[Mesh.ARRAY_WEIGHTS] = wts
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D; m.cull_mode = BaseMaterial3D.CULL_DISABLED   # Innenseite sichtbar, eine Fläche
	var mi := MeshInstance3D.new(); mi.name = "Wear" + nm; mi.mesh = am; mi.material_override = m; mi.skin = skin
	ch.skel.add_child(mi); mi.skeleton = NodePath("..")

## Bereiche am Körper (Ruhepose, Figur schaut nach +Z, Arme waagrecht)
static func _torso_top(f: Dictionary, c: Vector3) -> float:
	var hw: float = f["hw"]
	# seitlich steigt die Kleidung bis über die Schulter, vorn in der Mitte bleibt Kinn/Bart frei
	return float(f["ua"].y) + 0.07 if absf(c.x) > hw * 0.5 and c.z < float(f["zc"]) + 0.06 else float(f["sh"]) + 0.03

static func _in_torso(f: Dictionary, c: Vector3, y0: float) -> bool:
	if c.y <= y0 or c.y >= _torso_top(f, c): return false
	# unter der Achsel ist der Rumpf breiter als in der Mitte gemessen – dort liegen keine Arme (T-Pose)
	var lim: float = float(f["hw"]) * (1.6 if c.y < float(f["ua"].y) - float(f["ar"]) * 1.1 else 1.07)
	return absf(c.x) < lim

static func _in_arm(f: Dictionary, c: Vector3, x1: float) -> bool:
	return absf(c.x) >= float(f["hw"]) * 1.0 and absf(c.x) < x1 and absf(c.y - float(f["ua"].y)) < 0.16

# --- Rüstung (Web pkArmTex + tabAtt), ausgearbeitet ---------------------------------------
static func _armor(ch, f: Dictionary, st: Dictionary, arm: String) -> void:
	var belt: float = f["belt"]; var hw: float = f["hw"]; var ua: Vector3 = f["ua"]; var ar: float = f["ar"]
	var iron := arm == "arm2"
	# Stahl dunkler und matter: im Spiel spiegelt der Himmel stark, sonst wirkt es weiß
	var mat_a := _cloth(Color(0.4, 0.41, 0.44), "Metall", 0.5, 0.55, 0.35) if iron else _cloth(Color(0.42, 0.26, 0.15), "Leder", 0.72, 0.0, 0.8)
	var uvt := func(q: Vector3, n: Vector3) -> Vector2: return _uv_tile(q, n, 2.5)
	# Brustpanzer bzw. Lederwams: Rumpf vom Becken bis über die Schultern
	_put(ch, _shell(ch, func(c: Vector3) -> bool: return _in_torso(f, c, belt - 0.1), 0.016, uvt, 0.5), mat_a, "Wams")
	# Schulterstücke: zwei gestaffelte Lagen über dem Schultergelenk
	for k in (2 if iron else 1):   # Eisen: zwei gestaffelte Platten; Leder: eine flache Kappe
		var R := ar * ((2.6 - k * 0.7) if iron else 1.9); var dd := (0.03 + k * 0.024) if iron else 0.022
		var pred := func(c: Vector3) -> bool:
			var sp := Vector3(signf(c.x) * (ua.x + 0.02 + k * 0.03), ua.y + ar * 0.25, ua.z)
			return absf(c.x) > hw * 0.55 and c.distance_to(sp) < R and c.y > ua.y - ar * (0.55 - k * 0.3)
		_put(ch, _shell(ch, pred, dd, uvt, 0.42), mat_a, "Schulter%d" % k)
	if not iron:   # Lederwams: Armschützer am Unterarm
		_put(ch, _shell(ch, func(c: Vector3) -> bool: return _in_arm(f, c, float(f["wr"]) - 0.005) and absf(c.x) > float(f["el"]) + 0.04, 0.014, uvt, 0.45), mat_a, "Armschutz")
	# Wappenrock: vorn mit deinem Wappen, hinten in deiner Farbe, über Brustpanzer/Wams
	var top: float = float(f["sh"]) + 0.03; var W := hw * 0.72; var bot: float = float(f["kn"]) + 0.06
	var crest: Texture2D = st.get("crest")
	var c1: Color = st.get("c1", Color(0.55, 0.12, 0.1))
	var zc: float = f["zc"]
	var front := func(c: Vector3) -> bool: return c.z > zc and absf(c.x) < W and c.y > belt - 0.08 and c.y < _torso_top(f, c)
	var back := func(c: Vector3) -> bool: return c.z <= zc and absf(c.x) < W * 0.95 and c.y > belt - 0.08 and c.y < _torso_top(f, c)
	var uvc := func(q: Vector3, _n: Vector3) -> Vector2: return Vector2(clampf((q.x + W) / (2.0 * W), 0.0, 1.0), clampf((top - q.y) / (top - bot), 0.0, 1.0))
	var mf := _cloth(Color.WHITE, "Stoff", 0.92, 0.0, 0.9); mf.albedo_texture = crest
	if crest == null: mf.albedo_color = c1
	mf.uv1_scale = Vector3.ONE
	var mb := _cloth(c1.darkened(0.12), "Stoff", 0.92, 0.0, 0.9)
	_put(ch, _shell(ch, front, 0.034, uvc, 0.55), mf, "Rock")
	_put(ch, _shell(ch, back, 0.034, uvt, 0.55), mb, "RockHinten")
	_flaps(ch, f, W, top, bot, mf, mb)
	# Gürtel mit Schnalle über dem Rock
	var mbelt := _cloth(Color(0.24, 0.15, 0.09), "Leder", 0.6, 0.0, 0.8)
	_put(ch, _shell(ch, func(c: Vector3) -> bool: return absf(c.y - belt) < 0.026 and absf(c.x) < hw * 1.1, 0.045, uvt, 0.4), mbelt, "Guertel")
	var zf := _edge(f, belt, 0.0, 1.0) + 0.05
	var sg := _st(); Armor.ellip(sg, Vector3(0, belt, zf), Vector3(0.034, 0.03, 0.01), -90.0, 90.0, -180.0, 180.0, 12, 5)
	_put(ch, _done(sg), Armor.gold(), "Schnalle")

## Rockschöße des Wappenrocks: hängen vorn und hinten vom Gürtel bis übers Knie, leicht gewölbt und ausgestellt
static func _flaps(ch, f: Dictionary, W: float, top: float, bot: float, mf: Material, mb: Material) -> void:
	var belt: float = f["belt"]
	for side in [1.0, -1.0]:
		var rows := []
		for i in 5:
			var t := i / 4.0
			var y := lerpf(belt - 0.05, bot, t)
			var row := []
			for k in 7:
				var u := lerpf(-1.0, 1.0, k / 6.0)
				var w := W * (0.95 + t * 0.12) * (1.0 if side > 0 else 0.92)
				var x := u * w
				var z := _edge(f, minf(y, belt - 0.05), x, side) if t == 0.0 else _edge(f, belt - 0.05, x, side)
				z += side * (0.036 + t * 0.03 - (u * u) * 0.012)   # in der Mitte etwas vorgewölbt, unten ausgestellt
				row.append(Vector3(x, y, z))
			rows.append(row)
		var s := _st()
		var v0 := (top - (belt - 0.05)) / (top - bot)
		for i in rows.size() - 1:
			for k in 6:
				var q := [rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]]
				var uv := [Vector2(k / 6.0, lerpf(v0, 1.0, i / 4.0)), Vector2((k + 1) / 6.0, lerpf(v0, 1.0, i / 4.0)), Vector2((k + 1) / 6.0, lerpf(v0, 1.0, (i + 1) / 4.0)), Vector2(k / 6.0, lerpf(v0, 1.0, (i + 1) / 4.0))]
				for j in ([0, 2, 1, 0, 3, 2] if side > 0 else [0, 1, 2, 0, 2, 3]):
					s.set_uv(uv[j]); s.add_vertex(q[j])
		s.generate_normals(); s.generate_tangents()
		_put_hang(ch, s.commit(), mf if side > 0 else mb, "Schoss" if side > 0 else "SchossHinten", belt - 0.05, bot)

# --- Wollmantel ----------------------------------------------------------------------------
static func _coat(ch, f: Dictionary) -> void:
	var belt: float = f["belt"]; var hw: float = f["hw"]
	var wool := _cloth(COAT, "Stoff", 1.0, 0.0, 1.0)
	var uvt := func(q: Vector3, n: Vector3) -> Vector2: return _uv_tile(q, n, 3.0)
	var dd := 0.018
	_put(ch, _shell(ch, func(c: Vector3) -> bool: return _in_torso(f, c, belt - 0.12), dd, uvt, 0.5), wool, "Mantel")
	# Ärmel bis zum Handgelenk mit Umschlag
	_put(ch, _shell(ch, func(c: Vector3) -> bool: return _in_arm(f, c, float(f["wr"]) - 0.005), dd, uvt, 0.5), wool, "Aermel")
	_put(ch, _shell(ch, func(c: Vector3) -> bool: return _in_arm(f, c, float(f["wr"]) - 0.005) and absf(c.x) > float(f["wr"]) - 0.06, 0.034, uvt, 0.45), _cloth(COAT.darkened(0.2), "Stoff", 1.0, 0.0, 1.0), "Umschlag")
	# Schöße: vom Gürtel bis unters Knie, hinten länger
	_skirt(ch, f, wool, 0.03)
	# Pelzkragen um Hals und Schultern
	_put(ch, _shell(ch, func(c: Vector3) -> bool: return c.y > float(f["sh"]) - 0.05 and c.y < _torso_top(f, c) + 0.01 and absf(c.x) < hw * 1.12, 0.045, func(q: Vector3, n: Vector3) -> Vector2: return _uv_tile(q, n, 6.0), 0.75), Armor.fur(Color(0.86, 0.8, 0.68)), "Kragen")
	# Ledergürtel über dem Mantel (fasst Oberteil und Schöße zusammen)
	_put(ch, _shell(ch, func(c: Vector3) -> bool: return absf(c.y - belt) < 0.024 and absf(c.x) < hw * 1.6 and c.y < float(f["ua"].y) - 0.1, 0.04, uvt, 0.4), _cloth(Color(0.2, 0.13, 0.08), "Leder", 0.6, 0.0, 0.8), "Guertel")
	# Holzknöpfe vorn
	var bt := _st()
	for k in 3:
		var by := lerpf(float(f["sh"]) - 0.07, belt + 0.03, k / 2.0)
		Armor.ellip(bt, Vector3(0, by, _edge(f, by, 0.0, 1.0) + dd + 0.004), Vector3(0.014, 0.014, 0.007), -90.0, 90.0, -180.0, 180.0, 8, 4)
	_put(ch, _done(bt), _cloth(Color(0.2, 0.13, 0.08), "Leder", 0.6), "Knoepfe")

## Mantelschöße: offener Rock um Hüfte und Oberschenkel (vorn ein Schlitz zum Laufen)
static func _skirt(ch, f: Dictionary, mat: Material, g: float) -> void:
	var belt: float = f["belt"]; var kn: float = f["kn"]
	var y0 := belt - 0.04; var y1 := kn - 0.02
	var zc: float = f["zc"]
	var rx0 := 0.0; var rz0 := 0.0
	for p in f["body"]:
		if absf(p.y - y0) < 0.04 or (p.y < y0 and p.y > kn + 0.05):
			rx0 = maxf(rx0, absf(p.x)); rz0 = maxf(rz0, absf(p.z - zc))
	var rows := []
	var SEG := 24
	for i in 5:
		var t := i / 4.0
		var row := []
		for k in SEG + 1:
			var a := lerpf(0.12, TAU - 0.12, float(k) / SEG)   # Schlitz vorn (a=0 zeigt nach +Z)
			var fl := 1.0 + t * 0.16
			var y := lerpf(y0, y1 - (0.04 * (1.0 - cos(a)) * 0.5 if true else 0.0), t)   # hinten etwas länger
			row.append(Vector3(sin(a) * (rx0 + g) * fl, y, zc + cos(a) * (rz0 + g) * fl))
		rows.append(row)
	var s := _st()
	for i in 4:
		for k in SEG:
			var q := [rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]]
			var uv := [Vector2(k, i), Vector2(k + 1, i), Vector2(k + 1, i + 1), Vector2(k, i + 1)]
			for j in [0, 2, 1, 0, 3, 2]:
				s.set_uv(uv[j] * Vector2(0.35, 0.5)); s.add_vertex(q[j])
	s.generate_normals(); s.generate_tangents()
	_put_hang(ch, s.commit(), mat, "Schoesse", y0, y1)

# --- Wanderstiefel -------------------------------------------------------------------------
static func _boots(ch, f: Dictionary) -> void:
	var kn: float = f["kn"]
	var mat := _cloth(Color(0.3, 0.19, 0.11), "Leder", 0.62, 0.0, 0.9)
	var uvt := func(q: Vector3, n: Vector3) -> Vector2: return _uv_tile(q, n, 4.0)
	_put(ch, _shell(ch, func(c: Vector3) -> bool: return c.y < kn * 0.62, 0.014, uvt, 0.4), mat, "Stiefel")
	_put(ch, _shell(ch, func(c: Vector3) -> bool: return c.y > kn * 0.47 and c.y < kn * 0.62, 0.032, uvt, 0.4), _cloth(Color(0.36, 0.24, 0.14), "Leder", 0.7, 0.0, 0.9), "Schaft")
	_put(ch, _shell(ch, func(c: Vector3) -> bool: return c.y < 0.02, 0.022, uvt, 0.3), _cloth(Color(0.14, 0.1, 0.07), "Leder", 0.8), "Sohle")


# --- Strohhut (Web hatMesh, an die Kopfform angepasst) --------------------------------
static func _hat(ch, f: Dictionary) -> void:
	var hx: float = float(f["hx"]); var hz0: float = float(f["hz0"]); var hz1: float = float(f["hz1"])
	var top: float = float(f["htop"])
	var zc := (hz0 + hz1) * 0.5; var hz := (hz1 - hz0) * 0.5
	var rx := hx * 1.12 + 0.01; var rz := hz * 1.12 + 0.01   # rund über dem kantigen Comic-Kopf: Ecken bleiben unter dem Hut
	var y0 := top - 0.06   # Hut sitzt etwas tiefer auf dem Kopf
	var ch_h := 0.13
	var straw := _straw_mat()
	var crown := _st()
	Armor.tube(crown, [[y0, rx, rz, rz, zc], [y0 + ch_h * 0.6, rx * 0.97, rz * 0.97, rz * 0.97, zc], [y0 + ch_h, rx * 0.86, rz * 0.86, rz * 0.86, zc]], 24)
	Armor.ellip(crown, Vector3(0, y0 + ch_h, zc), Vector3(rx * 0.86, 0.03, rz * 0.86), 0.0, 90.0, -180.0, 180.0, 24, 3)   # leicht gewölbter Deckel
	_attach(ch, "spine006", _done(crown), straw, "Hut")
	# Krempe: breit, außen etwas herabhängend, vorn minimal hochgebogen
	var brim := _st()
	var R0 := maxf(rx, rz); var R1 := R0 + 0.13
	var seg := 32
	for j in seg:
		var b0 := TAU * j / seg; var b1 := TAU * (j + 1) / seg
		var ring := func(b: float, t: float) -> Vector3:
			var r := lerpf(1.0, R1 / R0, t)
			var droop := -0.035 * t * t * (1.0 - 0.6 * maxf(cos(b), 0.0))
			return Vector3(sin(b) * rx * r, y0 + 0.006 + droop, zc + cos(b) * rz * r)
		for k in 3:
			var t0 := k / 3.0; var t1 := (k + 1) / 3.0
			var q := [ring.call(b0, t0), ring.call(b1, t0), ring.call(b1, t1), ring.call(b0, t1)]
			for i in [0, 2, 1, 0, 3, 2]:
				brim.set_uv(Vector2((j + float(i in [1, 2])) / 8.0, t0 + (t1 - t0) * float(i in [2, 3]))); brim.add_vertex(q[i])
	var bm := _straw_mat(); bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_attach(ch, "spine006", _done(brim), bm, "Krempe")
	var band := _st()   # rotbraunes Band
	Armor.tube(band, [[y0 + 0.004, rx * 1.012, rz * 1.012, rz * 1.012, zc], [y0 + 0.035, rx * 1.0, rz * 1.0, rz * 1.0, zc]], 24)
	_attach(ch, "spine006", _done(band), _mat(Color(0.54, 0.23, 0.16), 0.8), "Band")

static func _straw_mat() -> StandardMaterial3D:
	if _canvas.is_empty():
		var nz := FastNoiseLite.new(); nz.noise_type = FastNoiseLite.TYPE_SIMPLEX; nz.frequency = 0.08; nz.fractal_octaves = 2
		var t := NoiseTexture2D.new(); t.width = 128; t.height = 128; t.seamless = true; t.noise = nz
		var g := Gradient.new(); g.set_color(0, Color(0.78, 0.6, 0.3)); g.set_color(1, Color(0.95, 0.8, 0.46)); t.color_ramp = g
		var n2 := FastNoiseLite.new(); n2.frequency = 0.3
		var tn := NoiseTexture2D.new(); tn.width = 128; tn.height = 128; tn.seamless = true; tn.noise = n2; tn.as_normal_map = true; tn.bump_strength = 3.0
		_canvas = [t, tn]
	var m := StandardMaterial3D.new(); m.albedo_texture = _canvas[0]; m.normal_enabled = true; m.normal_texture = _canvas[1]; m.normal_scale = 0.8
	m.roughness = 0.95; m.uv1_scale = Vector3(4, 4, 1)
	return m

# --- Schild auf dem Rücken (Web shBack) ------------------------------------------------
static func _shield_back(ch, f: Dictionary, st: Dictionary) -> void:
	var k: String = st.get("shb", "")
	var W = load("res://scripts/weapons.gd")
	var sh: Node3D = W.shield("kite" if k == "shield2" else "round", Color(0.55, 0.56, 0.6) if k == "shield2" else Color(0.5, 0.33, 0.18))
	var y: float = lerpf(float(f["belt"]), float(f["sh"]), 0.55)
	var zb := _edge(f, y, 0.0, -1.0)
	var sk: Skeleton3D = ch.skel
	var i := sk.find_bone("spine003")
	var ba := BoneAttachment3D.new(); ba.bone_name = "spine003"; ba.name = "WearSchild"; sk.add_child(ba)
	var holder := Node3D.new(); ba.add_child(holder)
	holder.transform = sk.get_bone_global_rest(i).affine_inverse() * Transform3D(Basis(Vector3.FORWARD, 0.25) * Basis(Vector3.UP, PI), Vector3(0, y, zb - 0.05))
	holder.add_child(sh)
