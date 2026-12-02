"""Realistische Spielbäume erzeugen (Stamm/Äste als Röhren mit Foto-Rinde, Laub als Zweig-Karten).
python3 tree_gen.py <laub|nadel> <seed> <out.glb> <tex_dir>
tex_dir enthält bark_diff.jpg, bark_nor.jpg (Laub) bzw. pine_diff.jpg, pine_nor.jpg (Nadel) und twig_leaf.png / twig_pine.png.
Ziel fürs Handy: ~1500–2500 Dreiecke je Baum. Vertexfarbe Rot = Windstärke (0 Stamm … 1 Laub).
Blattkarten bekommen nach außen gerichtete Normalen (Kronen-Kugel) – so wirkt die Krone weich und rund beleuchtet.
"""
import bpy, bmesh, sys, math, random
from mathutils import Vector, Matrix, Quaternion

kind, seed, out, tdir = sys.argv[1], int(sys.argv[2]), sys.argv[3], sys.argv[4]
LOD = "lod" in sys.argv[5:]   # Fern-Version: ~1/3 der Karten (größer), dünnere Röhren, Nadelast-Röhren weg
_lr = random.Random(seed * 31 + 7)   # eigener Zufall fürs Ausdünnen → Fern- und Nah-Version haben dieselbe Form
dead = kind == "tot"          # abgestorbener Laubbaum: gleiche Äste, kein Laub
if dead: kind = "laub"
random.seed(seed)
bpy.ops.wm.read_factory_settings(use_empty=True)

bark_bm = bmesh.new(); leaf_bm = bmesh.new()
for b in (bark_bm, leaf_bm):
    b.loops.layers.uv.new("UV"); b.loops.layers.color.new("Col")
crown_c = Vector((0, 0, 0))
leaf_normals = []   # (loop-Liste wird nach dem Bauen gesetzt)

def perp(d):
    a = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
    return d.cross(a).normalized()

def tube(path, radii, sides, wind0, wind1):
    """Röhre entlang path (Liste Vector), radii je Punkt; UV: Rinde 1 Kachel je ~1 m Umfang"""
    if LOD:
        if radii[0] < 0.06: return
        sides = max(3, sides // 2 + 1); path = path[::2] + ([path[-1]] if len(path) % 2 == 0 else []); radii = radii[::2] + ([radii[-1]] if len(radii) % 2 == 0 else [])
    uv = bark_bm.loops.layers.uv["UV"]; col = bark_bm.loops.layers.color["Col"]
    rings = []
    prev_side = None
    for i, p in enumerate(path):
        d = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        side = perp(d) if prev_side is None else (prev_side - d * prev_side.dot(d)).normalized()
        prev_side = side
        up = d.cross(side)
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides
            ring.append(bark_bm.verts.new(p + (side * math.cos(a) + up * math.sin(a)) * radii[i]))
        rings.append(ring)
    length = 0.0; vs = [0.0]
    for i in range(1, len(path)): length += (path[i] - path[i - 1]).length; vs.append(length)
    circ = max(2 * math.pi * radii[0], 0.15)
    for i in range(len(rings) - 1):
        for k in range(sides):
            k2 = (k + 1) % sides
            f = bark_bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
            us = [k / sides, (k + 1) / sides, (k + 1) / sides, k / sides]
            vv = [vs[i], vs[i], vs[i + 1], vs[i + 1]]
            for j, l in enumerate(f.loops):
                l[uv].uv = (us[j] * circ, vv[j] / 1.0)
                w = wind0 + (wind1 - wind0) * (vv[j] / max(length, 0.01))
                l[col] = (w, 0, 0, 1)
    f.material_index = 0

def card(center, up, normal, size, variant, wind=1.0):
    """Zweig-Karte: Quad mit Stiel unten an center, 'up' zeigt zur Zweigspitze"""
    if LOD:
        if _lr.random() > 0.38: return
        size *= 1.45
    uv = leaf_bm.loops.layers.uv["UV"]; col = leaf_bm.loops.layers.color["Col"]
    side = up.cross(normal).normalized() * size * 0.5
    u = up.normalized() * size
    p = [center - side, center + side, center + side + u, center - side + u]
    vs = [leaf_bm.verts.new(q) for q in p]
    f = leaf_bm.faces.new(vs)
    ox, oy = (variant % 2) * 0.5, (variant // 2) * 0.5
    quv = [(ox, oy + 0.5), (ox + 0.5, oy + 0.5), (ox + 0.5, oy), (ox, oy)]   # Bild: Stiel unten
    for j, l in enumerate(f.loops):
        l[uv].uv = (quv[j][0], 1.0 - quv[j][1])
        l[col] = (wind, 0, 0, 1)

def grow(start, d, length, r0, r1, segs, bend, gravity):
    path = [start.copy()]; p = start.copy(); dd = d.copy()
    for i in range(segs):
        dd = (dd + Vector((random.uniform(-bend, bend), random.uniform(-bend, bend), random.uniform(-bend, bend) + gravity))).normalized()
        p = p + dd * (length / segs); path.append(p.copy())
    radii = [r0 + (r1 - r0) * i / segs for i in range(segs + 1)]
    return path, radii

if kind == "laub":
    H = random.uniform(2.6, 3.6)            # Stammlänge bis zur Krone
    total = random.uniform(7.5, 10.5)
    r0 = random.uniform(0.2, 0.3)
    trunk, tr = grow(Vector((0, 0, -0.3)), Vector((random.uniform(-.08, .08), random.uniform(-.08, .08), 1)).normalized(), total, r0 * 1.25, r0 * 0.25, 12, 0.06, 0.02)
    tube(trunk, tr, 9, 0.0, 0.15)
    crown_c = trunk[0].lerp(trunk[-1], 0.68)
    terminals = []
    def branch(level, start, d, length, rad):
        path, radii = grow(start, d, length, rad, rad * 0.35, 5 if level == 1 else 4, 0.18, 0.06 if level == 1 else 0.0)
        tube(path, radii, 6 if level == 1 else 4, 0.15 + 0.2 * level, 0.35 + 0.3 * level)
        if level >= 2:
            terminals.append((path, length)); return
        n = random.randint(3, 5)
        for i in range(n):
            t = random.uniform(0.35, 0.95)
            idx = int(t * (len(path) - 1)); s = path[idx]
            pd = (path[min(idx + 1, len(path) - 1)] - path[idx]).normalized()
            q = Quaternion(pd, random.uniform(0, 2 * math.pi)) @ Quaternion(perp(pd), math.radians(random.uniform(30, 55)))
            cd = (q @ pd).normalized(); cd.z = abs(cd.z) * 0.6 + 0.15; cd.normalize()
            branch(level + 1, s, cd, length * random.uniform(0.45, 0.65), radii[idx] * 0.55)
        terminals.append((path, length * 0.6))
    nb = random.randint(4, 6)
    for i in range(nb):
        t = random.uniform(0.34, 0.8)
        idx = int(t * (len(trunk) - 1)); s = trunk[idx]
        a = 2 * math.pi * i / nb + random.uniform(-0.4, 0.4)
        d = Vector((math.cos(a), math.sin(a), random.uniform(0.6, 1.3))).normalized()
        branch(1, s, d, (total - (s.z)) * random.uniform(0.5, 0.7) + 1.0, tr[idx] * 0.6)
    # Laub: Karten entlang der Endäste und an der Spitze
    for path, ln in terminals:
        k = max(4, int(ln * 7.0))
        for j in range(k):
            t = random.uniform(0.3, 1.0)
            i = min(int(t * (len(path) - 1)), len(path) - 2)
            p = path[i].lerp(path[i + 1], random.random())
            d = (path[i + 1] - path[i]).normalized()
            out_dir = (p - crown_c); out_dir.z *= 0.6; out_dir = out_dir.normalized() if out_dir.length > 0.01 else Vector((0, 0, 1))
            up = (d * 0.4 + out_dir * 0.6 + Vector((random.uniform(-.4, .4), random.uniform(-.4, .4), random.uniform(-.2, .5)))).normalized()
            nrm = perp(up); nrm = (Quaternion(up, random.uniform(0, math.pi)) @ nrm).normalized()
            card(p, up, nrm, random.uniform(1.1, 1.7), random.randint(0, 3))
    # Füll-Karten im Kroneninneren (sonst wirkt die Krone löchrig), je an einem Endast verankert
    pts = [q for path, ln in terminals for q in path[1:]]
    ext = max((q - crown_c).length for q in pts)
    for j in range(90):
        q = random.choice(pts)
        p = crown_c.lerp(q, random.uniform(0.55, 1.0))
        out_dir = (p - crown_c).normalized() if (p - crown_c).length > 0.01 else Vector((0, 0, 1))
        up = (out_dir + Vector((random.uniform(-.5, .5), random.uniform(-.5, .5), random.uniform(0, .6)))).normalized()
        nrm = (Quaternion(up, random.uniform(0, math.pi)) @ perp(up)).normalized()
        card(p, up, nrm, random.uniform(1.3, 1.9), random.randint(0, 3))
    bark_tex, twig_tex = "bark", "twig_leaf"
else:
    total = random.uniform(11.0, 15.0)
    r0 = random.uniform(0.22, 0.3)
    trunk, tr = grow(Vector((0, 0, -0.3)), Vector((0, 0, 1)), total, r0 * 1.2, 0.03, 14, 0.02, 0.0)
    tube(trunk, tr, 8, 0.0, 0.1)
    crown_c = Vector((0, 0, total * 0.5))
    base = random.uniform(1.8, 2.8); R = random.uniform(2.8, 3.6)
    z = base
    while z < total - 0.6:
        h = (z - base) / (total - base)
        ln = R * (1.0 - h) ** 1.05 + 0.35
        n = random.randint(4, 6); a0 = random.uniform(0, 6.28)
        for i in range(n):
            a = a0 + 2 * math.pi * i / n + random.uniform(-0.3, 0.3)
            d = Vector((math.cos(a), math.sin(a), random.uniform(-0.35, -0.05))).normalized()
            s = Vector((trunk[0].x, trunk[0].y, z))
            path, radii = grow(s, d, ln, 0.05 * (1 - h) + 0.02, 0.012, 3, 0.08, 0.05)
            tube(path, radii, 4, 0.2, 0.6)
            k = max(2, int(ln * 4.0))
            for j in range(k):
                t = (j + 0.5) / k
                i2 = min(int(t * (len(path) - 1)), len(path) - 2)
                p = path[i2].lerp(path[i2 + 1], random.random())
                dd = (path[i2 + 1] - path[i2]).normalized()
                up = (dd + Vector((0, 0, random.uniform(-0.1, 0.25)))).normalized()
                flat = up.cross(Vector((0, 0, 1))).normalized()
                nrm = up.cross(flat).normalized()
                if nrm.z < 0: nrm = -nrm
                nrm = (Quaternion(up, random.uniform(-0.5, 0.5)) @ nrm).normalized()
                sz = random.uniform(1.1, 1.5) * (0.6 + 0.6 * (1 - h))
                card(p - up * sz * 0.25, up, nrm, sz, random.randint(0, 3))
                if random.random() < 0.5:
                    card(p - up * sz * 0.25, up, flat, sz * 0.8, random.randint(0, 3))
        z += random.uniform(0.32, 0.48)
    for j in range(5):   # Wipfel
        a = random.uniform(0, 6.28)
        up = Vector((math.cos(a) * 0.3, math.sin(a) * 0.3, 1)).normalized()
        card(Vector((0, 0, total - 1.3)), up, perp(up), random.uniform(1.2, 1.6), random.randint(0, 3))
    bark_tex, twig_tex = "pine", "twig_pine"

# --- Meshes und Materialien ------------------------------------------------------------
def mat_img(name, img_path, nor_path=None, alpha=False):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(img_path)
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    if alpha:
        nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
        if hasattr(m, "blend_method"): m.blend_method = 'CLIP'
    if nor_path:
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = bpy.data.images.load(nor_path); tn.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(tn.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    b.inputs["Roughness"].default_value = 0.9
    return m

def to_obj(bm, name, mat, crown_normals):
    me = bpy.data.meshes.new(name); bm.to_mesh(me)
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    me.materials.append(mat)
    for p in me.polygons: p.use_smooth = True
    if crown_normals:
        ns = []
        for l in me.loops:
            v = me.vertices[l.vertex_index].co
            o = (v - crown_c); o.z *= 0.8
            o = o.normalized() if o.length > 0.01 else Vector((0, 0, 1))
            ns.append((o * 0.85 + Vector((0, 0, 0.35))).normalized())
        me.normals_split_custom_set(ns)
    return ob

ob1 = to_obj(bark_bm, "bark", mat_img("bark", f"{tdir}/{bark_tex}_diff.jpg", f"{tdir}/{bark_tex}_nor.jpg"), False)
obs = [ob1]
if not dead: obs.append(to_obj(leaf_bm, "leaves", mat_img("leaf_twig", f"{tdir}/{twig_tex}.png", alpha=True), True))
for ob in obs: ob.select_set(True)
tris = sum(len(p.vertices) - 2 for o in obs for p in o.data.polygons)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_yup=True, export_apply=True,
                          export_image_format='WEBP', export_image_quality=90, export_vertex_color='ACTIVE', export_all_vertex_colors=False)
print("export", out, tris, "Dreiecke")
