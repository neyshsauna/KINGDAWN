extends RefCounted
## Ferne Bäume als Bildtafeln („Impostor“). Alle Baumarten in EINEM Bildatlas, gerendert aus denselben Materialien
## wie die echten Bäume (Blüte, Herbstlaub, Schnee); bei jedem Jahreszeitwechsel neu gebacken. Je Art 4 Spielarten
## (das Laub-Material färbt jeden Baum nach seiner Lage: mit/ohne Blüten, Herbst gold/rot). Eine Region (128 m)
## ist ein einziger Zeichenaufruf für alle ihre Bäume. Tafeln drehen sich zur Kamera und erscheinen erst ab near_r.
## Zweck: auf dem Handy-Browser (Prozessor-begrenzt) die vielen Zeichenaufrufe der Vegetation sparen.

const SHADER := """
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex2 : source_color, filter_linear_mipmap, repeat_disable;   // nächste Jahreszeit (Überblendung)
uniform float mixv = 0.0;
uniform vec2 grid = vec2(10.0, 6.0);
uniform float near_r = 60.0;
uniform float far_r = 400.0;
varying float vdist;
varying vec2 tile;
void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 cp = INV_VIEW_MATRIX[3].xyz;
	vec3 to = cp - o; to.y = 0.0;
	vdist = length(to);
	vec3 f = to / max(vdist, 0.001);
	vec3 r = vec3(f.z, 0.0, -f.x);
	vec3 wp = o + r * VERTEX.x * sx + vec3(0.0, VERTEX.y * sy, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(f + vec3(0.0, 0.9, 0.0)), 0.0)).xyz);
	float id = floor(INSTANCE_CUSTOM.r * 255.0 + 0.5);
	tile = vec2(mod(id, grid.x), floor(id / grid.x));
}
void fragment() {
	if (vdist < near_r || vdist > far_r) discard;
	vec2 uv = (tile + clamp(UV, vec2(0.004), vec2(0.996))) / grid;
	vec4 c = mixv > 0.001 ? mix(texture(tex, uv), texture(tex2, uv), mixv) : texture(tex, uv);
	if (c.a < 0.5) discard;
	ALBEDO = c.rgb;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
"""
const REGION := 128.0
const TW := 128
const TH := 256
const COLS := 10
const VAR_TV := [0.05, 0.2, 0.9, 0.75]   # Zufallswert des Laub-Shaders: ohne Blüte/gold, Blüte/gold, ohne/rot, Blüte/rot

const BLOOM := 0.7   # ab hier blüht der Baum, gleicher Wert wie in leaves.gdshader

var mat := ShaderMaterial.new()
var atlases := {}   # Jahreszeit → Bildtafel (bleibt, damit der nächste Wechsel ohne Neubacken überblendet)
var info := {}      # Art → [Kantenlänge S, Mittelhöhe, Kachel-Index]
var nodes := []
var done := false
var baking := false
var season := -1
var _vx := []   # Bake-Position je Spielart, damit der Shader genau diesen Zufallswert bekommt

func build(main: Node3D, trees: Array, parts_of: Callable) -> void:
	var sh := Shader.new(); sh.code = SHADER; mat.shader = sh
	var by := {}   # Region → [Baum-Index]
	for i in trees.size():
		var tr: Dictionary = trees[i]
		var path: String = tr["path"]
		if not info.has(path):
			var bb := AABB(); var first := true
			for part in parts_of.call(path):
				var a: AABB = (part[1] as Transform3D) * (part[0] as Mesh).get_aabb()
				bb = a if first else bb.merge(a); first = false
			info[path] = [maxf(bb.size.y, bb.size.x * 2.0) * 1.04, bb.get_center().y, info.size() * 4]
		var o: Vector3 = (tr["t"] as Transform3D).origin
		var rk := Vector2i(floori(o.x / REGION), floori(o.z / REGION))
		if not by.has(rk): by[rk] = []
		by[rk].append(i)
	var rows := int(ceil(info.size() * 4 / float(COLS)))
	mat.set_shader_parameter("grid", Vector2(COLS, rows))
	var quad := QuadMesh.new(); quad.size = Vector2(1, 1)
	for rk in by:
		var ids: Array = by[rk]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
		mm.mesh = quad; mm.instance_count = ids.size()
		var box := AABB(); var first := true
		for j in ids.size():
			var tr: Dictionary = trees[ids[j]]
			var t: Transform3D = tr["t"]
			var inf: Array = info[tr["path"]]
			var S: float = inf[0]; var sc: float = t.basis.get_scale().y
			var x := Transform3D(Basis().scaled(Vector3(S * 0.5 * sc, S * sc, 1.0)), t.origin + Vector3(0, float(inf[1]) * sc, 0))
			mm.set_instance_transform(j, x if tr["alive"] else Transform3D(Basis().scaled(Vector3.ZERO), t.origin))
			mm.set_instance_custom_data(j, Color(float(int(inf[2]) + _variant(t.origin)) / 255.0, 0, 0, 0))
			tr["imp"] = [mm, j, x]
			var b := AABB(t.origin - Vector3(S * 0.5, 0, S * 0.5) * sc, Vector3(S, S * 1.1, S) * sc)
			box = b if first else box.merge(b); first = false
		mm.custom_aabb = box
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false   # erst wenn die Bilder fertig sind
		main.add_child(mi); nodes.append(mi)

## Zufallswert wie im Laub-Shader (tv) → Spielart 0..3
static func _tv(x: float, z: float) -> float:
	var v := sin(x * 12.9898 + z * 78.233) * 43758.5453
	return v - floor(v)

func _variant(o: Vector3) -> int:
	var tv := _tv(o.x, o.z)
	var bloom := fmod(tv * 3.7, 1.0) >= BLOOM
	return (1 if bloom else 0) + (2 if tv > 0.5 else 0)

## Atlas der aktuellen Jahreszeit rendern (eigene kleine Welt, unbeleuchtet = reine Farbe des Materials)
## force: Jahreszeit nur für diese Tafel (eigene Material-Kopien mit festen Jahreszeit-Werten statt der globalen):
## so lässt sich die nächste Jahreszeit jederzeit im Hintergrund vorbacken, ohne dass sich die sichtbare Welt ändert.
static var _bsh := {}
static func _bake_mat(m: Material, si: int) -> Material:
	if not (m is ShaderMaterial) or (m as ShaderMaterial).shader == null: return m
	var sm := m as ShaderMaterial
	var code := sm.shader.code
	if not code.contains("global uniform float season_"): return m
	if not _bsh.has(sm.shader):
		var sh := Shader.new()
		for k in ["season_autumn", "season_snow", "season_spring", "season_summer"]: code = code.replace("global uniform float " + k, "uniform float " + k)
		sh.code = code; _bsh[sm.shader] = sh
	var out := ShaderMaterial.new(); out.shader = _bsh[sm.shader]
	for u in sm.shader.get_shader_uniform_list():
		var v = sm.get_shader_parameter(u["name"])
		if v != null: out.set_shader_parameter(u["name"], v)
	out.set_shader_parameter("season_autumn", 1.0 if si == 2 else 0.0); out.set_shader_parameter("season_snow", 1.0 if si == 3 else 0.0)
	out.set_shader_parameter("season_spring", 1.0 if si == 0 else 0.0); out.set_shader_parameter("season_summer", 1.0 if si == 1 else 0.0)
	return out

func bake(main: Node3D, parts_of: Callable, season_now: int, force := false) -> void:
	if baking: return
	baking = true
	if _vx.is_empty():   # Stellen nahe 0 suchen, an denen tv den Zielwert hat (kleine Zahlen = gleich auf Prozessor und Grafikkarte)
		for target in VAR_TV:
			var best := 0.0; var bd := 9.0
			for i in 6000:
				var x := i * 0.0005
				var d := absf(_tv(x, 0.0) - target)
				if d < bd: bd = d; best = x
			_vx.append(best)
	var rows := int(ceil(info.size() * 4 / float(COLS)))
	var vp := SubViewport.new(); vp.size = Vector2i(TW, TH); vp.transparent_bg = true; vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_CLEAR_COLOR
	vp.add_child(env)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.keep_aspect = Camera3D.KEEP_HEIGHT
	vp.add_child(cam)
	var holder := Node3D.new(); vp.add_child(holder)
	main.add_child(vp)
	var atlas := Image.create(TW * COLS, TH * rows, false, Image.FORMAT_RGBA8)
	for path in info:
		for c in holder.get_children(): c.free()
		for part in parts_of.call(path):
			var mi := MeshInstance3D.new(); mi.mesh = part[0]; mi.transform = part[1]; holder.add_child(mi)
			if force:
				for si in (part[0] as Mesh).get_surface_count(): mi.set_surface_override_material(si, _bake_mat((part[0] as Mesh).surface_get_material(si), season_now))
		var S: float = info[path][0]; var cy: float = info[path][1]
		for v in 4:
			var idx: int = int(info[path][2]) + v
			holder.position = Vector3(_vx[v], 0, 0)
			cam.size = S; cam.near = 0.05; cam.far = 200.0
			cam.position = Vector3(_vx[v], cy, 60.0); cam.look_at(Vector3(_vx[v], cy, 0))
			RenderingServer.global_shader_parameter_set("player_head", cam.position)   # Durchsicht-Loch zum Spieler aus
			for k in 2: await main.get_tree().process_frame
			var img: Image = vp.get_texture().get_image()
			if img == null: vp.queue_free(); baking = false; return   # ohne Grafik (Tests): keine Tafeln, echte Bäume bleiben
			img.convert(Image.FORMAT_RGBA8)
			atlas.blit_rect(img, Rect2i(0, 0, TW, TH), Vector2i((idx % COLS) * TW, (idx / COLS) * TH))
	atlas.generate_mipmaps()
	var it := ImageTexture.create_from_image(atlas); atlases[season_now] = it
	if season < 0 or season_now == season or not keep_tex: mat.set_shader_parameter("tex", it); mat.set_shader_parameter("mixv", 0.0)
	vp.queue_free()
	for n in nodes: if is_instance_valid(n): n.visible = true
	if not keep_tex: season = season_now
	done = true; baking = false

var keep_tex := false   # beim Vorbacken der nächsten Jahreszeit die sichtbare Tafel nicht wechseln

## Überblendung zwischen zwei gebackenen Jahreszeiten (Gewicht w der neuen, wie die Bäume selbst)
func blend(von: int, zu: int, w: float) -> void:
	if not atlases.has(von) or not atlases.has(zu): return
	mat.set_shader_parameter("tex", atlases[von]); mat.set_shader_parameter("tex2", atlases[zu]); mat.set_shader_parameter("mixv", clampf(w, 0.0, 1.0))

func set_range(near_r: float, far_r: float) -> void:
	mat.set_shader_parameter("near_r", near_r); mat.set_shader_parameter("far_r", far_r)

static func show(tr: Dictionary, on: bool) -> void:
	if not tr.has("imp"): return
	var e: Array = tr["imp"]
	(e[0] as MultiMesh).set_instance_transform(e[1], e[2] if on else Transform3D(Basis().scaled(Vector3.ZERO), (e[2] as Transform3D).origin))
