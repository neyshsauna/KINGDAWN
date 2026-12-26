extends VBoxContainer
## Inventar-Kopf „Ausrüstung“ wie im Original (ivChar/slotTap/ivPV): drehbare Figur mit allem, was du trägst,
## acht Plätze (Kopf, Körper, Haupthand, Nebenhand, Umhang, Füße, Schmuck, Gürtel) und die Werte-Zeile.
## Antippen legt an/ab (Strohhut, Mantel, Schild), schaltet Rüstung bzw. Waffe durch oder erklärt, wie du das Teil bekommst.

const Wear := preload("res://scripts/wear.gd")
const Weapons := preload("res://scripts/weapons.gd")
const SLOTS := ["Kopf", "Körper", "Haupthand", "Nebenhand", "Umhang", "Füße", "Schmuck", "Gürtel"]

var ui
var _grid: GridContainer
var _stats: Label
var _vp: SubViewport
var _box: SubViewportContainer
var _pivot: Node3D
var _fig: Node3D
var _fig_k := ""
var _rot := 0.5
var _drag := false

func setup(u) -> void:
	ui = u
	add_theme_constant_override("separation", 8)
	add_child(ui._section("Ausrüstung", "Tippe auf einen Platz zum An- oder Ablegen."))
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 16); add_child(h)
	# Vorschau: eigene kleine 3D-Welt, durchsichtig, Figur dreht sich mit dem Finger/der Maus
	var fr := PanelContainer.new(); fr.add_theme_stylebox_override("panel", ui.UT.slot()); h.add_child(fr)
	_box = SubViewportContainer.new(); _box.stretch = true; _box.custom_minimum_size = Vector2(230, 300); fr.add_child(_box)
	_vp = SubViewport.new(); _vp.own_world_3d = true; _vp.transparent_bg = true; _vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE; _box.add_child(_vp)
	var env := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.78, 0.74, 0.7); e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.environment = e; _vp.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, -30, 0); sun.light_energy = 1.25; _vp.add_child(sun)
	var rim := DirectionalLight3D.new(); rim.rotation_degrees = Vector3(-15, 150, 0); rim.light_energy = 0.45; _vp.add_child(rim)
	var cam := Camera3D.new(); cam.fov = 30.0; cam.position = Vector3(0, 1.0, 4.3); _vp.add_child(cam); cam.look_at(Vector3(0, 0.82, 0))
	_pivot = Node3D.new(); _vp.add_child(_pivot)
	var hint: Label = ui.lbl("↔ drehen", 13, ui.UT.TEXT_DIM); hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.offset_top = -22; hint.mouse_filter = Control.MOUSE_FILTER_IGNORE; _box.add_child(hint)
	_box.gui_input.connect(_turn)
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 8); h.add_child(v)
	_grid = GridContainer.new(); _grid.columns = 2; _grid.add_theme_constant_override("h_separation", 8); _grid.add_theme_constant_override("v_separation", 8); v.add_child(_grid)
	_stats = ui.lbl("", 16, ui.UT.TEXT); _stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(_stats)

func _turn(ev: InputEvent) -> void:
	if ev is InputEventMouseButton: _drag = ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT
	elif ev is InputEventScreenTouch: _drag = ev.pressed
	elif (ev is InputEventMouseMotion and _drag) or ev is InputEventScreenDrag:
		_rot += ev.relative.x * 0.012
		if _pivot: _pivot.rotation.y = _rot

## Plätze, Werte und Vorschau auf den aktuellen Stand bringen (bei jedem Öffnen/Ändern des Inventars)
func fill() -> void:
	var sv = ui.surv; var w = sv.world; var pl = w.player
	for c in _grid.get_children(): c.queue_free()
	var tch: bool = ui._touch_on() or ui._mobile()
	_box.custom_minimum_size = Vector2(250, 330) if tch else Vector2(230, 300)
	for n in SLOTS:
		var it: Array = _item(n)   # [Symbol, Text]
		var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", ui.UT.slot("" if it[0] != "" else "")); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.custom_minimum_size = Vector2(0, 70 if tch else 60)
		var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 10); hb.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(hb)
		var ic: Control = ui.icon_rect(it[0], 50 if tch else 44) if it[0] != "" else ui.lbl("＋", 26, ui.UT.TEXT_DIM)
		if it[0] == "": ic.custom_minimum_size = Vector2(50 if tch else 44, 0); (ic as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE; hb.add_child(ic)
		var tv := VBoxContainer.new(); tv.add_theme_constant_override("separation", 0); tv.mouse_filter = Control.MOUSE_FILTER_IGNORE; tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hb.add_child(tv)
		var sl: Label = ui.lbl(n, 13, ui.UT.GOLD_DIM); sl.mouse_filter = Control.MOUSE_FILTER_IGNORE; tv.add_child(sl)
		var tl: Label = ui.lbl(it[1] if it[1] != "" else "leer", 17, ui.UT.TEXT if it[1] != "" else ui.UT.TEXT_DIM); tl.mouse_filter = Control.MOUSE_FILTER_IGNORE; tv.add_child(tl)
		if it[1] != "": tl.add_theme_font_override("font", ui.UT.font_bold())
		if it[0] == "": p.modulate = Color(1, 1, 1, 0.8)
		var nn: String = n
		p.gui_input.connect(func(ev: InputEvent):
			if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed): tap(nn))
		p.mouse_entered.connect(func(): p.add_theme_stylebox_override("panel", ui.UT.slot("hover")))
		p.mouse_exited.connect(func(): p.add_theme_stylebox_override("panel", ui.UT.slot()))
		_grid.add_child(p)
	# Werte wie im Original: Schaden · Schutz · Tempo · Rohstoffe · warm · Sonnenschutz
	var k: String = sv.equipped()
	var wp: Array = pl.WPN.get(k, pl.WPN["hand"])
	var dmg: float = float(wp[0]) * (1.5 if sv.buff_t > 0.0 else 1.0)
	if k in ["sword", "sword2", "sword3", "gsword", "wsword"] and w.research.has("smith"): dmg *= 1.5
	var t := tr("⚔ Schaden %.1f · 🛡 Schutz %d %%") % [dmg, int(round((1.0 - sv.arm_f()) * 100.0))]
	if sv.boot_on(): t += tr(" · 🏃 +10 % Tempo")
	if sv.owns("amu"): t += tr(" · 🍀 +15 % Rohstoffe")
	if sv.coat_on(): t += tr(" · 🧥 warm")
	if sv.hat_on(): t += tr(" · 👒 Sonnenschutz")
	_stats.text = t
	_preview()

func _item(n: String) -> Array:
	var sv = ui.surv; var NM: Dictionary = sv.NM
	match n:
		"Kopf": return ["hat", tr("Strohhut")] if sv.hat_on() else ["", ""]
		"Körper": return [sv.arm_e(), tr(NM[sv.arm_e()])] if sv.arm_e() != "" else ["", ""]
		"Haupthand":
			var k: String = sv.equipped()
			return ["hand", tr("Faust")] if k == "hand" else [k, tr(String(NM.get(k, k)))]
		"Nebenhand":
			var s: String = sv.shield_k()
			if s == "": return ["", ""]
			return [s, tr(NM[s]) + (tr(" (nicht mit Bogen)") if sv.world.player.sh_ok() == "" else "")]
		"Umhang": return ["coat", tr("Wollmantel")] if sv.coat_on() else ["", ""]
		"Füße": return ["boot", tr("Wanderstiefel")] if sv.owns("boot") else ["", ""]
		"Schmuck": return ["amu", tr("Glücksamulett")] if sv.owns("amu") else ["", ""]
		"Gürtel":
			for wk in ["wsk2", "wsk"]:
				if sv.owns(wk): return [wk, tr("Wasserschlauch %d/%d") % [int(sv.sips.get(wk, 0)), int(sv.SIPS[wk])]]
	return ["", ""]

## Platz angetippt (Original slotTap)
func tap(n: String) -> void:
	var sv = ui.surv; var w = sv.world
	var msg := ""
	if n == "Kopf" and sv.owns("hat"):
		sv.eq["hatX"] = not sv.eq["hatX"]; msg = tr("👒 Strohhut abgelegt.") if sv.eq["hatX"] else tr("👒 Strohhut aufgesetzt.")
	elif n == "Umhang" and sv.owns("coat"):
		sv.eq["coatX"] = not sv.eq["coatX"]; msg = tr("🧥 Wollmantel abgelegt.") if sv.eq["coatX"] else tr("🧥 Wollmantel angezogen – dir ist warm.")
	elif n == "Nebenhand" and (sv.owns("shield") or sv.owns("shield2")):
		sv.eq["shX"] = not sv.eq["shX"]; msg = tr("🛡 Schild weggesteckt.") if sv.eq["shX"] else tr("🛡 Schild in die Nebenhand genommen.")
	elif n == "Körper" and (sv.owns("arm") or sv.owns("arm2")):
		var L := [""]
		for a in ["arm", "arm2"]: if sv.owns(a): L.append(a)
		sv.eq["armE"] = L[(L.find(sv.arm_e()) + 1) % L.size()]
		msg = (tr(sv.NM[sv.arm_e()]) + tr(" angelegt (Schutz %d %%).") % int(round((1.0 - sv.arm_f()) * 100.0))) if sv.arm_e() != "" else tr("Rüstung abgelegt.")
	elif n == "Haupthand":
		var L: Array = []   # belegte Plätze der Werkzeugleiste plus ein leerer für die Faust
		var free := -1
		for i in sv.hotbar.size():
			if String(sv.hotbar[i]) != "": L.append(i)
			elif free < 0: free = i
		if free >= 0: L.append(free)
		L.sort()
		if L.size() > 1:
			var j: int = L.find(sv.sel)
			sv.select(L[(j + 1) % L.size()])
		var k: String = sv.equipped()
		msg = tr("In der Hand: ") + (tr("✋ nichts") if k == "hand" else tr(String(sv.NM.get(k, k))))
	else:
		var T := {"Füße": tr("🥾 Wanderstiefel: +10 % Tempo") if sv.owns("boot") else tr("Wanderstiefel bekommst du für Spielerstufe 15 (🏅 Erfolge)."),
			"Schmuck": tr("🍀 Glücksamulett: +15 % Rohstoffe") if sv.owns("amu") else tr("Das Glücksamulett gibt es für 10 Forschungen (🏅 Erfolge)."),
			"Gürtel": tr("💧 Wasserschlauch – füllt sich im Wasser und am Brunnen.") if (sv.owns("wsk") or sv.owns("wsk2")) else tr("Stell dir einen 💧 Wasserschlauch her (⚒ → 🧰 Sonstiges)."),
			"Kopf": tr("Ein 👒 Strohhut (6 Weizen) schützt in der Wüste."), "Umhang": tr("Ein 🧥 Wollmantel (4 Wolle, 2 Fell) hält im Winter warm."),
			"Nebenhand": tr("Ein 🛡 Schild (⚒ → 🛡 Rüstung) blockt Schaden."), "Körper": tr("Rüstung stellst du an der Werkbank her (⚒ → 🛡 Rüstung).")}
		w.toast(String(T.get(n, ""))); return
	w.toast(msg)
	if w.sound: w.sound.ui("click")
	sv.changed.emit()
	ui._fill_panel()

## Vorschau-Figur nur neu bauen, wenn sich Aussehen, Kleidung oder Waffe geändert haben
func _preview() -> void:
	var w = ui.surv.world; var pl = w.player
	if pl == null or pl.model == null: return
	pl.dress()
	var key: String = str(w.player_look) + pl._dress_k + pl.tool_kind
	if key == _fig_k and is_instance_valid(_fig): return
	_fig_k = key
	if is_instance_valid(_fig): _fig.queue_free()
	_fig = Character.make(w.player_look); _pivot.add_child(_fig)
	_pivot.rotation.y = _rot
	var st: Dictionary = pl.model.get_meta("wear_st", {})
	if not st.is_empty(): Wear.apply(_fig, st)
	if pl._tool_node and is_instance_valid(pl._tool_node):   # Waffe/Werkzeug in der Hand wie im Spiel
		var ba := BoneAttachment3D.new(); ba.bone_name = "hand_r"; _fig.skel.add_child(ba)
		var t: Node3D = pl._tool_node.duplicate(); ba.add_child(t)
	var sh: String = pl.sh_ok()
	if sh != "":
		var bl := BoneAttachment3D.new(); bl.bone_name = "lowerarm_l"; _fig.skel.add_child(bl)
		bl.add_child(Weapons.strap(Weapons.shield("kite" if sh == "shield2" else "round", Color(0.55, 0.56, 0.6) if sh == "shield2" else Color(0.5, 0.33, 0.18))))
	if _fig.has_method("play"): _fig.play("Idle", 0.0)
