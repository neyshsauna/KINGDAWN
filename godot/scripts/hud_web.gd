extends Control
## HUD im Glas-Look: schmale Leisten (Leben, Hunger, Durst) in einer Glas-Pille über der Werkzeugleiste,
## Stufe/Erfahrung daneben, Ausdauer als Ring ums Fadenkreuz (nur wenn nicht voll), runde Minikarte mit Nordmarke.

const UT := preload("res://scripts/ui_theme.gd")
const ICON := 22.0
var world
var mini: TextureRect
var _ic := {}

func setup(w) -> void:
	world = w
	set_anchors_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["_hp", "_hun", "_thr"]: _ic[k] = UT.icon(k)
	mini = TextureRect.new(); mini.size = Vector2(150, 150); mini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new(); sh.code = """shader_type canvas_item;
uniform vec2 c = vec2(0.5); uniform float r = 0.08;
void fragment() {
	vec2 d = UV - 0.5; float l = length(d);
	COLOR = texture(TEXTURE, c + d * 2.0 * r);
	COLOR.a *= smoothstep(0.5, 0.48, l);
	COLOR.rgb = mix(COLOR.rgb, vec3(0.06, 0.08, 0.12), smoothstep(0.44, 0.465, l));   // Glasrand
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), smoothstep(0.455, 0.465, l) * (1.0 - smoothstep(0.47, 0.48, l)) * 0.35);
}"""
	var m := ShaderMaterial.new(); m.shader = sh; mini.material = m
	add_child(mini)

func _process(_dt: float) -> void:
	visible = world.ui.visible and not world.ui.open
	if not visible: return
	var vs := get_viewport_rect().size
	var ins: Vector4 = world.safe_ins()
	if world.map and world.map.tex == null: world.map._make_tex()
	if world.map and world.map.tex:
		mini.texture = world.map.tex
		var S: float = world.SIZE; var p: Vector3 = world.player.global_position
		(mini.material as ShaderMaterial).set_shader_parameter("c", Vector2(p.x / S + 0.5, p.z / S + 0.5))
		(mini.material as ShaderMaterial).set_shader_parameter("r", 60.0 / S)   # 60 m Radius
	var tc = world.touch
	mini.position = Vector2(vs.x - 166 - ins.z, (140.0 if tc and tc.on else 54.0) + ins.y)   # Touch: unter der Knopfreihe
	queue_redraw()

func _draw() -> void:
	var s = world.surv
	var hb: Control = world.ui._hb
	var vs := get_viewport_rect().size
	# Glas-Pille über der Leiste: drei schmale Leisten mit Symbol
	var bw := 118.0; var gap := 22.0; var pw := 3 * (22.0 + bw) + 2 * gap + 28.0; var ph := 30.0
	var pr := Rect2(hb.position.x + (hb.size.x - pw) / 2.0, hb.position.y - ph - 10.0, pw, ph)
	draw_style_box(UT.sb("pill", 14, Vector4.ZERO), pr)
	var x := pr.position.x + 14.0; var cy := pr.position.y + ph / 2.0
	for it in [["_hp", s.hp / s.max_hp(), "hp"], ["_hun", s.hun / 100.0, "hun"], ["_thr", s.thr / 100.0, "thr"]]:
		draw_texture_rect(_ic[it[0]], Rect2(x, cy - 9, 18, 18), false)
		var r := Rect2(x + 22, cy - 3.5, bw, 7)
		draw_style_box(_flat(Color(1, 1, 1, 0.16)), r)
		var f: float = clampf(float(it[1]), 0.0, 1.0)
		if f > 0.0: draw_style_box(UT.bar_fill(String(it[2])), Rect2(r.position, Vector2(maxf(r.size.x * f, 7.0), r.size.y)))
		x += 22.0 + bw + gap
	# Stufe als kleine Marke rechts neben der Pille, Erfahrung als dünne Linie unter der Pille
	var sk = world.get("skills")
	if sk:
		var need: float = float(sk.need(sk.level + 1)); var prev: float = float(sk.need(sk.level)) if sk.level > 0 else 0.0
		var fx := clampf((float(sk.xp) - prev) / maxf(need - prev, 1.0), 0.0, 1.0)
		var lr := Rect2(pr.end.x + 8, pr.position.y, ph, ph)
		draw_style_box(UT.sb("pill", 14, Vector4.ZERO), lr)
		var fnt := UT.font_bold(); var t := str(sk.level)
		var tw := fnt.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(fnt, Vector2(lr.position.x + (ph - tw) / 2.0, cy + 5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UT.GOLD)
		draw_arc(lr.get_center(), ph / 2.0 - 2.0, -PI / 2.0, -PI / 2.0 + TAU * fx, 32, UT.GOLD, 2.0, true)
	# Ausdauer: Ring ums Fadenkreuz, nur wenn nicht voll
	if s.sta < 99.5:
		var c := vs / 2.0
		draw_arc(c, 13.0, 0, TAU, 40, Color(1, 1, 1, 0.18), 3.0, true)
		draw_arc(c, 13.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(s.sta / 100.0, 0, 1), 40, Color(0.69, 0.93, 0.55) if s.sta > 25.0 else Color(1, 0.45, 0.45), 3.0, true)
	# Minikarte: Nordmarke oben am Ring, Spielerpfeil in Akzentfarbe (Karte ist genordet)
	var yaw: float = world.player.yaw
	var mc := mini.position + mini.size / 2.0
	var fnt2 := UT.font_bold()
	var nw := fnt2.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_circle(mc + Vector2(0, -mini.size.y / 2.0 + 2), 11.0, Color(0.06, 0.08, 0.12, 0.92))
	draw_string(fnt2, mc + Vector2(-nw / 2.0, -mini.size.y / 2.0 + 7), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UT.GOLD)
	var fw := Vector2(-sin(yaw), -cos(yaw))
	var tri := PackedVector2Array([mc + fw * 10, mc + fw.rotated(2.5) * 8, mc + fw.rotated(-2.5) * 8])
	draw_colored_polygon(tri, UT.GOLD)
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.02, 0.04, 0.07), 1.5, true)

var _fb := {}
func _flat(c: Color) -> StyleBoxFlat:
	if not _fb.has(c):
		var b := StyleBoxFlat.new(); b.bg_color = c; b.set_corner_radius_all(4); _fb[c] = b
	return _fb[c]
