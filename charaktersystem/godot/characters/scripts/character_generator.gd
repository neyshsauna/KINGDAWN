class_name CharacterGenerator
extends RefCounted
## Erzeugt aus Archetyp + Seed ein CharacterAppearance – gleicher Seed = gleiche Figur (Spielstände bleiben klein:
## nur Archetyp + Seed speichern). Keine Klone: Teile, Farben, Größe, Abnutzung und bei Banditen sogar die
## Asymmetrie (nur eine Schulterplatte, fremde Wappenfarben) werden je Seed anders gewählt.
##
## Daten statt Code: neue Archetypen = neuer Eintrag in ARCHETYPES. Ein Slot-Eintrag ist eine Liste
## [[Teil, Gewicht], …]; Teil "" = nichts. Fehlt ein Teil im Rig, wird es übersprungen (Teil-Sets dürfen wachsen).

# ------------------------------------------------------------------ Farb-Paletten
const SKIN_TONES := [Color(0.96, 0.8, 0.68), Color(0.9, 0.7, 0.56), Color(0.82, 0.6, 0.45), Color(0.68, 0.47, 0.32),
	Color(0.52, 0.34, 0.22), Color(0.38, 0.24, 0.15)]
const HAIR_COLORS := [Color(0.08, 0.06, 0.05), Color(0.22, 0.13, 0.07), Color(0.4, 0.24, 0.12), Color(0.72, 0.55, 0.3),
	Color(0.55, 0.22, 0.1), Color(0.6, 0.58, 0.55)]
const HAIR_OLD := [Color(0.62, 0.6, 0.58), Color(0.78, 0.77, 0.74), Color(0.5, 0.48, 0.46)]
const EYES := [Color(0.1, 0.08, 0.06), Color(0.14, 0.22, 0.3), Color(0.16, 0.24, 0.14)]
const EARTH := [Color(0.58, 0.5, 0.36), Color(0.45, 0.4, 0.3), Color(0.62, 0.58, 0.48), Color(0.4, 0.33, 0.24), Color(0.52, 0.45, 0.4)]
const EARTH_DARK := [Color(0.3, 0.32, 0.24), Color(0.34, 0.28, 0.2), Color(0.28, 0.27, 0.3), Color(0.36, 0.3, 0.22)]
const RICH := [Color(0.45, 0.12, 0.14), Color(0.16, 0.24, 0.48), Color(0.18, 0.38, 0.26), Color(0.48, 0.32, 0.12), Color(0.35, 0.18, 0.4)]
const FEMALE := [Color(0.62, 0.3, 0.28), Color(0.36, 0.44, 0.6), Color(0.6, 0.55, 0.36), Color(0.42, 0.5, 0.38), Color(0.55, 0.42, 0.5)]
const LEATHERS := [Color(0.38, 0.23, 0.12), Color(0.3, 0.19, 0.11), Color(0.46, 0.3, 0.16), Color(0.24, 0.16, 0.1)]
const METALS := [Color(0.62, 0.64, 0.68), Color(0.58, 0.6, 0.62), Color(0.68, 0.68, 0.7)]
const METALS_RUST := [Color(0.48, 0.42, 0.36), Color(0.42, 0.38, 0.34), Color(0.52, 0.46, 0.38)]
const FOREST := [Color(0.22, 0.32, 0.18), Color(0.28, 0.36, 0.2), Color(0.3, 0.28, 0.18)]
const BANDIT := [Color(0.42, 0.36, 0.28), Color(0.3, 0.26, 0.22), Color(0.5, 0.18, 0.14), Color(0.25, 0.25, 0.22), Color(0.4, 0.42, 0.32)]
const GOBLIN_SKIN := [Color(0.42, 0.55, 0.25), Color(0.5, 0.58, 0.3), Color(0.36, 0.48, 0.28), Color(0.55, 0.52, 0.28)]
const BONES := [Color(0.86, 0.83, 0.72), Color(0.78, 0.74, 0.62), Color(0.9, 0.88, 0.8)]

## Fraktionen: Wappenfarben (HERALD_A Grund, HERALD_B Zeichen) + Zierfarbe
const FACTIONS := {
	"krone": {"HERALD_A": Color(0.16, 0.26, 0.62), "HERALD_B": Color(0.92, 0.82, 0.4), "TRIM": Color(0.8, 0.64, 0.24)},
	"nordbund": {"HERALD_A": Color(0.62, 0.12, 0.12), "HERALD_B": Color(0.92, 0.9, 0.85), "TRIM": Color(0.75, 0.75, 0.78)},
	"waldmark": {"HERALD_A": Color(0.16, 0.4, 0.22), "HERALD_B": Color(0.9, 0.85, 0.6), "TRIM": Color(0.6, 0.5, 0.3)},
	"suedwacht": {"HERALD_A": Color(0.85, 0.65, 0.18), "HERALD_B": Color(0.12, 0.12, 0.14), "TRIM": Color(0.3, 0.3, 0.32)},
	"rebellen": {"HERALD_A": Color(0.32, 0.3, 0.28), "HERALD_B": Color(0.6, 0.2, 0.15), "TRIM": Color(0.4, 0.34, 0.26)},
}

# ------------------------------------------------------------------ Archetypen
## Felder: rig, body ({"m": w, "f": w}), slots, colors (Paletten-Name → Farbliste oder "faction"), wear [min,max],
## height [min,max], build [min,max], faction (true = Wappenfarben), asym (Banditen: einseitige Teile, fremde Teile)
const ARCHETYPES := {
	# ---------- Bewohner
	"bauer": {"rig": "KD_Human", "body": {"m": 0.75, "f": 0.25},
		"slots": {"FACE": [["face_01", 1], ["face_02", 1], ["face_03", 1]], "HAIR": [["short_01", 3], ["long_01", 1], ["", 1]],
			"BEARD": [["", 2], ["full_01", 1], ["goatee_01", 1]], "HEADGEAR": [["", 3], ["hat_01", 1], ["cap_01", 2]],
			"TORSO": [["shirt_01", 2], ["tunic_01", 3], ["vest_01", 1]], "LEGS": [["trousers_01", 1]],
			"FEET": [["shoes_01", 2], ["boots_01", 1]], "BELT": [["belt_01", 2], ["", 1]]},
		"colors": {"CLOTH_A": EARTH, "CLOTH_B": EARTH_DARK, "LEATHER": LEATHERS}, "wear": [0.05, 0.25], "height": [0.93, 1.04], "build": [0.95, 1.12]},
	"buergerin": {"rig": "KD_Human", "body": {"f": 1.0},
		"slots": {"FACE": [["face_01", 1], ["face_02", 1], ["face_03", 1]], "HAIR": [["long_01", 3], ["bun_01", 3], ["short_01", 1]],
			"HEADGEAR": [["", 4], ["hood_01", 1], ["cap_01", 1]], "ROBE": [["dress_01", 3], ["", 1]], "TORSO": [["tunic_01", 1]],
			"LEGS": [["trousers_01", 1]], "FEET": [["shoes_01", 1]], "BELT": [["belt_01", 1], ["", 1]], "CAPE": [["", 3], ["cloak_01", 1]]},
		"colors": {"CLOTH_A": FEMALE, "CLOTH_B": EARTH, "LEATHER": LEATHERS, "TRIM": [Color(0.85, 0.78, 0.55), Color(0.7, 0.6, 0.3)]},
		"wear": [0.0, 0.1], "height": [0.93, 1.02], "build": [0.92, 1.02]},
	"haendler": {"rig": "KD_Human", "body": {"m": 0.7, "f": 0.3},
		"slots": {"FACE": [["face_01", 1], ["face_02", 1], ["face_03", 1]], "HAIR": [["short_01", 2], ["long_01", 1]],
			"BEARD": [["full_01", 2], ["goatee_01", 2], ["", 1]], "HEADGEAR": [["hat_01", 3], ["cap_01", 1], ["", 1]],
			"TORSO": [["tunic_01", 2], ["vest_01", 2]], "LEGS": [["trousers_01", 1]], "FEET": [["boots_01", 1]],
			"BELT": [["belt_01", 1]], "CAPE": [["cape_01", 2], ["", 1]]},
		"colors": {"CLOTH_A": RICH, "CLOTH_B": RICH, "LEATHER": LEATHERS, "TRIM": [Color(0.82, 0.66, 0.24)]},
		"wear": [0.0, 0.1], "height": [0.95, 1.05], "build": [1.0, 1.2]},
	"aeltester": {"rig": "KD_Human", "body": {"m": 0.6, "f": 0.4}, "old": true,
		"slots": {"FACE": [["face_02", 1], ["face_03", 1]], "HAIR": [["long_01", 2], ["short_01", 1], ["", 1]],
			"BEARD": [["full_01", 3], ["", 1]], "HEADGEAR": [["", 2], ["hood_01", 1]], "ROBE": [["robe_01", 1]],
			"FEET": [["shoes_01", 1]], "BELT": [["belt_01", 1]]},
		"colors": {"CLOTH_A": [Color(0.42, 0.4, 0.5), Color(0.5, 0.45, 0.35), Color(0.35, 0.4, 0.36)], "TRIM": [Color(0.75, 0.62, 0.3)]},
		"wear": [0.05, 0.2], "height": [0.92, 0.98], "build": [0.9, 1.0]},
	"schmied": {"rig": "KD_Human", "body": {"m": 0.85, "f": 0.15},
		"slots": {"FACE": [["face_01", 1], ["face_03", 1]], "HAIR": [["short_01", 3], ["", 2]], "BEARD": [["full_01", 2], ["", 1]],
			"TORSO": [["apron_01", 1]], "ARMS": [["bracers_01", 1]], "HANDS": [["gloves_01", 2], ["", 1]],
			"LEGS": [["trousers_01", 1]], "FEET": [["boots_01", 1]], "BELT": [["belt_01", 1]]},
		"colors": {"CLOTH_A": EARTH, "CLOTH_B": EARTH_DARK, "LEATHER": LEATHERS}, "wear": [0.2, 0.4], "height": [0.98, 1.06], "build": [1.12, 1.28]},
	# ---------- Militär (Stufe = Rüstung), Wappenfarben aus der Fraktion
	"stadtwache": {"rig": "KD_Human", "body": {"m": 0.8, "f": 0.2}, "faction": true,
		"slots": {"FACE": [["face_01", 1], ["face_02", 1], ["face_03", 1]], "HAIR": [["short_01", 1]], "BEARD": [["", 2], ["goatee_01", 1]],
			"HEADGEAR": [["kettle_01", 2], ["helm_open_01", 2]], "TORSO": [["gambeson_01", 2], ["chain_01", 1]], "TABARD": [["tabard_01", 1]],
			"LEGS": [["plate_01", 2], ["trousers_01", 1]], "FEET": [["boots_01", 1]], "BELT": [["belt_01", 1]],
			"HANDS": [["gauntlets_01", 2], ["gloves_01", 1]], "ARMS": [["vambrace_01", 2], ["", 1]],
			"SHOULDER_L": [["pauldron_01", 2], ["", 1]], "SHOULDER_R": [["pauldron_01", 1]]},
		"colors": {"CLOTH_A": EARTH, "CLOTH_B": EARTH_DARK, "LEATHER": LEATHERS, "METAL": METALS, "METAL_DARK": [Color(0.32, 0.33, 0.36)]},
		"wear": [0.05, 0.15], "height": [0.97, 1.05], "build": [1.0, 1.12], "pair_shoulders": true},
	"soldat": {"rig": "KD_Human", "body": {"m": 0.85, "f": 0.15}, "faction": true,
		"slots": {"FACE": [["face_01", 1], ["face_02", 1], ["face_03", 1]], "HAIR": [["short_01", 1]], "BEARD": [["", 2], ["full_01", 1]],
			"HEADGEAR": [["helm_open_01", 3], ["coif_01", 2]], "TORSO": [["chain_01", 3], ["brigandine_01", 1]], "TABARD": [["tabard_01", 2], ["", 1]],
			"LEGS": [["chausses_01", 1], ["trousers_01", 1]], "FEET": [["boots_01", 1]], "BELT": [["belt_01", 1]],
			"HANDS": [["gloves_01", 1]], "SHOULDER_L": [["", 2], ["leather_01", 1]], "SHOULDER_R": [["", 2], ["leather_01", 1]]},
		"colors": {"CLOTH_A": EARTH, "CLOTH_B": EARTH_DARK, "LEATHER": LEATHERS, "METAL": METALS}, "wear": [0.1, 0.25], "height": [0.97, 1.06], "build": [1.0, 1.15], "pair_shoulders": true},
	"ritter": {"rig": "KD_Human", "body": {"m": 0.9, "f": 0.1}, "faction": true,
		"slots": {"FACE": [["face_01", 1], ["face_02", 1]], "HAIR": [["short_01", 1]], "HEADGEAR": [["helm_closed_01", 3], ["helm_open_01", 1]],
			"TORSO": [["plate_01", 1]], "TABARD": [["tabard_01", 1]], "LEGS": [["plate_01", 1]], "FEET": [["sabatons_01", 1]],
			"HANDS": [["gauntlets_01", 1]], "ARMS": [["vambrace_01", 1]], "SHOULDER_L": [["pauldron_01", 1]], "SHOULDER_R": [["pauldron_01", 1]],
			"BELT": [["belt_01", 1]], "CAPE": [["", 2], ["cape_01", 1]]},
		"colors": {"CLOTH_B": EARTH_DARK, "LEATHER": LEATHERS, "METAL": METALS}, "wear": [0.0, 0.1], "height": [1.0, 1.07], "build": [1.08, 1.2]},
	"elite_ritter": {"rig": "KD_Human", "body": {"m": 0.9, "f": 0.1}, "faction": true,
		"slots": {"FACE": [["face_01", 1]], "HAIR": [["short_01", 1]], "HEADGEAR": [["helm_great_01", 1]], "TORSO": [["plate_01", 1]],
			"TABARD": [["tabard_01", 1]], "LEGS": [["plate_01", 1]], "FEET": [["sabatons_01", 1]], "HANDS": [["gauntlets_01", 1]],
			"ARMS": [["vambrace_01", 1]], "SHOULDER_L": [["pauldron_01", 1]], "SHOULDER_R": [["pauldron_01", 1]], "BELT": [["belt_01", 1]],
			"CAPE": [["cape_01", 1]]},
		"colors": {"CLOTH_B": "faction_a", "LEATHER": LEATHERS, "METAL": [Color(0.74, 0.74, 0.78)], "METAL_DARK": [Color(0.4, 0.4, 0.44)]},
		"wear": [0.0, 0.03], "height": [1.03, 1.08], "build": [1.15, 1.25]},
	"bogenschuetze": {"rig": "KD_Human", "body": {"m": 0.65, "f": 0.35}, "faction": true,
		"slots": {"FACE": [["face_01", 1], ["face_02", 1], ["face_03", 1]], "HAIR": [["short_01", 2], ["long_01", 1], ["bun_01", 1]],
			"BEARD": [["", 3], ["goatee_01", 1]], "HEADGEAR": [["cap_01", 2], ["hood_01", 1], ["", 1]],
			"TORSO": [["gambeson_01", 2], ["leather_01", 2]], "TABARD": [["", 2], ["tabard_01", 1]], "ARMS": [["bracers_01", 1]],
			"LEGS": [["trousers_01", 1]], "FEET": [["boots_01", 1]], "BELT": [["belt_01", 1]], "HANDS": [["gloves_01", 1]]},
		"colors": {"CLOTH_A": EARTH, "CLOTH_B": EARTH_DARK, "LEATHER": LEATHERS}, "wear": [0.05, 0.2], "height": [0.95, 1.04], "build": [0.95, 1.05]},
	"waldlaeufer": {"rig": "KD_Human", "body": {"m": 0.6, "f": 0.4},
		"slots": {"FACE": [["face_01", 1], ["face_02", 1], ["face_03", 1]], "HAIR": [["short_01", 1], ["long_01", 1]], "BEARD": [["", 2], ["full_01", 1]],
			"HEADGEAR": [["hood_01", 3], ["", 1]], "MASK": [["", 3], ["scarf_01", 1]], "TORSO": [["leather_01", 2], ["tunic_01", 1]],
			"CAPE": [["cloak_01", 2], ["cape_01", 1]], "ARMS": [["bracers_01", 1]], "LEGS": [["trousers_01", 1]], "FEET": [["boots_01", 1]],
			"BELT": [["belt_01", 1]], "HANDS": [["gloves_01", 1]], "SHOULDER_L": [["", 2], ["leather_01", 1]]},
		"colors": {"CLOTH_A": FOREST, "CLOTH_B": FOREST, "LEATHER": LEATHERS, "ACCENT": FOREST}, "wear": [0.1, 0.3], "height": [0.97, 1.05], "build": [0.95, 1.05]},
	"armbrustschuetze": {"rig": "KD_Human", "body": {"m": 0.8, "f": 0.2}, "faction": true,
		"slots": {"FACE": [["face_01", 1], ["face_02", 1], ["face_03", 1]], "HAIR": [["short_01", 1]], "BEARD": [["", 2], ["full_01", 1]],
			"HEADGEAR": [["kettle_01", 3], ["coif_01", 1]], "TORSO": [["brigandine_01", 2], ["gambeson_01", 1]], "TABARD": [["tabard_01", 1], ["", 1]],
			"LEGS": [["trousers_01", 1], ["chausses_01", 1]], "FEET": [["boots_01", 1]], "BELT": [["belt_01", 1]], "HANDS": [["gloves_01", 1]],
			"ARMS": [["bracers_01", 1]]},
		"colors": {"CLOTH_A": EARTH, "CLOTH_B": EARTH_DARK, "LEATHER": LEATHERS, "METAL": METALS}, "wear": [0.08, 0.2], "height": [0.96, 1.04], "build": [1.0, 1.12]},
	# ---------- Banditen & Rebellen: zivile Teile + erbeutete Rüstungsreste, einseitig, abgewetzt
	"bandit": {"rig": "KD_Human", "body": {"m": 0.8, "f": 0.2}, "asym": true,
		"slots": {"FACE": [["face_01", 1], ["face_02", 1], ["face_03", 1]], "HAIR": [["short_01", 2], ["long_01", 2], ["", 1]],
			"BEARD": [["full_01", 2], ["goatee_01", 1], ["", 1]], "HEADGEAR": [["hood_01", 3], ["", 2], ["helm_open_01", 1], ["kettle_01", 1], ["cap_01", 1]],
			"MASK": [["scarf_01", 2], ["", 2]], "TORSO": [["leather_01", 2], ["vest_01", 2], ["gambeson_01", 1], ["chain_01", 1], ["shirt_01", 1]],
			"ARMS": [["bracers_01", 2], ["", 1], ["vambrace_01", 1]], "LEGS": [["trousers_01", 3], ["chausses_01", 1]], "FEET": [["boots_01", 2], ["shoes_01", 1]],
			"BELT": [["belt_01", 1]], "HANDS": [["gloves_01", 1], ["", 1]], "SHOULDER_L": [["", 2], ["leather_01", 2], ["pauldron_01", 1]],
			"SHOULDER_R": [["", 3], ["leather_01", 1]], "CAPE": [["", 3], ["cloak_01", 1]]},
		"colors": {"CLOTH_A": BANDIT, "CLOTH_B": BANDIT, "LEATHER": LEATHERS, "METAL": METALS_RUST, "METAL_DARK": METALS_RUST, "ACCENT": BANDIT},
		"wear": [0.45, 0.8], "height": [0.94, 1.05], "build": [0.92, 1.12]},
	"rebell": {"rig": "KD_Human", "body": {"m": 0.65, "f": 0.35}, "asym": true, "faction": "rebellen",
		"slots": {"FACE": [["face_01", 1], ["face_02", 1], ["face_03", 1]], "HAIR": [["short_01", 2], ["long_01", 1], ["bun_01", 1]],
			"BEARD": [["", 2], ["full_01", 1]], "HEADGEAR": [["", 2], ["hood_01", 1], ["cap_01", 1], ["helm_open_01", 1]],
			"TORSO": [["tunic_01", 2], ["gambeson_01", 2], ["leather_01", 1]], "TABARD": [["", 2], ["tabard_01", 1]],
			"LEGS": [["trousers_01", 1]], "FEET": [["boots_01", 2], ["shoes_01", 1]], "BELT": [["belt_01", 1]], "ARMS": [["", 1], ["bracers_01", 1]],
			"SHOULDER_L": [["", 2], ["leather_01", 1]]},
		"colors": {"CLOTH_A": EARTH, "CLOTH_B": BANDIT, "LEATHER": LEATHERS, "METAL": METALS_RUST}, "wear": [0.25, 0.5], "height": [0.94, 1.04], "build": [0.95, 1.08]},
	# ---------- Monster (eigene Rigs, gleiche Knochennamen → gleiche Animationen nutzbar)
	"skelett_krieger": {"rig": "KD_Skeleton", "body": {"": 1.0}, "asym": true,
		"slots": {"FACE": [["glow_01", 1], ["", 2]], "HEADGEAR": [["helm_open_01", 2], ["", 1]], "TORSO": [["rags_01", 2], ["chain_01", 1], ["", 1]],
			"SHOULDER_L": [["pauldron_01", 1], ["", 1]], "BELT": [["belt_01", 1], ["", 1]], "LEGS": [["rags_01", 1], ["", 1]]},
		"colors": {"BONE": BONES, "CLOTH_A": BANDIT, "METAL_DARK": METALS_RUST, "LEATHER": LEATHERS, "GLOW": [Color(0.3, 0.9, 1.0), Color(0.5, 1.0, 0.4)]},
		"wear": [0.5, 0.85], "height": [0.96, 1.04], "build": [0.95, 1.05]},
	"skelett_waechter": {"rig": "KD_Skeleton", "body": {"": 1.0},
		"slots": {"FACE": [["glow_01", 1]], "HEADGEAR": [["helm_closed_01", 1]], "TORSO": [["chain_01", 1]], "SHOULDER_L": [["pauldron_01", 1]],
			"BELT": [["belt_01", 1]], "LEGS": [["rags_01", 1]]},
		"colors": {"BONE": BONES, "CLOTH_A": [Color(0.3, 0.12, 0.12)], "METAL_DARK": [Color(0.35, 0.35, 0.38)], "LEATHER": LEATHERS, "GLOW": [Color(1.0, 0.35, 0.2)]},
		"wear": [0.35, 0.6], "height": [1.04, 1.1], "build": [1.05, 1.12]},
	"kobold_spaeher": {"rig": "KD_Goblin", "body": {"": 1.0},
		"slots": {"FACE": [["face_01", 1]], "HEADGEAR": [["hood_01", 2], ["", 1]], "TORSO": [["rags_01", 1]], "ARMS": [["bracers_01", 1], ["", 1]],
			"BELT": [["belt_01", 1]]},
		"colors": {"SKIN": GOBLIN_SKIN, "CLOTH_A": FOREST + BANDIT, "LEATHER": LEATHERS, "EYES": [Color(0.95, 0.75, 0.1)], "GLOW": [Color(0.9, 0.7, 0.2)]},
		"wear": [0.3, 0.6], "height": [0.92, 1.0], "build": [0.9, 1.0]},
	"kobold_krieger": {"rig": "KD_Goblin", "body": {"": 1.0},
		"slots": {"FACE": [["face_01", 1]], "HEADGEAR": [["leathercap_01", 2], ["skull_01", 1]], "MASK": [["", 2], ["bone_01", 1]],
			"TORSO": [["leather_01", 2], ["rags_01", 1]], "ARMS": [["bracers_01", 1]], "BELT": [["belt_01", 1]]},
		"colors": {"SKIN": GOBLIN_SKIN, "CLOTH_A": BANDIT, "LEATHER": LEATHERS, "BONE": BONES, "EYES": [Color(0.95, 0.3, 0.1)], "GLOW": [Color(0.9, 0.4, 0.1)]},
		"wear": [0.4, 0.7], "height": [1.0, 1.08], "build": [1.05, 1.18]},
	"kobold_schamane": {"rig": "KD_Goblin", "body": {"": 1.0},
		"slots": {"FACE": [["glow_01", 1]], "HEADGEAR": [["skull_01", 2], ["hood_01", 1]], "TORSO": [["rags_01", 1]], "CAPE": [["feathers_01", 1]],
			"BELT": [["belt_01", 1]], "MASK": [["", 2], ["bone_01", 1]]},
		"colors": {"SKIN": GOBLIN_SKIN, "CLOTH_A": [Color(0.35, 0.18, 0.4), Color(0.2, 0.3, 0.35)], "CLOTH_B": [Color(0.7, 0.6, 0.2)],
			"ACCENT": [Color(0.75, 0.2, 0.15), Color(0.2, 0.55, 0.6)], "BONE": BONES, "GLOW": [Color(0.4, 1.0, 0.6), Color(0.6, 0.4, 1.0)]},
		"wear": [0.25, 0.5], "height": [0.94, 1.0], "build": [0.9, 0.98]},
}

# ------------------------------------------------------------------ Erzeugen
static func archetypes() -> PackedStringArray:
	return PackedStringArray(ARCHETYPES.keys())

## Figur aus Archetyp + Seed. faction: "" = zufällig (falls der Archetyp Wappen trägt)
static func generate(archetype: String, seed_: int, faction := "") -> CharacterAppearance:
	var def: Dictionary = ARCHETYPES.get(archetype, {})
	if def.is_empty():
		push_error("CharacterGenerator: unbekannter Archetyp %s" % archetype)
		return CharacterAppearance.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d" % [archetype, seed_])
	var a := CharacterAppearance.new()
	a.rig = StringName(def["rig"]); a.archetype = StringName(archetype); a.gen_seed = seed_
	a.body = _weighted_key(rng, def.get("body", {"m": 1.0}))
	var cat := CharacterCatalog.get_rig(def["rig"])
	if a.body != "" and not cat.has("BODY_TORSO", "base", a.body):   # Körpertyp (noch) nicht modelliert → anderen nehmen
		a.body = "f" if a.body == "m" else "m"
	for slot in def["slots"]:
		var it := _pick_item(rng, def["slots"][slot], cat, slot, a.body)
		if it != "": a.items[slot] = it
	if def.get("pair_shoulders", false):   # Militär: beide Schultern gleich
		if a.items.has("SHOULDER_L"): a.items["SHOULDER_R"] = a.items["SHOULDER_L"]
		else: a.items.erase("SHOULDER_R")
	if def.get("asym", false) and a.items.has("SHOULDER_L") and a.items.has("SHOULDER_R") and rng.randf() < 0.7:
		a.items.erase("SHOULDER_R")   # Banditen: meist nur eine (erbeutete) Schulterplatte
	if a.body == "f": a.items.erase("BEARD")
	# Farben
	var fac := faction
	if def.has("faction") and fac == "":
		fac = String(def["faction"]) if def["faction"] is String else FACTIONS.keys()[rng.randi() % FACTIONS.size()]
	a.colors["SKIN"] = _pick(rng, SKIN_TONES)
	a.colors["HAIR"] = _pick(rng, HAIR_OLD if def.get("old", false) else HAIR_COLORS)
	a.colors["EYES"] = _pick(rng, EYES)
	if fac != "" and FACTIONS.has(fac):
		for k in FACTIONS[fac]: a.colors[k] = FACTIONS[fac][k]
	for k in def.get("colors", {}):
		var src = def["colors"][k]
		if src is String and src == "faction_a": a.colors[k] = a.colors.get("HERALD_A", CharacterAppearance.DEFAULT_COLORS["HERALD_A"]).darkened(0.25)
		elif src is Array: a.colors[k] = _vary(rng, _pick(rng, src), 0.05)
	if def.get("asym", false) and rng.randf() < 0.4:   # Beutestück: fremde, verblichene Wappenfarben
		var f2: Dictionary = FACTIONS[FACTIONS.keys()[rng.randi() % FACTIONS.size()]]
		a.colors["HERALD_A"] = (f2["HERALD_A"] as Color).lerp(Color(0.45, 0.42, 0.38), 0.45)
		a.colors["HERALD_B"] = (f2["HERALD_B"] as Color).lerp(Color(0.45, 0.42, 0.38), 0.45)
		if not a.items.has("TABARD") and cat.has("TABARD", "tabard_01", a.body) and rng.randf() < 0.5: a.items["TABARD"] = "tabard_01"
	var w: Array = def.get("wear", [0.0, 0.0]); a.wear = rng.randf_range(w[0], w[1])
	var h: Array = def.get("height", [1.0, 1.0]); a.height = rng.randf_range(h[0], h[1]) * (0.95 if a.body == "f" else 1.0)
	var b: Array = def.get("build", [1.0, 1.0]); a.build = rng.randf_range(b[0], b[1]) * (0.94 if a.body == "f" else 1.0)
	return a

## Spieler-Startfigur (danach frei anpassbar über options() + set_item/set_color)
static func player_default(body := "m") -> CharacterAppearance:
	var a := CharacterAppearance.new()
	a.rig = &"KD_Human"; a.body = body; a.archetype = &"spieler"
	a.items = {"FACE": "face_01", "HAIR": "short_01" if body == "m" else "long_01", "TORSO": "tunic_01", "LEGS": "trousers_01",
		"FEET": "boots_01", "BELT": "belt_01"}
	a.colors = {"SKIN": SKIN_TONES[1], "HAIR": HAIR_COLORS[2], "CLOTH_A": EARTH[0], "CLOTH_B": EARTH_DARK[0], "LEATHER": LEATHERS[0]}
	return a

## Für den Charakter-Editor: alle wählbaren Teile eines Slots ("" = nichts)
static func options(rig: String, slot: String, body: String) -> PackedStringArray:
	var out := PackedStringArray([""])
	out.append_array(CharacterCatalog.get_rig(rig).options(slot, body))
	return out

# ------------------------------------------------------------------ Hilfen
static func _pick(rng: RandomNumberGenerator, arr: Array):
	return arr[rng.randi() % arr.size()]

## Farbe leicht streuen (Ton/Helligkeit), damit gleiche Paletten-Einträge nicht identisch wirken
static func _vary(rng: RandomNumberGenerator, c: Color, amt: float) -> Color:
	return Color.from_hsv(fposmod(c.h + rng.randf_range(-amt, amt) * 0.3, 1.0), clampf(c.s * rng.randf_range(1.0 - amt, 1.0 + amt), 0, 1),
		clampf(c.v * rng.randf_range(1.0 - amt * 1.5, 1.0 + amt), 0, 1))

static func _weighted_key(rng: RandomNumberGenerator, d: Dictionary) -> String:
	var tot := 0.0
	for k in d: tot += float(d[k])
	var r := rng.randf() * tot
	for k in d:
		r -= float(d[k])
		if r <= 0.0: return String(k)
	return String(d.keys().back())

## Gewichtete Auswahl; Teile, die es im Rig (noch) nicht gibt, fallen heraus
static func _pick_item(rng: RandomNumberGenerator, pool: Array, cat: CharacterCatalog, slot: String, body: String) -> String:
	var ok := pool.filter(func(e): return e[0] == "" or cat.has(slot, e[0], body))
	if ok.is_empty(): return ""
	var tot := 0.0
	for e in ok: tot += float(e[1])
	var r := rng.randf() * tot
	for e in ok:
		r -= float(e[1])
		if r <= 0.0: return e[0]
	return ok.back()[0]
