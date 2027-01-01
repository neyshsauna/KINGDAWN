extends RefCounted
## Tagesablauf der Dorfbewohner (29.12.): jeder hat ein Zuhause und einen Beruf. Morgens Arbeit, mittags Pause am Platz, nachmittags Arbeit,
## Feierabend an der Taverne (HTML „Feierabend“), nachts im Haus. Vorsteher, Händler, Wirt, Wachen und Hauptmann bleiben auf ihrem Posten.
## Weit weg vom Spieler wird nicht gelaufen: dort stehen alle gleich da, wo sie zu dieser Zeit hingehören.

const ARBEIT := 0; const PAUSE := 1; const ABEND := 2; const NACHT := 3
const BERUFE := ["feld", "holz", "garten", "feld", "markt", "flick", "schmied", "brunnen", "feld", "holz", "garten", "flick"]
const FERN := 120.0

static func phase(tod: float) -> int:
	if tod < 0.25 or tod >= 0.80: return NACHT
	if tod >= 0.70: return ABEND
	return PAUSE if tod >= 0.48 and tod < 0.54 else ARBEIT

static func _einteilen(s) -> Dictionary:
	var w = s.world
	if s.trader or s.villager == "" or s.villager.begins_with("_") or s.has_meta("vguard") or s.has_meta("meister") or s.has_meta("steht") or s.nm.begins_with("Vorsteher"): return {"nein": true}
	var pl = w.realm.place_by_name(s.villager)
	if pl == null or pl["t"] != "v" or pl.has("work") or pl.get("hl", []).is_empty() or w.quests.giver(pl) == s: return {"nein": true}
	var i: int = pl.get("al_n", 0); pl["al_n"] = i + 1
	var wohnen: Array = pl["hl"].filter(func(e): return e[4] == "wohnen")
	var e: Array = (wohnen if not wohnen.is_empty() else pl["hl"])[i % maxi(1, wohnen.size())]
	var tuer := _vor(w, e, 1.6)
	return {"pl": pl, "i": i, "tuer": tuer, "beruf": BERUFE[i % BERUFE.size()], "v": (i * 37 % 20) * 0.001, "tod": w.tod}

static func _vor(w, e: Array, weit: float) -> Vector3:   # Punkt vor der Haustür
	var p: Vector3 = (e[0] as Node3D).global_transform * Vector3(-float(e[1]) * 0.5 + 1.0, 0, float(e[2]) * 0.5 + weit)
	p.y = w.h(p.x, p.z); return p

## true = der Ablauf bestimmt gerade, was der Bewohner tut
static func tick(s) -> bool:
	var w = s.world
	if s.alltag.is_empty(): s.alltag = _einteilen(s)
	var a: Dictionary = s.alltag
	if a.has("nein"): return false
	var ph := phase(fposmod(w.tod - float(a["v"]), 1.0))
	var sprung: bool = absf(w.tod - float(a["tod"])) > 0.03 and absf(w.tod - float(a["tod"])) < 0.97; a["tod"] = w.tod   # Zeit übersprungen (Bett, Marsch)
	var fern: bool = s.position.distance_to(w.player.global_position) > FERN or sprung
	if ph != int(a.get("ph", -1)):
		a["ph"] = ph; a.erase("treff"); a["seit"] = w.clock
		if not s.vwork.is_empty(): s._life_end()
		if ph != NACHT and s.asleep: s._wake()
	match ph:
		NACHT:
			if s.asleep: s.speed = 0.0; return true
			if fern: s.position = a["tuer"]
			if fern or s._arrive(a["tuer"], 0.9) or w.clock - float(a["seit"]) > 50.0:   # wer irgendwo hängt, ist nach 50 s auch zu Hause
				s.position = a["tuer"]; s.speed = 0.0; s.asleep = true; s.visible = false; s._show_tool("")
		PAUSE, ABEND: _treffen(s, a, ph, fern)
		ARBEIT:
			if fern:
				if not s.vwork.is_empty(): s._life_end()
				s.speed = 0.0; var sp := _arbeitsplatz(s, a); s.position = sp.get("p", a["tuer"]); s.t = 0.0; return true
			if s._village_life() or s._village_work(): return true
			if s.t > 0.0: s.speed = 0.0; return true   # kurz verschnaufen
			_neue_arbeit(s, a)
	return true

## Zu zweit zusammenstehen und reden: mittags am Platz, abends vor der Taverne
static func _treffen(s, a: Dictionary, ph: int, fern: bool) -> void:
	var w = s.world
	if not a.has("treff"): a["treff"] = _treffpunkt(w, a, ph)
	var p: Vector3 = a["treff"][0]
	if fern: s.position = p
	if a.get("da", null) != p:
		if w.clock - float(a["seit"]) > 45.0: p = s.position; a["treff"] = [p, atan2(a["pl"]["pos"].x - p.x, a["pl"]["pos"].z - p.z)]   # kein Durchkommen: eben hier Pause
		elif not (fern or s._arrive(p, 0.45)): return
		a["da"] = p; s.t = randf_range(0.5, 4.0)
	s.speed = 0.0; s.state = "idle"; s.yaw = lerp_angle(s.yaw, float(a["treff"][1]), 0.15)
	if s.t <= 0.0:   # abwechselnd reden (Handbewegung) und zuhören
		a["red"] = not a.get("red", false); s.t = 1.3 if a["red"] else randf_range(3.0, 8.0)
		s._play("Interact" if a["red"] else "Idle", 0.3)

static func _treffpunkt(w, a: Dictionary, ph: int) -> Array:
	var pl: Dictionary = a["pl"]; var c: Vector3 = pl["pos"]; var paar: int = int(a["i"]) / 2; var seite := 1.0 if int(a["i"]) % 2 == 0 else -1.0
	var tav: Array = pl["hl"].filter(func(e): return e[4] == "taverne") if ph == ABEND else []
	if not tav.is_empty(): c = _vor(w, tav[0], 5.0)
	for v in 24:   # freien Fleck für das Paar suchen
		var g := (paar + v * 0.37) * 2.4 + float(pl["a0"]); var r := (2.2 if not tav.is_empty() else 4.2) + (paar % 3) * 1.3 + int(v / 8) * 1.2
		var m := c + Vector3(cos(g), 0, sin(g)) * r; var q := Vector3(-sin(g), 0, cos(g)) * 0.7
		if w.walkable(m) and w.walkable(m + q) and w.walkable(m - q) and w.wege.frei(pl["pos"], m + q) and w.wege.frei(pl["pos"], m - q):
			var p := m + q * seite; p.y = w.h(p.x, p.z)
			return [p, atan2(m.x - p.x, m.z - p.z)]
	return [a["tuer"], 0.0]

static func _plaetze(pl: Dictionary, k: String) -> Array: return pl.get("spots", []).filter(func(q): return q["k"] == k)

static func _arbeitsplatz(s, a: Dictionary) -> Dictionary:   # für ferne Orte: irgendein Platz des Berufs
	var l := _plaetze(a["pl"], a["beruf"])
	return l[int(a["i"]) % l.size()] if not l.is_empty() else {}

static func _neue_arbeit(s, a: Dictionary) -> void:
	var w = s.world; var pl: Dictionary = a["pl"]; var k: String = a["beruf"]
	if k == "feld" and w.seasons and w.seasons.index() == 3: k = "holz"   # im Winter ruht der Acker
	if k == "feld" and not pl.get("fields", []).is_empty(): s._work_start(pl, false); return
	if k == "holz" and randf() < 0.2 and s._work_start(pl, true): return
	if k == "schmied":
		var sm: Array = pl["hl"].filter(func(e): return e[4] == "schmiede")
		if not sm.is_empty():
			var p := _vor(w, sm[0], 1.9); var m: Vector3 = sm[0][0].global_position
			s._life_start({"k": "schmied", "p": p, "f": atan2(m.x - p.x, m.z - p.z)}, "schmied", pl); return
	# eigener Beruf zuerst, sind alle Plätze besetzt: was sonst zu tun ist
	var frei: Array = pl.get("spots", []).filter(func(q): return w.clock >= float(q.get("busy", 0.0)) and s.LIFE.has(q["k"]) and w.wege.frei(pl["pos"], q["p"]))
	var eigen: Array = frei.filter(func(q): return q["k"] == k)
	if not eigen.is_empty(): frei = eigen
	if frei.is_empty():   # alles besetzt: auf dem Acker gibt es immer zu tun
		if pl.get("fields", []).is_empty() or w.seasons.index() == 3: s.t = 2.0
		else: s._work_start(pl, false)
		return
	var sp: Dictionary = frei.pick_random()
	s._life_start(sp, "giessen" if sp["k"] == "garten" and randf() < 0.5 else sp["k"], pl)
