"""Umhang per Stoffsimulation auf den Körper drapieren, Gewichte vom Körper übertragen, als glb exportieren.
Aufruf: python3 cape_sim.py <Outfit.gltf> <out.glb> [länge=1.05] [breite=0.62]
Koordinaten Blender: Z oben, Figur blickt -Y (glTF +Z vorn → Blender -Y).
"""
import bpy, bmesh, sys, math
from mathutils import Vector

src, out = sys.argv[1], sys.argv[2]
LEN = float(sys.argv[3]) if len(sys.argv) > 3 else 1.05
WID = float(sys.argv[4]) if len(sys.argv) > 4 else 0.62

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
arm = next(o for o in bpy.context.scene.objects if o.type == 'ARMATURE')
bodies = [o for o in bpy.context.scene.objects if o.type == 'MESH']
# Kapuze und Schulterschutz sind eigene Ausrüstungsteile → nicht in die Simulation (sonst verfängt sich der Stoff einseitig)
for o in list(bodies):
    if "Hood" in o.name or "Acc" in o.name or "Belt" in o.name:
        bpy.data.objects.remove(o); bodies.remove(o)

# --- Kollisionskörper: alle Outfit-Teile, angewendet in Ruhepose -------------------------
for b in bodies:
    b.modifiers.new("coll", 'COLLISION')
    b.collision.thickness_outer = 0.012
    b.collision.cloth_friction = 8

# --- Tuch: Gitter hinter dem Rücken, oben am Schulter-Bogen ------------------------------
bm = bmesh.new()
NX, NY = 20, 32          # gleichmäßiges Spielgitter, direkt simuliert (kein Reduzieren → keine Treppenkanten)
top_z = 1.50
for j in range(NY + 1):
    for i in range(NX + 1):
        u = i / NX; v = j / NY
        w = WID * (0.72 + 0.28 * v)            # unten etwas breiter
        x = (u - 0.5) * w
        # oben dem Schulterbogen folgen: Mitte weiter hinten/oben, Seiten über die Schultern nach vorn
        arc = (u - 0.5) * 2.0
        y0 = 0.17 - 0.07 * (arc ** 2)           # Blender +Y = hinten
        z = top_z - v * LEN - 0.04 * (arc ** 2) * (1 - v)
        y = y0 + v * 0.14
        bm.verts.new((x, y, z))
bm.verts.ensure_lookup_table()
for j in range(NY):
    for i in range(NX):
        a = j * (NX + 1) + i
        bm.faces.new([bm.verts[a], bm.verts[a + 1], bm.verts[a + NX + 2], bm.verts[a + NX + 1]])
# durchgehende UV-Abwicklung aus dem Gitter (u quer, v längs; Seitenverhältnis wie der Stoff) → Stoffmuster ohne Sprünge
uvl = bm.loops.layers.uv.new("UVMap")
for f in bm.faces:
    for lp in f.loops:
        k = lp.vert.index; i = k % (NX + 1); j = k // (NX + 1)
        lp[uvl].uv = (i / NX * WID, 1.0 - j / NY * LEN)
me = bpy.data.meshes.new("Cape"); bm.to_mesh(me); bm.free()
cape = bpy.data.objects.new("Cape", me); bpy.context.scene.collection.objects.link(cape)

# Befestigung: oberste Reihe festgepinnt
pin = cape.vertex_groups.new(name="pin")
pin.add([i for i in range(NX + 1)], 1.0, 'REPLACE')
pin.add([NX + 1 + i for i in range(NX + 1)], 0.6, 'REPLACE')

cl = cape.modifiers.new("cloth", 'CLOTH')
s = cl.settings
s.quality = 12
s.mass = 0.4
s.tension_stiffness = 20; s.compression_stiffness = 20; s.shear_stiffness = 8
s.bending_stiffness = 1.2           # Wollstoff: weiche, aber nicht knittrige Falten
s.air_damping = 1.5
s.vertex_group_mass = "pin"
cl.collision_settings.distance_min = 0.006
cl.collision_settings.use_self_collision = True
cl.collision_settings.self_distance_min = 0.004
sc = bpy.context.scene; sc.frame_start = 1; sc.frame_end = 70
cl.point_cache.frame_start = 1; cl.point_cache.frame_end = 70
for f in range(1, 71):
    sc.frame_set(f)
bpy.context.view_layer.objects.active = cape
bpy.ops.object.modifier_apply(modifier="cloth")

# Für das Spiel reduzieren (Simulation fein, Spielmodell schlank), dann Materialstärke
sol = cape.modifiers.new("sol", 'SOLIDIFY'); sol.thickness = 0.007; sol.offset = 1.0
bpy.ops.object.modifier_apply(modifier="sol")
cape.data.shade_smooth()   # direkt am Netz glätten (der Operator wirkt nur auf ausgewählte Objekte)

# --- Gewichte vom Körper übertragen (Körper-Teil mit den meisten Gruppen) -----------------
torso = max(bodies, key=lambda o: len(o.vertex_groups) * (2 if "Body" in o.name else 1))
for g in torso.vertex_groups:
    cape.vertex_groups.new(name=g.name)
dt = cape.modifiers.new("dt", 'DATA_TRANSFER'); dt.object = torso
dt.use_vert_data = True; dt.data_types_verts = {'VGROUP_WEIGHTS'}
dt.vert_mapping = 'POLYINTERP_NEAREST'
dt.layers_vgroup_select_src = 'ALL'; dt.layers_vgroup_select_dst = 'NAME'
bpy.ops.object.datalayout_transfer(modifier="dt")
bpy.ops.object.modifier_apply(modifier="dt")
cape.vertex_groups.remove(cape.vertex_groups["pin"])
# Beinknochen aus dem Umhang entfernen → schwingt nicht mit jedem Schritt
for n in ["thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r"]:
    if n in cape.vertex_groups: cape.vertex_groups.remove(cape.vertex_groups[n])
# Unterer Umhang folgt anteilig BEIDEN Oberschenkeln: geht ein Bein nach hinten, weicht der Stoff mit aus
gl = cape.vertex_groups.new(name="thigh_l"); gr = cape.vertex_groups.new(name="thigh_r")
mw = cape.matrix_world
for v in cape.data.vertices:
    z = (mw @ v.co).z
    t = max(0.0, min(1.0, (0.98 - z) / 0.45))
    if t > 0:
        gl.add([v.index], 0.32 * t, 'REPLACE'); gr.add([v.index], 0.32 * t, 'REPLACE')
        for g in v.groups:
            if g.group not in (gl.index, gr.index): g.weight *= (1.0 - 0.64 * t)
bpy.ops.object.vertex_group_normalize_all(lock_active=False)
bpy.ops.object.vertex_group_limit_total(limit=4)
cape.parent = arm
am = cape.modifiers.new("arm", 'ARMATURE'); am.object = arm

# Material + UV (Saum-Kante über UV erkennbar)
mat = bpy.data.materials.new("M_Cape"); cape.data.materials.append(mat)

# Nur Umhang + Skelett exportieren
for b in bodies: b.hide_set(True); b.select_set(False)
cape.select_set(True); arm.select_set(True)
bpy.ops.export_scene.gltf(filepath=out, use_selection=True, export_skins=True, export_animations=False)
# Prüfbild der Simulation (Rückansicht) zur Kontrolle von Löchern/Abschnitten
xs = [v.co.x for v in cape.data.vertices]; zs = [v.co.z for v in cape.data.vertices]
print("CAPE_BOUNDS x", round(min(xs), 3), round(max(xs), 3), "z", round(min(zs), 3), round(max(zs), 3))
print("CAPE_OK", len(cape.data.vertices), "Ecken", len(cape.data.polygons), "Flächen")
