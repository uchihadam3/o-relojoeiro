// Renderer, post-processing, camera rig and input.
const isTouch = matchMedia('(pointer: coarse)').matches || ('ontouchstart' in window && navigator.maxTouchPoints > 0);
const Eng = (() => {
  const canvas = document.getElementById('gl');
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: !isTouch, powerPreference: 'high-performance' });
  renderer.setClearColor(0x050508);
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.45;
  const scene = new THREE.Scene();
  scene.fog = new THREE.FogExp2(0x0a0812, 0.018);
  const camera = new THREE.PerspectiveCamera(38, 1, 0.5, 200);

  const Final = {
    uniforms: { tDiffuse: { value: null }, uTime: { value: 0 }, uSat: { value: 1 }, uFlash: { value: 0 }, uAberr: { value: 0.0025 }, uGrain: { value: 0.045 }, uSlow: { value: 0 }, uVig: { value: 0.9 }, uLow: { value: 0 } },
    vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.0);}',
    fragmentShader: `uniform sampler2D tDiffuse;uniform float uTime,uSat,uFlash,uAberr,uGrain,uSlow,uVig,uLow;varying vec2 vUv;
      float rnd(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}
      void main(){vec2 uv=vUv;vec2 d=uv-0.5;float r=dot(d,d);
        vec2 off=d*(uAberr+uSlow*0.006+uFlash*0.01)*(0.4+r*3.0);
        vec3 c=vec3(texture2D(tDiffuse,uv+off).r,texture2D(tDiffuse,uv).g,texture2D(tDiffuse,uv-off).b);
        float l=dot(c,vec3(0.299,0.587,0.114));
        c=mix(vec3(l),c,uSat);
        vec3 gold=vec3(l)*vec3(1.28,1.02,0.66)+vec3(0.015,0.01,0.0);
        c=mix(c,gold,uSlow*0.7);
        c=mix(c,c*vec3(0.92,0.97,1.08),0.35);
        c+=vec3(0.55,0.0,0.02)*uFlash*(0.15+r*2.6);
        c+=vec3(0.35,0.0,0.0)*uLow*smoothstep(0.12,0.5,r);
        c*=1.0-uVig*r*1.35;
        c+=(rnd(uv*vec2(1731.0,977.0)+fract(uTime))-0.5)*uGrain;
        gl_FragColor=vec4(c,1.0);}`
  };
  let composer, bloom, final;
  function buildComposer() {
    composer = new THREE.EffectComposer(renderer);
    composer.addPass(new THREE.RenderPass(scene, camera));
    bloom = new THREE.UnrealBloomPass(new THREE.Vector2(256, 256), 0.85, 0.55, 0.72);
    composer.addPass(bloom);
    final = new THREE.ShaderPass(Final);
    composer.addPass(final);
  }
  buildComposer();

  const Q = { high: { pr: Math.min(devicePixelRatio, 2), shadow: 2048, bloom: true, label: 'Alta' }, low: { pr: Math.min(devicePixelRatio, 1.25), shadow: 1024, bloom: true, label: 'Leve' } };
  let quality = isTouch ? 'low' : 'high';
  function setQuality(q) {
    quality = q; const c = Q[q];
    renderer.setPixelRatio(c.pr); resize();
  }
  function resize() {
    const w = innerWidth, h = innerHeight;
    renderer.setSize(w, h, false); composer.setSize(w, h);
    const pr = renderer.getPixelRatio();
    bloom.setSize(Math.floor(w * pr * 0.5), Math.floor(h * pr * 0.5));
    camera.aspect = w / h; camera.updateProjectionMatrix();
  }
  addEventListener('resize', resize);
  setQuality(quality);

  // ---------- camera rig ----------
  const modes = [
    { name: 'Tática 3/4', pitch: 57, dist: 23, fov: 36, look: 0.3, note: 'Recomendada · leitura total da sala e do combate' },
    { name: 'Top-down clássica', pitch: 82, dist: 26, fov: 34, look: 0.34, note: 'Visão de cima · estilo shooter arcade' },
    { name: 'Cinemática baixa', pitch: 40, dist: 16.5, fov: 42, look: 0.22, note: 'Mais perto e dramática · menos visão' }
  ];
  const Cam = {
    mode: 0, modes, focus: new THREE.Vector3(), cur: new THREE.Vector3(0, 20, 20), curLook: new THREE.Vector3(),
    zoom: 1, zoomT: 1, trauma: 0, override: null, overrideW: 0, cine: null, yaw: 0, pitchAdd: 0, pitchAddT: 0,
    shake(a) { this.trauma = Math.min(1, this.trauma + a); },
    update(dt, target, aimOff) {
      const m = modes[this.mode];
      this.zoom += (this.zoomT - this.zoom) * Math.min(1, dt * 5);
      this.pitchAdd += (this.pitchAddT - this.pitchAdd) * Math.min(1, dt * 4);
      if (this.cine) {
        this.cur.lerp(this.cine.pos, Math.min(1, dt * (this.cine.k || 2)));
        this.curLook.lerp(this.cine.look, Math.min(1, dt * (this.cine.k || 2)));
        camera.fov += ((this.cine.fov || 34) - camera.fov) * Math.min(1, dt * 2);
      } else {
        const f = new THREE.Vector3(THREE.MathUtils.clamp(target.x + aimOff.x * m.look, -12, 12), 0.8, THREE.MathUtils.clamp(target.z + aimOff.z * m.look, -9, this.mode === 1 ? 10 : 9.5));
        if (this.override) f.lerp(this.override, this.overrideW);
        this.focus.lerp(f, Math.min(1, dt * 7));
        const portrait = camera.aspect < 1 ? 1.45 : camera.aspect < 1.4 ? 1.15 : 1;
        const p = THREE.MathUtils.degToRad(m.pitch + this.pitchAdd), d = m.dist * this.zoom * portrait;
        const pos = new THREE.Vector3(this.focus.x + Math.sin(this.yaw) * Math.cos(p) * d, this.focus.y + Math.sin(p) * d, this.focus.z + Math.cos(this.yaw) * Math.cos(p) * d);
        this.cur.lerp(pos, Math.min(1, dt * 9));
        this.curLook.lerp(this.focus, Math.min(1, dt * 12));
        camera.fov += (m.fov - camera.fov) * Math.min(1, dt * 3);
      }
      this.trauma = Math.max(0, this.trauma - dt * 1.7);
      const s = this.trauma * this.trauma, t = performance.now() * 0.001;
      camera.position.copy(this.cur);
      camera.position.x += s * 0.9 * Math.sin(t * 61.3); camera.position.y += s * 0.6 * Math.sin(t * 47.1 + 1); camera.position.z += s * 0.9 * Math.sin(t * 53.7 + 2);
      camera.lookAt(this.curLook);
      camera.rotateZ(s * 0.05 * Math.sin(t * 37));
      camera.updateProjectionMatrix();
    },
    snap() { this.cine = null; }
  };

  // ---------- input ----------
  const Input = {
    keys: {}, mx: innerWidth / 2, my: innerHeight / 2, mdown: false, usingMouse: !isTouch,
    move: new THREE.Vector2(), aim: new THREE.Vector2(), aimActive: false, fire: false, aimWorld: new THREE.Vector3(), mouseValid: false,
    presses: new Set(), pad: null, holdSkip: false,
    press(n) { this.presses.add(n); }, take(n) { const h = this.presses.has(n); this.presses.delete(n); return h; }, clear() { this.presses.clear(); }
  };
  addEventListener('keydown', e => {
    if (e.repeat) { if (e.code === 'Space' || e.code === 'Enter') Input.holdSkip = true; return; }
    Input.keys[e.code] = true;
    const map = { Space: 'roll', ShiftLeft: 'roll', KeyF: 'fu', KeyE: 'fu', KeyQ: 'time', KeyR: 'reload', KeyC: 'cam', Escape: 'pause', KeyP: 'pause' };
    if (map[e.code]) { Input.press(map[e.code]); e.preventDefault(); }
    if (e.code === 'Space' || e.code === 'Enter' || e.code === 'Escape') Input.holdSkip = true;
  });
  addEventListener('keyup', e => { Input.keys[e.code] = false; if (e.code === 'Space' || e.code === 'Enter' || e.code === 'Escape') Input.holdSkip = false; });
  canvas.addEventListener('mousemove', e => { Input.mx = e.clientX; Input.my = e.clientY; Input.usingMouse = true; Input.mouseValid = true; });
  canvas.addEventListener('mousedown', e => { if (e.button === 0) Input.mdown = true; if (e.button === 2) Input.press('fu'); Input.usingMouse = true; });
  addEventListener('mouseup', e => { if (e.button === 0) Input.mdown = false; });
  canvas.addEventListener('contextmenu', e => e.preventDefault());
  addEventListener('blur', () => { Input.keys = {}; Input.mdown = false; });

  // touch sticks
  const sL = document.getElementById('stickL'), sR = document.getElementById('stickR');
  const T = { L: null, R: null };
  function setStick(el, st) {
    if (!st) { el.classList.remove('on'); return; }
    el.classList.add('on'); el.style.left = st.ox + 'px'; el.style.top = st.oy + 'px';
    const k = el.firstElementChild; k.style.transform = `translate(${st.dx * 46}px,${st.dy * 46}px)`;
  }
  function tstart(e) {
    for (const t of e.changedTouches) {
      if (t.target.closest && t.target.closest('.tb,#pauseBtn')) continue;
      const left = t.clientX < innerWidth * 0.45;
      const s = { id: t.identifier, ox: t.clientX, oy: t.clientY, dx: 0, dy: 0 };
      if (left && !T.L) T.L = s; else if (!left && !T.R) T.R = s;
    }
    Input.usingMouse = false;
  }
  function tmove(e) {
    for (const t of e.changedTouches) for (const k of ['L', 'R']) {
      const s = T[k]; if (!s || s.id !== t.identifier) continue;
      let dx = (t.clientX - s.ox) / 56, dy = (t.clientY - s.oy) / 56; const m = Math.hypot(dx, dy);
      if (m > 1) { if (k === 'L' && m > 1.6) { s.ox += (dx / m) * (m - 1.6) * 56; s.oy += (dy / m) * (m - 1.6) * 56; } dx /= m; dy /= m; }
      s.dx = dx; s.dy = dy;
    }
  }
  function tend(e) { for (const t of e.changedTouches) for (const k of ['L', 'R']) if (T[k] && T[k].id === t.identifier) T[k] = null; }
  const tl = document.getElementById('touch');
  for (const el of [tl, canvas]) {
    el.addEventListener('touchstart', e => { tstart(e); if (e.target === canvas || e.target === tl) e.preventDefault(); }, { passive: false });
    el.addEventListener('touchmove', e => { tmove(e); e.preventDefault(); }, { passive: false });
    el.addEventListener('touchend', tend); el.addEventListener('touchcancel', tend);
  }
  const bind = (id, n) => { const b = document.getElementById(id); b.addEventListener('touchstart', e => { e.preventDefault(); e.stopPropagation(); Input.press(n); b.classList.add('dn'); }, { passive: false }); b.addEventListener('touchend', () => b.classList.remove('dn')); b.addEventListener('mousedown', e => { e.stopPropagation(); Input.press(n); }); };
  bind('bFu', 'fu'); bind('bRoll', 'roll'); bind('bTime', 'time');

  const ray = new THREE.Raycaster(), plane = new THREE.Plane(new THREE.Vector3(0, 1, 0), -1.1), ndc = new THREE.Vector2();
  let padPrev = {};
  function pollInput() {
    const k = Input.keys;
    let mx = (k.KeyD || k.ArrowRight ? 1 : 0) - (k.KeyA || k.ArrowLeft ? 1 : 0), mz = (k.KeyS || k.ArrowDown ? 1 : 0) - (k.KeyW || k.ArrowUp ? 1 : 0);
    Input.fire = Input.mdown; Input.aimActive = false;
    if (T.L) { mx = T.L.dx; mz = T.L.dy; }
    if (T.R) { const m = Math.hypot(T.R.dx, T.R.dy); if (m > 0.2) { Input.aim.set(T.R.dx / m, T.R.dy / m); Input.aimActive = true; Input.fire = m > 0.55; } }
    setStick(sL, T.L); setStick(sR, T.R);
    // gamepad
    const pads = navigator.getGamepads ? navigator.getGamepads() : [];
    const gp = pads && [...pads].find(p => p && p.connected);
    if (gp) {
      const dz = v => Math.abs(v) < 0.18 ? 0 : v;
      const lx = dz(gp.axes[0]), ly = dz(gp.axes[1]), rx = dz(gp.axes[2] || 0), ry = dz(gp.axes[3] || 0);
      if (lx || ly) { mx = lx; mz = ly; Input.usingMouse = false; }
      if (Math.hypot(rx, ry) > 0.3) { const m = Math.hypot(rx, ry); Input.aim.set(rx / m, ry / m); Input.aimActive = true; Input.usingMouse = false; }
      const b = i => gp.buttons[i] && (gp.buttons[i].pressed || gp.buttons[i].value > 0.5);
      if (b(7)) Input.fire = true;
      const edge = (i, n) => { if (b(i) && !padPrev[i]) Input.press(n); padPrev[i] = b(i); };
      edge(0, 'roll'); edge(2, 'fu'); edge(1, 'fu'); edge(4, 'time'); edge(6, 'time'); edge(3, 'reload'); edge(9, 'pause'); edge(8, 'cam');
      Input.holdSkip = Input.holdSkip || b(0);
    }
    const ml = Math.hypot(mx, mz); if (ml > 1) { mx /= ml; mz /= ml; }
    // rotate by camera yaw so "up" on screen is always forward
    const cy = Math.cos(Cam.yaw), sy = Math.sin(Cam.yaw);
    Input.move.set(mx * cy + mz * sy, -mx * sy + mz * cy);
    if (Input.aimActive) { const ax = Input.aim.x, az = Input.aim.y; Input.aim.set(ax * cy + az * sy, -ax * sy + az * cy); }
    if (Input.usingMouse && Input.mouseValid) {
      ndc.set((Input.mx / innerWidth) * 2 - 1, -(Input.my / innerHeight) * 2 + 1);
      ray.setFromCamera(ndc, camera); ray.ray.intersectPlane(plane, Input.aimWorld);
    }
  }

  function render(t) { final.uniforms.uTime.value = t; composer.render(); }
  return { renderer, scene, camera, Cam, Input, pollInput, render, setQuality, get quality() { return quality; }, Q, final, bloom, resize };
})();
