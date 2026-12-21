"""
KINGDAWN – Charakter-Export für Blender 4.2+ / 5.x  →  Godot 4 (.glb + .catalog.json)

Was das Skript macht (für JEDES Rig in der Datei, z. B. KD_Human, KD_Skeleton, KD_Goblin):
  1. Prüft das Rig: Name, Transform = Einheit, Pflicht-Knochen (Godot-Humanoid-Namen), Socket-Knochen.
  2. Prüft jedes Slot-Mesh (Name „SLOT__teil[__m|__f]“):
       - Eltern = Rig, Armature-Modifier auf das Rig
       - Transform angewendet (Ort 0, Drehung 0, Skalierung 1), keine negative Skalierung
       - Vertex-Gruppen gehören zu Deform-Knochen, keine ungewichteten Punkte
       - Materialien heißen PAL_<FARBE> (Palette unten)
       - Dreiecks-Budget je Slot (Warnung), Füße auf dem Boden (Warnung)
     Mit --fix werden Transforms angewendet und Gewichte auf 4 Einflüsse begrenzt + normalisiert.
  3. Exportiert eine KOPIE (deine .blend bleibt unverändert):
       - Material je Fläche → Paletten-Nummer in der Farb-Ebene „kd_pal“ (R-Kanal), danach EIN Material „KD_Char“
         → in Godot werden alle Teile zu einem Mesh mit einem Material zusammengefügt (1 Draw-Call je Figur)
       - glTF 2.0 Binär (.glb) mit Skin + Animationen des Rigs
       - <Rig>.catalog.json mit allen Teilen, Slots, Körpertyp, Ausblend-Regeln, Dreiecken, Tags

Aufruf
  In Blender: Scripting → Öffnen → Ausführen (Ausgabeordner unten in OUT_DIR eintragen oder per Argument)
  Kommandozeile:
    blender -b figuren.blend --python kd_char_export.py -- --out C:/Spiel/godot/characters/rigs [--rig KD_Human] [--fix]

Benennung in Blender (Pflicht)
  Rig:         KD_<Name>            (Armature, z. B. KD_Human, KD_Skeleton, KD_Goblin)
  Slot-Mesh:   <SLOT>__<teil>[__m|__f]   z. B. TORSO__plate_01, HAIR__long_02__f, BODY_TORSO__base__m
  Material:    PAL_SKIN, PAL_CLOTH_A, PAL_METAL … (siehe PALETTE)
  Optional als Objekt-Eigenschaft (Object Properties → Custom Properties):
    kd_hides = "HAIR,BEARD"   überschreibt die Standard-Ausblendregel
    kd_tags  = "rost,bandit"  freie Stichworte für den Generator
    kd_tier  = 3              Rüstungsstufe 0–5
"""

import bpy
import json
import math
import os
import re
import sys
from mathutils import Matrix, Vector

# ------------------------------------------------------------------ Einstellungen
OUT_DIR = "//export"            # „//“ = neben der .blend-Datei; per --out überschreibbar
SCHEMA = 1                      # Version des Katalog-Formats (Godot prüft sie)

# Paletten-Plätze: Reihenfolge = Nummer im Shader (0–15). NICHT umsortieren, nur am Ende ergänzen.
PALETTE = ["SKIN", "HAIR", "EYES", "CLOTH_A", "CLOTH_B", "LEATHER", "METAL", "METAL_DARK",
           "TRIM", "HERALD_A", "HERALD_B", "WOOD", "BONE", "ACCENT", "GLOW", "DARK"]

# Alle Slots. BODY_* = Körperteile (werden von Kleidung ausgeblendet), Rest = Ausrüstung.
SLOTS = ["BODY_HEAD", "BODY_TORSO", "BODY_ARMS", "BODY_HANDS", "BODY_LEGS", "BODY_FEET",
         "FACE", "HAIR", "BEARD", "HEADGEAR", "MASK", "TORSO", "TABARD", "ROBE", "CAPE",
         "BELT", "SHOULDER_L", "SHOULDER_R", "ARMS", "HANDS", "LEGS", "FEET"]

# Dreiecks-Richtwerte je Teil (Mobile). Überschreiten = Warnung, kein Abbruch.
TRI_BUDGET = {"BODY_HEAD": 500, "BODY_TORSO": 500, "BODY_ARMS": 300, "BODY_HANDS": 200, "BODY_LEGS": 400,
              "BODY_FEET": 150, "FACE": 250, "HAIR": 600, "BEARD": 300, "HEADGEAR": 700, "MASK": 200,
              "TORSO": 900, "TABARD": 300, "ROBE": 900, "CAPE": 400, "BELT": 200, "SHOULDER_L": 300,
              "SHOULDER_R": 300, "ARMS": 300, "HANDS": 250, "LEGS": 600, "FEET": 300}
TOTAL_BUDGET = 3500             # Richtwert für eine voll ausgerüstete Figur

# Pflicht-Knochen = Godot SkeletonProfileHumanoid (dann klappt das Retargeting der Animationen automatisch)
REQUIRED_BONES = ["Root", "Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
                  "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
                  "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand",
                  "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
                  "RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes"]
# Halte-Punkte für später (Waffen, Schild, Köcher). Nicht verformend, ohne Gewichte.
SOCKETS = ["Socket_HandR", "Socket_HandL", "Socket_Back", "Socket_Hip"]

NAME_RE = re.compile(r"^([A-Z_]+)__([a-z0-9_]+?)(?:__(m|f))?$")


def clean(name):
    """Blender hängt bei gleichen Namen in mehreren Rigs „.001“ an – das zählt nicht zum Teilenamen."""
    return re.sub(r"\.\d+$", "", name)


def default_hides(slot, item):
    """Standard-Ausblendregeln (Clipping vermeiden, Dreiecke sparen). „HAIR~cap“ = Frisur in Mützen-Form
    tauschen (Teil <frisur>_cap), wenn es sie gibt, sonst Haare ausblenden."""
    h = []
    if slot == "HEADGEAR":
        if any(k in item for k in ("closed", "great", "full", "bucket")):
            h += ["HAIR", "BEARD", "FACE", "BODY_HEAD"]   # geschlossener Helm: nichts darunter rendern
        elif any(k in item for k in ("hood", "coif")):
            h += ["HAIR"]
        else:
            h += ["HAIR~cap"]                               # offener Helm, Hut, Mütze, Krone
    elif slot == "MASK":
        h += ["BEARD"]
    elif slot == "TORSO":
        h += ["BODY_TORSO"]
        if any(k in item for k in ("plate", "chain", "gambeson", "coat", "sleeve", "robe", "brigandine")):
            h += ["BODY_ARMS"]
    elif slot == "ROBE":
        h += ["BODY_TORSO", "BODY_ARMS", "BODY_LEGS", "LEGS", "TORSO"]
    elif slot == "LEGS":
        h += ["BODY_LEGS"]
    elif slot == "FEET":
        h += ["BODY_FEET"]
    elif slot == "HANDS":
        h += ["BODY_HANDS"]
    return h


# ------------------------------------------------------------------ Hilfen
class Report:
    def __init__(self):
        self.errors, self.warnings, self.infos = [], [], []

    def err(self, m): self.errors.append(m); print("  FEHLER  ", m)
    def warn(self, m): self.warnings.append(m); print("  WARNUNG ", m)
    def info(self, m): self.infos.append(m); print("  ok      ", m)


def is_identity(m, eps=1e-4):
    return all(abs(m[i][j] - (1.0 if i == j else 0.0)) < eps for i in range(4) for j in range(4))


def tri_count(me):
    return sum(len(p.vertices) - 2 for p in me.polygons)


def args():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    o = {"out": OUT_DIR, "rig": None, "fix": False}
    i = 0
    while i < len(a):
        if a[i] == "--out": o["out"] = a[i + 1]; i += 2
        elif a[i] == "--rig": o["rig"] = a[i + 1]; i += 2
        elif a[i] == "--fix": o["fix"] = True; i += 1
        else: i += 1
    return o


# ------------------------------------------------------------------ Prüfungen
def check_rig(rig, rep):
    if not is_identity(rig.matrix_world):
        rep.err(f"{rig.name}: Rig-Transform ist nicht Einheit (Ort/Drehung/Skalierung anwenden: Strg+A → Alle Transformationen)")
    names = {b.name for b in rig.data.bones}
    missing = [b for b in REQUIRED_BONES if b not in names]
    if missing:
        rep.err(f"{rig.name}: Pflicht-Knochen fehlen: {', '.join(missing)}")
    for s in SOCKETS:
        if s not in names:
            rep.warn(f"{rig.name}: Socket-Knochen {s} fehlt (für Waffen später nötig)")
        elif rig.data.bones[s].use_deform:
            rep.err(f"{rig.name}: {s} darf nicht verformen (Bone-Eigenschaften → Deform aus)")
    if "Root" in names and rig.data.bones["Root"].head_local.length > 1e-3:
        rep.err(f"{rig.name}: Knochen Root muss im Ursprung (0,0,0) liegen – Pivot der Figur = zwischen den Füßen")
    for b in rig.data.bones:
        if b.name not in names or not b.use_deform:
            continue
        if b.name in SOCKETS:
            continue
    rep.info(f"{rig.name}: {len(names)} Knochen geprüft")


def fix_mesh(ob):
    """Transform in die Mesh-Daten schreiben (sicher bei Armature-Eltern im Ursprung) und Gewichte begrenzen."""
    if not is_identity(ob.matrix_basis):
        ob.data.transform(ob.matrix_basis)
        ob.matrix_basis = Matrix.Identity(4)
    if ob.matrix_parent_inverse != Matrix.Identity(4):
        ob.data.transform(ob.matrix_parent_inverse)
        ob.matrix_parent_inverse = Matrix.Identity(4)
    me = ob.data
    for v in me.vertices:
        gs = sorted(((g.group, g.weight) for g in v.groups if g.weight > 0.0), key=lambda x: -x[1])
        keep = gs[:4]
        tot = sum(w for _, w in keep) or 1.0
        for g in list(v.groups):
            ob.vertex_groups[g.group].remove([v.index])
        for gi, w in keep:
            ob.vertex_groups[gi].add([v.index], w / tot, 'REPLACE')
    me.update()


def check_mesh(ob, rig, rep, fix):
    m = NAME_RE.match(clean(ob.name))
    if not m:
        rep.err(f"{ob.name}: Name passt nicht zu SLOT__teil[__m|__f] (Kleinbuchstaben/Ziffern/_ im Teil)")
        return None
    slot, item, body = m.group(1), m.group(2), m.group(3) or ""
    if slot not in SLOTS:
        rep.err(f"{ob.name}: unbekannter Slot {slot} (erlaubt: {', '.join(SLOTS)})")
        return None
    if ob.parent != rig:
        rep.err(f"{ob.name}: Eltern muss {rig.name} sein (Strg+P → Mit Armature-Deform)")
    mods = [md for md in ob.modifiers if md.type == 'ARMATURE']
    if not mods or mods[0].object != rig:
        rep.err(f"{ob.name}: Armature-Modifier auf {rig.name} fehlt")
    if ob.matrix_world.determinant() < 0:
        rep.err(f"{ob.name}: negative Skalierung (gespiegelt) – Normalen wären falsch")
    if fix:
        fix_mesh(ob)
    if not is_identity(ob.matrix_basis) or not is_identity(ob.matrix_parent_inverse):
        rep.err(f"{ob.name}: Transform nicht angewendet (Strg+A oder mit --fix exportieren)")
    deform = {b.name for b in rig.data.bones if b.use_deform}
    bad = [g.name for g in ob.vertex_groups if g.name not in deform]
    if bad:
        rep.err(f"{ob.name}: Vertex-Gruppen ohne passenden Deform-Knochen: {', '.join(bad[:6])}")
    me = ob.data
    unweighted = sum(1 for v in me.vertices if not any(g.weight > 1e-4 for g in v.groups))
    if unweighted:
        rep.err(f"{ob.name}: {unweighted} Punkte ohne Gewicht (bewegen sich nicht mit)")
    over = sum(1 for v in me.vertices if sum(1 for g in v.groups if g.weight > 1e-4) > 4)
    if over:
        rep.warn(f"{ob.name}: {over} Punkte mit mehr als 4 Knochen – Godot nutzt 4 (mit --fix begrenzen)")
    pal = []
    for ms in ob.material_slots:
        nm = ms.material.name.split(".")[0] if ms.material else ""
        if not nm.startswith("PAL_") or nm[4:] not in PALETTE:
            rep.err(f"{ob.name}: Material „{nm or '(leer)'}“ ist kein Paletten-Material (PAL_{'/PAL_'.join(PALETTE[:4])} …)")
        else:
            pal.append(nm[4:])
    if not ob.material_slots:
        rep.err(f"{ob.name}: kein Material – mindestens ein PAL_-Material zuweisen")
    tris = tri_count(me)
    if tris > TRI_BUDGET.get(slot, 800):
        rep.warn(f"{ob.name}: {tris} Dreiecke (Richtwert {slot}: {TRI_BUDGET.get(slot)})")
    zmin = min((ob.matrix_world @ v.co).z for v in me.vertices) if me.vertices else 0.0
    if slot in ("BODY_FEET", "FEET") and abs(zmin) > 0.03:
        rep.warn(f"{ob.name}: tiefster Punkt bei z={zmin:.3f} – Füße sollten auf dem Boden (z=0) stehen")
    hides = ob.get("kd_hides")
    hides = [h.strip() for h in str(hides).split(",") if h.strip()] if hides is not None else default_hides(slot, item)
    tags = [t.strip() for t in str(ob.get("kd_tags", "")).split(",") if t.strip()]
    return {"slot": slot, "item": item, "body": body, "node": clean(ob.name), "hides": hides,
            "tags": tags, "tier": int(ob.get("kd_tier", 0)), "tris": tris, "palette": sorted(set(pal))}


# ------------------------------------------------------------------ Export
def bake_palette(ob, kd_mat):
    """Material je Fläche → Farb-Ebene kd_pal (R = (Nummer + 0,5) / 16, linear), dann ein einziges Material."""
    me = ob.data
    if "kd_pal" in me.color_attributes:
        me.color_attributes.remove(me.color_attributes["kd_pal"])
    ca = me.color_attributes.new("kd_pal", 'FLOAT_COLOR', 'CORNER')
    ids = []
    for ms in ob.material_slots:
        nm = ms.material.name.split(".")[0] if ms.material else "PAL_SKIN"
        ids.append(PALETTE.index(nm[4:]) if nm.startswith("PAL_") and nm[4:] in PALETTE else 0)
    for p in me.polygons:
        pid = ids[p.material_index] if p.material_index < len(ids) else 0
        r = (pid + 0.5) / 16.0
        for li in p.loop_indices:
            ca.data[li].color = (r, 1.0, 1.0, 1.0)   # G = Abnutzung erlaubt (1), B frei
    me.color_attributes.active_color = ca
    me.color_attributes.render_color_index = me.color_attributes.active_color_index
    me.materials.clear()
    me.materials.append(kd_mat)
    for p in me.polygons:
        p.material_index = 0


def export_rig(rig, out_dir, fix):
    rep = Report()
    print(f"\n=== {rig.name} ===")
    check_rig(rig, rep)
    meshes = [o for o in bpy.data.objects if o.type == 'MESH' and o.parent == rig]
    items = []
    for ob in sorted(meshes, key=lambda o: o.name):
        e = check_mesh(ob, rig, rep, fix)
        if e:
            items.append(e)
    seen = {}
    for e in items:
        k = (e["slot"], e["item"], e["body"])
        if k in seen:
            rep.err(f"{e['node']}: doppelt (gleich wie {seen[k]})")
        seen[k] = e["node"]
    if not any(e["slot"].startswith("BODY_") for e in items):
        rep.err(f"{rig.name}: keine BODY_*-Teile – die Grundfigur fehlt")
    if rep.errors:
        print(f"--- {rig.name}: {len(rep.errors)} Fehler – NICHT exportiert")
        return rep
    # Kopie bauen, nur sie exportieren. Objektnamen sind in Blender dateiweit eindeutig: alle anderen Objekte
    # bekommen kurz Platzhalter-Namen, damit die Kopien genau „TORSO__plate_01“ usw. heißen dürfen.
    kd_mat = bpy.data.materials.get("KD_Char") or bpy.data.materials.new("KD_Char")
    kd_mat.diffuse_color = (1, 1, 1, 1)
    base = clean(rig.name)
    held = {}
    for i, o in enumerate(list(bpy.data.objects)):
        held[o] = o.name
        o.name = f"__kdhold_{i}"
    tmp = bpy.data.collections.new("_kd_export_tmp")
    bpy.context.scene.collection.children.link(tmp)
    rig_c = rig.copy(); rig_c.data = rig.data.copy(); tmp.objects.link(rig_c); rig_c.name = base
    if rig.animation_data and rig.animation_data.action:
        rig_c.animation_data_create(); rig_c.animation_data.action = rig.animation_data.action
    copies = []
    for ob in meshes:
        if not NAME_RE.match(clean(held[ob])):
            continue
        c = ob.copy(); c.data = ob.data.copy(); tmp.objects.link(c); c.name = clean(held[ob])
        c.parent = rig_c
        for md in c.modifiers:
            if md.type == 'ARMATURE':
                md.object = rig_c
        bake_palette(c, kd_mat)
        copies.append(c)
    os.makedirs(out_dir, exist_ok=True)
    path = os.path.join(out_dir, base + ".glb")
    bpy.ops.object.select_all(action='DESELECT')
    for o in [rig_c] + copies:
        o.select_set(True)
    bpy.context.view_layer.objects.active = rig_c
    kw = dict(filepath=path, export_format='GLB', use_selection=True, export_apply=False, export_yup=True,
              export_skins=True, export_animations=True, export_def_bones=False, export_normals=True,
              export_tangents=False, export_materials='EXPORT', export_extras=True)
    # Farb-Ebene mitnehmen (Parametername je nach Blender-Version)
    props = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    if "export_vertex_color" in props:
        kw["export_vertex_color"] = 'ACTIVE'
    elif "export_colors" in props:
        kw["export_colors"] = True
    if "export_all_vertex_colors" in props:
        kw["export_all_vertex_colors"] = False
    if "export_active_vertex_color_when_no_material" in props:
        kw["export_active_vertex_color_when_no_material"] = True
    bpy.ops.export_scene.gltf(**kw)
    # Aufräumen: Kopien weg, Originalnamen zurück
    for o in copies + [rig_c]:
        d = o.data
        bpy.data.objects.remove(o, do_unlink=True)
        if d and d.users == 0:
            (bpy.data.meshes if hasattr(d, "polygons") else bpy.data.armatures).remove(d)
    bpy.data.collections.remove(tmp)
    for o, n in held.items():
        o.name = n
    cat = {"schema": SCHEMA, "rig": base, "glb": base + ".glb", "palette": PALETTE, "slots": SLOTS,
           "bones": [b.name for b in rig.data.bones if b.use_deform], "sockets": [s for s in SOCKETS if s in rig.data.bones],
           "items": items}
    with open(os.path.join(out_dir, base + ".catalog.json"), "w", encoding="utf-8") as f:
        json.dump(cat, f, ensure_ascii=False, indent=1)
    full = sum(max((e["tris"] for e in items if e["slot"] == s), default=0) for s in SLOTS if not s.startswith("BODY_"))
    if full > TOTAL_BUDGET:
        rep.warn(f"{base}: voll ausgerüstet bis zu {full} Dreiecke (Richtwert {TOTAL_BUDGET})")
    print(f"--- {base}: {len(items)} Teile → {path}  ({len(rep.warnings)} Warnungen)")
    return rep


def main():
    o = args()
    out = bpy.path.abspath(o["out"])
    if bpy.context.object and bpy.context.object.mode != 'OBJECT':
        bpy.ops.object.mode_set(mode='OBJECT')
    rigs = [ob for ob in bpy.data.objects if ob.type == 'ARMATURE' and ob.name.startswith("KD_")
            and (o["rig"] is None or ob.name == o["rig"])]
    if not rigs:
        print("Kein Rig gefunden (Armature-Name muss mit KD_ beginnen)")
        if bpy.app.background:
            sys.exit(1)
        return
    errors = 0
    for r in rigs:
        errors += len(export_rig(r, out, o["fix"]).errors)
    print(f"\nFertig: {len(rigs)} Rig(s), {errors} Fehler. Ausgabe: {out}")
    if bpy.app.background and errors:
        sys.exit(1)


if __name__ == "__main__":
    main()
