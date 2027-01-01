extends Control
## Karte (M): Gelände von oben, Spieler, Siedlung, Dörfer, Festungen, Banditenlager.
## Bedienung wie HTML: ziehen = verschieben, zwei Finger / Mausrad / + − = zoomen, antippen = Markierung setzen oder löschen, ✕ schließt.

var world
var tex: ImageTexture
const UT := preload("res://scripts/ui_theme.gd")
const N := 256
const ZMAX := 6.0
const MARKEN := ["_target", "_crown", "_settle", "_swords", "wheat", "pick", "_thr", "_skull"]   # wie HTML 📍 ⭐ 🏠 ⚠ 🌾 ⛏ 💧 🐺
var wp := []                 # Markierungen [x, z, Zeichen]
var zoom := 1.0
var mitte := Vector2.ZERO    # Welt x/z in der Kartenmitte
var marke := 0
var feld: Control            # beschnittener Kartenausschnitt
var knopf := {}              # Name → Rect2
var _finger := {}            # Zeiger → [Ort, Start]
var _zog := false
var _maus_alt := Input.MOUSE_MODE_VISIBLE
var grund: TextureRect       # Gelände; Höhenlinien im Shader, damit sie bei jedem Zoom scharf sind
const SH := """shader_type canvas_item;
uniform sampler2D hoehe : filter_linear, repeat_disable;
uniform float wasser;
float hf(vec2 u) {   // weich zwischen den Messpunkten
	vec2 n = vec2(textureSize(hoehe, 0)); vec2 p = u * n - 0.5; vec2 f = fract(p); vec2 i = floor(p);
	vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f)); vec2 w1 = 1.0 + f * f * (-2.5 + 1.5 * f); vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f)); vec2 w3 = f * f * (-0.5 + 0.5 * f);
	vec2 w = w1 + w2; vec2 a = (i - 0.5) / n; vec2 b = (i + 0.5 + w2 / w) / n; vec2 c = (i + 2.5) / n;
	return (texture(hoehe, vec2(b.x, a.y)).r * w.x * w0.y + texture(hoehe, vec2(a.x, b.y)).r * w0.x * w.y + texture(hoehe, b).r * w.x * w.y + texture(hoehe, vec2(c.x, b.y)).r * w3.x * w.y + texture(hoehe, vec2(b.x, c.y)).r * w.x * w3.y)
		/ (w.x * w0.y + w0.x * w.y + w.x * w.y + w3.x * w.y + w.x * w3.y);
}
void fragment() {
	float h = hf(UV); float k = (h + 0.63) / 2.5;   // versetzt: ebene Flächen liegen sonst genau auf einer Linie und werden grau
	 vec3 c = texture(TEXTURE, UV).rgb;
	float l = abs(fract(k - 0.5) - 0.5) / max(fwidth(k), 0.0001);
	if (h > wasser + 0.4) c *= 1.0 - 0.3 * (1.0 - smoothstep(0.3, 1.2, l)) * (1.0 - smoothstep(0.35, 0.7, fwidth(k)));
	float u = abs(h - wasser) / max(fwidth(h), 0.0001);
	c *= 1.0 - 0.5 * (1.0 - smoothstep(0.9, 2.0, u));
	COLOR = vec4(c, 1.0);
}"""

func setup(w) -> void:
	world = w
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	feld = Control.new(); feld.clip_contents = true; feld.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(feld); feld.draw.connect(_feld)
	grund = TextureRect.new(); grund.mouse_filter = Control.MOUSE_FILTER_IGNORE; grund.show_behind_parent = true; grund.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; feld.add_child(grund)

func _make_tex() -> void:
	# Kartografischer Stil: Pergament, Höhenlinien, getöntes Wasser
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	var S: float = world.SIZE
	var farbe := Image.create(N, N, false, Image.FORMAT_RGB8)   # ohne Linien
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
				c = Color(0.5, 0.64, 0.66).darkened(clampf((world.WATER_H - hy) * 0.05, 0.0, 0.3)); farbe.set_pixel(x, y, c)
			else:
				c = paper.lerp(Color(0.7, 0.74, 0.5), clampf(1.0 - (hy - world.WATER_H) / 10.0, 0.0, 0.55))
				c = c.lerp(Color(0.66, 0.56, 0.42), clampf((hy - 9.0) / 14.0, 0.0, 0.8))
				if Biome.an:
					var w := Biome.anteile((x + 0.5) / N * S - S * 0.5, (y + 0.5) / N * S - S * 0.5)
					c = c.lerp(Color(0.93, 0.94, 0.95), w[1] * 0.8).lerp(Color(0.90, 0.72, 0.42), w[2] * 0.75).lerp(Color(0.42, 0.56, 0.32), w[3] * 0.7)
				var hx: float = hs[y * N + mini(x + 1, N - 1)]; var hz: float = hs[mini(y + 1, N - 1) * N + x]
				c = c.lightened(clampf((hy - hx + hy - hz) * 0.06, -0.12, 0.12))
				farbe.set_pixel(x, y, c)
				if floori(hy / 2.5) != floori(hx / 2.5) or floori(hy / 2.5) != floori(hz / 2.5): c = c.darkened(0.22)
				if hy < world.WATER_H + 0.5: c = c.darkened(0.35)   # Küstenlinie
			var n := float(hash(x * 7919 + y * 104729) % 1000) / 1000.0
			c = c.darkened(n * 0.05)
			img.set_pixel(x, y, c)
	tex = ImageTexture.create_from_image(img)
	var hb := Image.create_from_data(N, N, false, Image.FORMAT_RF, hs.to_byte_array()); hb.convert(Image.FORMAT_RH)
	var sh := Shader.new(); sh.code = SH; var m := ShaderMaterial.new(); m.shader = sh; grund.material = m; grund.texture = ImageTexture.create_from_image(farbe)
	m.set_shader_parameter("hoehe", ImageTexture.create_from_image(hb)); m.set_shader_parameter("wasser", world.WATER_H)

func toggle() -> void:
	visible = not visible
	_finger.clear(); _zog = false
	if visible:
		if tex == null: _make_tex()
		mitte = Vector2(world.player.global_position.x, world.player.global_position.z)
		_maus_alt = Input.mouse_mode; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if world.touch: world.touch.loslassen()
	elif not world.ui.open and world.title.mode == "": Input.mouse_mode = _maus_alt
	queue_redraw()

func _process(_dt: float) -> void:
	if visible and (world.ui.open or world.title.mode != "" or world.player_dead): toggle()   # anderes Fenster geht vor
	if visible: queue_redraw(); feld.queue_redraw()

func _klemmen() -> void:
	var hh: float = world.SIZE * 0.5 * (1.0 - 1.0 / zoom)
	mitte = mitte.clamp(Vector2(-hh, -hh), Vector2(hh, hh))

func zoomen(f: float, um := Vector2.INF) -> void:   # um = Punkt im Ausschnitt, der unter dem Finger bleibt
	var d: Vector2 = (um if um != Vector2.INF else feld.size * 0.5) - feld.size * 0.5
	var alt: float = world.SIZE / (feld.size.x * zoom); zoom = clampf(zoom * f, 1.0, ZMAX)
	mitte += d * (alt - world.SIZE / (feld.size.x * zoom)); _klemmen()

func _tippen(q: Vector2) -> void:   # q im Ausschnitt
	var m: float = world.SIZE / (feld.size.x * zoom); var o := mitte + (q - feld.size * 0.5) * m
	var i := -1; var bd := 24.0 * m
	for j in wp.size():
		var d := Vector2(wp[j][0], wp[j][1]).distance_to(o)
		if d < bd: bd = d; i = j
	if i >= 0: wp.remove_at(i); world.toast(tr("Markierung entfernt"))
	else:
		if wp.size() >= 20: wp.pop_front()
		wp.append([snappedf(o.x, 0.1), snappedf(o.y, 0.1), marke]); world.toast(tr("Markierung gesetzt"))
	world.sound.ui("ok", 0.0)

func _druck(k: String) -> void:
	match k:
		"zu": toggle()
		"plus": zoomen(1.4)
		"minus": zoomen(1.0 / 1.4)
		"ich": mitte = Vector2(world.player.global_position.x, world.player.global_position.z); _klemmen()
		_: marke = int(k)

func _input(e: InputEvent) -> void:
	if not visible or world.title.mode != "": return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE: toggle(); get_viewport().set_input_as_handled(); return
	var id := -1; var ort := Vector2.ZERO; var art := 0   # 1 = drücken, 2 = loslassen, 3 = ziehen
	if e is InputEventScreenTouch: id = e.index; ort = e.position; art = 1 if e.pressed else 2
	elif e is InputEventScreenDrag: id = e.index; ort = e.position; art = 3
	elif e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION: get_viewport().set_input_as_handled(); return   # Doppel eines Fingers
	elif e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if e.pressed: zoomen(1.2 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2, e.position - feld.position)
		get_viewport().set_input_as_handled(); return
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT: id = 99; ort = e.position; art = 1 if e.pressed else 2
	elif e is InputEventMouseMotion: id = 99; ort = e.position; art = 3
	else: return
	get_viewport().set_input_as_handled()
	if art == 1:
		for k in knopf:
			if (knopf[k] as Rect2).has_point(ort): _druck(k); return
		if Rect2(feld.position, feld.size).has_point(ort):
			if _finger.is_empty(): _zog = false
			_finger[id] = [ort, ort]
	elif not _finger.has(id): return
	elif art == 2:
		var allein := _finger.size() == 1; _finger.erase(id)
		if allein and not _zog and not (e is InputEventScreenTouch and e.canceled): _tippen(ort - feld.position)
	elif _finger.size() == 1:
		var f: Array = _finger[id]
		if not _zog and ort.distance_to(f[1]) < 8.0: return
		_zog = true; mitte -= (ort - f[0]) * (world.SIZE / (feld.size.x * zoom)); f[0] = ort; _klemmen()
	else:
		_zog = true; var paar: Array = _finger.values().slice(0, 2)
		var a: float = (paar[0][0] as Vector2).distance_to(paar[1][0]); _finger[id][0] = ort
		var b: float = (paar[0][0] as Vector2).distance_to(paar[1][0])
		if a > 1.0: zoomen(b / a, ((paar[0][0] as Vector2) + paar[1][0]) * 0.5 - feld.position)

func _w2m(p: Vector3, r: Rect2) -> Vector2:
	var S: float = world.SIZE
	return r.position + Vector2((p.x + S * 0.5) / S, (p.z + S * 0.5) / S) * r.size

const LEG := [["_settle", "Deine Siedlung"], ["_person", "Dorf"], ["_realm", "Festung"], ["_swords", "Banditenlager"], ["_swords", "Heer auf dem Marsch"], ["_lock", "Höhle"], ["_story", "Ruine"], ["_goal", "Geschichte"]]

func _icon_mark(p: Vector2, ic: String, ring: Color, rad := 13.0, z: Control = self) -> void:
	z.draw_circle(p + Vector2(0, 2), rad + 1.0, Color(0, 0, 0, 0.35))
	z.draw_circle(p, rad, Color(0.13, 0.09, 0.06, 0.95))
	z.draw_arc(p, rad, 0, TAU, 28, ring, 2.0, true)
	var t: Texture2D = UT.icon(ic)
	if t: z.draw_texture_rect(t, Rect2(p - Vector2(rad, rad) * 0.72, Vector2(rad, rad) * 1.44), false)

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
	feld.position = r.position; feld.size = r.size; _klemmen()
	draw_rect(r.grow(4), Color(0.3, 0.22, 0.13))
	# Knöpfe: rechts oben ✕, daneben die Zeichen zum Markieren; Zoom am Kartenrand
	knopf.clear(); var kx := o.x + tot.x - 40.0
	knopf["zu"] = Rect2(kx, o.y - 4.0, 44, 44); kx -= 14.0
	var kb: float = clampf((kx - o.x - (ft.get_string_size(tr("Karte des Tals"), HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 12.0 if legw > 0.0 else 0.0)) / 8.0, 28.0, 44.0)
	for m in 8: knopf[str(m)] = Rect2(kx - (8 - m) * kb, o.y - 4.0 + (44.0 - kb) * 0.5, kb, kb)
	for n in knopf:
		if not (n == "zu" or n.is_valid_int()): continue
		var kr: Rect2 = knopf[n]; var an: bool = n == str(marke)
		draw_circle(kr.get_center(), kr.size.x * 0.46, Color(0.36, 0.29, 0.14, 0.95) if an else Color(0.1, 0.12, 0.15, 0.85))
		draw_arc(kr.get_center(), kr.size.x * 0.46, 0, TAU, 36, UT.GOLD if an else UT.GOLD_DIM, 2.5 if an else 1.0, true)
		if n == "zu":
			var kc := kr.get_center()
			for v in [Vector2(9, 9), Vector2(9, -9)]: draw_line(kc - v, kc + v, UT.TEXT, 3.0, true)
			continue
		var kt: Texture2D = UT.icon(MARKEN[int(n)])
		if kt: draw_texture_rect(kt, kr.grow(-kr.size.x * 0.22), false)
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
		draw_string(fb, Vector2(lp.x, r.end.y - 4), tr("Tippen: Markierung  ·  zwei Finger: Zoom") if world.touch and world.touch.on else tr("Klick: Markierung  ·  Mausrad: Zoom  ·  M: zu"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UT.TEXT_DIM)

func _feld() -> void:   # Kartenausschnitt; r = ganze Welt in Ausschnitt-Koordinaten
	if tex == null: return
	var fbo: Font = UT.font_bold(); var sicht := Rect2(Vector2.ZERO, feld.size)
	var g0 := feld.size * zoom; var r := Rect2(feld.size * 0.5 - (mitte / world.SIZE + Vector2(0.5, 0.5)) * g0, g0)
	grund.position = r.position; grund.size = r.size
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
			feld.draw_polyline(pl, Color(0.42, 0.3, 0.18, 0.85), 3.0, true)
			feld.draw_polyline(pl, Color(0.86, 0.76, 0.56, 0.9), 1.2, true)
	var mark := func(p: Vector3, ic: String, ring: Color, txt: String, rad := 12.0):
		var m := _w2m(p, r)
		_icon_mark(m, ic, ring, rad, feld); lab.call(m, txt)
	mark.call(world.HUT_POS, "_settle", UT.GOLD_DIM, "Starthütte" if world.hut else "Start", 10.0)
	if world.build.find_any(2): mark.call(world.settlers.base(), "_settle", UT.GOLD, "Deine Siedlung", 14.0)
	for pl in world.realm.places:
		var col: Color = Color(0.35, 0.6, 1.0) if pl["own"] else (world.realm.realm_col(pl).lightened(0.25) if int(pl.get("realm", -1)) >= 0 else (UT.GREEN if pl["t"] == "v" else UT.RED))
		if int(pl.get("realm", -1)) >= 0 and not pl["own"]:   # Reichsgebiet als Farbkreis
			feld.draw_circle(_w2m(pl["pos"], r), 48.0 / world.SIZE * r.size.x, Color(col, 0.16))
		mark.call(pl["pos"], "_person" if pl["t"] == "v" else "_realm", col, pl["nm"], [11.0, 14.0, 18.0][clampi(int(pl["stage"]), 0, 2)] if pl.has("mx") else 13.0)   # Weiler, Dorf, Stadt
	for c in world.realm.camps:   # Feldzüge: Heer mit Marschlinie zum Ziel
		var hc: Color = world.realm.realms[int(c["k"])]["col"]
		var a0 := _w2m(c["p"], r); var a1 := _w2m(world.realm.places[int(c["ti"])]["pos"], r)
		feld.draw_dashed_line(a0, a1, Color(hc.lightened(0.3), 0.8), 2.0, 6.0)
		mark.call(c["p"], "_swords", hc.lightened(0.25), tr("Heer von %s") % tr(String(world.realm.realms[int(c["k"])]["nm"])), 11.0)
	if not world.realm.pcamp.is_empty():   # dein Feldzug
		var pc: Dictionary = world.realm.pcamp
		feld.draw_dashed_line(_w2m(pc["p"], r), _w2m(world.realm.places[int(pc["ti"])]["pos"], r), Color(world.realm.my_col().lightened(0.3), 0.9), 2.5, 7.0)
		mark.call(pc["p"], "_swords", world.realm.my_col().lightened(0.3), tr("Dein Heer"), 12.0)
	var fz: Dictionary = world.laufbahn.feldzug.zug
	if not fz.is_empty() and int(fz["st"]) != world.laufbahn.feldzug.WEHR:   # Legion, mit der du ziehst
		feld.draw_dashed_line(_w2m(fz["p"], r), _w2m(world.realm.places[int(fz["ti"])]["pos"], r), Color(world.realm.my_col().lightened(0.3), 0.9), 2.5, 7.0)
		mark.call(fz["p"], "_swords", world.realm.my_col().lightened(0.3), tr("Dein Heer"), 12.0)
	for c in world.creatures.camps:
		if not c["cleared"]: mark.call(c["pos"], "_swords", UT.RED, "Banditenlager", 11.0)
	for c in world.goblins.camps:
		if c["cl"] < 0: mark.call(c["pos"], "_skull", Color(0.55, 0.75, 0.3), "Goblin-Lager", 11.0)
	for sw in world.settlers.wanderers():
		var m2 := _w2m(sw.position, r); feld.draw_circle(m2, 4.5, Color(0.1, 0.07, 0.05)); feld.draw_circle(m2, 3.0, Color(0.98, 0.95, 0.88))
	for cv in world.caves.caves: mark.call(cv["door"], "_lock", Color(0.6, 0.55, 0.5), "Höhle", 10.0)
	mark.call(world.story.ruin, "_story", Color(0.75, 0.7, 0.6), "Alte Ruine", 11.0)
	if not world.story.bosses.has("jarl"): mark.call(world.story.island, "_swords", UT.RED, "Nordmänner-Insel", 12.0)
	var stp = world.story.target()
	if stp != null and not world.laufbahn.weg.laeuft():
		var sm := _w2m(stp, r); var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
		feld.draw_arc(sm, 16.0 + pulse * 6.0, 0, TAU, 32, Color(0.6, 0.85, 1.0, 1.0 - pulse * 0.7), 2.5, true)
		_icon_mark(sm, "_goal", Color(0.6, 0.85, 1.0), 11.0, feld)
	var qt: Vector3 = world.quests.target()
	if qt != Vector3.INF: mark.call(qt, "_scroll", UT.GOLD, "Auftrag", 12.0)
	if world.events:
		for em in world.events.map_marks(): mark.call(em[0], em[1], em[2], em[3], 11.0)
	if world.defense:
		for q in world.defense.radar_marks:
			var qm := _w2m(q, r); feld.draw_circle(qm, 5.0, Color(0, 0, 0, 0.5)); feld.draw_circle(qm, 3.5, Color(1.0, 0.15, 0.1))
	for m in wp:   # eigene Markierungen
		var wm := _w2m(Vector3(m[0], 0, m[1]), r); _icon_mark(wm, MARKEN[int(m[2]) % 8], Color(1.0, 0.95, 0.8), 13.0, feld); belegt.append(Rect2(wm - Vector2(13, 13), Vector2(26, 26)))
	for e in namen:
		if not sicht.has_point(e[0]): continue
		var m: Vector2 = e[0]; var g := fbo.get_string_size(e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		for v in [Vector2(16, -9), Vector2(-16 - g.x, -9), Vector2(-g.x * 0.5, 13), Vector2(-g.x * 0.5, -31), Vector2(12, 8), Vector2(12, -26), Vector2(-12 - g.x, 8), Vector2(-12 - g.x, -26)]:
			var f := Rect2(m + v, Vector2(g.x, 18))
			if not sicht.grow(-3.0).encloses(f) or belegt.any(func(b): return b.intersects(f)): continue
			belegt.append(f); var gl := f.position + Vector2(0, 14)
			feld.draw_string_outline(fbo, gl, e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0.95, 0.9, 0.78, 0.9))
			feld.draw_string(fbo, gl, e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.22, 0.14, 0.08))
			break
	# Spieler als Pfeil
	var pp := _w2m(world.player.global_position, r)
	var fwd := Vector2(-sin(world.player.yaw), -cos(world.player.yaw))
	var sv := Vector2(-fwd.y, fwd.x)
	var arrow := PackedVector2Array([pp + fwd * 15, pp - fwd * 8 + sv * 9, pp - fwd * 3, pp - fwd * 8 - sv * 9])
	var shadow := PackedVector2Array()
	for q in arrow: shadow.append(q + Vector2(0, 2))
	feld.draw_colored_polygon(shadow, Color(0, 0, 0, 0.4))
	feld.draw_colored_polygon(arrow, Color(0.85, 0.15, 0.1))
	feld.draw_polyline(arrow + PackedVector2Array([arrow[0]]), Color(1, 0.95, 0.85), 1.5, true)
	# Kompassrose
	var cp := Vector2(feld.size.x - 46, 46)
	feld.draw_circle(cp, 26, Color(0.87, 0.8, 0.64, 0.7)); feld.draw_arc(cp, 26, 0, TAU, 32, Color(0.35, 0.25, 0.15), 1.5, true)
	for k in 4:
		var d := Vector2.UP.rotated(k * PI / 2.0)
		feld.draw_colored_polygon(PackedVector2Array([cp + d * 22, cp + d.rotated(PI / 2) * 5, cp - d * 2, cp + d.rotated(-PI / 2) * 5]), Color(0.55, 0.15, 0.1) if k == 0 else Color(0.3, 0.22, 0.14))
	feld.draw_string(fbo, cp + Vector2(-5, -29), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.35, 0.12, 0.08))
	feld.draw_rect(sicht.grow(-1), Color(0.2, 0.14, 0.08), false, 2.0)
	for i in 3:   # Zoom und „zu mir“
		var q := Vector2(feld.size.x - 30.0, feld.size.y - 128.0 + i * 49.0); knopf[["plus", "minus", "ich"][i]] = Rect2(feld.position + q - Vector2(24, 24), Vector2(48, 48))
		feld.draw_circle(q, 21.0, Color(0.1, 0.12, 0.15, 0.85)); feld.draw_arc(q, 21.0, 0, TAU, 40, UT.GOLD_DIM, 2.0, true)
		if i < 2: feld.draw_line(q - Vector2(9, 0), q + Vector2(9, 0), UT.TEXT, 3.0)
		if i == 0: feld.draw_line(q - Vector2(0, 9), q + Vector2(0, 9), UT.TEXT, 3.0)
		if i == 2: feld.draw_arc(q, 9.0, 0, TAU, 28, UT.TEXT, 2.5, true); feld.draw_circle(q, 3.0, UT.TEXT)
