extends RefCounted
## Häuser im Würfelstil (26.12.): Außenhülle aus 0,25-m-Würfeln – Steinsockel, Fachwerk oder Bruchstein, Fenster mit Läden,
## Tür, Giebel, gestuftes Dach (Stroh, Schindeln, Schiefer, Ziegel), Schornstein. Grundriss und Maße wie house.gd
## (Mitte = Ursprung, Tür vorn +Z im linken 2-m-Feld, Geschoss 3,25 m), damit Kollision, Einrichtung und Treppen passen.

const S := 0.25
const House := preload("res://scripts/house.gd")
const ROW := 13   # Würfelreihen je Geschoss
const PLASTER := [Color(0.80, 0.74, 0.62), Color(0.79, 0.70, 0.54), Color(0.72, 0.64, 0.52), Color(0.75, 0.72, 0.66), Color(0.77, 0.66, 0.55)]   # Kalkputz gedeckt, nicht weiß
const TIMBER := [Color(0.36, 0.25, 0.17), Color(0.30, 0.22, 0.16), Color(0.42, 0.3, 0.2)]
const STONE := [Color(0.58, 0.56, 0.52), Color(0.52, 0.51, 0.49), Color(0.62, 0.58, 0.51)]
const SHUTTER := [Color(0.25, 0.4, 0.3), Color(0.55, 0.22, 0.18), Color(0.28, 0.36, 0.52), Color(0.45, 0.33, 0.22)]
## Dach: [Name, Grundfarbe, Reihenmuster-Abdunklung]
const ROOFS := [["stroh", Color(0.62, 0.54, 0.38), 0.12], ["stroh", Color(0.55, 0.5, 0.4), 0.12], ["schindel", Color(0.46, 0.37, 0.29), 0.15], ["schiefer", Color(0.36, 0.38, 0.43), 0.12], ["ziegel", Color(0.55, 0.33, 0.26), 0.14], ["schindel", Color(0.4, 0.33, 0.27), 0.15], ["ziegel", Color(0.47, 0.3, 0.25), 0.14]]   # Ziegel gedeckt, nicht knallorange

static func _j(r: RandomNumberGenerator, c: Color, a := 0.05) -> Color:
	var k := 1.0 + r.randf_range(-a, a); return Color(c.r * k, c.g * k, c.b * k)

## Füllt hn (house.gd-Knoten) mit der Würfelhülle; seed fest je Standort
static func build(hn: Node3D, seed: int) -> void:
	var w: int = hn.w; var d: int = hn.d
	var root := Node3D.new(); root.name = "VoxShell"; root.set_meta("nomerge", true); hn.add_child(root)
	var o := Vector3(-w / 2.0, 0, -d / 2.0)
	var mi := MeshInstance3D.new(); mi.name = "Wand"; mi.position = o; root.add_child(mi)
	var gi := MeshInstance3D.new(); gi.name = "Glas"; gi.material_override = hn.glow(); gi.position = o; gi.visibility_range_end = 20.0; gi.set_meta("vr", 20.0)
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(gi)
	var di := MeshInstance3D.new(); di.name = "Tuer"; di.visibility_range_end = 70.0; di.set_meta("vr", 70.0)   # 1-m-Tür ist in 70 m kaum ein Pixel
	di.position = Vector3(-w / 2.0 + 0.5, 0, d / 2.0); di.rotation_degrees.y = 100.0; root.add_child(di)   # nach innen offen (außen fällt das Gelände oft ab → Tür hätte geschwebt)
	var fi := MeshInstance3D.new(); fi.name = "Fein"; fi.position = o; fi.visibility_range_end = 80.0; fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(fi)   # Rahmen, Läden, Balken, Blumen (0,125 m)
	var ii := MeshInstance3D.new(); ii.name = "Innenwand"; var si := MeshInstance3D.new(); si.name = "Scheiben"
	for m in [ii, si]:
		m.position = o; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.layers = 1 | House.INNEN_EBENE
		m.visibility_range_end = 26.0; m.set_meta("vr", 26.0); root.add_child(m)
	# Echte Fenster: nah durchsichtige Scheiben und offene Wand, erst ab 20 m eine dichte Scheibe (dort ist die Einrichtung ausgeblendet)
	var gf := MeshInstance3D.new(); gf.name = "GlasFern"; gf.material_override = hn.glow(); gf.position = o; gf.visibility_range_begin = 20.0
	gf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(gf)
	Nah.add([mi, gi, di, fi, ii, si, gf], _netze.bind(w, d, int(hn.floors), hn.style == "brick", seed, Vox.mat(), hn.glow(), Volk.von(hn), House.scheibe(), Moebel.innen_mat()))

## Läuft im Hintergrund-Faden (nah.gd): nur feste Daten, keine Knoten
static func _netze(w: int, d: int, fl: int, brick: bool, seed: int, mat: Material, glow: Material, volk := "", scheibe: Material = null, innen: Material = null) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = seed
	var NX := int(w / S); var NZ := int(d / S)
	var top := ROW * (fl + 1)
	var plaster: Color = PLASTER[r.randi() % PLASTER.size()]; var wood: Color = TIMBER[r.randi() % TIMBER.size()]
	var stone: Color = STONE[r.randi() % STONE.size()]; var shut: Color = SHUTTER[r.randi() % SHUTTER.size()]
	var roof: Array = ROOFS[r.randi() % ROOFS.size()]
	var vh := Volk.haus(volk, r)   # Völker bauen anders (volk.gd): eigene Farben, kein Fachwerk
	if not vh.is_empty(): plaster = vh["putz"]; wood = vh["holz"]; stone = vh["stein"]; shut = vh["laden"]; roof = vh["dach"]; brick = false
	var v := {}; var glass := {}; var fern := {}; var door := {}; var fein := {}
	var put := func(i: int, j: int, k: int, c: Color) -> void: v[Vector3i(i, j, k)] = c
	# Öffnungen: [Seite, Feld, Geschoss, "tuer"/"fenster"]
	var holes := {}
	var sides := [[2, NX], [0, NX], [1, NZ], [3, NZ]]   # 0 vorn (+Z), 1 hinten, 2 links (−X), 3 rechts (+X); Länge in Würfeln
	for lv in fl + 1:
		var nfx := w / 2; var nfz := d / 2
		holes[[0, 0, lv]] = "tuer" if lv == 0 else "fenster"
		if nfx > 1: holes[[0, nfx - 1, lv]] = "fenster"
		if fl == 0 or lv > 0: holes[[1, nfx - 1, lv]] = "fenster"   # hinten links (Kamin rechts; mehrstöckig steht er links, rechts ist die Treppe)
		holes[[2, nfz / 2, lv]] = "fenster"; holes[[3, nfz / 2 if nfz > 2 else 0, lv]] = "fenster"
		if nfz > 2 and lv > 0: holes[[2, 0, lv]] = "fenster"
	# Hilfen: Wandpunkt (Seite s, Position entlang a, Reihe j) → Gitter, Außen-Normale
	var at := func(s: int, a: int, j: int, out := 0) -> Vector3i:
		match s:
			0: return Vector3i(a, j, NZ - 1 + out)
			1: return Vector3i(NX - 1 - a, j, -out)
			2: return Vector3i(-out, j, a)
			_: return Vector3i(NX - 1 + out, j, NZ - 1 - a)
	# Sockel (in den Boden für Hanglagen) und Dielenboden
	for i in range(-1, NX + 1):
		for k in range(-1, NZ + 1):
			for j in range(-12, 0):   # Sockel 3 m tief: Hanglage ohne Lücke
				var ring := i <= 0 or k <= 0 or i >= NX - 1 or k >= NZ - 1
				if ring: put.call(i, j, k, _j(r, stone, 0.08).darkened(0.1 if (i + j * 2 + k) % 3 == 0 else 0.0))
				elif j == -2: put.call(i, j, k, Color(0.4, 0.3, 0.2))   # Unterboden, die Dielen liegen in der Innenwand-Schicht
	# Wände
	for s in 4:
		var L: int = NX if s < 2 else NZ
		for a in L:
			for j in top:
				var lv := j / ROW; var jr := j % ROW
				var field := a / 8; var fa := a % 8
				var kind: String = holes.get([s, field, lv], "")
				var c: Color
				# Öffnung?
				if kind == "tuer" and fa >= 2 and fa <= 5 and jr <= 8: continue
				if kind == "fenster" and fa >= 2 and fa <= 5 and jr >= 4 and jr <= 8:
					var g: Vector3i = at.call(s, a, j)
					fern[g] = Color(0.2, 0.24, 0.3)
					continue
				if brick:
					var li := absi((((a + (j % 2) * 2 + s * 5) / 3) * 374761393) ^ (j * 668265263)) % 5   # Bruchstein im Verband: ein Ton je Stein
					c = stone.lerp(Color(0.62, 0.55, 0.45), 0.12) if li == 0 else stone.darkened([0.0, 0.07, 0.0, 0.12, -0.05][li])
					if (a < 3 + (j / 2 % 2) * 2 or a >= L - 3 - (j / 2 % 2) * 2) and vh.is_empty(): c = stone.lightened(0.16 if j % 2 == 0 else 0.10)   # Eckquader
					if jr == 0: c = stone.darkened(0.15)
					if kind != "" and fa >= 1 and fa <= 6 and jr == (9 if kind == "tuer" else 9): c = wood   # Sturz
				else:
					# Putz: große helle/dunkle Flecken, unten Spritzschmutz, unter der Traufe dunkler, selten abgeplatzt (Lehm/Stein schaut durch)
					var hs := absi(((a / 3 + s * 31) * 73856093) ^ ((j / 3) * 19349663)) % 7
					c = _j(r, plaster.darkened([0.0, 0.05, -0.03, 0.08, 0.02, -0.04, 0.04][hs]), 0.03)
					if lv == 0 and jr < 6: c = c.lerp(Color(0.48, 0.42, 0.34), 0.22 * (1.0 - jr / 6.0))
					if j >= top - 2: c = c.darkened(0.07)
					if vh.is_empty() and absi(((a * 7 + s * 13) * 2654435761) ^ (j * 40503)) % 61 == 0: c = Color(0.56, 0.47, 0.37).lerp(stone, 0.4)
					var post := fa == 0 or a == L - 1   # ein Ständer je 2-m-Feld
					var sockel := vh.is_empty() and lv == 0 and jr <= 1 and kind != "tuer"   # Steinsockel über dem Boden (Fachwerk steht nie direkt auf der Erde)
					var beam := (jr == 2 if (lv == 0 and vh.is_empty()) else jr == 0) or jr == ROW - 1
					var brace := vh.is_empty() and kind == "" and (fa == jr or 8 - fa == jr) and jr > (2 if lv == 0 else 0) and jr < 8 and fa > 0   # Andreaskreuz in Feldern ohne Öffnung
					if kind == "fenster" and (fa == 1 or fa == 6) and jr >= 3 and jr <= 9: post = true
					if kind == "tuer" and (fa == 1 or fa == 6) and jr <= 9: post = true   # Rahmen um Tür/Fenster
					if kind != "" and fa >= 1 and fa <= 6 and (jr == 9 or (jr == 3 and kind == "fenster")): beam = true
					if not vh.is_empty() and a > 0 and a < L - 1 and fa == 0: post = false   # nur Eckpfeiler
					if not vh.is_empty() and lv == 0 and jr < 4: c = _j(r, vh["sockel"], 0.04)
					if brace: _strebe(fein, NX, NZ, s, a, j, fa == jr, wood)   # schräg und fein statt Schachbrett
					if sockel:
						var li := absi((((a + (j % 2) * 2 + s * 5) / 3) * 374761393) ^ (j * 668265263)) % 4
						c = stone.darkened([0.0, 0.08, -0.04, 0.13][li]); if (a + (j % 2) * 2) % 3 == 0: c = c.darkened(0.18)   # Fuge
						post = false; beam = false
					if post or beam:
						var bi := (a / 8 * 5 + j / ROW * 3 + s) % 4 if post else (j * 3 + s) % 4   # jeder Balken eigener Ton, Astlöcher
						c = _j(r, wood.darkened([0.0, 0.06, -0.05, 0.1][bi]), 0.04)
						if absi((a * 92837111) ^ (j * 689287499) ^ (s * 283923481)) % 23 == 0: c = c.darkened(0.28)
						if vh.is_empty():
							for u in 4: fein[_aussen(NX, NZ, s, a * 2 + u % 2, j * 2 + u / 2, 0)] = c   # Balken stehen vor
				put.call(at.call(s, a, j).x, j, at.call(s, a, j).z, c)
		# Läden und Fensterbank außen
		for lv in fl + 1:
			for field in L / 8:
				if holes.get([s, field, lv], "") != "fenster": continue
				var a0 := field * 8
				_fenster(fein, r, NX, NZ, s, a0 * 2 + 4, (lv * ROW + 4) * 2, shut, wood, lv == 0 or r.randf() < 0.4)
	# Giebel (vorn/hinten, Dach fällt nach ±X ab)
	var hx := NX / 2.0
	var flach: bool = vh.get("flach", false)
	if flach: Volk.flachdach(v, r, NX, NZ, top, vh)
	for k in [0, NZ - 1] if not flach else []:
		for jj in range(0, NX / 2 + 1):
			var j := top + jj
			for i in NX:
				var dx := absf(i + 0.5 - hx)
				if dx > hx - jj - 0.5: continue
				var c := _j(r, plaster if not brick else stone, 0.04)
				if not brick and vh.is_empty() and (absf(dx) < 0.6 or jj == 0 or (jj == 4)): c = _j(r, wood, 0.05)
				if not brick and vh.is_empty() and (absf(dx) < 0.6 or jj == 0 or jj == 4) and not (absf(dx) < 1.0 and jj >= 2 and jj <= 3):
					for u in 4: fein[Vector3i(i * 2 + u % 2, j * 2 + u / 2, 2 * NZ if k > 0 else -1)] = c
				if absf(dx) < 1.0 and jj >= 2 and jj <= 3: glass[Vector3i(i, j, k)] = Color(0.2, 0.24, 0.3); continue   # kleines Giebelfenster
				put.call(i, j, k, c)
	# Dach: gestuft, zwei Würfel dick (keine Lücken), Traufe 2 Würfel, Giebelüberstand 1
	var rc: Color = roof[1]; var rd: float = roof[2]
	var E := 2
	var rr := 0
	while not flach:
		var outer := hx + E - rr
		if outer <= 0.0: break
		var j := top - 1 + rr
		for i in range(-E, NX + E):
			var dx := absf(i + 0.5 - hx)
			if dx > outer or dx < outer - 2.0: continue
			for k in range(-1, NZ + 1):
				# Jede Platte eigener Ton, Stöße von Reihe zu Reihe versetzt; Nase der Stufe dunkler statt ganzer Reihen im Wechsel
				var bw := 2 if roof[0] != "stroh" else 3; var tk := k + 2 + (rr % 2) * (bw / 2 + 1); var ti := tk / bw
				var th := absi((ti * 73856093) ^ (rr * 19349663) ^ (i / 3 * 83492791)) % 9
				var c := _j(r, rc, 0.03).darkened([0.0, 0.05, -0.04, 0.09, 0.02, -0.07, 0.04, 0.12, -0.02][th])
				if tk % bw == 0 and roof[0] != "stroh": c = c.darkened(0.08)   # Stoßfuge
				if dx > outer - 1.0: c = c.darkened(rd * 0.7)   # Unterkante der Reihe
				if roof[0] == "stroh" and r.randf() < 0.18: c = c.lightened(0.08) if r.randf() < 0.5 else c.darkened(0.1)
				# Moos und Flechten: Flecken, unten und zum Giebel hin häufiger
				var mn := absi(((i / 3) * 92837111) ^ ((k / 3) * 689287499) ^ ((rr / 2) * 283923481) ^ seed) % 100
				var mp := 18 - rr * 2 + (6 if k <= 1 or k >= NZ - 2 else 0)
				if vh.is_empty() and mn < mp and rr < 7:
					var moos := Color(0.33, 0.4, 0.2) if roof[0] != "schiefer" else Color(0.55, 0.56, 0.36)
					c = c.lerp(moos.darkened(r.randf_range(0.0, 0.12)), 0.35 + 0.35 * float(mp - mn) / float(maxi(mp, 1)))
				if (k == -1 or k == NZ) and dx > outer - 2.0 and roof[0] != "stroh":   # Windbrett am Giebel
					for u in 4: if u / 2 == 0 or dx < outer - 1.0: fein[Vector3i(i * 2 + u % 2, j * 2 + u / 2, 2 * NZ + 2 if k > 0 else -3)] = wood.lightened(0.05)
				if outer <= 1.5: c = (rc.darkened(0.25) if roof[0] != "stroh" else rc.darkened(0.18))   # First
				put.call(i, j, k, c)
		rr += 1
	Volk.vordach(volk, v, r, NX, NZ, rc, top)
	# Schornstein hinten rechts
	# 3 × 3 Würfel Bruchstein im Verband, oben verrußt, Abdeckplatte mit Zug in der Mitte
	var ci := NX - 6 if fl == 0 else 3; var ck := 2
	var ch := NX / 2 + 3 if not flach else 7
	var sch: Color = stone.lerp(Color(0.5, 0.36, 0.3), 0.35) if r.randf() < 0.5 else stone.darkened(0.06)
	for j in range(top - 2, top + ch):
		for di in 3:
			for dk in 3:
				var st := absi((((di + dk + (j % 2)) / 2) * 374761393) ^ (j * 668265263)) % 4
				var c := _j(r, sch, 0.04).darkened([0.0, 0.07, -0.04, 0.12][st])
				c = c.lerp(Color(0.13, 0.12, 0.11), clampf(float(j - (top + ch - 4)) / 4.0, 0.0, 0.8))   # Ruß oben
				if di == 1 and dk == 1 and j >= top + ch - 1: c = Color(0.06, 0.05, 0.05)   # Zug
				put.call(ci + di, j, ck + dk, c)
	for di in range(-1, 4):
		for dk in range(-1, 4):
			if not (di == 1 and dk == 1): put.call(ci + di, top + ch, ck + dk, stone.darkened(0.25).lerp(Color(0.12, 0.11, 0.1), 0.4))
	_zier(fein, glass, r, NX, NZ, top, wood, vh, brick)
	# Tür (offen, Angel links) als eigenes Teil: Bretter mit Eisenbändern
	var eis := Color(0.2, 0.2, 0.22)
	for a in 8:
		for j in 18:
			var bt := wood.lightened([0.16, 0.10, 0.20, 0.13][a / 2]).darkened(0.12 if a % 2 == 0 else 0.0)   # Bretter mit Fuge
			if absi((a / 2 * 92837111) ^ (j * 689287499)) % 17 == 0: bt = bt.darkened(0.2)   # Astloch
			for q in 2: door[Vector3i(a, j, q)] = bt
	for j in range(3, 15): door[Vector3i(int(round(lerpf(0.0, 7.0, float(j - 3) / 11.0))), j, 2)] = wood.lightened(0.04)   # Strebe innen (Z-Tür)
	for j in [3, 14]:
		for a in 8: door[Vector3i(a, j, 2)] = wood.lightened(0.04)   # Riegel innen
		for a in 7: door[Vector3i(a, j, -1)] = eis   # Langband außen mit Nägeln
		door[Vector3i(0, j + 1, -1)] = eis; door[Vector3i(0, j - 1, -1)] = eis
		for a in [2, 4, 6]: door[Vector3i(a, j, -2)] = Color(0.32, 0.31, 0.3)
	for q in [-1, 2]: door[Vector3i(6, 8, q)] = eis; door[Vector3i(6, 10, q)] = eis
	door[Vector3i(6, 9, -2)] = Color(0.3, 0.29, 0.28); door[Vector3i(6, 7, -2)] = Color(0.3, 0.29, 0.28); door[Vector3i(6, 9, 3)] = Color(0.3, 0.29, 0.28)   # Ring und Riegelgriff
	for i in range(-1, 9):
		for o in range(0, 3): fein[_aussen(NX, NZ, 0, 3 + i, -1, o)] = stone.darkened(0.05 if (i + o) % 3 == 0 else 0.0)   # Trittstein vor der Tür
	var inn := _innen(r, NX, NZ, fl, holes, vh, wood)
	return [Vox.mesh_from(v, S, mat), Vox.mesh_from(glass, S, glow) if not glass.is_empty() else null, Vox.mesh_from(door, S * 0.5, mat),
		Vox.mesh_from(fein, S * 0.5, mat), Vox.mesh_from(inn[0], S * 0.5, innen), Vox.mesh_from(inn[1], S * 0.5, scheibe), Vox.mesh_from(_mit(fern, glass), S, glow)]   # Fern-Scheiben tragen die Giebelfenster mit → ab 20 m ein Zeichenaufruf weniger

static func _mit(a: Dictionary, b: Dictionary) -> Dictionary:
	var c := a.duplicate(); c.merge(b); return c

# ---------- Feine Schicht (0,125 m) ----------
## Feine Zelle vor der Wand: Seite s, a = entlang, j = Höhe, out = Abstand nach außen (0 = direkt auf der Wand)
static func _aussen(NX: int, NZ: int, s: int, a: int, j: int, out: int) -> Vector3i:
	match s:
		0: return Vector3i(a, j, 2 * NZ + out)
		1: return Vector3i(2 * NX - 1 - a, j, -1 - out)
		2: return Vector3i(-1 - out, j, a)
		_: return Vector3i(2 * NX + out, j, 2 * NZ - 1 - a)

static func _strebe(f: Dictionary, NX: int, NZ: int, s: int, a: int, j: int, steigt: bool, wood: Color) -> void:
	for u in 2:
		for d in range(-1, 2):
			f[_aussen(NX, NZ, s, a * 2 + u, j * 2 + (u if steigt else 1 - u) + d, 0)] = wood.lightened(0.03)

## Fenster: Rahmen, Sprossen, schmale Läden mit Lamellen, Fensterbank, darunter manchmal ein Blumenkasten. Öffnung 8 × 10 Zellen ab (a, y)
static func _fenster(f: Dictionary, r: RandomNumberGenerator, NX: int, NZ: int, s: int, a: int, y: int, shut: Color, wood: Color, blumen: bool) -> void:
	var hell := wood.lightened(0.22)
	for i in range(-1, 9):
		for j in range(-1, 11):
			var rand := i == -1 or i == 8 or j == -1 or j == 10
			if rand or j == 6: f[_aussen(NX, NZ, s, a + i, y + j, 0)] = hell if rand else hell.darkened(0.1)   # nur ein Kämpfer quer: man sieht durch (vorher 6 Felder)
	for i in [-4, -3, -2, 9, 10, 11]:
		for j in 10:
			var innen: bool = i in [-3, 10] and j > 0 and j < 9
			var sw := shut.lerp(Color(0.5, 0.47, 0.42), 0.18 + 0.12 * float((i * 7 + j * 3) % 4) / 3.0)   # verwittert: Farbe abgeblättert, je Brett anders
			if not innen and (j == 1 or j == 8) and i in [-4, 11]: sw = Color(0.2, 0.2, 0.22)   # Eisenband
			f[_aussen(NX, NZ, s, a + i, y + j, 0)] = sw.darkened(0.22 if j % 2 == 0 else 0.05) if innen else sw
			if not innen: f[_aussen(NX, NZ, s, a + i, y + j, 1)] = Color(0.22, 0.22, 0.24) if (j == 1 or j == 8) else sw.lightened(0.05).darkened(0.1 if (i + 9) % 2 == 0 else 0.0)
	for i in range(-2, 10):
		for o in 2: f[_aussen(NX, NZ, s, a + i, y - 2, o)] = hell.darkened(0.06)
	if not blumen or r.randf() < 0.4: return
	var kc := wood.lightened(0.12); var bl: Color = [Color(0.86, 0.26, 0.28), Color(0.94, 0.78, 0.30), Color(0.93, 0.90, 0.95), Color(0.66, 0.42, 0.78)][r.randi() % 4]
	for i in range(-1, 9):
		for o in range(1, 3):
			for j in [-2, -1]: f[_aussen(NX, NZ, s, a + i, y + j, o)] = kc.darkened(0.08 if i % 3 == 0 else 0.0)
			var g := Color(0.30, 0.50, 0.24).darkened(r.randf_range(0.0, 0.15))
			f[_aussen(NX, NZ, s, a + i, y, o)] = g
			if r.randf() < 0.45: f[_aussen(NX, NZ, s, a + i, y + 1, o)] = bl if r.randf() < 0.75 else g
		if r.randf() < 0.3: f[_aussen(NX, NZ, s, a + i, y - 1, 3)] = Color(0.32, 0.52, 0.25)   # hängt über

## Türrahmen, Laterne, Balkenköpfe unter der Traufe, Efeu
static func _zier(f: Dictionary, glass: Dictionary, r: RandomNumberGenerator, NX: int, NZ: int, top: int, wood: Color, vh: Dictionary, brick: bool) -> void:
	var hell := wood.lightened(0.18); var eisen := Color(0.24, 0.24, 0.26)
	for j in 19:
		for i in [2, 3, 12, 13]: f[_aussen(NX, NZ, 0, i, j, 0)] = hell
	for i in range(1, 15):
		for o in 2: f[_aussen(NX, NZ, 0, i, 18, o)] = hell.darkened(0.08); f[_aussen(NX, NZ, 0, i, 19, o)] = hell
	# Laterne rechts neben der Tür: Glaswürfel leuchtet nachts mit den Fenstern
	glass[Vector3i(7, 7, NZ)] = Color(1.0, 0.8, 0.4)
	for i in 2:
		for o in 2: f[_aussen(NX, NZ, 0, 14 + i, 16, o)] = eisen; f[_aussen(NX, NZ, 0, 14 + i, 13, o)] = eisen
	f[_aussen(NX, NZ, 0, 14, 17, 0)] = eisen
	if not vh.is_empty(): return
	for s in [2, 3]:   # Balkenköpfe unter dem Dachüberstand
		for a in range(3, 2 * NZ - 3, 6):
			for u in 2:
				for o in 3: f[_aussen(NX, NZ, s, a + u, 2 * top - 3, o)] = wood.lightened(0.06)
				for o in 2: f[_aussen(NX, NZ, s, a + u, 2 * top - 4, o)] = wood
	if r.randf() < 0.4:   # Efeu an einer Ecke
		var s: int = [1, 2, 3][r.randi() % 3]; var L := 2 * (NX if s == 1 else NZ)
		for st in 4:
			var a := r.randi_range(0, 5); var h := r.randi_range(10, 2 * mini(top, 14) - 4)
			for j in range(-4, h):
				a = clampi(a + r.randi_range(-1, 1), 0, 9)
				for q in [[0, 0], [1, 0], [0, 1]]:
					if r.randf() < 0.8 - 0.4 * j / h: f[_aussen(NX, NZ, s, L - 1 - a - q[0], j + q[1], 0)] = Color(0.26, 0.42, 0.20).lerp(Color(0.40, 0.54, 0.26), r.randf())

## Innenraum: Dielen, verputzte Wände mit Holzsockel, Fenster- und Türlaibung, Decke mit Balken → [Wände, Scheiben]
static func _innen(r: RandomNumberGenerator, NX: int, NZ: int, fl: int, holes: Dictionary, vh: Dictionary, wood: Color) -> Array:
	var v := {}; var gl := {}
	var putz: Color = Color(0.86, 0.80, 0.69) if vh.is_empty() else (vh["putz"] as Color).lerp(Color(0.88, 0.83, 0.74), 0.4)
	var holz := Color(0.52, 0.38, 0.26); var hell := Color(0.62, 0.47, 0.33); var X := 2 * NX; var Z := 2 * NZ; var H := 2 * ROW
	for x in range(2, X - 2):
		for z in range(2, Z - 2):   # Dielen mit versetzten Stößen
			var br := x / 2; var st := (z + br * 7) / 14
			v[Vector3i(x, -1, z)] = Color(0.55, 0.41, 0.28).darkened([0.0, 0.07, 0.03, 0.10][(br * 3 + st * 5) % 4] + (0.07 if (z + br * 7) % 14 == 0 else 0.0))
	for i in range(4, 12): v[Vector3i(i, -1, Z - 2)] = hell; v[Vector3i(i, -1, Z - 1)] = hell   # Schwelle
	for s in 4:
		var L := X if s < 2 else Z
		for lv in fl + 1:
			for a in range(2, L - 2):
				var feld := a / 16; var fa := a % 16; var art: String = holes.get([s, feld, lv], "")
				for j in H:
					if lv == fl and j >= H - 1: continue
					# Kalkputz: weiche Flecken in zwei Größen, über dem Sockel und unter der Decke etwas dunkler
					var pf := absi(((a / 6 + s * 17) * 73856093) ^ ((j / 5 + lv * 7) * 19349663)) % 6; var pk := absi((a * 2654435761) ^ (j * 40503)) % 9
					var c := putz.darkened([0.0, 0.03, -0.02, 0.05, 0.01, -0.03][pf] + (0.03 if pk == 0 else 0.0))
					if j >= 9 and j < 11: c = c.darkened(0.04)
					if j >= H - 3: c = c.darkened(0.05)
					if j < 8: c = holz.darkened([0.0, 0.05, -0.03, 0.08][(a / 3) % 4] + (0.1 if a % 3 == 0 else 0.0))   # Sockelbretter mit Fuge
					if j == 0 or j == 8: c = hell
					if vh.is_empty() and art == "" and (fa == 0 or fa == 15) and j > 8: c = holz.darkened(0.04 if fa == 0 else 0.1)   # Fachwerkständer innen sichtbar
					if vh.is_empty() and j == H - 2: c = holz.darkened(0.12)   # Rähm unter der Decke
					if art == "tuer":
						if fa >= 4 and fa < 12 and j < 18: continue
						if fa in [3, 12] and j < 19 or (j == 18 and fa >= 3 and fa < 13): c = hell
					var p: Vector3i = [Vector3i(a, 0, Z - 3), Vector3i(X - 1 - a, 0, 2), Vector3i(2, 0, a), Vector3i(X - 3, 0, Z - 1 - a)][s]; p.y = lv * H + j
					if art == "fenster":
						if fa >= 4 and fa < 12 and j >= 8 and j < 18:
							gl[p] = Color(1, 1, 1); continue   # Sprossen sitzen nur außen, sonst sieht man kaum hinaus
						elif fa >= 3 and fa < 13 and j >= 7 and j < 19: c = hell
					v[p] = c
	var yd := (fl + 1) * H
	for x in range(2, X - 2):
		for z in range(2, Z - 2):
			v[Vector3i(x, yd - 1, z)] = Color(0.46, 0.34, 0.24).darkened(0.08 if (z / 3) % 2 == 0 else 0.0)
			if z % 8 in [4, 5]: v[Vector3i(x, yd - 2, z)] = holz.darkened(0.16); v[Vector3i(x, yd - 3, z)] = holz.darkened(0.2)
	return [v, gl]
