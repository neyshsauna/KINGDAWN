"""Lange Robe (König, Gelehrter): formfolgender Oberkörper, ab der Hüfte glockenförmig bis zu den Knöcheln, weite Ärmel.
Dazu Borte (Saum, Vorderkante, Ärmelsaum) und Pelzkragen als eigene Dateien (eigene Materialien im Spiel).
Aufruf: python3 robe.py <Male|Female> <Ausgabeordner>
"""
import bpy, bmesh, sys, math
from mathutils import Vector

SEX, OUT = sys.argv[1], sys.argv[2]
CH = "/home/claude/kingdawn/godot/assets/characters/"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=CH + "%s_Peasant.gltf" % SEX)
arm = next(o for o in bpy.context.scene.objects if o.type == 'ARMATURE')
meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
def bh(n): return arm.matrix_world @ arm.data.bones[n].head_local
def bt(n): return arm.matrix_world @ arm.data.bones[n].tail_local
def dominant(o, v):
    best, bw = None, 0.0
    for g in v.groups:
        if g.weight > bw: bw = g.weight; best = o.vertex_groups[g.group].name
    return best
pts = []
for o in meshes:
    mw = o.matrix_world
    for v in o.data.vertices: pts.append((mw @ v.co, dominant(o, v)))

def to_obj(bm, name):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob); return ob
def mod(ob, kind, **kw):
    m = ob.modifiers.new(kind, kind)
    for k, v in kw.items(): setattr(m, k, v)
    bpy.context.view_layer.objects.active = ob; bpy.ops.object.modifier_apply(modifier=m.name)

ARMB = {"clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r"}
SEC = 36
z_top = bh("neck_01").z - 0.035; z_hip = bh("pelvis").z - 0.02; z_hem = 0.1
cy = sum(p.y for p, b in pts if abs(p.z - z_hip) < 0.05) / max(1, sum(1 for p, b in pts if abs(p.z - z_hip) < 0.05))
levels = [z_top - i * (z_top - z_hip) / 6 for i in range(7)] + [z_hip - (z_hip - z_hem) * (i + 1) / 8 for i in range(8)]

def radii(z, band=0.035):
    R = [0.0] * SEC
    for p, b in pts:
        if b in ARMB or abs(p.z - z) > band or abs(p.x) > 0.24: continue   # T-Pose: alles weiter außen ist Arm
        ang = math.atan2(p.y - cy, p.x); k = int((ang + math.pi) / math.tau * SEC) % SEC
        R[k] = max(R[k], math.hypot(p.x, p.y - cy))
    m = sum(r for r in R if r > 0) / max(1, sum(1 for r in R if r > 0)); R = [r if r > 0 else m for r in R]
    for it in range(3): R = [(R[k - 1] + 2 * R[k] + R[(k + 1) % SEC]) / 4 for k in range(SEC)]
    return R

rows_r = []
hipR = radii(z_hip, 0.06)
for i, z in enumerate(levels):
    if z >= z_hip - 1e-4: R = [r + 0.022 for r in radii(z)]
    else:
        t = (z_hip - z) / (z_hip - z_hem)      # Glocke: unten weiter, Beine darin
        R = [(hipR[k] + 0.06) * (1 + 0.5 * t ** 1.2) + 0.02 for k in range(SEC)]
    rows_r.append(R)
bm = bmesh.new(); rows = []
for i, z in enumerate(levels):
    row = []
    for k in range(SEC):
        ang = -math.pi + (k + 0.5) / SEC * math.tau; r = rows_r[i][k]
        row.append(bm.verts.new(Vector((math.cos(ang) * r, cy + math.sin(ang) * r, z))))
    rows.append(row)
uv = bm.loops.layers.uv.new("UVMap")
for i in range(len(rows) - 1):
    for k in range(SEC):
        f = bm.faces.new([rows[i][k], rows[i + 1][k], rows[i + 1][(k + 1) % SEC], rows[i][(k + 1) % SEC]])
        for lp, (a, b) in zip(f.loops, [(k, i), (k, i + 1), (k + 1, i + 1), (k + 1, i)]): lp[uv].uv = (a / SEC * 3, 1 - b / len(rows) * 2)
robe = to_obj(bm, "Robe")
# Ärmel: weite Röhren entlang des Arms, zum Handgelenk hin weiter (Glockenärmel)
for s in (1, -1):
    side = "l" if s > 0 else "r"
    a = bh("upperarm_" + side) - Vector((s * 0.03, 0, 0)); b = bt("lowerarm_" + side) - Vector((s * 0.03, 0, 0))
    bm = bmesh.new(); rr = []
    for i in range(7):
        t = i / 6; c = a.lerp(b, t); r = 0.058 + 0.032 * t * t + (0.012 if i == 0 else 0)
        row = [bm.verts.new(c + Vector((0, math.cos(j / 16 * math.tau) * r, math.sin(j / 16 * math.tau) * r))) for j in range(16)]
        rr.append(row)
    for i in range(6):
        for j in range(16): bm.faces.new([rr[i][j], rr[i + 1][j], rr[i + 1][(j + 1) % 16], rr[i][(j + 1) % 16]])
    sl = to_obj(bm, "Sleeve")
    bpy.ops.object.select_all(action='DESELECT'); sl.select_set(True); robe.select_set(True)
    bpy.context.view_layer.objects.active = robe; bpy.ops.object.join()
mod(robe, 'SOLIDIFY', thickness=0.006, offset=1.0)
for p in robe.data.polygons: p.use_smooth = True

def skin(ob):
    """Gewichte: Oberteil/Ärmel vom Körper übertragen; Rock nach Höhe zwischen Becken und den Oberschenkeln mischen"""
    src = max(meshes, key=lambda o: len(o.vertex_groups))
    for g in src.vertex_groups: ob.vertex_groups.new(name=g.name)
    dt = ob.modifiers.new("dt", 'DATA_TRANSFER'); dt.object = src
    dt.use_vert_data = True; dt.data_types_verts = {'VGROUP_WEIGHTS'}; dt.vert_mapping = 'POLYINTERP_NEAREST'
    dt.layers_vgroup_select_src = 'ALL'; dt.layers_vgroup_select_dst = 'NAME'
    bpy.context.view_layer.objects.active = ob; bpy.ops.object.datalayout_transfer(modifier="dt"); bpy.ops.object.modifier_apply(modifier="dt")
    gp, gl, gr = ob.vertex_groups["pelvis"], ob.vertex_groups["thigh_l"], ob.vertex_groups["thigh_r"]
    for n in ("calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r"):
        if n in ob.vertex_groups: ob.vertex_groups.remove(ob.vertex_groups[n])
    for v in ob.data.vertices:
        z = v.co.z
        if z < z_hip and abs(v.co.x) < 0.5:
            t = min(1.0, (z_hip - z) / (z_hip - z_hem))
            for g in list(v.groups): ob.vertex_groups[g.group].remove([v.index])
            side = max(-1.0, min(1.0, v.co.x / 0.12))
            lw = 0.7 * t * (0.5 + 0.5 * side); rw = 0.7 * t * (0.5 - 0.5 * side)
            gp.add([v.index], 1.0 - lw - rw, 'REPLACE'); gl.add([v.index], lw, 'REPLACE'); gr.add([v.index], rw, 'REPLACE')
    # Ärmel fest auf die Armknochen (Übertragung vom Körper erwischt in der T-Pose teils den Rumpf)
    ex = bh("lowerarm_l").x; sx = bh("upperarm_l").x
    for v in ob.data.vertices:
        ax = abs(v.co.x)
        if ax < sx - 0.02 or v.co.z < 1.2: continue
        side = "l" if v.co.x > 0 else "r"
        for g in list(v.groups): ob.vertex_groups[g.group].remove([v.index])
        t = max(0.0, min(1.0, (ax - sx) / (ex - sx)))
        if ax < ex - 0.03:
            ob.vertex_groups["upperarm_" + side].add([v.index], 1.0 - 0.3 * (1 - t), 'REPLACE')
            ob.vertex_groups["clavicle_" + side].add([v.index], 0.3 * (1 - t), 'REPLACE')
        else:
            u = max(0.0, min(1.0, (ax - ex + 0.03) / 0.08))
            ob.vertex_groups["upperarm_" + side].add([v.index], 1.0 - u, 'REPLACE')
            ob.vertex_groups["lowerarm_" + side].add([v.index], u, 'REPLACE')
    bpy.ops.object.vertex_group_limit_total(limit=4); bpy.ops.object.vertex_group_normalize_all(lock_active=False)
skin(robe)

# Borte: Saum, Vorderkante, Ärmelsaum (etwas außerhalb der Robe)
bm = bmesh.new()
def ring_strip(c_rows, z0, z1, grow):
    pass
def strip(path, w, nrm):
    vs = []
    for p in path: vs.append((bm.verts.new(p + nrm(p) * 0.004 - Vector((0, 0, w / 2))), bm.verts.new(p + nrm(p) * 0.004 + Vector((0, 0, w / 2)))))
    for i in range(len(vs) - 1): bm.faces.new([vs[i][0], vs[i + 1][0], vs[i + 1][1], vs[i][1]])
hem = rows_r[-1]; zh = levels[-1] + 0.03
path = [Vector((math.cos(-math.pi + (k + 0.5) / SEC * math.tau) * (hem[k] - 0.002), cy + math.sin(-math.pi + (k + 0.5) / SEC * math.tau) * (hem[k] - 0.002), zh)) for k in range(SEC)]
path.append(path[0])
strip(path, 0.05, lambda p: Vector((p.x, p.y - cy, 0)).normalized())
# Vorderkante: senkrecht vorn (Blender -Y) vom Kragen bis zum Saum
front = []
for i, z in enumerate(levels):
    k = int(SEC * 0.25) % SEC      # Winkel -π/2 → vorn (-Y)
    r = (rows_r[i][k] + rows_r[i][(k - 1) % SEC]) / 2
    front.append(Vector((0, cy - r - 0.006, z)))
for i in range(len(front) - 1):
    a, b = front[i], front[i + 1]
    v0 = bm.verts.new(a + Vector((-0.03, 0, 0))); v1 = bm.verts.new(a + Vector((0.03, 0, 0)))
    v2 = bm.verts.new(b + Vector((0.03, 0, 0))); v3 = bm.verts.new(b + Vector((-0.03, 0, 0)))
    bm.faces.new([v0, v1, v2, v3])
trim = to_obj(bm, "RobeTrim"); mod(trim, 'SOLIDIFY', thickness=0.004, offset=0.0); skin(trim)

# Pelzkragen: dicker Wulst um Hals und Schultern
bm = bmesh.new()
bmesh.ops.create_cone(bm, cap_ends=False, segments=28, radius1=0.25, radius2=0.12, depth=0.11)
for v in bm.verts:
    v.co = Vector((v.co.x * 1.0, v.co.y * 0.72 + cy + 0.01, v.co.z + z_top - 0.035))
fur = to_obj(bm, "FurCollar"); mod(fur, 'SOLIDIFY', thickness=0.04, offset=1.0); mod(fur, 'SUBSURF', levels=1)
for p in fur.data.polygons: p.use_smooth = True
skin(fur)

for ob in (robe, trim, fur):
    ob.parent = arm; am = ob.modifiers.new("arm", 'ARMATURE'); am.object = arm
    ob.data.materials.clear(); ob.data.materials.append(bpy.data.materials.new("M_" + ob.name))
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); arm.select_set(True)
    bpy.ops.export_scene.gltf(filepath="%s/%s_%s.glb" % (OUT, ob.name, SEX), use_selection=True, export_skins=True, export_animations=False)
    print("PART", ob.name, len(ob.data.vertices))
