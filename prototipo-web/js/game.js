// Game: flow (logos → lobby → cutscene → fight), the hero, gun-fu finishers, enemy AI, waves, save/load.
(() => {
  const { scene, camera, Cam, Input } = Eng;
  const $ = id => document.getElementById(id);
  const V3 = (x = 0, y = 0, z = 0) => new THREE.Vector3(x, y, z);
  const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
  const rnd = (a, b) => a + Math.random() * (b - a);
  const angTo = (a, b) => Math.atan2(b.x - a.x, b.z - a.z);
  const angDiff = (a, b) => { let d = b - a; while (d > Math.PI) d -= Math.PI * 2; while (d < -Math.PI) d += Math.PI * 2; return d; };
  const turn = (cur, tgt, max) => { const d = angDiff(cur, tgt); return cur + clamp(d, -max, max); };
  const dirOf = a => V3(Math.sin(a), 0, Math.cos(a));
  if (isTouch) document.body.classList.add('touch');

  // ---------- save ----------
  const SKEY = 'relojoeiro.save.v1';
  let save = { wave: 0, cam: 0, quality: Eng.quality, best: null };
  try { const s = JSON.parse(localStorage.getItem(SKEY) || 'null'); if (s) save = Object.assign(save, s); } catch (e) { }
  const persist = () => { try { localStorage.setItem(SKEY, JSON.stringify(save)); } catch (e) { } };
  Cam.mode = save.cam | 0; if (save.quality !== Eng.quality) Eng.setQuality(save.quality);

  // ---------- state ----------
  let state = 'boot', gt = 0, ts = 1, stop = 0;
  const slow = { fu: 0, dodge: 0, kill: 0, focus: false, death: false, cine: 1 };
  const stats = { shots: 0, hits: 0, kills: 0, heads: 0, fus: 0, dmg: 0, time: 0, perfect: 0 };
  let combo = 0, comboT = 0;

  // ---------- hero ----------
  const P = { rig: Actors.makeHuman('hero'), pos: V3(0, 0, 12), vel: V3(), face: Math.PI, hp: 100, ammo: 15, maxAmmo: 15, reload: 0, fireCd: 0, roll: -1, rollDir: V3(), iframes: 0, tempo: 0.4, focus: false, fu: null, hit: 0, lastHurt: -9, recoil: 0, alive: true, dead: 0, aimPose: 0, perfectUsed: false, strike: 0, kick: 0, beatT: 0, tickT: 0 };
  const muzzleW = V3();
  const heroLight = new THREE.PointLight(0xffe2c0, 0.9, 9, 1.6); scene.add(heroLight);
  const rim = new THREE.SpotLight(0x9fc8ff, 2.2, 14, 0.5, 0.6, 1.5); scene.add(rim); scene.add(rim.target);

  // ---------- enemies ----------
  const TYPES = {
    g: { kind: 'gun', hp: 100, speed: 3.3, pref: [6.5, 11], aim: 0.62, burst: 2, dmg: 13, bspeed: 23, cd: [1.3, 2.4] },
    k: { kind: 'knife', hp: 55, speed: 5.9, pref: [0, 0], dmg: 24, cd: [1.1, 1.8] },
    b: { kind: 'brute', hp: 240, speed: 2.5, pref: [4, 7], aim: 0.85, burst: 1, dmg: 9, bspeed: 20, cd: [2.0, 3.0] }
  };
  const enemies = [];
  const laserGeo = new THREE.BoxGeometry(1, 1, 1); laserGeo.translate(0, 0, 0.5);
  const ringGeo = new THREE.RingGeometry(0.55, 0.68, 32); ringGeo.rotateX(-Math.PI / 2);
  function spawnEnemy(code, door, inside = false) {
    const T = TYPES[code], rig = Actors.makeHuman(T.kind);
    const e = { code, T, kind: T.kind, rig, pos: inside ? V3(door.x, 0, door.z) : V3(door.ox, 0, door.oz), vel: V3(), face: 0, hp: T.hp, armor: T.kind === 'brute', state: inside ? 'move' : 'enter', t: 0, cd: rnd(0.6, 1.4), door, dest: null, repick: 0, hit: 0, dead: 0, down: 0, downT: 0, token: false, burst: 0, aimT: 0, lungeDir: V3(), lungeHit: false, recoil: 0, pooled: false, deadAt: 0 };
    e.face = angTo(e.pos, P.pos);
    if (T.kind !== 'knife') {
      const m = new THREE.MeshBasicMaterial({ color: new THREE.Color(3, 0.15, 0.15), transparent: true, opacity: 0, blending: THREE.AdditiveBlending, depthWrite: false }); m.toneMapped = false;
      e.laser = new THREE.Mesh(laserGeo, m); e.laser.visible = false; scene.add(e.laser);
    } else {
      const m = new THREE.MeshBasicMaterial({ color: new THREE.Color(3, 0.2, 0.2), transparent: true, opacity: 0, blending: THREE.AdditiveBlending, depthWrite: false }); m.toneMapped = false;
      e.warn = new THREE.Mesh(ringGeo, m); e.warn.visible = false; scene.add(e.warn);
    }
    rig.root.position.copy(e.pos); enemies.push(e); Sfx.door(0); return e;
  }
  function removeEnemy(e) { Actors.remove(e.rig); if (e.laser) scene.remove(e.laser); if (e.warn) scene.remove(e.warn); }
  const alive = () => enemies.filter(e => e.state !== 'dead');

  // ---------- waves ----------
  const WAVES = [
    { name: 'A entrada', q: 'gggg', max: 3 },
    { name: 'A pista', q: 'gkgkgg', max: 4 },
    { name: 'A Mesa manda o pesado', q: 'gkbgkgg', max: 5 }
  ];
  const TOTAL = WAVES.reduce((s, w) => s + w.q.length, 0);
  const W = { i: 0, queue: [], spawnCd: 0, clearT: -1, killed: 0, done: false };
  function startWave(i, fresh) {
    W.i = i; W.queue = WAVES[i].q.split(''); W.spawnCd = fresh ? 0.6 : 1.4; W.clearT = -1;
    save.wave = i; persist();
    if (!fresh) chapter('Onda ' + (i + 1) + ' de ' + WAVES.length, WAVES[i].name, 2.6);
    if (i === WAVES.length - 1) Sfx.music(2);
  }
  function updateWaves(dt) {
    if (W.done) return;
    const al = alive().length;
    W.spawnCd -= dt;
    if (W.queue.length && al < WAVES[W.i].max && W.spawnCd <= 0) {
      const ds = World.doors.map(d => ({ d, s: Math.hypot(d.x - P.pos.x, d.z - P.pos.z) + Math.random() * 8 })).sort((a, b) => b.s - a.s);
      spawnEnemy(W.queue.shift(), ds[0].d); W.spawnCd = rnd(0.7, 1.5);
    }
    if (!W.queue.length && al === 0 && W.clearT < 0) W.clearT = 0;
    if (W.clearT >= 0) {
      W.clearT += dt;
      if (W.clearT > 2.2) {
        if (W.i + 1 < WAVES.length) startWave(W.i + 1);
        else { W.done = true; finishAct(); }
      }
    }
  }

  // ---------- HUD helpers ----------
  function feed(txt, cls = '') {
    const f = $('feed'); const d = document.createElement('div'); d.className = 'fd ' + cls; d.textContent = txt; f.appendChild(d);
    while (f.children.length > 3) f.firstChild.remove(); setTimeout(() => d.remove(), 1400);
  }
  function chapter(a, b, dur) { $('chA').textContent = a; $('chB').textContent = b; $('chapter').classList.add('on'); clearTimeout(chapter.t); chapter.t = setTimeout(() => $('chapter').classList.remove('on'), dur * 1000); }
  function camTag() { const m = Cam.modes[Cam.mode]; const t = $('camTag'); t.textContent = 'Câmera: ' + m.name; t.classList.add('on'); clearTimeout(camTag.t); camTag.t = setTimeout(() => t.classList.remove('on'), 1600); }
  function hurtIndicator(src) {
    const v = src.clone().project(camera), c = P.pos.clone().setY(1).project(camera);
    const a = Math.atan2(-(v.y - c.y), v.x - c.x);
    const d = document.createElement('div'); d.className = 'dm'; d.style.transform = `rotate(${a}rad) translateX(min(30vw,260px))`; $('dmg').appendChild(d); setTimeout(() => d.remove(), 800);
  }
  function updObj() { $('obj').innerHTML = `Ato I · Clube Hélio &nbsp;·&nbsp; <b>${W.killed}/${TOTAL}</b> da Mesa`; }

  // ---------- combat: hero ----------
  const hitsEnemy = (e, ax, az, dx, dz, maxT) => {
    const r = e.kind === 'brute' ? 0.6 : 0.46;
    const fx = ax - e.pos.x, fz = az - e.pos.z, b = fx * dx + fz * dz, c = fx * fx + fz * fz - r * r, h = b * b - c;
    if (h < 0) return -1; const t = -b - Math.sqrt(h); return t > 0 && t < maxT ? t : -1;
  };
  function assistDir(base, maxDeg) {
    let best = null, bd = THREE.MathUtils.degToRad(maxDeg);
    for (const e of enemies) {
      if (e.state === 'dead' || e.state === 'grabbed') continue;
      const d = Math.hypot(e.pos.x - P.pos.x, e.pos.z - P.pos.z); if (d > 26) continue;
      const a = Math.abs(angDiff(base, angTo(P.pos, e.pos))); if (a < bd && World.los(P.pos, e.pos)) { bd = a; best = e; }
    }
    return best;
  }
  function shoot(forceTarget) {
    P.rig.muzzle.getWorldPosition(muzzleW);
    let a = P.face, tgt = forceTarget || assistDir(P.face, Input.usingMouse ? 3.5 : 15);
    if (tgt) a = angTo(P.pos, tgt.pos);
    if (!P.focus && !forceTarget) a += rnd(-0.012, 0.012);
    const dx = Math.sin(a), dz = Math.cos(a), ox = P.pos.x, oz = P.pos.z, RANGE = 40;
    const wall = World.raycast(ox, oz, ox + dx * RANGE, oz + dz * RANGE);
    let tw = wall.t * RANGE, hitE = null;
    for (const e of enemies) { if (e.state === 'dead') continue; const t = hitsEnemy(e, ox, oz, dx, dz, tw); if (t > 0) { tw = t; hitE = e; } }
    const end = V3(ox + dx * tw, 1.3, oz + dz * tw);
    // bottles along the line of fire
    World.bottles.forEach(b => { if (!b.alive) return; const bx = b.m.position.x - ox, bz = b.m.position.z - oz, t = bx * dx + bz * dz; if (t < 0 || t > tw + 0.8) return; if (Math.hypot(bx - dx * t, bz - dz * t) < 0.3) { b.alive = false; b.m.visible = false; FX.glass(b.m.position, b.c); Sfx.glass(-0.6); } });
    FX.tracer(muzzleW, end); FX.flash(muzzleW, true); FX.shell(muzzleW, V3(Math.cos(a), 0, -Math.sin(a)));
    Sfx.shot(0); Sfx.shells(); Cam.shake(0.12); P.recoil = 1; stats.shots++;
    if (hitE) {
      stats.hits++;
      const precise = Input.usingMouse && Input.mouseValid && Math.hypot(Input.aimWorld.x - hitE.pos.x, Input.aimWorld.z - hitE.pos.z) < 0.5;
      const exec = hitE.state === 'down' || hitE.state === 'grabbed' || hitE.state === 'stagger';
      damageEnemy(hitE, 55, V3(dx, 0, dz), { head: precise || exec || P.focus || !!forceTarget, exec, point: end });
    } else if (wall.o) { FX.sparks(end, 8, V3(-dx, 0, -dz)); Sfx.wall(0); }
    P.ammo--; P.fireCd = 0.125;
    if (P.ammo <= 0) startReload();
  }
  function startReload() { if (P.reload > 0 || P.ammo >= P.maxAmmo) return; P.reload = 1.0; Sfx.reload(); }
  function hurt(dmg, src) {
    if (P.iframes > 0 || P.fu || !P.alive || state !== 'play') return false;
    P.hp -= dmg; stats.dmg += dmg; P.hit = 1; P.lastHurt = gt; Eng.final.uniforms.uFlash.value = 1; Cam.shake(0.38); Sfx.hurt(); stop = 0.035; hurtIndicator(src);
    combo = 0;
    if (P.hp <= 0) die();
    return true;
  }
  function die() {
    P.alive = false; P.hp = 0; slow.death = true; P.focus = false; Sfx.slowIn(); Sfx.music(0);
    feed('O RELOJOEIRO CAIU', 'r');
    setTimeout(() => { if (state === 'play') { state = 'dead'; show('dead'); } }, 2400);
  }
  function killFeed(e, o) {
    combo++; comboT = 3;
    if (combo >= 2) { $('comboX').textContent = '×' + combo; $('combo').classList.add('on'); }
    const label = o.fu ? o.fu : o.exec ? 'EXECUÇÃO' : o.head ? 'HEADSHOT' : o.friendly ? 'FOGO AMIGO' : 'DOUBLE TAP';
    feed(label, o.fu || o.head ? 'g' : '');
  }
  function damageEnemy(e, dmg, dir, o = {}) {
    if (e.state === 'dead') return;
    let d = dmg;
    if (e.armor) { d = o.fu ? 0 : 10; FX.sparks(V3(e.pos.x, 1.3, e.pos.z), 10, dir.clone().negate(), [3, 2.2, 1.2]); Sfx.wall(0); }
    else if (o.head) d = 999;
    e.hp -= d; e.hit = 1;
    if (!e.armor) { FX.bleed(V3(e.pos.x, o.head ? 1.6 : 1.25, e.pos.z), dir, o.head ? 26 : 14, o.head); o.head ? Sfx.head(0) : Sfx.flesh(0); }
    if (e.hp <= 0) return kill(e, dir, o);
    if (!e.armor && e.state !== 'down' && e.state !== 'grabbed') { if (e.token) releaseToken(e); e.state = 'stagger'; e.t = 0; e.vel.addScaledVector(dir, 2.5); }
  }
  function kill(e, dir, o = {}) {
    if (e.token) releaseToken(e);
    e.state = 'dead'; e.dead = 0.001; e.deadAt = gt; e.face = Math.atan2(-dir.x, -dir.z); e.vel.copy(dir).multiplyScalar(o.head ? 5.5 : 3.5);
    if (e.laser) e.laser.visible = false; if (e.warn) e.warn.visible = false;
    W.killed++; stats.kills++; if (o.head) stats.heads++; updObj();
    P.tempo = Math.min(1, P.tempo + (o.fu ? 0.2 : o.head ? 0.14 : 0.1));
    killFeed(e, o); Cam.shake(0.18);
    // last enemy of the wave: kill-cam
    if (!W.queue.length && alive().length === 0) {
      slow.kill = 1.5; Cam.override = V3(e.pos.x, 1, e.pos.z).lerp(P.pos, 0.35); Cam.overrideW = 1; Cam.zoomT = 0.55; Cam.pitchAddT = -14; Sfx.slowIn();
      setTimeout(() => { Cam.overrideW = 0; Cam.zoomT = 1; Cam.pitchAddT = 0; }, 1500);
    }
    const bodies = enemies.filter(x => x.state === 'dead'); if (bodies.length > 14) { const b = bodies[0]; removeEnemy(b); enemies.splice(enemies.indexOf(b), 1); }
  }

  // ---------- gun-fu ----------
  function fuTarget() {
    let best = null, bs = 1e9;
    for (const e of enemies) {
      if (e.state === 'dead' || e.state === 'enter' || e.state === 'grabbed') continue;
      const d = Math.hypot(e.pos.x - P.pos.x, e.pos.z - P.pos.z), counter = e.kind === 'knife' && (e.state === 'windup' || e.state === 'lunge');
      const range = counter ? 3.8 : e.state === 'down' ? 3.6 : 3.2; if (d > range) continue;
      if (!World.los(P.pos, e.pos)) continue;
      const s = d + Math.abs(angDiff(P.face, angTo(P.pos, e.pos))) * 0.8 - (counter ? 3 : 0);
      if (s < bs) { bs = s; best = e; }
    }
    return best;
  }
  function startFu(e) {
    let type;
    if (e.kind === 'knife' && (e.state === 'windup' || e.state === 'lunge')) type = 'counter';
    else if (e.state === 'down') type = 'execute';
    else if (e.armor) type = 'break';
    else { const other = enemies.some(o => o !== e && o.state !== 'dead' && o.pos.distanceTo(e.pos) < 6); const r = Math.random(); type = other && r < 0.5 ? 'throw' : r < 0.5 ? 'strike' : r < 0.78 ? 'kick' : 'throw'; }
    if (e.token) releaseToken(e);
    const dir = V3(e.pos.x - P.pos.x, 0, e.pos.z - P.pos.z).normalize();
    const stand = e.pos.clone().addScaledVector(dir, type === 'execute' ? -1.1 : -0.85);
    let throwTo = null;
    if (type === 'throw') {
      const o = enemies.filter(o => o !== e && o.state !== 'dead' && o.state !== 'enter').sort((a, b) => a.pos.distanceTo(e.pos) - b.pos.distanceTo(e.pos))[0];
      const td = o && o.pos.distanceTo(P.pos) < 9 ? V3(o.pos.x - stand.x, 0, o.pos.z - stand.z).normalize() : dir.clone().negate();
      throwTo = stand.clone().addScaledVector(td, 1.6); World.collide(throwTo, 0.4); throwTo.victim = o && o.pos.distanceTo(throwTo) < 3 ? o : null;
    }
    P.fu = { type, e, t: 0, from: P.pos.clone(), stand, dir, ev: {}, throwFrom: e.pos.clone(), throwTo, dur: { strike: 0.56, counter: 0.5, kick: 0.72, throw: 0.82, break: 0.62, execute: 0.38 }[type] };
    e.state = 'grabbed'; e.t = 0; e.vel.set(0, 0, 0); if (e.laser) e.laser.visible = false; if (e.warn) e.warn.visible = false;
    P.roll = -1; P.reload = Math.min(P.reload, 0);
    slow.fu = 1; Cam.override = P.pos.clone().lerp(e.pos, 0.5); Cam.overrideW = 0.85; Cam.zoomT = 0.62; Cam.pitchAddT = -9;
    Sfx.whoosh(0);
    if (type === 'counter') { feed('CONTRA-ATAQUE', 'g'); Sfx.slowIn(); }
  }
  function fuShot(e, head = true) {
    P.rig.muzzle.getWorldPosition(muzzleW);
    const end = V3(e.pos.x, e.state === 'down' ? 0.4 : 1.6, e.pos.z);
    FX.tracer(muzzleW, end, 0.05); FX.flash(muzzleW, true, 1.3); FX.shell(muzzleW, V3(P.fu.dir.z, 0, -P.fu.dir.x)); Sfx.shot(0); Sfx.shells(); Cam.shake(0.3); stop = 0.06; P.recoil = 1;
    stats.shots++; stats.hits++;
  }
  function updateFu(rdt) {
    const F = P.fu, e = F.e; F.t += rdt; const t = F.t;
    const once = (k, at, fn) => { if (!F.ev[k] && t >= at) { F.ev[k] = 1; fn(); } };
    // dash to the stand point
    const k = clamp(t / 0.12, 0, 1), ease = 1 - Math.pow(1 - k, 3);
    if (F.type !== 'throw' || t < 0.14) P.pos.lerpVectors(F.from, F.stand, ease);
    P.face = turn(P.face, angTo(P.pos, e.pos), rdt * 30);
    P.aimPose = 1; P.iframes = Math.max(P.iframes, 0.3);
    const dirN = F.dir;
    if (F.type === 'strike' || F.type === 'counter') {
      P.strike = t > 0.08 && t < 0.3 ? (t - 0.08) / 0.22 : 0;
      once('hit', 0.16, () => { e.hit = 1; Sfx.punch(0); Cam.shake(0.32); stop = 0.05; FX.bleed(V3(e.pos.x, 1.55, e.pos.z), dirN, 6); e.pos.addScaledVector(dirN, 0.25); });
      once('shot', F.type === 'counter' ? 0.3 : 0.36, () => { fuShot(e); kill(e, dirN, { head: true, fu: F.type === 'counter' ? 'CONTRA-ATAQUE' : 'GUN-FU' }); FX.bleed(V3(e.pos.x, 1.6, e.pos.z), dirN, 30, true); Sfx.head(0); });
    } else if (F.type === 'kick') {
      P.kick = t > 0.1 && t < 0.42 ? (t - 0.1) / 0.32 : 0;
      once('hit', 0.22, () => { Sfx.punch(0); Cam.shake(0.4); stop = 0.06; e.state = 'down'; e.down = 0.05; e.downT = 0; e.vel.copy(dirN).multiplyScalar(9); e.face = Math.atan2(-dirN.x, -dirN.z); });
      once('s1', 0.44, () => { fuShot(e); FX.bleed(V3(e.pos.x, 0.6, e.pos.z), dirN, 12); Sfx.flesh(0); });
      once('s2', 0.56, () => { fuShot(e); kill(e, dirN, { head: true, fu: 'GUN-FU' }); FX.bleed(V3(e.pos.x, 0.5, e.pos.z), dirN, 20, true); });
    } else if (F.type === 'throw') {
      once('grab', 0.13, () => { Sfx.punch(0); e.hit = 1; stop = 0.03; });
      if (t >= 0.14 && t <= 0.44) {
        const q = (t - 0.14) / 0.3, qe = q * q * (3 - 2 * q);
        e.pos.lerpVectors(F.throwFrom, F.throwTo, qe);
        e.rig.root.position.copy(e.pos); e.rig.root.position.y = Math.sin(qe * Math.PI) * 1.5;
        e.face = angTo(F.throwTo, P.pos); e.rig.tilt.rotation.x = -qe * Math.PI * 1.5; e.override = true;
        P.face = angTo(P.pos, e.pos); P.strike = Math.sin(q * Math.PI) * 0.6;
      }
      once('slam', 0.44, () => {
        e.override = false; e.state = 'down'; e.down = 1; e.downT = 0; e.rig.root.position.y = 0; e.face = angTo(e.pos, P.pos);
        Sfx.slam(); Cam.shake(0.55); stop = 0.07; FX.dust(e.pos, 18);
        const v = F.throwTo.victim; if (v && v.state !== 'dead' && v.pos.distanceTo(e.pos) < 2.6) { if (v.token) releaseToken(v); v.state = 'down'; v.down = 0.05; v.downT = 0; v.vel.copy(V3(v.pos.x - e.pos.x, 0, v.pos.z - e.pos.z).normalize().multiplyScalar(5)); feed('ARREMESSO', 'g'); }
      });
      once('shot', 0.62, () => { fuShot(e); const d = V3(e.pos.x - P.pos.x, 0, e.pos.z - P.pos.z).normalize(); kill(e, d, { head: true, fu: 'GUN-FU' }); FX.bleed(V3(e.pos.x, 0.3, e.pos.z), d, 24, true); Sfx.head(0); });
    } else if (F.type === 'break') {
      P.strike = t > 0.06 && t < 0.26 ? (t - 0.06) / 0.2 : 0; P.kick = t > 0.26 && t < 0.56 ? (t - 0.26) / 0.3 : 0;
      once('hit', 0.14, () => { Sfx.punch(0); Cam.shake(0.3); stop = 0.04; e.hit = 1; });
      once('kick', 0.38, () => { e.armor = false; Sfx.slam(); Sfx.glass(0); Cam.shake(0.55); stop = 0.08; FX.sparks(V3(e.pos.x, 1.3, e.pos.z), 30, dirN, [3, 1, 0.6]); e.state = 'down'; e.down = 0.05; e.downT = -0.6; e.vel.copy(dirN).multiplyScalar(7); e.face = Math.atan2(-dirN.x, -dirN.z); feed('ARMADURA QUEBRADA', 'g'); });
    } else if (F.type === 'execute') {
      once('shot', 0.16, () => { fuShot(e); kill(e, dirN, { head: true, exec: true, fu: 'EXECUÇÃO' }); FX.bleed(V3(e.pos.x, 0.3, e.pos.z), dirN, 22, true); Sfx.head(0); });
    }
    Cam.override = P.pos.clone().lerp(e.pos, 0.5);
    if (t >= F.dur) {
      P.fu = null; P.strike = 0; P.kick = 0; slow.fu = 0; Cam.overrideW = 0; Cam.zoomT = 1; Cam.pitchAddT = 0; P.iframes = 0.25;
      if (F.type !== 'break') { P.hp = Math.min(100, P.hp + 12); stats.fus++; }
    }
  }

  // ---------- enemy AI ----------
  let tokens = 0, lungers = 0;
  const releaseToken = e => { if (e.token) { e.token = false; tokens = Math.max(0, tokens - 1); } if (e.laser) e.laser.visible = false; };
  function pickDest(e) {
    const [a, b] = e.T.pref; let best = null;
    for (let i = 0; i < 10; i++) {
      const ang = Math.random() * Math.PI * 2, r = rnd(a, b);
      const p = V3(P.pos.x + Math.sin(ang) * r, 0, P.pos.z + Math.cos(ang) * r);
      p.x = clamp(p.x, -18.5, 18.5); p.z = clamp(p.z, -12.5, 12.5); World.collide(p, 0.6);
      best = p; if (World.los(p, P.pos)) break;
    }
    e.dest = best; e.repick = rnd(1.8, 3.2);
  }
  function fireEnemy(e) {
    e.rig.root.updateMatrixWorld(true); const m = V3(); e.rig.muzzle.getWorldPosition(m); m.y = 1.25;
    const pellets = e.kind === 'brute' ? 5 : 1, spread = e.kind === 'brute' ? 0.28 : 0.035;
    for (let i = 0; i < pellets; i++) { const a = e.face + (pellets > 1 ? (i / (pellets - 1) - 0.5) * spread : rnd(-spread, spread)); FX.fireRound(m, dirOf(a), e.T.bspeed * rnd(0.95, 1.05), e.T.dmg); FX.rounds.find(r => r.live && r.x === m.x && r.z === m.z) }
    FX.flash(m, false, e.kind === 'brute' ? 1.6 : 1); const pan = clamp((e.pos.x - P.pos.x) / 14, -1, 1); Sfx.eshot(pan, e.pos.distanceTo(P.pos)); e.recoil = 1; Cam.shake(0.04);
    FX.rounds.forEach(r => { if (r.live && !r.owner) r.owner = e; });
  }
  function updEnemy(e, dt) {
    const R = e.rig, toP = V3(P.pos.x - e.pos.x, 0, P.pos.z - e.pos.z), dist = toP.length();
    e.hit = Math.max(0, e.hit - dt * 4); e.recoil = Math.max(0, e.recoil - dt * 8); e.t += dt; e.cd -= dt;
    let want = V3(), speed = e.T.speed, faceT = angTo(e.pos, P.pos), aim = 1, turnRate = 9;
    const pAlive = P.alive && state === 'play';
    switch (e.state) {
      case 'enter': {
        want.set(e.door.x - e.pos.x, 0, e.door.z - e.pos.z); if (want.length() < 0.5) { e.state = 'move'; e.t = 0; } faceT = Math.atan2(want.x, want.z); aim = 0.4; break;
      }
      case 'move': {
        if (e.kind === 'knife') {
          want.copy(toP); faceT = Math.atan2(toP.x, toP.z); aim = 0.6;
          if (pAlive && dist < 2.9 && lungers === 0 && e.cd <= 0 && !P.fu) { e.state = 'windup'; e.t = 0; lungers++; Sfx.knife(0); }
        } else {
          e.repick -= dt; if (!e.dest || e.repick <= 0 || e.pos.distanceTo(e.dest) < 0.6) pickDest(e);
          want.set(e.dest.x - e.pos.x, 0, e.dest.z - e.pos.z); if (want.length() < 0.4) want.set(0, 0, 0);
          speed *= dist > 14 ? 1.2 : 0.8;
          if (pAlive && e.cd <= 0 && tokens < 2 && dist < 22 && !P.fu && World.los(e.pos, P.pos)) { e.state = 'aim'; e.t = 0; e.token = true; tokens++; Sfx.laser(clamp((e.pos.x - P.pos.x) / 14, -1, 1)); }
        }
        break;
      }
      case 'aim': {
        turnRate = e.kind === 'brute' ? 2.0 : 2.7; speed = 0; e.aimT = e.t / e.T.aim;
        if (e.t >= e.T.aim) { e.state = 'fire'; e.t = 0; e.burst = e.T.burst; e.shotT = 0; }
        if (!pAlive) { releaseToken(e); e.state = 'move'; }
        break;
      }
      case 'fire': {
        speed = 0; turnRate = 1.4; e.shotT -= dt;
        if (e.shotT <= 0 && e.burst > 0) { fireEnemy(e); e.burst--; e.shotT = 0.17; }
        if (e.burst <= 0 && e.shotT <= 0) { releaseToken(e); e.state = 'recover'; e.t = 0; e.cd = rnd(...e.T.cd); }
        break;
      }
      case 'recover': { speed *= 0.5; if (e.dest) want.set(e.dest.x - e.pos.x, 0, e.dest.z - e.pos.z); if (e.t > 0.55) { e.state = 'move'; e.t = 0; } aim = 0.7; break; }
      case 'windup': {
        speed = 0; turnRate = 6; aim = 1; e.aimT = e.t / 0.42;
        if (e.t > 0.42) { e.state = 'lunge'; e.t = 0; e.lungeDir = dirOf(e.face); e.lungeHit = false; Sfx.whoosh(0); }
        break;
      }
      case 'lunge': {
        turnRate = 0; faceT = e.face; speed = 0; e.pos.addScaledVector(e.lungeDir, 13 * dt);
        if (!e.lungeHit && dist < 1.0) { e.lungeHit = true; if (hurt(e.T.dmg, V3(e.pos.x, 1, e.pos.z))) FX.bleed(V3(P.pos.x, 1.2, P.pos.z), e.lungeDir, 10); }
        if (e.t > 0.26) { e.state = 'recover'; e.t = -0.5; e.cd = rnd(...e.T.cd); lungers = Math.max(0, lungers - 1); }
        break;
      }
      case 'stagger': { speed = 0; turnRate = 0; aim = 0.3; if (e.t > (e.kind === 'knife' ? 0.3 : 0.45)) { e.state = 'move'; e.t = 0; e.cd = Math.max(e.cd, 0.4); } break; }
      case 'down': {
        speed = 0; turnRate = 0; faceT = e.face; e.downT += dt;
        if (e.downT < 2.2) e.down = Math.min(1, e.down + dt * 3); else { e.down -= dt * 2.2; if (e.down <= 0) { e.down = 0; e.state = 'recover'; e.t = 0; } }
        break;
      }
      case 'grabbed': { speed = 0; turnRate = 0; faceT = e.face; break; }
      case 'dead': { speed = 0; turnRate = 0; faceT = e.face; e.dead = Math.min(1.6, e.dead + dt * 2.0); if (e.dead >= 1 && !e.pooled) { e.pooled = true; FX.pool(e.pos.x - Math.sin(e.face) * 0.9, e.pos.z - Math.cos(e.face) * 0.9); } break; }
    }
    if (e.state !== 'windup' && e.state !== 'lunge' && e.wasLunger) { }
    // steering
    if (want.lengthSq() > 0.0001 && speed > 0) {
      want.normalize();
      for (const o of enemies) { if (o === e || o.state === 'dead') continue; const dx = e.pos.x - o.pos.x, dz = e.pos.z - o.pos.z, d = Math.hypot(dx, dz); if (d < 1.3 && d > 0.01) { want.x += dx / d * (1.3 - d) * 1.5; want.z += dz / d * (1.3 - d) * 1.5; } }
      if (e.kind !== 'knife' && dist < 3) want.addScaledVector(toP.clone().normalize(), -1);
      want.normalize().multiplyScalar(speed);
    } else want.set(0, 0, 0);
    if (e.state === 'dead' || e.state === 'down') e.vel.multiplyScalar(Math.max(0, 1 - dt * 5));
    else e.vel.lerp(want, Math.min(1, dt * 8));
    if (!e.override) {
      e.pos.addScaledVector(e.vel, dt);
      if (e.state !== 'enter' && e.state !== 'dead') World.collide(e.pos, 0.42);
      else if (e.state === 'dead') World.collide(e.pos, 0.3);
      if (e.state !== 'enter' && e.state !== 'dead') { e.pos.x = clamp(e.pos.x, -19.5, 19.5); e.pos.z = clamp(e.pos.z, -13.5, 13.5); }
      if (turnRate > 0) e.face = turn(e.face, faceT, turnRate * dt);
      R.root.position.set(e.pos.x, 0, e.pos.z); R.root.rotation.y = e.face;
    } else R.root.rotation.y = e.face;
    // animate
    const lv = V3(e.vel.x, 0, e.vel.z), sp = lv.length(), fd = dirOf(e.face);
    const fwd = sp > 0.1 ? (lv.x * fd.x + lv.z * fd.z) / sp : 1, side = sp > 0.1 ? (lv.x * fd.z - lv.z * fd.x) / sp : 0;
    if (!e.override) Actors.animate(R, dt, { speed: e.state === 'dead' || e.state === 'down' ? 0 : sp, fwd, side, aim: e.state === 'stagger' ? 0.3 : aim, roll: -1, hit: e.hit, dead: e.state === 'dead' ? Math.min(1, e.dead) : 0, down: e.state === 'down' ? e.down : 0, recoil: e.recoil, kind: e.kind, strike: e.state === 'lunge' ? Math.min(1, e.t / 0.26) : 0 });
    // telegraphs
    if (e.laser) {
      const on = e.state === 'aim' || e.state === 'fire';
      e.laser.visible = on;
      if (on) {
        R.root.updateMatrixWorld(true); const m = V3(); R.muzzle.getWorldPosition(m); m.y = 1.25;
        const d = dirOf(e.face), hit = World.raycast(m.x, m.z, m.x + d.x * 30, m.z + d.z * 30);
        let len = hit.t * 30; const pp = P.pos, t = (pp.x - m.x) * d.x + (pp.z - m.z) * d.z; if (t > 0 && t < len && Math.hypot(pp.x - m.x - d.x * t, pp.z - m.z - d.z * t) < 0.45) len = t;
        e.laser.position.copy(m); e.laser.lookAt(m.x + d.x, m.y, m.z + d.z); e.laser.scale.set(0.025, 0.025, len);
        const blink = e.state === 'aim' && e.aimT > 0.75 ? (Math.sin(gt * 70) > 0 ? 1 : 0.3) : 0.55;
        e.laser.material.opacity = e.state === 'fire' ? 0.25 : (0.2 + e.aimT * 0.5) * blink;
      }
    }
    if (e.warn) {
      const on = e.state === 'windup'; e.warn.visible = on;
      if (on) { e.warn.position.set(e.pos.x, 0.05, e.pos.z); e.warn.material.opacity = 0.4 + 0.6 * (Math.sin(gt * 40) * 0.5 + 0.5); e.warn.scale.setScalar(1.4 - e.aimT * 0.5); }
    }
    if ((e.state === 'windup' || e.state === 'lunge') === false && e.lungerFlag) e.lungerFlag = false;
  }

  // ---------- enemy rounds ----------
  function updRounds(dt) {
    for (const r of FX.rounds) {
      if (!r.live) continue;
      const nx = r.x + r.vx * dt, nz = r.z + r.vz * dt;
      const w = World.raycast(r.x, r.z, nx, nz);
      // hero
      const sx = nx - r.x, sz = nz - r.z, L2 = sx * sx + sz * sz;
      let tt = L2 > 0 ? clamp(((P.pos.x - r.x) * sx + (P.pos.z - r.z) * sz) / L2, 0, 1) : 0;
      const cx = r.x + sx * tt - P.pos.x, cz = r.z + sz * tt - P.pos.z, pd = Math.hypot(cx, cz);
      if (P.alive && state === 'play' && tt <= w.t) {
        if (pd < 0.42 && P.iframes <= 0 && !P.fu) { if (hurt(r.dmg, V3(r.x, 1, r.z))) { FX.bleed(V3(P.pos.x, 1.2, P.pos.z), V3(r.vx, 0, r.vz).normalize(), 10); Sfx.flesh(0); } r.live = false; r.o.visible = false; continue; }
        if (pd < 1.15 && (P.iframes > 0 && P.roll >= 0) && !P.perfectUsed && !r.near) { r.near = true; P.perfectUsed = true; perfectDodge(); }
      }
      // other enemies (friendly fire)
      let hitE = null;
      for (const e of enemies) { if (e.state === 'dead' || e === r.owner || e.state === 'enter') continue; const ex = r.x + sx * 0.5 - e.pos.x, ez = r.z + sz * 0.5 - e.pos.z; if (Math.hypot(ex, ez) < 0.45) { hitE = e; break; } }
      if (hitE) { damageEnemy(hitE, 45, V3(r.vx, 0, r.vz).normalize(), { friendly: true }); r.live = false; r.o.visible = false; continue; }
      if (w.t < 1) { FX.sparks(V3(r.x + sx * w.t, r.y, r.z + sz * w.t), 5, V3(-r.vx, 0, -r.vz).normalize()); r.live = false; r.o.visible = false; continue; }
      r.x = nx; r.z = nz; r.life -= dt; r.o.position.set(r.x, r.y, r.z);
      if (r.life <= 0) { r.live = false; r.o.visible = false; r.owner = null; }
    }
  }
  function perfectDodge() { slow.dodge = 0.9; P.tempo = Math.min(1, P.tempo + 0.25); stats.perfect++; feed('ESQUIVA PERFEITA', 'g'); Sfx.perfect(); Sfx.slowIn(); }

  // ---------- hero update ----------
  const tmp = V3();
  function updHero(rdt, wdt) {
    const pdt = P.focus ? rdt * 0.85 : wdt; // in bullet time the hero keeps near-normal speed
    P.hit = Math.max(0, P.hit - rdt * 4); P.recoil = Math.max(0, P.recoil - rdt * 9);
    P.iframes -= pdt; P.fireCd -= pdt;
    if (!P.alive) {
      P.dead = Math.min(1.5, P.dead + wdt * 1.6);
      Actors.animate(P.rig, wdt, { speed: 0, fwd: 1, side: 0, aim: 0, roll: -1, hit: 0, dead: Math.min(1, P.dead), down: 0, recoil: 0, kind: 'hero' });
      P.rig.root.position.set(P.pos.x, 0, P.pos.z); P.rig.root.rotation.y = P.face;
      return;
    }
    if (P.reload > 0) { P.reload -= pdt; if (P.reload <= 0) { P.reload = 0; P.ammo = P.maxAmmo; } }
    // aim direction
    let aimDir = null;
    if (Input.aimActive) aimDir = Math.atan2(Input.aim.x, Input.aim.y);
    else if (Input.usingMouse && Input.mouseValid) { const dx = Input.aimWorld.x - P.pos.x, dz = Input.aimWorld.z - P.pos.z; if (dx * dx + dz * dz > 0.2) aimDir = Math.atan2(dx, dz); }
    else { // touch/pad without right stick: face the closest threat, else movement
      let best = null, bd = 13; for (const e of enemies) { if (e.state === 'dead' || e.state === 'enter') continue; const d = e.pos.distanceTo(P.pos); if (d < bd && World.los(P.pos, e.pos)) { bd = d; best = e; } }
      if (best) aimDir = angTo(P.pos, best.pos); else if (Input.move.lengthSq() > 0.05) aimDir = Math.atan2(Input.move.x, Input.move.y);
    }
    if (P.fu) updateFu(rdt);
    else if (P.roll >= 0) {
      P.roll += pdt / 0.5; const sp = 11.5 * (1 - P.roll * 0.65);
      P.pos.addScaledVector(P.rollDir, sp * pdt); P.face = Math.atan2(P.rollDir.x, P.rollDir.z);
      if (P.roll >= 1) { P.roll = -1; if (aimDir !== null) P.face = aimDir; }
      P.vel.copy(P.rollDir).multiplyScalar(4);
    } else {
      const desired = V3(Input.move.x, 0, Input.move.y).multiplyScalar(6.4);
      P.vel.lerp(desired, Math.min(1, pdt * 14)); P.pos.addScaledVector(P.vel, pdt);
      if (aimDir !== null) P.face = turn(P.face, aimDir, pdt * 22);
      if (Input.take('roll')) { const m = Input.move.lengthSq() > 0.04 ? V3(Input.move.x, 0, Input.move.y).normalize() : dirOf(P.face); P.rollDir.copy(m); P.roll = 0; P.iframes = 0.42; P.perfectUsed = false; Sfx.whoosh(0); }
      if (Input.take('fu')) { const t = fuTarget(); if (t) startFu(t); else { P.strike = 0.01; Sfx.whoosh(0); } }
      if (Input.take('reload')) startReload();
      if (Input.fire && P.fireCd <= 0 && P.reload <= 0) { if (P.ammo > 0) shoot(); else { Sfx.empty(); P.fireCd = 0.25; startReload(); } }
      if (P.strike > 0 && !P.fu) { P.strike += pdt * 4; if (P.strike >= 1) P.strike = 0; }
    }
    if (Input.take('time')) { if (P.focus) { P.focus = false; Sfx.slowOut(); } else if (P.tempo >= 0.25) { P.focus = true; Sfx.slowIn(); feed('TEMPO DO RELOJOEIRO', 'g'); } }
    if (P.focus) { P.tempo -= rdt * 0.22; P.tickT -= rdt; if (P.tickT <= 0) { P.tickT = 0.5; Sfx.tick(P.beatT = !P.beatT); } if (P.tempo <= 0) { P.tempo = 0; P.focus = false; Sfx.slowOut(); } }
    Input.take('roll'); Input.take('fu');
    World.collide(P.pos, 0.4); P.pos.x = clamp(P.pos.x, -19.5, 19.5); P.pos.z = clamp(P.pos.z, -13.5, 13.4);
    if (gt - P.lastHurt > 3.5 && P.hp < 60) P.hp = Math.min(60, P.hp + rdt * 7);
    // pose
    const R = P.rig, sp = Math.hypot(P.vel.x, P.vel.z), fd = dirOf(P.face);
    const fwd = sp > 0.1 ? (P.vel.x * fd.x + P.vel.z * fd.z) / sp : 1, side = sp > 0.1 ? (P.vel.x * fd.z - P.vel.z * fd.x) / sp : 0;
    P.aimPose += ((P.reload > 0 ? 0.35 : 1) - P.aimPose) * Math.min(1, rdt * 12);
    R.root.position.set(P.pos.x, 0, P.pos.z); R.root.rotation.y = P.face;
    Actors.animate(R, pdt, { speed: P.roll >= 0 ? 0 : sp, fwd, side, aim: P.aimPose, roll: P.roll, hit: P.hit, dead: 0, down: 0, recoil: P.recoil, kind: 'hero', strike: P.strike, kick: P.kick });
    if (P.reload > 0) { R.AL.sh.rotation.x = -0.9; R.AL.el.rotation.x = -1.2; }
  }

  // ---------- cutscene ----------
  const cineCast = [];
  let ct = 0, cineEv = 0, skipHold = 0;
  const black = document.createElement('div'); black.style.cssText = 'position:fixed;inset:0;background:#000;opacity:0;pointer-events:none;transition:opacity .35s;z-index:4'; document.body.appendChild(black);
  const SUBS = [
    [0.8, 4.3, 'ELIAS VARGA', 'Sete anos consertando relógios. Sete anos sem ouvir um tiro.'],
    [4.8, 8.4, 'ELIAS VARGA', 'Aí a Mesa queimou a minha oficina. E levou o Tomás, meu aprendiz.'],
    [8.8, 12.0, 'SEGURANÇA DA MESA', 'O Relojoeiro. Disseram que você viria. Disseram que estaria enferrujado.'],
    [12.3, 14.0, 'ELIAS VARGA', 'Eu conserto coisas enferrujadas.']
  ];
  function sub(who, txt) { const s = $('sub'); if (!txt) { s.classList.remove('on'); return; } s.innerHTML = ''; const w = document.createElement('span'); w.className = 'who'; w.textContent = who; s.append(w, document.createTextNode(txt)); s.classList.add('on'); }
  function cut(pos, look, fov = 34, k = 2) { Cam.cine = { pos: pos.clone(), look: look.clone(), fov, k }; Cam.cur.copy(pos); Cam.curLook.copy(look); camera.fov = fov; }
  function startCutscene() {
    resetFight(0); state = 'cine'; ct = 0; cineEv = 0; skipHold = 0;
    World.setFacade(true); World.southGate.off = true;
    P.pos.set(0, 0, 27); P.face = Math.PI; P.aimPose = 0;
    cineCast.forEach(c => Actors.remove(c.rig)); cineCast.length = 0;
    const b1 = { rig: Actors.makeHuman('gun'), pos: V3(0.4, 0, 16.6), face: 0, aim: 0, dead: 0 }, b2 = { rig: Actors.makeHuman('gun'), pos: V3(-2.4, 0, 16.3), face: 0.5, aim: 0, dead: 0 };
    cineCast.push(b1, b2);
    document.body.classList.add('cine'); $('skip').classList.remove('hide'); hideAll(); Sfx.music(0);
    cut(V3(2.2, 1.5, 31.5), V3(0, 2.2, 15), 36);
  }
  function updCutscene(rdt, wdt) {
    ct += rdt;
    const [b1, b2] = cineCast;
    // hero walk
    let walking = ct < 8.5 || (ct > 15.8 && ct < 18.2);
    if (ct < 8.5) { P.pos.z = 27 - ct * 0.99; P.face = Math.PI; }
    const lookHead = V3(P.pos.x, 1.62, P.pos.z);
    SUBS.forEach(([a, b, w, t], i) => { if (ct >= a && cineEv === i * 2) { sub(w, t); cineEv++; } if (ct >= b && cineEv === i * 2 + 1) { sub('', ''); cineEv++; } });
    if (ct < 4.5) { Cam.cine.look.set(0, 2.2 - ct * 0.12, 15); Cam.cine.pos.set(2.2 - ct * 0.3, 1.5 + ct * 0.35, 31.5 - ct * 0.2); Cam.cine.k = 3; }
    else if (ct < 8.5) { if (!updCutscene.s2) { updCutscene.s2 = 1; cut(V3(P.pos.x + 1.5, 0.75, P.pos.z - 3.6), V3(P.pos.x, 1.35, P.pos.z), 34); } Cam.cine.pos.set(P.pos.x + 1.5 - (ct - 4.5) * 0.12, 0.75, P.pos.z - 3.6 + (ct - 4.5) * 0.12); Cam.cine.look.set(P.pos.x, 1.4, P.pos.z); Cam.cine.k = 6; }
    else if (ct < 12.1) { if (!updCutscene.s3) { updCutscene.s3 = 1; cut(V3(P.pos.x - 1.15, 1.95, P.pos.z + 2.9), V3(0.4, 1.55, 16.6), 30); } Cam.cine.pos.set(P.pos.x - 1.15 + (ct - 8.5) * 0.05, 1.95, P.pos.z + 2.9 - (ct - 8.5) * 0.1); Cam.cine.k = 3; }
    else if (ct < 15.4) {
      if (!updCutscene.s4) { updCutscene.s4 = 1; cut(V3(4.2, 1.45, 17.9), V3(0, 1.35, 17.6), 34); }
      Cam.cine.pos.set(4.2 - (ct - 12.1) * 0.35, 1.45, 17.9); Cam.cine.k = 3;
      if (ct > 13.9) { b1.aim = Math.min(1, b1.aim + rdt * 3); b2.aim = Math.min(1, b2.aim + rdt * 2.5); }
      if (ct > 14.05 && !updCutscene.slow) { updCutscene.slow = 1; slow.cine = 0.18; Sfx.slowIn(); }
      if (ct > 14.05) { P.aimPose = Math.min(1, P.aimPose + rdt * 9); P.face = turn(P.face, angTo(P.pos, ct < 14.6 ? b1.pos : b2.pos), rdt * 10); }
      const cineShot = (b, k) => { if (!b.dead && !updCutscene[k]) { updCutscene[k] = 1; P.rig.root.updateMatrixWorld(true); P.rig.muzzle.getWorldPosition(muzzleW); const end = V3(b.pos.x, 1.6, b.pos.z); FX.tracer(muzzleW, end, 0.05); FX.flash(muzzleW, true, 1.3); Sfx.shot(0); Sfx.head(0); Cam.shake(0.25); const d = V3(b.pos.x - P.pos.x, 0, b.pos.z - P.pos.z).normalize(); FX.bleed(end, d, 26, true); b.dead = 0.001; b.face = Math.atan2(-d.x, -d.z); P.recoil = 1; } };
      if (ct > 14.4) cineShot(b1, 'k1');
      if (ct > 14.85) cineShot(b2, 'k2');
      if (ct > 15.1 && slow.cine < 1) { slow.cine = 1; Sfx.slowOut(); }
    } else if (ct < 15.8) { black.style.opacity = 1; }
    else {
      if (!updCutscene.s5) {
        updCutscene.s5 = 1; World.setFacade(false); P.pos.set(0, 0, 15.6); P.face = Math.PI; black.style.opacity = 0; Sfx.music(1); Sfx.titleHit();
        cut(V3(0, 4.5, 22), V3(0, 1, 12), 40, 1.1); chapter('ATO I', 'Clube Hélio', 3.2);
      }
      if (ct < 18.2) { P.pos.z = 15.6 - (ct - 15.8) * 1.4; }
      const m = Cam.modes[Cam.mode], p = THREE.MathUtils.degToRad(m.pitch), d = m.dist * (camera.aspect < 1 ? 1.45 : camera.aspect < 1.4 ? 1.15 : 1);
      Cam.cine.pos.set(P.pos.x, 0.8 + Math.sin(p) * d, P.pos.z + Math.cos(p) * d); Cam.cine.look.set(P.pos.x, 0.8, P.pos.z); Cam.cine.fov = m.fov; Cam.cine.k = 1.3;
      if (ct > 19.0) beginPlay();
    }
    // animate the cast
    if (ct < 15.8) {
      const sp = walking ? 0.99 : 0;
      P.rig.root.position.set(P.pos.x, 0, P.pos.z); P.rig.root.rotation.y = P.face;
      Actors.animate(P.rig, wdt, { speed: sp, fwd: 1, side: 0, aim: P.aimPose, roll: -1, hit: 0, dead: 0, down: 0, recoil: P.recoil, kind: 'hero' });
    } else {
      P.rig.root.position.set(P.pos.x, 0, P.pos.z); P.rig.root.rotation.y = P.face;
      Actors.animate(P.rig, wdt, { speed: ct < 18.2 ? 1.4 : 0, fwd: 1, side: 0, aim: 1, roll: -1, hit: 0, dead: 0, down: 0, recoil: 0, kind: 'hero' });
    }
    P.recoil = Math.max(0, P.recoil - rdt * 6);
    cineCast.forEach(b => {
      if (b.dead > 0) b.dead = Math.min(1.5, b.dead + wdt * 2); else b.face = angTo(b.pos, P.pos);
      b.rig.root.position.set(b.pos.x - (b.dead > 0 ? Math.sin(b.face) * Math.min(1, b.dead) * 0.7 : 0), 0, b.pos.z - (b.dead > 0 ? Math.cos(b.face) * Math.min(1, b.dead) * 0.7 : 0)); b.rig.root.rotation.y = b.face;
      Actors.animate(b.rig, wdt, { speed: 0, fwd: 1, side: 0, aim: b.aim, roll: -1, hit: 0, dead: Math.min(1, b.dead), down: 0, recoil: 0, kind: 'gun' });
      if (b.dead >= 1 && !b.pooled) { b.pooled = 1; FX.pool(b.pos.x - Math.sin(b.face) * 1.2, b.pos.z - Math.cos(b.face) * 1.2); }
    });
    // hold to skip
    if (Input.holdSkip || skipPress) skipHold += rdt; else skipHold = Math.max(0, skipHold - rdt * 2);
    $('skip').style.setProperty('--p', Math.min(1, skipHold / 0.8));
    if (skipHold > 0.8) beginPlay();
  }
  let skipPress = false;
  const sk = $('skip');
  sk.addEventListener('pointerdown', e => { e.stopPropagation(); skipPress = true; }); addEventListener('pointerup', () => skipPress = false);
  function clearCineFlags() { ['s2', 's3', 's4', 's5', 'slow', 'k1', 'k2'].forEach(k => delete updCutscene[k]); }

  // ---------- play flow ----------
  function resetFight(wave) {
    enemies.forEach(removeEnemy); enemies.length = 0; FX.reset(); tokens = 0; lungers = 0;
    Object.assign(P, { hp: 100, ammo: 15, reload: 0, fireCd: 0, roll: -1, iframes: 0, focus: false, fu: null, hit: 0, alive: true, dead: 0, strike: 0, kick: 0, tempo: wave > 0 ? 0.5 : 0.4 });
    P.vel.set(0, 0, 0); P.pos.set(0, 0, 12); P.face = Math.PI;
    Object.assign(slow, { fu: 0, dodge: 0, kill: 0, focus: false, death: false, cine: 1 });
    Cam.override = null; Cam.overrideW = 0; Cam.zoomT = 1; Cam.pitchAddT = 0; Cam.yaw = 0;
    W.killed = WAVES.slice(0, wave).reduce((s, w) => s + w.q.length, 0); W.done = false;
    if (wave === 0) Object.keys(stats).forEach(k => stats[k] = 0);
    combo = 0; $('combo').classList.remove('on');
    World.bottles.forEach(b => { b.alive = true; b.m.visible = true; });
  }
  function beginPlay(wave = 0) {
    if (state === 'cine') { sub('', ''); black.style.opacity = 0; clearCineFlags(); cineCast.forEach(c => { if (!c.dead) { c.dead = 1.4; c.face = 0; } }); }
    else resetFight(wave);
    state = 'play'; slow.cine = 1; World.setFacade(false); World.southGate.off = false;
    if (P.pos.z > 13.4) P.pos.set(0, 0, 12.5);
    document.body.classList.remove('cine'); $('skip').classList.add('hide');
    cineCast.forEach(c => Actors.remove(c.rig)); cineCast.length = 0;
    Cam.cine = null; show('hud'); updObj(); Sfx.music(1); Input.clear();
    startWave(wave, true);
    if (wave === 0) { $('help').style.opacity = 1; setTimeout(() => $('help').style.opacity = 0, 9000); }
    else chapter('Checkpoint', 'Onda ' + (wave + 1) + ' de ' + WAVES.length, 2.4);
    if (isTouch) $('portrait').classList.add('show');
  }
  function finishAct() {
    save.wave = 0; const grade = gradeOf(); save.best = { grade, time: Math.round(stats.time) }; persist();
    setTimeout(() => {
      document.body.classList.add('cine'); sub('ELIAS VARGA', 'Uma hora a menos. Faltam onze.'); Sfx.music(0);
      setTimeout(() => { sub('', ''); document.body.classList.remove('cine'); state = 'result'; showResult(grade); }, 3600);
    }, 1200);
  }
  function gradeOf() { const acc = stats.hits / Math.max(1, stats.shots); const s = 100 - stats.dmg * 0.25 + stats.fus * 4 + stats.heads * 2 + acc * 30 - Math.max(0, stats.time - 150) * 0.2; return s > 120 ? 'S' : s > 95 ? 'A' : s > 70 ? 'B' : 'C'; }
  function showResult(g) {
    $('rGrade').textContent = g;
    const m = Math.floor(stats.time / 60), s = Math.round(stats.time % 60);
    const rows = [['Tempo', `${m}:${String(s).padStart(2, '0')}`], ['Abates', stats.kills], ['Headshots', stats.heads], ['Gun-fu', stats.fus], ['Esquivas perfeitas', stats.perfect], ['Precisão', Math.round(100 * stats.hits / Math.max(1, stats.shots)) + '%'], ['Dano sofrido', Math.round(stats.dmg)]];
    $('rStats').innerHTML = rows.map(r => `<span>${r[0]}</span><span>${r[1]}</span>`).join('');
    show('result');
  }

  // ---------- screens ----------
  const screens = ['installer', 'boot', 'studio', 'titlecard', 'menu', 'hud', 'pause', 'dead', 'result'];
  function hideAll() { screens.forEach(s => { $(s).classList.add('hide'); $(s).classList.remove('on'); }); }
  function show(id) { document.body.classList.toggle('playing', id === 'hud'); hideAll(); $(id).classList.remove('hide'); $(id).classList.add('on'); if (id === 'hud') $(id).classList.remove('on'); }
  function refreshMenu() {
    $('mCamV').textContent = Cam.modes[Cam.mode].name; $('pCamV').textContent = Cam.modes[Cam.mode].name;
    $('mQualV').textContent = Eng.Q[Eng.quality].label;
    const c = $('mCont'); c.disabled = !(save.wave > 0); $('mContInfo').textContent = save.wave > 0 ? `onda ${save.wave + 1} de ${WAVES.length}` : '';
    $('mFoot').innerHTML = (isTouch ? 'Analógico esquerdo move · direito mira e atira · <b>GUN-FU</b> perto do inimigo' : '<b>WASD</b> move · <b>mouse</b> mira · <b>F</b> gun-fu · <b>Espaço</b> rola · <b>Q</b> tempo lento · controle também funciona')
      + (save.best ? ` · melhor nota <b>${save.best.grade}</b>` : '') + '<br>' + Cam.modes[Cam.mode].note;
  }
  function toMenu() {
    state = 'menu'; resetFight(0); World.setFacade(false); Cam.cine = { pos: V3(0, 14, 24), look: V3(0, 0, 0), fov: 40, k: 0.6 }; Cam.cur.set(0, 14, 24); Cam.curLook.set(0, 0, 0);
    P.pos.set(0, 0, 9); P.face = Math.PI; P.rig.root.position.copy(P.pos); P.rig.root.rotation.y = P.face;
    document.body.classList.remove('cine'); $('skip').classList.add('hide'); $('portrait').classList.remove('show');
    refreshMenu(); show('menu'); Sfx.music(0.5 > 0 ? 1 : 0); Sfx.music(1); setTimeout(() => $('mPlay').focus({ preventScroll: true }), 50);
  }
  const click = (id, fn) => $(id).addEventListener('click', e => { e.stopPropagation(); Sfx.ui(); fn(); });
  click('mPlay', () => { save.wave = 0; persist(); startCutscene(); });
  click('mCont', () => beginPlay(save.wave));
  click('mCam', () => { Cam.mode = (Cam.mode + 1) % Cam.modes.length; save.cam = Cam.mode; persist(); refreshMenu(); });
  click('mQual', () => { Eng.setQuality(Eng.quality === 'high' ? 'low' : 'high'); save.quality = Eng.quality; persist(); refreshMenu(); });
  let unArm = 0;
  click('mUninst', () => {
    if (Date.now() - unArm > 3000) { unArm = Date.now(); $('mUninstV').textContent = 'toque de novo para confirmar · apaga o save'; setTimeout(() => { $('mUninstV').textContent = ''; }, 3000); return; }
    $('mUninstV').textContent = ''; window.Installer && window.Installer.uninstall();
  });
  click('pResume', () => resume());
  click('pCam', () => { Cam.mode = (Cam.mode + 1) % Cam.modes.length; save.cam = Cam.mode; persist(); refreshMenu(); });
  click('pRestart', () => beginPlay(W.i));
  click('pMenu', () => { save.wave = W.i; persist(); toMenu(); });
  click('dRetry', () => beginPlay(W.i));
  click('dMenu', () => toMenu());
  click('rAgain', () => { save.wave = 0; persist(); beginPlay(0); });
  click('rMenu', () => toMenu());
  $('pauseBtn').addEventListener('click', e => { e.stopPropagation(); pause(); });
  $('pauseBtn').addEventListener('touchstart', e => { e.stopPropagation(); e.preventDefault(); pause(); }, { passive: false });
  function pause() { if (state !== 'play') return; state = 'pause'; refreshMenu(); show('pause'); Sfx.setTime(0.2); }
  function resume() { state = 'play'; show('hud'); Input.clear(); }

  // boot → studio logo → title card → lobby
  (() => { const g = $('ticks'); let h = ''; for (let i = 0; i < 60; i++) { const a = i / 60 * Math.PI * 2, r1 = i % 5 ? 90 : 84; h += `<line x1="${100 + Math.sin(a) * r1}" y1="${100 - Math.cos(a) * r1}" x2="${100 + Math.sin(a) * 94}" y2="${100 - Math.cos(a) * 94}" stroke="#d9a441" stroke-width="${i % 5 ? 0.6 : 1.4}"/>`; } g.innerHTML = h; })();
  $('tapTxt').textContent = isTouch ? 'Toque para começar' : 'Clique para começar';
  let introT = [];
  function bootGo() {
    if (state !== 'boot' || !installed) return; state = 'intro'; Sfx.init();
    if (isTouch) { try { document.documentElement.requestFullscreen && document.documentElement.requestFullscreen().catch(() => { }); } catch (e) { } try { screen.orientation && screen.orientation.lock && screen.orientation.lock('landscape').catch(() => { }); } catch (e) { } }
    show('studio'); requestAnimationFrame(() => requestAnimationFrame(() => $('studio').classList.add('play')));
    introT.push(setTimeout(() => Sfx.logo(), 200));
    introT.push(setTimeout(() => { $('studio').classList.add('hide'); }, 4300));
    introT.push(setTimeout(() => { show('titlecard'); requestAnimationFrame(() => $('titlecard').classList.add('play')); Sfx.titleHit(); }, 5200));
    introT.push(setTimeout(() => { $('titlecard').classList.add('hide'); }, 9800));
    introT.push(setTimeout(toMenu, 10600));
  }
  function skipIntro() { if (state !== 'intro') return; introT.forEach(clearTimeout); introT = []; toMenu(); }
  $('boot').addEventListener('pointerdown', bootGo);
  addEventListener('keydown', e => { if (state === 'boot' && (e.code === 'Enter' || e.code === 'Space')) bootGo(); else if (state === 'intro' && (e.code === 'Enter' || e.code === 'Space' || e.code === 'Escape')) skipIntro(); });
  ['studio', 'titlecard'].forEach(id => $(id).addEventListener('pointerdown', skipIntro));

  // ---------- main loop ----------
  let last = performance.now(), aimOff = V3();
  const lerp = (a, b, t) => a + (b - a) * t;
  function frame(now) {
    requestAnimationFrame(frame);
    const rdt = Math.min(0.05, (now - last) / 1000); last = now;
    Eng.pollInput();
    if (Input.take('pause')) { if (state === 'play') pause(); else if (state === 'pause') resume(); }
    if (Input.take('cam') && (state === 'play' || state === 'menu')) { Cam.mode = (Cam.mode + 1) % Cam.modes.length; save.cam = Cam.mode; persist(); refreshMenu(); if (state === 'play') camTag(); }
    // time scale
    slow.fu = P.fu ? 1 : 0; slow.focus = P.focus;
    slow.dodge = Math.max(0, slow.dodge - rdt); slow.kill = Math.max(0, slow.kill - rdt);
    let target = 1;
    if (slow.fu) target = Math.min(target, 0.38);
    if (slow.focus) target = Math.min(target, 0.3);
    if (slow.dodge > 0) target = Math.min(target, 0.25);
    if (slow.kill > 0) target = Math.min(target, 0.12);
    if (slow.death) target = Math.min(target, 0.22);
    if (slow.cine < 1) target = Math.min(target, slow.cine);
    if (state === 'pause' || state === 'dead' || state === 'result') target = state === 'pause' ? 0 : Math.min(target, 0.6);
    ts += (target - ts) * Math.min(1, rdt * (target < ts ? 14 : 4));
    if (state === 'pause') ts = 0;
    stop -= rdt; const wdt = stop > 0 ? 0 : rdt * ts;
    gt += rdt;
    if (state !== 'pause') Sfx.setTime(ts);

    if (state === 'play' || state === 'dead' || state === 'result') {
      if (state === 'play' && P.alive && !W.done) stats.time += rdt;
      updHero(state === 'play' ? rdt : 0, wdt);
      if (state === 'play') updateWaves(wdt);
      enemies.forEach(e => updEnemy(e, wdt));
      updRounds(wdt);
      // gun-fu prompt
      const ft = state === 'play' && !P.fu && P.alive ? fuTarget() : null;
      FX.bracket.visible = !!ft; if (ft) { FX.bracket.position.set(ft.pos.x, 0.06, ft.pos.z); FX.bracket.rotation.y = gt * 1.5; const s = 1 + Math.sin(gt * 10) * 0.05; FX.bracket.scale.setScalar(s * (ft.kind === 'brute' ? 1.25 : 1)); }
      $('bFu').classList.toggle('ready', !!ft); $('bTime').classList.toggle('full', P.tempo >= 1);
      FX.ring.visible = P.alive; FX.ring.position.set(P.pos.x, 0.04, P.pos.z);
      FX.drawRing(P.hp, P.ammo, P.maxAmmo, P.reload > 0 ? 1 - P.reload / 1.0 : 0, P.tempo, !!ft);
      comboT -= rdt; if (comboT <= 0 && combo) { combo = 0; $('combo').classList.remove('on'); }
      if (P.hp < 35 && P.alive) { P.beatT2 = (P.beatT2 || 0) - rdt; if (P.beatT2 <= 0) { P.beatT2 = 0.95; Sfx.beat(); } }
      // camera look-ahead
      let ao = V3();
      if (Input.usingMouse && Input.mouseValid) { ao.set(Input.aimWorld.x - P.pos.x, 0, Input.aimWorld.z - P.pos.z); if (ao.length() > 11) ao.setLength(11); }
      else if (Input.aimActive) ao.set(Input.aim.x * 7, 0, Input.aim.y * 7); else ao.set(P.vel.x * 0.5, 0, P.vel.z * 0.5);
      aimOff.lerp(ao, Math.min(1, rdt * 4));
      Cam.yaw = lerp(Cam.yaw, slow.kill > 0 ? 0.3 : 0, Math.min(1, rdt * 2));
      Cam.update(rdt, P.pos, aimOff);
      // fade pillars that hide the hero
      World.fadeables.forEach(f => { const o = f.o, cx = (o.x0 + o.x1) / 2, cz = (o.z0 + o.z1) / 2; const hide = cz > P.pos.z - 0.5 && cz - P.pos.z < 7 && Math.abs(cx - P.pos.x) < 1.8; f.op += ((hide ? 0.18 : 1) - f.op) * Math.min(1, rdt * 8); f.mats.forEach(m => { m.opacity = f.op; m.depthWrite = f.op > 0.9; }); });
    } else if (state === 'cine') {
      updCutscene(rdt, wdt); Cam.update(rdt, P.pos, aimOff); FX.ring.visible = false; FX.bracket.visible = false;
    } else {
      // lobby: slow orbit around the club, the hero standing in the light
      const a = gt * 0.06; Cam.cine = Cam.cine || { pos: V3(), look: V3(), fov: 40, k: 0.6 };
      Cam.cine.pos.set(Math.sin(a) * 16, 9 + Math.sin(gt * 0.13) * 1.5, 8 + Math.cos(a) * 9); Cam.cine.look.set(0, 1, 2); Cam.cine.fov = 40; Cam.cine.k = 0.8;
      Actors.animate(P.rig, rdt, { speed: 0, fwd: 1, side: 0, aim: 0, roll: -1, hit: 0, dead: 0, down: 0, recoil: 0, kind: 'hero' });
      P.rig.root.position.set(0, 0, 3); P.rig.root.rotation.y = Math.PI + Math.sin(gt * 0.3) * 0.2;
      FX.ring.visible = false; FX.bracket.visible = false;
      Cam.update(rdt, P.pos, aimOff);
    }
    heroLight.position.set(P.rig.root.position.x, 4.5, P.rig.root.position.z + 2.5);
    rim.position.set(P.rig.root.position.x - 2, 5, P.rig.root.position.z - 4); rim.target.position.copy(P.rig.root.position);
    FX.update(wdt, rdt);
    World.update(wdt, gt, ts);
    // grade
    const u = Eng.final.uniforms, low = P.alive && state === 'play' ? clamp((40 - P.hp) / 40, 0, 1) : 0;
    u.uFlash.value = Math.max(0, u.uFlash.value - rdt * 3);
    u.uLow.value = lerp(u.uLow.value, low * (0.7 + 0.3 * Math.sin(gt * 6.6)), Math.min(1, rdt * 6));
    u.uSlow.value = lerp(u.uSlow.value, clamp((1 - ts) / 0.75, 0, 1) * (state === 'pause' ? 0.4 : 1), Math.min(1, rdt * 8));
    u.uSat.value = lerp(u.uSat.value, 1 - low * 0.55 - (state === 'pause' ? 0.6 : 0), Math.min(1, rdt * 5));
    Eng.bloom.strength = 0.85 + u.uSlow.value * 0.35;
    Eng.render(gt);
  }
  // pose the club for the very first frame behind the boot screen
  P.rig.root.position.set(0, 0, 3);
  Cam.cine = { pos: V3(0, 14, 24), look: V3(0, 0, 0), fov: 40, k: 1 }; Cam.cur.set(0, 14, 24);
  function prepShaders() { const extra = ['gun', 'knife', 'brute'].map(k => Actors.makeHuman(k)); Eng.renderer.compile(scene, camera); extra.forEach(r => Actors.remove(r)); }
  function prepLight() { P.rig.root.visible = false; World.bakeEnv(Eng.renderer); P.rig.root.visible = true; }
  let installed = !!(save.installed && save.installed.v === '1.0');
  if (installed) { prepShaders(); prepLight(); }
  requestAnimationFrame(frame);
  // test hook: lets an automated check jump between scenes
  window.__game = { bootGo, show, hideAll, refreshMenu, get save() { return save; }, persist, prepShaders, prepLight, setInstalled(v) { installed = v; }, uninstall() { save = { wave: 0, cam: 0, quality: Eng.quality, best: null }; try { localStorage.removeItem(SKEY); } catch (e) { } installed = false; state = 'boot'; hideAll(); }, get installed() { return installed; }, get ct() { return ct; }, get state() { return state; }, beginPlay, startCutscene, toMenu, P, enemies, stats, W, get ts() { return ts; }, spawnEnemy, Cam, startFu, fuTarget };
})();
