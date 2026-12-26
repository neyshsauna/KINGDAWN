extends RefCounted
## Kleidung an den Comic-Figuren (PkChar) wie im Original (HTML pkArmTex/tabAtt/hatMesh/pkWear/shBack), ausgearbeitet:
## - Rüstung: Kleidung der Figur in Leder- bzw. Eisenton umgefärbt (wie Web), dazu Wappenrock mit deinem Wappen,
##   Gürtel mit Schnalle, Schulterstücke (Leder mit Naht bzw. zwei Eisenplatten mit Nieten), Eisen: Halsberge.
## - Strohhut: Kopf, Band und hängende Krempe, auf die Kopfform der Figur angepasst (Helm/Krone/Mütze werden ausgeblendet).
## - Wollmantel: langer Mantel (Färbung von Schulter bis unters Knie wie Web) mit Fellkragen und Knöpfen.
## - Wanderstiefel: Füße lederbraun mit umgeschlagenem Schaft.
## - Schild auf dem Rücken, wenn er gerade nicht in der Hand ist.
## Maße kommen aus dem Modell selbst (Ruhepose), deshalb sitzt alles bei jeder Figur und Größe.
## st = {"arm": ""|"arm"|"arm2", "hat": bool, "coat": bool, "boot": bool, "shb": ""|"shield"|"shield2", "c1": Color, "c2": Color, "crest": Texture2D}

const Armor := preload("res://scripts/armor.gd")
const ARMM := {"arm": [26.0, 0.52, 0.7], "arm2": [212.0, 0.06, 1.02]}   # Web: Farbton, Sättigung, Helligkeit der Umfärbung
const COAT := Color(0.47, 0.35, 0.25)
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
	for n in ch.skel.get_children():
		if String(n.name).begins_with("Wear"): ch.skel.remove_child(n); n.queue_free()
	if String(ch.get_meta("pk_p")["pk"]) in HELM_HEADS: st = st.duplicate(); st["hat"] = false
	var fit := _fit(ch)
	if not ch.has_meta("w_weights"): ch.set_meta("w_weights", _weights(ch))
	_body(ch, st, fit)
	for mi in ch.skel.find_children("*", "MeshInstance3D", false, false):   # Strohhut ersetzt Helm, Krone, Mütze
		if String(mi.name) in HEADWEAR: (mi as MeshInstance3D).visible = not st.get("hat", false)
	if st.get("hat", false): _hat(ch, fit)
	var arm: String = st.get("arm", "")
	if arm != "":
		_tabard(ch, fit, st)
		_shoulders(ch, fit, arm)
		if arm == "arm2": _gorget(ch, fit)
	if st.get("coat", false): _coat_parts(ch, fit)
	if st.get("boot", false): _cuffs(ch, fit)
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
static func _body(ch, st: Dictionary, f: Dictionary) -> void:
	var p: Dictionary = ch.get_meta("pk_p")
	var arm: String = st.get("arm", "")
	var mask: bool = st.get("coat", false) or st.get("boot", false)
	for mi in ch.skel.find_children("*", "MeshInstance3D", false, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or String(m.get_meta("kind", "")) == "hair" or String(m.name).begins_with("Wear") or m.is_queued_for_deletion(): continue
		if not m.has_meta("w_mesh0"): m.set_meta("w_mesh0", m.mesh); m.set_meta("w_mat0", m.material_override)
		var mesh0: Mesh = m.get_meta("w_mesh0"); var mat0: StandardMaterial3D = m.get_meta("w_mat0")
		if mat0 == null: continue
		var sm0 := mesh0.surface_get_material(0) as StandardMaterial3D
		var tex: Texture2D = mat0.albedo_texture
		var src: Texture2D = sm0.albedo_texture if sm0 and sm0.albedo_texture else tex   # Original-Textur (ohne Umfärbung), sonst die aktuelle
		if arm != "" and src: tex = PkChar._tex(src, {"hue": 0, "skin": p.get("skin"), "sat": p.get("sat"), "mono": ARMM[arm]})
		if not mask:
			m.mesh = mesh0
			if arm == "": m.material_override = mat0
			else:
				var mm := mat0.duplicate() as StandardMaterial3D; mm.albedo_texture = tex
				if arm == "arm2": mm.metallic = 0.35; mm.roughness = 0.5   # Eisen glänzt leicht, Leder bleibt matt
				m.material_override = mm
			continue
		m.mesh = _masked(mesh0, f, st, src)
		var sm := ShaderMaterial.new(); sm.shader = _wear_shader()
		sm.set_shader_parameter("tex", tex); sm.set_shader_parameter("tint", Vector3(mat0.albedo_color.r, mat0.albedo_color.g, mat0.albedo_color.b))
		sm.set_shader_parameter("metal", 0.35 if arm == "arm2" else 0.0)
		m.material_override = sm

## Kopie des Netzes mit Farbmaske je Ecke (Web pkWear: Mantel von unterm Knie bis zum Hals innerhalb der Ellbogen, Stiefel unten)
## Hemdfarbe am Unterarm der Figur (Ruhepose, Oberseite zwischen Ellbogen und Handgelenk) für den Ego-Ärmel
static func sleeve_col(ch, fallback: Color) -> Color:
	if ch == null or ch.skel == null: return fallback
	var sk: Skeleton3D = ch.skel
	var q: Vector3 = (_bone(sk, "forearmL") * 0.7 + _bone(sk, "handL") * 0.3) + Vector3(0, 0.06, 0)
	for mi in sk.find_children("*", "MeshInstance3D", false, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or String(m.name) != "Body": continue
		var mesh0: Mesh = m.get_meta("w_mesh0") if m.has_meta("w_mesh0") else m.mesh
		var mat := (m.get_meta("w_mat0") if m.has_meta("w_mat0") else m.material_override) as StandardMaterial3D   # umgefärbte Figur, ohne Rüstung
		if mat == null or mat.albedo_texture == null: return fallback
		var arr: Array = mesh0.surface_get_arrays(0)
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

static func _skin(img: Image, t: Vector2) -> bool:
	var c := img.get_pixel(clampi(int(t.x * img.get_width()), 0, img.get_width() - 1), clampi(int(t.y * img.get_height()), 0, img.get_height() - 1))
	return c.h > 0.015 and c.h < 0.12 and c.s > 0.18 and c.s < 0.7 and c.v > 0.55

static func _masked(mesh0: Mesh, f: Dictionary, st: Dictionary, src: Texture2D = null) -> Mesh:
	var key := "wm_%s_%s" % [st.get("coat", false), st.get("boot", false)]
	if mesh0.has_meta(key): return mesh0.get_meta(key)
	var arr: Array = mesh0.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray(); cols.resize(v.size())
	var kn: float = f["kn"]; var ne: float = f["ne"]; var el: float = f["wr"]; var elb: float = f["el"]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var img: Image = src.get_image() if src else null
	if img and img.is_compressed(): img.decompress()
	var top: float = minf(ne - 0.005, float(f["sh"]) + 0.03)
	var hw: float = float(f["hw"]) * 1.15; var atop: float = float(f["ua"].y) + 0.15   # Arme (T-Pose) und Schulterdach ganz einfärben (Bart/Kinn vorn bleiben frei), auch wenn sie höher als die Schultern liegen   # Kinn/Bart bleiben frei (Comic-Köpfe sitzen tief)
	for i in v.size():
		var q := v[i]
		var c := Color(0, 0, 0, 0)
		if st.get("boot", false) and q.y < kn * 0.55: c = Color(BOOT.r, BOOT.g, BOOT.b, 0.88)
		elif st.get("coat", false) and q.y > kn * 0.8 and q.y < (atop if absf(q.x) > hw or (absf(q.x) > hw * 0.5 and q.z < 0.06) else top) and absf(q.x) < el and not (absf(q.x) > elb and img and _skin(img, uv[i])):
			c = Color(COAT.r, COAT.g, COAT.b, 0.88)   # Ärmel bis zum Handgelenk, Hände bleiben Haut
		cols[i] = c
	arr[Mesh.ARRAY_COLOR] = cols
	var am := ArrayMesh.new()
	var fmt: int = (mesh0 as ArrayMesh).surface_get_format(0)
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, (fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) | Mesh.ARRAY_FORMAT_COLOR)
	am.surface_set_material(0, mesh0.surface_get_material(0))
	mesh0.set_meta(key, am)
	return am

static func _wear_shader() -> Shader:
	if _shader: return _shader
	_shader = Shader.new()
	_shader.code = """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 tint = vec3(0.84, 0.83, 0.8);
uniform float metal = 0.0;
void fragment() {
	vec4 a = texture(tex, UV);
	float l = dot(pow(a.rgb, vec3(1.0 / 2.2)), vec3(0.333));
	vec3 w = pow(COLOR.rgb * (0.62 + 0.55 * l), vec3(2.2));   // Web pkWear (sRGB): Stoff in Mantel-/Stiefelfarbe, Muster bleibt als Helligkeit
	ALBEDO = mix(a.rgb, w, COLOR.a) * tint;
	METALLIC = metal * (1.0 - COLOR.a);
	ROUGHNESS = mix(1.0, 0.5, metal * (1.0 - COLOR.a));
	SPECULAR = 0.2;
	RIM = 0.35; RIM_TINT = 0.6;
}
"""
	return _shader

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

# --- Wappenrock (Web tabAtt) -------------------------------------------------------
const TXS := [-1.0, -0.5, 0.0, 0.5, 1.0]
static func _tabard(ch, f: Dictionary, st: Dictionary) -> void:
	var W: float = float(f["hw"]) * 0.84
	var top: float = float(f["sh"]) + 0.005
	var belt: float = float(f["belt"])
	var g := 0.014
	var rows_f := []; var rows_b := []
	var N := 7
	for i in N:
		var y := lerpf(top, belt, float(i) / (N - 1))
		var wf := W * (0.86 if i == 0 else 1.0)
		var rf := []; var rb := []
		for t in TXS:
			var x: float = t * wf
			rf.append(Vector3(x, y, _edge(f, y, x, 1.0) + g))
			rb.append(Vector3(x * 0.92, y, _edge(f, y, x * 0.92, -1.0) - g * 1.4))
		rows_f.append(rf); rows_b.append(rb)
	var crest: Texture2D = st.get("crest")
	var c1: Color = st.get("c1", Color(0.55, 0.12, 0.1)); var c2: Color = st.get("c2", Color(0.9, 0.8, 0.4))
	var mf := _mat(Color.WHITE, 0.88, 0.0, false); mf.albedo_texture = crest
	if crest == null: mf.albedo_color = c1
	var mb := _mat(c1.darkened(0.15), 0.9, 0.0, false)
	var s1 := _st(); _grid(s1, rows_f, 0.0, 0.7, true); _attach(ch, "spine003", _done(s1), mf, "Rock")
	var s2 := _st(); _grid(s2, rows_b, 0.0, 1.0); _attach(ch, "spine003", _done(s2), mb, "RockHinten")
	# Schulterstege verbinden vorn und hinten
	var s3 := _st()
	for sx in [-1.0, 1.0]:
		var zf: float = rows_f[0][2].z; var zb: float = rows_b[0][2].z
		_box(s3, Vector3(sx * W * 0.62, top + 0.012, (zf + zb) * 0.5), Vector3(W * 0.34, 0.024, zf - zb + 0.01))
	_attach(ch, "spine003", _done(s3), mb, "Steg")
	# Gürtel vorn und hinten mit Goldschnalle
	var lf: Array = rows_f[N - 1]; var lb: Array = rows_b[N - 1]
	var sb := _st()
	var zf2: float = lf[2].z + 0.012; var zb2: float = lb[2].z - 0.012
	var hwb: float = float(f["hw"]) * 1.06
	var rowsF := []; var rowsB := []
	for dy in [0.025, -0.025]:
		var a := []; var b := []
		for k in 9:
			var x := lerpf(-hwb, hwb, k / 8.0)
			a.append(Vector3(x, belt + dy, maxf(_edge(f, belt + dy, x, 1.0), zf2 - 0.01) + 0.012))
			b.append(Vector3(x, belt + dy, minf(_edge(f, belt + dy, x, -1.0), zb2 + 0.01) - 0.012))
		rowsF.append(a); rowsB.append(b)
	_grid(sb, rowsF, 0.0, 1.0, true); _grid(sb, rowsB, 0.0, 1.0)
	_attach(ch, "spine001", _done(sb), _mat(Color(0.29, 0.18, 0.11), 0.75, 0.0, false), "Guertel")
	var sg := _st(); _box(sg, Vector3(0, belt, zf2 + 0.016), Vector3(0.06, 0.055, 0.012))
	var sg2 := _st(); _box(sg2, Vector3(0, belt, zf2 + 0.022), Vector3(0.032, 0.028, 0.006))
	_attach(ch, "spine001", _done(sg), Armor.gold(), "Schnalle")
	_attach(ch, "spine001", _done(sg2), _mat(Color(0.29, 0.18, 0.11), 0.7), "SchnalleMitte")
	# Rockteil am Becken: hängt gerade, unten leicht ausgestellt, endet über dem Knie
	var bottom: float = float(f["kn"]) + 0.05
	var R := []; var RB := []
	for d in [0.0, 0.33, 0.66, 1.0]:
		var y := lerpf(belt - 0.02, bottom, d)
		var w: float = W * (1.0 + d * 0.14)
		var a := []; var b := []
		for t in TXS:
			a.append(Vector3(t * w, y, zf2 - 0.004 + d * (belt - bottom) * 0.12))
			b.append(Vector3(t * w * 0.92, y, zb2 + 0.004 - d * (belt - bottom) * 0.12))
		R.append(a); RB.append(b)
	var s4 := _st(); _grid(s4, R, 0.7, 1.0, true); _attach(ch, "spine", _done(s4), mf, "Rockteil")
	var s5 := _st(); _grid(s5, RB, 0.0, 1.0); _attach(ch, "spine", _done(s5), mb, "RockteilHinten")
	# goldene Borte unten am Saum
	var s6 := _st()
	var hem := [[], []]
	for t in TXS:
		hem[0].append(R[3][TXS.find(t)] + Vector3(0, 0.022, 0.002)); hem[1].append(R[3][TXS.find(t)] + Vector3(0, -0.002, 0.002))
	_grid(s6, hem, 0.0, 1.0, true)
	_attach(ch, "spine", _done(s6), _mat(c2.lerp(Color(0.85, 0.66, 0.29), 0.6), 0.6, 0.3, false), "Borte")

# --- Schulterstücke ----------------------------------------------------------------
static func _shoulders(ch, f: Dictionary, arm: String) -> void:
	var ua: Vector3 = f["ua"]; var r: float = float(f["ar"]) * 1.02
	for sx in [1.0, -1.0]:
		var c := Vector3(ua.x * sx + sx * r * 0.15, ua.y + r * 0.12, ua.z)
		var bone := "upper_armL" if sx > 0 else "upper_armR"
		if arm == "arm":
			var st := _st()
			Armor.ellip(st, c, Vector3(r * 1.05, r * 0.82, r * 1.02), 0.0, 90.0, -180.0, 180.0, 16, 6)
			var m := _mat(LEATHER, 0.82); _attach(ch, bone, _done(st), m, "Schulter")
			var rim := _st()   # dunkle Naht am Rand
			Armor.ellip(rim, c + Vector3(0, -0.004, 0), Vector3(r * 1.09, r * 0.2, r * 1.06), 0.0, 25.0, -180.0, 180.0, 16, 1)
			_attach(ch, bone, _done(rim), _mat(LEATHER.darkened(0.45), 0.9), "Naht")
		else:
			var m := Armor.metal(Color(0.82, 0.84, 0.88))
			for k in 2:   # zwei überlappende Platten
				var st := _st()
				var rr := r * (1.12 - k * 0.0) ; var cc := c + Vector3(sx * k * r * 0.18, -k * r * 0.42, 0)
				Armor.ellip(st, cc, Vector3(rr * (1.0 + k * 0.06), rr * 0.78, rr * (1.04 + k * 0.04)), 0.0 if k == 0 else -10.0, 90.0 if k == 0 else 55.0, -180.0, 180.0, 18, 6)
				_attach(ch, bone, _done(st), m, "Platte%d" % k)
			var rv := _st()   # Nieten
			for a in [-60.0, 0.0, 60.0]:
				var b := deg_to_rad(a)
				var p := c + Vector3(sx * sin(b) * r * 0.5, r * 0.72, cos(b) * r * 0.45)
				Armor.ellip(rv, p, Vector3.ONE * 0.012, -90.0, 90.0, -180.0, 180.0, 6, 3)
			_attach(ch, bone, _done(rv), Armor.gold(), "Nieten")

## Eisenrüstung: Halsberge (Kettenkragen) um den Halsansatz
static func _gorget(ch, f: Dictionary) -> void:
	var y: float = float(f["sh"]) + 0.01; var hw: float = float(f["hw"])
	var zf := _edge(f, y - 0.03, 0.0, 1.0); var zb := _edge(f, y - 0.03, 0.0, -1.0)
	var zc := (zf + zb) * 0.5; var rz := (zf - zb) * 0.5
	var st := _st()
	Armor.tube(st, [[y - 0.03, hw * 0.78, rz * 0.98 + 0.012, rz * 0.98 + 0.012, zc], [y + 0.02, hw * 0.66, rz * 0.86 + 0.012, rz * 0.86 + 0.012, zc], [y + 0.05, hw * 0.5, rz * 0.66, rz * 0.66, zc]], 20)
	_attach(ch, "spine003", _done(st), Armor.metal(Color(0.7, 0.72, 0.76)), "Halsberge")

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

# --- Wollmantel: Fellkragen, Knöpfe ---------------------------------------------------
static func _coat_parts(ch, f: Dictionary) -> void:
	var y: float = float(f["sh"]); var hw: float = float(f["hw"])
	var zf := _edge(f, y - 0.03, 0.0, 1.0); var zb := _edge(f, y - 0.03, 0.0, -1.0)
	var zc := (zf + zb) * 0.5; var rz := (zf - zb) * 0.5
	var st := _st()
	Armor.tube(st, [[y - 0.045, hw * 0.92, rz + 0.02, rz + 0.02, zc], [y + 0.0, hw * 0.88, rz + 0.035, rz + 0.03, zc], [y + 0.045, hw * 0.7, rz * 0.82 + 0.02, rz * 0.82 + 0.02, zc]], 22)
	_attach(ch, "spine003", _done(st), Armor.fur(Color(0.84, 0.78, 0.66)), "Kragen")
	var bt := _st()
	for k in 3:
		var by := lerpf(y - 0.09, float(f["belt"]) + 0.02, k / 2.0)
		Armor.ellip(bt, Vector3(0, by, _edge(f, by, 0.0, 1.0) + 0.006), Vector3(0.016, 0.016, 0.008), -90.0, 90.0, -180.0, 180.0, 8, 4)
	_attach(ch, "spine003", _done(bt), _mat(Color(0.18, 0.12, 0.08), 0.6), "Knoepfe")

# --- Wanderstiefel: umgeschlagener Schaft ------------------------------------------------
static func _cuffs(ch, f: Dictionary) -> void:
	var y: float = float(f["kn"]) * 0.55; var r: float = float(f["sr"])
	for b in ["shinL", "shinR"]:
		var sp := _bone(ch.skel, b)
		var st := _st()
		Armor.tube(st, [[y - 0.03, r * 1.12, r * 1.12, r * 1.12, sp.z], [y + 0.012, r * 1.16, r * 1.16, r * 1.16, sp.z]], 16, -180.0, 180.0, Color.WHITE, 0.86, Vector3(sp.x, 0, 0))
		_attach(ch, b, _done(st), _mat(BOOT.darkened(0.15), 0.8), "Schaft")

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
