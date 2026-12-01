from PIL import Image, ImageDraw, ImageFilter, ImageFont
import random, math
O='/home/claude/kingdawn/godot/assets/ui/'
random.seed(3)
def grad(w,h,top,bot,a=255):
    im=Image.new('RGBA',(w,h)); px=im.load()
    for y in range(h):
        t=y/max(1,h-1)
        c=tuple(int(top[i]*(1-t)+bot[i]*t) for i in range(3))
        for x in range(w): px[x,y]=c+(a,)
    return im
def noise(im,amt=6):
    px=im.load(); w,h=im.size
    for y in range(h):
        for x in range(w):
            r,g,b,a=px[x,y]; n=random.randint(-amt,amt)
            px[x,y]=(max(0,min(255,r+n)),max(0,min(255,g+n)),max(0,min(255,b+n)),a)
    return im
def rr(draw,box,r,**k): draw.rounded_rectangle(box,r,**k)
GOLD=(201,164,96); GOLD2=(232,200,130); DARK=(14,10,7)
# Haupt-Panel 128x128, 9-slice Rand 28
def panel(name,top=(40,30,22),bot=(22,16,12),alpha=242,border=GOLD):
    S=128; im=Image.new('RGBA',(S,S),(0,0,0,0))
    body=noise(grad(S,S,top,bot,alpha),5)
    m=Image.new('L',(S,S),0); rr(ImageDraw.Draw(m),(2,2,S-3,S-3),10,fill=255)
    im.paste(body,(0,0),m)
    d=ImageDraw.Draw(im)
    rr(d,(2,2,S-3,S-3),10,outline=DARK+(255,),width=2)
    rr(d,(7,7,S-8,S-8),7,outline=border+(200,),width=2)
    rr(d,(10,10,S-11,S-11),5,outline=border+(60,),width=1)
    for cx,cy in [(7,7),(S-8,7),(7,S-8),(S-8,S-8)]:
        d.polygon([(cx,cy-5),(cx+5,cy),(cx,cy+5),(cx-5,cy)],fill=GOLD2+(255,),outline=DARK+(255,))
    im.save(O+name+'.png')
panel('panel',alpha=252); panel('panel_light',(62,47,33),(40,30,21),252)
# Karte (flacher, ohne Ornament)
def card(name,top,bot,border,alpha=235):
    S=64; im=Image.new('RGBA',(S,S),(0,0,0,0))
    body=noise(grad(S,S,top,bot,alpha),4)
    m=Image.new('L',(S,S),0); rr(ImageDraw.Draw(m),(1,1,S-2,S-2),8,fill=255); im.paste(body,(0,0),m)
    d=ImageDraw.Draw(im); rr(d,(1,1,S-2,S-2),8,outline=border,width=1)
    d.line([(9,2),(S-10,2)],fill=(255,240,210,40))
    im.save(O+name+'.png')
card('card',(46,35,26),(33,25,18),(120,95,60,200))
card('card_hover',(60,46,33),(42,32,23),(201,164,96,255))
# Knöpfe 96x48, Rand 16
def button(name,top,bot,border,txt_hl=40,alpha=255):
    W,H=96,48; im=Image.new('RGBA',(W,H),(0,0,0,0))
    sh=Image.new('RGBA',(W,H),(0,0,0,0)); rr(ImageDraw.Draw(sh),(2,4,W-3,H-1),9,fill=(0,0,0,120)); sh=sh.filter(ImageFilter.GaussianBlur(2)); im.alpha_composite(sh)
    body=noise(grad(W,H-4,top,bot,alpha),4)
    m=Image.new('L',(W,H-4),0); rr(ImageDraw.Draw(m),(1,1,W-2,H-6),9,fill=255)
    im.paste(body,(0,0),m)
    d=ImageDraw.Draw(im)
    rr(d,(1,1,W-2,H-6),9,outline=border,width=2)
    d.line([(12,4),(W-13,4)],fill=(255,240,200,txt_hl))
    im.save(O+name+'.png')
button('btn',(78,58,38),(46,33,22),(150,118,70,255))
button('btn_hover',(104,79,50),(62,45,29),(226,190,120,255),70)
button('btn_pressed',(40,29,19),(64,47,31),(201,164,96,255),10)
button('btn_disabled',(52,46,40),(38,34,30),(80,72,62,255),10,200)
button('btn_primary',(168,120,52),(112,74,28),(244,214,140,255),90)
button('btn_primary_hover',(196,146,66),(132,90,36),(255,232,170,255),110)
# Reiter
def tab(name,top,bot,border,line):
    W,H=96,48; im=Image.new('RGBA',(W,H),(0,0,0,0))
    body=noise(grad(W,H,top,bot,235),4)
    m=Image.new('L',(W,H),0); rr(ImageDraw.Draw(m),(1,1,W-2,H+8),8,fill=255); im.paste(body,(0,0),m)
    d=ImageDraw.Draw(im); rr(d,(1,1,W-2,H+8),8,outline=border,width=1)
    if line: d.rectangle((10,H-4,W-11,H-1),fill=GOLD2+(255,))
    im.save(O+name+'.png')
tab('tab',(36,27,20),(28,21,15),(90,70,45,255),False)
tab('tab_active',(70,53,36),(48,36,25),(201,164,96,255),True)
tab('tab_hover',(52,40,29),(36,27,20),(150,118,70,255),False)
# Inventarplatz 72x72
def slot(name,border,glow):
    S=72; im=Image.new('RGBA',(S,S),(0,0,0,0)); d=ImageDraw.Draw(im)
    if glow:
        g=Image.new('RGBA',(S,S),(0,0,0,0)); rr(ImageDraw.Draw(g),(2,2,S-3,S-3),10,outline=(255,210,120,200),width=5); g=g.filter(ImageFilter.GaussianBlur(3)); im.alpha_composite(g)
    body=grad(S-8,S-8,(14,11,8),(30,23,17),225)
    m=Image.new('L',(S-8,S-8),0); rr(ImageDraw.Draw(m),(0,0,S-9,S-9),8,fill=255); im.paste(body,(4,4),m)
    inner=Image.new('RGBA',(S,S),(0,0,0,0)); rr(ImageDraw.Draw(inner),(6,6,S-7,S-7),6,outline=(0,0,0,150),width=3); inner=inner.filter(ImageFilter.GaussianBlur(2)); im.alpha_composite(inner)
    d=ImageDraw.Draw(im); rr(d,(4,4,S-5,S-5),8,outline=border,width=2)
    im.save(O+name+'.png')
slot('slot',(105,84,58,255),False); slot('slot_sel',(240,205,130,255),True); slot('slot_hover',(170,136,86,255),False)
# Leisten
def bar(name,top,bot):
    W,H=64,16; im=noise(grad(W,H,top,bot,255),3); d=ImageDraw.Draw(im)
    d.line([(0,2),(W,2)],fill=(255,255,255,70)); d.line([(0,1),(W,1)],fill=(255,255,255,40))
    im.save(O+name+'.png')
bar('bar_hp',(236,96,80),(150,30,28)); bar('bar_hun',(240,170,80),(170,95,30)); bar('bar_thr',(110,180,245),(40,95,170)); bar('bar_sta',(245,215,100),(180,140,40))
bar('bar_boss',(220,60,45),(110,15,12)); bar('bar_gold',(240,205,120),(170,125,50))
def barbg():
    W,H=64,20; im=Image.new('RGBA',(W,H),(0,0,0,0)); d=ImageDraw.Draw(im)
    rr(d,(0,0,W-1,H-1),6,fill=(10,7,5,215),outline=(120,96,62,255),width=1)
    im.save(O+'bar_bg.png')
barbg()
# Regler, Häkchen
def knob():
    S=28; im=Image.new('RGBA',(S,S),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.polygon([(14,2),(26,14),(14,26),(2,14)],fill=GOLD2+(255,),outline=DARK+(255,))
    d.polygon([(14,7),(21,14),(14,21),(7,14)],fill=(150,110,50,255))
    im.save(O+'knob.png')
knob()
def check(name,on):
    S=30; im=Image.new('RGBA',(S,S),(0,0,0,0)); d=ImageDraw.Draw(im)
    rr(d,(2,2,S-3,S-3),6,fill=(14,10,7,230),outline=GOLD+(255,),width=2)
    if on: d.line([(8,15),(13,21),(23,9)],fill=GOLD2+(255,),width=4)
    im.save(O+name+'.png')
check('check_on',True); check('check_off',False)
def track():
    W,H=32,10; im=Image.new('RGBA',(W,H),(0,0,0,0)); rr(ImageDraw.Draw(im),(0,0,W-1,H-1),4,fill=(10,7,5,220),outline=(110,88,58,255),width=1); im.save(O+'track.png')
track()
# Tasten-Kappe
def keycap():
    S=40; im=Image.new('RGBA',(S,S),(0,0,0,0)); d=ImageDraw.Draw(im)
    rr(d,(2,4,S-3,S-1),8,fill=(0,0,0,140))
    body=grad(S-4,S-6,(250,238,212),(200,180,145),255); m=Image.new('L',(S-4,S-6),0); rr(ImageDraw.Draw(m),(0,0,S-5,S-7),7,fill=255); im.paste(body,(2,0),m)
    rr(d,(2,0,S-3,S-7),7,outline=(90,70,45,255),width=2)
    im.save(O+'keycap.png')
keycap()
# Pille (Hinweis/Toast)
def pill(name,alpha):
    W,H=64,40; im=Image.new('RGBA',(W,H),(0,0,0,0)); d=ImageDraw.Draw(im)
    rr(d,(0,0,W-1,H-1),14,fill=(14,10,7,alpha),outline=(201,164,96,150),width=1)
    im.save(O+name+'.png')
pill('pill',190); pill('toast',225)
# Trenner
def divider():
    W,H=256,12; im=Image.new('RGBA',(W,H),(0,0,0,0)); d=ImageDraw.Draw(im)
    for x in range(W):
        a=int(220*math.sin(math.pi*x/W)**1.5); d.point((x,6),fill=GOLD+(a,)); d.point((x,5),fill=GOLD+(a//3,))
    d.polygon([(W//2,1),(W//2+5,6),(W//2,11),(W//2-5,6)],fill=GOLD2+(255,))
    im.save(O+'divider.png')
divider()
# Vignette
def vignette():
    S=256; im=Image.new('RGBA',(S,S)); px=im.load()
    for y in range(S):
        for x in range(S):
            dx=(x-S/2)/(S/2); dy=(y-S/2)/(S/2); r=math.sqrt(dx*dx+dy*dy)
            a=int(255*min(1,max(0,(r-0.55)/0.8))**1.6)
            px[x,y]=(8,5,3,a)
    im.save(O+'vignette.png')
vignette()
# Seitenleiste Titelmenü (Verlauf links dunkel → rechts transparent)
def side():
    W,H=512,8; im=Image.new('RGBA',(W,H)); px=im.load()
    for x in range(W):
        a=int(225*(1-(x/W))**0.85)
        for y in range(H): px[x,y]=(12,8,6,a)
    im.save(O+'side.png')
side()
def banner():
    import math
    W,H=1024,160; im=Image.new('RGBA',(W,H)); px=im.load()
    for x in range(W):
        fx=math.sin(math.pi*x/(W-1))**0.7
        for y in range(H):
            fy=1-abs(y-H/2)/(H/2)*0.25
            a=int(215*fx*fy); px[x,y]=(14,9,6,a)
            if y in (10,11,H-12,H-11): px[x,y]=(214,170,96,int(255*fx**1.4))
    im.save(O+'banner.png')
banner()
# Logo
def logo():
    f=ImageFont.truetype('/home/claude/kingdawn/godot/assets/ui/fonts/Cinzel.ttf',150)
    try: f.set_variation_by_axes([800])
    except Exception as e: print(e)
    W,H=1100,330; txt='KINGDAWN'
    m=Image.new('L',(W,H),0); d=ImageDraw.Draw(m)
    tw=d.textlength(txt,font=f); d.text(((W-tw)/2,120),txt,font=f,fill=255)
    g=grad(W,H,(255,236,170),(176,110,40),255)
    # Glanzband
    out=Image.new('RGBA',(W,H),(0,0,0,0))
    sh=m.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(10)); s=Image.new('RGBA',(W,H),(0,0,0,0)); s.putalpha(sh.point(lambda v:int(v*0.8))); out.alpha_composite(s,(0,8))
    ol=m.filter(ImageFilter.MaxFilter(7)); o=Image.new('RGBA',(W,H),(40,22,8,255)); o.putalpha(ol); out.alpha_composite(o)
    g.putalpha(m); out.alpha_composite(g)
    crown=Image.open('/home/claude/kingdawn/godot/assets/ui/icons/_realm.png').resize((120,120))
    out.alpha_composite(crown,((W-120)//2,0))
    out.save(O+'logo.png')
logo()
print('ok')
