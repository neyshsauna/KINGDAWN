extends SceneTree
## Findet deutsche Texte in scripts/*.gd, die i18n.gd nicht übersetzt. Ausgabe: /tmp/i18n_miss.json
func _init():
	var tr = load("res://scripts/i18n.gd").new(); tr.idx = 0; tr.load_data()
	var re := RegEx.new(); re.compile('"((?:[^"\\\\\\n]|\\\\.)*)"')
	var ger := RegEx.new(); ger.compile("[äöüÄÖÜß]|\\b(der|die|das|und|ist|nicht|mit|für|auf|den|dem|ein|eine|zu|von|im|du|dein|deine|noch|Du|Dein|Deine|Kein|Keine)\\b")
	var miss := {}
	for f in DirAccess.get_files_at("res://scripts"):
		if not f.ends_with(".gd") or f.begins_with("_") or f == "i18n.gd": continue
		var lines := FileAccess.get_file_as_string("res://scripts/" + f).split("\n")
		for ln in lines:
			var t := ln.strip_edges()
			if t.begins_with("#") or t.begins_with("##") or t.contains("print(") or t.contains("begins_with(\"--"): continue
			for m in re.search_all(ln):
				var s := m.get_string(1).c_unescape()
				if s.length() < 3 or s.begins_with("res://") or s.begins_with("user://") or s.begins_with("--"): continue
				var word := RegEx.create_from_string("^[A-ZÄÖÜ][a-zäöüß]{3,}[!.]?$").search(s) != null
				if not s.contains(" ") and not word and ger.search(s) == null: continue
				if s.contains("_") or s.contains("/") and not s.contains(" "): continue
				if not RegEx.create_from_string("[A-Za-zÄÖÜäöü]{3}").search(s): continue
				if s.to_lower() == s and not s.contains(" "): continue
				var out: String = tr._tr(s, 0)
				if out == s: miss[s] = f
	var fa := FileAccess.open("/tmp/i18n_miss.json", FileAccess.WRITE); fa.store_string(JSON.stringify(miss, " "))
	print("MISS ", miss.size())
	quit()
