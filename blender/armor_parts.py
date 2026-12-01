"""Rüstungsteile für Ritter/Wachen, am echten Körper angepasst (Ranger-Outfit + Grundkörper), Gewichte übertragen.
Aufruf: python3 armor_parts.py <Male|Female> <Ausgabeordner>
Erzeugt: Cuirass, Pauldrons, Vambraces, Greaves, GreatHelm, Aventail (je *_<Sex>.glb).
Blender: Z oben, Figur blickt -Y, T-Pose (Arme entlang ±X).
"""
import bpy, bmesh, sys, math
from mathutils import Vector

SEX, OUT = sys.argv[1], sys.argv[2]
CH = "/home/claude/kingdawn/godot/assets/characters/"

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=CH + "%s_Ranger.gltf" % SEX)
arm = next(o for o in bpy.context.scene.objects if o.type == 'ARMATURE')
outfit = {o.name: o for o in bpy.context.scene.objects if o.type == 'MESH'}
before = set(bpy.context.scene.objects)
bpy.ops.import_scene.gltf(filepath=CH + "Superhero_%s_FullBody.gltf" % SEX)
new = [o for o in bpy.context.scene.objects if o not in before]
hero = max((o for o in new if o.type == 'MESH'), key=lambda o: len(o.data.vertices))
for o in new:
    if o.type == 'ARMATURE': o.hide_set(True)

def bone_head(n): return arm.matrix_world @ arm.data.bones[n].head_local
def find(part):
    return next(o for n, o in outfit.items() if part in n and "Bracer" not in n and "Belt" not in n)

def dominant(o, v):
    best, bw = None, 0.0
    for g in v.groups:
        if g.weight > bw: bw = g.weight; best = o.vertex_groups[g.group].name
    return best

def region(o, keep):
    """Flächen eines Teils als neues bmesh (Weltkoordinaten), keep(name_dominant, world_pos) entscheidet je Ecke."""
    bm = bmesh.new(); mw = o.matrix_world
    ok = {}
    for v in o.data.vertices:
        ok[v.index] = keep(dominant(o, v), mw @ v.co)
    vmap = {}
    for p in o.data.polygons:
        if not all(ok[i] for i in p.vertices): continue
        vs = []
        for i in p.vertices:
            if i not in vmap: vmap[i] = bm.verts.new(mw @ o.data.vertices[i].co)
            vs.append(vmap[i])
        try: bm.faces.new(vs)
        except ValueError: pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0015)
    return bm

def to_obj(bm, name):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    return ob

def offset(ob, d):
    ob.data.update()
    for v in ob.data.vertices: v.co += v.normal * d

def mod(ob, kind, **kw):
    m = ob.modifiers.new(kind, kind)
    for k, v in kw.items(): setattr(m, k, v)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier=m.name)

def finish(ob, thick, smooth=6):
    if smooth: mod(ob, 'LAPLACIANSMOOTH', iterations=smooth, lambda_factor=0.6, use_volume_preserve=True)
    mod(ob, 'SOLIDIFY', thickness=thick, offset=1.0, use_rim=True)
    for p in ob.data.polygons: p.use_smooth = True

def weights_from(ob, src, only=None):
    for g in src.vertex_groups:
        if only is None or g.name in only: ob.vertex_groups.new(name=g.name)
    dt = ob.modifiers.new("dt", 'DATA_TRANSFER'); dt.object = src
    dt.use_vert_data = True; dt.data_types_verts = {'VGROUP_WEIGHTS'}; dt.vert_mapping = 'POLYINTERP_NEAREST'
    dt.layers_vgroup_select_src = 'ALL'; dt.layers_vgroup_select_dst = 'NAME'
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.datalayout_transfer(modifier="dt"); bpy.ops.object.modifier_apply(modifier="dt")
    bpy.ops.object.vertex_group_limit_total(limit=4); bpy.ops.object.vertex_group_normalize_all(lock_active=False)

def rigid(ob, groups):
    """feste Gewichte: groups = {Knochen: Gewicht}"""
    for n, w in groups.items():
        g = ob.vertex_groups.get(n) or ob.vertex_groups.new(name=n)
        g.add([v.index for v in ob.data.vertices], w, 'REPLACE')

def shell(center, r, axis, max_ang, name, seg=24, rings=12, stretch=Vector((1, 1, 1))):
    """Kugelkappe um axis bis max_ang Grad"""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r)
    ax = axis.normalized()
    rem = [v for v in bm.verts if v.co.normalized().dot(ax) < math.cos(math.radians(max_ang))]
    bmesh.ops.delete(bm, geom=rem, context='VERTS')
    for v in bm.verts:
        v.co = Vector((v.co.x * stretch.x, v.co.y * stretch.y, v.co.z * stretch.z)) + center
    return to_obj(bm, name)

def band(center, axis_x, r, width, arc_from, arc_to, name, seg=20, flare=0.0):
    """Teilring (Schiene/Lame) um eine Achse entlang X (Arm in T-Pose); arc in Grad um X, 0 = oben (+Z)"""
    bm = bmesh.new(); rows = []
    for k in range(3):
        t = k / 2.0; x = center.x + axis_x * (t - 0.5) * width; rr = r * (1 + flare * (t - 0.5))
        row = []
        for i in range(seg + 1):
            a = math.radians(arc_from + (arc_to - arc_from) * i / seg)
            row.append(bm.verts.new(Vector((x, center.y + math.sin(a) * rr, center.z + math.cos(a) * rr))))
        rows.append(row)
    for k in range(2):
        for i in range(seg):
            bm.faces.new([rows[k][i], rows[k + 1][i], rows[k + 1][i + 1], rows[k][i + 1]])
    return to_obj(bm, name)

def fitted_tube(src_objs, bone, t0, t1, clear, name, slices=9, sectors=20):
    """Schiene, die der Form folgt: je Scheibe/Sektor größter Abstand der Körperpunkte von der Knochenachse + Luft"""
    a = arm.matrix_world @ arm.data.bones[bone].head_local; b = arm.matrix_world @ arm.data.bones[bone].tail_local
    d = (b - a); L = d.length; d.normalize()
    u = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized(); v = d.cross(u)
    pts = []
    for o in src_objs:
        mw = o.matrix_world
        for vt in o.data.vertices:
            if dominant(o, vt) != bone: continue
            p = mw @ vt.co - a; t = p.dot(d) / L
            if t0 - 0.08 < t < t1 + 0.08:
                q = p - d * (t * L); pts.append((t, math.atan2(q.dot(v), q.dot(u)), q.length))
    R = [[0.0] * sectors for _ in range(slices)]
    for i in range(slices):
        ti = t0 + (t1 - t0) * i / (slices - 1)
        for (t, ang, r) in pts:
            if abs(t - ti) < (t1 - t0) / (slices - 1):
                k = int((ang + math.pi) / math.tau * sectors) % sectors
                R[i][k] = max(R[i][k], r)
        avg = [r for r in R[i] if r > 0]; m = sum(avg) / len(avg) if avg else 0.05
        R[i] = [r if r > 0 else m for r in R[i]]
    for it in range(2):   # glätten (Sektoren, dann Scheiben)
        R = [[(R[i][k - 1] + 2 * R[i][k] + R[i][(k + 1) % sectors]) / 4 for k in range(sectors)] for i in range(slices)]
        R = [[(R[max(0, i - 1)][k] + 2 * R[i][k] + R[min(slices - 1, i + 1)][k]) / 4 for k in range(sectors)] for i in range(slices)]
    bm = bmesh.new(); rows = []
    for i in range(slices):
        c = a + d * ((t0 + (t1 - t0) * i / (slices - 1)) * L); row = []
        for k in range(sectors):
            ang = -math.pi + (k + 0.5) / sectors * math.tau
            row.append(bm.verts.new(c + (u * math.cos(ang) + v * math.sin(ang)) * (R[i][k] + clear)))
        rows.append(row)
    for i in range(slices - 1):
        for k in range(sectors):
            bm.faces.new([rows[i][k], rows[i + 1][k], rows[i + 1][(k + 1) % sectors], rows[i][(k + 1) % sectors]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return to_obj(bm, name)

body = find("_Body"); arms = find("_Arms"); legs = find("_Legs")
boots = next((o for n, o in outfit.items() if "Feet" in n), legs)
made = {}

# ---------- Brustpanzer: Rumpf zwischen Taille und Schlüsselbein, glatt, mit umgelegten Kanten + zwei Bauchreifen ----------
TORSO = {"spine_01", "spine_02", "spine_03", "pelvis"}
cz_lo = bone_head("spine_01").z - 0.02; cz_hi = bone_head("neck_01").z - 0.06
cu = to_obj(region(body, lambda b, p: b in TORSO and cz_lo < p.z < cz_hi), "Cuirass")
offset(cu, 0.026); finish(cu, 0.007, smooth=10)
weights_from(cu, body)
parts = [cu]
def fitted_band(objs, zc, hh, clear, name, sectors=32):
    """waagrechter Reifen um den Rumpf in Höhe zc (±hh), Form aus den Körperpunkten"""
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    cy = sum(p.y for p in pts if abs(p.z - zc) < 0.05) / max(1, sum(1 for p in pts if abs(p.z - zc) < 0.05))
    R = [0.0] * sectors
    for p in pts:
        if abs(p.z - zc) < hh + 0.02:
            ang = math.atan2(p.y - cy, p.x); k = int((ang + math.pi) / math.tau * sectors) % sectors
            R[k] = max(R[k], math.hypot(p.x, p.y - cy))
    m = sum(r for r in R if r > 0) / max(1, sum(1 for r in R if r > 0)); R = [r if r > 0 else m for r in R]
    for it in range(3): R = [(R[k - 1] + 2 * R[k] + R[(k + 1) % sectors]) / 4 for k in range(sectors)]
    bm = bmesh.new(); rows = []
    for j, z in enumerate((zc + hh, zc - hh)):
        row = []
        for k in range(sectors):
            ang = -math.pi + (k + 0.5) / sectors * math.tau; r = R[k] + clear + j * 0.012
            row.append(bm.verts.new(Vector((math.cos(ang) * r, cy + math.sin(ang) * r, z))))
        rows.append(row)
    for k in range(sectors):
        bm.faces.new([rows[0][k], rows[1][k], rows[1][(k + 1) % sectors], rows[0][(k + 1) % sectors]])
    return to_obj(bm, name)
legsall = [o for n, o in outfit.items() if "_Body" in n or "_Legs" in n]
for k, (zc, o) in enumerate([(cz_lo - 0.025, 0.03), (cz_lo - 0.085, 0.036), (cz_lo - 0.145, 0.042)]):
    f = fitted_band(legsall, zc, 0.034, o, "Fauld%d" % k); finish(f, 0.005, smooth=0)
    weights_from(f, body); parts.append(f)
made["Cuirass"] = parts

# ---------- Schulterplatten: Kappe + zwei überlappende Lamellen je Seite ----------
pp = []
for s in (1, -1):
    ua = bone_head("upperarm_l" if s > 0 else "upperarm_r")
    cap = shell(ua + Vector((s * 0.03, 0.0, 0.035)), 0.115, Vector((s * 0.85, 0, 1)), 62, "Pcap", stretch=Vector((1.1, 1.0, 0.85)))
    finish(cap, 0.006, smooth=0)
    rigid(cap, {"clavicle_l" if s > 0 else "clavicle_r": 0.35, "upperarm_l" if s > 0 else "upperarm_r": 0.65}); pp.append(cap)
    for k in range(2):
        b = band(ua + Vector((s * (0.085 + k * 0.05), 0.0, 0.0)), s, 0.098 - k * 0.006, 0.06, -110, 110, "Plame", flare=0.15)
        finish(b, 0.005, smooth=0); rigid(b, {"upperarm_l" if s > 0 else "upperarm_r": 1.0}); pp.append(b)
made["Pauldrons"] = pp

# ---------- Armschienen: formfolgende Unterarm-Röhre + Ellbogenkachel ----------
va = []
armobjs = [o for n, o in outfit.items() if "_Arms" in n]
for s_ in (1, -1):
    ln = "lowerarm_l" if s_ > 0 else "lowerarm_r"; la = bone_head(ln)
    v = fitted_tube(armobjs, ln, 0.22, 0.9, 0.012, "Vambrace"); finish(v, 0.005, smooth=0)
    rigid(v, {ln: 1.0}); va.append(v)
    el = shell(la + Vector((0, 0.03, 0)), 0.055, Vector((0, 1, 0.2)), 70, "Elbow"); finish(el, 0.005, smooth=0)
    rigid(el, {"upperarm_l" if s_ > 0 else "upperarm_r": 0.5, ln: 0.5}); va.append(el)
made["Vambraces"] = va

# ---------- Beinschienen: formfolgende Röhre über Stiefel/Wade + Kniekachel ----------
gv = []
legobjs = [o for n, o in outfit.items() if "Feet" in n or "_Legs" in n]
for s_ in (1, -1):
    cn = "calf_l" if s_ > 0 else "calf_r"; kn = bone_head(cn)
    g = fitted_tube(legobjs, cn, 0.12, 0.78, 0.01, "Greave"); finish(g, 0.005, smooth=0)
    rigid(g, {cn: 1.0}); gv.append(g)
    kc = shell(kn + Vector((0, -0.045, 0.0)), 0.062, Vector((0, -1, 0.15)), 68, "Knee"); finish(kc, 0.005, smooth=0)
    rigid(kc, {"thigh_l" if s_ > 0 else "thigh_r": 0.5, cn: 0.5}); gv.append(kc)
made["Greaves"] = gv

# ---------- Topfhelm: Zylinder über dem Kopf, Augenschlitze, Atemlöcher, Kreuzverstärkung, Nieten ----------
hv = [hero.matrix_world @ v.co for v in hero.data.vertices if dominant(hero, v) == "Head"]
hmin = Vector((min(p.x for p in hv), min(p.y for p in hv), min(p.z for p in hv)))
hmax = Vector((max(p.x for p in hv), max(p.y for p in hv), max(p.z for p in hv)))
hc = (hmin + hmax) / 2; hr = max(hmax.x - hmin.x, hmax.y - hmin.y) / 2 + 0.03
z0 = hmin.z + 0.01; z1 = hmax.z + 0.025
bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=hr, depth=z1 - z0, location=(hc.x, hc.y, (z0 + z1) / 2))
helm = bpy.context.object; helm.name = "GreatHelm"
helm.scale = (0.94, 1.04, 1.0); bpy.ops.object.transform_apply(scale=True)
# gewölbter Deckel
bm = bmesh.new(); bm.from_mesh(helm.data)
for v in bm.verts:
    if v.co.z > (z0 + z1) / 2 + 0.01 and abs(v.co.x - hc.x) < 0.001 and abs(v.co.y - hc.y) < 0.001: v.co.z += 0.02
bm.to_mesh(helm.data); bm.free()
mod(helm, 'SOLIDIFY', thickness=0.006, offset=-1.0)
def cut(size, loc):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc); c = bpy.context.object; c.scale = size
    bpy.ops.object.transform_apply(scale=True)
    m = helm.modifiers.new("b", 'BOOLEAN'); m.object = c; m.operation = 'DIFFERENCE'; m.solver = 'EXACT'
    bpy.context.view_layer.objects.active = helm; bpy.ops.object.modifier_apply(modifier="b")
    bpy.data.objects.remove(c)
eye_z = hc.z + (hmax.z - hmin.z) * 0.08
for s in (1, -1): cut((0.075, 0.12, 0.013), (hc.x + s * 0.045, hc.y - hr, eye_z))
for i in range(6):
    for j in range(2): cut((0.008, 0.12, 0.008), (hc.x + 0.03 + i * 0.012, hc.y - hr, eye_z - 0.05 - j * 0.02))
hp = [helm]
for size, loc in [((0.03, 0.012, z1 - z0 - 0.02), (hc.x, hc.y - hr * 1.02, (z0 + z1) / 2 - 0.005)), ((2 * hr * 0.9, 0.012, 0.028), (hc.x, hc.y - hr * 1.0, eye_z + 0.03))]:
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc); c = bpy.context.object; c.scale = size; bpy.ops.object.transform_apply(scale=True); hp.append(c)
for i in range(10):
    a = i / 10 * math.tau
    bpy.ops.mesh.primitive_uv_sphere_add(segments=6, ring_count=4, radius=0.007, location=(hc.x + math.sin(a) * hr * 0.96, hc.y + math.cos(a) * hr * 1.0, z0 + 0.02))
    hp.append(bpy.context.object)
for o in hp:
    for p in o.data.polygons: p.use_smooth = o is not helm
    rigid(o, {"Head": 1.0})
made["GreatHelm"] = hp

# ---------- Kettenbrünne (Aventail): vom Helmrand über Hals bis auf die Schultern ----------
nk = bone_head("neck_01"); sp3 = bone_head("spine_03")
bm = bmesh.new(); rows = []
RING = [(z0 + 0.03, hr * 0.92, hr * 0.98), (nk.z - 0.01, 0.105, 0.11), (sp3.z + 0.13, 0.2, 0.15)]
for (z, rx, ry) in RING:
    row = []
    for i in range(32):
        a = i / 32 * math.tau
        row.append(bm.verts.new(Vector((hc.x + math.sin(a) * rx, hc.y + math.cos(a) * ry, z))))
    rows.append(row)
for k in range(len(rows) - 1):
    for i in range(32):
        bm.faces.new([rows[k][i], rows[k + 1][i], rows[k + 1][(i + 1) % 32], rows[k][(i + 1) % 32]])
av = to_obj(bm, "Aventail")
mod(av, 'SUBSURF', levels=1); finish(av, 0.004, smooth=2)
for g in ("Head", "neck_01", "spine_03"): av.vertex_groups.new(name=g)
for v in av.data.vertices:
    z = (av.matrix_world @ v.co).z
    t = max(0.0, min(1.0, (z - RING[2][0]) / (RING[0][0] - RING[2][0])))
    av.vertex_groups["Head"].add([v.index], t * t, 'REPLACE')
    av.vertex_groups["neck_01"].add([v.index], 2 * t * (1 - t), 'REPLACE')
    av.vertex_groups["spine_03"].add([v.index], (1 - t) * (1 - t), 'REPLACE')
made["Aventail"] = [av]

# ---------- Export: je Teil eine Datei mit dem Ranger-Skelett ----------
for name, objs in made.items():
    for o in bpy.context.scene.objects: o.select_set(False)
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active = objs[0]
    for o in objs: o.select_set(True)
    if len(objs) > 1: bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active; ob.name = name
    ob.parent = arm
    am = ob.modifiers.new("arm", 'ARMATURE'); am.object = arm
    mat = bpy.data.materials.new("M_" + name); ob.data.materials.clear(); ob.data.materials.append(mat)
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); arm.select_set(True)
    bpy.ops.export_scene.gltf(filepath="%s/%s_%s.glb" % (OUT, name, SEX), use_selection=True, export_skins=True, export_animations=False)
    print("PART", name, len(ob.data.vertices), "Ecken", sum(len(p.vertices) - 2 for p in ob.data.polygons), "Dreiecke")
