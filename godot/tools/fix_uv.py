# Kanten mit Texturfläche 0 reparieren (sonst Tangente = Normale → weiße/schwarze Striche im Licht).
# Aufruf: python3 tools/fix_uv.py assets/village/Door_1_Flat.gltf …   Ändert nur die UVs der betroffenen Ecken (< 1 % der Textur).
import json, sys, os
import numpy as np
N = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}; T = {5126: '<f4', 5123: '<u2', 5125: '<u4'}
for f in sys.argv[1:]:
    j = json.load(open(f)); bp = os.path.join(os.path.dirname(f), j['buffers'][0]['uri']); b = bytearray(open(bp, 'rb').read()); n = 0
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; k = N[a['type']]
        assert v.get('byteStride', 0) in (0, k * np.dtype(T[a['componentType']]).itemsize)
        return np.frombuffer(b, T[a['componentType']], a['count'] * k, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)
    for m in j['meshes']:
        for p in m['primitives']:
            at = p['attributes']
            if 'TEXCOORD_0' not in at or 'normalTexture' not in j['materials'][p.get('material', 0)]: continue
            P, U, I = acc(at['POSITION']), acc(at['TEXCOORD_0']), acc(p['indices']).reshape(-1, 3)
            e1, e2 = P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]; u1, u2 = U[I[:, 1]] - U[I[:, 0]], U[I[:, 2]] - U[I[:, 0]]
            cr = np.cross(e1, e2); bad = (np.abs(u1[:, 0] * u2[:, 1] - u1[:, 1] * u2[:, 0]) < 1e-7) & (np.linalg.norm(cr, axis=1) > 1e-9)
            done = set()
            for t in np.where(bad)[0]:
                nn = cr[t] / np.linalg.norm(cr[t]); a = np.cross(nn, [0, 1, 0] if abs(nn[1]) < 0.9 else [1, 0, 0]); a /= np.linalg.norm(a); c = np.cross(nn, a)
                for v in I[t]:
                    if v not in done: U[v] += np.array([P[v] @ a, P[v] @ c], 'f4') * 0.01; done.add(v)
            n += len(done)
    if n:
        open(bp, 'wb').write(b)
        t = open(f).read()   # Godot erkennt nur Änderungen an der .gltf → Markierung erzwingt den Neuimport
        if 'uvfix' not in t: open(f, 'w').write(t.replace('"asset"', '"extras":{"uvfix":1},\n\t"asset"', 1))
    print(f, 'Ecken geändert:', n)
