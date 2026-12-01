extends Control
## Karte (M): Gelände von oben, Spieler, Siedlung, Dörfer, Festungen, Banditenlager.

var world
var tex: ImageTexture
const N := 256

func setup(w) -> void:
	world = w
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func _make_tex() -> void:
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	var S: float = world.SIZE
	for y in N:
		for x in N:
			var wx := (x + 0.5) / N * S - S * 0.5
			var wz := (y + 0.5) / N * S - S * 0.5
			var hy: float = world.h(wx, wz)
			var c: Color
			if hy < world.WATER_H: c = Color(0.25, 0.45, 0.62).darkened(clampf((world.WATER_H - hy) * 0.08, 0.0, 0.4))
			elif hy < world.WATER_H + 0.6: c = Color(0.82, 0.76, 0.56)
			else: c = Color(0.42, 0.56, 0.3).lerp(Color(0.55, 0.5, 0.42), clampf((hy - 4.0) / 14.0, 0.0, 1.0))
			c = c.lightened(clampf((world.h(wx + 2, wz + 2) - hy) * -0.05, -0.15, 0.15))
			img.set_pixel(x, y, c)
	tex = ImageTexture.create_from_image(img)

func toggle() -> void:
	visible = not visible
	if visible and tex == null: _make_tex()
	queue_redraw()

func _process(_dt: float) -> void:
	if visible: queue_redraw()

func _w2m(p: Vector3, r: Rect2) -> Vector2:
	var S: float = world.SIZE
	return r.position + Vector2((p.x + S * 0.5) / S, (p.z + S * 0.5) / S) * r.size

func _draw() -> void:
	if tex == null: return
	var vs := get_viewport_rect().size
	var side: float = minf(vs.x, vs.y) * 0.86
	var r := Rect2((vs - Vector2(side, side)) * 0.5, Vector2(side, side))
	draw_rect(r.grow(10), Color(0.12, 0.08, 0.05, 0.95))
	draw_texture_rect(tex, r, false)
	var f := ThemeDB.fallback_font
	var mark := func(p: Vector3, col: Color, txt: String, rad := 7.0):
		var m := _w2m(p, r)
		draw_circle(m, rad, Color(0, 0, 0, 0.6)); draw_circle(m, rad - 2.0, col)
		if txt != "":
			draw_string_outline(f, m + Vector2(10, 5), tr(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.8))
			draw_string(f, m + Vector2(10, 5), tr(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.96, 0.88))
	mark.call(world.HUT_POS, Color(0.95, 0.8, 0.4), "Starthütte")
	if world.build.find_any(2): mark.call(world.settlers.base(), Color(1.0, 0.55, 0.2), "Deine Siedlung", 9.0)
	for pl in world.realm.places:
		var col := Color(0.3, 0.55, 1.0) if pl["own"] else (Color(0.4, 0.85, 0.4) if pl["t"] == "v" else Color(0.9, 0.2, 0.2))
		mark.call(pl["pos"], col, pl["nm"] + (" (dein)" if pl["own"] else ""), 9.0)
	for c in world.creatures.camps:
		if not c["cleared"]: mark.call(c["pos"], Color(0.5, 0.1, 0.1), "Banditenlager")
	for s in world.settlers.wanderers(): mark.call(s.position, Color(0.9, 0.9, 0.9), "", 5.0)
	for cv in world.caves.caves: mark.call(cv["door"], Color(0.45, 0.4, 0.38), "Höhle")
	mark.call(world.story.ruin, Color(0.75, 0.7, 0.6), "Alte Ruine")
	if not world.story.bosses.has("jarl"): mark.call(world.story.island, Color(0.9, 0.2, 0.2), "Nordmänner-Insel")
	var stp = world.story.target()
	if stp != null: mark.call(stp, Color(0.6, 0.85, 1.0), "Geschichte", 6.0)
	if world.defense:
		for q in world.defense.radar_marks: mark.call(q, Color(1.0, 0.1, 0.1), "", 5.0)
	# Spieler als Pfeil
	var pp := _w2m(world.player.global_position, r)
	var fwd := Vector2(-sin(world.player.yaw), -cos(world.player.yaw))
	var side_v := Vector2(-fwd.y, fwd.x)
	draw_colored_polygon(PackedVector2Array([pp + fwd * 14, pp - fwd * 8 + side_v * 8, pp - fwd * 4, pp - fwd * 8 - side_v * 8]), Color(1, 0.2, 0.2))
	draw_string_outline(f, r.position + Vector2(10, 26), tr("Karte  (M schließt)  ·  weiß = Wanderer") + (tr("  ·  rot = Feinde (Radar)") if world.defense and world.defense.has_radar() else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 4, Color.BLACK)
	draw_string(f, r.position + Vector2(10, 26), tr("Karte  (M schließt)  ·  weiß = Wanderer") + (tr("  ·  rot = Feinde (Radar)") if world.defense and world.defense.has_radar() else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.9, 0.6))
