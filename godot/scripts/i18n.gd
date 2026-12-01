extends Translation
## Übersetzung Deutsch → Englisch/Türkisch für alle Texte der Oberfläche.
## Godot übersetzt Label- und Button-Texte automatisch über diese Klasse.
## 1) exakte Treffer aus data/i18n.json (2738 Original-Paare aus Kingdawn 1.43 + neue Texte)
## 2) Vorlagen mit Platzhaltern (%s, %d …) per Mustererkennung, Werte darin werden mitübersetzt
## 3) zusammengesetzte Texte (Zeilen, „ · “-Teile, „E  “-Hinweise) stückweise

var D: Dictionary = {}
var T: Array = []          # [RegEx, deutsche Vorlage]
var idx := 0
var cache := {}
var log_miss := "--i18nlog" in OS.get_cmdline_user_args()   # Test: nicht übersetzte Texte sammeln

func _log(s: String) -> void:
	var f := FileAccess.open("/tmp/i18n_runtime.txt", FileAccess.READ_WRITE)
	if f == null: f = FileAccess.open("/tmp/i18n_runtime.txt", FileAccess.WRITE)
	f.seek_end(); f.store_line(s.json_escape())

func load_data() -> void:
	if not D.is_empty(): return
	D = JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n.json"))
	# Vorlagen ohne echtes Wort („%s %s  ·  %s“) würden Sätze zerstückeln → weglassen, das machen die Trenner-Regeln
	var keys: Array = D.keys().filter(func(k): return String(k).contains("%") and String(k).length() > 4 and _has_word(String(k)))
	keys.sort_custom(func(a, b): return _lit(a) > _lit(b))
	for k in keys:
		var re := RegEx.new()
		var pat := "^" + _esc(String(k)) + "$"
		if re.compile(pat) == OK: T.append([re, k])

static func _has_word(s: String) -> bool:
	var r := RegEx.new(); r.compile("%[-0-9.]*[sdf]")
	return RegEx.create_from_string("[A-Za-zÄÖÜäöüß]{2}").search(r.sub(s, "", true)) != null

static func _lit(s: String) -> int:
	var r := RegEx.new(); r.compile("%[-0-9.]*[sdf]|%%")
	return r.sub(s, "", true).length()

static func _esc(s: String) -> String:
	var out := ""
	var i := 0
	while i < s.length():
		var c := s[i]
		if c == "%":
			var j := i + 1
			while j < s.length() and s[j] in "0123456789.-": j += 1
			if j < s.length() and s[j] in "sdf":
				out += "(.*?)" if s[j] == "s" else "(-?[0-9.]+)"
				i = j + 1; continue
			if j < s.length() and s[j] == "%": out += "%"; i = j + 1; continue
		if c in "\\^$.|?*+()[]{}": out += "\\" + c
		else: out += c
		i += 1
	return out

func _get_message(src_message: StringName, _context: StringName) -> StringName:
	var s := String(src_message)
	if s.length() < 2: return src_message
	if cache.has(s): return cache[s]
	var r := _tr(s, 0)
	if r == s and log_miss: _log(s)
	if cache.size() > 3000: cache.clear()
	cache[s] = r
	return r

func _tr(s: String, depth: int) -> String:
	if D.has(s): return String(D[s][idx])
	if depth > 3: return s
	if s.contains("\n"):
		return "\n".join(Array(s.split("\n")).map(func(x): return _tr(x, depth + 1)))
	for t in T:
		var m: RegExMatch = (t[0] as RegEx).search(s)
		if m:
			var dst: String = String(D[t[1]][idx])
			var args := []
			for g in range(1, m.get_group_count() + 1): args.append(m.get_string(g))
			return _fill(dst, args, depth)
	for sep in ["   ·   ", "  ·  ", " · ", " – "]:
		if s.contains(sep):
			var parts := Array(s.split(sep))
			var tp := parts.map(func(x): return _tr(x, depth + 1))
			if tp != parts: return sep.join(tp)
	if s.begins_with("E  "): return "E  " + _tr(s.substr(3), depth + 1)
	if s.contains(", "):   # Aufzählungen („Stufe Dorf, Bootssteg, …“)
		var ps := Array(s.split(", ")); var tps := ps.map(func(x): return _tr(x, depth + 1))
		if tps != ps: return ", ".join(tps)
	var nm := RegEx.create_from_string("^([0-9]+|✓|✗) (.+)$").search(s)   # „4 Weizen“, „✓ 2 Siedler“
	if nm:
		var rest := _tr(nm.get_string(2), depth + 1)
		if rest != nm.get_string(2): return nm.get_string(1) + " " + rest
	var cp := s.find(": ")
	if cp > 0 and cp < 40:
		var a := _tr(s.substr(0, cp), depth + 1); var b := _tr(s.substr(cp + 2), depth + 1)
		if a != s.substr(0, cp) or b != s.substr(cp + 2): return a + ": " + b
	if s.begins_with("+") and s.contains(" "):
		var sp := s.find(" ")
		return s.substr(0, sp + 1) + _tr(s.substr(sp + 1), depth + 1)
	var st := s.strip_edges()
	if st != s and D.has(st): return s.replace(st, String(D[st][idx]))
	return s

func _fill(dst: String, args: Array, depth: int) -> String:
	var out := ""; var i := 0; var a := 0
	while i < dst.length():
		var c := dst[i]
		if c == "%":
			var j := i + 1
			while j < dst.length() and dst[j] in "0123456789.-": j += 1
			if j < dst.length() and dst[j] in "sdf":
				var v: String = args[a] if a < args.size() else ""
				a += 1
				out += _tr(v, depth + 1) if dst[j] == "s" else v
				i = j + 1; continue
			if j < dst.length() and dst[j] == "%": out += "%"; i = j + 1; continue
		out += c; i += 1
	return out

## Sprache setzen: "de", "en" oder "tr"
static func apply(lang: String) -> void:
	if lang != "de" and not TranslationServer.get_loaded_locales().has(lang):
		var tr = load("res://scripts/i18n.gd").new()
		tr.locale = lang; tr.idx = 0 if lang == "en" else 1
		tr.load_data()
		TranslationServer.add_translation(tr)
	TranslationServer.set_locale(lang)

static func lang_saved() -> String:
	var cf := ConfigFile.new()
	if cf.load("user://settings.cfg") == OK and cf.has_section_key("ui", "lang"): return String(cf.get_value("ui", "lang"))
	var os := OS.get_locale_language()
	return os if os in ["en", "tr"] else "de"

static func save_lang(lang: String) -> void:
	var cf := ConfigFile.new(); cf.load("user://settings.cfg"); cf.set_value("ui", "lang", lang); cf.save("user://settings.cfg")
