extends Control
## Start der App: holt einmal pro Start das neueste Spiel-Update (Patch-.pck aus dem GitHub-Release "update-latest"),
## lädt es über das Spiel aus der IPA und startet dann main.tscn. Ohne Netz oder Update: normal weiter.
## Nur auf dem iPhone/iPad (oder mit KD_UPDATE_URL zum Testen). Diese Datei selbst ändert sich nur mit einer neuen IPA.
## Absturzschutz: kommen zwei Starts mit Patch hintereinander nicht durch (start.lock zählt mit), fliegt der Patch raus und diese Version wird übersprungen.

const URL := "https://github.com/neyshsauna/KINGDAWN/releases/download/update-latest/kd_update.json"
const DIR := "user://update/"
var _lbl: Label

func _ready() -> void:
	if not (OS.has_feature("ios") or OS.has_environment("KD_UPDATE_URL")): return _start()
	_ui()
	DirAccess.make_dir_recursive_absolute(DIR)
	var base := _base_id()
	var pk := DIR + "kd_patch.pck"
	var st: Dictionary = _json_file(DIR + "stand.json")   # {ver, base} des installierten Patches
	var tries := int(FileAccess.get_file_as_string(DIR + "start.lock")) if FileAccess.file_exists(DIR + "start.lock") else 0
	if tries >= 2:   # erst beim zweiten Mal: ein einzelner Abbruch kann auch vom Spieler kommen (App gleich wieder zugemacht)
		_save(DIR + "kaputt.txt", str(int(st.get("ver", 0))))
		_wipe(); st = {}; tries = 0
	if str(st.get("base", base)) != base: _wipe(); st = {}   # neue IPA installiert → alter Patch passt nicht mehr
	var man: Dictionary = await _get_manifest(OS.get_environment("KD_UPDATE_URL") if OS.has_environment("KD_UPDATE_URL") else URL)
	var kaputt := FileAccess.get_file_as_string(DIR + "kaputt.txt") if FileAccess.file_exists(DIR + "kaputt.txt") else ""
	if not man.is_empty() and str(man.get("base", "")) == base and int(man.get("ver", 0)) > int(st.get("ver", 0)) and str(int(man.get("ver", 0))) != kaputt.strip_edges():
		if await _download(str(man["url"]), DIR + "neu.pck") and FileAccess.get_sha256(DIR + "neu.pck") == str(man.get("sha256", "")):
			DirAccess.rename_absolute(DIR + "neu.pck", pk)
			st = {"ver": int(man["ver"]), "base": base}; tries = 0; _save(DIR + "stand.json", JSON.stringify(st))
		else:
			DirAccess.remove_absolute(DIR + "neu.pck")
	if FileAccess.file_exists(pk) and not st.is_empty():
		_save(DIR + "start.lock", str(tries + 1))   # main.gd löscht es, sobald das Spiel läuft
		if not ProjectSettings.load_resource_pack(pk, true): _wipe()
	_start()

func _start() -> void:
	get_tree().change_scene_to_file.call_deferred("res://main.tscn")

func _base_id() -> String:
	return FileAccess.get_file_as_string("res://build_id.txt").strip_edges() if FileAccess.file_exists("res://build_id.txt") else "dev"

func _wipe() -> void:
	for f in ["kd_patch.pck", "stand.json", "start.lock", "neu.pck"]: DirAccess.remove_absolute(DIR + f)

func _save(p: String, s: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f: f.store_string(s)

func _json_file(p: String) -> Dictionary:
	if not FileAccess.file_exists(p): return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	return d if d is Dictionary else {}

func _get_manifest(url: String) -> Dictionary:
	_lbl.text = tr("Suche nach Updates …")
	var r := HTTPRequest.new(); r.timeout = 8.0; add_child(r)
	if r.request(url) != OK: r.queue_free(); return {}
	var res: Array = await r.request_completed
	r.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200: return {}
	var d = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	return d if d is Dictionary and d.has("url") else {}

func _download(url: String, to: String) -> bool:
	var r := HTTPRequest.new(); r.download_file = to; r.timeout = 600.0; add_child(r)
	if r.request(url) != OK: r.queue_free(); return false
	var done := [false, false]
	r.request_completed.connect(func(res, code, _h, _b): done[0] = true; done[1] = res == HTTPRequest.RESULT_SUCCESS and code == 200)
	while not done[0]:
		var tot := r.get_body_size()
		_lbl.text = tr("Update wird geladen …") + ("  %d %%" % int(100.0 * r.get_downloaded_bytes() / tot) if tot > 0 else "")
		await get_tree().create_timer(0.2).timeout
	r.queue_free()
	return done[1]

func _ui() -> void:
	var bg := ColorRect.new(); bg.color = Color(0.07, 0.06, 0.05); bg.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(bg)
	_lbl = Label.new(); _lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl.add_theme_font_size_override("font_size", 28); _lbl.add_theme_color_override("font_color", Color(0.93, 0.86, 0.7))
	add_child(_lbl)
