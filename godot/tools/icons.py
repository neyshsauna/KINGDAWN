import cairosvg, io, re, glob, os
from PIL import Image, ImageFilter, ImageChops
GI='/tmp/dl/gi'
OUT='/home/claude/kingdawn/godot/assets/ui/icons/'
def find(n):
    r=[x for x in glob.glob(f'{GI}/*/{n}.svg') if '/badges/' not in x]
    if not r: raise SystemExit('missing '+n)
    return r[0]
# Farbpaare (oben, unten) – gemalte Wirkung
C={'wood':((205,150,95),(120,72,38)),'stone':((200,198,190),(110,108,104)),'green':((190,225,120),(80,130,45)),'red':((240,110,95),(150,35,40)),
 'meat':((235,140,125),(160,60,55)),'cooked':((220,150,80),(130,70,30)),'blue':((150,200,245),(50,100,170)),'hide':((210,170,120),(130,90,55)),
 'ore':((215,140,95),(120,70,50)),'coal':((110,110,120),(40,40,46)),'gold':((255,225,120),(190,130,30)),'iron':((215,220,230),(120,125,140)),
 'purple':((190,150,230),(90,50,140)),'white':((250,248,240),(190,185,175)),'orange':((255,180,90),(200,100,30)),'wheat':((245,215,120),(190,140,50)),
 'bread':((235,185,110),(160,100,45)),'metal':((230,232,238),(130,135,150)),'leather':((200,140,85),(120,75,40)),'cloth':((230,215,190),(160,140,110)),
 'brown':((180,130,90),(100,65,40)),'amber':((255,205,110),(200,120,30)),'bone':((245,238,220),(180,170,150)),'steel':((200,215,230),(90,105,125))}
M={'wood':('log','wood'),'stone':('stone-pile','stone'),'fiber':('high-grass','green'),'berry':('berries-bowl','red'),'mush':('mushroom','red'),
 'meat':('meat','meat'),'cmeat':('steak','cooked'),'fish':('tropical-fish','blue'),'cfish':('fish-smoking','cooked'),'hide':('animal-hide','hide'),
 'ore':('ore','ore'),'coal':('coal-wagon','coal'),'gold':('gold-nuggets','gold'),'ibar':('metal-bar','iron'),'gbar':('gold-bar','gold'),'obs':('crystal-cluster','purple'),
 'wool':('wool','white'),'potato':('potato','brown'),'bpot':('potato','cooked'),'carrot':('carrot','orange'),'wheat':('wheat','wheat'),'flour':('flour','white'),
 'bread':('bread','bread'),'egg':('nest-eggs','white'),'milk':('milk-carton','white'),'arw':('arrow-cluster','wood'),'ration':('meat','cooked'),
 'soup':('bubbling-bowl','orange'),'roast':('roast-chicken','cooked'),'omelet':('fried-eggs','wheat'),'cake':('cake-slice','bread'),'pumpkin':('pumpkin','orange'),
 'honey':('honey-jar','amber'),'met':('beer-stein','amber'),'bone':('crossed-bones','bone'),'hand':('hand','bone'),'axe':('stone-axe','stone'),
 'pick':('war-pick','stone'),'ham':('hammer-drop','wood'),'knife':('bowie-knife','metal'),'rod':('fishing-pole','wood'),'coin':('coins','gold'),
 'patr':('bullets','gold'),'pulver':('powder','coal'),'cloth':('rolled-cloth','cloth'),'leather':('leather-armor','leather'),'arm':('leather-armor','leather'),
 'arm2':('breastplate','metal'),'shield':('round-shield','wood'),'shield2':('shield','metal'),'hat':('cork-hat','wheat'),'coat':('cloak','brown'),
 'bnd':('bandage-roll','white'),'wsk':('water-flask','blue'),'wsk2':('water-flask','metal'),'spear':('stone-spear','wood'),'sword2':('broadsword','purple'),
 'gsword':('two-handed-sword','metal'),'whammer':('warhammer','metal'),'xbow':('crossbow','wood'),'saddle':('saddle','leather'),'seed_w':('seedling','green'),
 'boat':('sailboat','wood'),'plank':('planks','wood'),'brick':('brick-pile','red'),'steel':('metal-bar','steel'),'spice':('hot-spices','red'),
 'glass':('glass-ball','blue'),'musket':('musket','wood'),'rifle':('musket','steel'),'repeat':('musket','coal'),'a_huhn':('chicken','white'),
 'a_schaf':('sheep','white'),'a_kuh':('cow','white'),'a_pferd':('horse-head','brown'),'spade':('spade','wood'),'wsword':('broadsword','wood'),
 'club':('wood-club','wood'),'torch':('torch','orange'),'bow':('pocket-bow','wood'),'sword':('broadsword','metal'),
 # UI-Symbole
 '_hp':('heart-plus','red'),'_hun':('meat','orange'),'_thr':('water-drop','blue'),'_sta':('lightning-helix','gold'),'_coin':('coins','gold'),
 '_inv':('backpack','leather'),'_craft':('anvil','metal'),'_build':('hammer-nails','wood'),'_settle':('castle','stone'),'_research':('open-book','cloth'),
 '_realm':('crown','gold'),'_sun':('sun','gold'),'_moon':('moon','blue'),'_goal':('scroll-unfurled','cloth'),'_story':('book-cover','leather'),
 '_map':('treasure-map','cloth'),'_era0':('stone-axe','stone'),'_era1':('wheat','wheat'),'_era2':('anvil-impact','iron'),'_era3':('castle','stone'),'_era4':('sailboat','wood'),'_era5':('factory','coal'),'_era6':('light-bulb','gold'),'_era7':('radio-tower','steel'),'_check':('check-mark','green'),'_lock':('padlock','stone'),'_person':('person','cloth'),'_jump':('jump-across','white'),'_run':('sprint','white'),'_cam':('photo-camera','white'),'_rotate':('cycle','white'),'_cancel':('cancel','red'),'_gfx':('spanner','white'),'_demolish':('hammer-break','white'),'_use':('hand','white'),'_block':('round-shield','wood'),'_menu':('gears','metal'),'_swords':('crossed-swords','metal'),'_trophy':('trophy-cup','gold'),'_close':('cross-mark','white'),'_skull':('death-skull','white'),'_crown':('crown','gold'),'_chest':('open-treasure-chest','wood'),'_scroll':('scroll-unfurled','cloth'),'_anchor':('anchor','metal'),'_scales':('scales','gold'),'_quiz':('light-bulb','gold'),'_bag':('swap-bag','cloth'),'_music':('musical-notes','white'),'scar':('steam-locomotive','steel'),'_throne':('throne-king','gold'),'garb':('cloak','cloth')}
M.update({'star':('crystal-shine','blue'),'tmap':('treasure-map','cloth'),'a_pute':('chicken','hide'),'sword3':('broadsword','blue'),
 '_meteor':('meteor-impact','orange'),'_dig':('dig-hole','brown'),'_wreck':('ship-wreck','wood'),'_target':('archery-target','red'),'_museum':('amphora','gold'),'_bloodmoon':('moon','red'),'_xmark':('treasure-map','gold'),
 'r_faustkeil':('stone-axe','stone'),'r_mammut':('mammoth','bone'),'r_pfeil':('arrowhead','stone'),'r_ammonit':('ammonite','stone'),'r_gefaess':('painted-pottery','red'),
 'r_beil':('battle-axe','orange'),'r_scheibe':('sun','gold'),'r_bernstein':('primitive-necklace','amber'),'r_amphore':('amphora','red'),'r_rune':('rune-stone','stone'),
 'r_siegel':('wax-seal','red'),'r_meteorit':('meteor-impact','coal')})
S=128
def render(name,cols):
    svg=open(find(name)).read()
    svg=svg.replace('<path d="M0 0h512v512H0z"/>','')
    png=cairosvg.svg2png(bytestring=svg.encode(),output_width=S-16,output_height=S-16)
    g=Image.open(io.BytesIO(png)).convert('RGBA')
    mask=Image.new('L',(S,S),0); mask.paste(g.split()[3],(8,8))
    # Verlauf
    top,bot=cols
    grad=Image.new('RGB',(S,S))
    px=grad.load()
    for y in range(S):
        t=y/(S-1)
        c=tuple(int(top[i]*(1-t)+bot[i]*t) for i in range(3))
        for x in range(S): px[x,y]=c
    # Glanz oben
    hl=Image.new('L',(S,S),0)
    for y in range(S//2):
        for x in range(S): hl.putpixel((x,y),int(40*(1-y/(S/2))))
    out=Image.new('RGBA',(S,S),(0,0,0,0))
    outline=mask.filter(ImageFilter.MaxFilter(7))
    shadow=outline.filter(ImageFilter.GaussianBlur(4))
    sh=Image.new('RGBA',(S,S),(0,0,0,0)); sh.putalpha(shadow.point(lambda v:int(v*0.55)))
    out.alpha_composite(sh,(2,4))
    ol=Image.new('RGBA',(S,S),(28,18,10,255)); ol.putalpha(outline)
    out.alpha_composite(ol)
    fill=grad.convert('RGBA'); fill=Image.composite(Image.new('RGBA',(S,S),(255,255,255,255)),fill,ImageChops.invert(hl)) if False else fill
    fill.putalpha(mask)
    out.alpha_composite(fill)
    return out
import sys
ONLY=sys.argv[1:] 
for k,(n,c) in M.items():
    if ONLY and k not in ONLY: continue
    render(n,C[c]).save(OUT+k+'.png')
print(len(M))
