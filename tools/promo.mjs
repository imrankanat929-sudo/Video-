// Иконка и обложки для страницы игры из настоящих моделей: node tools/promo.mjs out/six  ->  docs/promo
import fs from "node:fs";
import path from "node:path";
import { html } from "./render.mjs";
import http from "node:http";
import { createRequire } from "node:module";
const { chromium } = createRequire(import.meta.url)("playwright");
const out = path.resolve(process.argv[2]), root = process.cwd();
const page_ = html.replace("window.ready=true;", "Object.assign(window,{T,build,sun,env,M4});window.ready=true;");
const server = http.createServer((q, r) => {
  const u = decodeURIComponent(q.url.split("?")[0]);
  if (u === "/") return r.setHeader("content-type", "text/html"), r.end(page_);
  const f = u.startsWith("/out/") ? path.join(out, u.slice(5)) : path.join(root, u);
  if (!fs.existsSync(f)) return r.writeHead(404), r.end();
  r.setHeader("content-type", f.endsWith("js") ? "text/javascript" : "application/octet-stream");
  fs.createReadStream(f).pipe(r);
}).listen(0);
const browser = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader"] });
const page = await browser.newPage({ viewport: { width: 1920, height: 1080 } });
page.on("pageerror", (e) => console.log("page error:", e.message));
await page.goto(`http://localhost:${server.address().port}/`);
await page.waitForFunction("window.ready");
await page.evaluate(async () => {
  const list = await (await fetch("/out/lineup.json")).json();
  const V = (...a) => new T.Vector3(...a);
  window.creature = (name, x, y, z, yaw, size = 1, roll = 0) => {
    const g = build(list.find((i) => i.name === name).parts.filter((p) => p.t < 0.98));
    const o = new T.Group(); o.add(g); o.position.set(x, y, z); o.rotation.set(0, yaw, roll); o.scale.setScalar(size); return o;
  };
  // Вор: блочный человечек в маске и полосатой кофте, бежит, руки вверх. Лицом к -Z, как и все модели игры
  window.thief = () => {
    const g = new T.Group();
    const skin = "#ffcf8f", dark = "#23243c", white = "#f6f6ff";
    const m = (c, r = 0.45) => new T.MeshPhysicalMaterial({ color: c, roughness: r, clearcoat: 0.4 });
    const add = (to, geo, c, x, y, z) => { const o = new T.Mesh(geo, typeof c === "string" ? m(c) : c); o.position.set(x, y, z); o.castShadow = o.receiveShadow = true; to.add(o); return o; };
    const box = (w, h, d) => new T.BoxGeometry(w, h, d), ball = (r) => new T.SphereGeometry(r, 32, 24);
    const body = new T.Group(); body.position.y = 2; g.add(body);
    for (let i = 0; i < 5; i++) add(body, box(2.02, 0.42, 1.1), i % 2 ? white : dark, 0, 0.2 + i * 0.42, 0);
    const head = new T.Group(); head.position.set(0, 3.05, 0); body.add(head);
    add(head, new T.CylinderGeometry(0.86, 0.86, 1.6, 40), skin, 0, 0, 0);
    add(head, new T.CylinderGeometry(0.9, 0.9, 0.62, 40), dark, 0, 0.16, 0);
    const cap = add(head, new T.SphereGeometry(0.95, 40, 20, 0, 7, 0, Math.PI / 2), "#e23b52", 0, 0.62, 0); cap.scale.y = 0.85;
    add(head, new T.CylinderGeometry(1, 1, 0.34, 40), "#b9253c", 0, 0.62, 0);
    add(head, ball(0.27), white, 0, 1.5, 0);
    for (const s of [-1, 1]) {
      const e = add(head, ball(0.29), white, s * 0.37, 0.16, -0.74); e.scale.z = 0.5;
      const p = add(head, ball(0.15), "#101018", s * 0.37 + 0.05, 0.18, -0.9); p.scale.z = 0.4;
      add(head, ball(0.05), new T.MeshBasicMaterial({ color: "#fff" }), s * 0.37 + 0.1, 0.24, -0.97);
    }
    const smile = add(head, new T.TorusGeometry(0.34, 0.075, 12, 24, Math.PI), "#7a2b2b", 0, -0.28, -0.82); smile.rotation.z = Math.PI;
    for (const s of [-1, 1]) {
      const arm = new T.Group(); arm.position.set(s * 1.42, 1.9, 0); arm.rotation.z = s * -0.12; body.add(arm);
      for (let i = 0; i < 4; i++) add(arm, box(0.8, 0.42, 0.9), i % 2 ? white : dark, 0, 0.1 + i * 0.42, 0);
      add(arm, box(0.84, 0.75, 0.94), "#e23b52", 0, 2.1, 0);
      const leg = new T.Group(); leg.position.set(s * 0.52, 0.1, 0); leg.rotation.x = s * 0.85; body.add(leg);
      add(leg, box(0.96, 1.5, 1), "#3a4a9c", 0, -0.7, 0);
      const shin = new T.Group(); shin.position.set(0, -1.35, 0); shin.rotation.x = s > 0 ? -0.9 : 0; leg.add(shin);
      add(shin, box(0.94, 1, 0.98), "#3a4a9c", 0, -0.35, 0);
      add(shin, box(1, 0.45, 1.35), white, 0, -0.95, -0.15);
    }
    body.rotation.x = -0.1;
    return g;
  };
  window.R2 = new T.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true });
  R2.shadowMap.enabled = true; R2.shadowMap.type = T.PCFSoftShadowMap; R2.toneMapping = T.ACESFilmicToneMapping; R2.toneMappingExposure = 1.15;
  // свой рендерер — своё окружение
  const { RoomEnvironment } = await import("three/addons/environments/RoomEnvironment.js");
  const env2 = new T.PMREMGenerator(R2).fromScene(new RoomEnvironment(), 0.04).texture;
  // Рисует группу объектов на прозрачном фоне
  window.cut = async (objects, w, h, eye, at, fov, rim = "#7fd6ff") => {
    const s = new T.Scene(); s.environment = env2; s.environmentIntensity = 0.55; s.add(...objects);
    sun(s, "#fff3dd", 2.6, [-9, 16, -14], 16);
    for (const [c, k, p] of [[rim, 2.4, [12, 7, 9]], ["#ff8ad8", 1.6, [-12, 4, 9]]]) { const l = new T.DirectionalLight(c, k); l.position.set(...p); s.add(l); }
    const c = new T.PerspectiveCamera(fov, w / h, 0.1, 300); c.position.set(...eye); c.lookAt(...at);
    R2.setSize(w, h); R2.setClearColor(0, 0); R2.render(s, c);
    const i = new Image(); i.src = R2.domElement.toDataURL(); await i.decode(); return i;
  };
  window.canvas = (w, h) => { const c = document.createElement("canvas"); c.width = w; c.height = h; document.body.innerHTML = ""; document.body.append(c); return c.getContext("2d"); };
  window.rays = (x, w, h, cx, cy, inner, outer, ray) => {
    const g = x.createRadialGradient(cx, cy, 0, cx, cy, Math.hypot(w, h) * 0.62); g.addColorStop(0, inner); g.addColorStop(1, outer); x.fillStyle = g; x.fillRect(0, 0, w, h);
    x.save(); x.translate(cx, cy); x.fillStyle = ray; const n = 14, R = w + h;
    for (let i = 0; i < n; i++) { x.beginPath(); x.moveTo(0, 0); x.arc(0, 0, R, (i / n) * 6.2832, ((i + 0.5) / n) * 6.2832); x.fill(); } x.restore();
  };
  // картинка с толстой белой обводкой, как наклейка
  window.sticker = (x, img, dx, dy, dw, dh, width, color = "#fff") => {
    const c = document.createElement("canvas"); c.width = dw; c.height = dh; const y = c.getContext("2d");
    y.drawImage(img, 0, 0, dw, dh); y.globalCompositeOperation = "source-in"; y.fillStyle = color; y.fillRect(0, 0, dw, dh);
    x.save(); x.shadowColor = "rgba(10,5,40,.55)"; x.shadowBlur = width * 3; x.shadowOffsetY = width * 1.2;
    const o = document.createElement("canvas"); o.width = dw; o.height = dh; const z = o.getContext("2d");
    for (let i = 0; i < 40; i++) z.drawImage(c, Math.cos((i / 40) * 6.2832) * width, Math.sin((i / 40) * 6.2832) * width);
    x.drawImage(o, dx, dy); x.restore(); x.drawImage(img, dx, dy, dw, dh);
  };
  window.title = (x, text, cx, cy, size, top, bottom, angle = 0) => {
    x.save(); x.translate(cx, cy); x.rotate(angle); x.font = size + "px Luckiest"; x.textAlign = "center"; x.textBaseline = "middle"; x.lineJoin = "round";
    x.strokeStyle = "#160a33"; x.lineWidth = size * 0.3; x.strokeText(text, 0, size * 0.07); x.lineWidth = size * 0.24; x.strokeText(text, 0, 0);
    const g = x.createLinearGradient(0, -size * 0.42, 0, size * 0.36); g.addColorStop(0, top); g.addColorStop(1, bottom); x.fillStyle = g; x.fillText(text, 0, 0); x.restore();
  };
  window.photo = async (name) => { const i = new Image(); i.src = "/out/" + name; await i.decode(); return i; };
});
async function save(name, w, h, draw) {
  await page.setViewportSize({ width: w, height: h });
  const url = await page.evaluate(draw);
  fs.writeFileSync(`docs/promo/${name}.png`, Buffer.from(url.split(",")[1], "base64"));
}
const only = process.argv[3]?.split(",");
const want = (n) => !only || only.includes(n);
if (want("icon")) await save("icon", 1024, 1024, async () => {
  const x = canvas(1024, 1024);
  rays(x, 1024, 1024, 512, 400, "#ff7be0", "#4a17b8", "rgba(255,255,255,.13)");
  const dog = await cut([creature("Cerberus", 0, 0, 0, 0.5)], 700, 700, [0, 4.5, -19], [0, 2.6, 0], 26, "#ff6040");
  sticker(x, dog, 478, 190, 540, 540, 9, "#ffdf4a");
  const t = thief(); t.rotation.y = 0.32;
  const img = await cut([t, creature("Slime King", 0.1, 5.75, 0, 0.18, 1.12, -0.08)], 1024, 1024, [-1.2, 5.6, -24], [0.3, 5.2, 0], 32);
  sticker(x, img, -150, 5, 1024, 1024, 12);
  title(x, "STEAL A", 500, 735, 150, "#ffffff", "#bfe6ff", -0.04);
  title(x, "SPECIMEN", 512, 900, 208, "#fff27a", "#ff9d1f", -0.04);
  return document.querySelector("canvas").toDataURL();
});
if (want("cover")) await save("cover", 1920, 1080, async () => {
  const x = canvas(1920, 1080), bg = await photo("r_hero.png");
  x.filter = "blur(5px) saturate(1.25)"; x.drawImage(bg, -120, -110, 2160, 1215); x.filter = "none";

  const v = x.createLinearGradient(0, 0, 0, 1080); v.addColorStop(0, "rgba(70,20,170,.55)"); v.addColorStop(0.5, "rgba(120,40,200,.12)"); v.addColorStop(1, "rgba(30,10,80,.65)"); x.fillStyle = v; x.fillRect(0, 0, 1920, 1080);
  const t = thief(); t.rotation.y = 0.45;
  const run = await cut([t, creature("Slime King", 0.1, 5.75, 0, 0.3, 1.1, -0.08)], 900, 900, [-1, 5.4, -23], [0.2, 5, 0], 31);
  const pack = await cut([creature("Cerberus", 0, 0, 0, 0.75)], 700, 700, [0, 4, -18], [0, 2.6, 0], 27, "#ff6040");
  const two = await cut([creature("Diamond Dragon", 0, 0, 0, -0.6)], 700, 700, [0, 4, -19], [0, 3.2, 0], 27);
  const three = await cut([creature("Coral Axolotl", 0, 0, 0, -0.5)], 500, 500, [0, 3.4, -14], [0, 2, 0], 27);
  sticker(x, pack, 1260, 420, 640, 640, 9, "#ffdf4a");
  sticker(x, two, -40, 380, 620, 620, 9);
  sticker(x, three, 330, 700, 390, 390, 8);
  sticker(x, run, 540, 230, 850, 850, 11);
  title(x, "STEAL A SPECIMEN", 960, 145, 200, "#fff27a", "#ff9d1f", -0.02);
  return document.querySelector("canvas").toDataURL("image/png");
});
if (want("collection")) await save("collection", 1920, 1080, async () => {
  const x = canvas(1920, 1080);
  rays(x, 1920, 1080, 960, 640, "#59d8ff", "#1b2fae", "rgba(255,255,255,.12)");
  const put = async (name, px, py, size, yaw, eye = 19, at = 3) => sticker(x, await cut([creature(name, 0, 0, 0, yaw)], size, size, [0, at + 1.6, -eye], [0, at, 0], 27), px - size / 2, py - size / 2, size, size, 8);
  await put("Nine-Tail Kitsune", 250, 520, 440, -0.55, 20, 3.2);
  await put("Galaxy Beast", 1670, 510, 480, 0.55, 24, 4);
  await put("Phoenix Prime", 610, 510, 430, -0.2, 21, 3.8);
  await put("Yeti King", 1290, 520, 440, 0.25, 25, 3.9);
  await put("Donut Pug", 260, 880, 390, -0.4, 14, 2.1);
  await put("Moon Bunny", 1680, 870, 420, 0.4, 19, 3.2);
  await put("Shroomie", 600, 880, 380, -0.15, 15, 2.6);
  await put("Gummy Bear", 1330, 880, 380, 0.2, 15, 2.6);
  await put("Slime King", 960, 770, 600, 0, 16, 2.6);
  title(x, "100+ SPECIMENS", 960, 130, 180, "#ffffff", "#9fe8ff", -0.02);
  title(x, "HATCH  •  MUTATE  •  STEAL", 960, 275, 84, "#fff27a", "#ff9d1f", -0.02);
  return document.querySelector("canvas").toDataURL("image/png");
});
await browser.close(); server.close();
