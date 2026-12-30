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

// ---------- цельная сцена: погоня на фоне карты ----------
await page.evaluate(async () => {
  const { RoundedBoxGeometry } = await import("three/addons/geometries/RoundedBoxGeometry.js");
  const phys = (c, o = {}) => new T.MeshPhysicalMaterial({ color: c, roughness: 0.5, clearcoat: 0.35, clearcoatRoughness: 0.35, ...o });
  const add = (to, geo, m, x, y, z) => { const o = new T.Mesh(geo, typeof m === "string" ? phys(m) : m); o.position.set(x, y, z); o.castShadow = o.receiveShadow = true; to.add(o); return o; };
  const rb = (w, h, d, r = 0.14) => new RoundedBoxGeometry(w, h, d, 6, r);
  const group = (to, x, y, z, rx = 0, ry = 0, rz = 0) => { const g = new T.Group(); g.position.set(x, y, z); g.rotation.set(rx, ry, rz); to.add(g); return g; };
  // лицо рисуем картинкой и натягиваем на переднюю половину головы
  const face = (paint) => {
    const c = document.createElement("canvas"); c.width = 1024; c.height = 768; const x = c.getContext("2d"); x.lineCap = x.lineJoin = "round"; paint(x);
    const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.anisotropy = 16;
    const g = new T.CylinderGeometry(1.012, 1.012, 1.5, 48, 1, true, Math.PI - 1.25, 2.5);
    return new T.Mesh(g, phys("#fff", { map: t, transparent: true, clearcoat: 0.2 }));
  };
  const eye = (x, cx, cy, rx, ry, px, py, pr) => {
    x.fillStyle = "#fff"; x.beginPath(); x.ellipse(cx, cy, rx, ry, 0, 0, 7); x.fill();
    x.fillStyle = "#15131f"; x.beginPath(); x.ellipse(cx + px, cy + py, pr, pr * 1.15, 0, 0, 7); x.fill();
    x.fillStyle = "#fff"; x.beginPath(); x.arc(cx + px + pr * 0.35, cy + py - pr * 0.45, pr * 0.34, 0, 7); x.fill();
  };
  const brow = (x, x1, y1, x2, y2, c) => { x.strokeStyle = c; x.lineWidth = 44; x.beginPath(); x.moveTo(x1, y1); x.lineTo(x2, y2); x.stroke(); };
  const mouth = (x, cx, cy, w, h, up) => {
    x.save(); x.beginPath(); if (up) { x.moveTo(cx - w, cy); x.quadraticCurveTo(cx, cy + 20, cx + w, cy); x.quadraticCurveTo(cx + w * 0.8, cy + h, cx, cy + h); x.quadraticCurveTo(cx - w * 0.8, cy + h, cx - w, cy); } else x.ellipse(cx, cy + h / 2, w, h / 2, 0, 0, 7);
    x.fillStyle = "#5a1020"; x.fill(); x.clip(); x.fillStyle = "#fff"; x.fillRect(cx - w, cy - 10, w * 2, h * 0.34); x.fillStyle = "#ff6f7d"; x.beginPath(); x.ellipse(cx, cy + h, w * 0.6, h * 0.36, 0, 0, 7); x.fill(); x.restore();
  };
  // Человечек; pose: наклоны суставов
  window.person = (o) => {
    const g = new T.Group(), body = group(g, 0, 2.15, 0, ...(o.lean ?? [-0.2, 0, 0]));
    add(body, rb(2.05, 2.05, 1.1), o.shirt, 0, 1, 0);
    if (o.kind === "thief") {
      add(body, rb(0.9, 0.62, 0.2, 0.09), "#262a44", 0, 0.52, -0.52); // карман толстовки
      add(body, new T.TorusGeometry(0.72, 0.26, 16, 32), "#262a44", 0, 2.08, 0.06).rotation.x = Math.PI / 2;
      for (const s of [-1, 1]) add(body, new T.CapsuleGeometry(0.045, 0.5, 6, 10), "#ffffff", s * 0.28, 1.55, -0.6);
    } else {
      add(body, rb(0.7, 2.07, 0.1, 0.04), "#4aa8ff", 0, 1.02, -0.53); add(body, rb(0.2, 1.1, 0.08, 0.03), "#e23b52", 0, 1.35, -0.6);
      for (const s of [-1, 1]) add(body, rb(0.55, 0.12, 0.1, 0.04), "#c9d3ea", s * 0.65, 0.6, -0.56);
    }
    const head = group(body, 0, 2.95, -0.05, ...(o.head ?? [0.15, 0, 0]));
    const skull = new T.CylinderGeometry(1, 1, 1.5, 48); add(head, skull, o.skin, 0, 0, 0);
    add(head, new T.SphereGeometry(1, 48, 24, 0, 7, 0, Math.PI / 2), o.skin, 0, -0.75, 0).scale.set(1, -0.16, 1);
    add(head, new T.SphereGeometry(1, 48, 24, 0, 7, 0, Math.PI / 2), o.skin, 0, 0.75, 0).scale.set(1, 0.16, 1);
    const f = face(o.face); head.add(f);
    if (o.kind === "thief") {
      const cap = add(head, new T.SphereGeometry(1.1, 48, 24, 0, 7, 0, Math.PI / 2), phys("#ff3f58", { roughness: 0.85 }), 0, 0.62, 0); cap.scale.y = 0.8;
      add(head, new T.CylinderGeometry(1.15, 1.15, 0.4, 48), phys("#c81f3c", { roughness: 0.85 }), 0, 0.62, 0);
    } else {
      for (const [x, y, z, r] of [[-0.75, 0.75, 0.1, 0.55], [0.75, 0.75, 0.1, 0.55], [0, 1.05, 0.15, 0.62], [-0.5, 0.95, -0.35, 0.45], [0.5, 0.95, -0.35, 0.45], [0, 0.4, 0.75, 0.7]]) add(head, new T.SphereGeometry(r, 24, 18), "#f4f4ff", x, y, z);
    }
    for (const s of [-1, 1]) {
      const p = o[s < 0 ? "left" : "right"], arm = group(body, s * 1.36, 1.72, 0, ...p.arm);
      add(arm, rb(0.82, 1.15, 0.88), o.sleeve, 0, -0.42, 0);
      const fore = group(arm, 0, -0.9, 0, ...(p.elbow ?? [0, 0, 0])); add(fore, rb(0.8, 0.85, 0.86), o.sleeve, 0, -0.25, 0); add(fore, rb(0.84, 0.5, 0.9), o.glove, 0, -0.8, 0);
      if (p.hold) p.hold(fore);
      const leg = group(body, s * 0.53, 0.05, 0, ...p.leg); add(leg, rb(0.96, 1.25, 1), o.pants, 0, -0.5, 0);
      const shin = group(leg, 0, -1.05, 0, ...(p.knee ?? [0, 0, 0])); add(shin, rb(0.94, 1.05, 0.98), o.pants, 0, -0.35, 0); add(shin, rb(1.04, 0.5, 1.45), o.shoes, 0, -0.98, -0.2);
    }
    return g;
  };
  window.robber = () => person({
    kind: "thief", shirt: "#2f3453", sleeve: "#2f3453", glove: "#ff3f58", pants: "#4b63d8", shoes: "#ffffff", skin: "#ffc78a", lean: [-0.16, 0, 0.05], head: [0.12, 0.05, -0.06],
    face: (x) => {
      x.fillStyle = "#15131f"; x.beginPath(); x.roundRect(0, 250, 1024, 215, 60); x.fill();
      eye(x, 385, 352, 92, 104, 26, 10, 50); eye(x, 640, 352, 92, 104, 26, 10, 50);
      brow(x, 270, 218, 455, 250, "#5a3416"); brow(x, 755, 206, 575, 246, "#5a3416"); mouth(x, 515, 505, 165, 165, true);
    },
    left: { arm: [Math.PI - 0.1, 0, -0.32], elbow: [0, 0, 0.12], leg: [1.05, 0, 0], knee: [-0.75, 0, 0] },
    right: { arm: [Math.PI - 0.1, 0, 0.32], elbow: [0, 0, -0.12], leg: [-0.55, 0, 0], knee: [-1.25, 0, 0] },
  });
  window.scientist = () => person({
    kind: "owner", shirt: "#f2f5ff", sleeve: "#f2f5ff", glove: "#57d28a", pants: "#39405f", shoes: "#23263c", skin: "#ffd3a6", lean: [-0.3, 0.1, 0], head: [0.3, 0, 0.05],
    face: (x) => {
      eye(x, 385, 350, 105, 100, 6, 18, 38); eye(x, 640, 350, 105, 100, -6, 18, 38);
      x.strokeStyle = "#2b2f4a"; x.lineWidth = 30; for (const c of [385, 640]) { x.beginPath(); x.arc(c, 350, 122, 0, 7); x.stroke(); }
      brow(x, 270, 170, 470, 262, "#c9cbe0"); brow(x, 755, 170, 555, 262, "#c9cbe0"); mouth(x, 512, 500, 125, 190, false);
    },
    left: { arm: [1.7, 0, -0.25], elbow: [0.5, 0, 0], leg: [-0.6, 0, 0], knee: [-1.1, 0, 0] },
    right: { arm: [2.7, 0, 0.45], elbow: [0.25, 0, 0], leg: [0.95, 0, 0], knee: [-0.6, 0, 0], hold: (h) => {
      add(h, new T.CylinderGeometry(0.16, 0.16, 1.2, 20), "#262a44", 0.1, -1.2, -0.25).rotation.x = 0.35;
      add(h, new T.CapsuleGeometry(0.24, 1.9, 10, 20), new T.MeshBasicMaterial({ color: "#7df3ff" }), 0.1, -2.75, -0.82).rotation.x = 0.35;
    } },
  });
  window.bill = (x, y, z, r) => {
    const c = document.createElement("canvas"); c.width = 256; c.height = 128; const k = c.getContext("2d"); k.fillStyle = "#3ecf6b"; k.fillRect(0, 0, 256, 128); k.strokeStyle = "#c9ffd6"; k.lineWidth = 10; k.strokeRect(12, 12, 232, 104); k.font = "100px Fredoka"; k.textAlign = "center"; k.textBaseline = "middle"; k.fillStyle = "#eafff0"; k.fillText("$", 128, 72);
    const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; const g = new T.PlaneGeometry(1.5, 0.75, 12, 1), p = g.attributes.position; for (let i = 0; i < p.count; i++) p.setZ(i, Math.sin(p.getX(i) * 3) * 0.12); g.computeVertexNormals();
    const m = new T.Mesh(g, phys("#fff", { map: t, side: T.DoubleSide })); m.position.set(x, y, z); m.rotation.set(...r); m.castShadow = true; return m;
  };
  // Передний план с тенью на земле и резким контровым светом
  window.front = async (objects, w, h, cam) => {
    const s = new T.Scene(); s.environment = window.envF ??= (() => { return new T.PMREMGenerator(R2).fromScene(new T.Scene().add(new T.HemisphereLight("#fff", "#889"), new T.Mesh(new T.SphereGeometry(40, 32, 16), new T.MeshBasicMaterial({ color: "#aebcff", side: T.BackSide }))), 0.04).texture; })(); s.environmentIntensity = 0.5;
    s.add(...objects);
    const d = sun(s, "#fff0d6", 3.1, [-8, 17, -13], 18); d.shadow.radius = 6;
    for (const [c, k, p] of [["#38c8ff", 5, [14, 9, 12]], ["#ff3fb4", 4.2, [-14, 8, 12]], ["#ffffff", 0.7, [3, 3, -15]]]) { const l = new T.DirectionalLight(c, k); l.position.set(...p); s.add(l); }
    const floor = new T.Mesh(new T.PlaneGeometry(200, 200).rotateX(-Math.PI / 2), new T.ShadowMaterial({ opacity: 0.45 })); floor.receiveShadow = true; s.add(floor);
    const c = new T.PerspectiveCamera(cam.fov, w / h, 0.1, 400); c.position.set(...cam.eye); c.up.set(cam.roll ?? 0, 1, 0); c.lookAt(...cam.at);
    R2.toneMapping = T.NeutralToneMapping; R2.toneMappingExposure = 1.05; R2.setSize(w, h); R2.setClearColor(0, 0); R2.render(s, c);
    const i = new Image(); i.src = R2.domElement.toDataURL(); await i.decode(); R2.toneMapping = T.ACESFilmicToneMapping; R2.toneMappingExposure = 1.15; return i;
  };
  let ready;
  window.back = async (eye, at, w, h, fov) => {
    ready ??= world(); await ready; look(eye, at, w, h);
    const i = new Image(); i.src = document.querySelector("canvas").toDataURL(); await i.decode(); return i;
  };
  window.finish = (x, w, h, img, blur, power = 1) => { // свечение ярких мест и затемнение краёв
    x.save(); x.globalCompositeOperation = "screen"; x.globalAlpha = 0.13 * power; x.filter = `blur(${blur}px) brightness(.9) saturate(1.5)`; x.drawImage(x.canvas, 0, 0); x.restore();
    const v = x.createRadialGradient(w / 2, h * 0.45, h * 0.4, w / 2, h / 2, Math.hypot(w, h) * 0.56); v.addColorStop(0, "rgba(30,5,80,0)"); v.addColorStop(1, "rgba(25,5,70,.38)"); x.fillStyle = v; x.fillRect(0, 0, w, h);
  };
});
async function save(name, w, h, draw) {
  await page.setViewportSize({ width: w, height: h });
  const url = await page.evaluate(draw);
  fs.writeFileSync(`docs/promo/${name}.png`, Buffer.from(url.split(",")[1], "base64"));
}
const only = process.argv[3]?.split(",");
const want = (n) => !only || only.includes(n);

const chase = `
  const t = robber(); t.rotation.y = 0.12;
  const king = creature("Slime King", 0.05, 6.05, 0.1, 0.12, 0.94, -0.09); king.rotation.x = -0.3;
  const boss = scientist(); boss.position.set(5.6, 0.25, 6); boss.rotation.y = -0.15;
  const money = [[-3.6, 6.4, 1, .4, .5, .3], [-2.7, 1.9, -1.6, 1, .2, -.5], [3.3, 2.1, -2.2, .3, -.6, .6], [-4.6, 3.6, 3, .2, .8, 1], [2.2, .9, 2, 1.2, .2, .2], [-1.9, .7, 3, 1.3, .3, .9], [5.6, 8.3, 5, .4, -.4, -.5]].map(([a, b, c, ...r]) => bill(a, b, c, r));
`;
if (want("icon")) await save("icon", 1024, 1024, `(async () => {
  ${chase}
  const bg = await back([-112, 5, 34], [-172, 13, 32], 1024, 1024, 58);
  const img = await front([t, king, boss, ...money], 2048, 2048, { eye: [-2.2, 4.6, -15], at: [0.75, 5.85, 0], fov: 41.5, roll: 0.06 });
  const x = canvas(1024, 1024); x.filter = "blur(10px) saturate(1.45) brightness(1.28)"; x.drawImage(bg, -30, -30, 1084, 1084); x.filter = "none";
  const v = x.createLinearGradient(0, 0, 0, 1024); v.addColorStop(0, "rgba(70,60,255,.10)"); v.addColorStop(1, "rgba(255,120,60,.08)"); x.fillStyle = v; x.fillRect(0, 0, 1024, 1024);
  x.drawImage(img, 0, 0, 1024, 1024); finish(x, 1024, 1024, img, 16);
  return x.canvas.toDataURL();
})()`);
if (want("cover")) await save("cover", 1920, 1080, `(async () => {
  ${chase}
  boss.position.set(6.4, 0.25, 3.5); const dog = creature("Cerberus", -7, 0, 5, -0.3, 1.1);
  const bg = await back([-108, 6, 36], [-172, 15, 32], 1920, 1080, 58);
  const img = await front([t, king, boss, dog, ...money], 2880, 1620, { eye: [-1.6, 3.8, -16.5], at: [0, 4.9, 0], fov: 42, roll: 0.03 });
  const x = canvas(1920, 1080); x.filter = "blur(6px) saturate(1.45) brightness(1.28)"; x.drawImage(bg, -40, -30, 2000, 1125); x.filter = "none";
  const v = x.createLinearGradient(0, 0, 0, 1080); v.addColorStop(0, "rgba(70,60,255,.10)"); v.addColorStop(1, "rgba(255,120,60,.08)"); x.fillStyle = v; x.fillRect(0, 0, 1920, 1080);
  x.drawImage(img, 0, 0, 1920, 1080); finish(x, 1920, 1080, img, 20);
  title(x, "STEAL A SPECIMEN", 960, 955, 200, "#fff27a", "#ff9d1f", -0.02);
  return x.canvas.toDataURL();
})()`);
if (want("collection")) await save("collection", 1920, 1080, `(async () => {
  const all = [
    ["Yeti King", 5.6, 7.5, 1.15], ["Phoenix Prime", 0, 9, 1.25, 4], ["Galaxy Beast", -5.8, 7.5, 1.1],
    ["Diamond Dragon", 10.6, 5.5, 1.15], ["Nine-Tail Kitsune", -10.8, 5.5, 1.15],
    ["Donut Pug", 6.6, 1, 1.05], ["Slime King", 0, 1.5, 1.3], ["Gummy Bear", -5.6, 1, 1.05],
    ["Shroomie", 3.7, -2.2, 0.75], ["Moon Bunny", -3.5, -2.2, 0.75],
  ].map(([n, x, z, k, y = 0]) => creature(n, x, y, z, x * 0.045, k));
  const bg = await back([30, 8, 30], [110, 22, -130], 1920, 1080, 58);
  const img = await front(all, 2880, 1620, { eye: [0, 5.6, -20.5], at: [0, 5.2, 0], fov: 42 });
  const x = canvas(1920, 1080); x.filter = "blur(8px) saturate(1.45) brightness(1.28)"; x.drawImage(bg, -40, -30, 2000, 1125); x.filter = "none";
  x.drawImage(img, 0, 0, 1920, 1080); finish(x, 1920, 1080, img, 20);
  title(x, "100+ SPECIMENS", 960, 120, 170, "#ffffff", "#9fe8ff", -0.02);
  return x.canvas.toDataURL();
})()`);
await browser.close(); server.close();
