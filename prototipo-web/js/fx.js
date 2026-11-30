// Particles, tracers, enemy rounds, shells, decals, muzzle flashes and the diegetic HUD ring.
const FX = (() => {
  const { scene } = Eng;
  const tex = World.dotTex;
  function pointsSystem(N, additive, size) {
    const pos = new Float32Array(N * 3), col = new Float32Array(N * 3);
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(pos, 3)); g.setAttribute('color', new THREE.BufferAttribute(col, 3));
    const m = new THREE.PointsMaterial({ size, map: tex, vertexColors: true, transparent: true, depthWrite: false, blending: additive ? THREE.AdditiveBlending : THREE.NormalBlending, alphaTest: additive ? 0 : 0.05 });
    m.toneMapped = !additive;
    const pts = new THREE.Points(g, m); pts.frustumCulled = false; scene.add(pts);
    const P = []; for (let i = 0; i < N; i++) { P.push({ life: 0, max: 1, x: 0, y: -99, z: 0, vx: 0, vy: 0, vz: 0, g: 0, dr: 0, r: 1, gg: 1, b: 1 }); pos[i * 3 + 1] = -99; }
    let head = 0;
    return {
      spawn(o) { const p = P[head]; head = (head + 1) % N; Object.assign(p, o); p.life = p.max = o.life || 0.5; },
      update(dt) {
        for (let i = 0; i < N; i++) {
          const p = P[i]; if (p.life <= 0) continue;
          p.life -= dt; const k = Math.max(0, p.life / p.max);
          p.vy -= p.g * dt; const d = Math.max(0, 1 - p.dr * dt); p.vx *= d; p.vy *= d; p.vz *= d;
          p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt;
          if (p.y < 0.03) { p.y = 0.03; p.vy *= -0.25; p.vx *= 0.5; p.vz *= 0.5; if (p.stick) p.life = Math.min(p.life, 0.05); }
          pos[i * 3] = p.x; pos[i * 3 + 1] = p.life > 0 ? p.y : -99; pos[i * 3 + 2] = p.z;
          const f = additive ? k : 1; col[i * 3] = p.r * f; col[i * 3 + 1] = p.gg * f; col[i * 3 + 2] = p.b * f;
        }
        g.attributes.position.needsUpdate = true; g.attributes.color.needsUpdate = true;
      }
    };
  }
  const glow = pointsSystem(isTouch ? 400 : 700, true, 0.13);
  const blood = pointsSystem(isTouch ? 400 : 700, false, 0.11);
  const smoke = pointsSystem(160, false, 0.9);
  smoke.update; // smoke uses its own soft material
  const R = () => Math.random() - 0.5;

  function sparks(p, n = 10, dir = null, c = [3, 2, 1]) {
    for (let i = 0; i < n; i++) {
      let vx = R() * 6, vy = Math.random() * 4, vz = R() * 6;
      if (dir) { vx += dir.x * 6; vz += dir.z * 6; }
      glow.spawn({ x: p.x, y: p.y, z: p.z, vx, vy, vz, g: 9, dr: 2, life: 0.18 + Math.random() * 0.25, r: c[0], gg: c[1], b: c[2] });
    }
  }
  function bleed(p, dir, n = 18, big = false) {
    for (let i = 0; i < n; i++) {
      const s = 2 + Math.random() * (big ? 7 : 4);
      blood.spawn({ x: p.x, y: p.y, z: p.z, vx: dir.x * s + R() * 2.5, vy: Math.random() * 2.5 + 0.5, vz: dir.z * s + R() * 2.5, g: 12, dr: 1.5, life: 0.5 + Math.random() * 0.5, r: 0.32 + Math.random() * 0.15, gg: 0.01, b: 0.03, stick: true });
    }
    if (Math.random() < 0.9) decal(p.x + dir.x * (0.6 + Math.random()), p.z + dir.z * (0.6 + Math.random()), 0.4 + Math.random() * 0.5);
  }
  function dust(p, n = 12) { for (let i = 0; i < n; i++) blood.spawn({ x: p.x + R() * 0.6, y: 0.1, z: p.z + R() * 0.6, vx: R() * 3, vy: Math.random() * 1.2, vz: R() * 3, g: 1, dr: 3, life: 0.6 + Math.random() * 0.4, r: 0.35, gg: 0.32, b: 0.36 }); }
  function glass(p, c) { const col = new THREE.Color(c); for (let i = 0; i < 16; i++) glow.spawn({ x: p.x, y: p.y, z: p.z, vx: R() * 4 + 2, vy: Math.random() * 3, vz: R() * 4, g: 10, dr: 1, life: 0.4 + Math.random() * 0.4, r: col.r * 2, gg: col.g * 2, b: col.b * 2 }); }

  // ---------- decals ----------
  const decTex = World.cvTex(128, 128, (g) => {
    for (let i = 0; i < 9; i++) { const x = 64 + R() * 50, y = 64 + R() * 50, r = 8 + Math.random() * 26; const gr = g.createRadialGradient(x, y, 0, x, y, r); gr.addColorStop(0, 'rgba(70,0,6,.95)'); gr.addColorStop(0.7, 'rgba(55,0,5,.85)'); gr.addColorStop(1, 'rgba(40,0,4,0)'); g.fillStyle = gr; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); }
  });
  const decMat = new THREE.MeshStandardMaterial({ map: decTex, transparent: true, depthWrite: false, roughness: 0.15, metalness: 0.2, polygonOffset: true, polygonOffsetFactor: -2 });
  const decGeo = new THREE.PlaneGeometry(1, 1); decGeo.rotateX(-Math.PI / 2);
  const decals = []; let dHead = 0;
  for (let i = 0; i < 70; i++) { const m = new THREE.Mesh(decGeo, decMat); m.visible = false; m.receiveShadow = true; scene.add(m); decals.push({ m, s: 0, t: 0 }); }
  function decal(x, z, s) { const d = decals[dHead]; dHead = (dHead + 1) % decals.length; d.m.visible = true; d.m.position.set(x, 0.022 + dHead * 0.0001, z); d.m.rotation.y = Math.random() * 6; d.s = s; d.t = 0; d.m.scale.setScalar(0.01); }
  function pool(x, z) { decal(x, z, 1.6 + Math.random() * 0.6); decals[(dHead + decals.length - 1) % decals.length].slow = true; }

  // ---------- tracers ----------
  const trGeo = new THREE.BoxGeometry(1, 1, 1); trGeo.translate(0, 0, 0.5);
  const trs = [];
  for (let i = 0; i < 18; i++) { const m = new THREE.MeshBasicMaterial({ color: new THREE.Color(4, 3, 1.6), transparent: true, blending: THREE.AdditiveBlending, depthWrite: false }); m.toneMapped = false; const o = new THREE.Mesh(trGeo, m); o.visible = false; scene.add(o); trs.push({ o, t: 0 }); }
  let trH = 0;
  function tracer(a, b, w = 0.035) {
    const t = trs[trH]; trH = (trH + 1) % trs.length;
    t.o.position.copy(a); t.o.lookAt(b); const len = a.distanceTo(b); t.o.scale.set(w, w, len); t.o.visible = true; t.t = 0.09; t.o.material.opacity = 1;
  }

  // ---------- enemy rounds (dodgeable projectiles) ----------
  const rGeo = new THREE.CapsuleGeometry(0.05, 0.5, 2, 6); rGeo.rotateX(Math.PI / 2);
  const rMat = new THREE.MeshBasicMaterial({ color: new THREE.Color(4, 1.3, 0.4) }); rMat.toneMapped = false;
  const rounds = [];
  for (let i = 0; i < 40; i++) { const o = new THREE.Mesh(rGeo, rMat); o.visible = false; scene.add(o); rounds.push({ o, live: false, x: 0, z: 0, y: 1.25, vx: 0, vz: 0, life: 0, near: false, dmg: 0 }); }
  function fireRound(p, dir, speed, dmg) { const r = rounds.find(r => !r.live); if (!r) return; Object.assign(r, { live: true, x: p.x, y: p.y, z: p.z, vx: dir.x * speed, vz: dir.z * speed, life: 2.2, near: false, dmg }); r.o.visible = true; r.o.position.set(r.x, r.y, r.z); r.o.lookAt(r.x + dir.x, r.y, r.z + dir.z); }

  // ---------- shells ----------
  const shGeo = new THREE.CylinderGeometry(0.018, 0.018, 0.06, 6); shGeo.rotateZ(Math.PI / 2);
  const shMat = new THREE.MeshStandardMaterial({ color: 0xd4a23a, metalness: 1, roughness: 0.25, emissive: 0x2a1800 });
  const shells = []; let shH = 0;
  for (let i = 0; i < 36; i++) { const o = new THREE.Mesh(shGeo, shMat); o.visible = false; scene.add(o); shells.push({ o, vx: 0, vy: 0, vz: 0, t: 0, live: false }); }
  function shell(p, right) { const s = shells[shH]; shH = (shH + 1) % shells.length; s.o.position.copy(p); s.vx = right.x * 2.5 + R(); s.vy = 2.5 + Math.random(); s.vz = right.z * 2.5 + R(); s.live = true; s.t = 0; s.o.visible = true; }

  // ---------- muzzle flashes ----------
  const flashTex = World.cvTex(128, 128, (g) => {
    const gr = g.createRadialGradient(64, 64, 0, 64, 64, 64); gr.addColorStop(0, 'rgba(255,255,240,1)'); gr.addColorStop(0.25, 'rgba(255,200,90,.9)'); gr.addColorStop(1, 'rgba(255,90,0,0)');
    g.fillStyle = gr; g.fillRect(0, 0, 128, 128); g.globalCompositeOperation = 'lighter';
    for (let i = 0; i < 6; i++) { g.save(); g.translate(64, 64); g.rotate(i / 6 * Math.PI * 2 + 0.3); g.fillStyle = 'rgba(255,220,140,.8)'; g.beginPath(); g.moveTo(0, -4); g.lineTo(62, 0); g.lineTo(0, 4); g.fill(); g.restore(); }
  });
  const fMat = new THREE.SpriteMaterial({ map: flashTex, blending: THREE.AdditiveBlending, depthWrite: false, transparent: true }); fMat.toneMapped = false;
  const flashes = []; for (let i = 0; i < 6; i++) { const s = new THREE.Sprite(fMat.clone()); s.visible = false; scene.add(s); flashes.push({ s, t: 0 }); }
  let fH = 0;
  const pLight = new THREE.PointLight(0xffb060, 0, 9, 2); scene.add(pLight);
  const eLight = new THREE.PointLight(0xff8040, 0, 8, 2); scene.add(eLight);
  let pl = 0, el = 0;
  function flash(p, player, big = 1) {
    const f = flashes[fH]; fH = (fH + 1) % flashes.length; f.s.position.copy(p); f.s.scale.setScalar((0.6 + Math.random() * 0.4) * big); f.s.material.rotation = Math.random() * 6; f.s.visible = true; f.t = 0.05;
    if (player) { pLight.position.copy(p); pl = 6 * big; } else { eLight.position.copy(p); el = 5; }
  }

  // ---------- HUD ring under the hero ----------
  const rc = document.createElement('canvas'); rc.width = rc.height = 256; const rg = rc.getContext('2d');
  const ringTex = new THREE.CanvasTexture(rc);
  const ringMat = new THREE.MeshBasicMaterial({ map: ringTex, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending }); ringMat.toneMapped = false;
  const ringGeo = new THREE.PlaneGeometry(2.6, 2.6); ringGeo.rotateX(-Math.PI / 2);
  const ring = new THREE.Mesh(ringGeo, ringMat); ring.position.y = 0.04; scene.add(ring);
  let last = '';
  function drawRing(hp, ammo, maxA, reload, tempo, fuReady) {
    const key = [Math.round(hp), ammo, Math.round(reload * 20), Math.round(tempo * 40), fuReady].join();
    if (key === last) return; last = key;
    const g = rg, c = 128; g.clearRect(0, 0, 256, 256); g.lineCap = 'round';
    // health: left arc, white fading to red
    const a0 = Math.PI * 0.62, a1 = Math.PI * 1.38, h = Math.max(0, hp) / 100;
    g.lineWidth = 7; g.strokeStyle = 'rgba(255,255,255,.08)'; g.beginPath(); g.arc(c, c, 112, a0, a1); g.stroke();
    g.strokeStyle = h > 0.35 ? 'rgba(236,230,218,.75)' : 'rgba(255,50,60,.95)'; g.beginPath(); g.arc(c, c, 112, a1 - (a1 - a0) * h, a1); g.stroke();
    // ammo: right arc of dashes
    const b0 = -Math.PI * 0.36, b1 = Math.PI * 0.36;
    if (reload > 0) { g.lineWidth = 7; g.strokeStyle = 'rgba(217,164,65,.9)'; g.beginPath(); g.arc(c, c, 112, b0, b0 + (b1 - b0) * reload); g.stroke(); }
    else for (let i = 0; i < maxA; i++) { const a = b0 + (b1 - b0) * (i + 0.5) / maxA; g.lineWidth = 7; g.strokeStyle = i < ammo ? 'rgba(255,196,90,.95)' : 'rgba(255,255,255,.08)'; g.beginPath(); g.arc(c, c, 112, a - 0.035, a + 0.035); g.stroke(); }
    // tempo: thin inner arc at the back
    g.lineWidth = 3; g.strokeStyle = 'rgba(255,196,90,.12)'; g.beginPath(); g.arc(c, c, 98, Math.PI * 0.7, Math.PI * 1.3); g.stroke();
    g.strokeStyle = tempo >= 1 ? 'rgba(255,220,130,1)' : 'rgba(255,196,90,.7)'; g.beginPath(); g.arc(c, c, 98, Math.PI * 0.7, Math.PI * 0.7 + Math.PI * 0.6 * tempo); g.stroke();
    ringTex.needsUpdate = true;
  }
  // gun-fu target bracket
  const brMat = new THREE.MeshBasicMaterial({ color: new THREE.Color(2, 2, 2), transparent: true, depthWrite: false, blending: THREE.AdditiveBlending }); brMat.toneMapped = false;
  const bracket = new THREE.Group(); scene.add(bracket); bracket.visible = false;
  for (let i = 0; i < 4; i++) { const a = new THREE.Mesh(new THREE.BoxGeometry(0.28, 0.02, 0.04), brMat), b = new THREE.Mesh(new THREE.BoxGeometry(0.04, 0.02, 0.28), brMat); const sx = i & 1 ? 1 : -1, sz = i & 2 ? 1 : -1; a.position.set(sx * 0.48, 0, sz * 0.6); b.position.set(sx * 0.6, 0, sz * 0.48); bracket.add(a, b); }

  function update(dt, rdt) {
    glow.update(dt); blood.update(dt);
    decals.forEach(d => { if (!d.m.visible || d.t >= 1) return; d.t = Math.min(1, d.t + dt * (d.slow ? 0.35 : 6)); const e = 1 - Math.pow(1 - d.t, 3); d.m.scale.setScalar(Math.max(0.01, d.s * e)); });
    trs.forEach(t => { if (!t.o.visible) return; t.t -= dt; t.o.material.opacity = Math.max(0, t.t / 0.09); if (t.t <= 0) t.o.visible = false; });
    shells.forEach(s => { if (!s.live) return; s.t += dt; s.vy -= 14 * dt; s.o.position.x += s.vx * dt; s.o.position.y += s.vy * dt; s.o.position.z += s.vz * dt; s.o.rotation.x += 18 * dt; s.o.rotation.y += 9 * dt; if (s.o.position.y < 0.02) { s.o.position.y = 0.02; s.vy *= -0.35; s.vx *= 0.6; s.vz *= 0.6; if (Math.abs(s.vy) < 0.4) s.live = false; } });
    flashes.forEach(f => { if (!f.s.visible) return; f.t -= dt; if (f.t <= 0) f.s.visible = false; });
    pl = Math.max(0, pl - rdt * 60); el = Math.max(0, el - rdt * 50); pLight.intensity = pl; eLight.intensity = el;
  }
  function reset() {
    decals.forEach(d => { d.m.visible = false; }); rounds.forEach(r => { r.live = false; r.o.visible = false; }); shells.forEach(s => { s.live = false; s.o.visible = false; });
  }
  return { sparks, bleed, dust, glass, decal, pool, tracer, rounds, fireRound, shell, flash, ring, drawRing, bracket, update, reset };
})();
