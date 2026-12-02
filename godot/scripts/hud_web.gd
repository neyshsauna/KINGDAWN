extends Control
## HUD wie im Web-Spiel: Herzen, Keulen und Tropfen über der Werkzeugleiste, Ausdauer- und Erfahrungsleiste,
## runde Minikarte oben rechts und Kompassband oben in der Mitte.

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
	COLOR.rgb = mix(COLOR.rgb, vec3(0.16, 0.11, 0.07), smoothstep(0.43, 0.46, l));   // Rahmen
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
	var x0 := hb.position.x; var w := hb.size.x; var y := hb.position.y - 8.0
	# Erfahrung (Stufe in der Mitte) und Ausdauer
	var sk = world.get("skills")
	if sk:
		var need: float = float(sk.need(sk.level + 1)); var prev: float = float(sk.need(sk.level)) if sk.level > 0 else 0.0
		var f := clampf((float(sk.xp) - prev) / maxf(need - prev, 1.0), 0.0, 1.0)
		_bar(Rect2(x0, y - 7, w, 7), f, Color(0.55, 0.85, 0.3))
		var fnt := UT.font_bold(); var t := str(sk.level)
		var tw := fnt.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string_outline(fnt, Vector2(x0 + (w - tw) / 2.0, y - 9), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0, 0, 0, 0.8))
		draw_string(fnt, Vector2(x0 + (w - tw) / 2.0, y - 9), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.7, 1.0, 0.45))
	y -= 14.0
	_bar(Rect2(x0, y - 5, w * 0.48, 5), s.sta / 100.0, Color(0.95, 0.85, 0.35))
	y -= 9.0
	# Herzen links, Keulen rechts (wie Minecraft), Tropfen darüber rechts
	_row(Vector2(x0, y - ICON), "_hp", s.hp / s.max_hp(), false)
	_row(Vector2(x0 + w - 10 * ICON, y - ICON), "_hun", s.hun / 100.0, true)
	_row(Vector2(x0 + w - 10 * ICON, y - 2 * ICON - 2), "_thr", s.thr / 100.0, true)
	# Kompass: Band mit Himmelsrichtungen, Blickrichtung in der Mitte
	var vs := get_viewport_rect().size
	var cw := 360.0; var cx := vs.x / 2.0; var cy: float = 22.0 + world.safe_ins().y
	draw_rect(Rect2(cx - cw / 2, cy - 14, cw, 28), Color(0.08, 0.06, 0.04, 0.55))
	var yaw: float = world.player.yaw
	var fnt2 := UT.font_bold()
	for i in 8:
		var a := i * PI / 4.0
		var d := wrapf(a + yaw, -PI, PI)   # yaw 0 = Blick nach -Z = Norden, yaw wächst nach Westen
		if absf(d) > PI / 2.2: continue
		var px := cx + d / (PI / 2.2) * cw / 2.0
		var lab: String = ["N", "NO", "O", "SO", "S", "SW", "W", "NW"][i]
		var sz := 17 if i % 2 == 0 else 12
		var tw := fnt2.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		draw_string(fnt2, Vector2(px - tw / 2, cy + sz * 0.35), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(1, 0.35, 0.3) if i == 0 else Color(0.97, 0.93, 0.84, 1.0 - absf(d) / 1.6))
	draw_line(Vector2(cx, cy - 14), Vector2(cx, cy - 8), Color(1, 0.85, 0.4), 2.0)
	# Spielerpfeil auf der Minikarte (Karte ist genordet)
	var mc := mini.position + mini.size / 2.0
	var fw := Vector2(-sin(yaw), -cos(yaw))
	draw_colored_polygon(PackedVector2Array([mc + fw * 9, mc + fw.rotated(2.5) * 7, mc + fw.rotated(-2.5) * 7]), Color(1, 0.95, 0.85))

func _row(p: Vector2, k: String, f: float, rtl: bool) -> void:
	var tex: Texture2D = _ic[k]
	for i in 10:
		var j := 9 - i if rtl else i
		var r := Rect2(p.x + j * ICON, p.y, ICON - 2, ICON - 2)
		draw_texture_rect(tex, r, false, Color(0.15, 0.12, 0.1, 0.55))   # leer
		var part := clampf(f * 10.0 - i, 0.0, 1.0)
		if part <= 0.0: continue
		var ts := tex.get_size()
		if rtl:   # von rechts füllen
			draw_texture_rect_region(tex, Rect2(r.position.x + r.size.x * (1 - part), r.position.y, r.size.x * part, r.size.y), Rect2(ts.x * (1 - part), 0, ts.x * part, ts.y))
		else:
			draw_texture_rect_region(tex, Rect2(r.position, Vector2(r.size.x * part, r.size.y)), Rect2(0, 0, ts.x * part, ts.y))

func _bar(r: Rect2, f: float, c: Color) -> void:
	draw_rect(r.grow(1), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(f, 0, 1), r.size.y)), c)
