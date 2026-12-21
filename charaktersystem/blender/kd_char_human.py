"""
KINGDAWN – Mensch-Baukasten in Spielqualität (Low-Poly, facettiert, Stil des Konzeptbilds)

Baut das Rig KD_Human mit geformtem Grundkörper (m) und den ersten Teilen:
  Bauer:  FACE__face_01..03, HAIR__short_01 (+_cap), BEARD__full_01, TORSO__vest_01 (Hemd + Weste),
          TORSO__shirt_01, LEGS__trousers_01, FEET__boots_01, BELT__belt_01
  Wache:  HEADGEAR__helm_open_01, TORSO__chain_01, TABARD__tabard_01 (Lilie), SHOULDER_L/R__pauldron_01,
          ARMS__vambrace_01, HANDS__gauntlets_01, LEGS__plate_01
Alles mit Godot-Humanoid-Knochen, Paletten-Materialien und weichen Gewichten. Kleidung nutzt dieselbe
Gewichtsfunktion wie der Körper (gleiche Kette, gleiche Stelle → gleiche Gewichte), dadurch sticht beim
Bewegen nichts durch.

Aufruf:  blender -b --factory-startup --python kd_char_human.py -- --save kd_human.blend
         danach  kd_char_export.py -- --out <godot>/characters/rigs --rig KD_Human
"""

import bpy
import math
import os
import sys
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kd_char_demo as D  # noqa: E402  (Rig-Aufbau + Paletten-Materialien teilen)

HEAD_SCALE = 1.24           # Kopf + alles am Kopf größer (stilisiert wie im Konzeptbild, ca. 5,5 Kopflängen)
HAND_SCALE = 1.32           # Hände und Handschuhe kräftiger
FOOT_SCALE = 1.16           # Füße/Stiefel größer (Breite/Länge, Sohle bleibt am Boden)
N = 8                       # Ecken pro Ring → facettierter Look wie im Konzeptbild
PH = math.pi / 8            # Drehung, damit vorne eine flache Fläche liegt
C8 = math.cos(PH)           # Abstand der Frontfläche = C8 * ry
HUMAN = {"hip": 0.97, "torso": 1.06, "neck": 0.05, "head": 0.25, "shoulder": 0.19, "arm": 0.29, "hand": 0.09,
         "legx": 0.1, "foot": 0.24}


def clamp(x, a=0.0, b=1.0): return a if x < a else b if x > b else x


def lerp(a, b, t): return a + (b - a) * t


def nw(w):
    """Gewichte bereinigen: nur > 1 %, höchstens 4 Knochen, Summe 1."""
    it = sorted(((k, v) for k, v in w.items() if v > 0.01), key=lambda kv: -kv[1])[:4]
    s = sum(v for _, v in it) or 1.0
    return {k: v / s for k, v in it}


def wadd(w, bone, amt):
    """amt Anteil zu bone verschieben (andere werden anteilig kleiner)."""
    if amt <= 0: return w
    w = {k: v * (1 - amt) for k, v in w.items()}
    w[bone] = w.get(bone, 0) + amt
    return w


# ------------------------------------------------------------------ Mesh-Sammler
class Part:
    def __init__(self, rig, name):
        self.rig, self.name = rig, name
        self.co, self.w, self.f, self.fm = [], [], [], []

    def v(self, co, w):
        self.co.append(Vector(co)); self.w.append(nw(w)); return len(self.co) - 1

    def face(self, idx, key, inside=None):
        """Fläche; mit inside (Punkt im Inneren) wird die Normale automatisch nach außen gedreht."""
        if inside is not None:
            p = [self.co[i] for i in idx]
            n = (p[1] - p[0]).cross(p[2] - p[0])
            c = sum(p, Vector()) / len(p)
            if n.dot(c - Vector(inside)) < 0: idx = list(reversed(idx))
        self.f.append(list(idx)); self.fm.append(key)

    def done(self, props=None):
        bones = self.rig.data.bones
        hb = bones["Head"].head_local
        piv = {sd: bones[sd + "Hand"].head_local for sd in ("Left", "Right")}
        fpv = {sd: bones[sd + "Foot"].head_local for sd in ("Left", "Right")}
        for i, w in enumerate(self.w):          # Kopf/Hände/Füße stilisiert vergrößern (weich über Gewicht)
            h = w.get("Head", 0.0)
            if h > 0: self.co[i] = hb + (self.co[i] - hb) * (1 + (HEAD_SCALE - 1) * h)
            for sd in ("Left", "Right"):
                k = w.get(sd + "Hand", 0.0)
                if k > 0: self.co[i] = piv[sd] + (self.co[i] - piv[sd]) * (1 + (HAND_SCALE - 1) * k)
                k = w.get(sd + "Foot", 0.0) + w.get(sd + "Toes", 0.0)
                if k > 0:
                    f = 1 + (FOOT_SCALE - 1) * min(k, 1.0)
                    c = self.co[i]; o = fpv[sd]
                    self.co[i] = Vector((o.x + (c.x - o.x) * f, o.y + (c.y - o.y) * f, c.z * (1 + (f - 1) * 0.5)))
        me = bpy.data.meshes.new(self.name)
        me.from_pydata([tuple(c) for c in self.co], [], self.f)
        keys = []
        for k in self.fm:
            if k not in keys: keys.append(k)
        for k in keys: me.materials.append(D.mat(k))
        for p, k in zip(me.polygons, self.fm):
            p.material_index = keys.index(k); p.use_smooth = False
        me.validate(); me.update()
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        groups = {}
        for i, w in enumerate(self.w):
            for b, x in w.items(): groups.setdefault(b, []).append((i, x))
        for b, lst in groups.items():
            g = ob.vertex_groups.new(name=b)
            for i, x in lst: g.add([i], x, 'REPLACE')
        ob.parent = self.rig
        md = ob.modifiers.new("Armature", 'ARMATURE'); md.object = self.rig
        for k, v in (props or {}).items(): ob[k] = v
        return ob

    # ---- Grundformen
    def box(self, c, size, w, key, rot=None):
        """Quader mit Mitte c, Größe size, optional Drehmatrix rot (3x3)."""
        R = rot or Matrix.Identity(3)
        c = Vector(c); hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
        ids = [self.v(c + R @ Vector((sx * hx, sy * hy, sz * hz)), w) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        for q in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
            self.face([ids[i] for i in q], key, c)

    def slab(self, pts2d, o, ax, ay, n, th, w, key):
        """Flache Platte aus einem (konvexen) 2D-Umriss, ax/ay Achsen der Ebene, n nach außen, Dicke th."""
        o, ax, ay, n = Vector(o), Vector(ax), Vector(ay), Vector(n)
        f = [self.v(o + ax * x + ay * y + n * th, w) for x, y in pts2d]
        b = [self.v(o + ax * x + ay * y, w) for x, y in pts2d]
        ins = o + n * (th / 2) + sum(((ax * x + ay * y) for x, y in pts2d), Vector()) / len(pts2d)
        self.face(f, key, ins); self.face(b, key, ins)
        m = len(pts2d)
        for i in range(m):
            j = (i + 1) % m
            self.face([f[i], f[j], b[j], b[i]], key, ins)

    def tetra(self, pts, w, key):
        ids = [self.v(p, w) for p in pts]
        ins = sum((Vector(p) for p in pts), Vector()) / 4
        for t in ((0, 1, 2), (0, 1, 3), (0, 2, 3), (1, 2, 3)): self.face([ids[i] for i in t], key, ins)


# ------------------------------------------------------------------ Ketten (Knochenzüge) und Gewichte
class Chain:
    """Knochenzug, Parameter s läuft über die Knochen (0..1 erster, 1..2 zweiter …). pre/post: Nachbarknochen
    außerhalb der Kette, in die an den Enden weich übergeblendet wird."""

    def __init__(self, rig, bones, pre=None, post=None, ref=(0, -1, 0)):
        self.b = bones; self.pre, self.post = pre, post
        self.h = [rig.data.bones[n].head_local.copy() for n in bones]
        self.t = [rig.data.bones[n].tail_local.copy() for n in bones]
        self.ref = Vector(ref)

    def _i(self, s):
        i = int(math.floor(s)); i = max(0, min(len(self.b) - 1, i)); return i, s - i

    def dir(self, s):
        i, t = self._i(s)
        d = (self.t[i] - self.h[i]).normalized()
        if t < 0.15 and i > 0:      # an Gelenken Richtung weich mitteln → keine Lücken zwischen Ringen
            d = (self.t[i - 1] - self.h[i - 1]).normalized().lerp(d, 0.5 + t / 0.3).normalized()
        elif t > 0.85 and i < len(self.b) - 1:
            d = d.lerp((self.t[i + 1] - self.h[i + 1]).normalized(), (t - 0.85) / 0.3).normalized()
        return d

    def at(self, s):
        i, t = self._i(s)
        return self.h[i].lerp(self.t[i], t)

    def frame(self, s):
        d = self.dir(s)
        ref = self.ref if abs(self.ref.dot(d)) < 0.85 else Vector((0, 0, 1))
        u = (ref - d * ref.dot(d)).normalized()     # „vorne“
        v = d.cross(u).normalized()                  # „seitlich“
        return d, u, v

    def weight(self, s, blend=0.3):
        i, t = self._i(s)
        w = {self.b[i]: 1.0}
        prev = self.b[i - 1] if i > 0 else self.pre
        nxt = self.b[i + 1] if i < len(self.b) - 1 else self.post
        if prev and t < blend: w = wadd(w, prev, 0.5 * (1 - max(t, 0) / blend))
        if nxt and t > 1 - blend: w = wadd(w, nxt, 0.5 * (min(t, 1) - (1 - blend)) / blend)
        return w


def sample(secs, s):
    """Querschnitt-Tabelle [(s, rx, ry, dx, dy)] an Stelle s linear abtasten."""
    if s <= secs[0][0]: return secs[0][1:]
    for a, b in zip(secs, secs[1:]):
        if a[0] <= s <= b[0]:
            t = (s - a[0]) / max(b[0] - a[0], 1e-6)
            return tuple(lerp(x, y, t) for x, y in zip(a[1:], b[1:]))
    return secs[-1][1:]


def loft(p, ch, secs, key, wfn=None, cap0=True, cap1=True, n=N, rot=PH, skip=None):
    """Ringe entlang einer Kette. secs: [(s, rx, ry, dx, dy)], dy = nach vorne, dx = seitlich.
    key: Farbe oder Funktion(ring_index, ecke, mitte) → Farbe. wfn(punkt, s) → Gewichte (Standard: Kette).
    skip(ring_index, ecke, mitte) → True lässt die Fläche weg."""
    rings, cs = [], []
    for s, rx, ry, dx, dy in secs:
        d, u, v = ch.frame(s)
        c = ch.at(s) + v * dx + u * dy
        r = []
        for k in range(n):
            a = rot + 2 * math.pi * k / n
            pt = c + v * (rx * math.cos(a)) + u * (ry * math.sin(a))
            r.append(p.v(pt, wfn(pt, s) if wfn else ch.weight(s)))
        rings.append(r); cs.append(c)
    kf = key if callable(key) else (lambda j, k, m: key)
    for j in range(len(rings) - 1):
        ins = (cs[j] + cs[j + 1]) / 2
        for k in range(n):
            k1 = (k + 1) % n
            q = [rings[j][k], rings[j + 1][k], rings[j + 1][k1], rings[j][k1]]
            m = sum((p.co[i] for i in q), Vector()) / 4
            if skip and skip(j, k, m): continue
            p.face(q, kf(j, k, m), ins)
    c0 = kf(0, -1, cs[0]); c1 = kf(len(rings) - 1, -1, cs[-1])
    if cap0: p.face(rings[0], c0, cs[0] + ch.dir(secs[0][0]) * 0.05)
    if cap1: p.face(rings[-1], c1, cs[-1] - ch.dir(secs[-1][0]) * 0.05)
    return rings


def grow(secs, s_list, add, addy=None):
    """Hülle über einer Körpertabelle: an den Stellen s_list abtasten und Radien vergrößern."""
    out = []
    for s in s_list:
        rx, ry, dx, dy = sample(secs, s)
        a = add(s) if callable(add) else add
        ay = (addy(s) if callable(addy) else addy) if addy is not None else a
        out.append((s, rx + a, ry + ay, dx, dy))
    return out


def arc_band(p, ch, secs, sa, sb, add, a0, a1, th, key, wfn=None, steps=4, rings=2):
    """Gebogene Platte (Schulterplatte, Knieschutz …): Winkelbereich a0..a1 (Grad, 90 = vorne) über s sa..sb,
    Abstand add über der Körpertabelle, Dicke th."""
    grid_o, grid_i = [], []
    for j in range(rings):
        s = lerp(sa, sb, j / (rings - 1))
        rx, ry, dx, dy = sample(secs, s)
        d, u, v = ch.frame(s)
        c = ch.at(s) + v * dx + u * dy
        ro, ri = [], []
        a_add = add(s, j) if callable(add) else add
        for k in range(steps + 1):
            a = math.radians(lerp(a0, a1, k / steps))
            dirv = v * math.cos(a) * (rx + a_add) + u * math.sin(a) * (ry + a_add)
            pt = c + dirv
            nrm = (v * math.cos(a) / max(rx + a_add, 1e-3) + u * math.sin(a) / max(ry + a_add, 1e-3)).normalized()
            w = wfn(pt, s) if wfn else ch.weight(s)
            ro.append(p.v(pt + nrm * th, w)); ri.append(p.v(pt, w))
        grid_o.append(ro); grid_i.append(ri)
    ins_c = ch.at((sa + sb) / 2)
    for j in range(rings - 1):
        for k in range(steps):
            p.face([grid_o[j][k], grid_o[j][k + 1], grid_o[j + 1][k + 1], grid_o[j + 1][k]], key, ins_c)
            p.face([grid_i[j][k], grid_i[j][k + 1], grid_i[j + 1][k + 1], grid_i[j + 1][k]], key,
                   ins_c * 0.0 + p.co[grid_o[j][k]] * 2 - ins_c)   # innen: Normale zur Kettenmitte
    # Ränder schließen
    for j in (0, rings - 1):
        for k in range(steps):
            p.face([grid_o[j][k], grid_o[j][k + 1], grid_i[j][k + 1], grid_i[j][k]], key,
                   (p.co[grid_o[j][k]] + p.co[grid_i[j][k]]) / 2 - ch.dir(sa if j == 0 else sb) * (0.05 if j == 0 else -0.05))
    for k in (0, steps):
        for j in range(rings - 1):
            mid = (p.co[grid_o[j][k]] + p.co[grid_i[j + 1][k]]) / 2
            side = (p.co[grid_o[j][1 if k == 0 else steps - 1]] - p.co[grid_o[j][k]])
            p.face([grid_o[j][k], grid_o[j + 1][k], grid_i[j + 1][k], grid_i[j][k]], key, mid + side * 0.3)


# ------------------------------------------------------------------ Körper
class Body:
    """Alle Maße und Gewichtsfunktionen des Grundkörpers – Kleidung wird darüber gelegt."""

    def __init__(self, rig):
        self.rig = rig
        b = lambda n: (rig.data.bones[n].head_local.copy(), rig.data.bones[n].tail_local.copy())
        self.hip0 = b("Hips")[0].z
        self.torso = Chain(rig, ["Hips", "Spine", "Chest", "UpperChest", "Neck"])
        self.head = Chain(rig, ["Head"], pre="Neck")
        self.hz = b("Head")[0].z
        self.arm = {sd: Chain(rig, [sd + "UpperArm", sd + "LowerArm", sd + "Hand"], pre=sd + "Shoulder") for sd in ("Left", "Right")}
        self.leg = {sd: Chain(rig, [sd + "UpperLeg", sd + "LowerLeg"], pre="Hips", post=sd + "Foot") for sd in ("Left", "Right")}
        self.foot = {sd: Chain(rig, [sd + "Foot", sd + "Toes"], pre=sd + "LowerLeg", ref=(0, 0, 1)) for sd in ("Left", "Right")}
        # Rumpf über Höhe z: (z, rx, ry, dx, dy)
        self.TZ = [(0.86, 0.13, 0.095, 0, 0.0), (0.92, 0.165, 0.11, 0, 0.0), (0.99, 0.178, 0.118, 0, 0.0),
                   (1.07, 0.163, 0.112, 0, 0.004), (1.17, 0.172, 0.12, 0, 0.01), (1.27, 0.19, 0.13, 0, 0.018),
                   (1.36, 0.198, 0.128, 0, 0.014), (1.415, 0.186, 0.118, 0, 0.008), (1.45, 0.166, 0.106, 0, 0.004),
                   (1.475, 0.136, 0.094, 0, 0.002), (1.495, 0.1, 0.078, 0, 0.002), (1.51, 0.064, 0.06, 0, 0.004), (1.6, 0.052, 0.052, 0, 0.012)]
        BW = 1.16                                   # kräftiger Rumpf (Konzeptbild: gedrungen, breit)
        self.TZ = [(z, rx * (BW if z < 1.5 else 1), ry * (BW if z < 1.5 else 1), dx, dy) for z, rx, ry, dx, dy in self.TZ]
        self.T = [(self.s_of_z(z),) + tuple(r) for z, *r in self.TZ]
        # Arm: s über Oberarm (0..1), Unterarm (1..2), Hand (2..3)
        # an der Wurzel flach nach oben (rx = Richtung Schulterdach), damit die Schulter rund abfällt statt eckig
        self.A = [(-0.12, 0.046, 0.062, 0, 0), (0.04, 0.054, 0.072, 0.0, 0.0), (0.18, 0.066, 0.076, 0, 0.002),
                  (0.34, 0.07, 0.072, 0, 0.004),
                  (0.72, 0.06, 0.062, 0, 0), (1.0, 0.053, 0.055, 0, 0), (1.22, 0.058, 0.055, 0, 0.004),
                  (1.7, 0.045, 0.04, 0, 0), (1.98, 0.035, 0.031, 0, 0)]
        self.A = [(s_, rx * 1.24, ry * 1.24, dx, dy) for s_, rx, ry, dx, dy in self.A]
        # Bein: Oberschenkel 0..1, Unterschenkel 1..2
        self.L = [(-0.1, 0.092, 0.098, 0, 0), (0.06, 0.094, 0.1, 0, 0), (0.42, 0.084, 0.09, 0, 0.004),
                  (0.86, 0.062, 0.066, 0, 0.006), (1.0, 0.058, 0.062, 0, 0.004), (1.25, 0.062, 0.068, 0, -0.012),
                  (1.7, 0.045, 0.046, 0, -0.004), (1.95, 0.038, 0.04, 0, 0)]
        self.L = [(s_, rx * 1.18, ry * 1.18, dx, dy) for s_, rx, ry, dx, dy in self.L]
        # Kopf über Höhe ab Kopfknochen: (dz, rx, ry, dx, dy)
        self.HZ = [(-0.03, 0.05, 0.055, 0, 0.012), (0.005, 0.056, 0.07, 0, 0.036), (0.04, 0.079, 0.09, 0, 0.026),
                   (0.08, 0.09, 0.102, 0, 0.013), (0.12, 0.094, 0.108, 0, 0.006), (0.155, 0.095, 0.11, 0, 0.004),
                   (0.19, 0.093, 0.108, 0, 0.0), (0.225, 0.081, 0.097, 0, -0.005), (0.25, 0.057, 0.07, 0, -0.01),
                   (0.263, 0.024, 0.032, 0, -0.01)]
        hl = self.head.t[0].z - self.head.h[0].z
        self.H = [(dz / hl,) + tuple(r) for dz, *r in self.HZ]
        self.hl = hl

    def s_of_z(self, z):
        ch = self.torso
        for i in range(len(ch.b)):
            a, b = ch.h[i].z, ch.t[i].z
            if z <= b or i == len(ch.b) - 1:
                return i + (z - a) / (b - a)
        return 0.0

    def hs(self, dz): return dz / self.hl

    # ---- Gewichte rund um den Rumpf (Körper, Hemd, Kette, Wappenrock, Gürtel nutzen dieselbe Funktion)
    def w_torso(self, pt, s=None):
        z = pt.z
        w = self.torso.weight(self.s_of_z(z))
        ax, sd = abs(pt.x), ("Left" if pt.x > 0 else "Right")
        if z < self.hip0 + 0.02 and ax > 0.02:     # Schritt / Rocksaum folgt den Beinen
            f = clamp((self.hip0 + 0.02 - z) / 0.22) * clamp((ax - 0.02) / 0.08)
            w = wadd(w, sd + "UpperLeg", 0.55 * f)
        if z > 1.33 and ax > 0.12:                  # Schulterecke folgt dem Arm
            f = clamp((ax - 0.12) / 0.1) * clamp((z - 1.33) / 0.1)
            w = wadd(w, sd + "Shoulder", 0.3 * f)
            w = wadd(w, sd + "UpperArm", 0.3 * f)
        return w

    def w_head(self, pt, s=None):
        w = {"Head": 1.0}
        if pt.z < self.hz + 0.02: w = wadd(w, "Neck", 0.5 * clamp((self.hz + 0.02 - pt.z) / 0.05))
        return w

    def torso_front(self, x, z, add, back=False):
        """y der Rumpf-Oberfläche (Achteck) bei Breite x, Höhe z, um add vergrößert."""
        rx, ry, dx, dy = sample(self.T, self.s_of_z(z))
        rx += add; ry += add
        ax = abs(x)
        x0, y0 = rx * math.cos(3 * PH), ry * math.sin(3 * PH)       # Ecke 67,5°
        x1, y1 = rx * math.cos(PH), ry * math.sin(PH)               # Ecke 22,5°
        if ax <= x0: yy = y0
        elif ax <= x1: yy = lerp(y0, y1, (ax - x0) / (x1 - x0))
        else: yy = y1 * max(0.0, 1 - (ax - x1) / max(rx - x1, 1e-3))
        return (yy - dy) if back else -(yy + dy)

    def head_front(self, dz, add=0.0):
        rx, ry, dx, dy = sample(self.H, self.hs(dz))
        return -((ry + add) * C8 + dy), rx

    # ---- Rumpf-Hülle (z-Liste)
    def torso_shell(self, p, zs, add, key, skip=None, cap0=False, cap1=False):
        secs = []
        for z in zs:
            rx, ry, dx, dy = sample(self.T, self.s_of_z(z))
            a = add(z) if callable(add) else add
            secs.append((self.s_of_z(z), rx + a, ry + a, dx, dy))
        return loft(p, self.torso, secs, key, self.w_torso, cap0=cap0, cap1=cap1, skip=skip)


def zrange(a, b, step):
    n = max(1, int(round((b - a) / step)))
    return [a + (b - a) * i / n for i in range(n + 1)]


# ------------------------------------------------------------------ Teile bauen
def body_parts(rig, B):
    # Rumpf + Hals (Unterhose CLOTH_B unterhalb der Hüfte)
    p = Part(rig, "BODY_TORSO__base__m")
    B.torso_shell(p, [z for z, *_ in B.TZ], 0.0,
                  lambda j, k, m: "CLOTH_B" if m.z < B.hip0 + 0.04 else "SKIN", cap0=True, cap1=False)
    p.done()
    # Arme
    p = Part(rig, "BODY_ARMS__base")
    for sd in ("Left", "Right"): loft(p, B.arm[sd], B.A, "SKIN")
    p.done()
    # Hände: Handfläche + Finger als Block + Daumen (Breite liegt vorne/hinten, Handfläche zum Bein)
    p = Part(rig, "BODY_HANDS__base")
    for sd in ("Left", "Right"): hand(p, B, sd, 0.0, "SKIN")
    p.done()
    # Beine (oben Unterhose)
    p = Part(rig, "BODY_LEGS__base__m")
    for sd in ("Left", "Right"):
        loft(p, B.leg[sd], B.L, lambda j, k, m: "CLOTH_B" if j < 2 else "SKIN")
    p.done()
    # Füße
    p = Part(rig, "BODY_FEET__base")
    for sd in ("Left", "Right"): foot(p, B, sd, 0.0, "SKIN")
    p.done()
    # Kopf mit Nase, Ohren, Brauenwulst, Kinn
    p = Part(rig, "BODY_HEAD__base")
    loft(p, B.head, B.H, "SKIN", B.w_head, cap0=True, cap1=True)
    hz = B.hz
    wf = {"Head": 1.0}
    yb, _ = B.head_front(0.165)
    yn, _ = B.head_front(0.1)
    p.tetra([(0, yb + 0.004, hz + 0.168), (-0.017, yn + 0.004, hz + 0.098), (0.017, yn + 0.004, hz + 0.098),
             (0, yn - 0.03, hz + 0.104)], wf, "SKIN")                                   # Nase
    for x in (1, -1):    # Wangenknochen
        yc, rxc = B.head_front(0.118)
        p.box((x * 0.055, yc + 0.012, hz + 0.118), (0.04, 0.03, 0.026), wf, "SKIN",
              Matrix.Rotation(math.radians(28 * x), 3, 'Z'))
    y1, _ = B.head_front(0.03)
    p.box((0, y1 - 0.002, hz + 0.028), (0.05, 0.02, 0.03), wf, "SKIN")                    # Kinn
    for x in (1, -1):
        _, rx = B.head_front(0.14)
        p.box((x * (rx * 0.98), 0.01, hz + 0.135), (0.02, 0.042, 0.058), wf, "SKIN",
              Matrix.Rotation(math.radians(-8 * x), 3, 'Z'))                              # Ohren
    p.done()


def hand(p, B, sd, add, key, cuff=0.0, plate=False):
    """Locker geschlossene Hand: Handrücken, eingerollte Finger (zur Handfläche = +v), Knöchelkante, Daumen vorn."""
    ch = B.arm[sd]
    # Handfläche: breit (ry = vorne/hinten), flach (rx)
    loft(p, ch, [(1.97, 0.032 + add, 0.036 + add, 0, 0), (2.12, 0.03 + add, 0.054 + add, 0.002, 0),
                 (2.55, 0.032 + add, 0.06 + add, 0.004, 0.0), (2.85, 0.034 + add, 0.058 + add, 0.008, 0)], key)
    # Finger: eingerollt – kurzer Block, der zur Handfläche hin abknickt
    d, u, v = ch.frame(2.9)
    base = ch.at(2.85) + v * (0.008)
    tip = base + d * (0.05 + add) + v * (0.03)
    ax = (tip - base).normalized()
    uu = (u - ax * u.dot(ax)).normalized()          # Breite der Finger liegt vorne/hinten (wie die Handfläche)
    R = Matrix((uu, ax.cross(uu).normalized(), ax)).transposed()   # Spalten: Breite, Dicke, Länge
    w = ch.weight(2.9)
    p.box((base + tip) / 2, (0.1 + 2 * add, 0.05 + 2 * add, (tip - base).length + 0.02), w, key, R)
    # Fingerkuppen-Kante unten (zeigt die gebogenen Finger)
    p.box(tip + v * 0.004 - ax * 0.006, (0.092 + 2 * add, 0.04 + add, 0.026 + add), w, key, R)
    # Knöchelkante auf dem Handrücken
    kn = ch.at(2.82) - v * (0.03 + add)
    p.box(kn, (0.104 + 2 * add, 0.016, 0.024), ch.weight(2.8), "METAL_DARK" if plate else key, R)
    # Daumen: liegt vorne an und zeigt zu den Fingern
    c = ch.at(2.2) + u * (0.05 + add) + v * 0.006
    t = c + d * (0.06 + add) + v * 0.014 - u * 0.006
    a2 = (t - c).normalized()
    vv = (v - a2 * v.dot(a2)).normalized()
    p.box((c + t) / 2, (0.026 + add, 0.028 + add, (t - c).length + 0.02), ch.weight(2.4), key,
          Matrix((vv, a2.cross(vv).normalized(), a2)).transposed())
    if plate:     # Panzerhandschuh: Platte über dem Handrücken
        hb = ch.at(2.4) - v * (0.036 + add)
        dd = ch.dir(2.4); uu2 = (u - dd * u.dot(dd)).normalized()
        p.box(hb, (0.12, 0.012, 0.07), ch.weight(2.4), key, Matrix((uu2, dd.cross(uu2).normalized(), dd)).transposed())
    if cuff:
        loft(p, ch, [(1.72, 0.038 + cuff, 0.036 + cuff, 0, 0), (2.02, 0.052 + cuff, 0.056 + cuff, 0, 0)], key)


def foot(p, B, sd, add, key, top=0.0):
    """Fuß/Schuh entlang Foot→Toes, Sohle bei z = 0."""
    ch = B.foot[sd]
    out = []
    for s, w_, h_ in ((-0.55, 0.04, 0.045), (-0.25, 0.048, 0.06), (0.15, 0.052, 0.055), (0.6, 0.055, 0.045),
                      (1.0, 0.054, 0.038), (1.45, 0.05, 0.032), (1.85, 0.04, 0.026)):
        d, u, v = ch.frame(s)
        cz = ch.at(s).z
        hh = h_ + add + (top if s < 0.4 else 0)
        dy = (hh * C8 - cz) / max(u.z, 0.3)                # Sohle bündig auf z = 0
        out.append((s, w_ + add, hh, 0, dy))
    loft(p, ch, out, key)


def face_parts(rig, B):
    hz = B.hz
    wf = {"Head": 1.0}
    for i, (ew, eh, by, tilt, mw) in enumerate(((0.026, 0.012, 0.0, 9, 0.042), (0.024, 0.014, 0.006, 3, 0.036),
                                                (0.028, 0.01, -0.004, 14, 0.048))):
        p = Part(rig, f"FACE__face_0{i + 1}")
        ye, _ = B.head_front(0.148)
        yb, _ = B.head_front(0.172)
        ym, _ = B.head_front(0.076)
        for x in (1, -1):
            p.box((x * 0.036, ye + 0.001, hz + 0.146), (ew * 1.15, 0.01, eh * 1.25), wf, "EYES")
            p.box((x * 0.038, yb - 0.016, hz + 0.174 + by), (0.046, 0.016, 0.013), wf, "HAIR",
                  Matrix.Rotation(math.radians(tilt * x), 3, 'Y'))
        p.box((0, ym - 0.001, hz + 0.074), (mw, 0.008, 0.008), wf, "DARK")
        p.done()


def hair_parts(rig, B):
    hz = B.hz
    for cap in (False, True):
        p = Part(rig, "HAIR__short_01" + ("_cap" if cap else ""))
        top = 0.17 if cap else 0.275
        dzs = [0.07, 0.11, 0.15, 0.19, 0.225, 0.25, 0.266] if not cap else [0.07, 0.11, 0.15, 0.17]
        secs = []
        for dz in dzs:
            rx, ry, dx, dy = sample(B.H, B.hs(min(dz, 0.262)))
            a = 0.012 if dz < 0.24 else 0.016
            secs.append((B.hs(dz), rx + a, ry + a + 0.004, dx, dy - 0.004))
        if not cap: secs[-1] = (B.hs(0.272), 0.035, 0.045, 0, -0.012)

        def skip(j, k, m):   # Gesicht frei lassen: vorne erst ab Stirn, an den Seiten ab Ohrhöhe
            fwd = m.y < -0.03
            if fwd and m.z < hz + 0.19: return True
            if m.y < 0.0 and abs(m.x) > 0.03 and m.z < hz + 0.12: return True
            return False
        loft(p, B.head, secs, "HAIR", B.w_head, cap0=False, cap1=not cap, skip=skip)
        wf = {"Head": 1.0}
        if not cap:   # zerzauste Strähnen oben und als Pony
            yf, _ = B.head_front(0.232, 0.012)
            for x, z, rz in ((-0.05, 0.206, -14), (-0.012, 0.212, 4), (0.026, 0.21, 10), (0.058, 0.202, 16)):
                # Strähnen als Keile, die über den Haaransatz nach vorn/unten fallen
                c = Vector((x, yf + 0.006, hz + z))
                p.tetra([c + Vector((-0.028, 0.03, 0.03)), c + Vector((0.028, 0.03, 0.03)), c + Vector((0.0, 0.05, -0.01)),
                         c + Vector((rz * 0.0006, -0.012, -0.02))], wf, "HAIR")
            for x, y, z, rz in ((-0.05, 0.0, 0.258, 20), (0.05, 0.01, 0.258, -25), (0.0, 0.04, 0.256, 5),
                                (-0.02, -0.03, 0.262, -12), (0.03, -0.02, 0.262, 15), (0.0, 0.08, 0.235, 0)):
                R = Matrix.Rotation(math.radians(rz), 3, 'Z') @ Matrix.Rotation(math.radians(-18), 3, 'X')
                p.box((x, y, hz + z), (0.06, 0.08, 0.022), wf, "HAIR", R)
        if not cap:
            import random
            rnd = random.Random(7)
            for i in range(14):           # Strähnen rund um den Oberkopf, schräg nach außen/unten
                a = 2 * math.pi * i / 14 + rnd.uniform(-0.15, 0.15)
                dzs_ = rnd.uniform(0.2, 0.255)
                rx_, ry_, _, dy_ = sample(B.H, B.hs(min(dzs_, 0.25)))
                d_ = Vector((math.cos(a), math.sin(a), 0))
                if d_.y < -0.5 and dzs_ < 0.235: continue        # nicht ins Gesicht
                c = Vector((d_.x * (rx_ + 0.008), d_.y * (ry_ + 0.008) - dy_, hz + dzs_))
                up = Vector((0, 0, 1))
                p.tetra([c + up * 0.03 - d_ * 0.02, c + d_.cross(up) * 0.022, c - d_.cross(up) * 0.022,
                         c + d_ * 0.03 - up * rnd.uniform(0.02, 0.04)], wf, "HAIR")
        for x in (1, -1):        # Koteletten
            _, rx = B.head_front(0.12)
            p.box((x * (rx + 0.004), -0.03, hz + 0.135), (0.014, 0.03, 0.07), wf, "HAIR")
        p.done()


def beard_parts(rig, B):
    hz = B.hz
    wf = {"Head": 1.0}
    p = Part(rig, "BEARD__full_01")
    secs = [(B.hs(-0.035), 0.04, 0.042, 0, 0.052), (B.hs(-0.01), 0.066, 0.064, 0, 0.044),
            (B.hs(0.025), 0.088, 0.083, 0, 0.032), (B.hs(0.063), 0.096, 0.097, 0, 0.018)]
    loft(p, B.head, secs, "HAIR", B.w_head, cap1=False)
    for x in (1, -1):    # Wangenbart bis zu den Koteletten
        _, rx = B.head_front(0.1)
        p.box((x * (rx - 0.012), -0.05, hz + 0.09), (0.012, 0.055, 0.075), wf, "HAIR",
              Matrix.Rotation(math.radians(-22 * x), 3, 'Z'))
    ym, _ = B.head_front(0.09)
    # Schnurrbart als ein Keil über dem Mund, Enden hängen herab
    p.slab([(-0.048, -0.022), (-0.03, 0.004), (0.0, 0.01), (0.03, 0.004), (0.048, -0.022), (0.0, -0.006)],
           (0, ym - 0.004, hz + 0.09), (1, 0, 0), (0, 0, 1), (0, -1, 0), 0.014, wf, "HAIR")
    p.done()
    p = Part(rig, "BEARD__goatee_01")
    secs = [(B.hs(-0.03), 0.025, 0.03, 0, 0.055), (B.hs(0.01), 0.04, 0.05, 0, 0.045), (B.hs(0.05), 0.045, 0.07, 0, 0.03)]
    loft(p, B.head, secs, "HAIR", B.w_head, cap1=True)
    for x in (1, -1):
        p.box((x * 0.022, ym - 0.008, hz + 0.088), (0.038, 0.016, 0.014), wf, "HAIR",
              Matrix.Rotation(math.radians(-16 * x), 3, 'Y'))
    p.done()


def sleeves(p, B, s0, s1, add, key, step=0.25):
    for sd in ("Left", "Right"):
        # an der Schulterwurzel etwas weiter, damit beim Armheben keine Haut zwischen Ärmel und Rumpf blitzt
        loft(p, B.arm[sd], grow(B.A, zrange(s0, s1, step), lambda s: add + 0.004 * clamp((0.2 - s) / 0.3)), key,
             cap0=True, cap1=True)


def torso_items(rig, B):
    top = 1.515
    # Hemd (Bauer): Rumpf + Ärmel bis über den Ellbogen hochgekrempelt
    def shirt(p, key="CLOTH_A", roll=True):
        B.torso_shell(p, zrange(0.95, top, 0.06), 0.012, key, cap0=True)
        if roll:
            sleeves(p, B, -0.12, 1.36, 0.014, key)
            for sd in ("Left", "Right"):
                loft(p, B.arm[sd], grow(B.A, [1.24, 1.32, 1.44, 1.5], lambda s: 0.03 if 1.28 < s < 1.46 else 0.02), key)   # Krempel-Wulst
        else:
            sleeves(p, B, -0.12, 1.92, 0.012, key)
    p = Part(rig, "TORSO__shirt_01"); shirt(p); p.done()
    # Weste über Hemd: vorne offener Streifen zeigt das Hemd
    p = Part(rig, "TORSO__vest_01")
    shirt(p)

    def vest_key(j, k, m):
        if k == 1: return "CLOTH_A"          # Fläche vorne Mitte (zwischen Ecke 1 und 2 = 67,5°…112,5°)
        return "LEATHER"
    B.torso_shell(p, zrange(0.98, 1.46, 0.08), 0.024, vest_key, cap0=True)
    p.done()

    # Kettenhemd: Reihen wechseln METAL/METAL_DARK → Ringgeflecht-Eindruck; Rock bis zum Oberschenkel
    p = Part(rig, "TORSO__chain_01")
    flare = lambda z: 0.014 + clamp((B.hip0 - z) / 0.18) * 0.03
    B.torso_shell(p, zrange(0.78, top, 0.034), flare,
                  lambda j, k, m: "METAL" if j % 3 == 0 else "METAL_DARK", cap0=False)
    for sd in ("Left", "Right"):
        loft(p, B.arm[sd], grow(B.A, zrange(-0.12, 0.92, 0.07), 0.013),
             lambda j, k, m: "METAL" if j % 3 == 0 else "METAL_DARK", cap0=True, cap1=False)
    # gepolsterter Kragen
    # hoher gepolsterter Kragen bis unters Kinn (oben weich in den Kopf übergeblendet)
    loft(p, B.torso, [(B.s_of_z(1.46), 0.108, 0.09, 0, 0.0), (B.s_of_z(1.5), 0.086, 0.08, 0, 0.006),
                      (B.s_of_z(1.545), 0.076, 0.074, 0, 0.012), (B.s_of_z(1.56), 0.07, 0.068, 0, 0.012)], "CLOTH_B",
         B.w_torso, cap0=False, cap1=False)
    loft(p, B.torso, [(B.s_of_z(1.538), 0.08, 0.078, 0, 0.012), (B.s_of_z(1.556), 0.08, 0.078, 0, 0.012)], "LEATHER",
         B.w_torso, cap0=False, cap1=False)                                                    # Lederband am Rand
    p.done({"kd_tier": 2})


def tabard(rig, B):
    """Wappenrock: Vorder- und Rückbahn, oben am Rumpf anliegend, unten frei fallend. Lilie vorne."""
    p = Part(rig, "TABARD__tabard_01")
    zs = [1.45, 1.38, 1.28, 1.17, 1.07, 0.99, 0.92, 0.84, 0.76, 0.72, 0.68]
    xs = [-1.0, -0.5, 0.0, 0.5, 1.0]
    th = 0.008
    for back in (False, True):
        go, gi = [], []
        for z in zs:
            hw = 0.15 if z > 1.36 else 0.165 if z > 0.99 else 0.17 + (0.99 - z) * 0.08
            ro, ri = [], []
            for f in xs:
                x = f * hw
                zz = max(z, 0.99)
                y = B.torso_front(x, zz, 0.028, back)
                if z < 0.99:                             # unterhalb der Hüfte gerade nach unten fallen
                    y += (-1 if not back else 1) * (0.99 - z) * 0.08
                pt = Vector((x, y, z))
                w = B.w_torso(pt)
                n = Vector((0, 1 if back else -1, 0))
                ro.append(p.v(pt + n * th, w)); ri.append(p.v(pt, w))
            go.append(ro); gi.append(ri)
        ins = Vector((0, 0, 1.1))
        for j in range(len(zs) - 1):
            for k in range(len(xs) - 1):
                key = "TRIM" if zs[j + 1] < 0.7 else "HERALD_A"
                p.face([go[j][k], go[j][k + 1], go[j + 1][k + 1], go[j + 1][k]], key, ins)
                ctr = (p.co[go[j][k]] + p.co[go[j + 1][k + 1]]) / 2
                p.face([gi[j][k], gi[j][k + 1], gi[j + 1][k + 1], gi[j + 1][k]], key, ctr * 2 - ins)
        for j in range(len(zs) - 1):          # Seitenkanten
            for k in (0, len(xs) - 1):
                key = "TRIM" if zs[j + 1] < 0.7 else "HERALD_A"
                m = (p.co[go[j][k]] + p.co[gi[j + 1][k]]) / 2
                p.face([go[j][k], go[j + 1][k], gi[j + 1][k], gi[j][k]], key, m - Vector((1 if k else -1, 0, 0)))
        for j in (0, len(zs) - 1):
            for k in range(len(xs) - 1):
                key = "TRIM" if j else "HERALD_A"
                m = (p.co[go[j][k]] + p.co[gi[j][k + 1]]) / 2
                p.face([go[j][k], go[j][k + 1], gi[j][k + 1], gi[j][k]], key, m - Vector((0, 0, 1 if j else -1)))
    # Seitliche Trim-Streifen vorne (gold, wie im Bild)
    for x in (1, -1):
        for (za, zb) in ((0.99, 1.38), (0.7, 0.99)):
            zm = (za + zb) / 2
            hw = 0.165 if zm > 0.99 else 0.17 + (0.99 - zm) * 0.08
            y = B.torso_front(x * hw * 0.93, max(zm, 0.99), 0.028) - 0.009
            if zm < 0.99: y -= (0.99 - zm) * 0.08
            p.box((x * hw * 0.93, y, zm), (0.022, 0.004, zb - za), B.w_torso(Vector((x * 0.15, 0, zm))), "TRIM")
    # Lilie (Fleur-de-lis) auf der Brust
    zc = 1.25
    o = Vector((0, B.torso_front(0, zc, 0.028) - th - 0.0005, zc))
    ax, ay, n = Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, -1, 0))
    w = B.w_torso(o)
    shapes = [[(0, 0.085), (0.02, 0.045), (0.012, 0.0), (-0.012, 0.0), (-0.02, 0.045)],            # Mittelblatt
              [(-0.012, 0.012), (-0.04, 0.05), (-0.062, 0.05), (-0.064, 0.022), (-0.034, -0.004)],  # links
              [(0.012, 0.012), (0.034, -0.004), (0.064, 0.022), (0.062, 0.05), (0.04, 0.05)],       # rechts
              [(-0.042, -0.006), (0.042, -0.006), (0.042, -0.022), (-0.042, -0.022)],               # Band
              [(-0.012, -0.022), (0.012, -0.022), (0.0, -0.06)],                                     # Fuß Mitte
              [(-0.022, -0.022), (-0.012, -0.022), (-0.04, -0.05)], [(0.012, -0.022), (0.022, -0.022), (0.04, -0.05)]]
    for sh in shapes:
        p.slab(sh, o, ax, ay, n, 0.004, w, "HERALD_B")
    p.done()


def legs_items(rig, B):
    # Hose: Hüfte + Beine, in die Stiefel gesteckt
    def trousers(p, key):
        B.torso_shell(p, zrange(0.84, 1.03, 0.06), 0.014, key, cap0=False, cap1=False)
        for sd in ("Left", "Right"):
            loft(p, B.leg[sd], grow(B.L, zrange(-0.1, 1.62, 0.2), 0.013), key, cap0=False, cap1=True)
    p = Part(rig, "LEGS__trousers_01"); trousers(p, "CLOTH_B"); p.done()
    # Plattenbeine der Wache: Kettenhose + Beintaschen vorne + Kniekacheln + Beinschienen
    p = Part(rig, "LEGS__plate_01")
    trousers(p, "METAL_DARK")
    for sd in ("Left", "Right"):
        ch = B.leg[sd]
        arc_band(p, ch, B.L, 0.08, 0.8, 0.03, 20, 160, 0.008, "METAL", steps=4, rings=3)        # Oberschenkel vorne
        arc_band(p, ch, B.L, 0.86, 1.14, lambda s, j: 0.034 if j == 1 else 0.026, 5, 175, 0.01, "METAL", steps=5, rings=3)
        loft(p, ch, grow(B.L, [1.14, 1.3, 1.5, 1.7, 1.86], 0.044), "METAL")                    # Beinschiene
        loft(p, ch, grow(B.L, [1.84, 1.9], 0.05), "METAL_DARK", cap0=False)
    p.done({"kd_tier": 3})


def feet_items(rig, B):
    p = Part(rig, "FEET__boots_01")
    for sd in ("Left", "Right"):
        foot(p, B, sd, 0.014, "LEATHER", top=0.006)
        loft(p, B.leg[sd], grow(B.L, [1.5, 1.7, 1.9, 1.98], 0.024), "LEATHER", cap1=False)
        loft(p, B.leg[sd], grow(B.L, [1.44, 1.52, 1.56], 0.034), "LEATHER")                    # Stulpe
        # Sohle dunkel
        ch = B.foot[sd]
        a, b = ch.at(-0.55), ch.at(1.85)
        p.box(((a.x + b.x) / 2, (a.y + b.y) / 2, 0.006), (0.12, abs(b.y - a.y) + 0.03, 0.012), ch.weight(0.6), "DARK")
    p.done()


def belt(rig, B):
    p = Part(rig, "BELT__belt_01")
    B.torso_shell(p, [0.99, 1.035], 0.046, "LEATHER", cap0=False, cap1=False)
    yb = B.torso_front(0, 1.012, 0.046)
    w = B.w_torso(Vector((0, 0, 1.01)))
    p.slab([(-0.026, -0.024), (0.026, -0.024), (0.026, 0.024), (-0.026, 0.024)], (0, yb - 0.002, 1.012),
           (1, 0, 0), (0, 0, 1), (0, -1, 0), 0.008, w, "TRIM")
    p.slab([(-0.014, -0.012), (0.014, -0.012), (0.014, 0.012), (-0.014, 0.012)], (0, yb - 0.01, 1.012),
           (1, 0, 0), (0, 0, 1), (0, -1, 0), 0.003, w, "LEATHER")
    for x in (1, -1):      # Tasche + Messerscheide-Halter
        yy = B.torso_front(0.13 * x, 1.0, 0.05)
        wp = B.w_torso(Vector((0.13 * x, 0, 0.96)))
        p.box((0.13 * x, yy + 0.012, 0.955), (0.07, 0.04, 0.08), wp, "LEATHER", Matrix.Rotation(math.radians(-18 * x), 3, 'Z'))
    p.done()


def arm_armor(rig, B):
    for side, sd in (("L", "Left"), ("R", "Right")):
        p = Part(rig, f"SHOULDER_{side}__pauldron_01")
        ch = B.arm[sd]
        # Kuppel + zwei Folgen, gerundet über die Schulter (180° = außen), Enden nicht hochgebogen
        arc_band(p, ch, B.A, -0.04, 0.16, lambda s, j: 0.046 if j == 1 else 0.04, 95, 265, 0.01, "METAL", steps=6, rings=3)
        arc_band(p, ch, B.A, 0.12, 0.27, 0.04, 105, 255, 0.009, "METAL", steps=6, rings=2)
        arc_band(p, ch, B.A, 0.23, 0.38, 0.034, 110, 250, 0.008, "METAL", steps=6, rings=2)
        arc_band(p, ch, B.A, 0.02, 0.07, 0.058, 120, 240, 0.006, "METAL_DARK", steps=5, rings=2)   # Zierkante
        p.done({"kd_tier": 3})
    p = Part(rig, "ARMS__vambrace_01")
    for sd in ("Left", "Right"):
        ch = B.arm[sd]
        loft(p, ch, grow(B.A, [1.16, 1.4, 1.65, 1.9], 0.016), "METAL")
        loft(p, ch, grow(B.A, [1.12, 1.18], 0.022), "METAL_DARK", cap0=False, cap1=False)
        arc_band(p, ch, B.A, 0.86, 1.12, lambda s, j: 0.03 if j == 1 else 0.022, 200, 340, 0.009, "METAL",
                 steps=4, rings=3)                                                               # Ellbogenkachel
        loft(p, ch, grow(B.A, [0.45, 0.6, 0.85], 0.014), "METAL")                                # Oberarmröhre
    p.done({"kd_tier": 3})
    p = Part(rig, "HANDS__gauntlets_01")
    for sd in ("Left", "Right"): hand(p, B, sd, 0.007, "METAL", cuff=0.01, plate=True)
    p.done({"kd_tier": 3})
    p = Part(rig, "HANDS__gloves_01")
    for sd in ("Left", "Right"): hand(p, B, sd, 0.006, "LEATHER", cuff=0.01)
    p.done()


def helm(rig, B):
    """Offener Helm der Wache: runde Kalotte mit Grat, ausgestellter Rand, gebogene Wangenklappen, Nackenschutz."""
    hz = B.hz
    wf = {"Head": 1.0}
    p = Part(rig, "HEADGEAR__helm_open_01")
    # Kalotte: 12 Ecken und runder Verlauf → rund wie im Konzeptbild, aber noch Low-Poly
    prof = ((0.175, 1.0), (0.2, 1.0), (0.228, 0.96), (0.252, 0.86), (0.272, 0.7), (0.287, 0.48), (0.295, 0.2))
    secs = []
    for dz, k in prof:
        rx, ry, dx, dy = sample(B.H, B.hs(min(dz, 0.19)))
        secs.append((B.hs(dz), (rx + 0.024) * k, (ry + 0.024) * k, dx, dy))
    loft(p, B.head, secs, "METAL", B.w_head, cap0=False, cap1=True, n=12, rot=math.pi / 12)
    # ausgestellter Rand (nach unten weiter werdend) + Nietenband
    rx, ry, dx, dy = sample(B.H, B.hs(0.19))
    loft(p, B.head, [(B.hs(0.158), rx + 0.044, ry + 0.044, 0, dy), (B.hs(0.168), rx + 0.042, ry + 0.042, 0, dy),
                     (B.hs(0.182), rx + 0.03, ry + 0.03, 0, dy)], "METAL_DARK", B.w_head, cap0=True, cap1=False,
         n=12, rot=math.pi / 12)
    # Mittelgrat von vorn nach hinten
    for dz, y0, y1 in ((0.262, -0.09, 0.09),):
        p.box((0, 0, hz + 0.296), (0.016, 0.15, 0.014), wf, "METAL")
    # Wangenklappen: gebogene Platten an den Seiten (0° = links, 90° = vorne)
    for sgn, (a0, a1) in ((1, (-35, 40)), (-1, (140, 215))):
        arc_band(p, B.head, B.H, B.hs(0.05), B.hs(0.17), lambda s_, j: 0.03 if j < 2 else 0.034,
                 a0, a1, 0.008, "METAL", wfn=B.w_head, steps=4, rings=3)
    # Nackenschutz: gebogen, hinten (270°)
    arc_band(p, B.head, B.H, B.hs(0.06), B.hs(0.17), lambda s_, j: 0.04 if j == 0 else 0.032, 215, 325, 0.008, "METAL",
             wfn=B.w_head, steps=5, rings=3)
    # kleines Nasal
    yf, _ = B.head_front(0.17, 0.03)
    p.box((0, yf - 0.002, hz + 0.155), (0.02, 0.01, 0.05), wf, "METAL")
    p.done({"kd_tier": 2})


def build(rig):
    B = Body(rig)
    body_parts(rig, B)
    face_parts(rig, B)
    hair_parts(rig, B)
    beard_parts(rig, B)
    torso_items(rig, B)
    tabard(rig, B)
    legs_items(rig, B)
    feet_items(rig, B)
    belt(rig, B)
    arm_armor(rig, B)
    helm(rig, B)
    return B


LEG_SCALE = 0.93            # Beine kürzer als realistisch → gedrungene Proportionen wie im Konzeptbild


def squash_legs(rig, f):
    """Alles unterhalb der Hüfte in der Höhe stauchen, darüber absenken – Teile UND Knochen gleich,
    damit Gewichte und Ruhepose zusammenpassen. Sohle bleibt bei z = 0."""
    H = rig.data.bones["Hips"].head_local.z
    m = lambda z: z * f if z < H else z - H * (1 - f)
    for o in rig.children:
        if o.type == 'MESH':
            for v in o.data.vertices: v.co.z = m(v.co.z)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    for b in rig.data.edit_bones:
        b.head.z = m(b.head.z); b.tail.z = m(b.tail.z)
    bpy.ops.object.mode_set(mode='OBJECT')


def main():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    rig = D.build_rig("KD_Human", HUMAN)
    build(rig)
    squash_legs(rig, LEG_SCALE)
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--with-monsters" in a:
        for nm, s, fn in (("KD_Skeleton", D.SKEL, D.skeleton), ("KD_Goblin", D.GOB, D.goblin)):
            fn(D.build_rig(nm, s))
    if "--save" in a:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(a[a.index("--save") + 1]))
    print("KD_Human gebaut:", sorted(o.name for o in bpy.data.objects if o.parent == rig))


if __name__ == "__main__":
    main()
