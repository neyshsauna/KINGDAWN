# Web-Figuren (PKD) aus web.html exportieren: Meshes, Skelett (Bind-Pose), alle Clips als Welt-Posen je Frame, Texturen je Paket
import time, json, base64, sys
from playwright.sync_api import sync_playwright
three=open('/tmp/kdw/node_modules/three/build/three.min.js','rb').read()
JS = r"""async (name)=>{
 const D=PKD.m[name],G=pkPrep(D),CL=pkCLm(D,G),nb=27;
 const out={name, pk:D.pk, H:D.H, af:D.af, dh:D.dh??null, hip:G.hip, bones:D.bones.map(b=>[b[0],b[1]]), bindP:[], bindQ:[], parts:[], clips:{}};
 for(let i=0;i<nb;i++){out.bindP.push(G.WP[i].toArray()); const q=G.IQ[i].clone().invert(); out.bindQ.push(q.toArray())}
 for(const pt of G.parts){const a=pt.g.attributes; out.parts.push({n:pt.e.n,k:pt.e.k,pos:Array.from(a.position.array),nrm:Array.from(a.normal.array),uv:Array.from(a.uv.array),j:Array.from(a.skinIndex.array),w:Array.from(a.skinWeight.array)})}
 const WQ=[],WP=[];for(let i=0;i<nb;i++){WQ.push(new THREE.Quaternion());WP.push(new THREE.Vector3())}const tq=new THREE.Quaternion();
 const keys=Object.keys(PKD.c).filter(k=>k!='_m').concat(['bow']);
 for(const k of keys){const c=CL[k]; if(!c||!c.n) continue; const fr=[];
  for(let f=0;f<c.n;f++){const Q=c.q.subarray? c.q.subarray(f*nb*4,(f+1)*nb*4):c.q.slice(f*nb*4,(f+1)*nb*4); const Pv=[c.p[f*3],c.p[f*3+1],c.p[f*3+2]];
   for(let i=0;i<nb;i++){const p=D.bones[i][1]; if(PKMK[i]){tq.set(Q[i*4],Q[i*4+1],Q[i*4+2],Q[i*4+3]).normalize();WQ[i].copy(tq).multiply(G.WQ[i])} else WQ[i].copy(WQ[p]).multiply(G.LQ[i]);
    if(p<0)WP[i].set(G.WP[0].x+Pv[0]*G.hip,G.WP[0].y+Pv[1]*G.hip,G.WP[0].z+Pv[2]*G.hip); else WP[i].copy(G.LT[i]).applyQuaternion(WQ[p]).add(WP[p])}
   const row=[];for(let i=0;i<nb;i++){row.push(...WP[i].toArray().map(v=>+v.toFixed(5)),...WQ[i].toArray().map(v=>+v.toFixed(5)))} fr.push(row)}
  out.clips[k]={d:c.d,n:c.n,f:fr}}
 return JSON.stringify(out)}"""
TEX = r"""async (pk)=>{const t=pkTex(pk,{}); for(let i=0;i<100;i++){if(t.image&&t.image.width>4)break; await new Promise(r=>setTimeout(r,100))} return t.image.toDataURL('image/png')}"""
with sync_playwright() as p:
    b=p.chromium.launch(args=['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'])
    pg=b.new_page(viewport={'width':800,'height':600})
    def h(r):
        u=r.request.url
        if u.endswith('three.min.js'): r.fulfill(body=three, content_type='application/javascript')
        elif u.startswith('file:') or u.startswith('data:') or u.startswith('blob:'): r.continue_()
        else: r.abort()
    pg.route('**/*', h)
    pg.goto('file:///tmp/web.html#lang=de'); time.sleep(8)
    names=pg.evaluate("Object.keys(PKD.m)")
    packs=set()
    for n in names:
        s=pg.evaluate(JS, n); d=json.loads(s); packs.add(d['pk'])
        open(f'/tmp/kdw/pk/{n}.json','w').write(s); print(n, d['pk'], len(d['parts']), list(d['clips'].keys()), len(s)//1024,'KB')
    for pk in packs:
        u=pg.evaluate(TEX, pk); open(f'/tmp/kdw/pk/tex_{pk}.png','wb').write(base64.b64decode(u.split(',')[1])); print('tex',pk)
    b.close()
