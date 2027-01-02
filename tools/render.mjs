// Красивый рендер моделей и карты: тени, отражения, свечение. Это не Roblox, а приближение к нему.
//   lune run tests/client_test out && node tools/render.mjs out <lineup|world|poses> [колонок] [имя=...]
import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { createRequire } from "node:module";
const { chromium } = createRequire(import.meta.url)("playwright");
const [out_, mode, cols = "6", filter = ""] = process.argv.slice(2);
const out = path.resolve(out_), root = process.cwd();
export const html = String.raw`<!doctype html><meta charset=utf8><style>
@font-face{font-family:Fredoka;src:url(/node_modules/@fontsource/fredoka-one/files/fredoka-one-latin-400-normal.woff2)}
@font-face{font-family:Luckiest;src:url(/node_modules/@fontsource/luckiest-guy/files/luckiest-guy-latin-400-normal.woff2)}
body{margin:0;overflow:hidden;background:#17182b}canvas,img{display:block}</style>
<script type=importmap>{"imports":{"three":"/node_modules/three/build/three.module.js","three/addons/":"/node_modules/three/examples/jsm/"}}</script><script type=module>
import * as T from "three";
import {EffectComposer} from "three/addons/postprocessing/EffectComposer.js";
import {RenderPass} from "three/addons/postprocessing/RenderPass.js";
import {UnrealBloomPass} from "three/addons/postprocessing/UnrealBloomPass.js";
import {OutputPass} from "three/addons/postprocessing/OutputPass.js";
import {RoomEnvironment} from "three/addons/environments/RoomEnvironment.js";
await document.fonts.load("20px Fredoka");await document.fonts.load("20px Luckiest");
const geo={box:new T.BoxGeometry(1,1,1),sphere:new T.SphereGeometry(.5,32,20),cyl:new T.CylinderGeometry(.5,.5,1,36).rotateZ(Math.PI/2)};
{const g=new T.BufferGeometry(),p=(x,y,z)=>[x*.5,y*.5,z*.5];const A=p(-1,-1,-1),B=p(1,-1,-1),C=p(1,-1,1),D=p(-1,-1,1),E=p(-1,1,1),F=p(1,1,1);
g.setAttribute("position",new T.Float32BufferAttribute([A,B,C,A,C,D,D,C,F,D,F,E,A,E,F,A,F,B,A,D,E,B,F,C].flat(),3));g.computeVertexNormals();geo.wedge=g}
const R=new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true});R.shadowMap.enabled=true;R.shadowMap.type=T.PCFSoftShadowMap;R.toneMapping=T.ACESFilmicToneMapping;R.toneMappingExposure=1.0;
const env=new T.PMREMGenerator(R).fromScene(new RoomEnvironment(),.04).texture;
// зерно материалов Roblox: трава, камень, дерево
const GRAIN={Grass:[1.6,.34],LeafyGrass:[1.4,.4],Pavement:[1.2,.14],Concrete:[.8,.12],Rock:[.35,.3],Slate:[.5,.28],WoodPlanks:[1,.2],Wood:[1,.2],Fabric:[5,.1],DiamondPlate:[2,.14],Pebble:[1.5,.2],CeramicTiles:[1,.08]};
const cache={};
function mat(p){const key=p.c+p.mat+p.t;if(cache[key])return cache[key];const o={color:p.c,transparent:p.t>0,opacity:1-p.t,side:T.DoubleSide,depthWrite:p.t<.3};let m;
 if(p.mat=="Neon"){m=new T.MeshBasicMaterial({...o,color:new T.Color(p.c).multiplyScalar(window.NB??1.15),toneMapped:true})}
 else if(p.mat=="Glass"||p.mat=="Ice")m=new T.MeshPhysicalMaterial({...o,roughness:.06,metalness:0,clearcoat:1,envMapIntensity:1.1});
 else if(p.mat=="Metal"||p.mat=="DiamondPlate")m=new T.MeshStandardMaterial({...o,metalness:.75,roughness:.3,envMapIntensity:1.3});
 else m=new T.MeshPhysicalMaterial({...o,roughness:GRAIN[p.mat]?.9:.42,clearcoat:GRAIN[p.mat]?0:.35,clearcoatRoughness:.4,envMapIntensity:.55});
 const G=GRAIN[p.mat];if(G)m.onBeforeCompile=s=>{s.vertexShader=s.vertexShader.replace("#include <common>","#include <common>\nvarying vec3 vW;").replace("#include <begin_vertex>","#include <begin_vertex>\nvW=(modelMatrix*vec4(position,1.)).xyz;");
  s.fragmentShader=s.fragmentShader.replace("#include <common>","#include <common>\nvarying vec3 vW;float h3(vec3 p){return fract(sin(dot(p,vec3(12.98,78.23,37.71)))*43758.54);}float n3(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z);}")
  .replace("#include <color_fragment>","#include <color_fragment>\nfloat fd=clamp(1.-length(vW-cameraPosition)/260.,0.,1.);float g=n3(vW*"+G[0].toFixed(2)+")*.5+n3(vW*"+(G[0]*3.1).toFixed(2)+")*.3+n3(vW*"+(G[0]*8).toFixed(2)+")*.2*fd+.1*(1.-fd);diffuseColor.rgb*=1.+(g-.5)*2.*"+G[1].toFixed(2)+";")};
 m.customProgramCacheKey=()=>p.mat+(G?"g":"");return cache[key]=m}
const M4=a=>new T.Matrix4().set(a[3],a[4],a[5],a[0],a[6],a[7],a[8],a[1],a[9],a[10],a[11],a[2],0,0,0,1);
function build(parts){const g=new T.Group();for(const p of parts){const m=new T.Mesh(geo[p.k],mat(p));let s=p.s;if(p.k=="cyl"){const d=Math.min(s[1],s[2]);s=[s[0],d,d]}
 m.matrixAutoUpdate=false;m.matrix.copy(M4(p.m).multiply(new T.Matrix4().makeScale(...s)));m.castShadow=p.mat!="Neon"&&p.t<.3;m.receiveShadow=p.mat!="Neon";g.add(m);
 for(const u of p.gui??[]){const c=document.createElement("canvas"),k=30;c.width=p.s[0]*k;c.height=p.s[1]*k;const x=c.getContext("2d");x.textBaseline="middle";x.lineJoin="round";
  for(const l of u.lines){let f=Math.min(l.h*c.height*.95,100*k/(u.pps??30));const w=l.w*c.width;x.font=f+"px Luckiest,'Noto Color Emoji'";const mw=x.measureText(l.t).width;if(mw>w){f*=w/mw;x.font=f+"px Luckiest,'Noto Color Emoji'"}
   x.textAlign=l.a.toLowerCase();const X=l.x*c.width+(l.a=="Center"?w/2:l.a=="Right"?w:0),Y=(l.y+l.h/2)*c.height+f*.06;x.lineWidth=f*.14;x.strokeStyle="#0c0c16";x.strokeText(l.t,X,Y);x.fillStyle=l.c;x.fillText(l.t,X,Y)}
  const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;t.anisotropy=8;const q=new T.Mesh(new T.PlaneGeometry(1,1),new T.MeshBasicMaterial({map:t,transparent:true}));const back=u.face=="Back";
  const Q=M4(p.m).multiply(new T.Matrix4().makeTranslation(0,0,(back?1:-1)*(p.s[2]/2+.05)));if(!back)Q.multiply(new T.Matrix4().makeRotationY(Math.PI));Q.multiply(new T.Matrix4().makeScale(p.s[0],p.s[1],1));q.matrixAutoUpdate=false;q.matrix.copy(Q);g.add(q)}}return g}
function sun(s,c,r,pos,size){const d=new T.DirectionalLight(c,r);d.position.set(...pos);d.castShadow=true;d.shadow.mapSize.set(4096,4096);Object.assign(d.shadow.camera,{left:-size,right:size,top:size,bottom:-size,near:1,far:size*5});d.shadow.bias=-.0004;d.shadow.normalBias=size>50?.3:.03;d.shadow.radius=4;s.add(d,d.target);return d}
let comp,cw,ch;function draw(s,c,w,h,bloom){if(cw!=w||ch!=h){R.setPixelRatio(1);R.setSize(w,h);const rt=new T.WebGLRenderTarget(w,h,{type:T.HalfFloatType,samples:4});comp=new EffectComposer(R,rt);cw=w;ch=h}comp.passes=[];comp.addPass(new RenderPass(s,c));comp.addPass(new UnrealBloomPass(new T.Vector2(w/2,h/2),bloom,.5,.95));comp.addPass(new OutputPass());comp.render()}
function studio(){const s=new T.Scene();s.background=new T.Color("#23254a");s.environment=env;s.environmentIntensity=.38;sun(s,"#fff1dc",2.3,[-8,16,-12],12);const k=new T.DirectionalLight("#8fa8ff",1.1);k.position.set(12,6,8);s.add(k);
 const f=new T.Mesh(new T.CircleGeometry(400,48).rotateX(-Math.PI/2),new T.MeshStandardMaterial({color:"#34376a",roughness:.55}));f.receiveShadow=true;s.add(f);s.fog=new T.Fog("#23254a",18,70);return s}
const S=studio();
window.shot=(parts,w,h,yaw=.5,fit)=>{const g=build(parts.filter(p=>p.t<.98));S.add(g);const b=fit?new T.Box3(new T.Vector3(...fit[0]),new T.Vector3(...fit[1])):new T.Box3();if(!fit)for(const m of g.children)b.union(new T.Box3().setFromBufferAttribute(m.geometry.attributes.position).applyMatrix4(m.matrix));
 const t=b.getCenter(new T.Vector3()),r=b.getSize(new T.Vector3());const D=Math.max(r.y*1.25,Math.hypot(r.x,r.z)*1.05)*1.95;const c=new T.PerspectiveCamera(32,w/h,.1,300);c.position.copy(t).add(new T.Vector3(-Math.sin(yaw),.26,-Math.cos(yaw)).normalize().multiplyScalar(D));c.lookAt(t);R.toneMappingExposure=1;draw(S,c,w,h,.16);S.remove(g);return R.domElement.toDataURL("image/jpeg",.93)};
window.grid=async(file,n,cell,filter)=>{let items=await(await fetch("/out/"+file+".json")).json();if(filter){const f=filter.split(",");items=items.filter(i=>f.includes(i.name))}document.body.innerHTML="";const d=document.createElement("div");d.style.cssText="display:grid;grid-template-columns:repeat("+n+",1fr);color:#fff;text-align:center;font:"+Math.round(cell/15)+"px Fredoka";document.body.append(d);
 for(const it of items){const e=document.createElement("div");e.style.position="relative";e.innerHTML="<img src='"+shot(it.parts,cell,cell)+"'><div style='position:absolute;bottom:"+cell*.03+"px;width:100%;text-shadow:0 2px 6px #000'>"+it.name+"</div>";d.append(e)}await new Promise(r=>setTimeout(r,400));return Math.ceil(items.length/n)*cell};
let W;window.world=async()=>{const j=await(await fetch("/out/world.json")).json();W=new T.Scene();W.background=new T.Color("#79bdf5");W.fog=new T.Fog("#b4d9ff",300,1100);W.environment=env;W.environmentIntensity=.42;W.add(new T.HemisphereLight("#cfe2ff","#6f7a8f",1.05));const d=sun(W,"#ffeccb",3.1,[-170,260,150],310);W.add(build(j.parts.filter(p=>p.t<.98)));return j.parts.length};
window.look=(e,t,w,h)=>{document.body.innerHTML="";document.body.append(R.domElement);const c=new T.PerspectiveCamera(58,w/h,.5,2000);c.position.set(...e);c.lookAt(...t);R.toneMappingExposure=.82;draw(W,c,w,h,.14)};
window.ready=true;</script>`;
export async function open(viewport) {
  const server = http.createServer((q, r) => {
    const u = decodeURIComponent(q.url.split("?")[0]);
    if (u === "/") return r.setHeader("content-type", "text/html"), r.end(html);
    const f = u.startsWith("/out/") ? path.join(out, u.slice(5)) : path.join(root, u);
    if (!fs.existsSync(f)) return r.writeHead(404), r.end();
    r.setHeader("content-type", f.endsWith("js") ? "text/javascript" : f.endsWith("json") ? "application/json" : "application/octet-stream");
    fs.createReadStream(f).pipe(r);
  }).listen(0);
  const browser = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader"] });
  const page = await browser.newPage({ viewport });
  page.on("pageerror", (e) => console.log("page error:", e.message));
  page.on("console", (m) => m.type() === "error" && !/404/.test(m.text()) && console.log(m.text()));
  await page.goto(`http://localhost:${server.address().port}/`);
  await page.waitForFunction("window.ready");
  return { page, close: async () => (await browser.close(), server.close()) };
}
export const CAMS = {
  hero: [[0, 62, 205], [0, 14, 10]], tower: [[70, 30, 95], [0, 88, -158]], base: [[-108, 34, 62], [-172, 4, 32]], inside: [[-150, 13, -32], [-196, 4, -32]],
  lab: [[-40, 26, -14], [-76, 8, -66]], eggs: [[50, 20, -24], [76, 8, -66]], steal: [[-40, 26, 88], [-86, 8, 58]],
  upgrades: [[36, 26, 66], [90, 9, 52]], vault: [[0, 10, -130], [0, 7, -172]], shop: [[0, 24, 146], [0, 8, 84]], plaza: [[34, 16, 58], [0, 11, 0]],
  start: [[0, 13, 191], [0, 7, 150]], start2: [[-6, 9, 172], [-27, 9, 152]], start3: [[6, 9, 172], [30, 9, 153]],
  winter: [[-72, 15, 158], [-76, 7, 193]], portal: [[66, 13, 160], [76, 8, 192]], moon: [[34, 3026, 5068], [-6, 3004, 4980]], moon2: [[16, 3007, 5012], [-8, 3005, 4980]],
  defense: [[-190, 15, -32], [-168, 1, -32]],
  boss: [[-24, 14, 206], [0, 9, 246]],
  hq: [[-40, 26, -60], [0, 34, -150]], event: [[0, 34, 176], [0, 4, 230]],
};
if (import.meta.url === `file://${path.resolve(process.argv[1])}`) {
  const n = +cols;
  if (mode === "world") {
    const { page, close } = await open({ width: 1600, height: 900 });
    console.log("parts:", await page.evaluate("world()"));
    for (const [name, [e, t]] of Object.entries(CAMS)) {
      if (filter && !filter.split(",").includes(name)) continue;
      await page.evaluate(([e, t]) => look(e, t, 1600, 900), [e, t]);
      await page.screenshot({ path: `${out}/r_${name}.png` });
    }
    await close();
  } else {
    const cell = Math.round(1800 / n);
    const { page, close } = await open({ width: cell * n, height: 900 });
    const h = await page.evaluate(([f, n, c, k]) => grid(f, n, c, k), [mode, n, cell, filter]);
    await page.setViewportSize({ width: cell * n, height: Math.ceil(h) });
    await page.waitForTimeout(300);
    await page.screenshot({ path: `${out}/r_${mode}.png` });
    await close();
  }
}
