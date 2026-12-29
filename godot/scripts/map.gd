extends Control
## Karte (M): Gelände von oben, Spieler, Siedlung, Dörfer, Festungen, Banditenlager.

var world
var tex: ImageTexture
const UT := preload("res://scripts/ui_theme.gd")
const N := 256

func setup(w) -> void:
	world = w
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func _make_tex() -> void:
	# Kartografischer Stil: Pergament, Höhenlinien, getöntes Wasser
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	var S: float = world.SIZE
	var hs := PackedFloat32Array(); hs.resize(N * N)
	for y in N:
		for x in N:
			hs[y * N + x] = world.h((x + 0.5) / N * S - S * 0.5, (y + 0.5) / N * S - S * 0.5)
	var paper := Color(0.87, 0.8, 0.64)
	for y in N:
		for x in N:
			var hy: float = hs[y * N + x]
			var c: Color
			if hy < world.WATER_H:
				c = Color(0.5, 0.64, 0.66).darkened(clampf((world.WATER_H - hy) * 0.05, 0.0, 0.3))
			else:
				c = paper.lerp(Color(0.7, 0.74, 0.5), clampf(1.0 - (hy - world.WATER_H) / 10.0, 0.0, 0.55))
				c = c.lerp(Color(0.66, 0.56, 0.42), clampf((hy - 9.0) / 14.0, 0.0, 0.8))
				if Biome.an:
					var w := Biome.anteile((x + 0.5) / N * S - S * 0.5, (y + 0.5) / N * S - S * 0.5)
					c = c.lerp(Color(0.93, 0.94, 0.95), w[1] * 0.8).lerp(Color(0.90, 0.72, 0.42), w[2] * 0.75).lerp(Color(0.42, 0.56, 0.32), w[3] * 0.7)
				var hx: float = hs[y * N + mini(x + 1, N - 1)]; var hz: float = hs[mini(y + 1, N - 1) * N + x]
				c = c.lightened(clampf((hy - hx + hy - hz) * 0.06, -0.12, 0.12))
				if floori(hy / 2.5) != floori(hx / 2.5) or floori(hy / 2.5) != floori(hz / 2.5): c = c.darkened(0.22)
				if hy < world.WATER_H + 0.5: c = c.darkened(0.35)   # Küstenlinie
			var n := float(hash(x * 7919 + y * 104729) % 1000) / 1000.0
			c = c.darkened(n * 0.05)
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

const LEG := [["_settle", "Deine Siedlung"], ["_person", "Dorf"], ["_realm", "Festung"], ["_swords", "Banditenlager"], ["_swords", "Heer auf dem Marsch"], ["_lock", "Höhle"], ["_story", "Ruine"], ["_goal", "Geschichte"]]

func _icon_mark(p: Vector2, ic: String, ring: Color, rad := 13.0) -> void:
	draw_circle(p + Vector2(0, 2), rad + 1.0, Color(0, 0, 0, 0.35))
	draw_circle(p, rad, Color(0.13, 0.09, 0.06, 0.95))
	draw_arc(p, rad, 0, TAU, 28, ring, 2.0, true)
	var t: Texture2D = UT.icon(ic)
	if t: draw_texture_rect(t, Rect2(p - Vector2(rad, rad) * 0.72, Vector2(rad, rad) * 1.44), false)

func _draw() -> void:
	if tex == null: return
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.015, 0.01, 0.6))
	var legw: float = 230.0 if vs.x > 700.0 else 0.0
	var side: float = minf(vs.y * 0.84, vs.x - legw - 90.0)
	var tot := Vector2(side + legw + 40.0, side + 70.0)
	var o := (vs - tot) * 0.5
	draw_style_box(UT.panel(), Rect2(o - Vector2(22, 22), tot + Vector2(44, 44)))
	var ft: Font = UT.font_title(); var fb: Font = UT.font_body(); var fbo: Font = UT.font_bold()
	draw_string(ft, o + Vector2(0, 26), tr("Karte des Tals"), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UT.GOLD)
	var r := Rect2(o + Vector2(0, 48), Vector2(side, side))
	draw_rect(r.grow(4), Color(0.3, 0.22, 0.13))
	draw_texture_rect(tex, r, false)
	draw_rect(r.grow(1), Color(0.2, 0.14, 0.08), false, 2.0)
	# Kompassrose
	var cp := r.position + Vector2(side - 46, 46)
	draw_circle(cp, 26, Color(0.87, 0.8, 0.64, 0.7)); draw_arc(cp, 26, 0, TAU, 32, Color(0.35, 0.25, 0.15), 1.5, true)
	for k in 4:
		var d := Vector2.UP.rotated(k * PI / 2.0)
		draw_colored_polygon(PackedVector2Array([cp + d * 22, cp + d.rotated(PI / 2) * 5, cp - d * 2, cp + d.rotated(-PI / 2) * 5]), Color(0.55, 0.15, 0.1) if k == 0 else Color(0.3, 0.22, 0.14))
	draw_string(fbo, cp + Vector2(-5, -29), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.35, 0.12, 0.08))
	# Namen erst am Schluss: rechts, links, unter oder über dem Zeichen – wo Platz ist, nie über die Karte hinaus und nie übereinander
	var namen := []; var belegt := []
	var lab := func(m: Vector2, txt: String):
		belegt.append(Rect2(m - Vector2(12, 12), Vector2(24, 24)))
		if txt != "": namen.append([m, tr(txt)])
	# Straßen als gestrichelte Pergament-Wege
	if world.roads:
		for e in world.roads.edges:
			var pl := PackedVector2Array()
			for q in e[2]: pl.append(_w2m(q, r))
			draw_polyline(pl, Color(0.42, 0.3, 0.18, 0.85), 3.0, true)
			draw_polyline(pl, Color(0.86, 0.76, 0.56, 0.9), 1.2, true)
	var mark := func(p: Vector3, ic: String, ring: Color, txt: String, rad := 12.0):
		var m := _w2m(p, r)
		_icon_mark(m, ic, ring, rad); lab.call(m, txt)
	mark.call(world.HUT_POS, "_settle", UT.GOLD_DIM, "Starthütte" if world.hut else "Start", 10.0)
	if world.build.find_any(2): mark.call(world.settlers.base(), "_settle", UT.GOLD, "Deine Siedlung", 14.0)
	for pl in world.realm.places:
		var col: Color = Color(0.35, 0.6, 1.0) if pl["own"] else (world.realm.realm_col(pl).lightened(0.25) if int(pl.get("realm", -1)) >= 0 else (UT.GREEN if pl["t"] == "v" else UT.RED))
		if int(pl.get("realm", -1)) >= 0 and not pl["own"]:   # Reichsgebiet als Farbkreis
			draw_circle(_w2m(pl["pos"], r), 48.0 / world.SIZE * r.size.x, Color(col, 0.16))
		mark.call(pl["pos"], "_person" if pl["t"] == "v" else "_realm", col, pl["nm"], [11.0, 14.0, 18.0][clampi(int(pl["stage"]), 0, 2)] if pl.has("mx") else 13.0)   # Weiler, Dorf, Stadt
	for c in world.realm.camps:   # Feldzüge: Heer mit Marschlinie zum Ziel
		var hc: Color = world.realm.realms[int(c["k"])]["col"]
		var a0 := _w2m(c["p"], r); var a1 := _w2m(world.realm.places[int(c["ti"])]["pos"], r)
		draw_dashed_line(a0, a1, Color(hc.lightened(0.3), 0.8), 2.0, 6.0)
		mark.call(c["p"], "_swords", hc.lightened(0.25), tr("Heer von %s") % tr(String(world.realm.realms[int(c["k"])]["nm"])), 11.0)
	if not world.realm.pcamp.is_empty():   # dein Feldzug
		var pc: Dictionary = world.realm.pcamp
		draw_dashed_line(_w2m(pc["p"], r), _w2m(world.realm.places[int(pc["ti"])]["pos"], r), Color(world.realm.my_col().lightened(0.3), 0.9), 2.5, 7.0)
		mark.call(pc["p"], "_swords", world.realm.my_col().lightened(0.3), tr("Dein Heer"), 12.0)
	var fz: Dictionary = world.laufbahn.feldzug.zug
	if not fz.is_empty() and int(fz["st"]) != world.laufbahn.feldzug.WEHR:   # Legion, mit der du ziehst
		draw_dashed_line(_w2m(fz["p"], r), _w2m(world.realm.places[int(fz["ti"])]["pos"], r), Color(world.realm.my_col().lightened(0.3), 0.9), 2.5, 7.0)
		mark.call(fz["p"], "_swords", world.realm.my_col().lightened(0.3), tr("Dein Heer"), 12.0)
	for c in world.creatures.camps:
		if not c["cleared"]: mark.call(c["pos"], "_swords", UT.RED, "Banditenlager", 11.0)
	for c in world.goblins.camps:
		if c["cl"] < 0: mark.call(c["pos"], "_skull", Color(0.55, 0.75, 0.3), "Goblin-Lager", 11.0)
	for sw in world.settlers.wanderers():
		var m2 := _w2m(sw.position, r); draw_circle(m2, 4.5, Color(0.1, 0.07, 0.05)); draw_circle(m2, 3.0, Color(0.98, 0.95, 0.88))
	for cv in world.caves.caves: mark.call(cv["door"], "_lock", Color(0.6, 0.55, 0.5), "Höhle", 10.0)
	mark.call(world.story.ruin, "_story", Color(0.75, 0.7, 0.6), "Alte Ruine", 11.0)
	if not world.story.bosses.has("jarl"): mark.call(world.story.island, "_swords", UT.RED, "Nordmänner-Insel", 12.0)
	var stp = world.story.target()
	if stp != null and not world.laufbahn.weg.laeuft():
		var sm := _w2m(stp, r); var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
		draw_arc(sm, 16.0 + pulse * 6.0, 0, TAU, 32, Color(0.6, 0.85, 1.0, 1.0 - pulse * 0.7), 2.5, true)
		_icon_mark(sm, "_goal", Color(0.6, 0.85, 1.0), 11.0)
	var qt: Vector3 = world.quests.target()
	if qt != Vector3.INF: mark.call(qt, "_scroll", UT.GOLD, "Auftrag", 12.0)
	if world.events:
		for em in world.events.map_marks(): mark.call(em[0], em[1], em[2], em[3], 11.0)
	if world.defense:
		for q in world.defense.radar_marks:
			var qm := _w2m(q, r); draw_circle(qm, 5.0, Color(0, 0, 0, 0.5)); draw_circle(qm, 3.5, Color(1.0, 0.15, 0.1))
	for e in namen:
		var m: Vector2 = e[0]; var g := fbo.get_string_size(e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		for v in [Vector2(16, -9), Vector2(-16 - g.x, -9), Vector2(-g.x * 0.5, 13), Vector2(-g.x * 0.5, -31), Vector2(12, 8), Vector2(12, -26), Vector2(-12 - g.x, 8), Vector2(-12 - g.x, -26)]:
			var f := Rect2(m + v, Vector2(g.x, 18))
			if not r.grow(-3.0).encloses(f) or belegt.any(func(b): return b.intersects(f)): continue
			belegt.append(f); var gl := f.position + Vector2(0, 14)
			draw_string_outline(fbo, gl, e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0.95, 0.9, 0.78, 0.9))
			draw_string(fbo, gl, e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.22, 0.14, 0.08))
			break
	# Spieler als Pfeil
	var pp := _w2m(world.player.global_position, r)
	var fwd := Vector2(-sin(world.player.yaw), -cos(world.player.yaw))
	var sv := Vector2(-fwd.y, fwd.x)
	var arrow := PackedVector2Array([pp + fwd * 15, pp - fwd * 8 + sv * 9, pp - fwd * 3, pp - fwd * 8 - sv * 9])
	var shadow := PackedVector2Array()
	for q in arrow: shadow.append(q + Vector2(0, 2))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.4))
	draw_colored_polygon(arrow, Color(0.85, 0.15, 0.1))
	draw_polyline(arrow + PackedVector2Array([arrow[0]]), Color(1, 0.95, 0.85), 1.5, true)
	# Legende
	if legw > 0.0:
		var lp := Vector2(r.end.x + 30.0, r.position.y)
		draw_string(ft, lp + Vector2(0, 18), tr("Legende"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UT.GOLD)
		var y := 52.0
		for e in LEG:
			_icon_mark(lp + Vector2(14, y), e[0], UT.GOLD_DIM, 12.0)
			draw_string(fb, lp + Vector2(36, y + 6), tr(e[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UT.TEXT)
			y += 36.0
		draw_colored_polygon(PackedVector2Array([lp + Vector2(14, y - 10), lp + Vector2(6, y + 8), lp + Vector2(14, y + 3), lp + Vector2(22, y + 8)]), Color(0.85, 0.15, 0.1))
		draw_string(fb, lp + Vector2(36, y + 6), tr("Du"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UT.TEXT); y += 30.0
		draw_circle(lp + Vector2(14, y), 3.5, Color(0.98, 0.95, 0.88)); draw_string(fb, lp + Vector2(36, y + 6), tr("Wanderer"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UT.TEXT); y += 30.0
		if world.defense and world.defense.has_radar():
			draw_circle(lp + Vector2(14, y), 3.5, Color(1.0, 0.15, 0.1)); draw_string(fb, lp + Vector2(36, y + 6), tr("Feinde (Radar)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UT.TEXT); y += 30.0
		draw_string(fb, Vector2(lp.x, r.end.y - 4), tr("M schließt die Karte"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UT.TEXT_DIM)
