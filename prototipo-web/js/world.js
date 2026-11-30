// Level: Clube Hélio (interior) and the rainy street outside it.
const World = (() => {
  const { scene } = Eng;
  const obstacles = []; // {x0,x1,z0,z1,h,mat?}
  const fadeables = [];
  const bottles = [];
  const doors = [];
  const B = { x0: -20, x1: 20, z0: -14, z1: 14 };
  const lights = [];
  const anim = [];

  function cvTex(w, h, draw) { const c = document.createElement('canvas'); c.width = w; c.height = h; draw(c.getContext('2d'), w, h); const t = new THREE.CanvasTexture(c); t.anisotropy = 4; return t; }
  const neon = (hex, k = 2.2) => { const m = new THREE.MeshBasicMaterial({ color: new THREE.Color(hex).multiplyScalar(k) }); m.toneMapped = false; return m; };
  function box(w, h, d, mat, x, y, z, cast = true, recv = true) {
    const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat); m.position.set(x, y, z); m.castShadow = cast; m.receiveShadow = recv; scene.add(m); return m;
  }
  function solid(x0, x1, z0, z1, h, mesh) { const o = { x0, x1, z0, z1, h, mesh }; obstacles.push(o); return o; }

  // ---------- materials ----------
  const floorTex = cvTex(512, 512, (g, w, h) => {
    g.fillStyle = '#131118'; g.fillRect(0, 0, w, h);
    for (let i = 0; i < 2600; i++) { g.fillStyle = `rgba(${Math.random() < 0.5 ? '255,255,255' : '0,0,0'},${Math.random() * 0.035})`; g.fillRect(Math.random() * w, Math.random() * h, 2 + Math.random() * 6, 2 + Math.random() * 6); }
    g.strokeStyle = 'rgba(0,0,0,.55)'; g.lineWidth = 3;
    for (let i = 0; i <= 4; i++) { g.beginPath(); g.moveTo(i * 128, 0); g.lineTo(i * 128, h); g.stroke(); g.beginPath(); g.moveTo(0, i * 128); g.lineTo(w, i * 128); g.stroke(); }
  });
  floorTex.wrapS = floorTex.wrapT = THREE.RepeatWrapping; floorTex.repeat.set(10, 7);
  const floorMat = new THREE.MeshStandardMaterial({ map: floorTex, roughness: 0.42, metalness: 0.3 });
  const wallTex = cvTex(256, 256, (g, w, h) => {
    g.fillStyle = '#1a1520'; g.fillRect(0, 0, w, h);
    for (let x = 0; x < w; x += 16) { g.fillStyle = x % 32 ? 'rgba(255,255,255,.025)' : 'rgba(0,0,0,.25)'; g.fillRect(x, 0, 3, h); }
  });
  wallTex.wrapS = wallTex.wrapT = THREE.RepeatWrapping; wallTex.repeat.set(8, 1);
  const wallMat = new THREE.MeshStandardMaterial({ map: wallTex, roughness: 0.8, metalness: 0.05, color: 0xb8a8c8 });
  const darkMat = new THREE.MeshStandardMaterial({ color: 0x15131a, roughness: 0.5, metalness: 0.4 });
  const brassMat = new THREE.MeshStandardMaterial({ color: 0xb8862e, roughness: 0.3, metalness: 0.9 });
  const velvet = new THREE.MeshStandardMaterial({ color: 0x4a0c1c, roughness: 0.9 });
  const marble = new THREE.MeshStandardMaterial({ color: 0x24222a, roughness: 0.2, metalness: 0.3 });

  // ---------- floor & walls ----------
  const floor = new THREE.Mesh(new THREE.PlaneGeometry(40, 28), floorMat); floor.rotation.x = -Math.PI / 2; floor.receiveShadow = true; scene.add(floor);

  // wall segments with door gaps
  function wallRun(axis, fixed, from, to, gaps, h, thick, mat) {
    const segs = []; let a = from;
    gaps.sort((p, q) => p[0] - q[0]).forEach(([g0, g1]) => { if (g0 > a) segs.push([a, g0]); a = g1; }); if (a < to) segs.push([a, to]);
    segs.forEach(([s0, s1]) => {
      const len = s1 - s0, mid = (s0 + s1) / 2;
      if (axis === 'x') { const m = box(len, h, thick, mat, mid, h / 2, fixed); solid(s0, s1, fixed - thick / 2, fixed + thick / 2, h, m); }
      else { const m = box(thick, h, len, mat, fixed, h / 2, mid); solid(fixed - thick / 2, fixed + thick / 2, s0, s1, h, m); }
    });
  }
  wallRun('x', -14.25, -20.5, 20.5, [[-16, -13], [13, 16]], 5, 0.5, wallMat);           // north
  wallRun('z', -20.25, -14.5, 14.5, [[8.5, 11.5]], 4.2, 0.5, wallMat);                  // west
  wallRun('z', 20.25, -14.5, 14.5, [[4.5, 7.5]], 4.2, 0.5, wallMat);                    // east
  wallRun('x', 14.25, -20.5, 20.5, [[-1.6, 1.6]], 1.0, 0.5, darkMat);                   // south (low, so the camera sees in)
  const southGate = solid(-1.6, 1.6, 14, 14.5, 1, null); southGate.off = true;           // closes after the intro
  // door frames + neon over each door
  function doorway(x, z, rot, col) {
    const g = new THREE.Group(); g.position.set(x, 0, z); g.rotation.y = rot; scene.add(g);
    const fr = new THREE.Mesh(new THREE.BoxGeometry(3.4, 0.25, 0.6), darkMat); fr.position.y = 3.2; g.add(fr);
    const strip = new THREE.Mesh(new THREE.BoxGeometry(3, 0.06, 0.05), neon(col, 2.6)); strip.position.set(0, 3.05, 0.32); g.add(strip);
    const dark = new THREE.Mesh(new THREE.PlaneGeometry(3, 3.2), new THREE.MeshBasicMaterial({ color: 0x000000 })); dark.position.set(0, 1.6, -0.6); g.add(dark);
    return g;
  }
  doorway(-14.5, -14.25, 0, 0xff2a4a); doorway(14.5, -14.25, 0, 0xff2a4a);
  doorway(-20.25, 10, Math.PI / 2, 0x29e0ff); doorway(20.25, 6, -Math.PI / 2, 0x29e0ff);
  doors.push({ x: -14.5, z: -13.2, ox: -14.5, oz: -18 }, { x: 14.5, z: -13.2, ox: 14.5, oz: -18 }, { x: -19.2, z: 10, ox: -24, oz: 10 }, { x: 19.2, z: 6, ox: 24, oz: 6 });

  // neon trims along walls
  box(40, 0.05, 0.05, neon(0xff2fb4, 2), 0, 4.6, -13.95, false, false);
  box(0.05, 0.05, 28, neon(0x22d8ff, 1.6), -19.95, 3.9, 0, false, false);
  box(0.05, 0.05, 28, neon(0x22d8ff, 1.6), 19.95, 3.9, 0, false, false);
  box(40, 0.04, 0.04, neon(0xff2fb4, 1.4), 0, 1.02, 14.0, false, false);

  // ---------- stage, DJ booth, sign, clock ----------
  box(14, 0.4, 3.2, marble, 0, 0.2, -12.4);
  const dj = box(5, 1.1, 1.0, darkMat, 0, 0.95, -11.6); solid(-2.5, 2.5, -12.1, -11.1, 1.5, dj);
  box(5.02, 0.05, 1.02, neon(0xffb340, 2.5), 0, 1.5, -11.6, false, false);
  const signTex = cvTex(1024, 256, (g, w, h) => {
    g.clearRect(0, 0, w, h); g.font = 'italic 700 170px "Bodoni Moda", Georgia, serif'; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.shadowColor = '#ff2fb4'; g.shadowBlur = 40; g.fillStyle = '#ffd1f1'; g.fillText('Hélio', w / 2, h / 2 + 8); g.shadowBlur = 12; g.fillText('Hélio', w / 2, h / 2 + 8);
  });
  const signMat = new THREE.MeshBasicMaterial({ map: signTex, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false }); signMat.toneMapped = false;
  const sign = new THREE.Mesh(new THREE.PlaneGeometry(8, 2), signMat); sign.position.set(-7.5, 3.4, -13.95); scene.add(sign);
  // giant brass clock on the back wall: the watchmaker's motif
  const clock = new THREE.Group(); clock.position.set(7, 3, -13.9); scene.add(clock);
  const ring = new THREE.Mesh(new THREE.TorusGeometry(1.6, 0.06, 8, 64), neon(0xffc35a, 2.4)); clock.add(ring);
  for (let i = 0; i < 12; i++) { const t = new THREE.Mesh(new THREE.BoxGeometry(0.06, i % 3 ? 0.18 : 0.34, 0.04), neon(0xffc35a, 1.8)); const a = i / 12 * Math.PI * 2; t.position.set(Math.sin(a) * 1.35, Math.cos(a) * 1.35, 0); t.rotation.z = -a; clock.add(t); }
  const hm = neon(0xfff1d0, 2.2);
  const hh = new THREE.Mesh(new THREE.BoxGeometry(0.08, 0.8, 0.04), hm); hh.geometry.translate(0, 0.38, 0); clock.add(hh);
  const mh = new THREE.Mesh(new THREE.BoxGeometry(0.05, 1.2, 0.04), hm); mh.geometry.translate(0, 0.58, 0); clock.add(mh);
  const sh = new THREE.Mesh(new THREE.BoxGeometry(0.025, 1.35, 0.04), neon(0xff2a4a, 3)); sh.geometry.translate(0, 0.6, 0); clock.add(sh);
  anim.push((t, gt) => { const s = gt * 6; sh.rotation.z = -s * Math.PI / 30; mh.rotation.z = -(s / 60 + 37) * Math.PI / 30; hh.rotation.z = -(s / 720 + 2.2) * Math.PI / 6; });

  // ---------- bar (west) ----------
  const bar = box(1.4, 1.15, 15, marble, -18, 0.575, -1.5); solid(-18.7, -17.3, -9, 6, 1.2, bar);
  box(1.5, 0.06, 15.1, brassMat, -18, 1.18, -1.5, false);
  box(0.04, 0.04, 15, neon(0xff2fb4, 2.2), -17.28, 0.9, -1.5, false, false);
  for (let s = 0; s < 3; s++) box(0.5, 0.05, 15, darkMat, -19.7, 1.5 + s * 0.65, -1.5, false);
  const bottleCols = [0x3aff9a, 0xffb340, 0xff2fb4, 0x29e0ff, 0xffffff];
  const bgeo = new THREE.CylinderGeometry(0.07, 0.08, 0.36, 8);
  for (let s = 0; s < 3; s++) for (let i = 0; i < 26; i++) {
    if (Math.random() < 0.18) continue;
    const c = bottleCols[(Math.random() * bottleCols.length) | 0];
    const m = new THREE.MeshStandardMaterial({ color: c, emissive: c, emissiveIntensity: 0.55, roughness: 0.1, transparent: true, opacity: 0.85 });
    const b = new THREE.Mesh(bgeo, m); b.position.set(-19.65 + Math.random() * 0.15, 1.72 + s * 0.65, -8.6 + i * 0.56 + Math.random() * 0.1); b.scale.y = 0.8 + Math.random() * 0.5; scene.add(b);
    bottles.push({ m: b, alive: true, c });
  }
  for (let i = 0; i < 5; i++) { const st = new THREE.Mesh(new THREE.CylinderGeometry(0.25, 0.2, 0.8, 12), velvet); st.position.set(-16.6, 0.4, -7 + i * 3); st.castShadow = true; scene.add(st); }

  // ---------- pillars ----------
  [[-9, -5.5], [9, -5.5], [-9, 5.5], [9, 5.5]].forEach(([x, z]) => {
    const mat = new THREE.MeshStandardMaterial({ color: 0x1d1a24, roughness: 0.35, metalness: 0.5, transparent: true, opacity: 1 });
    const p = box(1.3, 6, 1.3, mat, x, 3, z); const o = solid(x - 0.65, x + 0.65, z - 0.65, z + 0.65, 6, p);
    const rm = neon(0x29e0ff, 2.2); rm.transparent = true;
    const r1 = box(1.36, 0.05, 1.36, rm, x, 2.4, z, false, false);
    fadeables.push({ o, mats: [mat, rm], op: 1 });
  });

  // ---------- booths & tables (east + south) ----------
  function booth(x, z, rot) {
    const g = new THREE.Group(); g.position.set(x, 0, z); g.rotation.y = rot; scene.add(g);
    const seat = new THREE.Mesh(new THREE.BoxGeometry(3, 0.5, 1), velvet); seat.position.set(0, 0.25, 0.6); seat.castShadow = seat.receiveShadow = true; g.add(seat);
    const back = new THREE.Mesh(new THREE.BoxGeometry(3, 1.3, 0.3), velvet); back.position.set(0, 0.65, 1.05); back.castShadow = true; g.add(back);
    const tb = new THREE.Mesh(new THREE.CylinderGeometry(0.7, 0.7, 0.06, 24), marble); tb.position.set(0, 0.8, -0.3); tb.castShadow = true; g.add(tb);
    const leg = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.2, 0.8, 8), brassMat); leg.position.set(0, 0.4, -0.3); g.add(leg);
    const lamp = new THREE.Mesh(new THREE.SphereGeometry(0.09, 8, 6), neon(0xffc35a, 2.5)); lamp.position.set(0.35, 0.92, -0.3); g.add(lamp);
  }
  [[18.6, -9.5], [18.6, -4.5], [18.6, 10.5]].forEach(([x, z]) => { booth(x, z, Math.PI / 2); solid(17.6, 19.9, z - 1.5, z + 1.5, 1.3); solid(17.0, 18.0, z - 0.7, z + 0.7, 0.9); });
  [[-12.5, 10.8], [12.5, 10.8]].forEach(([x, z]) => { booth(x, z, 0); solid(x - 1.5, x + 1.5, z + 0.1, z + 1.3, 1.3); solid(x - 0.7, x + 0.7, z - 1.0, z + 0.4, 0.9); });
  // cocktail tables scattered (low cover)
  [[-4.5, 8.5], [5, 8], [-13.5, -1], [13.2, 0.5], [-4, -9.5], [4.5, -9]].forEach(([x, z]) => {
    const t = new THREE.Mesh(new THREE.CylinderGeometry(0.55, 0.55, 0.05, 20), marble); t.position.set(x, 1.05, z); t.castShadow = true; scene.add(t);
    const l = new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.25, 1.05, 8), brassMat); l.position.set(x, 0.52, z); l.castShadow = true; scene.add(l);
    const cnd = new THREE.Mesh(new THREE.CylinderGeometry(0.04, 0.04, 0.1, 6), neon(0xffc35a, 3)); cnd.position.set(x, 1.12, z); scene.add(cnd);
    solid(x - 0.5, x + 0.5, z - 0.5, z + 0.5, 1.1);
  });

  // ---------- LED dance floor ----------
  const NX = 12, NZ = 9, tiles = new THREE.InstancedMesh(new THREE.BoxGeometry(0.96, 0.04, 0.96), new THREE.MeshBasicMaterial({ color: 0xffffff }), NX * NZ);
  tiles.material.toneMapped = false;
  const dm = new THREE.Object3D(), tcol = new THREE.Color();
  for (let i = 0; i < NX; i++) for (let j = 0; j < NZ; j++) { dm.position.set(-5.5 + i, 0.021, -5.5 + j); dm.updateMatrix(); tiles.setMatrixAt(i * NZ + j, dm.matrix); tiles.setColorAt(i * NZ + j, tcol.setRGB(0.05, 0.02, 0.08)); }
  scene.add(tiles);
  const pal = [new THREE.Color(0xff2fb4), new THREE.Color(0x29e0ff), new THREE.Color(0xffb340), new THREE.Color(0x7a3cff)];
  let beatT = 0, beat = 0;
  anim.push((dt, gt, ts) => {
    beatT += dt; if (beatT > 60 / 102) { beatT = 0; beat++; }
    const ph = beatT / (60 / 102);
    for (let i = 0; i < NX; i++) for (let j = 0; j < NZ; j++) {
      const k = (i + j + beat) % 4, wave = Math.sin(i * 0.6 - j * 0.4 + gt * 1.2 + beat) * 0.5 + 0.5;
      const on = ((i * 7 + j * 3 + beat * 5) % 9) < 2;
      const b = (on ? 0.9 * (1 - ph * 0.7) : 0.06) + wave * 0.08;
      tcol.copy(pal[k]).multiplyScalar(b); tiles.setColorAt(i * NZ + j, tcol);
    }
    tiles.instanceColor.needsUpdate = true;
  });

  // ---------- light cones & haze ----------
  const coneMat = c => new THREE.ShaderMaterial({
    uniforms: { uC: { value: new THREE.Color(c) }, uA: { value: 0.12 } }, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
    vertexShader: 'varying float vY;varying vec3 vN;varying vec3 vV;void main(){vY=uv.y;vec4 mv=modelViewMatrix*vec4(position,1.0);vN=normalize(normalMatrix*normal);vV=normalize(-mv.xyz);gl_Position=projectionMatrix*mv;}',
    fragmentShader: 'uniform vec3 uC;uniform float uA;varying float vY;varying vec3 vN;varying vec3 vV;void main(){float f=pow(abs(dot(vN,vV)),1.6);gl_FragColor=vec4(uC*uA*f*(0.25+vY*0.9),1.0);}'
  });
  const cones = [];
  [[-3, -2, 0xff2fb4], [3, -3, 0x29e0ff], [0, 1, 0xffc35a], [-7, -10, 0xff2fb4], [7, -10, 0x29e0ff]].forEach(([x, z, c], i) => {
    const g = new THREE.Group(); g.position.set(x, 7, z); scene.add(g);
    const cg = new THREE.ConeGeometry(1.8, 7, 24, 1, true); cg.translate(0, -3.5, 0);
    const cm = new THREE.Mesh(cg, coneMat(c)); cm.rotation.x = Math.PI; cm.rotation.x = 0; g.add(cm);
    cones.push({ g, ph: i * 1.7 });
  });
  anim.push((dt, gt) => cones.forEach(c => { c.g.rotation.z = Math.sin(gt * 0.5 + c.ph) * 0.35; c.g.rotation.x = Math.cos(gt * 0.4 + c.ph) * 0.25; }));
  const HN = 380, hp = new Float32Array(HN * 3);
  for (let i = 0; i < HN; i++) { hp[i * 3] = (Math.random() - 0.5) * 40; hp[i * 3 + 1] = Math.random() * 5; hp[i * 3 + 2] = (Math.random() - 0.5) * 28; }
  const hgeo = new THREE.BufferGeometry(); hgeo.setAttribute('position', new THREE.BufferAttribute(hp, 3));
  const dotTex = cvTex(64, 64, (g) => { const gr = g.createRadialGradient(32, 32, 0, 32, 32, 32); gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, 64, 64); });
  const haze = new THREE.Points(hgeo, new THREE.PointsMaterial({ size: 0.07, map: dotTex, transparent: true, opacity: 0.4, depthWrite: false, blending: THREE.AdditiveBlending, color: 0xffd9b0 }));
  scene.add(haze);
  anim.push((dt) => { for (let i = 0; i < HN; i++) { hp[i * 3 + 1] += dt * 0.08; hp[i * 3] += Math.sin(i + hp[i * 3 + 1]) * dt * 0.05; if (hp[i * 3 + 1] > 5) hp[i * 3 + 1] = 0; } hgeo.attributes.position.needsUpdate = true; });

  // ---------- lights ----------
  scene.add(new THREE.HemisphereLight(0x6a5a9a, 0x140c12, 1.0));
  const key = new THREE.DirectionalLight(0xc9d0ff, 0.85); key.position.set(-8, 22, 10); key.castShadow = true;
  Object.assign(key.shadow.camera, { left: -24, right: 24, top: 18, bottom: -18, near: 1, far: 60 }); key.shadow.mapSize.set(2048, 2048); key.shadow.bias = -0.0006; key.shadow.normalBias = 0.03;
  scene.add(key);
  const pl = (c, i, x, y, z, d = 16) => { const l = new THREE.PointLight(c, i, d, 1.6); l.position.set(x, y, z); scene.add(l); lights.push(l); return l; };
  pl(0xff2fb4, 2.4, -15, 3, -2, 18); pl(0x29e0ff, 2.0, 15, 3, -4, 18); pl(0xffb36a, 2.6, 0, 3.5, -9, 14); pl(0x7a3cff, 1.6, 0, 3, 3, 16); pl(0xff4a5a, 1.8, 0, 2.5, 12, 12);
  const dlA = pl(0xff2fb4, 0, -3, 0.6, -1, 8), dlB = pl(0x29e0ff, 0, 3, 0.6, -2, 8);
  anim.push((dt, gt) => { const p = Math.max(0, Math.sin(gt * Math.PI * 102 / 60)); dlA.intensity = p * 1.4; dlB.intensity = (1 - p) * 1.4; });

  // ---------- street outside (cutscene) ----------
  const asphalt = new THREE.MeshStandardMaterial({ color: 0x0b0c10, roughness: 0.12, metalness: 0.6 });
  const street = new THREE.Mesh(new THREE.PlaneGeometry(60, 26), asphalt); street.rotation.x = -Math.PI / 2; street.position.set(0, -0.01, 27.5); street.receiveShadow = true; scene.add(street);
  const sw = box(60, 0.15, 3, new THREE.MeshStandardMaterial({ color: 0x1c1c22, roughness: 0.5 }), 0, 0.07, 16);
  // facade
  const facade = [box(19, 7, 0.4, wallMat, -11, 3.5, 14.7), box(19, 7, 0.4, wallMat, 11, 3.5, 14.7), box(3.2, 3.3, 0.4, wallMat, 0, 5.35, 14.7)];
  facade.push(box(5, 0.15, 2.2, darkMat, 0, 3.4, 15.8), box(5, 0.05, 0.05, neon(0xff2fb4, 3), 0, 3.32, 16.9, false, false));
  const sign2 = new THREE.Mesh(new THREE.PlaneGeometry(5, 1.25), signMat); sign2.position.set(0, 4.6, 14.95); scene.add(sign2);
  sign2.rotation.y = 0; facade.push(sign2);
  pl(0xff2fb4, 3, 0, 3, 17.5, 14); pl(0x6f8cff, 1.4, -10, 5, 24, 26);
  // a parked car silhouette and a street lamp
  const car = new THREE.Group(); car.position.set(-6.5, 0, 20.5); scene.add(car);
  const carMat = new THREE.MeshStandardMaterial({ color: 0x0c0c10, roughness: 0.15, metalness: 0.9 });
  const cb = new THREE.Mesh(new THREE.BoxGeometry(4.6, 0.75, 1.9), carMat); cb.position.y = 0.6; car.add(cb);
  const ct = new THREE.Mesh(new THREE.BoxGeometry(2.4, 0.6, 1.7), carMat); ct.position.set(-0.3, 1.25, 0); car.add(ct);
  const tl = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.12, 1.6), neon(0xff1a2a, 2)); tl.position.set(-2.31, 0.75, 0); car.add(tl);
  [-1.5, 1.5].forEach(x => [-0.95, 0.95].forEach(z => { const w = new THREE.Mesh(new THREE.CylinderGeometry(0.36, 0.36, 0.25, 14), darkMat); w.rotation.x = Math.PI / 2; w.position.set(x, 0.36, z); car.add(w); }));
  const lamp = box(0.15, 6, 0.15, darkMat, 6, 3, 18.5); const bulb = box(0.5, 0.12, 0.3, neon(0xffd59a, 3), 6, 6, 18.2, false, false);
  pl(0xffc98a, 2.2, 6, 5.5, 18.5, 12);
  // building across the street: lit windows give the night depth
  const bld = box(60, 16, 1, new THREE.MeshStandardMaterial({ color: 0x0b0b10, roughness: 0.9 }), 0, 8, 34.5); facade.push(bld);
  const winGeo = new THREE.PlaneGeometry(1.1, 1.5), wins = new THREE.InstancedMesh(winGeo, new THREE.MeshBasicMaterial({ color: 0xffffff }), 140);
  wins.material.toneMapped = false; const wd = new THREE.Object3D(), wc = new THREE.Color(); let wi = 0;
  for (let r = 0; r < 6; r++) for (let c = 0; c < 26; c++) { if (wi >= 140 || Math.random() < 0.45) continue; wd.position.set(-26 + c * 2.1, 2.5 + r * 2.4, 33.95); wd.rotation.y = Math.PI; wd.updateMatrix(); wins.setMatrixAt(wi, wd.matrix); const k = Math.random(); wins.setColorAt(wi, k < 0.6 ? wc.setRGB(1.1, 0.75, 0.4) : k < 0.85 ? wc.setRGB(0.4, 0.7, 1.2) : wc.setRGB(1.3, 0.3, 0.8)); wi++; }
  wins.count = wi; scene.add(wins); facade.push(wins);
  // neon framing the club door
  facade.push(box(0.06, 3.1, 0.06, neon(0xff2fb4, 3), -1.65, 1.6, 14.95, false, false), box(0.06, 3.1, 0.06, neon(0xff2fb4, 3), 1.65, 1.6, 14.95, false, false));
  facade.push(box(0.05, 0.05, 3.4, neon(0x29e0ff, 2.5), -9.8, 0.08, 16, false, false));
  // rain
  const RN = isTouch ? 700 : 1400, rp = new Float32Array(RN * 6);
  const rx = () => (Math.random() - 0.5) * 40, rz = () => 15 + Math.random() * 16;
  for (let i = 0; i < RN; i++) { const x = rx(), y = Math.random() * 12, z = rz(); rp.set([x, y, z, x + 0.03, y + 0.45, z + 0.02], i * 6); }
  const rgeo = new THREE.BufferGeometry(); rgeo.setAttribute('position', new THREE.BufferAttribute(rp, 3));
  const rain = new THREE.LineSegments(rgeo, new THREE.LineBasicMaterial({ color: 0x9fb6ff, transparent: true, opacity: 0.32, depthWrite: false }));
  scene.add(rain);
  anim.push((dt) => {
    const v = 16 * dt;
    for (let i = 0; i < RN; i++) { const o = i * 6; rp[o + 1] -= v; rp[o + 4] -= v; if (rp[o + 1] < 0) { const x = rx(), z = rz(), y = 11 + Math.random() * 2; rp[o] = x; rp[o + 1] = y; rp[o + 2] = z; rp[o + 3] = x + 0.03; rp[o + 4] = y + 0.45; rp[o + 5] = z + 0.02; } }
    rgeo.attributes.position.needsUpdate = true;
  });

  // ---------- queries ----------
  function collide(p, r) {
    for (const o of obstacles) {
      if (o.off) continue;
      const cx = Math.max(o.x0, Math.min(p.x, o.x1)), cz = Math.max(o.z0, Math.min(p.z, o.z1));
      const dx = p.x - cx, dz = p.z - cz, d2 = dx * dx + dz * dz;
      if (d2 < r * r) {
        if (d2 > 1e-6) { const d = Math.sqrt(d2); p.x = cx + dx / d * r; p.z = cz + dz / d * r; }
        else { // inside: push out along smallest axis
          const l = p.x - o.x0, rr = o.x1 - p.x, t = p.z - o.z0, b = o.z1 - p.z, m = Math.min(l, rr, t, b);
          if (m === l) p.x = o.x0 - r; else if (m === rr) p.x = o.x1 + r; else if (m === t) p.z = o.z0 - r; else p.z = o.z1 + r;
        }
      }
    }
  }
  // segment (2D) vs boxes; returns t in [0,1] of first hit or 1
  function raycast(ax, az, bx, bz, minH = 0.9) {
    let best = 1, hit = null; const dx = bx - ax, dz = bz - az;
    for (const o of obstacles) {
      if (o.off || o.h < minH) continue;
      let t0 = 0, t1 = 1;
      if (Math.abs(dx) < 1e-9) { if (ax < o.x0 || ax > o.x1) continue; } else { let a = (o.x0 - ax) / dx, b = (o.x1 - ax) / dx; if (a > b) [a, b] = [b, a]; t0 = Math.max(t0, a); t1 = Math.min(t1, b); }
      if (Math.abs(dz) < 1e-9) { if (az < o.z0 || az > o.z1) continue; } else { let a = (o.z0 - az) / dz, b = (o.z1 - az) / dz; if (a > b) [a, b] = [b, a]; t0 = Math.max(t0, a); t1 = Math.min(t1, b); }
      if (t0 <= t1 && t0 < best) { best = t0; hit = o; }
    }
    return { t: best, o: hit };
  }
  const los = (a, b) => raycast(a.x, a.z, b.x, b.z).t >= 0.999;
  function update(dt, gt, ts) { anim.forEach(f => f(dt, gt, ts)); }
  const setFacade = v => { facade.forEach(m => m.visible = v); rain.visible = v; };
  function bakeEnv(renderer) {
    const crt = new THREE.WebGLCubeRenderTarget(128); const cc = new THREE.CubeCamera(0.1, 80, crt); cc.position.set(0, 2.2, 0);
    cc.update(renderer, scene); const pm = new THREE.PMREMGenerator(renderer); scene.environment = pm.fromCubemap(crt.texture).texture;
    floorMat.envMapIntensity = 1.6; asphalt.envMapIntensity = 2.2; wallMat.envMapIntensity = 0.5;
  }
  return { bakeEnv, setFacade, obstacles, fadeables, bottles, doors, B, collide, raycast, los, update, southGate, dotTex, neon, cvTex, key };
})();
