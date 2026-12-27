extends RefCounted
## Häuser im Würfelstil (26.12.): Außenhülle aus 0,25-m-Würfeln – Steinsockel, Fachwerk oder Bruchstein, Fenster mit Läden,
## Tür, Giebel, gestuftes Dach (Stroh, Schindeln, Schiefer, Ziegel), Schornstein. Grundriss und Maße wie house.gd
## (Mitte = Ursprung, Tür vorn +Z im linken 2-m-Feld, Geschoss 3,25 m), damit Kollision, Einrichtung und Treppen passen.

const S := 0.25
const ROW := 13   # Würfelreihen je Geschoss
const PLASTER := [Color(0.86, 0.81, 0.70), Color(0.85, 0.77, 0.6), Color(0.78, 0.7, 0.58), Color(0.8, 0.78, 0.74), Color(0.83, 0.72, 0.62)]
const TIMBER := [Color(0.36, 0.25, 0.17), Color(0.30, 0.22, 0.16), Color(0.42, 0.3, 0.2)]
const STONE := [Color(0.58, 0.56, 0.52), Color(0.52, 0.51, 0.49), Color(0.62, 0.58, 0.51)]
const SHUTTER := [Color(0.25, 0.4, 0.3), Color(0.55, 0.22, 0.18), Color(0.28, 0.36, 0.52), Color(0.45, 0.33, 0.22)]
## Dach: [Name, Grundfarbe, Reihenmuster-Abdunklung]
const ROOFS := [["stroh", Color(0.74, 0.62, 0.38), 0.12], ["stroh", Color(0.68, 0.58, 0.38), 0.12], ["schindel", Color(0.46, 0.37, 0.29), 0.15], ["schiefer", Color(0.36, 0.38, 0.43), 0.12], ["ziegel", Color(0.6, 0.32, 0.24), 0.14]]

static func _j(r: RandomNumberGenerator, c: Color, a := 0.05) -> Color:
	var k := 1.0 + r.randf_range(-a, a); return Color(c.r * k, c.g * k, c.b * k)

## Füllt hn (house.gd-Knoten) mit der Würfelhülle; seed fest je Standort
static func build(hn: Node3D, seed: int) -> void:
	var w: int = hn.w; var d: int = hn.d
	var root := Node3D.new(); root.name = "VoxShell"; root.set_meta("nomerge", true); hn.add_child(root)
	var o := Vector3(-w / 2.0, 0, -d / 2.0)
	var mi := MeshInstance3D.new(); mi.name = "Wand"; mi.position = o; root.add_child(mi)
	var gi := MeshInstance3D.new(); gi.name = "Glas"; gi.material_override = hn.glow(); gi.position = o
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(gi)
	var di := MeshInstance3D.new(); di.name = "Tuer"
	di.position = Vector3(-w / 2.0 + 0.5, 0, d / 2.0); di.rotation_degrees.y = 100.0; root.add_child(di)   # nach innen offen (außen fällt das Gelände oft ab → Tür hätte geschwebt)
	Nah.add([mi, gi, di], _netze.bind(w, d, int(hn.floors), hn.style == "brick", seed, Vox.mat(), hn.glow(), Volk.von(hn)))

## Läuft im Hintergrund-Faden (nah.gd): nur feste Daten, keine Knoten
static func _netze(w: int, d: int, fl: int, brick: bool, seed: int, mat: Material, glow: Material, volk := "") -> Array:
	var r := RandomNumberGenerator.new(); r.seed = seed
	var NX := int(w / S); var NZ := int(d / S)
	var top := ROW * (fl + 1)
	var plaster: Color = PLASTER[r.randi() % PLASTER.size()]; var wood: Color = TIMBER[r.randi() % TIMBER.size()]
	var stone: Color = STONE[r.randi() % STONE.size()]; var shut: Color = SHUTTER[r.randi() % SHUTTER.size()]
	var roof: Array = ROOFS[r.randi() % ROOFS.size()]
	var vh := Volk.haus(volk, r)   # Völker bauen anders (volk.gd): eigene Farben, kein Fachwerk
	if not vh.is_empty(): plaster = vh["putz"]; wood = vh["holz"]; stone = vh["stein"]; shut = vh["laden"]; roof = vh["dach"]; brick = false
	var v := {}; var glass := {}; var door := {}
	var put := func(i: int, j: int, k: int, c: Color) -> void: v[Vector3i(i, j, k)] = c
	# Öffnungen: [Seite, Feld, Geschoss, "tuer"/"fenster"]
	var holes := {}
	var sides := [[2, NX], [0, NX], [1, NZ], [3, NZ]]   # 0 vorn (+Z), 1 hinten, 2 links (−X), 3 rechts (+X); Länge in Würfeln
	for lv in fl + 1:
		var nfx := w / 2; var nfz := d / 2
		holes[[0, 0, lv]] = "tuer" if lv == 0 else "fenster"
		if nfx > 1: holes[[0, nfx - 1, lv]] = "fenster"
		holes[[1, 0, lv]] = "fenster"
		holes[[2, nfz / 2, lv]] = "fenster"; holes[[3, nfz / 2, lv]] = "fenster"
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
				elif j == -1: put.call(i, j, k, _j(r, Color(0.5, 0.36, 0.24), 0.06).darkened(0.12 if i % 3 == 0 else 0.0))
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
					if jr == 6: v[g] = wood.darkened(0.1)   # Kämpfer
					else: glass[g] = Color(0.2, 0.24, 0.3)
					continue
				if brick:
					c = _j(r, stone, 0.06).darkened(0.12 if ((a + (j / 2) % 2 * 2) / 2 + j) % 3 == 0 else 0.0)
					if jr == 0: c = stone.darkened(0.15)
					if kind != "" and fa >= 1 and fa <= 6 and jr == (9 if kind == "tuer" else 9): c = wood   # Sturz
				else:
					c = _j(r, plaster, 0.03)
					var post := fa == 0 or a == L - 1   # ein Ständer je 2-m-Feld
					var beam := jr == 0 or jr == ROW - 1
					var brace := vh.is_empty() and kind == "" and (fa == jr or 8 - fa == jr) and jr > 0 and jr < 8 and fa > 0   # Andreaskreuz in Feldern ohne Öffnung
					if kind == "fenster" and (fa == 1 or fa == 6) and jr >= 3 and jr <= 9: post = true
					if kind == "tuer" and (fa == 1 or fa == 6) and jr <= 9: post = true   # Rahmen um Tür/Fenster
					if kind != "" and fa >= 1 and fa <= 6 and (jr == 9 or (jr == 3 and kind == "fenster")): beam = true
					if not vh.is_empty() and a > 0 and a < L - 1 and fa == 0: post = false   # nur Eckpfeiler
					if not vh.is_empty() and lv == 0 and jr < 4: c = _j(r, vh["sockel"], 0.04)
					if post or beam or brace: c = _j(r, wood, 0.05)
				put.call(at.call(s, a, j).x, j, at.call(s, a, j).z, c)
		# Läden und Fensterbank außen
		for lv in fl + 1:
			for field in L / 8:
				if holes.get([s, field, lv], "") != "fenster": continue
				var a0 := field * 8
				for jr in range(4, 9):
					for fa in [0, 1, 6, 7]:
						var g: Vector3i = at.call(s, a0 + fa, lv * ROW + jr, 1)
						v[g] = _j(r, shut, 0.05).darkened(0.15 if jr % 2 == 0 else 0.0)
				for fa in range(1, 7):
					var g: Vector3i = at.call(s, a0 + fa, lv * ROW + 3, 1)
					v[g] = wood.lightened(0.1)
					if r.randf() < 0.5 and lv == 0 and fa >= 2 and fa <= 5:   # Blumenkasten
						var f: Vector3i = at.call(s, a0 + fa, lv * ROW + 4, 1)
						v[f] = [Color(0.85, 0.25, 0.3), Color(0.95, 0.8, 0.3), Color(0.9, 0.9, 0.95), Color(0.3, 0.55, 0.25)][r.randi() % 4]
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
				var c := _j(r, rc, 0.06).darkened(rd if j % 2 == 0 else 0.0)
				if roof[0] == "stroh" and r.randf() < 0.15: c = c.lightened(0.1)
				if roof[0] == "schiefer" and (k + j) % 3 == 0: c = c.darkened(0.08)
				if roof[0] == "ziegel" and (k % 2 == 0): c = c.darkened(0.06)
				if outer <= 1.5: c = (rc.darkened(0.25) if roof[0] != "stroh" else rc.darkened(0.18))   # First
				put.call(i, j, k, c)
		rr += 1
	Volk.vordach(volk, v, r, NX, NZ, rc, top)
	# Schornstein hinten rechts
	var ci := NX - 5; var ck := 2
	var ch := NX / 2 + 3 if not flach else 7
	for j in range(top - 2, top + ch):
		for di in 2:
			for dk in 2:
				put.call(ci + di, j, ck + dk, _j(r, stone, 0.07).darkened(0.12 if j % 2 == 0 else 0.0))
	for di in range(-1, 3):
		for dk in range(-1, 3): put.call(ci + di, top + ch, ck + dk, stone.darkened(0.15))
	# Tür (offen, Angel links) als eigenes Teil
	for a in 4:
		for j in 9:
			door[Vector3i(a, j, 0)] = _j(r, wood.lightened(0.08), 0.04).darkened(0.15 if a == 1 or j == 2 or j == 6 else 0.0)
	door[Vector3i(3, 4, 1)] = Color(0.3, 0.3, 0.32)   # Griff
	return [Vox.mesh_from(v, S, mat), Vox.mesh_from(glass, S, glow) if not glass.is_empty() else null, Vox.mesh_from(door, S, mat)]
