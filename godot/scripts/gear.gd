extends RefCounted
## Ausrüstungs-Katalog und Regeln.
##
## Jedes Teil hat:
##   slot    – genau EIN Teil pro Slot; ein neues Teil ersetzt das alte (nie zwei Brustpanzer übereinander)
##   layer   – Schicht: 0 Körper · 1 Unterkleid · 2 Rüstung · 3 Aufsatz (Helm, Schulter) · 4 Überwurf · 5 Umhang
##   covers  – Körperbereiche, die das Teil VOLLSTÄNDIG bedeckt. Alles aus tieferen Schichten, das dort liegt,
##             wird ausgeblendet → kein Durchstechen, weniger Dreiecke
##   hair    – Haar-Regel bei Kopfteilen: "keep" | "hide" | "short" (kurze Frisur unter Helm/Haube)
##   kind    – "part" (Quaternius-Einzelteil, %s = Male/Female) · "proc" (im Code gebaut, armor.gd) · "glb" (Blender-Datei)
##   tier    – Wertstufe 0–4 (Leinen → Leder → Kette → Platte → Edel); bestimmt später Schutz und Preis
##
## Körperbereiche (aus den Knochen abgeleitet): head, neck, chest, belly, hips, upperarm, forearm, hands, thighs, calves, feet

const SLOTS := ["head", "neck", "torso", "arms", "chest", "shoulders", "over", "belt", "back", "legs", "feet", "bracers", "greaves", "trim"]

const ITEMS := {
	# --- Unterkleidung / Grund-Outfits (Quaternius Standard) ---
	"hemd_bauer":      {"name": "Leinenhemd", "slot": "torso", "layer": 1, "kind": "part", "file": "%s_Peasant_Body", "tier": 0},
	"aermel_bauer":    {"name": "Hemdärmel", "slot": "arms", "layer": 1, "kind": "part", "file": "%s_Peasant_Arms", "tier": 0},
	"hose_bauer":      {"name": "Wollhose", "slot": "legs", "layer": 1, "kind": "part", "file": "%s_Peasant_Legs", "tier": 0},
	"schuhe_bauer":    {"name": "Bundschuhe", "slot": "feet", "layer": 1, "kind": "part", "file": "%s_Peasant_Feet", "tier": 0},
	"wams_waldlaeufer": {"name": "Waldläuferwams", "slot": "torso", "layer": 1, "kind": "part", "file": "%s_Ranger_Body", "tier": 1},
	"aermel_waldlaeufer": {"name": "Lederärmel", "slot": "arms", "layer": 1, "kind": "part", "file": "%s_Ranger_Arms", "tier": 1},
	"hose_waldlaeufer": {"name": "Reiterhose", "slot": "legs", "layer": 1, "kind": "part", "file": "%s_Ranger_Legs", "tier": 1},
	"stiefel_waldlaeufer": {"name": "Schnallenstiefel", "slot": "feet", "layer": 1, "kind": "part", "file": {"Male": "Male_Ranger_Feet_Boots", "Female": "Female_Ranger_Feet"}, "tier": 1},
	"kapuze":          {"name": "Kapuze", "slot": "head", "layer": 3, "kind": "part", "file": "%s_Ranger_Head_Hood", "hair": "hide", "tier": 1},
	"schulterschutz_leder": {"name": "Schulterschutz", "slot": "shoulders", "layer": 3, "kind": "part", "file": {"Male": "Male_Ranger_Acc_Pauldron", "Female": "Female_Ranger_Acc_Pauldrons"}, "tier": 1},
	# --- Rüstung (im Code gebaut; werden Schritt für Schritt durch Blender-Teile ersetzt) ---
	"eisenhut":        {"name": "Eisenhut", "slot": "head", "layer": 3, "kind": "proc", "build": "helm_kettle", "hair": "short", "tier": 2},
	"nasalhelm":       {"name": "Nasalhelm", "slot": "head", "layer": 3, "kind": "proc", "build": "helm_nasal", "hair": "short", "tier": 2},
	"topfhelm":        {"name": "Topfhelm", "slot": "head", "layer": 3, "kind": "glb", "file": "res://assets/gear/GreatHelm_%s.glb", "mat": "metal", "hair": "hide", "covers": ["head"], "tier": 3},
	"krone":           {"name": "Krone", "slot": "head", "layer": 3, "kind": "proc", "build": "crown", "hair": "keep", "tier": 4},
	"brustpanzer":     {"name": "Brustpanzer", "slot": "chest", "layer": 2, "kind": "glb", "file": "res://assets/gear/Cuirass_%s.glb", "mat": "metal", "covers": ["chest", "belly"], "tier": 3},
	"schulterplatten": {"name": "Schulterplatten", "slot": "shoulders", "layer": 3, "kind": "glb", "file": "res://assets/gear/Pauldrons_%s.glb", "mat": "metal", "tier": 3},
	"kettenbruenne":   {"name": "Kettenbrünne", "slot": "neck", "layer": 3, "kind": "glb", "file": "res://assets/gear/Aventail_%s.glb", "mat": "mail", "covers": ["neck"], "tier": 3},
	"armschienen":     {"name": "Armschienen", "slot": "bracers", "layer": 3, "kind": "glb", "file": "res://assets/gear/Vambraces_%s.glb", "mat": "metal", "covers": ["forearm"], "tier": 3},
	"beinschienen":    {"name": "Beinschienen", "slot": "greaves", "layer": 3, "kind": "glb", "file": "res://assets/gear/Greaves_%s.glb", "mat": "metal", "covers": ["calves"], "tier": 3},
	"wappenrock":      {"name": "Wappenrock", "slot": "over", "layer": 4, "kind": "proc", "build": "tabard", "tier": 1},
	"schuerze":        {"name": "Lederschürze", "slot": "over", "layer": 4, "kind": "proc", "build": "apron", "tier": 1},
	"guertel":         {"name": "Gürtel", "slot": "belt", "layer": 4, "kind": "proc", "build": "belt", "tier": 0},
	"gesichtstuch":    {"name": "Gesichtstuch", "slot": "neck", "layer": 3, "kind": "proc", "build": "scarf", "tier": 0},
	"fusslappen":      {"name": "Fußlappen", "slot": "feet", "layer": 2, "kind": "proc", "build": "wraps", "tier": 0},
	"strick":          {"name": "Strick", "slot": "belt", "layer": 4, "kind": "proc", "build": "rope", "tier": 0},
	"umhang_einfach":  {"name": "Umhang", "slot": "back", "layer": 5, "kind": "proc", "build": "cape", "tier": 1},
	"robe":            {"name": "Robe", "slot": "over", "layer": 4, "kind": "glb", "file": "res://assets/gear/Robe_%s.glb", "mat": "wool", "covers": ["chest", "belly", "hips", "thighs", "calves", "upperarm", "forearm"], "tier": 2},
	"robe_borte":      {"name": "Borte", "slot": "trim", "layer": 4, "kind": "glb", "file": "res://assets/gear/RobeTrim_%s.glb", "mat": "trim", "tier": 3},
	"pelzkragen":      {"name": "Hermelinkragen", "slot": "neck", "layer": 5, "kind": "glb", "file": "res://assets/gear/FurCollar_%s.glb", "mat": "fur", "tier": 4},
	"umhang_wolle":    {"name": "Wollumhang", "slot": "back", "layer": 5, "kind": "glb", "file": "res://assets/gear/Cape_%s.glb", "tier": 1},
}

## Grund-Ausstattung je Quaternius-Outfit (für ältere Aufrufe mit "outfit")
const OUTFIT_SETS := {
	"Peasant": ["hemd_bauer", "aermel_bauer", "hose_bauer", "schuhe_bauer"],
	"Ranger": ["wams_waldlaeufer", "aermel_waldlaeufer", "hose_waldlaeufer", "stiefel_waldlaeufer", "kapuze", "schulterschutz_leder"],
}

## Knochen → Körperbereich
static func region_of(bone: String) -> String:
	if bone == "Head": return "head"
	if bone == "neck_01": return "neck"
	if bone in ["spine_02", "spine_03"] or bone.begins_with("clavicle"): return "chest"
	if bone == "spine_01": return "belly"
	if bone == "pelvis" or bone == "root": return "hips"
	if bone.begins_with("upperarm"): return "upperarm"
	if bone.begins_with("lowerarm"): return "forearm"
	if bone.begins_with("hand") or bone.begins_with("index") or bone.begins_with("middle") or bone.begins_with("ring") \
		or bone.begins_with("pinky") or bone.begins_with("thumb"): return "hands"
	if bone.begins_with("thigh"): return "thighs"
	if bone.begins_with("calf"): return "calves"
	return "feet"

static func file_for(item: Dictionary, g: String) -> String:
	var f = item["file"]
	if f is Dictionary: return f[g]
	return (f as String) % g if (f as String).contains("%s") else f

static var _filter_cache := {}

## Dreiecke entfernen, deren Ecken alle (≥ 90 %) an Knochen der verdeckten Bereiche hängen.
## Ergebnis wird je (Mesh, Bereiche) zwischengespeichert → mehrere gleiche Figuren teilen sich die Daten.
static func filtered(mesh: Mesh, skin: Skin, regions: Array) -> Mesh:
	if regions.is_empty() or skin == null: return mesh
	var rs := regions.duplicate(); rs.sort()
	var key := "%d|%s" % [mesh.get_rid().get_id(), ",".join(rs)]
	if _filter_cache.has(key): return _filter_cache[key]
	var hidden := {}
	for i in skin.get_bind_count():
		var n := String(skin.get_bind_name(i))
		if regions.has(region_of(n)): hidden[i] = true
	var out := ArrayMesh.new()
	var removed := 0
	for s in mesh.get_surface_count():
		var a: Array = mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var wts: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		if bones.is_empty() or idx.is_empty():
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, mesh.surface_get_format(s))
			out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s)); continue
		var per := bones.size() / v.size()
		var cov := PackedByteArray(); cov.resize(v.size())
		for vi in v.size():
			var w := 0.0
			for k in per:
				if hidden.has(bones[vi * per + k]): w += wts[vi * per + k]
			cov[vi] = 1 if w >= 0.9 else 0
		var keep := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			if cov[idx[t]] == 1 and cov[idx[t + 1]] == 1 and cov[idx[t + 2]] == 1:
				removed += 1; continue
			keep.append(idx[t]); keep.append(idx[t + 1]); keep.append(idx[t + 2])
		if keep.is_empty(): continue
		a[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, mesh.surface_get_format(s) & ~Mesh.ARRAY_FORMAT_INDEX | Mesh.ARRAY_FORMAT_INDEX)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s))
	_filter_cache[key] = out
	return out
