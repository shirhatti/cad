import * as THREE from "three";
import { OrbitControls } from "three/addons/controls/OrbitControls.js";
import { STLLoader } from "three/addons/loaders/STLLoader.js";
import { DRACOLoader } from "three/addons/loaders/DRACOLoader.js";

const THREE_CDN = "https://cdn.jsdelivr.net/npm/three@0.160.0";

// ---------------------------------------------------------------------------
// Scene setup
// ---------------------------------------------------------------------------
const viewerEl = document.getElementById("viewer");
const loadingEl = document.getElementById("loading");
const emptyEl = document.getElementById("empty-state");

const scene = new THREE.Scene();
scene.background = new THREE.Color(0x11141a);

const camera = new THREE.PerspectiveCamera(45, 1, 0.1, 100000);
camera.position.set(120, 90, 140);

const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
viewerEl.appendChild(renderer.domElement);

const controls = new OrbitControls(camera, renderer.domElement);
controls.enableDamping = true;
controls.dampingFactor = 0.08;
controls.autoRotateSpeed = 2.2;
// A drag / wheel / pan means the user took control — stop auto-refitting.
controls.addEventListener("start", () => {
  userAdjusted = true;
});

// Lighting
scene.add(new THREE.AmbientLight(0xffffff, 0.55));
const key = new THREE.DirectionalLight(0xffffff, 1.6);
key.position.set(1, 1.4, 1);
scene.add(key);
const fill = new THREE.DirectionalLight(0x88aaff, 0.5);
fill.position.set(-1, 0.5, -1);
scene.add(fill);
const rim = new THREE.DirectionalLight(0xffffff, 0.4);
rim.position.set(0, -1, -0.5);
scene.add(rim);

// Ground grid (sized after each model loads)
let grid = null;

// Flat shading: CAD parts are faceted on purpose, and it needs no vertex
// normals, so neither an STL (triangle soup) nor a Draco mesh (indexed, no
// normals) has to compute them on load.
const material = new THREE.MeshStandardMaterial({
  color: 0x6aa9ff,
  metalness: 0.05,
  roughness: 0.55,
  flatShading: true,
});

let currentMesh = null;
let currentModel = null;
const stlLoader = new STLLoader(); // ASCII STLs (and anything unusual)

// Binary STL straight into a position buffer. STLLoader also builds a normal
// per vertex, which flat shading never reads: on an 800k-triangle relief that
// is 30 MB more to allocate, fill, and upload.
function parseBinarySTL(buffer) {
  const view = new DataView(buffer);
  if (buffer.byteLength < 84) return null;
  const count = view.getUint32(80, true);
  if (84 + count * 50 !== buffer.byteLength) return null; // not binary (or ASCII)
  const pos = new Float32Array(count * 9);
  for (let i = 0, o = 84 + 12; i < count; i++, o += 50) {
    for (let j = 0; j < 9; j++) pos[i * 9 + j] = view.getFloat32(o + j * 4, true);
  }
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute("position", new THREE.BufferAttribute(pos, 3));
  return geometry;
}

// Fetch with progress, then parse; falls back to STLLoader for ASCII.
async function loadSTL(url, onLoad, onProgress, onError) {
  try {
    const res = await fetch(url);
    if (!res.ok) throw new Error(`${res.status} ${res.statusText}`);
    const total = Number(res.headers.get("Content-Length")) || 0;
    const reader = res.body.getReader();
    const chunks = [];
    let loaded = 0;
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      chunks.push(value);
      loaded += value.length;
      onProgress({ loaded, total, lengthComputable: total > 0 });
    }
    const bytes = new Uint8Array(loaded);
    let at = 0;
    for (const c of chunks) {
      bytes.set(c, at);
      at += c.length;
    }
    onLoad(parseBinarySTL(bytes.buffer) || stlLoader.parse(bytes.buffer));
  } catch (err) {
    onError(err);
  }
}
let dracoLoader = null; // created on first use: it fetches a wasm decoder
function getDracoLoader() {
  if (!dracoLoader) {
    dracoLoader = new DRACOLoader().setDecoderPath(`${THREE_CDN}/examples/jsm/libs/draco/`);
    dracoLoader.preload();
  }
  return dracoLoader;
}

// Auto-fit state: keep re-framing the model as the viewport changes (resize,
// late layout, tab reveal) until the user manually moves the camera. This keeps
// the model centered no matter what size the viewer was when it first loaded.
let userAdjusted = false;
let currentDir = null; // last view direction used for framing

// ---------------------------------------------------------------------------
// Rendering loop
// ---------------------------------------------------------------------------
function resize() {
  const w = viewerEl.clientWidth;
  const h = viewerEl.clientHeight;
  if (w === 0 || h === 0) return;
  renderer.setSize(w, h, false);
  camera.aspect = w / h;
  // Keep frameCamera's shift of the projection centre (see setViewOffset)
  if (camera.view) camera.setViewOffset(w, h, camera.view.offsetX, camera.view.offsetY, w, h);
  camera.updateProjectionMatrix();
  requestRender();
  // Re-fit to the new viewport unless the user has taken control of the camera.
  refit();
}
function refit() {
  if (currentMesh && !userAdjusted) frameCamera(currentDir || undefined, false);
}
window.addEventListener("resize", resize);
new ResizeObserver(resize).observe(viewerEl);
// The fit keeps clear of the overlays, so refit when they change size (the
// info panel collapsing, a longer description)
const overlayObserver = new ResizeObserver(() => refit());
for (const id of ["toolbar", "info-panel"]) overlayObserver.observe(document.getElementById(id));
// A backgrounded tab may lay out at a stale size; re-fit when it becomes visible.
document.addEventListener("visibilitychange", () => {
  if (!document.hidden) resize();
});

// Smooth camera tween (shared by framing + gizmo). While a tween is active we
// drive camera.position / controls.target directly and let OrbitControls resync.
const clock = new THREE.Clock();
let camTween = null;
const easeInOutCubic = (t) =>
  t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;

function tweenCamera(toPos, toTarget, animated = true) {
  if (!animated) {
    camera.position.copy(toPos);
    controls.target.copy(toTarget);
    controls.update();
    camTween = null;
    requestRender();
    return;
  }
  camTween = {
    fromPos: camera.position.clone(),
    toPos: toPos.clone(),
    fromTgt: controls.target.clone(),
    toTgt: toTarget.clone(),
    t: 0,
    dur: 0.4,
  };
  clock.getDelta(); // start the tween's clock now, not at the last frame
  requestRender();
}

// Render on demand rather than every frame: a still scene costs nothing,
// which matters for an 800k-triangle relief on a laptop GPU (or a software
// renderer), and leaves the CPU to `scad-tools dev`'s renders. Frames keep
// coming only while something moves: a camera tween, OrbitControls damping
// after a drag, or auto-rotate.
let frameRequested = false;
let pendingLoaded = null;
function requestRender() {
  if (frameRequested) return;
  frameRequested = true;
  requestAnimationFrame(frame);
}

function frame() {
  frameRequested = false;
  const dt = clock.getDelta();
  if (camTween) {
    camTween.t = Math.min(1, camTween.t + dt / camTween.dur);
    const k = easeInOutCubic(camTween.t);
    camera.position.lerpVectors(camTween.fromPos, camTween.toPos, k);
    controls.target.lerpVectors(camTween.fromTgt, camTween.toTgt, k);
    if (camTween.t >= 1) camTween = null;
  }
  const moved = controls.update(); // true while damping is still settling
  renderer.render(scene, camera);
  if (pendingLoaded) {
    window.__viewer = { ...pendingLoaded, loadedAt: performance.now() };
    pendingLoaded = null;
    window.dispatchEvent(new CustomEvent("model-loaded", { detail: window.__viewer }));
  }
  if (camTween || moved || controls.autoRotate) requestRender();
}
controls.addEventListener("change", requestRender);
resize();
requestRender();

// ---------------------------------------------------------------------------
// Model loading
// ---------------------------------------------------------------------------
// Standard view directions cycled by the gizmo cube button. The first is
// each model's default: iso for most parts, but a flat part (a relief, a
// mandala, a plate) is shown face-on from above, tilted just enough to read
// its depth; seen from a low iso angle it's a sliver.
const ISO = new THREE.Vector3(0.9, 0.75, 1);
const FACE_UP = new THREE.Vector3(0.12, 1, 0.5);
const VIEW_DIRS = [
  ISO,
  new THREE.Vector3(0, 0, 1), // front
  new THREE.Vector3(1, 0, 0.001), // right
  new THREE.Vector3(0.001, 1, 0.001), // top
  new THREE.Vector3(-0.9, 0.7, -1), // back-iso
].map((v) => v.normalize());
FACE_UP.normalize();
// Thinner than this fraction of its smaller footprint side counts as flat
const FLAT_RATIO = 0.25;
let defaultDir = ISO;

function viewDir(i) {
  return i === 0 ? defaultDir : VIEW_DIRS[i];
}

let lastFitDist = 200; // used to clamp gizmo zoom
let modelCenter = new THREE.Vector3();

// Place the model once on load: center its footprint on the origin and rest its
// base on the grid. Framing the camera is a separate concern (see frameCamera).
function placeModel(mesh) {
  const box = new THREE.Box3().setFromObject(mesh);
  const size = box.getSize(new THREE.Vector3());
  const center = box.getCenter(new THREE.Vector3());

  mesh.position.x -= center.x;
  mesh.position.z -= center.z;
  mesh.position.y -= box.min.y; // sit base on the grid (y = 0)

  const maxDim = Math.max(size.x, size.y, size.z) || 1;
  // three.js is Y-up: size.y is the part's height off the bed
  defaultDir = size.y < FLAT_RATIO * Math.min(size.x, size.z) ? FACE_UP : ISO;

  // Rebuild grid to roughly match footprint
  if (grid) scene.remove(grid);
  const gridSize = Math.ceil((maxDim * 2.2) / 10) * 10;
  grid = new THREE.GridHelper(gridSize, gridSize / 10, 0x3a4456, 0x222a36);
  scene.add(grid);

  const g = mesh.geometry;
  return { size, triangles: (g.index ? g.index.count : g.attributes.position.count) / 3 };
}

// Info panel: collapsible, and collapsed from the start on a phone, where
// the full panel would cover most of the model.
const infoPanel = document.getElementById("info-panel");
const infoToggle = document.getElementById("info-toggle");
function setInfoCollapsed(collapsed) {
  infoPanel.classList.toggle("collapsed", collapsed);
  infoToggle.setAttribute("aria-expanded", String(!collapsed));
}
setInfoCollapsed(window.matchMedia("(max-width: 720px)").matches);
infoToggle.addEventListener("click", () => setInfoCollapsed(!infoPanel.classList.contains("collapsed")));

// Where the model may go: a rect horizontally centred on the canvas that the
// overlays (toolbar, info panel, gizmo) leave clear, in canvas pixels. Two
// candidates: the full width above the bottom overlays, or a band between
// them down to the bottom; frameCamera takes whichever shows the model larger.
const OVERLAY_GAP = 12;
const overlayEls = ["toolbar", "info-panel", "gizmo"].map((id) => document.getElementById(id));

function overlayBox(el, origin) {
  if (!el || el.hidden || el.offsetParent === null) return null;
  const r = el.getBoundingClientRect();
  if (!r.width || !r.height) return null;
  return { l: r.left - origin.left, t: r.top - origin.top, r: r.right - origin.left, b: r.bottom - origin.top };
}

function clearRects() {
  const v = viewerEl.getBoundingClientRect();
  const W = v.width;
  const H = v.height;
  const [bar, ...bottom] = overlayEls.map((el) => overlayBox(el, v));
  const low = bottom.filter(Boolean);
  const g = OVERLAY_GAP;
  const top = bar ? bar.b + g : g;
  const mid = W / 2;
  const rects = [{ l: g, t: top, r: W - g, b: Math.min(H - g, ...low.map((o) => o.t - g)) }];
  // Half-width of the clear band down the middle, if the overlays leave one
  const half = Math.min(mid - g, ...low.map((o) => (o.r <= mid ? mid - o.r : o.l >= mid ? o.l - mid : -1) - g));
  if (half > 0) rects.push({ l: mid - half, t: top, r: mid + half, b: H - g });
  const usable = rects.filter((r) => r.r - r.l >= 80 && r.b - r.t >= 80);
  return { W, H, rects: usable.length ? usable : [{ l: 0, t: 0, r: W, b: H }] };
}

// Frame the current model so it fills the clear part of the viewport. The
// fit uses the bounding box's corners as seen from `dir` (a bounding sphere
// leaves flat or long parts small), and the projection's centre is shifted
// with setViewOffset so the model sits in the middle of the clear area while
// orbiting still turns around the model's own centre.
function frameCamera(dir = viewDir(0), animated = true) {
  if (!currentMesh) return;
  currentDir = dir.clone().normalize();
  const box = new THREE.Box3().setFromObject(currentMesh);
  const center = box.getCenter(new THREE.Vector3());
  modelCenter.copy(center);

  // Camera axes for this direction (as lookAt will set them)
  const back = currentDir;
  const right = new THREE.Vector3().crossVectors(camera.up, back).normalize();
  const up = new THREE.Vector3().crossVectors(back, right);
  const corners = [];
  for (const x of [box.min.x, box.max.x])
    for (const y of [box.min.y, box.max.y])
      for (const z of [box.min.z, box.max.z]) {
        const c = new THREE.Vector3(x, y, z).sub(center);
        corners.push([c.dot(right), c.dot(up), c.dot(back)]);
      }

  const { W, H, rects } = clearRects();
  const tanV = Math.tan((camera.fov * Math.PI) / 360);
  let best = null;
  for (const r of rects) {
    // Half-angles of the clear rect as seen from the camera
    const tv = (tanV * (r.b - r.t)) / H;
    const th = (tanV * (r.r - r.l)) / H;
    let dist = 0;
    for (const [x, y, z] of corners) dist = Math.max(dist, z + Math.max(Math.abs(x) / th, Math.abs(y) / tv));
    if (!best || dist < best.dist) best = { dist, r };
  }
  const fitDist = best.dist * 1.08 || 100;
  lastFitDist = fitDist;

  const dx = (best.r.l + best.r.r) / 2 - W / 2;
  const dy = (best.r.t + best.r.b) / 2 - H / 2;
  camera.setViewOffset(W, H, -dx, -dy, W, H);
  camera.near = Math.max(fitDist / 1000, 0.01);
  camera.far = fitDist * 1000;
  camera.updateProjectionMatrix();

  const camPos = center.clone().add(currentDir.clone().multiplyScalar(fitDist));
  tweenCamera(camPos, center, animated);
}

// ---- Gizmo motion: orbit and zoom around the current target ----
function orbit(dThetaDeg, dPhiDeg) {
  userAdjusted = true; // user chose a view; stop auto-refitting on resize
  const offset = camera.position.clone().sub(controls.target);
  const sph = new THREE.Spherical().setFromVector3(offset);
  sph.theta += (dThetaDeg * Math.PI) / 180;
  sph.phi = Math.max(0.12, Math.min(Math.PI - 0.12, sph.phi + (dPhiDeg * Math.PI) / 180));
  offset.setFromSpherical(sph);
  tweenCamera(controls.target.clone().add(offset), controls.target.clone(), true);
}

function zoom(factor) {
  userAdjusted = true;
  const offset = camera.position.clone().sub(controls.target);
  const sph = new THREE.Spherical().setFromVector3(offset);
  sph.radius = Math.max(lastFitDist * 0.25, Math.min(lastFitDist * 6, sph.radius * factor));
  offset.setFromSpherical(sph);
  tweenCamera(controls.target.clone().add(offset), controls.target.clone(), true);
}

let viewIndex = 0;
function cycleView() {
  userAdjusted = false; // a deliberate fit; keep it fitted through resizes
  viewIndex = (viewIndex + 1) % VIEW_DIRS.length;
  frameCamera(viewDir(viewIndex), true);
}
function resetView() {
  userAdjusted = false;
  viewIndex = 0;
  frameCamera(viewDir(0), true);
}


function clearMesh() {
  if (currentMesh) {
    scene.remove(currentMesh);
    currentMesh.geometry.dispose();
    currentMesh = null;
    requestRender();
  }
}

// ---------------------------------------------------------------------------
// Model loading
// ---------------------------------------------------------------------------
const progressEl = document.getElementById("loading-progress");
const loadingTextEl = document.getElementById("loading-text");
let loadToken = 0; // only the newest request may touch the scene

function fmtBytes(n) {
  if (!n) return "";
  return n > 1e6 ? `${(n / 1e6).toFixed(1)} MB` : `${Math.max(1, Math.round(n / 1e3))} kB`;
}

function setProgress(loaded, total) {
  const pct = total ? Math.min(100, (100 * loaded) / total) : null;
  progressEl.style.width = pct === null ? "100%" : `${pct}%`;
  progressEl.classList.toggle("indeterminate", pct === null);
  loadingTextEl.textContent = total
    ? `Loading model… ${fmtBytes(loaded)} / ${fmtBytes(total)}`
    : `Loading model… ${fmtBytes(loaded)}`;
}

// Load `model` into the scene. With keepCamera (a live reload of the model
// already on screen) the old mesh stays up until the new one is ready and the
// camera doesn't move, so you can watch an edit land from the same viewpoint.
function loadModel(model, { keepCamera = false } = {}) {
  const token = ++loadToken;
  const url = model.mesh || model.stl;
  if (!url) return;
  const draco = url.split("?")[0].endsWith(".drc");
  const sameModel = currentModel && currentModel.name === model.name;
  currentModel = model;
  if (!keepCamera) {
    clearMesh();
    loadingEl.hidden = false;
    setProgress(0, draco ? model.mesh_bytes : model.stl_bytes);
  }
  updateInfo(model, null);

  const onLoad = (geometry) => {
    if (token !== loadToken) {
      geometry.dispose(); // a newer request superseded this one
      return;
    }
    const mesh = new THREE.Mesh(geometry, material);
    // STL is Z-up (OpenSCAD); rotate to three.js Y-up
    mesh.rotation.x = -Math.PI / 2;
    clearMesh();
    scene.add(mesh);
    currentMesh = mesh;
    const stats = placeModel(mesh);
    updateInfo(model, stats); // first: the fit avoids the info panel, so it needs its size
    if (!(keepCamera && sameModel)) {
      userAdjusted = false; // new model → resume auto-fit
      viewIndex = 0;
      frameCamera(viewDir(0), false);
    } else if (!userAdjusted) {
      frameCamera(currentDir || viewDir(0), false); // still auto-fitting
    }
    loadingEl.hidden = true;
    // Announced once the first frame with it is drawn (tests, benchmarks)
    pendingLoaded = { model: model.name, url, triangles: stats.triangles };
    requestRender();
  };
  const onProgress = (e) => {
    if (token === loadToken && !keepCamera) setProgress(e.loaded, e.lengthComputable ? e.total : 0);
  };
  const onError = (err) => {
    if (token !== loadToken) return;
    console.error("Failed to load model", url, err);
    loadingEl.hidden = true;
    document.getElementById("info-title").textContent = "Failed to load model";
    document.getElementById("info-desc").textContent = url;
  };
  if (draco) getDracoLoader().load(url, onLoad, onProgress, onError);
  else loadSTL(url, onLoad, onProgress, onError);
}

// ---------------------------------------------------------------------------
// UI / info panel
// ---------------------------------------------------------------------------
const btnDownload = document.getElementById("btn-download");

function fmt(n) {
  return n.toLocaleString(undefined, { maximumFractionDigits: 1 });
}

function fmtDuration(s) {
  const h = Math.floor(s / 3600);
  const m = Math.round((s % 3600) / 60);
  return h ? `${h}h ${String(m).padStart(2, "0")}m` : `${m}m`;
}

function updateInfo(model, stats) {
  document.getElementById("info-title").textContent = model.title;
  document.getElementById("info-project").textContent = model.project;
  setDescription(model.description || "");

  const dl = document.getElementById("info-stats");
  dl.innerHTML = "";
  const p = model.print || {};
  const size = stats ? [stats.size.x, stats.size.z, stats.size.y] : p.size_mm || model.size_mm;
  if (size) addStat(dl, "Size", `${size.map(fmt).join(" × ")} mm`);
  const tris = stats ? stats.triangles : model.triangles;
  if (tris) addStat(dl, "Triangles", fmt(tris));
  if (p.time_s != null) addStat(dl, "Print time", fmtDuration(p.time_s));
  if (p.filament_g != null) addStat(dl, "Filament", `${fmt(p.filament_g)} g`);
  if (p.layers != null) addStat(dl, "Layers", fmt(p.layers));
  if (p.supports != null) addStat(dl, "Supports", p.supports ? "yes" : "no");
  if (p.volume_cm3 != null) addStat(dl, "Volume", `${fmt(p.volume_cm3)} cm³`);
  if (p.min_wall_mm != null) addStat(dl, "Thinnest wall", `${fmt(p.min_wall_mm)} mm`);
  if (p.bodies > 1) addStat(dl, "Parts", fmt(p.bodies));

  const src = document.getElementById("info-source");
  if (model.source) {
    src.href = model.source;
    src.hidden = false;
  } else {
    src.hidden = true;
  }

  btnDownload.href = model.stl;
  btnDownload.setAttribute("download", `${model.name}.stl`);
  btnDownload.textContent = model.stl_bytes ? `Download STL (${fmtBytes(model.stl_bytes)})` : "Download STL";
  btnDownload.style.display = "inline-block";
}

// The description shows two lines (CSS clamp); "More" appears only when that
// cuts it off, and each model starts clamped again.
const infoDesc = document.getElementById("info-desc");
const infoMore = document.getElementById("info-more");
function setDescription(text) {
  infoDesc.textContent = text;
  infoDesc.classList.remove("expanded");
  infoMore.textContent = "More";
  updateMore();
}
function updateMore() {
  if (infoDesc.classList.contains("expanded") || !infoDesc.clientHeight) return; // hidden: check when shown
  infoMore.hidden = infoDesc.scrollHeight <= infoDesc.clientHeight + 1;
}
new ResizeObserver(updateMore).observe(infoDesc); // panel expanded, window resized
infoMore.addEventListener("click", () => {
  const expanded = infoDesc.classList.toggle("expanded");
  infoMore.textContent = expanded ? "Less" : "More";
});

function addStat(dl, label, value) {
  const dt = document.createElement("dt");
  dt.textContent = label;
  const dd = document.createElement("dd");
  dd.textContent = value;
  dl.append(dt, dd);
}

let models = [];
const byName = new Map();
let activeEl = null;

function selectModel(m, opts = {}) {
  if (activeEl) activeEl.classList.remove("active");
  m._el.classList.add("active");
  activeEl = m._el;
  if (!opts.noScroll) m._el.scrollIntoView({ block: "nearest" });
  loadModel(m, opts);
  history.replaceState(null, "", `#${encodeURIComponent(m.name)}`);
  if (devMode) renderDevErrors();
}

function setThumb(item, m) {
  let thumb = item.querySelector(".model-thumb");
  if (m.preview) {
    if (!(thumb instanceof HTMLImageElement)) {
      const img = document.createElement("img");
      img.className = "model-thumb";
      img.alt = "";
      img.loading = "lazy";
      thumb ? thumb.replaceWith(img) : item.prepend(img);
      thumb = img;
    }
    if (thumb.getAttribute("src") !== m.preview) thumb.src = m.preview;
  } else if (!thumb) {
    const ph = document.createElement("div");
    ph.className = "model-thumb placeholder";
    ph.textContent = "🧊";
    item.prepend(ph);
  }
}

function setStatus(m) {
  if (!m._el) return;
  m._el.dataset.status = m.status || "";
  const badge = m._el.querySelector(".model-status");
  if (badge) {
    badge.title = { rendering: "Rendering…", error: "Render failed", ok: m.seconds != null ? `Rendered in ${m.seconds}s` : "" }[m.status] || "";
  }
}

function buildList(list) {
  const listEl = document.getElementById("model-list");
  listEl.innerHTML = "";
  byName.clear();

  const byProject = new Map();
  for (const m of list) {
    byName.set(m.name, m);
    if (!byProject.has(m.project)) byProject.set(m.project, []);
    byProject.get(m.project).push(m);
  }

  for (const [project, items] of byProject) {
    const group = document.createElement("div");
    group.className = "project-group";
    const label = document.createElement("div");
    label.className = "project-label";
    label.textContent = project;
    group.appendChild(label);

    for (const m of items) {
      const item = document.createElement("div");
      item.className = "model-item";
      item.dataset.search = `${m.title} ${m.project} ${m.name}`.toLowerCase();
      setThumb(item, m);

      const meta = document.createElement("div");
      meta.className = "model-meta";
      const name = document.createElement("div");
      name.className = "model-name";
      name.textContent = m.title;
      const sub = document.createElement("div");
      sub.className = "model-sub";
      sub.textContent = m.model;
      meta.append(name, sub);
      item.appendChild(meta);
      const badge = document.createElement("span");
      badge.className = "model-status";
      item.appendChild(badge);

      item.addEventListener("click", () => selectModel(m, { noScroll: true }));
      group.appendChild(item);
      m._el = item;
      setStatus(m);
    }
    listEl.appendChild(group);
  }
}

// Search filter
document.getElementById("search").addEventListener("input", (e) => {
  const q = e.target.value.trim().toLowerCase();
  for (const item of document.querySelectorAll(".model-item")) {
    item.style.display = !q || item.dataset.search.includes(q) ? "" : "none";
  }
  for (const group of document.querySelectorAll(".project-group")) {
    const anyVisible = [...group.querySelectorAll(".model-item")].some(
      (i) => i.style.display !== "none"
    );
    group.style.display = anyVisible ? "" : "none";
  }
});

// Step through the (visible) list with the arrow keys
function stepModel(delta) {
  const visible = models.filter((m) => m._el && m._el.style.display !== "none" && m._el.closest(".project-group").style.display !== "none");
  if (!visible.length) return;
  const i = visible.findIndex((m) => currentModel && m.name === currentModel.name);
  const next = visible[(i + delta + visible.length) % visible.length];
  selectModel(next);
}

const btnReset = document.getElementById("btn-reset");
const btnWire = document.getElementById("btn-wireframe");
const btnSpin = document.getElementById("btn-spin");

btnReset.addEventListener("click", resetView);
btnWire.addEventListener("click", () => {
  material.wireframe = !material.wireframe;
  btnWire.classList.toggle("on", material.wireframe);
  requestRender();
});
btnSpin.addEventListener("click", () => {
  controls.autoRotate = !controls.autoRotate;
  btnSpin.classList.toggle("on", controls.autoRotate);
  requestRender();
});

window.addEventListener("keydown", (e) => {
  if (e.target.tagName === "INPUT") return;
  if (e.key === "r" || e.key === "R") btnReset.click();
  if (e.key === "w" || e.key === "W") btnWire.click();
  if (e.key === "i" || e.key === "I") infoToggle.click();
  if (e.key === " ") {
    e.preventDefault();
    btnSpin.click();
  }
  if (e.key === "ArrowDown" || e.key === "j") {
    e.preventDefault();
    stepModel(1);
  }
  if (e.key === "ArrowUp" || e.key === "k") {
    e.preventDefault();
    stepModel(-1);
  }
});

// ---------------------------------------------------------------------------
// Navigation gizmo (on-screen widget)
// ---------------------------------------------------------------------------
const SVGNS = "http://www.w3.org/2000/svg";
const el = (name, attrs = {}) => {
  const n = document.createElementNS(SVGNS, name);
  for (const [k, v] of Object.entries(attrs)) n.setAttribute(k, v);
  return n;
};

function buildGizmo() {
  const cx = 60;
  const cy = 60;
  const R = 54; // outer ring radius
  const r = 27; // inner circle radius
  const pt = (rad, deg) => {
    const a = (deg * Math.PI) / 180;
    return [cx + rad * Math.cos(a), cy + rad * Math.sin(a)];
  };
  // Annular wedge between inner radius r and outer radius R over [a1, a2] deg.
  const wedge = (a1, a2) => {
    const [ix1, iy1] = pt(r, a1);
    const [ox1, oy1] = pt(R, a1);
    const [ox2, oy2] = pt(R, a2);
    const [ix2, iy2] = pt(r, a2);
    return `M${ix1},${iy1} L${ox1},${oy1} A${R},${R} 0 0 1 ${ox2},${oy2} L${ix2},${iy2} A${r},${r} 0 0 0 ${ix1},${iy1} Z`;
  };

  const svg = el("svg", { viewBox: "0 0 120 152", class: "gizmo-svg" });

  // Interactive button: an invisible hit path plus one or more glyph paths.
  const makeBtn = (hitPath, glyphs, title, onClick) => {
    const g = el("g", { class: "gz-btn" });
    const t = el("title");
    t.textContent = title;
    g.appendChild(t);
    g.appendChild(el("path", { class: "gz-fill", d: hitPath }));
    for (const gl of glyphs) g.appendChild(gl);
    g.addEventListener("click", onClick);
    svg.appendChild(g);
    return g;
  };

  const chevron = (pts) =>
    el("polyline", { class: "gz-glyph", points: pts, fill: "none" });

  // --- Bottom tab (drawn first so the ring overlaps it) ---
  svg.appendChild(
    el("rect", { class: "gz-line", x: 22, y: 104, width: 76, height: 40, rx: 12 })
  );
  svg.appendChild(el("line", { class: "gz-line", x1: 60, y1: 112, x2: 60, y2: 144 }));

  // Reset (recenter) button — circular arrow with a small cross.
  makeBtn(
    "M22 112 h38 v32 h-26 a12 12 0 0 1 -12 -12 Z",
    [
      el("path", {
        class: "gz-glyph",
        fill: "none",
        d: "M46 124 a8 8 0 1 0 2 5",
      }),
      el("polyline", { class: "gz-glyph", fill: "none", points: "48 121, 48 129, 40 129" }),
      el("line", { class: "gz-glyph", x1: 38, y1: 124, x2: 42, y2: 132 }),
      el("line", { class: "gz-glyph", x1: 42, y1: 124, x2: 38, y2: 132 }),
    ],
    "Reset view",
    resetView
  );

  // Cube button — cycles standard views (iso → front → right → top → back).
  makeBtn(
    "M60 112 h26 a12 12 0 0 1 12 12 v20 h-38 Z",
    [
      el("polygon", { class: "gz-glyph", fill: "none", points: "80 116, 90 122, 90 132, 80 138, 70 132, 70 122" }),
      el("polyline", { class: "gz-glyph", fill: "none", points: "70 122, 80 128, 90 122" }),
      el("line", { class: "gz-glyph", x1: 80, y1: 128, x2: 80, y2: 138 }),
    ],
    "Cycle standard views",
    cycleView
  );

  // --- Outer ring: four directional wedges (orbit) ---
  makeBtn(wedge(225, 315), [chevron("52 26, 60 18, 68 26")], "Tilt up", () => orbit(0, -22.5));
  makeBtn(wedge(45, 135), [chevron("52 94, 60 102, 68 94")], "Tilt down", () => orbit(0, 22.5));
  makeBtn(wedge(135, 225), [chevron("26 52, 18 60, 26 68")], "Rotate left", () => orbit(-22.5, 0));
  makeBtn(wedge(-45, 45), [chevron("94 52, 102 60, 94 68")], "Rotate right", () => orbit(22.5, 0));
  // Outer ring outline + diagonal segment dividers (on top, non-interactive)
  svg.appendChild(el("circle", { class: "gz-line", cx, cy, r: R, fill: "none" }));
  for (const deg of [45, 135, 225, 315]) {
    const [ix, iy] = pt(r, deg);
    const [ox, oy] = pt(R, deg);
    svg.appendChild(el("line", { class: "gz-line", x1: ix, y1: iy, x2: ox, y2: oy }));
  }

  // --- Inner circle: zoom in (top) / out (bottom) ---
  makeBtn(
    `M${cx - r},${cy} A${r},${r} 0 0 1 ${cx + r},${cy} Z`,
    [
      el("line", { class: "gz-glyph", x1: 60, y1: 40, x2: 60, y2: 52 }),
      el("line", { class: "gz-glyph", x1: 54, y1: 46, x2: 66, y2: 46 }),
    ],
    "Zoom in",
    () => zoom(0.8)
  );
  makeBtn(
    `M${cx - r},${cy} A${r},${r} 0 0 0 ${cx + r},${cy} Z`,
    [el("line", { class: "gz-glyph", x1: 54, y1: 74, x2: 66, y2: 74 })],
    "Zoom out",
    () => zoom(1.25)
  );
  // Inner circle outline + divider (on top, non-interactive)
  svg.appendChild(el("circle", { class: "gz-line", cx, cy, r, fill: "none" }));
  svg.appendChild(el("line", { class: "gz-line", x1: cx - r, y1: cy, x2: cx + r, y2: cy }));

  const mount = document.getElementById("gizmo");
  mount.appendChild(svg);
}


// ---------------------------------------------------------------------------
// Dev mode (`scad-tools dev`): live updates over Server-Sent Events
// ---------------------------------------------------------------------------
let devMode = false;
let follow = true; // jump to whichever model you just edited
const devPanel = document.getElementById("dev-panel");
const devErrors = document.getElementById("dev-errors");
const toastEl = document.getElementById("toast");
let tests = new Map();
let toastTimer = null;

function toast(text, kind = "ok") {
  toastEl.textContent = text;
  toastEl.className = `toast ${kind}`;
  toastEl.hidden = false;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => (toastEl.hidden = true), 2500);
}

function renderDevErrors() {
  const m = currentModel && byName.get(currentModel.name);
  const lines = m ? [...(m.status === "error" ? m.diagnostics || [] : (m.diagnostics || []).filter((l) => !l.startsWith("ECHO:"))), ...(m.lint || [])] : [];
  devErrors.hidden = !lines.length;
  if (!lines.length) return;
  devErrors.innerHTML = "";
  const h = document.createElement("div");
  h.className = "dev-errors-title";
  h.textContent = m.status === "error"
    ? (currentMesh ? "Render failed: showing the last good mesh" : "Render failed")
    : "Warnings";
  devErrors.appendChild(h);
  const pre = document.createElement("pre");
  pre.textContent = lines.join("\n");
  devErrors.appendChild(pre);
}

function renderTests() {
  const all = [...tests.values()];
  const failing = all.filter((t) => t.status === "fail");
  const running = all.some((t) => t.status === "running" || t.status === "pending");
  const summary = document.getElementById("dev-tests-summary");
  summary.className = failing.length ? "fail" : "pass";
  summary.textContent = !all.length
    ? "No tests"
    : failing.length
      ? `✗ ${failing.length}/${all.length} tests failing`
      : `✓ ${all.length} tests passing${running ? "…" : ""}`;
  const list = document.getElementById("dev-tests-list");
  list.innerHTML = "";
  for (const t of failing) {
    const li = document.createElement("li");
    li.textContent = `${t.name}\n${t.problems.join("\n")}`;
    list.appendChild(li);
  }
}

function onModelEvent(ev) {
  const m = byName.get(ev.name);
  if (!m) return;
  const prevStl = m.stl;
  Object.assign(m, ev);
  setStatus(m);
  if (m._el) setThumb(m._el, m);
  const isCurrent = currentModel && currentModel.name === m.name;
  if (ev.status === "ok" && ev.stl && ev.stl !== prevStl) {
    if (isCurrent) {
      loadModel(m, { keepCamera: true });
    } else if (follow && m._everLoaded) {
      selectModel(m);
    }
    m._everLoaded = true;
    if (!ev.cached && (isCurrent || follow)) toast(`✓ ${m.title} rendered in ${ev.seconds}s`);
  } else if (ev.status === "ok") {
    m._everLoaded = true;
  } else if (ev.status === "error" && follow && !isCurrent && m._everLoaded) {
    selectModel(m);
  }
  if (ev.status === "error") toast(`✗ ${m.title}: render failed`, "error");
  if (currentModel && currentModel.name === m.name) renderDevErrors();
}

function connectEvents() {
  const source = new EventSource("events");
  let wasDown = false;
  source.onopen = () => {
    document.getElementById("dev-conn").className = "live";
    document.getElementById("dev-conn").textContent = "● live";
    if (wasDown) refreshManifest(); // resync whatever happened while away
  };
  source.onerror = () => {
    wasDown = true;
    document.getElementById("dev-conn").className = "down";
    document.getElementById("dev-conn").textContent = "● reconnecting…";
  };
  source.onmessage = (msg) => {
    const ev = JSON.parse(msg.data);
    if (ev.type === "model") onModelEvent(ev);
    else if (ev.type === "test") {
      tests.set(ev.name, ev);
      renderTests();
    } else if (ev.type === "manifest") refreshManifest();
  };
}

async function refreshManifest() {
  const manifest = await fetchManifest();
  if (!manifest) return;
  applyManifest(manifest, { keepSelection: true });
}

function initDev(manifest) {
  devMode = true;
  devPanel.hidden = false;
  document.body.classList.add("dev");
  document.getElementById("generated").textContent = "scad-tools dev";
  const followBox = document.getElementById("dev-follow");
  followBox.checked = follow;
  followBox.addEventListener("change", () => (follow = followBox.checked));
  document.getElementById("dev-tests-summary").addEventListener("click", () =>
    document.getElementById("dev-tests-list").classList.toggle("open")
  );
  for (const m of manifest.models) if (m.status === "ok") m._everLoaded = true;
  connectEvents();
}

// ---------------------------------------------------------------------------
// Bootstrap
// ---------------------------------------------------------------------------
async function fetchManifest() {
  try {
    const res = await fetch("manifest.json", { cache: "no-cache" });
    return await res.json();
  } catch (err) {
    console.error("Failed to load manifest", err);
    return null;
  }
}

function applyManifest(manifest, { keepSelection = false } = {}) {
  models = manifest.models || [];
  if (manifest.tests) {
    tests = new Map(manifest.tests.map((t) => [t.name, t]));
    renderTests();
  }
  emptyEl.hidden = models.length > 0;
  buildList(models);
  if (!models.length) return;

  const keep = keepSelection && currentModel && byName.get(currentModel.name);
  if (keep) {
    keep._el.classList.add("active");
    activeEl = keep._el;
    currentModel = keep;
    if (devMode) renderDevErrors();
    return;
  }
  // Open model from hash, else the first one that has a mesh
  const wanted = decodeURIComponent(location.hash.slice(1));
  const target = byName.get(wanted) || models.find((m) => m.mesh || m.stl) || models[0];
  selectModel(target);
}

async function init() {
  const manifest = await fetchManifest();
  if (!manifest) {
    emptyEl.hidden = false;
    return;
  }

  if (manifest.repo) {
    const link = document.getElementById("repo-link");
    link.href = `https://github.com/${manifest.repo}`;
  }
  if (manifest.generated) {
    document.getElementById("generated").textContent =
      "Built " + new Date(manifest.generated).toLocaleString();
  }
  // Start fetching the Draco decoder while the manifest is applied
  if ((manifest.models || []).some((m) => m.mesh)) getDracoLoader();
  if (manifest.dev) initDev(manifest);
  applyManifest(manifest);
}

window.addEventListener("hashchange", () => {
  const m = byName.get(decodeURIComponent(location.hash.slice(1)));
  if (m && (!currentModel || m.name !== currentModel.name)) selectModel(m);
});

buildGizmo();
init();
