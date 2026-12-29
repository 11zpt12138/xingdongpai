import * as THREE from 'three';
import { GLTFLoader } from './js/GLTFLoader.js';

const ANGLE_NAMES = ['正面 45°', '正面', '背面'];
const ANGLE_TAGS = ['45°', '0°', '180°'];
const ANGLE_KEYS = ['45', '0', '180'];

function makeShadowTexture() {
  const c = document.createElement('canvas');
  c.width = c.height = 128;
  const ctx = c.getContext('2d');
  const g = ctx.createRadialGradient(64, 64, 4, 64, 64, 64);
  g.addColorStop(0, 'rgba(0,0,0,0.28)');
  g.addColorStop(0.55, 'rgba(0,0,0,0.13)');
  g.addColorStop(1, 'rgba(0,0,0,0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 128, 128);
  return new THREE.CanvasTexture(c);
}

export function createMannequinPlayer(options) {
  const opts = Object.assign({
    canvas: null,
    container: null,
    glbUrl: './assets/mannequin_all.glb',
    indexUrl: './exercises_index.json',
    exerciseId: 'e003',
    angle: 0,
    autoPlay: true,
    pixelRatioMax: 2,
  }, options || {});

  const canvas = opts.canvas;
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: false, powerPreference: 'high-performance' });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, opts.pixelRatioMax));
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.05;

  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0xf3f3f1);
  scene.add(new THREE.HemisphereLight(0xffffff, 0xc4c6cb, 0.85));
  const key = new THREE.DirectionalLight(0xffffff, 2.35); key.position.set(2.6, 4.0, 3.2); scene.add(key);
  const rim = new THREE.DirectionalLight(0xffffff, 1.15); rim.position.set(-2.8, 3.0, -2.8); scene.add(rim);
  const fill = new THREE.DirectionalLight(0xffffff, 0.55); fill.position.set(-2.2, 1.5, 2.5); scene.add(fill);

  const floor = new THREE.Mesh(new THREE.CircleGeometry(4.5, 48), new THREE.MeshStandardMaterial({ color: 0xf3f3f1, roughness: 1, metalness: 0 }));
  floor.rotation.x = -Math.PI / 2;
  scene.add(floor);

  const shadow = new THREE.Mesh(
    new THREE.PlaneGeometry(1.7, 2.3),
    new THREE.MeshBasicMaterial({ map: makeShadowTexture(), transparent: true, depthWrite: false })
  );
  shadow.rotation.x = -Math.PI / 2;
  shadow.position.set(0, 0.004, 0);
  scene.add(shadow);

  const camera = new THREE.PerspectiveCamera(31, 1, 0.05, 40);

  let model = null, mixer = null, bodyMesh = null, shortsMesh = null;
  const clipsByName = new Map();
  let exercises = [];
  const exById = new Map();
  let currentEx = null, currentAction = null, camMode = 'stand';
  let viewIdx = Math.max(0, Math.min(2, Number(opts.angle) || 0));
  let playing = opts.autoPlay, speed = 1, progress = 0;
  let orbitAz = 0, orbitEl = 0;
  let lastTime = performance.now();
  let fpsFrames = 0, fpsClock = lastTime, fpsValue = 0;
  let disposed = false, visible = true;
  let dirty = true;
  const listeners = new Set();

  function emitChange() {
    const st = getState();
    for (const fn of listeners) { try { fn(st); } catch (_) {} }
  }

  function applyCamera() {
    const V3 = (x = 0, y = 0, z = 0) => new THREE.Vector3(x, y, z);
    let pos, tgt;
    if (camMode === 'stand') {
      const p = [{ az: 42, el: 8, d: 3.75, ty: 0.92 }, { az: 0, el: 6, d: 3.65, ty: 0.92 }, { az: 180, el: 8, d: 3.75, ty: 0.92 }][viewIdx];
      const az = (p.az * Math.PI / 180) + orbitAz, el = (p.el * Math.PI / 180) + orbitEl;
      tgt = V3(0, p.ty, 0);
      pos = V3(Math.sin(az) * p.d * Math.cos(el), p.ty + Math.sin(el) * p.d, Math.cos(az) * p.d * Math.cos(el));
    } else if (camMode === 'hang') {
      const p = [{ az: 38, d: 4.9 }, { az: 0, d: 4.7 }, { az: 180, d: 4.9 }][viewIdx];
      const az = (p.az * Math.PI / 180) + orbitAz;
      tgt = V3(0, 1.32, 0);
      const r = p.d * Math.cos(orbitEl);
      pos = V3(Math.sin(az) * r, 1.55 + Math.sin(orbitEl) * p.d, Math.cos(az) * r);
    } else if (camMode === 'sit') {
      const p = [{ az: 40, d: 3.9 }, { az: 0, d: 3.8 }, { az: 180, d: 3.9 }][viewIdx];
      const az = (p.az * Math.PI / 180) + orbitAz;
      tgt = V3(0, 0.95, 0);
      pos = V3(Math.sin(az) * p.d * Math.cos(orbitEl), 1.28 + Math.sin(orbitEl) * p.d, Math.cos(az) * p.d * Math.cos(orbitEl));
    } else if (camMode === 'lieBench') {
      const presets = [
        { p: [2.9, 2.35, 2.9], t: [0, 0.46, 0.05] },
        { p: [4.15, 1.15, 0.05], t: [0, 0.48, 0.05] },
        { p: [-2.9, 2.25, -2.85], t: [0, 0.46, 0.05] },
      ];
      pos = V3(...presets[viewIdx].p); tgt = V3(...presets[viewIdx].t);
      if (orbitAz || orbitEl) orbitAround(pos, tgt, orbitAz, orbitEl);
    } else {
      const presets = [
        { p: [2.5, 1.65, 2.5], t: [0, 0.26, 0] },
        { p: [3.8, 0.85, 0.05], t: [0, 0.26, 0] },
        { p: [-2.5, 1.65, -2.5], t: [0, 0.26, 0] },
      ];
      pos = V3(...presets[viewIdx].p); tgt = V3(...presets[viewIdx].t);
      if (orbitAz || orbitEl) orbitAround(pos, tgt, orbitAz, orbitEl);
    }
    const needW = (camMode === 'lieBench' || camMode === 'lieFloor') ? 2.05 : (camMode === 'hang' ? 1.15 : 1.45);
    const curD = pos.distanceTo(tgt);
    const minD = needW / (2 * Math.tan(camera.fov * Math.PI / 360) * Math.max(0.2, camera.aspect));
    if (curD < minD) pos.sub(tgt).multiplyScalar(minD / curD).add(tgt);
    camera.position.copy(pos);
    camera.up.set(0, 1, 0);
    camera.lookAt(tgt);
  }

  function orbitAround(pos, tgt, dAz, dEl) {
    const off = pos.clone().sub(tgt);
    const r = off.length();
    let theta = Math.atan2(off.x, off.z) + dAz;
    let phi = Math.acos(Math.min(1, Math.max(-1, off.y / r))) - dEl;
    phi = Math.min(Math.PI - 0.2, Math.max(0.2, phi));
    pos.set(r * Math.sin(phi) * Math.sin(theta), r * Math.cos(phi), r * Math.sin(phi) * Math.cos(theta)).add(tgt);
  }

  function updateShadowScale() {
    if (camMode === 'lieBench') { shadow.scale.set(0.9, 1.35, 1); shadow.position.set(0, 0.004, 0.05); }
    else if (camMode === 'lieFloor') { shadow.scale.set(1.0, 1.3, 1); shadow.position.set(0, 0.004, -0.05); }
    else { shadow.scale.set(1, 1, 1); shadow.position.set(0, 0.004, 0); }
  }

  function resize() {
    const c = canvas;
    const w = c.clientWidth || (c.parentElement && c.parentElement.clientWidth) || 360;
    const h = c.clientHeight || (c.parentElement && c.parentElement.clientHeight) || 436;
    if (w < 2 || h < 2) return;
    renderer.setSize(w, h, false);
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
    applyCamera();
    dirty = true;
  }
  window.addEventListener('resize', resize);
  let resizeObs = null;
  if (window.ResizeObserver) { resizeObs = new ResizeObserver(resize); resizeObs.observe(canvas); }

  const propRootNames = ['BenchGroup', 'DumbbellL', 'DumbbellR', 'Barbell', 'PullupRig', 'LatBar'];
  const propRootNodes = [];
  function syncPropVisibility() {
    for (const n of propRootNodes) n.visible = n.scale.x > 0.1;
  }

  function renderOnce() {
    if (!model) return;
    syncPropVisibility();
    applyCamera();
    renderer.render(scene, camera);
    dirty = false;
  }

  function frame(now) {
    if (disposed) return;
    requestAnimationFrame(frame);
    const dt = Math.min(0.05, Math.max(0, (now - lastTime) / 1000));
    lastTime = now;
    if (!visible || !model || !mixer) return;
    if (playing) {
      mixer.update(dt * speed);
      const dur = currentAction.getClip().duration || 2.4;
      progress = (currentAction.time % dur) / dur;
      dirty = true;
      if (Math.floor(now / 100) !== Math.floor((now - dt * 1000) / 100)) emitChange();
    }
    fpsFrames++;
    if (now - fpsClock >= 600) {
      fpsValue = Math.round((fpsFrames * 1000) / (now - fpsClock));
      fpsFrames = 0; fpsClock = now;
    }
    if (dirty) renderOnce();
  }

  function setAngle(a) {
    if (typeof a === 'string') {
      const i = ANGLE_KEYS.indexOf(a);
      viewIdx = i >= 0 ? i : (a === '180' ? 2 : Math.max(0, Math.min(2, parseInt(a, 10) || 0)));
      if (a === '0') viewIdx = 1;
      if (a === '180') viewIdx = 2;
      if (a === '45') viewIdx = 0;
    } else {
      viewIdx = Math.max(0, Math.min(2, Number(a) || 0));
    }
    orbitAz = 0; orbitEl = 0;
    applyCamera();
    renderOnce();
    emitChange();
    return ANGLE_KEYS[viewIdx];
  }

  function setProgress(p01) {
    if (!currentAction) return;
    const p = Math.max(0, Math.min(1, Number(p01) || 0));
    progress = p;
    const dur = currentAction.getClip().duration || 2.4;
    currentAction.time = p * dur;
    if (mixer) mixer.update(1e-5);
    renderOnce();
    emitChange();
  }

  function setSpeed(s) {
    speed = Math.max(0.05, Math.min(5, Number(s) || 1));
    emitChange();
  }

  function play() { playing = true; lastTime = performance.now(); emitChange(); }
  function pause() { playing = false; emitChange(); }
  function togglePlay() { playing ? pause() : play(); return playing; }

  function setExercise(idOrClip) {
    if (!mixer) return false;
    let ex = exById.get(idOrClip) || exercises[Number(idOrClip)] || null;
    const clipName = ex ? ex.clip : String(idOrClip);
    const clip = clipsByName.get(clipName);
    if (!clip) return false;
    mixer.stopAllAction();
    mixer.uncacheRoot(model);
    currentAction = mixer.clipAction(clip);
    currentAction.reset();
    currentAction.setLoop(THREE.LoopRepeat, Infinity);
    currentAction.clampWhenFinished = false;
    currentAction.enabled = true;
    currentAction.setEffectiveWeight(1);
    currentAction.play();
    currentEx = ex || { id: clipName, name: clipName, group: '', camMode: 'stand' };
    camMode = currentEx.camMode || 'stand';
    progress = 0;
    orbitAz = 0; orbitEl = 0;
    mixer.update(1e-5);
    currentAction.time = 0;
    mixer.update(1e-6);
    updateShadowScale();
    applyCamera();
    renderOnce();
    emitChange();
    return true;
  }

  // 拖拽转视角 + 双击回到预设角度
  let dragging = false, lx = 0, ly = 0;
  canvas.addEventListener('pointerdown', e => {
    dragging = true; lx = e.clientX; ly = e.clientY;
    try { canvas.setPointerCapture(e.pointerId); } catch (_) {}
  });
  canvas.addEventListener('pointermove', e => {
    if (!dragging) return;
    orbitAz -= (e.clientX - lx) * 0.007;
    orbitEl = Math.max(-0.55, Math.min(0.65, orbitEl + (e.clientY - ly) * 0.005));
    lx = e.clientX; ly = e.clientY;
    applyCamera(); renderOnce();
  });
  const endDrag = () => { dragging = false; };
  canvas.addEventListener('pointerup', endDrag);
  canvas.addEventListener('pointercancel', endDrag);
  canvas.addEventListener('dblclick', () => { orbitAz = 0; orbitEl = 0; applyCamera(); renderOnce(); });
  document.addEventListener('visibilitychange', () => { visible = !document.hidden; lastTime = performance.now(); });

  function getState() {
    return {
      ready: !!model,
      exerciseId: currentEx ? currentEx.id : null,
      exerciseName: currentEx ? currentEx.name : '',
      playing, speed, progress,
      angle: ANGLE_KEYS[viewIdx],
      angleLabel: ANGLE_NAMES[viewIdx],
      angleTag: ANGLE_TAGS[viewIdx],
      camMode,
      fps: fpsValue,
      drawCalls: renderer.info.render.calls,
      triangles: renderer.info.render.triangles,
    };
  }

  const ready = (async () => {
    const loader = new GLTFLoader();
    const [gltf, idx] = await Promise.all([
      loader.loadAsync(opts.glbUrl),
      opts.indexUrl ? fetch(opts.indexUrl).then(r => (r.ok ? r.json() : null)).catch(() => null) : Promise.resolve(null),
    ]);
    model = gltf.scene;
    model.traverse(o => { if (o.isSkinnedMesh) o.frustumCulled = false; });
    bodyMesh = model.getObjectByName('BodyMesh');
    shortsMesh = model.getObjectByName('ShortsMesh');
    for (const n of propRootNames) { const o = model.getObjectByName(n); if (o) propRootNodes.push(o); }
    model.traverse(o => { if (o.name.startsWith('HL_')) propRootNodes.push(o); });
    scene.add(model);

    for (const c of gltf.animations) clipsByName.set(c.name, c);
    exercises = (idx && idx.length) ? idx : ((gltf.parser.json.asset.extras || {}).exercises || []);
    for (const ex of exercises) exById.set(ex.id, ex);

    mixer = new THREE.AnimationMixer(model);
    resize();
    setAngle(viewIdx);
    setExercise(opts.exerciseId || (exercises[0] && exercises[0].id));
    requestAnimationFrame(frame);
    return api;
  })();

  const api = {
    ready,
    setExercise, play, pause, togglePlay, setSpeed, setProgress, setAngle,
    getState,
    getExercises: () => exercises.slice(),
    onChange: fn => { listeners.add(fn); return () => listeners.delete(fn); },
    dispose: () => {
      disposed = true;
      window.removeEventListener('resize', resize);
      if (resizeObs) resizeObs.disconnect();
      if (mixer) mixer.stopAllAction();
      renderer.dispose();
    },
    _internal: { THREE, scene, camera, renderer, getModel: () => model, getMixer: () => mixer, bodyMesh: () => bodyMesh, clipsByName },
  };
  return api;
}
