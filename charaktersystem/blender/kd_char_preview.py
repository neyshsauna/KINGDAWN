"""
KINGDAWN – Vorschau-Render von Figuren aus dem Baukasten (Blender, Cycles auf CPU reicht).

  blender -b kd_human.blend --python kd_char_preview.py -- --out vorschau.png [--back] [--pose] [--size 1400x900]

Stellt die Figuren aus FIGS nebeneinander (je eigene Farben, Teile per Objekt-Material), optional mit
gesenkten Armen (--pose, prüft gleichzeitig die Gewichte) und von hinten (--back).
"""
import bpy
import math
import sys
from mathutils import Vector, Matrix

S = lambda c: tuple(x ** 2.2 for x in c)   # sRGB → linear

BASE = {"SKIN": (0.86, 0.62, 0.47), "EYES": (0.08, 0.06, 0.05), "DARK": (0.1, 0.07, 0.06), "HAIR": (0.33, 0.19, 0.09),
        "BONE": (0.85, 0.82, 0.7), "GLOW": (0.4, 1, 0.5), "WOOD": (0.45, 0.3, 0.15), "ACCENT": (0.6, 0.15, 0.1)}
FIGS = [
    ("Bauer", ["BODY_HEAD__base", "BODY_HANDS__base", "BODY_ARMS__base", "FACE__face_01", "HAIR__short_01",
               "BEARD__full_01", "TORSO__vest_01", "LEGS__trousers_01", "FEET__boots_01", "BELT__belt_01"],
     {"CLOTH_A": (0.8, 0.75, 0.66), "LEATHER": (0.36, 0.22, 0.12), "CLOTH_B": (0.28, 0.29, 0.2), "TRIM": (0.6, 0.5, 0.3)}),
    ("Wache", ["BODY_HEAD__base", "FACE__face_02", "HAIR__short_01_cap", "HEADGEAR__helm_open_01", "TORSO__chain_01",
               "TABARD__tabard_01", "SHOULDER_L__pauldron_01", "SHOULDER_R__pauldron_01", "ARMS__vambrace_01",
               "HANDS__gauntlets_01", "LEGS__plate_01", "FEET__boots_01", "BELT__belt_01"],
     {"METAL": (0.64, 0.66, 0.7), "METAL_DARK": (0.36, 0.37, 0.4), "HERALD_A": (0.14, 0.24, 0.58), "HERALD_B": (0.93, 0.9, 0.8),
      "TRIM": (0.82, 0.64, 0.22), "LEATHER": (0.34, 0.21, 0.11), "CLOTH_B": (0.3, 0.27, 0.24), "HAIR": (0.2, 0.13, 0.08)}),
]


def args():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    g = lambda k, d=None: a[a.index(k) + 1] if k in a else d
    return a, g


def pose_arms(rig, deg=33):
    """Arme aus der A-Pose senken (Drehung um die Welt-Y-Achse) und Ellbogen leicht beugen."""
    for sd, sg in (("Left", 1), ("Right", -1)):
        for bn, ang, ax in ((sd + "UpperArm", deg * sg, 'Y'), (sd + "LowerArm", 14, 'X')):
            pb = rig.pose.bones[bn]
            M = rig.data.bones[bn].matrix_local.to_3x3()
            R = Matrix.Rotation(math.radians(ang if ax == 'Y' else -ang), 3, ax)
            pb.rotation_mode = 'QUATERNION'
            pb.rotation_quaternion = (M.inverted() @ R @ M).to_quaternion()


def main():
    a, g = args()
    sc = bpy.context.scene
    src = bpy.data.objects["KD_Human"]
    for o in sc.objects: o.hide_render = True
    figs = FIGS
    gap = 0.95
    for fi, (name, parts, pal) in enumerate(figs):
        x = (fi - (len(figs) - 1) / 2) * gap
        rig = src.copy(); rig.data = src.data; sc.collection.objects.link(rig)
        rig.location = (x, 0, 0); rig.hide_render = False
        if "--pose" in a: pose_arms(rig)
        cols = dict(BASE, **pal)
        mats = {}
        for pn in parts:
            o = bpy.data.objects[pn].copy(); sc.collection.objects.link(o)
            o.parent = rig; o.matrix_parent_inverse = Matrix.Identity(4); o.location = (0, 0, 0)
            o.hide_render = False
            o.modifiers["Armature"].object = rig
            for sl in o.material_slots:
                key = sl.material.name.replace("PAL_", "")
                if key not in mats:
                    m = bpy.data.materials.new(f"{name}_{key}")
                    m.use_nodes = True
                    bs = m.node_tree.nodes.get("Principled BSDF")
                    c = cols.get(key, (0.5, 0.5, 0.5))
                    bs.inputs["Base Color"].default_value = S(c) + (1,)
                    metal = key in ("METAL", "METAL_DARK", "TRIM")
                    bs.inputs["Metallic"].default_value = 0.75 if metal else 0.0
                    bs.inputs["Roughness"].default_value = 0.42 if metal else 0.8
                    mats[key] = m
                sl.link = 'OBJECT'; sl.material = mats[key]
    # Boden, Licht, Kamera
    bpy.ops.mesh.primitive_plane_add(size=30)
    fl = bpy.context.object
    fm = bpy.data.materials.new("floor"); fm.use_nodes = True
    fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = S((0.2, 0.21, 0.25)) + (1,)
    fm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
    fl.data.materials.append(fm)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = S((0.17, 0.18, 0.23)) + (1,)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    back = "--back" in a
    sy = 1 if back else -1
    for rot, en, sz in (((math.radians(52), 0, math.radians(-28 if not back else 152)), 3.2, 0.06),
                        ((math.radians(70), 0, math.radians(140 if not back else -40)), 1.2, 0.3)):
        L = bpy.data.lights.new("sun", 'SUN'); L.energy = en; L.angle = sz
        lo = bpy.data.objects.new("sun", L); lo.rotation_euler = rot; sc.collection.objects.link(lo)
    cam = bpy.data.cameras.new("cam"); cam.lens = 50
    co = bpy.data.objects.new("cam", cam); sc.collection.objects.link(co); sc.camera = co
    dist = 2.2 + 1.15 * len(figs)
    tz = float(g("--tz", "0.95")); dist = float(g("--dist", dist)); cx = float(g("--cx", "0"))
    co.location = (cx - 0.33 * sy, sy * dist, tz + 0.23 if tz > 1.3 else 1.18)
    tgt = Vector((cx, 0, tz))
    co.rotation_euler = (tgt - co.location).to_track_quat('-Z', 'Y').to_euler()
    W, H = (int(v) for v in g("--size", "1400x1000").split("x"))
    r = sc.render
    r.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = int(g("--samples", "48"))
    try: sc.cycles.use_denoising = True
    except Exception: pass
    r.resolution_x, r.resolution_y = W, H
    sc.view_settings.view_transform = 'AgX' if 'AgX' in [i.identifier for i in sc.view_settings.bl_rna.properties['view_transform'].enum_items] else 'Filmic'
    r.filepath = g("--out", "/tmp/vorschau.png")
    bpy.ops.render.render(write_still=True)
    print("Gerendert:", r.filepath)


main()
