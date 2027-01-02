extends RefCounted
## Eigene Bewegungen für die Web-Figuren (pk), die es als Clip nicht gibt: Schleichen und leises Ausschalten.
## Erzeugt beim ersten Gebrauch aus einem vorhandenen Clip (Grundbewegung) plus Knochen-Drehungen im Figurenraum:
##   x = nach vorn kippen (Wirbelsäule) bzw. Glied nach hinten schwingen (hängende Arme/Beine: −x = nach vorn)
##   y = nach links drehen, z = nach rechts neigen. Winkel in Grad, Hüfte als Anteil der Hüfthöhe.
## Zwischen den Schlüsseln weich (smoothstep), 30 Bilder pro Sekunde.

const FPS := 30.0
const TREFF := 0.42   # Treffer-Zeitpunkt der eigenen Hiebe (Länge 1 s)

## Clip → [Grund-Clip, Länge (0 = wie Grund), Schleife, Schlüssel]
## Schlüssel: Knochen → [[Zeit, Vector3 Grad], …]; "_hip" → [[Zeit, Vector3(seitlich, hoch, vor) als Anteil der Hüfthöhe]]
const CROUCH_LEG := {"thighL": Vector3(-38, 0, 0), "thighR": Vector3(-38, 0, 0), "shinL": Vector3(66, 0, 0), "shinR": Vector3(66, 0, 0),
	"footL": Vector3(-28, 0, 0), "footR": Vector3(-28, 0, 0)}

## Arme bereit vor dem Körper (geduckt)
const READY := {"upper_armL": [[0.0, Vector3(0.45, -0.7, 0.45)]], "upper_armR": [[0.0, Vector3(-0.45, -0.7, 0.45)]],
	"forearmL": [[0.0, Vector3(-0.1, 0.05, 1.0)]], "forearmR": [[0.0, Vector3(0.1, 0.05, 1.0)]]}

static func _clips() -> Dictionary:
	var c := {}
	# Geduckter Gang: Gehen + tiefe Hüfte, Knie gebeugt, Oberkörper vor, Kopf aufrecht, Hände vorn bereit
	var sw := {"_hip": [[0.0, Vector3(0, -0.13, 0)]], "spine001": [[0.0, Vector3(14, 0, 0)]], "spine002": [[0.0, Vector3(9, 0, 0)]],
		"spine003": [[0.0, Vector3(6, 0, 0)]], "spine005": [[0.0, Vector3(-14, 0, 0)]], "spine006": [[0.0, Vector3(-8, 0, 0)]],}
	sw["aim"] = READY
	for k in CROUCH_LEG: sw[k] = [[0.0, CROUCH_LEG[k]]]
	c["sneak_walk"] = ["walk", 0.0, true, sw]
	# Geduckt stehen: noch tiefer, leicht atmend
	var si := {"_hip": [[0.0, Vector3(0, -0.24, 0)], [1.25, Vector3(0, -0.255, 0)], [2.5, Vector3(0, -0.24, 0)]],
		"spine001": [[0.0, Vector3(20, 0, 0)]], "spine002": [[0.0, Vector3(10, 0, 0)]], "spine003": [[0.0, Vector3(6, 0, 0)], [1.25, Vector3(9, 0, 0)], [2.5, Vector3(6, 0, 0)]],
		"spine005": [[0.0, Vector3(-20, 0, 0)]], "spine006": [[0.0, Vector3(-10, 0, 0)]],
		"thighL": [[0.0, Vector3(-62, 0, -6)]], "thighR": [[0.0, Vector3(-30, 0, 6)]], "shinL": [[0.0, Vector3(100, 0, 0)]], "shinR": [[0.0, Vector3(80, 0, 0)]],
		"footL": [[0.0, Vector3(-38, 0, 0)]], "footR": [[0.0, Vector3(-50, 0, 0)]]}
	si["aim"] = READY
	c["sneak_idle"] = ["idle", 2.5, true, si]
	# Ausschalten – Angreifer, 0,32 m hinter dem Opfer (kurze Comic-Arme!): aus der Hocke hoch, linke Hand packt den Rücken/
	# die Schulter, rechte Hand holt mit dem Messer aus und sticht in den unteren Rücken, hält, zieht zurück, geht wieder in die Hocke
	var A := {
		"_hip": [[0.0, Vector3(0, -0.24, 0)], [0.2, Vector3(0, 0.05, 0.06)], [0.38, Vector3(0, 0.07, 0.04)], [0.52, Vector3(0, 0.02, 0.05)], [0.85, Vector3(0, 0.0, 0.04)], [1.15, Vector3(0, -0.06, 0.02)], [1.7, Vector3(0, -0.24, 0)]],
		"spine001": [[0.0, Vector3(20, 0, 0)], [0.2, Vector3(4, 0, 0)], [0.38, Vector3(-8, 6, 0)], [0.52, Vector3(26, -4, 0)], [0.85, Vector3(28, -4, 0)], [1.15, Vector3(14, 0, 0)], [1.7, Vector3(20, 0, 0)]],
		"spine003": [[0.0, Vector3(6, 0, 0)], [0.38, Vector3(-6, 4, 0)], [0.52, Vector3(12, -4, 0)], [1.15, Vector3(6, 0, 0)], [1.7, Vector3(6, 0, 0)]],
		"spine005": [[0.0, Vector3(-20, 0, 0)], [0.2, Vector3(-14, 0, 0)], [0.38, Vector3(-18, 0, 0)], [0.52, Vector3(-4, 0, 0)], [1.15, Vector3(-10, 0, 0)], [1.7, Vector3(-20, 0, 0)]],
		# linke Hand drückt auf den Rücken des Opfers
		"handL": [[0.0, Vector3(0, 0, 0)], [0.2, Vector3(-40, 0, 0)], [0.85, Vector3(-40, 0, 0)], [1.15, Vector3(0, 0, 0)]],
		# rechte Hand: Messer hoch über den Kopf, Stich von oben in die Schulter, halten, herausziehen
		"thighL": [[0.0, Vector3(-62, 0, -6)], [0.2, Vector3(-22, 0, -4)], [0.85, Vector3(-22, 0, -4)], [1.25, Vector3(-44, 0, -6)], [1.7, Vector3(-62, 0, -6)]],
		"thighR": [[0.0, Vector3(-30, 0, 6)], [0.2, Vector3(16, 0, 4)], [0.85, Vector3(14, 0, 4)], [1.25, Vector3(-12, 0, 6)], [1.7, Vector3(-30, 0, 6)]],
		"shinL": [[0.0, Vector3(100, 0, 0)], [0.2, Vector3(22, 0, 0)], [0.85, Vector3(24, 0, 0)], [1.25, Vector3(70, 0, 0)], [1.7, Vector3(100, 0, 0)]],
		"shinR": [[0.0, Vector3(80, 0, 0)], [0.2, Vector3(6, 0, 0)], [0.85, Vector3(8, 0, 0)], [1.25, Vector3(46, 0, 0)], [1.7, Vector3(80, 0, 0)]],
		"footL": [[0.0, Vector3(-38, 0, 0)], [0.2, Vector3(20, 0, 0)], [0.85, Vector3(18, 0, 0)], [1.25, Vector3(-26, 0, 0)], [1.7, Vector3(-38, 0, 0)]],
		"footR": [[0.0, Vector3(-50, 0, 0)], [0.2, Vector3(-4, 0, 0)], [1.25, Vector3(-34, 0, 0)], [1.7, Vector3(-50, 0, 0)]]}
	A["aim"] = {
		"upper_armL": [[0.0, Vector3(0.45, -0.7, 0.45)], [0.2, Vector3(0.12, -0.1, 1.0)], [0.85, Vector3(0.1, -0.12, 1.0)], [1.2, Vector3(0.4, -0.6, 0.5)], [1.7, Vector3(0.45, -0.7, 0.45)]],
		"forearmL": [[0.0, Vector3(-0.1, 0.05, 1.0)], [0.2, Vector3(-0.2, 0.15, 1.0)], [0.85, Vector3(-0.2, 0.1, 1.0)], [1.7, Vector3(-0.1, 0.05, 1.0)]],
		"upper_armR": [[0.0, Vector3(-0.45, -0.7, 0.45)], [0.2, Vector3(-0.25, 0.95, -0.1)], [0.38, Vector3(-0.2, 0.9, -0.38)], [0.52, Vector3(-0.15, -0.1, 1.0)], [0.85, Vector3(-0.15, -0.12, 1.0)], [1.05, Vector3(-0.3, 0.4, 0.8)], [1.35, Vector3(-0.45, -0.6, 0.5)], [1.7, Vector3(-0.45, -0.7, 0.45)]],
		"forearmR": [[0.0, Vector3(0.1, 0.05, 1.0)], [0.2, Vector3(-0.05, 0.9, 0.45)], [0.38, Vector3(-0.05, 1.0, 0.1)], [0.52, Vector3(0.1, -0.7, 0.7)], [0.85, Vector3(0.1, -0.72, 0.68)], [1.05, Vector3(0.0, 0.3, 1.0)], [1.35, Vector3(0.1, 0.0, 1.0)], [1.7, Vector3(0.1, 0.05, 1.0)]]}
	c["td_att"] = ["idle", 1.7, false, A]
	# Ausschalten – Opfer: Hand im Rücken (zuckt, Kopf hoch), Stich (bäumt sich, Arme schnellen zur Seite), erschlafft, sackt auf die Knie
	var V := {
		"_hip": [[0.0, Vector3(0, 0, 0)], [0.2, Vector3(0, 0.01, 0.02)], [0.52, Vector3(0, 0.03, 0.05)], [0.8, Vector3(0, -0.04, 0.03)], [1.2, Vector3(0, -0.44, 0.06)], [1.6, Vector3(0, -0.48, 0.1)],
			[1.95, Vector3(0, -0.66, 0.45)], [2.3, Vector3(0, -0.8, 0.62)]],
		"spine001": [[0.0, Vector3(0, 0, 0)], [0.2, Vector3(-6, 0, 0)], [0.52, Vector3(-22, -4, 0)], [0.8, Vector3(-10, 0, 0)], [1.2, Vector3(16, 0, 0)], [1.6, Vector3(28, 0, 0)], [1.95, Vector3(62, 0, 0)], [2.3, Vector3(84, 0, 4)]],
		"spine003": [[0.0, Vector3(0, 0, 0)], [0.52, Vector3(-12, 0, 0)], [1.2, Vector3(10, 0, 0)], [1.6, Vector3(16, 0, 0)], [2.3, Vector3(4, 0, 0)]],
		"spine005": [[0.0, Vector3(0, 0, 0)], [0.2, Vector3(-14, 0, 0)], [0.52, Vector3(-34, 0, 4)], [0.8, Vector3(-12, 0, 4)], [1.2, Vector3(24, 0, 10)], [1.6, Vector3(34, 0, 14)], [1.95, Vector3(10, 20, 10)], [2.3, Vector3(-30, 45, 8)]],
		"thighL": [[0.0, Vector3(0, 0, 0)], [0.52, Vector3(-4, 0, 0)], [0.8, Vector3(-12, 0, 0)], [1.2, Vector3(-4, 0, -4)], [1.6, Vector3(-2, 0, -6)], [1.95, Vector3(30, 0, -6)], [2.3, Vector3(78, 0, -8)]],
		"thighR": [[0.0, Vector3(0, 0, 0)], [0.52, Vector3(2, 0, 0)], [0.8, Vector3(-8, 0, 0)], [1.2, Vector3(-6, 0, 4)], [1.6, Vector3(-4, 0, 6)], [1.95, Vector3(28, 0, 6)], [2.3, Vector3(80, 0, 10)]],
		"shinL": [[0.0, Vector3(0, 0, 0)], [0.8, Vector3(26, 0, 0)], [1.2, Vector3(92, 0, 0)], [1.6, Vector3(94, 0, 0)], [1.95, Vector3(60, 0, 0)], [2.3, Vector3(14, 0, 0)]],
		"shinR": [[0.0, Vector3(0, 0, 0)], [0.8, Vector3(20, 0, 0)], [1.2, Vector3(90, 0, 0)], [1.6, Vector3(92, 0, 0)], [1.95, Vector3(56, 0, 0)], [2.3, Vector3(20, 0, 0)]],
		"footL": [[0.0, Vector3(0, 0, 0)], [0.8, Vector3(-8, 0, 0)], [1.2, Vector3(40, 0, 0)], [1.6, Vector3(44, 0, 0)], [2.3, Vector3(30, 0, 0)]],
		"footR": [[0.0, Vector3(0, 0, 0)], [0.8, Vector3(-6, 0, 0)], [1.2, Vector3(40, 0, 0)], [1.6, Vector3(44, 0, 0)], [2.3, Vector3(34, 0, 0)]]}
	V["aim"] = {   # Ruhe → Hände fahren zur Schulter (gepackt) → Stich: Arme zur Seite gerissen → erschlafft → liegt, Arme vorn ausgestreckt
		"upper_armL": [[0.0, Vector3(0.3, -0.95, 0.05)], [0.2, Vector3(0.6, 0.0, 0.55)], [0.52, Vector3(0.9, 0.25, 0.35)], [0.8, Vector3(0.6, -0.5, 0.35)], [1.2, Vector3(0.2, -0.98, 0.1)], [1.6, Vector3(0.15, -0.98, 0.2)], [2.0, Vector3(0.4, -0.6, 0.7)], [2.3, Vector3(0.45, -0.1, 0.9)]],
		"forearmL": [[0.0, Vector3(0.1, -0.95, 0.2)], [0.2, Vector3(-0.55, 0.6, 0.3)], [0.52, Vector3(0.5, 0.75, 0.4)], [0.8, Vector3(0.3, -0.6, 0.6)], [1.2, Vector3(0.05, -0.98, 0.1)], [1.6, Vector3(0.05, -0.95, 0.3)], [2.3, Vector3(0.2, -0.2, 1.0)]],
		"upper_armR": [[0.0, Vector3(-0.3, -0.95, 0.05)], [0.2, Vector3(-0.6, 0.0, 0.55)], [0.52, Vector3(-0.9, 0.25, 0.35)], [0.8, Vector3(-0.6, -0.5, 0.35)], [1.2, Vector3(-0.2, -0.98, 0.1)], [1.6, Vector3(-0.15, -0.98, 0.2)], [2.0, Vector3(-0.5, -0.7, 0.3)], [2.3, Vector3(-0.7, -0.4, -0.2)]],
		"forearmR": [[0.0, Vector3(-0.1, -0.95, 0.2)], [0.2, Vector3(0.55, 0.6, 0.3)], [0.52, Vector3(-0.5, 0.75, 0.4)], [0.8, Vector3(-0.3, -0.6, 0.6)], [1.2, Vector3(-0.05, -0.98, 0.1)], [1.6, Vector3(-0.05, -0.95, 0.3)], [2.3, Vector3(-0.3, -0.3, -0.9)]]}
	c["td_vic"] = ["idle", 2.3, false, V]
	# Speerstoß: Speer rechts an der Hüfte bereit, Ellbogen zurück ausholen, Oberkörper dreht ein und der Arm stößt gerade nach vorn, Ausfallschritt links
	var S := {
		"_hip": [[0.0, Vector3(0, -0.04, 0)], [0.28, Vector3(0, -0.06, -0.03)], [0.46, Vector3(0, -0.09, 0.1)], [0.62, Vector3(0, -0.09, 0.1)], [0.9, Vector3(0, -0.04, 0)]],
		"spine001": [[0.0, Vector3(6, 0, 0)], [0.28, Vector3(2, -14, 0)], [0.46, Vector3(14, 14, 0)], [0.62, Vector3(14, 14, 0)], [0.9, Vector3(6, 0, 0)]],
		"spine003": [[0.0, Vector3(2, 0, 0)], [0.28, Vector3(0, -10, 0)], [0.46, Vector3(6, 10, 0)], [0.62, Vector3(6, 10, 0)], [0.9, Vector3(2, 0, 0)]],
		"spine005": [[0.0, Vector3(-6, 0, 0)], [0.46, Vector3(-14, -12, 0)], [0.62, Vector3(-14, -12, 0)], [0.9, Vector3(-6, 0, 0)]],
		"thighL": [[0.0, Vector3(-10, 0, 0)], [0.28, Vector3(-8, 0, 0)], [0.46, Vector3(-34, 0, 0)], [0.62, Vector3(-34, 0, 0)], [0.9, Vector3(-10, 0, 0)]],
		"shinL": [[0.0, Vector3(14, 0, 0)], [0.46, Vector3(30, 0, 0)], [0.62, Vector3(30, 0, 0)], [0.9, Vector3(14, 0, 0)]],
		"thighR": [[0.0, Vector3(8, 0, 0)], [0.46, Vector3(18, 0, 0)], [0.62, Vector3(18, 0, 0)], [0.9, Vector3(8, 0, 0)]],
		"shinR": [[0.0, Vector3(10, 0, 0)], [0.46, Vector3(16, 0, 0)], [0.9, Vector3(10, 0, 0)]]}
	S["aim"] = {
		"upper_armR": [[0.0, Vector3(-0.5, -0.8, 0.2)], [0.28, Vector3(-0.8, -0.35, -0.5)], [0.46, Vector3(-0.12, -0.08, 1.0)], [0.62, Vector3(-0.12, -0.08, 1.0)], [0.9, Vector3(-0.5, -0.8, 0.2)]],
		"forearmR": [[0.0, Vector3(-0.1, -0.05, 1.0)], [0.28, Vector3(-0.3, 0.0, 1.0)], [0.46, Vector3(0.0, -0.02, 1.0)], [0.62, Vector3(0.0, -0.02, 1.0)], [0.9, Vector3(-0.1, -0.05, 1.0)]],
		"upper_armL": [[0.0, Vector3(0.35, -0.6, 0.7)], [0.28, Vector3(0.3, -0.5, 0.8)], [0.46, Vector3(0.25, -0.35, 0.9)], [0.9, Vector3(0.35, -0.6, 0.7)]],
		"forearmL": [[0.0, Vector3(-0.3, 0.05, 1.0)], [0.46, Vector3(-0.35, 0.1, 1.0)], [0.9, Vector3(-0.3, 0.05, 1.0)]]}
	c["spear_stoss"] = ["idle", 0.9, false, S]
	# Hiebe (Besitzer 02.01.): einhändig und zweihändig je rechts, Rückhand und von oben, zweihändig alle drei. Länge 1 s, Treffer bei TREFF
	# Zeile: Armziele zu den Zeiten 0 · Ausholen · Treffer · Nachschwingen · 1 → [Oberarm R, Unterarm R, Oberarm L, Unterarm L], dazu Oberkörper (Beugen, Drehen)
	var bereit := [Vector3(-0.45, -0.75, 0.35), Vector3(0.05, -0.1, 1.0), Vector3(0.4, -0.75, 0.45), Vector3(-0.1, 0.0, 1.0), Vector2(4, 0)]
	var bz := [Vector3(-0.30, -0.65, 0.7), Vector3(0.35, 0.05, 0.95), Vector3(0.25, -0.6, 0.75), Vector3(-0.55, 0.05, 0.85), Vector2(6, 0)]
	var H := {
		"hieb0": [bereit, [Vector3(-0.75, 0.40, 0.05), Vector3(-0.25, 0.9, -0.15), Vector3(0.35, -0.4, 0.85), Vector3(-0.2, 0.1, 1.0), Vector2(-4, -34)],
			[Vector3(-0.15, -0.05, 1.0), Vector3(0.10, -0.08, 1.0), Vector3(0.6, -0.55, 0.3), Vector3(0.2, -0.25, 0.9), Vector2(14, 4)], [Vector3(0.35, -0.45, 0.82), Vector3(0.78, -0.35, 0.5), Vector3(0.7, -0.6, -0.1), Vector3(0.3, -0.3, 0.85), Vector2(16, 34)], bereit],
		"hieb1": [bereit, [Vector3(0.45, 0.05, 0.9), Vector3(0.9, 0.45, 0.15), Vector3(0.6, -0.5, 0.2), Vector3(0.2, -0.3, 0.9), Vector2(4, 34)],
			[Vector3(-0.15, -0.05, 1.0), Vector3(-0.05, 0.0, 1.0), Vector3(0.7, -0.5, 0.0), Vector3(0.3, -0.3, 0.8), Vector2(12, -6)], [Vector3(-0.9, -0.15, 0.35), Vector3(-0.95, 0.0, 0.3), Vector3(0.7, -0.6, -0.2), Vector3(0.3, -0.3, 0.8), Vector2(10, -34)], bereit],
		"hieb2": [bereit, [Vector3(-0.35, 0.95, 0.0), Vector3(-0.05, 0.9, -0.35), Vector3(0.35, -0.3, 0.85), Vector3(-0.2, 0.2, 1.0), Vector2(-12, 8)],
			[Vector3(-0.15, 0.1, 1.0), Vector3(0.05, -0.15, 1.0), Vector3(0.5, -0.6, 0.4), Vector3(0.1, -0.2, 0.95), Vector2(18, -4)], [Vector3(-0.1, -0.55, 0.85), Vector3(0.1, -0.75, 0.6), Vector3(0.55, -0.7, -0.1), Vector3(0.2, -0.3, 0.9), Vector2(32, -6)], bereit],
		"zwei0": [bz, [Vector3(-0.75, 0.45, 0.15), Vector3(-0.1, 0.85, -0.2), Vector3(-0.15, 0.25, 0.95), Vector3(-0.85, 0.5, 0.1), Vector2(-4, -34)],
			[Vector3(-0.1, -0.05, 1.0), Vector3(0.2, -0.1, 1.0), Vector3(0.1, -0.05, 1.0), Vector3(-0.3, -0.1, 0.95), Vector2(16, 4)], [Vector3(0.35, -0.5, 0.8), Vector3(0.7, -0.45, 0.4), Vector3(0.55, -0.5, 0.65), Vector3(0.3, -0.5, 0.8), Vector2(20, 36)], bz],
		"zwei1": [bz, [Vector3(0.3, 0.05, 0.95), Vector3(0.85, 0.45, 0.2), Vector3(0.7, 0.05, 0.6), Vector3(0.35, 0.7, 0.3), Vector2(0, 36)],
			[Vector3(-0.1, -0.05, 1.0), Vector3(0.2, 0.0, 1.0), Vector3(0.1, -0.05, 1.0), Vector3(-0.3, 0.0, 0.95), Vector2(12, -4)], [Vector3(-0.8, -0.2, 0.5), Vector3(-0.6, -0.1, 0.8), Vector3(-0.25, -0.35, 0.9), Vector3(-0.85, -0.1, 0.5), Vector2(12, -38)], bz],
		"zwei2": [bz, [Vector3(-0.3, 0.95, 0.15), Vector3(0.25, 0.85, -0.4), Vector3(0.3, 0.95, 0.15), Vector3(-0.3, 0.85, -0.4), Vector2(-16, 0)],
			[Vector3(-0.1, 0.05, 1.0), Vector3(0.2, -0.15, 1.0), Vector3(0.1, 0.05, 1.0), Vector3(-0.3, -0.15, 0.95), Vector2(20, 0)], [Vector3(-0.1, -0.65, 0.75), Vector3(0.25, -0.75, 0.6), Vector3(0.1, -0.65, 0.75), Vector3(-0.3, -0.75, 0.6), Vector2(38, 0)], bz]}
	var bf := [Vector3(-0.35, -0.55, 0.75), Vector3(0.3, 0.75, 0.6), Vector3(0.35, -0.55, 0.75), Vector3(-0.3, 0.75, 0.6), Vector2(6, 0)]
	var zur := [Vector3(0.55, -0.75, -0.35), Vector3(-0.15, 0.6, 0.75)]   # Linke zieht zurück, sonst verdeckt sie die Gerade
	H["punch_r"] = [bf, [Vector3(-0.6, -0.5, -0.45), Vector3(0.0, 0.25, 1.0), bf[2], bf[3], Vector2(2, -36)], [Vector3(0.0, 0.0, 1.0), Vector3(0.05, 0.0, 1.0), zur[0], zur[1], Vector2(16, 48)],
		[Vector3(-0.1, -0.25, 0.9), Vector3(0.1, 0.3, 0.95), zur[0], zur[1], Vector2(10, 26)], bf]   # rechte Gerade (der Web-Clip „punch“ schlägt links)
	for hn in H:
		var z := [0.0, 0.26, TREFF, 0.62, 1.0]; var k := {"_hip": [[0.0, Vector3(0, -0.04, 0)], [0.26, Vector3(0, -0.03, -0.04)], [TREFF, Vector3(0, -0.10, 0.20 if hn == "punch_r" else 0.10)], [0.62, Vector3(0, -0.11, 0.10)], [1.0, Vector3(0, -0.04, 0)]],
			"thighL": [[0.0, Vector3(-10, 0, 0)], [TREFF, Vector3(-32, 0, 0)], [0.62, Vector3(-32, 0, 0)], [1.0, Vector3(-10, 0, 0)]], "shinL": [[0.0, Vector3(14, 0, 0)], [TREFF, Vector3(32, 0, 0)], [0.62, Vector3(32, 0, 0)], [1.0, Vector3(14, 0, 0)]],
			"thighR": [[0.0, Vector3(8, 0, 0)], [TREFF, Vector3(18, 0, 0)], [1.0, Vector3(8, 0, 0)]], "shinR": [[0.0, Vector3(10, 0, 0)], [TREFF, Vector3(16, 0, 0)], [1.0, Vector3(10, 0, 0)]],
			"spine001": [], "spine003": [], "spine005": []}
		var ziel := {"upper_armR": [], "forearmR": [], "upper_armL": [], "forearmL": []}
		for i in 5:
			var q: Array = H[hn][i]; var b: Vector2 = q[4]
			k["spine001"].append([z[i], Vector3(b.x * 0.6, b.y * 0.55, 0)]); k["spine003"].append([z[i], Vector3(b.x * 0.4, b.y * 0.45, 0)]); k["spine005"].append([z[i], Vector3(-b.x * 0.7, -b.y * 0.8, 0)])   # Kopf bleibt beim Gegner
			for j in 4: ziel[["upper_armR", "forearmR", "upper_armL", "forearmL"][j]].append([z[i], q[j]])
		k["aim"] = ziel; c[hn] = ["idle", 1.0, false, k]
	# Blocken: linker Unterarm quer vor die Brust, Schild zeigt nach vorn, tiefer Stand, Kopf hinter dem Rand
	c["block"] = ["idle", 2.5, true, {"_hip": [[0.0, Vector3(0, -0.07, 0)]], "spine001": [[0.0, Vector3(10, -10, 0)]], "spine005": [[0.0, Vector3(-4, 10, 0)]],
		"thighL": [[0.0, Vector3(-26, 0, 0)]], "shinL": [[0.0, Vector3(30, 0, 0)]], "thighR": [[0.0, Vector3(12, 0, 0)]], "shinR": [[0.0, Vector3(16, 0, 0)]],
		"aim": {"upper_armL": [[0.0, Vector3(0.30, -0.35, 0.9)]], "forearmL": [[0.0, Vector3(-0.85, 0.35, 0.45)]]}}]
	return c

static var _cache := {}   # Figur → {Clip: Animation}

## Clips in die Bibliothek der Figur legen (einmal je Modell erzeugt)
static func has_clips(ch) -> bool:
	return ch != null and ch.anim != null and ch.anim.has_animation("spear_stoss")

static func install(ch) -> void:
	var ap: AnimationPlayer = ch.anim
	if ap == null or ch.skel == null: return
	var lib: AnimationLibrary = ap.get_animation_library("")
	if lib == null or lib.has_animation("spear_stoss"): return
	for b in ["spine", "spine005", "spine006", "toeL", "heel02L", "footL", "handL", "handR", "upper_armL", "forearmL", "upper_armR", "forearmR", "thighL", "shinL"]:
		if ch.skel.find_bone(b) < 0: return   # anderes Skelett (Skelette, Goblins): keine eigenen Clips
	var key := String(ch.skel.get_parent().scene_file_path) + str(ch.skel.get_bone_count())
	if not _cache.has(key):
		var made := {}
		var cl := _clips()
		for n in cl: made[n] = _make(ch.skel, lib.get_animation(String(cl[n][0])), float(cl[n][1]), bool(cl[n][2]), cl[n][3])
		_cache[key] = made
	for n in _cache[key]: lib.add_animation(n, _cache[key][n])

static func _ease(a: float) -> float: return a * a * (3.0 - 2.0 * a)

static func _at(keys: Array, t: float) -> Vector3:
	if t <= float(keys[0][0]): return keys[0][1]
	for i in range(1, keys.size()):
		if t <= float(keys[i][0]):
			var a := (t - float(keys[i - 1][0])) / maxf(float(keys[i][0]) - float(keys[i - 1][0]), 0.0001)
			return (keys[i - 1][1] as Vector3).lerp(keys[i][1], _ease(a))
	return keys.back()[1]

const CHILD := {"upper_armL": "forearmL", "forearmL": "handL", "upper_armR": "forearmR", "forearmR": "handR"}

static func _make(sk: Skeleton3D, base: Animation, length: float, loop: bool, keys: Dictionary) -> Animation:
	var aims: Dictionary = keys.get("aim", {})
	var L: float = length if length > 0.0 else base.length
	var n := sk.get_bone_count()
	# Figurenraum im Skelett: vorn = Zehe − Ferse, oben = Hals − Becken, links = linke − rechte Hand
	var g := func(b: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(b)).origin
	var up: Vector3 = (g.call("spine006") - g.call("spine")).normalized()
	var fwd: Vector3 = (g.call("toeL") - g.call("heel02L")); fwd = (fwd - up * fwd.dot(up)).normalized()
	var left: Vector3 = up.cross(fwd).normalized()
	if left.dot(g.call("handL") - g.call("handR")) < 0.0: left = -left
	var C := Basis(left, up, fwd)
	var hip_h: float = absf((g.call("spine") - g.call("footL")).dot(up))
	# Grundspuren je Knochen
	var rt := {}; var pt := {}
	for i in base.get_track_count():
		var bn := String(base.track_get_path(i)).get_slice(":", 1)
		if base.track_get_type(i) == Animation.TYPE_ROTATION_3D: rt[bn] = i
		elif base.track_get_type(i) == Animation.TYPE_POSITION_3D: pt[bn] = i
	var a := Animation.new(); a.length = L; a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var tr_r := {}; var tr_p := {}
	for b in n:
		var bn := sk.get_bone_name(b)
		if sk.get_bone_parent(b) >= 0 and not rt.has(bn) and not keys.has(bn) and not aims.has(bn): continue
		if bn in ["hand_r", "lowerarm_l"]: continue   # Zusatzknochen folgen ihren Eltern
		var ti := a.add_track(Animation.TYPE_ROTATION_3D); a.track_set_path(ti, NodePath("Skeleton3D:" + bn)); tr_r[b] = ti
		if pt.has(bn) or sk.get_bone_parent(b) < 0:
			var tp := a.add_track(Animation.TYPE_POSITION_3D); a.track_set_path(tp, NodePath("Skeleton3D:" + bn)); tr_p[b] = tp
	var frames := int(ceil(L * FPS))
	for f in frames + 1:
		var t: float = minf(float(f) / FPS, L)
		var bt: float = fmod(t, base.length) if loop or length <= 0.0 else 0.0   # Einzel-Clips: Grundhaltung = erstes Bild
		var glob: Array[Basis] = []; glob.resize(n)
		for b in n:
			var bn := sk.get_bone_name(b)
			var lr: Quaternion = base.rotation_track_interpolate(rt[bn], bt) if rt.has(bn) else sk.get_bone_rest(b).basis.get_rotation_quaternion()
			var lb := Basis(lr)
			var par := sk.get_bone_parent(b)
			var gp: Basis = glob[par] if par >= 0 else Basis.IDENTITY
			if keys.has(bn):
				var e: Vector3 = _at(keys[bn], t) * (PI / 180.0)
				var R: Basis = C * Basis.from_euler(e) * C.inverse()
				lb = (gp.inverse() * R * gp * lb).orthonormalized()
			if aims.has(bn):   # Glied absolut ausrichten: Richtung im Figurenraum (links, oben, vorn)
				var ax: Vector3 = sk.get_bone_rest(sk.find_bone(CHILD[bn])).origin.normalized()
				var d0: Vector3 = ((gp * lb) * ax).normalized()
				var d1: Vector3 = (C * _at(aims[bn], t)).normalized()
				if d0.cross(d1).length() > 0.0001:
					var R2 := Basis(Quaternion(d0, d1))
					lb = (gp.inverse() * R2 * gp * lb).orthonormalized()
			glob[b] = gp * lb
			if tr_r.has(b): a.rotation_track_insert_key(tr_r[b], t, lb.get_rotation_quaternion())
			if tr_p.has(b):
				var lp: Vector3 = base.position_track_interpolate(pt[bn], bt) if pt.has(bn) else sk.get_bone_rest(b).origin
				if par < 0 and keys.has("_hip"): lp += C * (_at(keys["_hip"], t) * Vector3(1, 1, 1) * hip_h)
				a.position_track_insert_key(tr_p[b], t, lp)
	return a
