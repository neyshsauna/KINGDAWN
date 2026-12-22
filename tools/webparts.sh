#!/bin/bash
# Web-Export in 30-MB-Teile zerlegen (Claude-Seiten erlauben max. 32 MiB pro Datei, 256 MiB pro Seite).
# Aufruf: webparts.sh <mobil-export-ordner> <pc-export-ordner> <ziel>
set -e
M=$1; D=$2; O=$3
rm -rf $O && mkdir -p $O && cd $O
cp $M/index.js $M/index.audio.worklet.js $M/index.audio.position.worklet.js $M/index.png $M/index.icon.png $M/index.apple-touch-icon.png .
split -b 31457280 -d -a 2 $M/index.pck pck_; split -b 31457280 -d -a 2 $D/index.pck dpck_; split -b 31457280 -d -a 2 $M/index.wasm wasm_
for f in pck_?? dpck_?? wasm_??; do mv $f $f.wasm; done
mkdir -p ld && cp /home/claude/kingdawn/godot/assets/ui/loading/krone.png ld/ && for f in anfang kampf dorf jagd heer nacht blutmond; do convert /home/claude/kingdawn/godot/assets/ui/loading/$f.jpg -resize 1280x720 -quality 82 ld/$f.jpg; done
python3 - "$M/index.html" $(ls pck_*|wc -l) $(stat -c%s $M/index.pck) $(ls dpck_*|wc -l) $(stat -c%s $D/index.pck) $(ls wasm_*|wc -l) $(stat -c%s $M/index.wasm) <<'PY'
import sys
src,np_,ps,nd,ds,nw,ws=sys.argv[1],*map(int,sys.argv[2:])
h=open(src).read()
def shim(pre,n,sz):
    return '''<script>
/* Dateien sind in Teile (je 30 MB) zerlegt; hier werden sie beim Laden wieder zusammengesetzt. */
{const P={"index.pck":["%s",%d,%d,"application/octet-stream"],"index.wasm":["wasm_",%d,%d,"application/wasm"]};
const of=window.fetch.bind(window);
window.fetch=function(u,i){const s=String((u&&u.url)||u).split("?")[0];
for(const k in P){if(s.endsWith(k)){const [p,n,sz,t]=P[k];
/* Wächter: kommen 20 s keine Daten (Handy-Netz hängt), Teil neu laden und schon Empfangenes überspringen – bis zu 5 Versuche */
const part=async(c,u,k,j)=>{let got=0;for(let a=0;a<5;a++){const ac=new AbortController();let tm;const kick=()=>{clearTimeout(tm);tm=setTimeout(()=>ac.abort(),20000);};
try{kick();const r=await of(u,{signal:ac.signal,cache:a?"reload":"default"});if(!r.ok)throw new Error(k+" Teil "+j+": "+r.status);const rd=r.body.getReader();let skip=got;
for(;;){const x=await rd.read();kick();if(x.done)break;let v=x.value;if(skip>0){if(v.length<=skip){skip-=v.length;continue;}v=v.subarray(skip);skip=0;}got+=v.length;c.enqueue(v);}clearTimeout(tm);return;}
catch(e){clearTimeout(tm);if(a==4)throw e;await new Promise(z=>setTimeout(z,1500));}}};
const st=new ReadableStream({async start(c){try{for(let j=0;j<n;j++){await part(c,p+String(j).padStart(2,"0")+".wasm",k,j);}c.close();}catch(e){c.error(e);}}});
return Promise.resolve(new Response(st,{status:200,headers:{"Content-Type":t,"Content-Length":String(sz)}}));}}
return of(u,i);};}
</script>
'''%(pre,n,sz,nw,ws)
tag='<script src="index.js"></script>'
assert tag in h
film=open('/home/claude/kingdawn/tools/webfilm.html').read()
h=h.replace('<body>','<body>\n'+film,1); assert 'kdf' in h
h=h.replace('<body>','<body>\n'+open('/home/claude/kingdawn/tools/webcloud.html').read(),1); assert 'kdCloud' in h
# iOS (Safari/Claude-App): senkrechtes Wischen scrollte/zog die Seite statt den Stick zu bewegen → Seite festnageln, Gesten selbst abfangen
ios='''<style>html,body{position:fixed;inset:0;width:100%;height:100%;overflow:hidden;overscroll-behavior:none;touch-action:none;-webkit-user-select:none;user-select:none;-webkit-touch-callout:none}canvas{touch-action:none}</style>
<script>for(const t of ["touchmove","gesturestart","gesturechange"])document.addEventListener(t,e=>{if(e.cancelable)e.preventDefault();},{passive:false});</script>
'''
h=h.replace('</head>',ios+'</head>',1); assert 'gesturestart' in h
# Handy: höchstens 2× Pixeldichte rechnen (3×-Display = 2,25× so viele Pixel, auf 15 cm kaum sichtbar)
h=h.replace('</head>','<script>(()=>{const r=window.devicePixelRatio||1;if(r>2)try{Object.defineProperty(window,"devicePixelRatio",{get:()=>2,configurable:true})}catch(e){}})();</script>\n</head>',1)
open('index_ipad.html','w').write(h.replace(tag,shim("pck_",np_,ps)+tag,1))
open('index_pc.html','w').write(h.replace(tag,shim("dpck_",nd,ds)+tag,1))
PY
ls
