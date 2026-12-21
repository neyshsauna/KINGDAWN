"""
KINGDAWN – Demo-Figuren für den ersten Durchlauf (Blender 4.2+ / 5.x)

Baut in einer LEEREN Datei drei vollständige Rigs mit kantigen Platzhalter-Teilen, alle schon richtig benannt,
gewichtet und mit Paletten-Materialien:
  KD_Human     Mann/Frau, Gesichter, Frisuren, Bärte, Kleidung, Leder/Kette/Platte, Helme, Umhänge …
  KD_Skeleton  Skelett-Krieger/-Wächter (eigene, dünne Proportionen, gleiche Knochennamen)
  KD_Goblin    Kobold Späher/Krieger/Schamane (klein, großer Kopf, Ohren)
Damit kannst du Exporter + Godot-Seite sofort testen und danach Teil für Teil durch echte Modelle ersetzen
(gleicher Objektname = gleicher Platz im System).

Aufruf:  blender -b --factory-startup --python kd_char_demo.py -- --save C:/Spiel/blender/kd_demo.blend
         (ohne --save bleibt alles in der offenen Datei)
"""

import bpy
import bmesh
import sys
from mathutils import Vector, Matrix

PALETTE = ["SKIN", "HAIR", "EYES", "CLOTH_A", "CLOTH_B", "LEATHER", "METAL", "METAL_DARK",
           "TRIM", "HERALD_A", "HERALD_B", "WOOD", "BONE", "ACCENT", "GLOW", "DARK"]
# Vorschaufarben in Blender (im Spiel färbt der Shader je Figur neu)
PREVIEW = {"SKIN": (0.8, 0.55, 0.4), "HAIR": (0.25, 0.15, 0.08), "EYES": (0.05, 0.05, 0.08), "CLOTH_A": (0.55, 0.45, 0.3),
           "CLOTH_B": (0.3, 0.35, 0.25), "LEATHER": (0.35, 0.2, 0.1), "METAL": (0.6, 0.62, 0.65), "METAL_DARK": (0.3, 0.3, 0.32),
           "TRIM": (0.75, 0.6, 0.2), "HERALD_A": (0.15, 0.25, 0.6), "HERALD_B": (0.85, 0.8, 0.6), "WOOD": (0.45, 0.3, 0.15),
           "BONE": (0.85, 0.82, 0.7), "ACCENT": (0.6, 0.1, 0.1), "GLOW": (0.4, 1.0, 0.5), "DARK": (0.08, 0.07, 0.07)}


def mat(key):
    n = "PAL_" + key
    m = bpy.data.materials.get(n)
    if not m:
        m = bpy.data.materials.new(n)
        m.diffuse_color = PREVIEW[key] + (1.0,)
    return m


# ------------------------------------------------------------------ Rig
def build_rig(name, s):
    """Humanoid-Skelett mit Godot-Humanoid-Namen in A-Pose (Arme 45° nach unten). s = Proportionen."""
    arm = bpy.data.armatures.new(name)
    ob = bpy.data.objects.new(name, arm)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm.edit_bones

    def bone(n, h, t, parent=None, deform=True):
        b = eb.new(n); b.head = Vector(h); b.tail = Vector(t); b.use_deform = deform
        if parent: b.parent = eb[parent]
        return b

    H, k = s["hip"], s["torso"]
    bone("Root", (0, 0, 0), (0, 0.15, 0), None, False)
    bone("Hips", (0, 0, H), (0, 0, H + 0.1 * k), "Root")
    bone("Spine", (0, 0, H + 0.1 * k), (0, 0, H + 0.24 * k), "Hips")
    bone("Chest", (0, 0, H + 0.24 * k), (0, 0, H + 0.36 * k), "Spine")
    bone("UpperChest", (0, 0, H + 0.36 * k), (0, 0, H + 0.5 * k), "Chest")
    nz = H + 0.5 * k
    bone("Neck", (0, 0, nz), (0, 0, nz + s["neck"]), "UpperChest")
    bone("Head", (0, 0, nz + s["neck"]), (0, 0, nz + s["neck"] + s["head"]), "Neck")
    sw, al = s["shoulder"], s["arm"]
    for side, x in (("Left", 1), ("Right", -1)):
        sz = nz - 0.04 * k
        bone(side + "Shoulder", (0.04 * x, 0, sz), (sw * x, 0, sz), "UpperChest")
        e = Vector((sw * x + al * 0.707 * x, 0, sz - al * 0.707))
        w = e + Vector((al * 0.9 * 0.707 * x, 0, -al * 0.9 * 0.707))
        bone(side + "UpperArm", (sw * x, 0, sz), e, side + "Shoulder")
        bone(side + "LowerArm", e, w, side + "UpperArm")
        hd = w + Vector((s["hand"] * 0.707 * x, 0, -s["hand"] * 0.707))
        bone(side + "Hand", w, hd, side + "LowerArm")
        bone("Socket_Hand" + side[0], hd, hd + Vector((0, -0.08, 0)), side + "Hand", False)
        lx = s["legx"] * x
        bone(side + "UpperLeg", (lx, 0, H - 0.04), (lx, 0, H * 0.53), "Hips")
        bone(side + "LowerLeg", (lx, 0, H * 0.53), (lx, 0, 0.08), side + "UpperLeg")
        bone(side + "Foot", (lx, 0, 0.08), (lx, -s["foot"] * 0.6, 0.03), side + "LowerLeg")
        bone(side + "Toes", (lx, -s["foot"] * 0.6, 0.03), (lx, -s["foot"], 0.03), side + "Foot")
    bone("Socket_Back", (0, 0.14, H + 0.4 * k), (0, 0.14, H + 0.55 * k), "UpperChest", False)
    bone("Socket_Hip", (-0.18, 0, H), (-0.18, -0.1, H), "Hips", False)
    bpy.ops.object.mode_set(mode='OBJECT')
    return ob


def bone_pts(rig, n):
    b = rig.data.bones[n]
    return b.head_local.copy(), b.tail_local.copy()


# ------------------------------------------------------------------ Teile
class Part:
    """Ein Slot-Mesh aus kantigen Blöcken. box(Knochen, Anteil-von, Anteil-bis, Dicke, Farbe) legt einen Block
    entlang des Knochens; boxw(Mitte, Größe, Knochen, Farbe) einen Block an freier Stelle."""

    def __init__(self, rig, name):
        self.rig, self.name = rig, name
        self.bm = bmesh.new()
        self.mats, self.groups = [], []
        self.vgroup = {}

    def _mi(self, key):
        if key not in self.mats: self.mats.append(key)
        return self.mats.index(key)

    def _add(self, mtx, bone, key, taper=1.0):
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=mtx)
        mi = self._mi(key)
        for f in self.bm.faces:
            if f.verts[0] in res["verts"]: f.material_index = mi
        if taper != 1.0:   # Kegel-Form: oberes Ende schmaler/breiter → facettierte Silhouette
            loc = mtx.inverted()
            for v in res["verts"]:
                if (loc @ v.co).z > 0: v.co = mtx @ (Matrix.Diagonal((taper, taper, 1)) @ (loc @ v.co))
        for v in res["verts"]: self.vgroup[v] = bone

    def box(self, bone, a, b, w, d, key, off=(0, 0, 0), taper=1.0):
        h, t = bone_pts(self.rig, bone)
        p0, p1 = h.lerp(t, a), h.lerp(t, b)
        z = (p1 - p0); ln = max(z.length, 0.001); z.normalize()
        x = Vector((1, 0, 0)) if abs(z.x) < 0.9 else Vector((0, 1, 0))
        y = z.cross(x).normalized(); x = y.cross(z).normalized()
        rot = Matrix((x, y, z)).transposed().to_4x4()
        c = (p0 + p1) * 0.5 + Vector(off)
        self._add(Matrix.Translation(c) @ rot @ Matrix.Diagonal((w, d, ln, 1)), bone, key, taper)

    def boxw(self, center, size, bone, key, taper=1.0):
        self._add(Matrix.Translation(Vector(center)) @ Matrix.Diagonal((size[0], size[1], size[2], 1)), bone, key, taper)

    def done(self, props=None):
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        for k in self.mats: me.materials.append(mat(k))
        for p in me.polygons: p.use_smooth = False   # flach schattiert = Low-Poly-Look
        vmap = {}
        for v, bn in self.vgroup.items():
            vmap.setdefault(bn, []).append(v.index)
        for bn, idx in vmap.items():
            ob.vertex_groups.new(name=bn).add(idx, 1.0, 'REPLACE')
        ob.parent = self.rig
        md = ob.modifiers.new("Armature", 'ARMATURE'); md.object = self.rig
        for k, v in (props or {}).items(): ob[k] = v
        self.bm.free()
        return ob


def P(rig, name): return Part(rig, name)


def limbs(p, s, key_arm, key_leg, arm_w=0.09, leg_w=0.12, lower=True, upper=True):
    for side in ("Left", "Right"):
        if upper:
            p.box(side + "UpperArm", 0, 1, arm_w, arm_w, key_arm, taper=0.85)
            p.box(side + "LowerArm", 0, 1, arm_w * 0.9, arm_w * 0.9, key_arm, taper=0.85)
        if lower:
            p.box(side + "UpperLeg", 0, 1, leg_w, leg_w, key_leg, taper=0.8)
            p.box(side + "LowerLeg", 0, 1, leg_w * 0.85, leg_w * 0.85, key_leg, taper=0.85)


# ------------------------------------------------------------------ Mensch
HUMAN = {"hip": 0.95, "torso": 1.0, "neck": 0.08, "head": 0.27, "shoulder": 0.17, "arm": 0.28, "hand": 0.09,
         "legx": 0.1, "foot": 0.22}


def human(rig):
    s = HUMAN
    for bt, sh, hp in (("m", 0.40, 0.30), ("f", 0.32, 0.34)):
        p = P(rig, f"BODY_TORSO__base__{bt}")
        p.box("Chest", -0.1, 1.0, sh * 0.85, 0.22, "SKIN", taper=1.15)
        p.box("UpperChest", 0, 1.0, sh, 0.22, "SKIN", taper=0.8)
        p.box("Hips", -0.2, 1.0, hp, 0.21, "CLOTH_B")
        p.box("Spine", 0, 1.0, sh * 0.8, 0.2, "SKIN")
        p.box("Neck", 0, 1.0, 0.09, 0.09, "SKIN")
        p.done()
        p = P(rig, f"BODY_LEGS__base__{bt}")
        for side in ("Left", "Right"):
            p.box(side + "UpperLeg", 0, 1, 0.13 if bt == "m" else 0.14, 0.13, "CLOTH_B", taper=0.8)
            p.box(side + "LowerLeg", 0, 1, 0.1, 0.1, "SKIN", taper=0.85)
        p.done()
    p = P(rig, "BODY_HEAD__base")
    p.box("Head", 0, 0.9, 0.22, 0.24, "SKIN", taper=0.9)
    p.box("Head", 0.15, 0.4, 0.08, 0.05, "SKIN", off=(0, -0.13, 0))
    p.done()
    p = P(rig, "BODY_ARMS__base")
    for side in ("Left", "Right"):
        p.box(side + "UpperArm", 0, 1, 0.08, 0.08, "SKIN", taper=0.85)
        p.box(side + "LowerArm", 0, 1, 0.07, 0.07, "SKIN", taper=0.85)
    p.done()
    p = P(rig, "BODY_HANDS__base")
    for side in ("Left", "Right"): p.box(side + "Hand", 0, 1, 0.08, 0.04, "SKIN")
    p.done()
    p = P(rig, "BODY_FEET__base")
    for side in ("Left", "Right"):
        p.box(side + "Foot", -0.3, 1, 0.1, 0.06, "SKIN"); p.box(side + "Toes", 0, 1, 0.1, 0.05, "SKIN")
    p.done()
    # Gesichter: Augen, Brauen (Haarfarbe), Mund
    hz = 1.0
    for i, (ew, by, mw) in enumerate(((0.04, 0.0, 0.07), (0.05, 0.02, 0.05), (0.035, -0.01, 0.09))):
        p = P(rig, f"FACE__face_0{i + 1}")
        h, t = bone_pts(rig, "Head")
        for x in (0.05, -0.05):
            p.boxw((x, -0.122, h.z + 0.13), (ew, 0.01, 0.035), "Head", "EYES")
            p.boxw((x, -0.122, h.z + 0.165 + by), (ew + 0.02, 0.012, 0.015), "Head", "HAIR")
        p.boxw((0, -0.122, h.z + 0.065), (mw, 0.01, 0.012), "Head", "DARK")
        p.done()
    hz = bone_pts(rig, "Head")[0].z
    # Frisuren (+ _cap-Varianten für Hüte/offene Helme)
    for nm, long_, top in (("short_01", 0.0, 0.06), ("long_01", 0.22, 0.05), ("bun_01", 0.12, 0.05)):
        for cap in (False, True):
            p = P(rig, f"HAIR__{nm}{'_cap' if cap else ''}")
            if not cap: p.boxw((0, 0.0, hz + 0.25), (0.24, 0.26, top), "Head", "HAIR")
            p.boxw((0, 0.075, hz + 0.16 - long_ * 0.4), (0.24, 0.1, 0.18 + long_), "Head", "HAIR")
            p.boxw((0.115, 0.0, hz + 0.17), (0.02, 0.2, 0.12), "Head", "HAIR")
            p.boxw((-0.115, 0.0, hz + 0.17), (0.02, 0.2, 0.12), "Head", "HAIR")
            if nm == "bun_01" and not cap: p.boxw((0, 0.12, hz + 0.24), (0.1, 0.08, 0.08), "Head", "HAIR")
            p.done()
    for nm, h_, w_ in (("full_01", 0.12, 0.2), ("goatee_01", 0.08, 0.07)):
        p = P(rig, f"BEARD__{nm}")
        p.boxw((0, -0.115, hz + 0.05), (w_, 0.05, h_), "Head", "HAIR", taper=0.8)
        p.done()
    # Kopfbedeckungen
    def helm(nm, closed, crest=False, props=None):
        p = P(rig, f"HEADGEAR__{nm}")
        p.boxw((0, 0, hz + 0.16), (0.27, 0.29, 0.26 if closed else 0.16), "Head", "METAL", taper=0.85)
        if closed:
            p.boxw((0, -0.146, hz + 0.15), (0.2, 0.01, 0.025), "Head", "DARK")    # Sehschlitz
        else:
            p.boxw((0, -0.12, hz + 0.1), (0.03, 0.03, 0.12), "Head", "METAL")     # Nasenschutz
        if crest: p.boxw((0, 0, hz + 0.33), (0.03, 0.22, 0.08), "Head", "HERALD_A")
        p.done(props)
    helm("helm_open_01", False, props={"kd_tier": 2})
    helm("helm_closed_01", True, props={"kd_tier": 4})
    helm("helm_great_01", True, crest=True, props={"kd_tier": 5})
    p = P(rig, "HEADGEAR__hood_01")
    p.boxw((0, 0.01, hz + 0.16), (0.29, 0.3, 0.3), "Head", "CLOTH_A", taper=0.7)
    p.boxw((0, 0.12, hz - 0.02), (0.3, 0.1, 0.12), "Head", "CLOTH_A")
    p.done()
    p = P(rig, "HEADGEAR__coif_01")
    p.boxw((0, 0.01, hz + 0.14), (0.28, 0.29, 0.3), "Head", "METAL_DARK", taper=0.85)
    p.done({"kd_tier": 2})
    p = P(rig, "HEADGEAR__hat_01")
    p.boxw((0, 0, hz + 0.23), (0.36, 0.36, 0.02), "Head", "LEATHER")
    p.boxw((0, 0, hz + 0.28), (0.22, 0.22, 0.1), "Head", "LEATHER", taper=0.85)
    p.done()
    p = P(rig, "HEADGEAR__cap_01")
    p.boxw((0, 0.01, hz + 0.25), (0.26, 0.27, 0.08), "Head", "CLOTH_B", taper=0.9)
    p.done()
    p = P(rig, "HEADGEAR__kettle_01")
    p.boxw((0, 0, hz + 0.22), (0.38, 0.38, 0.02), "Head", "METAL")
    p.boxw((0, 0, hz + 0.27), (0.24, 0.24, 0.1), "Head", "METAL", taper=0.75)
    p.done({"kd_tier": 2})
    p = P(rig, "MASK__scarf_01")
    p.boxw((0, -0.01, hz + 0.06), (0.25, 0.26, 0.1), "Head", "ACCENT")
    p.done()
    # Oberkörper
    def torso(nm, key, sleeves, long_=0.0, tier=0, extra=None):
        p = P(rig, f"TORSO__{nm}")
        p.box("Chest", -0.1, 1.0, 0.38, 0.25, key, taper=1.1)
        p.box("UpperChest", 0, 1.05, 0.42, 0.25, key, taper=0.8)
        p.box("Spine", 0, 1.0, 0.36, 0.24, key)
        p.box("Hips", -0.2 - long_, 1.0, 0.36, 0.24, key)
        if sleeves: limbs(p, HUMAN, key, key, arm_w=0.1, lower=False)
        if extra: extra(p)
        p.done({"kd_tier": tier})
    torso("shirt_01", "CLOTH_A", True)
    torso("tunic_01", "CLOTH_A", True, 0.25, extra=lambda p: p.box("Hips", 0.2, 0.4, 0.37, 0.25, "LEATHER"))
    torso("vest_01", "LEATHER", False, extra=lambda p: limbs(p, HUMAN, "CLOTH_A", "CLOTH_A", arm_w=0.095, lower=False))
    torso("apron_01", "CLOTH_A", True, extra=lambda p: p.box("Spine", -1.6, 1.0, 0.34, 0.27, "LEATHER", off=(0, -0.01, 0)))
    torso("gambeson_01", "CLOTH_B", True, 0.3, tier=1)
    torso("leather_01", "LEATHER", True, 0.15, tier=1)
    torso("chain_01", "METAL_DARK", True, 0.3, tier=2)
    torso("plate_01", "METAL", True, 0.1, tier=4, extra=lambda p: p.box("UpperChest", 0.1, 0.9, 0.44, 0.27, "METAL", taper=0.9))
    torso("brigandine_01", "CLOTH_A", True, 0.2, tier=3, extra=lambda p: p.box("Chest", 0, 1, 0.4, 0.27, "METAL_DARK"))
    p = P(rig, "TABARD__tabard_01")
    p.box("Chest", -1.5, 1.1, 0.34, 0.27, "HERALD_A")
    p.box("Chest", 0.1, 0.8, 0.08, 0.275, "HERALD_B")
    p.box("Hips", -2.5, 0.2, 0.32, 0.255, "HERALD_A")
    p.done()
    for nm, key in (("robe_01", "CLOTH_A"), ("dress_01", "CLOTH_A")):
        p = P(rig, f"ROBE__{nm}" + ("__f" if nm == "dress_01" else ""))
        p.box("UpperChest", 0, 1.05, 0.4, 0.25, key, taper=0.8)
        p.box("Chest", 0, 1.0, 0.36, 0.24, key)
        p.box("Spine", 0, 1.0, 0.34, 0.23, key)
        p.boxw((0, 0.0, 0.5), (0.5, 0.36, 0.95), "Hips", key, taper=0.62)
        limbs(p, HUMAN, key, key, arm_w=0.1, lower=False)
        p.box("Hips", 0.3, 0.6, 0.37, 0.25, "TRIM")
        p.done()
    for nm, ln in (("cape_01", 0.75), ("cloak_01", 0.95)):
        p = P(rig, f"CAPE__{nm}")
        uc = bone_pts(rig, "UpperChest")[1]
        p.boxw((0, 0.15, uc.z - ln * 0.5), (0.46, 0.03, ln), "UpperChest", "CLOTH_B", taper=0.75)
        if nm == "cloak_01": p.boxw((0, 0.02, uc.z + 0.02), (0.44, 0.3, 0.06), "UpperChest", "CLOTH_B")
        p.done()
    p = P(rig, "BELT__belt_01")
    p.box("Hips", 0.25, 0.45, 0.38, 0.26, "LEATHER")
    p.boxw((0.0, -0.13, bone_pts(rig, "Hips")[0].z + 0.035), (0.05, 0.02, 0.04), "Hips", "TRIM")
    p.done()
    for side, x in (("L", 1), ("R", -1)):
        sh = bone_pts(rig, ("Left" if x > 0 else "Right") + "UpperArm")[0]
        for nm, key, sz, tier in (("pauldron_01", "METAL", 0.17, 3), ("leather_01", "LEATHER", 0.14, 1)):
            p = P(rig, f"SHOULDER_{side}__{nm}")
            p.boxw((sh.x + 0.02 * x, 0, sh.z + 0.03), (sz, sz * 1.05, 0.06), ("Left" if x > 0 else "Right") + "UpperArm", key)
            p.boxw((sh.x + 0.05 * x, 0, sh.z - 0.02), (sz * 0.8, sz, 0.05), ("Left" if x > 0 else "Right") + "UpperArm", key)
            p.done({"kd_tier": tier})
    for nm, key in (("bracers_01", "LEATHER"), ("vambrace_01", "METAL")):
        p = P(rig, f"ARMS__{nm}")
        for side in ("Left", "Right"): p.box(side + "LowerArm", 0.15, 0.95, 0.095, 0.095, key)
        p.done()
    for nm, key in (("gloves_01", "LEATHER"), ("gauntlets_01", "METAL")):
        p = P(rig, f"HANDS__{nm}")
        for side in ("Left", "Right"): p.box(side + "Hand", -0.1, 1.0, 0.09, 0.05, key)
        p.done()
    for nm, key, tier in (("trousers_01", "CLOTH_B", 0), ("chausses_01", "METAL_DARK", 2), ("plate_01", "METAL", 4)):
        p = P(rig, f"LEGS__{nm}")
        p.box("Hips", -0.2, 0.5, 0.35, 0.23, key)
        limbs(p, HUMAN, key, key, leg_w=0.14, upper=False)
        p.done({"kd_tier": tier})
    for nm, key, h_ in (("boots_01", "LEATHER", 0.45), ("shoes_01", "LEATHER", 0.08), ("sabatons_01", "METAL", 0.35)):
        p = P(rig, f"FEET__{nm}")
        for side in ("Left", "Right"):
            p.box(side + "Foot", -0.3, 1, 0.12, 0.08, key); p.box(side + "Toes", 0, 1, 0.12, 0.06, key)
            if h_ > 0.1: p.box(side + "LowerLeg", 1 - h_, 1.0, 0.12, 0.12, key)
        p.done()


# ------------------------------------------------------------------ Skelett
SKEL = dict(HUMAN, shoulder=0.16, torso=0.95, head=0.25)


def skeleton(rig):
    p = P(rig, "BODY_HEAD__base")
    hz = bone_pts(rig, "Head")[0].z
    p.box("Head", 0.1, 0.95, 0.2, 0.22, "BONE", taper=0.85)
    p.boxw((0, -0.06, hz + 0.02), (0.15, 0.12, 0.07), "Head", "BONE")
    for x in (0.045, -0.045): p.boxw((x, -0.112, hz + 0.13), (0.05, 0.01, 0.045), "Head", "DARK")
    p.done()
    p = P(rig, "BODY_TORSO__base")
    for b in ("Spine", "Chest", "Neck"): p.box(b, 0, 1, 0.05, 0.05, "BONE")
    for i in range(4): p.box("Chest", i * 0.25, i * 0.25 + 0.12, 0.3 - i * 0.02, 0.18, "BONE")
    p.box("UpperChest", 0.5, 0.7, 0.36, 0.06, "BONE")
    p.box("Hips", 0.0, 0.6, 0.28, 0.14, "BONE", taper=1.2)
    p.done()
    p = P(rig, "BODY_ARMS__base")
    for side in ("Left", "Right"):
        p.box(side + "UpperArm", 0, 1, 0.04, 0.04, "BONE"); p.box(side + "LowerArm", 0, 1, 0.035, 0.035, "BONE")
    p.done()
    p = P(rig, "BODY_HANDS__base")
    for side in ("Left", "Right"): p.box(side + "Hand", 0, 1, 0.07, 0.03, "BONE")
    p.done()
    p = P(rig, "BODY_LEGS__base")
    for side in ("Left", "Right"):
        p.box(side + "UpperLeg", 0, 1, 0.045, 0.045, "BONE"); p.box(side + "LowerLeg", 0, 1, 0.04, 0.04, "BONE")
    p.done()
    p = P(rig, "BODY_FEET__base")
    for side in ("Left", "Right"): p.box(side + "Foot", -0.2, 1, 0.08, 0.04, "BONE"); p.box(side + "Toes", 0, 1, 0.08, 0.03, "BONE")
    p.done()
    p = P(rig, "FACE__glow_01")
    for x in (0.045, -0.045): p.boxw((x, -0.114, hz + 0.13), (0.025, 0.01, 0.02), "Head", "GLOW")
    p.done()
    for nm, closed in (("helm_open_01", False), ("helm_closed_01", True)):
        p = P(rig, f"HEADGEAR__{nm}")
        p.boxw((0, 0, hz + 0.15), (0.25, 0.27, 0.24 if closed else 0.14), "Head", "METAL_DARK", taper=0.85)
        if closed: p.boxw((0, -0.136, hz + 0.14), (0.18, 0.01, 0.025), "Head", "DARK")
        p.done({"kd_tier": 4 if closed else 2})
    p = P(rig, "TORSO__rags_01")
    p.box("Chest", -0.2, 1.0, 0.33, 0.2, "CLOTH_A", taper=1.1)
    p.box("Hips", -0.6, 0.8, 0.31, 0.18, "CLOTH_A", taper=1.3)
    p.done({"kd_tags": "zerrissen", "kd_hides": "BODY_TORSO"})  # Knochenarme bleiben sichtbar
    p = P(rig, "TORSO__chain_01")
    p.box("Chest", -0.2, 1.0, 0.34, 0.21, "METAL_DARK", taper=1.1)
    p.box("UpperChest", 0, 1.0, 0.38, 0.21, "METAL_DARK", taper=0.85)
    p.box("Hips", -0.5, 0.8, 0.32, 0.19, "METAL_DARK")
    p.done({"kd_tier": 2, "kd_hides": "BODY_TORSO"})
    sh = bone_pts(rig, "LeftUpperArm")[0]
    p = P(rig, "SHOULDER_L__pauldron_01")
    p.boxw((sh.x + 0.02, 0, sh.z + 0.03), (0.15, 0.16, 0.06), "LeftUpperArm", "METAL_DARK")
    p.done({"kd_tier": 3})
    p = P(rig, "BELT__belt_01")
    p.box("Hips", 0.3, 0.55, 0.32, 0.18, "LEATHER")
    p.done()
    p = P(rig, "LEGS__rags_01")
    p.box("Hips", -0.3, 0.5, 0.3, 0.17, "CLOTH_A")
    for side in ("Left", "Right"): p.box(side + "UpperLeg", 0, 0.5, 0.1, 0.1, "CLOTH_A", taper=0.8)
    p.done({"kd_hides": ""})  # Lumpen bedecken nur halbe Oberschenkel


# ------------------------------------------------------------------ Kobold
GOB = {"hip": 0.48, "torso": 0.55, "neck": 0.05, "head": 0.3, "shoulder": 0.12, "arm": 0.2, "hand": 0.08, "legx": 0.08, "foot": 0.16}


def goblin(rig):
    hz = bone_pts(rig, "Head")[0].z
    p = P(rig, "BODY_HEAD__base")
    p.box("Head", 0, 0.85, 0.3, 0.28, "SKIN", taper=0.85)
    for x in (1, -1): p.boxw((0.2 * x, 0.02, hz + 0.18), (0.16, 0.04, 0.06), "Head", "SKIN", taper=0.4)   # Ohren
    p.boxw((0, -0.16, hz + 0.1), (0.05, 0.08, 0.06), "Head", "SKIN")   # Nase
    p.done()
    p = P(rig, "BODY_TORSO__base")
    p.box("Chest", -0.1, 1, 0.28, 0.22, "SKIN", taper=0.9)
    p.box("UpperChest", 0, 1, 0.3, 0.2, "SKIN", taper=0.8)
    p.box("Spine", 0, 1, 0.3, 0.24, "SKIN")
    p.box("Hips", -0.3, 1, 0.26, 0.2, "LEATHER")
    p.box("Neck", 0, 1, 0.08, 0.08, "SKIN")
    p.done()
    p = P(rig, "BODY_ARMS__base")
    for side in ("Left", "Right"):
        p.box(side + "UpperArm", 0, 1, 0.07, 0.07, "SKIN", taper=0.85); p.box(side + "LowerArm", 0, 1, 0.065, 0.065, "SKIN", taper=1.2)
    p.done()
    p = P(rig, "BODY_HANDS__base")
    for side in ("Left", "Right"): p.box(side + "Hand", 0, 1.1, 0.08, 0.04, "SKIN")
    p.done()
    p = P(rig, "BODY_LEGS__base")
    for side in ("Left", "Right"):
        p.box(side + "UpperLeg", 0, 1, 0.09, 0.09, "SKIN", taper=0.8); p.box(side + "LowerLeg", 0, 1, 0.075, 0.075, "SKIN")
    p.done()
    p = P(rig, "BODY_FEET__base")
    for side in ("Left", "Right"): p.box(side + "Foot", -0.2, 1, 0.1, 0.05, "SKIN"); p.box(side + "Toes", 0, 1.2, 0.1, 0.04, "SKIN")
    p.done()
    for nm, key in (("face_01", "EYES"), ("glow_01", "GLOW")):
        p = P(rig, f"FACE__{nm}")
        for x in (0.065, -0.065): p.boxw((x, -0.142, hz + 0.16), (0.06, 0.01, 0.04), "Head", key)
        p.boxw((0, -0.142, hz + 0.05), (0.12, 0.01, 0.015), "Head", "DARK")
        p.done()
    p = P(rig, "HEADGEAR__hood_01")
    p.boxw((0, 0.02, hz + 0.18), (0.34, 0.32, 0.32), "Head", "CLOTH_A", taper=0.55)
    p.done()
    p = P(rig, "HEADGEAR__skull_01")
    p.boxw((0, 0.0, hz + 0.31), (0.26, 0.26, 0.12), "Head", "BONE", taper=0.8)
    p.boxw((0, -0.12, hz + 0.31), (0.16, 0.05, 0.05), "Head", "DARK")
    p.done({"kd_hides": ""})
    p = P(rig, "HEADGEAR__leathercap_01")
    p.boxw((0, 0.0, hz + 0.27), (0.3, 0.3, 0.08), "Head", "LEATHER", taper=0.85)
    p.done({"kd_hides": ""})
    p = P(rig, "TORSO__rags_01")
    p.box("Chest", -0.3, 1, 0.3, 0.24, "CLOTH_A", taper=1.15)
    p.box("Hips", -0.5, 0.6, 0.28, 0.22, "CLOTH_A", taper=1.3)
    p.done()
    p = P(rig, "TORSO__leather_01")
    p.box("Chest", -0.3, 1, 0.31, 0.25, "LEATHER", taper=1.1)
    p.box("UpperChest", 0, 1, 0.33, 0.23, "LEATHER", taper=0.85)
    p.done({"kd_tier": 1})
    p = P(rig, "CAPE__feathers_01")
    uc = bone_pts(rig, "UpperChest")[1]
    for i in range(5):
        p.boxw((-0.12 + i * 0.06, 0.13, uc.z - 0.17), (0.06, 0.02, 0.32), "UpperChest", "ACCENT" if i % 2 else "CLOTH_B", taper=0.5)
    p.done()
    p = P(rig, "BELT__belt_01")
    p.box("Hips", 0.2, 0.5, 0.28, 0.22, "LEATHER")
    p.boxw((0.1, -0.11, bone_pts(rig, "Hips")[0].z + 0.02), (0.05, 0.03, 0.05), "Hips", "GLOW")
    p.done()
    p = P(rig, "ARMS__bracers_01")
    for side in ("Left", "Right"): p.box(side + "LowerArm", 0.2, 0.9, 0.085, 0.085, "LEATHER")
    p.done()
    p = P(rig, "MASK__bone_01")
    p.boxw((0, -0.14, hz + 0.08), (0.18, 0.04, 0.1), "Head", "BONE")
    p.done({"kd_hides": ""})


def main():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    for nm, s, fn, x in (("KD_Human", HUMAN, human, 0.0), ("KD_Skeleton", SKEL, skeleton, 1.5), ("KD_Goblin", GOB, goblin, 3.0)):
        rig = build_rig(nm, s)
        fn(rig)
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--save" in a:
        bpy.ops.wm.save_as_mainfile(filepath=a[a.index("--save") + 1])
    print("Demo-Figuren gebaut:", [o.name for o in bpy.data.objects if o.type == 'ARMATURE'])


if __name__ == "__main__":
    main()
