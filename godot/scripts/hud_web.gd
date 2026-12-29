extends Control
## HUD wie im Web-Spiel 1.43: 10 Herzen links, Keulen + Tropfen rechts über der Werkzeugleiste,
## gelbe Ausdauerleiste unter den Herzen, Erfahrungsleiste darunter; runde Minikarte oben links, Kompassband oben rechts.

const UT := preload("res://scripts/ui_theme.gd")
const ICON := 17.0
var world
var mini: TextureRect
var _ic := {}

func setup(w) -> void:
	world = w
	set_anchors_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["_hp", "_hun", "_thr"]: _ic[k] = UT.icon(k)
	mini = TextureRect.new(); mini.size = Vector2(104, 104); mini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE; mini.show_behind_parent = true   # sonst verdeckt sie Pfeil und Nordmarke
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
	mini.position = Vector2(14 + ins.x, 56 + ins.y)   # oben links unter der Tagesanzeige (1.43)
	queue_redraw()

func _row(x: float, y: float, k: String, f: float) -> void:
	# 10 Symbole; voll, teilweise (abgeschnitten) und leer (dunkel) wie die Herzen in 1.43
	var t: Texture2D = _ic[k]; var n := clampf(f, 0.0, 1.0) * 10.0
	for i in 10:
		var r := Rect2(x + i * ICON, y, ICON - 2, ICON - 2)
		draw_texture_rect(t, r, false, Color(0, 0, 0, 0.45))
		var part := clampf(n - i, 0.0, 1.0)
		if part > 0.0:
			var ts := t.get_size()
			draw_texture_rect_region(t, Rect2(r.position, Vector2(r.size.x * part, r.size.y)), Rect2(Vector2.ZERO, Vector2(ts.x * part, ts.y)))

func _draw() -> void:
	var s = world.surv
	var hb: Control = world.ui._hb
	var vs := get_viewport_rect().size
	var w := 20.0 * ICON + 14.0
	var x0 := (vs.x - w) / 2.0; var y0 := hb.position.y - 2.0 * ICON - 22.0
	_row(x0, y0, "_hp", s.hp / s.max_hp())
	_row(x0 + w - 10.0 * ICON, y0, "_hun", s.hun / 100.0)
	_row(x0 + w - 10.0 * ICON, y0 + ICON, "_thr", s.thr / 100.0)
	# Ausdauer: gelbe Leiste unter den Herzen
	var sr := Rect2(x0, y0 + ICON + 4.0, 6.0 * ICON, 6.0)
	draw_style_box(_flat(Color(0, 0, 0, 0.45)), sr)
	draw_style_box(_flat(Color(0.98, 0.86, 0.36)), Rect2(sr.position, Vector2(sr.size.x * clampf(s.sta / 100.0, 0, 1), sr.size.y)))
	# Erfahrung: lange Leiste über die ganze Breite, Stufe als Zahl darüber in der Mitte
	var sk = world.get("skills")
	if sk:
		var need: float = float(sk.need(sk.level + 1)); var prev: float = float(sk.need(sk.level)) if sk.level > 0 else 0.0
		var fx := clampf((float(sk.xp) - prev) / maxf(need - prev, 1.0), 0.0, 1.0)
		var xr := Rect2(x0, y0 + 2.0 * ICON + 6.0, w, 7.0)
		draw_style_box(_flat(Color(0, 0, 0, 0.5)), xr)
		if fx > 0.0: draw_style_box(_flat(Color(0.55, 0.85, 0.35)), Rect2(xr.position, Vector2(xr.size.x * fx, xr.size.y)))
		var fnt := UT.font_bold(); var t := str(sk.level)
		var tw := fnt.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string_outline(fnt, Vector2(x0 + w * 0.5 - tw / 2.0 - 10.0, xr.position.y - 2.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color(0, 0, 0, 0.8))
		draw_string(fnt, Vector2(x0 + w * 0.5 - tw / 2.0 - 10.0, xr.position.y - 2.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.7, 0.95, 0.5))
	# Kompassband oben rechts (links neben ☰): Himmelsrichtungen laufen mit der Blickrichtung
	var ins: Vector4 = world.safe_ins()
	var tc = world.touch
	var cr := Rect2(vs.x - ins.z - (80.0 if tc and tc.on else 14.0) - 260.0, 10.0 + ins.y, 260.0, 24.0)   # Touch: Platz für ☰
	var csb := StyleBoxFlat.new(); csb.bg_color = Color(0, 0, 0, 0.35); csb.set_corner_radius_all(12); draw_style_box(csb, cr)
	var yaw: float = world.player.yaw
	var f2 := UT.font_bold()
	for d in [["N", 0.0], ["NO", 45.0], ["O", 90.0], ["SO", 135.0], ["S", 180.0], ["SW", 225.0], ["W", 270.0], ["NW", 315.0]]:
		var ang := wrapf(deg_to_rad(float(d[1])) + yaw, -PI, PI)   # Blick nach Norden = yaw 0
		if absf(ang) > 1.2: continue
		var px := cr.get_center().x + ang / 1.2 * (cr.size.x * 0.5 - 14.0)
		var tw2 := f2.get_string_size(String(d[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(f2, Vector2(px - tw2 / 2.0, cr.position.y + 17.0), tr(String(d[0])), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UT.GOLD if d[0] == "N" else Color(1, 1, 1, 0.85))
	var qt: Vector3 = world.quests.target() if world.quests else Vector3.INF   # Auftragsziel im Kompass (Web 📜)
	if qt != Vector3.INF:
		var qd: Vector3 = qt - world.player.global_position
		var qa := clampf(wrapf(atan2(qd.x, -qd.z) + yaw, -PI, PI), -1.2, 1.2)
		draw_texture_rect(UT.icon("_scroll"), Rect2(cr.get_center().x + qa / 1.2 * (cr.size.x * 0.5 - 14.0) - 11.0, cr.end.y + 2.0, 22, 22), false)
	for bm in (world.begegnung.marks() if world.begegnung else []):   # Reisender, fahrender Händler
		var bd: Vector3 = bm[0] - world.player.global_position
		var ba := clampf(wrapf(atan2(bd.x, -bd.z) + yaw, -PI, PI), -1.2, 1.2)
		draw_texture_rect(UT.icon(bm[1]), Rect2(cr.get_center().x + ba / 1.2 * (cr.size.x * 0.5 - 14.0) - 11.0, cr.end.y + 2.0, 22, 22), false, bm[2])
	# Minikarte: Nordmarke oben am Ring, Spielerpfeil in Akzentfarbe (Karte ist genordet)
	yaw = world.player.yaw
	var mc := mini.position + mini.size / 2.0
	var fnt2 := UT.font_bold()
	var nw := fnt2.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_circle(mc + Vector2(0, -mini.size.y / 2.0 + 2), 11.0, Color(0.06, 0.08, 0.12, 0.92))
	draw_string(fnt2, mc + Vector2(-nw / 2.0, -mini.size.y / 2.0 + 7), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UT.GOLD)
	for m in world.map.wp if world.map else []:   # eigene Markierungen
		var md := Vector2(m[0] - world.player.global_position.x, m[1] - world.player.global_position.z) * (mini.size.x * 0.5 / 60.0)
		if md.length() < 44.0: draw_texture_rect(UT.icon(world.map.MARKEN[int(m[2]) % 8]), Rect2(mc + md - Vector2(9, 9), Vector2(18, 18)), false)
	var fw := Vector2(-sin(yaw), -cos(yaw))
	var tri := PackedVector2Array([mc + fw * 10, mc + fw.rotated(2.5) * 8, mc + fw.rotated(-2.5) * 8])
	draw_colored_polygon(tri, UT.GOLD)
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.02, 0.04, 0.07), 1.5, true)

var _fb := {}
func _flat(c: Color) -> StyleBoxFlat:
	if not _fb.has(c):
		var b := StyleBoxFlat.new(); b.bg_color = c; b.set_corner_radius_all(4); _fb[c] = b
	return _fb[c]
