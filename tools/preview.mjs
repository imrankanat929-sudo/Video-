// Предпросмотр без Roblox: рисует сцену и интерфейс, выгруженные tests/client_test.
//   lune run tests/client_test out
//   npm i --no-save three @fontsource/fredoka-one @fontsource/luckiest-guy playwright
//   node tools/preview.mjs out
// Это приближение: свет, материалы и шрифтовые отступы в Roblox немного другие.
import { createRequire } from "node:module";
import http from "node:http";
import fs from "node:fs";
import path from "node:path";
const require = createRequire(import.meta.url);
const { chromium } = require("playwright");
const out = path.resolve(process.argv[2] ?? "out");
const root = process.cwd();
const page_ = String.raw`<!doctype html><meta charset=utf8><style>
@font-face{font-family:Fredoka;src:url(/node_modules/@fontsource/fredoka-one/files/fredoka-one-latin-400-normal.woff2)}
@font-face{font-family:Luckiest;src:url(/node_modules/@fontsource/luckiest-guy/files/luckiest-guy-latin-400-normal.woff2)}
body{margin:0;overflow:hidden;background:#8cf;font-family:Fredoka,"Noto Color Emoji"} canvas,img{display:block}
</style><script type=importmap>{"imports":{"three":"/node_modules/three/build/three.module.js"}}</script><body><script type=module>
import * as T from "three";
await document.fonts.load("20px Fredoka"); await document.fonts.load("20px Luckiest");
const geo={box:new T.BoxGeometry(1,1,1),sphere:new T.SphereGeometry(.5,24,16),cyl:new T.CylinderGeometry(.5,.5,1,32).rotateZ(Math.PI/2)};
{const g=new T.BufferGeometry(),p=(x,y,z)=>[x*.5,y*.5,z*.5];const A=p(-1,-1,-1),B=p(1,-1,-1),C=p(1,-1,1),D=p(-1,-1,1),E=p(-1,1,1),F=p(1,1,1);
g.setAttribute("position",new T.Float32BufferAttribute([A,B,C,A,C,D, D,C,F,D,F,E, A,E,F,A,F,B, A,D,E, B,F,C].flat(),3));g.computeVertexNormals();geo.wedge=g}
function mat(p){const o={color:p.c,transparent:p.t>0,opacity:1-p.t,side:T.DoubleSide,depthWrite:p.t<.3};
 if(p.mat=="Neon"){const c=new T.Color(p.c).lerp(new T.Color("#fff"),.18);return new T.MeshBasicMaterial({...o,color:c})}
 if(p.mat=="Metal")return new T.MeshStandardMaterial({...o,metalness:.35,roughness:.4}); return new T.MeshLambertMaterial(o)}
function build(parts,shadow){const g=new T.Group();for(const p of parts){const m=new T.Mesh(geo[p.k],mat(p));const a=p.m;const M=new T.Matrix4().set(a[3],a[4],a[5],a[0],a[6],a[7],a[8],a[1],a[9],a[10],a[11],a[2],0,0,0,1);
 let s=p.s;if(p.k=="cyl"){const d=Math.min(s[1],s[2]);s=[s[0],d,d]}M.multiply(new T.Matrix4().makeScale(...s));m.matrixAutoUpdate=false;m.matrix.copy(M);if(shadow&&p.mat!="Neon"&&p.t<.3){m.castShadow=true}m.receiveShadow=!!shadow;g.add(m);
 for(const u of p.gui??[]){const c=document.createElement("canvas"),k=24;c.width=p.s[0]*k;c.height=p.s[1]*k;const x=c.getContext("2d");x.textBaseline="middle";x.lineJoin="round";
  for(const l of u.lines){let f=l.h*c.height*.95;const w=l.w*c.width;x.font=f+"px Luckiest,'Noto Color Emoji'";const mw=x.measureText(l.t).width;if(mw>w){f*=w/mw;x.font=f+"px Luckiest,'Noto Color Emoji'"}
   x.textAlign=l.a.toLowerCase();const X=l.x*c.width+(l.a=="Center"?w/2:l.a=="Right"?w:0),Y=(l.y+l.h/2)*c.height+f*.06;x.lineWidth=f*.14;x.strokeStyle="#0c0c16";x.strokeText(l.t,X,Y);x.fillStyle=l.c;x.fillText(l.t,X,Y)}
  const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;const q=new T.Mesh(new T.PlaneGeometry(1,1),new T.MeshBasicMaterial({map:t,transparent:true}));const back=u.face=="Back";
  const Q=new T.Matrix4().set(a[3],a[4],a[5],a[0],a[6],a[7],a[8],a[1],a[9],a[10],a[11],a[2],0,0,0,1).multiply(new T.Matrix4().makeTranslation(0,0,(back?1:-1)*(p.s[2]/2+.05)));if(!back)Q.multiply(new T.Matrix4().makeRotationY(Math.PI));Q.multiply(new T.Matrix4().makeScale(p.s[0],p.s[1],1));q.matrixAutoUpdate=false;q.matrix.copy(Q);g.add(q)}}
 return g}
const R=new T.WebGLRenderer({antialias:true,alpha:true,preserveDrawingBuffer:true});R.shadowMap.enabled=true;R.shadowMap.type=T.PCFSoftShadowMap;
function lights(s,sh){s.add(new T.HemisphereLight("#dfe8ff","#8890b0",2.1));const d=new T.DirectionalLight("#fff4e0",2.3);d.position.set(-160,260,160);if(sh){d.castShadow=true;d.shadow.mapSize.set(4096,4096);Object.assign(d.shadow.camera,{left:-300,right:300,top:300,bottom:-300,far:900});d.shadow.bias=-.0008;d.shadow.normalBias=.4}s.add(d)}
window.world=async(cams,w,h)=>{const j=await(await fetch("/out/world.json")).json();const s=new T.Scene();s.background=new T.Color("#7cc4ff");s.fog=new T.Fog("#a8d4ff",260,900);lights(s,1);s.add(build(j.parts,1));window._w={s};return j.parts.length};
window.look=(e,t,w,h)=>{document.body.innerHTML="";R.setPixelRatio(1);R.setSize(w,h);document.body.append(R.domElement);const c=new T.PerspectiveCamera(60,w/h,.5,2000);c.position.set(...e);c.lookAt(...t);R.render(_w.s,c)};
window.lineup=async(w,file="lineup",n=10)=>{const items=await(await fetch("/out/"+file+".json")).json();const cell=w/n,rows=Math.ceil(items.length/n);document.body.innerHTML="";const d=document.createElement("div");d.style.cssText="display:grid;grid-template-columns:repeat("+n+",1fr);background:#26284a;color:#fff;text-align:center;font-size:14px";document.body.append(d);
 for(const it of items){const url=vp(it.parts,cell,cell);const e=document.createElement("div");e.innerHTML="<img src='"+url+"'><div style='margin:-8px 0 8px'>"+it.name+"</div>";d.append(e)}return rows*(cell+12)};
function vp(parts,w,h,cam,fov,dark){R.setPixelRatio(1);R.setSize(w,h);const s=new T.Scene();lights(s);const g=build(parts);if(dark)g.traverse(o=>{if(o.material)o.material=new T.MeshBasicMaterial({color:"#000"})});s.add(g);let c;
 if(cam){c=new T.PerspectiveCamera(fov,w/h,.1,500);c.matrixAutoUpdate=false;const a=cam;c.matrix.set(a[3],a[4],a[5],a[0],a[6],a[7],a[8],a[1],a[9],a[10],a[11],a[2],0,0,0,1);c.matrixWorldNeedsUpdate=true}
 else{const b=new T.Box3();for(const m of g.children)b.union(new T.Box3().setFromBufferAttribute(m.geometry.attributes.position).applyMatrix4(m.matrix));const z=b.getSize(new T.Vector3()).length(),t=b.getCenter(new T.Vector3());c=new T.PerspectiveCamera(30,1,.1,500);c.position.copy(t).add(new T.Vector3(-.55,.3,-1).normalize().multiplyScalar(z*1.9));c.lookAt(t)}
 R.setClearColor(0,0);R.render(s,c);return R.domElement.toDataURL()}
const M=document.createElement("canvas").getContext("2d");
function fit(t,w,h,max,wrap){let f=Math.min(max,h);for(;f>5;f-=.5){M.font=f+"px Fredoka,'Noto Color Emoji'";const L=t.split("\n");let n=0,W=0;for(const l of L){const m=M.measureText(l).width;if(wrap&&m>w){n+=Math.ceil(m/w*1.08)}else{n++;W=Math.max(W,m)}}if(W<=w&&n*f*1.12<=h+2)break}return f}
function draw(n,P,acc,el){if(!Array.isArray(n.ch))n.ch=[];if(!n.size)return;const by=c=>n.ch.find(x=>x.cls==c);const own=by("UIScale")?.scale??1;let w=n.forced?n.forced.w:(P.w*n.size[0]+n.size[1]*acc)*own,h=n.forced?n.forced.h:(P.h*n.size[2]+n.size[3]*acc)*own;if(w<=0||h<=0&&n.ch.length==0)return;
 let x=n.forced?n.forced.x:P.w*n.pos[0]+n.pos[1]*acc-n.anchor[0]*w,y=n.forced?n.forced.y:P.h*n.pos[2]+n.pos[3]*acc-n.anchor[1]*h;const A=acc*own,d=document.createElement("div");
 let css="position:absolute;box-sizing:border-box;left:"+x+"px;top:"+y+"px;width:"+w+"px;height:"+h+"px;z-index:"+n.z+";isolation:isolate;";if(n.rot)css+="transform:rotate("+n.rot+"deg);";
 if(n.bgt<1)css+="background-color:"+n.bg+Math.round((1-n.bgt)*255).toString(16).padStart(2,"0")+";";const r=by("UICorner");if(r)css+="border-radius:"+Math.min(r.r*A,h/2)+"px;";
 const st=n.ch.filter(c=>c.cls=="UIStroke");for(const s of st)if(s.border||n.text===undefined)css+="box-shadow:0 0 0 "+s.t+"px "+s.color+";";if(n.clip)css+="overflow:hidden;";d.style.cssText=css;
 if(n.text){const max=(by("UITextSizeConstraint")?.max??100)*1,f=fit(n.text,w,h,max,n.wrap);const s=st.find(c=>!c.border);const t=document.createElement("div");t.textContent=n.text;
  t.style.cssText="position:absolute;inset:0;display:flex;align-items:center;white-space:"+(n.wrap?"pre-wrap":"pre")+";text-align:"+n.xa.toLowerCase()+";justify-content:"+({Left:"flex-start",Right:"flex-end"}[n.xa]??"center")+";font-size:"+f+"px;line-height:1.1;color:"+n.color+";"+(s?"-webkit-text-stroke:"+s.t*2+"px "+s.color+";paint-order:stroke fill;":"");d.append(t)}
 if(n.vp){const i=new Image(w,h);i.src=vp(n.vp.parts,w,h,n.vp.cam,n.vp.fov,n.vp.dark);d.append(i)}
 const pad=by("UIPadding")??{l:0,tp:0},kids=n.ch.filter(c=>c.size).sort((a,b)=>a.order-b.order),G=by("UIGridLayout"),L=by("UIListLayout"),I={w:w-(pad.l?(pad.l+12)*A:0),h};
 if(G){const cw=G.cell[1]*A+G.cell[0]*I.w,ch=G.cell[3]*A,p=G.pad[1]*A,k=Math.max(1,Math.floor((I.w+p)/(cw+p)+.001));kids.forEach((c,i)=>{const s=c.ch.find(q=>q.cls=="UIScale")?.scale??1;c.forced={x:pad.l*A+(i%k)*(cw+p),y:pad.tp*A+Math.floor(i/k)*(ch+p),w:cw*s,h:ch*s}})}
 if(L){const H=L.dir=="Horizontal";const sz=c=>[(I.w*c.size[0]+c.size[1]*A),(h*c.size[2]+c.size[3]*A)];let tot=kids.reduce((q,c)=>q+sz(c)[H?0:1]+L.padding*A,-L.padding*A),o=H&&L.ha=="Center"?(w-tot)/2:0;for(const c of kids){const[a,b]=sz(c);c.forced=H?{x:o,y:0,w:a,h:b}:{x:L.ha=="Center"?(w-a)/2:0,y:o,w:a,h:b};o+=(H?a:b)+L.padding*A}}
 for(const c of kids)draw(c,{w,h},A,d);el.append(d)}
window.ui=async(name,w,h,bg)=>{const j=await(await fetch("/out/ui_"+name+".json")).json();document.body.innerHTML="";const s=document.createElement("div");s.style.cssText="position:relative;width:"+w+"px;height:"+h+"px;overflow:hidden;background:#7cc4ff "+(bg?"url("+bg+") center/cover":"");document.body.append(s);const L=document.createElement("div");L.style.cssText="position:absolute;left:0;top:0;width:100%;height:100%";s.append(L);for(const c of j.ch)draw(c,{w,h},1,L);await new Promise(r=>setTimeout(r,window.FAST??150))};
window.ready=true;</script>`;
const server = http.createServer((q, r) => {
  const u = decodeURIComponent(q.url.split("?")[0]);
  if (u === "/") return r.setHeader("content-type", "text/html"), r.end(page_);
  const f = u.startsWith("/out/") ? path.join(out, u.slice(5)) : path.join(root, u);
  if (!fs.existsSync(f)) return r.writeHead(404), r.end();
  r.setHeader("content-type", f.endsWith("js") ? "text/javascript" : f.endsWith("json") ? "application/json" : "application/octet-stream");
  fs.createReadStream(f).pipe(r);
}).listen(0);
const browser = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader"] });
const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
page.on("pageerror", (e) => console.log("page error:", e.message));
page.on("console", (m) => m.type() === "error" && console.log(m.text()));
await page.goto(`http://localhost:${server.address().port}/`);
await page.waitForFunction("window.ready");
const only = process.argv[3];
const size = process.argv[4] === "phone" ? { width: 844, height: 354 } : { width: 1280, height: 720 };
if (!only || only === "world") {
  console.log("parts:", await page.evaluate("world()"));
  const cams = {
    hero: [[0, 62, 205], [0, 14, 10]], base: [[-108, 34, 62], [-172, 4, 32]], inside: [[-150, 13, -32], [-196, 4, -32]],
    lab: [[-40, 26, -14], [-76, 8, -66]], eggs: [[44, 24, -14], [76, 8, -66]], steal: [[-40, 26, 88], [-86, 8, 58]],
    upgrades: [[36, 26, 66], [90, 9, 52]], vault: [[0, 10, -130], [0, 7, -172]], shop: [[0, 24, 146], [0, 8, 84]], top: [[0, 330, 120], [0, 0, 0]],
  };
  for (const [name, [e, t]] of Object.entries(cams)) {
    await page.evaluate(([e, t]) => look(e, t, 1280, 720), [e, t]);
    await page.screenshot({ path: `${out}/world_${name}.png` });
  }
}
if (!only || only === "lineup") {
  const h = await page.evaluate("lineup(1280)");
  await page.setViewportSize({ width: 1280, height: Math.ceil(h) + 60 });
  await page.waitForTimeout(500);
  await page.screenshot({ path: `${out}/lineup.png` });
  await page.setViewportSize({ width: 1280, height: 720 });
}
if (!only || only === "poses") {
  const h = await page.evaluate('lineup(1200,"poses",6)');
  await page.setViewportSize({ width: 1200, height: Math.ceil(h) + 60 });
  await page.waitForTimeout(500);
  await page.screenshot({ path: `${out}/poses.png` });
}
if (!only || only === "ui") {
  await page.setViewportSize(size);
  for (const f of fs.readdirSync(out).filter((f) => /^ui_.*json$/.test(f))) {
    const name = f.slice(3, -5);
    await page.evaluate(([n, w, h]) => ui(n, w, h, "/out/world_hero.png"), [name, size.width, size.height]);
    await page.screenshot({ path: `${out}/ui_${name}.png` });
  }
}
if (only === "scene") {
  // кадры сцены яйца: preview.mjs <папка> scene <фон.png> <номер потока> <потоков>
  const [bg, k, n] = [process.argv[4], +process.argv[5], +process.argv[6]];
  await page.setViewportSize({ width: 1280, height: 720 });
  await page.evaluate("window.FAST=20");
  const files = fs.readdirSync(out).filter((f) => /^ui_\d+\.json$/.test(f)).sort();
  for (let i = k; i < files.length; i += n) {
    await page.evaluate(([f, bg]) => ui(f, 1280, 720, bg), [files[i].slice(3, -5), "/out/" + bg]);
    await page.screenshot({ path: `${out}/f_${files[i].slice(3, -5)}.jpg`, quality: 93, type: "jpeg" });
  }
}
await browser.close();
server.close();
