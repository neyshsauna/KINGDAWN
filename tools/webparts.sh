#!/bin/bash
# Web-Export in 30-MB-Teile zerlegen (Claude-Seiten erlauben max. 32 MiB pro Datei, 256 MiB pro Seite).
# Aufruf: webparts.sh <mobil-export-ordner> <pc-export-ordner> <ziel>
set -e
M=$1; D=$2; O=$3
rm -rf $O && mkdir -p $O && cd $O
cp $M/index.js $M/index.audio.worklet.js $M/index.audio.position.worklet.js $M/index.png $M/index.icon.png $M/index.apple-touch-icon.png .
split -b 31457280 -d -a 2 $M/index.pck pck_; split -b 31457280 -d -a 2 $D/index.pck dpck_; split -b 31457280 -d -a 2 $M/index.wasm wasm_
for f in pck_?? dpck_?? wasm_??; do mv $f $f.wasm; done
mkdir -p ld && cp /home/claude/kingdawn/godot/assets/ui/loading/krone.png ld/ && for f in strand kampf dorf jagd heer nacht blutmond; do convert /home/claude/kingdawn/godot/assets/ui/loading/$f.jpg -resize 1280x720 -quality 82 ld/$f.jpg; done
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
const st=new ReadableStream({async start(c){try{for(let j=0;j<n;j++){const r=await of(p+String(j).padStart(2,"0")+".wasm");if(!r.ok)throw new Error(k+" Teil "+j+": "+r.status);const rd=r.body.getReader();for(;;){const x=await rd.read();if(x.done)break;c.enqueue(x.value);}}c.close();}catch(e){c.error(e);}}});
return Promise.resolve(new Response(st,{status:200,headers:{"Content-Type":t,"Content-Length":String(sz)}}));}}
return of(u,i);};}
</script>
'''%(pre,n,sz,nw,ws)
tag='<script src="index.js"></script>'
assert tag in h
film=open('/home/claude/kingdawn/tools/webfilm.html').read()
h=h.replace('<body>','<body>\n'+film,1); assert 'kdf' in h
open('index_ipad.html','w').write(h.replace(tag,shim("pck_",np_,ps)+tag,1))
open('index_pc.html','w').write(h.replace(tag,shim("dpck_",nd,ds)+tag,1))
PY
ls
