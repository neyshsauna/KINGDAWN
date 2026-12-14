# Baut list.json für alle 100 Spiel-Icons und kopiert die nötigen Modelle nach m/.
import json, os, shutil, glob, re
R = '/home/claude/iconrender/'
Q = '/home/claude/icons_cand/'
SRC = {
    'rpg': glob.glob(Q + 'q_rpg/*/OBJ/')[0], 'food': glob.glob(Q + 'q_food/*/OBJ/')[0] if glob.glob(Q + 'q_food/*/OBJ/') else None,
    'weap': glob.glob(Q + 'q_weap/*/OBJ/')[0], 'surv': None,
}
def find_obj(name):
    hits = [p for p in glob.glob(Q + 'q_*/**/' + name + '.obj', recursive=True)]
    return hits[0] if hits else None
G = '/home/claude/kingdawn/godot/assets/'
def need(m):
    """m = 'obj:Name' (Quaternius-Pakete) oder 'g:ordner/Name' (Spielmodell, gltf)"""
    if m.startswith('proc'): return m
    kind, n = m.split(':', 1)
    if kind == 'obj':
        p = find_obj(n); assert p, n
        dst = R + 'm/' + n + '.obj'
        if not os.path.exists(dst):
            shutil.copy(p, dst); shutil.copy(p[:-4] + '.mtl', R + 'm/' + n + '.mtl')
        return 'm/' + n + '.obj'
    d, n = n.split('/')
    src = G + d + '/' + n
    ext = '.gltf' if os.path.exists(src + '.gltf') else '.glb'
    dst = R + 'm/' + n + ext
    if not os.path.exists(dst):
        shutil.copy(src + ext, dst)
        if ext == '.gltf':
            for uri in re.findall(r'"uri"\s*:\s*"([^"]+)"', open(src + ext).read()):
                if not os.path.exists(R + 'm/' + uri): shutil.copy(G + d + '/' + uri, R + 'm/' + uri)
    return 'm/' + n + ext

W = [0.62, 0.62, 0.66]  # Hilfsfarben
L = []
def add(out, m, **k):
    e = {'out': out, 'm': need(m)}; e.update(k)
    for a in e.get('add', []): a['m'] = need(a['m'])
    L.append(e)

TOOL = dict(yaw=0, pitch=0, roll=-40)
# Rohstoffe
add('wood', 'proc:logs', yaw=-35, pitch=25)
add('stone', 'g:nature/Rock_Medium_1', yaw=-20, pitch=15, ore=[0.5, 0.5, 0.5], om=0.0, thr=2.0, rock=[0.30, 0.30, 0.32])
add('fiber', 'proc:fiber', yaw=0, pitch=0, roll=-30)
add('berry', 'proc:berry', yaw=-20, pitch=30)
add('mush', 'obj:Mushroom', yaw=-20, pitch=15)
add('meat', 'obj:Steak', yaw=-20, pitch=35)
add('cmeat', 'obj:Steak', yaw=-20, pitch=35, col={'*': [0.55, 0.30, 0.16, 0, 0.7]})
add('fish', 'obj:Fish', yaw=-25, pitch=65)
add('cfish', 'obj:Fish', yaw=-25, pitch=65, col={'*': [0.80, 0.52, 0.24, 0, 0.6]})
add('hide', 'proc2:hide', yaw=-30, pitch=20)
add('ore', 'g:nature/Rock_Medium_2', yaw=-25, pitch=15, ore=[0.78, 0.68, 0.60], om=0.8)
add('coal', 'g:nature/Rock_Medium_3', yaw=-25, pitch=15, ore=[0.12, 0.12, 0.13], om=0.6, rock=[0.07, 0.07, 0.08])
add('gold', 'g:nature/Rock_Medium_2', yaw=-25, pitch=15, ore=[1.0, 0.76, 0.28], om=0.9)
add('star', 'g:nature/Rock_Medium_1', yaw=-25, pitch=15, ore=[0.35, 0.62, 1.0], om=0.4, glow=0.7, thr=0.64, rock=[0.12, 0.12, 0.16])
add('ibar', 'obj:Gold_Ingots', yaw=-30, pitch=22, col={'*': [0.60, 0.62, 0.66, 0.9, 0.32]})
add('gbar', 'obj:Gold_Ingots', yaw=-30, pitch=22, col={'*': [1.0, 0.78, 0.32, 1.0, 0.25]})
add('steel', 'obj:Gold_Ingots', yaw=-30, pitch=22, col={'*': [0.42, 0.48, 0.58, 1.0, 0.2]})
add('obs', 'obj:Mineral', yaw=-20, pitch=18, col={'Grey': [0.12, 0.11, 0.11, 0, 0.9], 'Pink': [0.10, 0.06, 0.16, 0.6, 0.08]})
add('wool', 'proc:wool', yaw=-20, pitch=20)
add('cloth', 'proc2:cloth', yaw=-30, pitch=20)
add('leather', 'proc:leather', yaw=-30, pitch=30)
add('plank', 'proc:plank', yaw=-30, pitch=25)
add('brick', 'proc:brick', yaw=-30, pitch=25)
add('glass', 'obj:Bottle2', yaw=-20, pitch=10, col={'*': [0.55, 0.85, 0.80, 0.2, 0.05]})
add('spice', 'obj:Pouch', yaw=-25, pitch=15, col={'*': [0.80, 0.36, 0.18, 0, 0.8]})
add('pulver', 'g:props/Barrel', yaw=-25, pitch=15, col={'*': [0.20, 0.18, 0.17, 0, 0.8]})
add('patr', 'proc:patr', yaw=-25, pitch=20)
add('arw', 'proc:arrows', **TOOL)
add('bone', 'obj:Bone', yaw=0, pitch=0, roll=-35)
add('seed_w', 'obj:Pouch', yaw=-25, pitch=15, col={'*': [0.78, 0.68, 0.45, 0, 0.9]})
# Essen
add('potato', 'obj:Turnip', yaw=-20, pitch=10)
add('bpot', 'proc2:bpot', yaw=-20, pitch=40)
add('carrot', 'obj:Carrot', yaw=0, pitch=0, roll=-35)
add('wheat', 'proc:wheat', yaw=0, pitch=0, roll=-25)
add('flour', 'obj:Pouch', yaw=-25, pitch=15, col={'*': [0.93, 0.90, 0.84, 0, 0.9]})
add('bread', 'obj:Bread', yaw=-30, pitch=25)
add('egg', 'obj:Egg_Whole_White', yaw=-20, pitch=15)
add('milk', 'proc:milk', yaw=-20, pitch=55)
add('ration', 'obj:Bacon_Cooked', yaw=-20, pitch=55, add=[{'m': 'obj:Bacon_Cooked', 'pos': [0.05, 0.06, 0.12], 'ry': 18}, {'m': 'obj:Bacon_Cooked', 'pos': [-0.04, 0.12, -0.1], 'ry': -14}])
add('soup', 'obj:CookingPot2_Soup', yaw=-20, pitch=35)
add('roast', 'obj:ChickenLeg', yaw=-30, pitch=15)
add('omelet', 'obj:Egg_Fried', yaw=-20, pitch=50)
add('cake', 'proc:cake', yaw=-25, pitch=30)
add('pumpkin', 'obj:Pumpkin', yaw=-20, pitch=12)
add('honey', 'obj:Jar_Large', yaw=-20, pitch=10, col={'*': [0.95, 0.62, 0.12, 0.1, 0.25]})
add('met', 'g:props/Mug', yaw=-30, pitch=15)
add('food', 'obj:Apple', yaw=-30, pitch=15)
# Werkzeuge, Waffen
add('hand', 'obj:Glove', yaw=-20, pitch=10)
add('axe', 'obj:Axe_small', **TOOL)
add('pick', 'proc:pick', **TOOL)
add('ham', 'obj:Hammer_Small', **TOOL)
add('knife', 'obj:Knife', **TOOL)
add('rod', 'proc:rod', **TOOL)
add('spade', 'obj:Shovel', **TOOL)
add('torch', 'obj:WoodenTorch_Fire', **TOOL)
add('coin', 'proc2:coins', yaw=-25, pitch=30)
add('wsword', 'obj:Sword', **TOOL, col={'*': [0.62, 0.42, 0.24, 0, 0.8]})
add('sword', 'obj:Sword', **TOOL)
add('sword2', 'obj:Sword_2', **TOOL, col={'*': [0.14, 0.10, 0.18, 0.5, 0.15]})
add('sword3', 'obj:Sword_Big', **TOOL, col={'*': [0.45, 0.75, 1.0, 0.6, 0.2]})
add('gsword', 'obj:Claymore', **TOOL, col={'*': [0.70, 0.72, 0.76, 0.85, 0.3]})
add('spear', 'obj:Spear', **TOOL)
add('club', 'proc:club', **TOOL)
add('whammer', 'obj:Hammer_Double', **TOOL)
add('bow', 'obj:Bow_Wooden', yaw=0, pitch=0, roll=-45, bright=1.35)
add('xbow', 'proc3:xbow', yaw=15, pitch=-25, roll=35)
add('musket', 'proc3:musket', yaw=-15, pitch=12, roll=35)
add('rifle', 'proc3:rifle', yaw=-15, pitch=12, roll=35)
add('repeat', 'proc3:repeat', yaw=-15, pitch=12, roll=35)
# Ausrüstung
add('arm', 'obj:Armor_Metal', yaw=-25, pitch=8, col={'*': [0.55, 0.34, 0.18, 0, 0.65]})
add('arm2', 'obj:Armor_Metal', yaw=-25, pitch=8, col={'*': [0.42, 0.44, 0.48, 0.85, 0.38]})
add('shield', 'obj:Shield_Round', yaw=-20, pitch=0)
add('shield2', 'obj:Shield_Heater', yaw=-20, pitch=0)
add('hat', 'proc:hat', yaw=-20, pitch=25)
add('coat', 'proc2:coat', yaw=-25, pitch=8, c=[0.50, 0.44, 0.38])
add('garb', 'proc2:tunic', yaw=-25, pitch=8, c=[0.28, 0.42, 0.66])
add('bnd', 'obj:Bandages', yaw=-25, pitch=20)
add('wsk', 'proc:wsk', yaw=-25, pitch=10)
add('wsk2', 'proc:wsk', yaw=-25, pitch=10, big=1)
add('saddle', 'proc2:saddle', yaw=-55, pitch=22)
add('boat', 'proc:boat', yaw=-30, pitch=30)
add('tmap', 'obj:Parchment', yaw=-20, pitch=35)
add('scar', 'proc:car', yaw=-35, pitch=18)
# Tiere (lebend)
add('a_huhn', 'g:animals/Chicken', yaw=-55, pitch=10, hide=['Cylinder'])
add('a_pute', 'g:animals/Chicken', yaw=-55, pitch=10, hide=['Cylinder'], tint=[0.55, 0.42, 0.36], add=[{'m': 'proc2:turkey_tail', 'pos': [0, 6.5, -3.8], 's': 15.0, 'rx': -12}])
add('a_schaf', 'g:animals/Sheep', yaw=35, pitch=6)
add('a_kuh', 'g:animals/Cow', yaw=35, pitch=6)
add('a_pferd', 'g:animals/Horse', yaw=35, pitch=6)
# Fundstücke (Museum)
add('r_amphore', 'g:props/Vase_2', yaw=-20, pitch=8, col={'*': [0.72, 0.42, 0.26, 0, 0.85]})
add('r_gefaess', 'g:props/Pot_1', yaw=-20, pitch=15, col={'*': [0.55, 0.40, 0.28, 0, 0.9]})
add('r_beil', 'obj:Axe_small', **TOOL, col={'*': [0.45, 0.43, 0.42, 0, 0.9]})
add('r_bernstein', 'obj:Crystal1', yaw=-20, pitch=10, col={'*': [1.0, 0.62, 0.15, 0.1, 0.15]})
add('r_faustkeil', 'proc:flint', yaw=0, pitch=0, roll=-20)
add('r_meteorit', 'g:nature/Rock_Medium_3', yaw=-25, pitch=15, ore=[0.55, 0.55, 0.62], om=1.0, rock=[0.10, 0.09, 0.09])
add('r_pfeil', 'obj:Arrow', **TOOL, col={'*': [0.40, 0.36, 0.33, 0, 0.8]})
add('r_rune', 'proc:rune', yaw=-15, pitch=5)
add('r_scheibe', 'proc:disk', yaw=0, pitch=55)
add('r_siegel', 'proc2:seal', yaw=-15, pitch=50)
add('r_ammonit', 'proc:ammonit', yaw=0, pitch=15)
add('r_mammut', 'proc2:tusk', yaw=0, pitch=10, roll=0)
json.dump(L, open(R + 'list.json', 'w'), indent=0)
have = set(os.path.basename(p)[:-4] for p in glob.glob('/home/claude/kingdawn/godot/assets/ui/icons/*.png') if not os.path.basename(p).startswith('_'))
print(len(L), 'fehlt:', sorted(have - set(e['out'] for e in L)), 'zuviel:', sorted(set(e['out'] for e in L) - have))
