extends RefCounted
## Rollen = Ausrüstungslisten (Teile aus scripts/gear.gd) + Farben + Haar/Bart.
## Verwendung: Character.make(Outfits.role("ritter", {"male": true, "hair": "Buzzed"}))
## Farben in sRGB. Umfärbe-Slots: a = Waldläufer-Grün, b = helles Leinen, c = dunkler Stoff, leather = Ledertönung.

const BAUER := ["hemd_bauer", "aermel_bauer", "hose_bauer", "schuhe_bauer"]
const WALD := ["wams_waldlaeufer", "aermel_waldlaeufer", "hose_waldlaeufer", "stiefel_waldlaeufer"]

const ROLES := {
	"bauer": {"gear": ["hemd_bauer", "aermel_bauer", "hose_bauer", "schuhe_bauer"]},
	"baeuerin_rot": {"gear": ["hemd_bauer", "aermel_bauer", "hose_bauer", "schuhe_bauer"], "colors": {"b": Color(0.80, 0.30, 0.22, 1), "c": Color(0.20, 0.14, 0.10, 0.6)}},
	"waldlaeufer": {"gear": ["wams_waldlaeufer", "aermel_waldlaeufer", "hose_waldlaeufer", "stiefel_waldlaeufer", "kapuze", "schulterschutz_leder"]},
	"wache": {"gear": ["wams_waldlaeufer", "aermel_waldlaeufer", "hose_waldlaeufer", "stiefel_waldlaeufer", "eisenhut", "wappenrock", "guertel"], "hair_override": "Buzzed",
		"colors": {"a": Color(0.20, 0.32, 0.62, 1), "leather": Color(0.55, 0.42, 0.32, 0.6)},
		"cloth": Color(0.18, 0.30, 0.62), "trim": Color(0.92, 0.85, 0.70)},
	"ritter": {"gear": ["wams_waldlaeufer", "aermel_waldlaeufer", "hose_waldlaeufer", "stiefel_waldlaeufer", "brustpanzer", "schulterplatten", "topfhelm", "wappenrock"],
		"colors": {"a": Color(0.30, 0.30, 0.34, 1), "leather": Color(0.40, 0.30, 0.25, 0.7)},
		"cloth": Color(0.68, 0.12, 0.10), "trim": Color(0.95, 0.75, 0.28)},
	"koenig": {"gear": ["hemd_bauer", "aermel_bauer", "hose_bauer", "stiefel_waldlaeufer", "krone", "umhang_wolle", "guertel"],
		"colors": {"b": Color(0.92, 0.86, 0.70, 1), "c": Color(0.42, 0.10, 0.30, 1)},
		"cloth": Color(0.48, 0.10, 0.35), "trim": Color(0.95, 0.75, 0.28), "fur": Color(0.95, 0.93, 0.88)},
	"bandit": {"gear": ["wams_waldlaeufer", "aermel_waldlaeufer", "hose_waldlaeufer", "stiefel_waldlaeufer", "kapuze", "gesichtstuch"],
		"colors": {"a": Color(0.32, 0.26, 0.22, 1), "leather": Color(0.45, 0.33, 0.25, 0.6)}, "cloth": Color(0.45, 0.12, 0.10)},
	"nordmann": {"gear": ["wams_waldlaeufer", "aermel_waldlaeufer", "hose_waldlaeufer", "stiefel_waldlaeufer", "schulterschutz_leder", "nasalhelm", "umhang_wolle", "guertel"], "hair_override": "Long", "beard": true,
		"colors": {"a": Color(0.30, 0.38, 0.50, 1), "leather": Color(0.50, 0.38, 0.28, 0.5)},
		"cloth": Color(0.42, 0.28, 0.18), "trim": Color(0.55, 0.42, 0.30)},
	"gelehrter": {"gear": ["hemd_bauer", "aermel_bauer", "hose_bauer", "schuhe_bauer"], "colors": {"b": Color(0.70, 0.78, 0.92, 1), "c": Color(0.14, 0.18, 0.40, 1)}},
	"schmied": {"gear": ["hemd_bauer", "aermel_bauer", "hose_bauer", "stiefel_waldlaeufer", "schuerze"],
		"colors": {"b": Color(0.62, 0.55, 0.45, 1), "c": Color(0.20, 0.20, 0.22, 0.8)}},
}

static func role(name: String, base := {}) -> Dictionary:
	var o: Dictionary = base.duplicate()
	var r: Dictionary = ROLES.get(name, ROLES["bauer"])
	for k in r:
		if k == "hair_override": o["hair"] = r[k]
		else: o[k] = r[k]
	return o
