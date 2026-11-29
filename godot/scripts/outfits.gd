extends RefCounted
## Rollen-Outfits aus den zwei Quaternius-Outfits (Bauer, Waldläufer) + Umfärben + eigene Rüstungsteile.
## Verwendung: Character.make(Outfits.role("ritter", {"male": true, "hair": "Buzzed"}))
## Farben in sRGB. Slots: a = Waldläufer-Grün, b = helles Leinen, c = dunkler Stoff, leather = Ledertönung.

const ROLES := {
	"bauer": {"outfit": "Peasant"},
	"baeuerin_rot": {"outfit": "Peasant", "colors": {"b": Color(0.80, 0.30, 0.22, 1), "c": Color(0.20, 0.14, 0.10, 0.6)}},
	"waldlaeufer": {"outfit": "Ranger"},
	"wache": {"outfit": "Ranger", "hide": ["Hood", "Acc"], "hair_override": "Buzzed",
		"colors": {"a": Color(0.20, 0.32, 0.62, 1), "leather": Color(0.55, 0.42, 0.32, 0.6)},
		"armor": ["helm_kettle", "tabard", "belt"], "cloth": Color(0.18, 0.30, 0.62), "trim": Color(0.92, 0.85, 0.70)},
	"ritter": {"outfit": "Ranger", "hide": ["Hood", "Acc"], "hair_override": "",
		"colors": {"a": Color(0.30, 0.30, 0.34, 1), "leather": Color(0.40, 0.30, 0.25, 0.7)},
		"armor": ["breastplate", "pauldrons", "helm_great", "tabard"], "cloth": Color(0.68, 0.12, 0.10), "trim": Color(0.95, 0.75, 0.28)},
	"koenig": {"outfit": "Peasant", "mix": {"Feet": "Ranger"},
		"colors": {"b": Color(0.92, 0.86, 0.70, 1), "c": Color(0.42, 0.10, 0.30, 1)},
		"armor": ["crown", "cape", "belt"], "cloth": Color(0.48, 0.10, 0.35), "trim": Color(0.95, 0.75, 0.28), "fur": Color(0.95, 0.93, 0.88)},
	"bandit": {"outfit": "Ranger", "hide": ["Acc"],
		"colors": {"a": Color(0.32, 0.26, 0.22, 1), "leather": Color(0.45, 0.33, 0.25, 0.6)},
		"armor": ["scarf"], "cloth": Color(0.45, 0.12, 0.10)},
	"nordmann": {"outfit": "Ranger", "hide": ["Hood"], "hair_override": "Long", "beard": true,
		"colors": {"a": Color(0.30, 0.38, 0.50, 1), "leather": Color(0.50, 0.38, 0.28, 0.5)},
		"armor": ["helm_nasal", "cape", "belt"], "cloth": Color(0.42, 0.28, 0.18), "trim": Color(0.55, 0.42, 0.30)},
	"gelehrter": {"outfit": "Peasant",
		"colors": {"b": Color(0.70, 0.78, 0.92, 1), "c": Color(0.14, 0.18, 0.40, 1)}},
	"schmied": {"outfit": "Peasant", "mix": {"Feet": "Ranger"},
		"colors": {"b": Color(0.62, 0.55, 0.45, 1), "c": Color(0.20, 0.20, 0.22, 0.8)}, "armor": ["apron"]},
}

static func role(name: String, base := {}) -> Dictionary:
	var o: Dictionary = base.duplicate()
	var r: Dictionary = ROLES.get(name, ROLES["bauer"])
	for k in r:
		if k == "hair_override": o["hair"] = r[k]
		else: o[k] = r[k]
	return o
