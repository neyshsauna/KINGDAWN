# App-Symbol 1024×1024: Krone (game-icons.net, CC BY 3.0) in Gold über Morgenrot, dunkler Lederrahmen
import io, math, cairosvg
from PIL import Image, ImageDraw, ImageFilter, ImageChops
S=1024
bg=Image.new('RGB',(S,S)); px=bg.load()
for y in range(S):
    for x in range(S):
        dx,dy=(x-S/2)/S,(y-S*0.62)/S
        d=math.hypot(dx*1.1,dy)
        t=max(0.0,1-d*1.9)
        c0=(26,16,12); c1=(150,62,28); c2=(250,190,110)
        r=[c0[i]+(c1[i]-c0[i])*min(1,t*1.4) for i in range(3)]
        if t>0.55: r=[r[i]+(c2[i]-r[i])*((t-0.55)/0.45)**1.6 for i in range(3)]
        px[x,y]=tuple(int(v) for v in r)
# Krone
svg=open('/tmp/dl/gi/lorc/crown.svg').read().replace('<path d="M0 0h512v512H0z"/>','')
png=cairosvg.svg2png(bytestring=svg.encode(),output_width=700,output_height=700)
g=Image.open(io.BytesIO(png)).convert('RGBA'); m=Image.new('L',(S,S),0); m.paste(g.split()[3],(162,150))
grad=Image.new('RGB',(S,S)); gp=grad.load()
for y in range(S):
    t=min(1,max(0,(y-150)/700))
    a=(255,236,170); b=(176,110,40)
    for x in range(S): gp[x,y]=tuple(int(a[i]*(1-t)+b[i]*t) for i in range(3))
out=bg.convert('RGBA')
glow=m.filter(ImageFilter.MaxFilter(31)).filter(ImageFilter.GaussianBlur(28))
gl=Image.new('RGBA',(S,S),(255,200,120,0)); gl.putalpha(glow.point(lambda v:int(v*0.45))); out.alpha_composite(gl)
sh=m.filter(ImageFilter.GaussianBlur(14)); s2=Image.new('RGBA',(S,S),(0,0,0,0)); s2.putalpha(sh.point(lambda v:int(v*0.6))); out.alpha_composite(s2,(0,14))
ol=m.filter(ImageFilter.MaxFilter(13)); o2=Image.new('RGBA',(S,S),(40,22,10,255)); o2.putalpha(ol); out.alpha_composite(o2)
f=grad.convert('RGBA'); f.putalpha(m); out.alpha_composite(f)
# innerer Glanz oben
hl=Image.new('L',(S,S),0); ImageDraw.Draw(hl).ellipse((150,60,870,520),fill=70); hl=ImageChops.multiply(hl.filter(ImageFilter.GaussianBlur(40)),m)
w=Image.new('RGBA',(S,S),(255,255,240,0)); w.putalpha(hl); out.alpha_composite(w)
# Rahmen (Vignette + feine Goldlinie)
v=Image.new('L',(S,S),0); ImageDraw.Draw(v).rectangle((0,0,S,S),fill=255); ImageDraw.Draw(v).rounded_rectangle((40,40,S-40,S-40),180,fill=0)
v=v.filter(ImageFilter.GaussianBlur(50)); vv=Image.new('RGBA',(S,S),(10,6,4,0)); vv.putalpha(v.point(lambda x:int(x*0.8))); out.alpha_composite(vv)
ImageDraw.Draw(out).rounded_rectangle((56,56,S-56,S-56),160,outline=(214,170,96,150),width=6)
out.convert('RGB').save('/home/claude/kingdawn/godot/icon.png')
print('ok')
