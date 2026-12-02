extends RefCounted
## Rollen = Ausrüstungslisten (Teile aus scripts/gear.gd) + Farben + Haar/Bart.
## Verwendung: Character.make(Outfits.role("ritter", {"male": true, "hair": "Buzzed"}))
## Farben in sRGB. Umfärbe-Slots: a = Waldläufer-Grün, b = helles Leinen, c = dunkler Stoff, leather = Ledertönung.

const BAUER := ["hemd_bauer", "aermel_bauer", "hose_bauer", "schuhe_bauer"]
const WALD := ["wams_waldlaeufer", "aermel_waldlaeufer", "hose_waldlaeufer", "stiefel_waldlaeufer"]

const ROLES := {
	"gestrandet": {"gear": ["hemd_bauer", "aermel_bauer", "hose_bauer", "fusslappen", "strick"], "zustand": 0, "hair_override": "Long", "beard": true,
		"colors": {"stoff1": Color(0.62, 0.58, 0.50, 1), "stoff2": Color(0.30, 0.27, 0.23, 1)}},
	"bauer": {"zustand": 1, "gear": ["hemd_bauer", "aermel_bauer", "hose_bauer", "schuhe_bauer"]},
	"baeuerin_rot": {"zustand": 1, "gear": ["hemd_bauer", "aermel_bauer", "hose_bauer", "schuhe_bauer"], "colors": {"b": Color(0.60, 0.22, 0.16, 1), "c": Color(0.20, 0.14, 0.10, 0.6)}},
	"waldlaeufer": {"zustand": 2, "gear": ["wams_waldlaeufer", "aermel_waldlaeufer", "hose_waldlaeufer", "stiefel_waldlaeufer", "kapuze", "schulterschutz_leder"]},
	"wache": {"zustand": 3, "gear": ["wams_waldlaeufer", "aermel_waldlaeufer", "hose_waldlaeufer", "stiefel_waldlaeufer", "eisenhut", "wappenrock", "guertel"], "hair_override": "Buzzed",
		"colors": {"a": Color(0.24, 0.32, 0.48, 1), "leather": Color(0.55, 0.42, 0.32, 0.6)},
		"cloth": Color(0.22, 0.30, 0.50), "trim": Color(0.92, 0.85, 0.70)},
	"ritter": {"zustand": 3, "gear": ["wams_waldlaeufer", "aermel_waldlaeufer", "hose_waldlaeufer", "stiefel_waldlaeufer", "brustpanzer", "schulterplatten", "topfhelm", "kettenbruenne", "armschienen", "beinschienen", "wappenrock"],
		"colors": {"a": Color(0.30, 0.30, 0.34, 1), "leather": Color(0.40, 0.30, 0.25, 0.7)},
		"cloth": Color(0.58, 0.14, 0.11), "trim": Color(0.95, 0.75, 0.28)},
	"ritter_platte": {"zustand": 3, "gear": ["wams_waldlaeufer", "aermel_waldlaeufer", "hose_waldlaeufer", "stiefel_waldlaeufer", "brustpanzer", "schulterplatten", "topfhelm", "kettenbruenne", "armschienen", "beinschienen"],
		"colors": {"a": Color(0.30, 0.30, 0.34, 1), "leather": Color(0.40, 0.30, 0.25, 0.7)},
		"cloth": Color(0.58, 0.14, 0.11), "trim": Color(0.95, 0.75, 0.28)},
	"koenig": {"zustand": 4, "gear": ["hemd_bauer", "aermel_bauer", "hose_bauer", "stiefel_waldlaeufer", "robe", "robe_borte", "pelzkragen", "krone", "umhang_wolle"],
		"colors": {"b": Color(0.86, 0.84, 0.80, 1), "c": Color(0.34, 0.12, 0.24, 1)},
		"cloth": Color(0.42, 0.07, 0.1), "trim": Color(0.95, 0.75, 0.28), "fur": Color(0.95, 0.93, 0.88)},
	"bandit": {"zustand": 1, "gear": ["wams_waldlaeufer", "aermel_waldlaeufer", "hose_waldlaeufer", "stiefel_waldlaeufer", "kapuze", "gesichtstuch"],
		"colors": {"a": Color(0.32, 0.26, 0.22, 1), "leather": Color(0.45, 0.33, 0.25, 0.6)}, "cloth": Color(0.45, 0.12, 0.10)},
	"nordmann": {"zustand": 2, "gear": ["wams_waldlaeufer", "aermel_waldlaeufer", "hose_waldlaeufer", "stiefel_waldlaeufer", "schulterschutz_leder", "nasalhelm", "umhang_wolle", "guertel"], "hair_override": "Long", "beard": true,
		"colors": {"a": Color(0.30, 0.38, 0.50, 1), "leather": Color(0.50, 0.38, 0.28, 0.5)},
		"cloth": Color(0.42, 0.28, 0.18), "trim": Color(0.55, 0.42, 0.30)},
	"gelehrter": {"zustand": 2, "gear": ["hemd_bauer", "aermel_bauer", "hose_bauer", "schuhe_bauer", "robe", "robe_borte", "guertel"], "colors": {"b": Color(0.56, 0.60, 0.66, 1), "c": Color(0.16, 0.18, 0.28, 1)},
		"cloth": Color(0.16, 0.2, 0.34), "trim": Color(0.62, 0.52, 0.36)},
	"schmied": {"zustand": 2, "gear": ["hemd_bauer", "aermel_bauer", "hose_bauer", "stiefel_waldlaeufer", "schuerze"],
		"colors": {"b": Color(0.62, 0.55, 0.45, 1), "c": Color(0.20, 0.20, 0.22, 0.8)}},
}

static func role(name: String, base := {}) -> Dictionary:
	var o: Dictionary = base.duplicate()
	o["role"] = name
	var r: Dictionary = ROLES.get(name, ROLES["bauer"])
	for k in r:
		if k == "hair_override": o["hair"] = r[k]
		else: o[k] = r[k]
	return o
