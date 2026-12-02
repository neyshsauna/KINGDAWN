"""Poly-Haven-Modell spieltauglich machen: python3 ph_prep.py <in.gltf> <out.glb> <ziel_dreiecke> [split] [berries] [tex=512]
- alle Teile zusammenfügen (oder mit „split“: jedes Teil eine eigene Datei <out>_<n>.glb, z. B. Felsen-Sets)
- auf die Ziel-Dreieckszahl reduzieren (Blätter behalten ihre Form über die Alpha-Textur)
- Ursprung unten mittig, Texturen auf <tex> px verkleinert
- Materialien mit Alpha heißen „leaf_…“ (Godot: Blatt-Shader mit Wind), „berries“ setzt rote Beeren auf (Beerenbusch)
"""
import bpy, bmesh, sys, os, random, math
from mathutils import Vector

src, out, target = sys.argv[1], sys.argv[2], int(sys.argv[3])
flags = sys.argv[4:]
split = "split" in flags
berries = "berries" in flags
tex = 512
for f in flags:
    if f.startswith("tex="): tex = int(f[4:])

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']

def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)

def apply_all(o):
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

def reduce(o, tgt):
    for _ in range(4):   # mehrere Durchgänge: Nähte (UV-Kanten) bremsen einen einzelnen Durchgang
        t = tris(o)
        if t <= tgt * 1.1: return
        m = o.modifiers.new("dec", 'DECIMATE'); m.ratio = max(tgt / t, 0.02); m.use_collapse_triangulate = True
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier=m.name)
    if tris(o) > tgt * 1.5:   # letzte Rettung: Nähte ignorieren (für Felsen unkritisch)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=0.002); bpy.ops.object.mode_set(mode='OBJECT')
        m = o.modifiers.new("dec", 'DECIMATE'); m.ratio = max(tgt / tris(o), 0.02); m.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=m.name)

def origin_bottom(o):
    vs = [v.co for v in o.data.vertices]
    mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    off = Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z))
    for v in o.data.vertices: v.co -= off
    o.location = (0, 0, 0)

def add_berries(o):
    """~40 rote Beeren auf der oberen, äußeren Hälfte des Buschs"""
    bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
    zs = [v.co.z for v in bm.verts]; zmax = max(zs)
    cand = [f for f in bm.faces if f.calc_center_median().z > zmax * 0.35]
    random.seed(4)
    mat = bpy.data.materials.new("berries"); mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]; bsdf.inputs["Base Color"].default_value = (0.45, 0.02, 0.03, 1); bsdf.inputs["Roughness"].default_value = 0.35
    o.data.materials.append(mat); mi = len(o.data.materials) - 1
    bm2 = bmesh.new()
    for _ in range(22):
        f = random.choice(cand); c = f.calc_center_median()
        out_dir = Vector((c.x, c.y, 0)).normalized() if c.xy.length > 0.01 else Vector((0, 0, 1))
        p = c + out_dir * 0.02
        for k in range(random.randint(1, 3)):
            q = p + Vector((random.uniform(-.02, .02), random.uniform(-.02, .02), random.uniform(-.02, .02)))
            r = bmesh.ops.create_icosphere(bm2, subdivisions=0, radius=random.uniform(0.007, 0.011))
            for v in r["verts"]: v.co += q
    for f in bm2.faces: f.material_index = mi; f.smooth = True
    me = bpy.data.meshes.new("b"); bm2.to_mesh(me)
    ob = bpy.data.objects.new("berries", me); bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(mat)
    for f in ob.data.polygons: f.material_index = 0
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.join()

def pack_alpha(m, b):
    """Alpha-Bild (…_alpha_1k.png neben der glTF-Datei) in den Alpha-Kanal der Farbtextur packen"""
    import numpy as np
    col = b.inputs["Base Color"].links[0].from_node if b.inputs["Base Color"].is_linked else None
    if col is None or col.type != 'TEX_IMAGE': return False
    tdir = os.path.join(os.path.dirname(src), "textures")
    stem = os.path.basename(src).replace("_1k.gltf", "")
    cands = [os.path.join(tdir, f) for f in os.listdir(tdir) if ("alpha" in f or "opacity" in f) and f.startswith(stem)] if os.path.isdir(tdir) else []
    if not cands: return False
    a = bpy.data.images.load(cands[0])
    img = col.image
    w, h = img.size
    if tuple(a.size) != (w, h): a.scale(w, h)
    px = np.empty(w * h * 4, dtype=np.float32); img.pixels.foreach_get(px)
    ap = np.empty(w * h * 4, dtype=np.float32); a.pixels.foreach_get(ap)
    px[3::4] = ap[0::4]
    rgba = bpy.data.images.new(img.name + "_rgba", w, h, alpha=True)
    rgba.pixels.foreach_set(px); rgba.file_format = 'PNG'; rgba.pack()
    col.image = rgba
    for l in list(b.inputs["Alpha"].links): m.node_tree.links.remove(l)
    m.node_tree.links.new(col.outputs["Alpha"], b.inputs["Alpha"])
    return True

def fix_materials():
    for m in bpy.data.materials:
        if not m.use_nodes or m.name == "berries": continue
        b = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        has_alpha = b is not None and b.inputs["Alpha"].is_linked
        if has_alpha:
            if not pack_alpha(m, b): print("WARNUNG: kein Alpha-Bild für", m.name)
            m.blend_method = 'CLIP' if hasattr(m, "blend_method") else None
            if not m.name.startswith("leaf_"): m.name = "leaf_" + m.name
    for img in bpy.data.images:
        if img.size[0] > tex:
            img.scale(tex, tex); img.pack()

def export(objs, path):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_image_format='WEBP', export_image_quality=88)
    print("export", path, sum(tris(o) for o in objs), "Dreiecke")

for o in meshes: apply_all(o)
fix_materials()
if split:
    base = out[:-4]
    for i, o in enumerate(sorted(meshes, key=lambda o: o.name)):
        reduce(o, target); origin_bottom(o)
        others = [x for x in meshes if x != o]
        export([o], "%s_%d.glb" % (base, i + 1))
else:
    bpy.ops.object.select_all(action='DESELECT')
    for o in meshes: o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    reduce(o, target)
    if berries: add_berries(o)
    origin_bottom(o)
    export([o], out)
