extends Node
## Admin-Modus zum Testen (Nutzer 19.12.): Fortschritt erschummeln, Zeit und Jahreszeit umstellen, Gott-Modus.
## Öffnen: Menü → „Admin“ (Touch) bzw. Taste F10 (PC).

var world   # main.gd

func open() -> void:
	var ui = world.ui; var UT = ui.UT; var s = world.surv
	var body: VBoxContainer = ui.window("Admin-Modus", "_research", 820.0, "Nur zum Testen · ändert den Spielstand", 640.0)
	var rows := [
		["Spieler", [
			["Gott-Modus: " + ("AN" if s.god else "AUS"), func(): s.god = not s.god; open()],
			["Voll heilen und satt", func(): s.hp = s.max_hp(); s.hun = 100.0; s.thr = 100.0; s.sta = 100.0; s.changed.emit()],
			["+1 Stufe (Talentpunkt)", func(): world.skills.gain("admin", world.skills.need(world.skills.level + 1) - world.skills.xp)],
		]],
		["Fortschritt", [
			["Alle Werkzeuge und Waffen", func(): _all_tools()],
			["+50 von jedem Rohstoff", func(): for k in s.NM.keys(): if not s.NOHOT.has(k): s.add(k, 50, false); s.changed.emit()],
			["+1000 Münzen", func(): s.add("coin", 1000)],
			["Alles erforscht", func(): for t in world.research.TECH: if not world.research.done.has(String(t[3])): world.research.done.append(String(t[3]))],
			["+100 Ruhm", func(): world.realm.fame += 100],
		]],
		["Uhrzeit", [
			["Morgen", func(): world.tod = 0.28], ["Mittag", func(): world.tod = 0.5],
			["Abend", func(): world.tod = 0.72], ["Nacht", func(): world.tod = 0.95],
		]],
		["Jahreszeit", [
			["Frühling", func(): _season(0)], ["Sommer", func(): _season(1)],
			["Herbst", func(): _season(2)], ["Winter", func(): _season(3)], ["Normal", func(): _season(-1)],
		]],
	]
	for r in rows:
		body.add_child(ui.lbl(String(r[0]), 15, UT.TEXT_DIM))
		var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", 8); f.add_theme_constant_override("v_separation", 8); body.add_child(f)
		for b in r[1]:
			var bt: Button = UT.icon_button(String(b[0]), "", false); bt.custom_minimum_size = Vector2(0, 46)
			var cb: Callable = b[1]
			bt.pressed.connect(func(): cb.call(); world.toast("Admin: " + String(b[0])))
			f.add_child(bt)

func _all_tools() -> void:
	for r in world.surv.recipes:
		if r.has("id"): world.surv.give_tool(String(r["id"]))
	world.surv.changed.emit()

func _season(i: int) -> void:
	world.seasons.forced = i; world.seasons._last = -1
