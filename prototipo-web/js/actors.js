// Procedural low-poly humans with a code-driven animation rig.
const Actors = (() => {
  const { scene } = Eng;
  const cap = (r, l) => new THREE.CapsuleGeometry(r, l, 4, 10);
  const std = (c, o = {}) => new THREE.MeshStandardMaterial(Object.assign({ color: c, roughness: 0.7, metalness: 0.05 }, o));
  const MAT = {
    skin: std(0xc89a7c, { roughness: 0.6 }), skinD: std(0x8a5f46, { roughness: 0.6 }),
    coat: std(0x1b2433, { roughness: 0.55 }), coatLining: std(0x6d1420), shirt: std(0xd9d4ca), hairSilver: std(0x9c9892, { roughness: 0.45 }),
    gun: std(0x1a1a1e, { metalness: 0.8, roughness: 0.3 }), brass: std(0xc99a3e, { metalness: 0.9, roughness: 0.25, emissive: 0x3a2508 }),
    suitR: std(0x3a0d16, { roughness: 0.6 }), suitG: std(0x1c1c22, { roughness: 0.6 }), shirtB: std(0x0d0d10), mask: std(0xe9e4da, { roughness: 0.25, metalness: 0.1 }),
    maskEye: new THREE.MeshBasicMaterial({ color: 0x050505 }), shoes: std(0x0a0a0c, { roughness: 0.3, metalness: 0.4 }),
    armor: std(0x2a2d33, { metalness: 0.7, roughness: 0.35 }), knife: std(0xd8dde6, { metalness: 1, roughness: 0.15 }), red: std(0x8a0e18, { emissive: 0x3a0005 })
  };
  function mesh(g, m, x, y, z, parent) { const o = new THREE.Mesh(g, m); o.position.set(x, y, z); o.castShadow = true; parent.add(o); return o; }

  function makeHuman(kind) {
    const hero = kind === 'hero', brute = kind === 'brute', knife = kind === 'knife';
    const sc = brute ? 1.18 : 1;
    const suit = hero ? MAT.coat : brute ? MAT.suitG : MAT.suitR;
    const root = new THREE.Group(); root.scale.setScalar(sc);
    const tilt = new THREE.Group(); root.add(tilt);
    const hips = new THREE.Group(); hips.position.y = 0.95; tilt.add(hips);
    mesh(new THREE.BoxGeometry(0.36, 0.2, 0.22), suit, 0, 0, 0, hips);
    const leg = side => {
      const up = new THREE.Group(); up.position.set(side * 0.1, -0.05, 0); hips.add(up);
      mesh(cap(0.085, 0.3), suit, 0, -0.22, 0, up);
      const kn = new THREE.Group(); kn.position.y = -0.44; up.add(kn);
      mesh(cap(0.075, 0.32), suit, 0, -0.2, 0, kn);
      mesh(new THREE.BoxGeometry(0.12, 0.08, 0.26), MAT.shoes, 0, -0.42, 0.05, kn);
      return { up, kn };
    };
    const L = leg(-1), R = leg(1);
    const torso = new THREE.Group(); hips.add(torso);
    const chest = mesh(new THREE.BoxGeometry(brute ? 0.5 : 0.42, 0.5, 0.25), suit, 0, 0.32, 0, torso);
    mesh(new THREE.BoxGeometry(0.14, 0.34, 0.02), hero ? MAT.shirt : MAT.shirtB, 0, 0.38, 0.13, torso);
    if (hero) { // long coat tails with a red lining, the hero's silhouette
      const tail = new THREE.Group(); tail.position.set(0, 0.06, 0); hips.add(tail);
      mesh(new THREE.BoxGeometry(0.44, 0.62, 0.05), MAT.coat, 0, -0.3, -0.12, tail);
      mesh(new THREE.BoxGeometry(0.42, 0.6, 0.02), MAT.coatLining, 0, -0.3, -0.09, tail);
      const fl = mesh(new THREE.BoxGeometry(0.16, 0.6, 0.04), MAT.coat, -0.15, -0.3, 0.1, tail), fr = mesh(new THREE.BoxGeometry(0.16, 0.6, 0.04), MAT.coat, 0.15, -0.3, 0.1, tail);
      root.userData.tail = tail;
      mesh(new THREE.BoxGeometry(0.5, 0.08, 0.28), MAT.coat, 0, 0.56, 0, torso); // shoulders
    }
    if (brute) { mesh(new THREE.BoxGeometry(0.48, 0.42, 0.06), MAT.armor, 0, 0.34, 0.15, torso); mesh(new THREE.BoxGeometry(0.46, 0.04, 0.02), World.neon(0xff3040, 1.4), 0, 0.5, 0.185, torso); }
    const neck = new THREE.Group(); neck.position.y = 0.62; torso.add(neck);
    mesh(new THREE.CylinderGeometry(0.05, 0.06, 0.1, 8), MAT.skin, 0, 0.03, 0, neck);
    const head = mesh(new THREE.SphereGeometry(0.115, 14, 10), MAT.skin, 0, 0.16, 0, neck); head.scale.set(0.95, 1.12, 1.05);
    mesh(new THREE.BoxGeometry(0.03, 0.05, 0.04), MAT.skin, 0, 0.15, 0.12, neck); // nose
    [-1, 1].forEach(sd => mesh(new THREE.SphereGeometry(0.03, 6, 4), MAT.skin, sd * 0.11, 0.16, -0.005, neck).scale.set(0.5, 1, 0.8));
    if (hero) [-1, 1].forEach(sd => { mesh(new THREE.BoxGeometry(0.04, 0.012, 0.01), MAT.maskEye, sd * 0.042, 0.19, 0.117, neck); mesh(new THREE.BoxGeometry(0.05, 0.012, 0.012), MAT.hairSilver, sd * 0.043, 0.215, 0.116, neck); });
    if (hero) {
      const hair = mesh(new THREE.SphereGeometry(0.122, 14, 8, 0, Math.PI * 2, 0, Math.PI * 0.52), MAT.hairSilver, 0, 0.18, -0.012, neck); hair.scale.set(1.02, 1.05, 1.08);
      const q = mesh(new THREE.SphereGeometry(0.07, 10, 6), MAT.hairSilver, 0, 0.27, 0.05, neck); q.scale.set(1.5, 0.55, 1.1);
      mesh(new THREE.BoxGeometry(0.16, 0.06, 0.06), MAT.hairSilver, 0, 0.07, 0.09, neck).scale.set(1, 1, 1); // short silver beard line
    } else {
      const mk = mesh(new THREE.SphereGeometry(0.118, 12, 8, -Math.PI * 0.5, Math.PI, 0, Math.PI), MAT.mask, 0, 0.165, 0.012, neck); mk.scale.set(1, 1.12, 1.08);
      mesh(new THREE.BoxGeometry(0.035, 0.018, 0.01), MAT.maskEye, -0.042, 0.19, 0.122, neck); mesh(new THREE.BoxGeometry(0.035, 0.018, 0.01), MAT.maskEye, 0.042, 0.19, 0.122, neck);
      mesh(new THREE.SphereGeometry(0.12, 10, 6, 0, Math.PI * 2, 0, Math.PI * 0.45), MAT.shirtB, 0, 0.18, -0.02, neck);
    }
    const arm = side => {
      const sh = new THREE.Group(); sh.position.set(side * (brute ? 0.3 : 0.26), 0.54, 0); torso.add(sh);
      mesh(cap(0.065, 0.22), suit, 0, -0.15, 0, sh);
      const el = new THREE.Group(); el.position.y = -0.3; sh.add(el);
      mesh(cap(0.058, 0.2), suit, 0, -0.13, 0, el);
      const hand = new THREE.Group(); hand.position.y = -0.29; el.add(hand);
      mesh(new THREE.BoxGeometry(0.07, 0.09, 0.08), MAT.skin, 0, 0, 0, hand);
      return { sh, el, hand };
    };
    const AL = arm(-1), AR = arm(1);
    if (hero) mesh(new THREE.CylinderGeometry(0.045, 0.045, 0.03, 12), MAT.brass, 0, 0.05, 0, AL.hand).rotation.z = Math.PI / 2; // the watch
    // weapon in right hand (pointing along hand's -Y, which aims forward when the arm is raised)
    const gun = new THREE.Group(); gun.position.set(0, -0.05, 0.02); AR.hand.add(gun);
    if (knife) { const k = mesh(new THREE.BoxGeometry(0.02, 0.3, 0.05), MAT.knife, 0, -0.15, 0.02, gun); }
    else if (brute) { mesh(new THREE.BoxGeometry(0.07, 0.75, 0.09), MAT.gun, 0, -0.3, 0.02, gun); mesh(new THREE.BoxGeometry(0.06, 0.2, 0.12), MAT.red, 0, -0.05, 0.05, gun); }
    else { mesh(new THREE.BoxGeometry(0.045, 0.26, 0.06), MAT.gun, 0, -0.1, 0.03, gun); mesh(new THREE.BoxGeometry(0.04, 0.06, 0.12), MAT.gun, 0, 0.02, -0.02, gun); }
    const muzzle = new THREE.Object3D(); muzzle.position.set(0, knife ? -0.3 : brute ? -0.7 : -0.24, 0.03); gun.add(muzzle);
    scene.add(root);
    const rig = { root, tilt, hips, torso, neck, head, L, R, AL, AR, gun, muzzle, chest, phase: Math.random() * 6, kind };
    return rig;
  }

  // Animation inputs on rig.a: speed (m/s), fwd/side (local move dir), aim 0..1, roll 0..1 (or -1), strike, kick, hit, dead (0..1), down
  const lerp = (a, b, t) => a + (b - a) * t;
  function animate(rig, dt, a) {
    const sp = Math.min(1, a.speed / 6.5);
    rig.phase += dt * (4 + a.speed * 1.55);
    const s = Math.sin(rig.phase), c = Math.cos(rig.phase);
    const fwd = a.fwd || 0, side = a.side || 0;
    // legs
    const sw = 0.75 * sp;
    rig.L.up.rotation.x = -s * sw * fwd; rig.R.up.rotation.x = s * sw * fwd;
    rig.L.up.rotation.z = -s * sw * side * 0.6; rig.R.up.rotation.z = s * sw * side * 0.6;
    rig.L.kn.rotation.x = Math.max(0, -c) * 1.1 * sp + 0.05; rig.R.kn.rotation.x = Math.max(0, c) * 1.1 * sp + 0.05;
    rig.hips.position.y = 0.95 - Math.abs(c) * 0.05 * sp;
    rig.torso.rotation.x = 0.12 * sp * fwd; rig.torso.rotation.y = -s * 0.12 * sp;
    // arms
    const aim = a.aim;
    const swingArm = s * 0.6 * sp;
    let rUx = lerp(swingArm, -1.5, aim), rUz = lerp(-0.08, 0.06, aim), rEl = lerp(-0.25, 0, aim);
    let lUx = lerp(-swingArm, -1.38, aim), lUz = lerp(0.08, -0.55, aim), lEl = lerp(-0.25, -0.35, aim);
    if (a.kind === 'knife' && aim > 0) { rUx = lerp(swingArm, -0.6, aim); rEl = lerp(-0.25, -1.4, aim); lUx = lerp(-swingArm, -0.8, aim); lUz = lerp(0.08, -0.2, aim); }
    if (a.kind === 'brute') { rUx = lerp(swingArm * 0.5, -1.2, aim); rUz = 0.2; rEl = lerp(-0.6, -0.4, aim); lUx = lerp(-swingArm * 0.5, -1.1, aim); lUz = -0.6; lEl = -0.8; }
    if (a.strike > 0) { const k = Math.sin(a.strike * Math.PI); lUx = lerp(lUx, -1.6, k); lUz = lerp(lUz, -0.2, k); lEl = lerp(lEl, 0, k); rig.torso.rotation.y += 0.6 * k; }
    if (a.recoil > 0) { rUx += a.recoil * 0.35; rEl -= a.recoil * 0.25; }
    rig.AR.sh.rotation.set(rUx, 0, rUz); rig.AR.el.rotation.x = rEl; rig.AR.hand.rotation.x = aim > 0.5 && a.kind !== 'knife' ? -0.1 : 0;
    rig.AL.sh.rotation.set(lUx, 0, lUz); rig.AL.el.rotation.x = lEl;
    if (a.kick > 0) { const k = Math.sin(Math.min(1, a.kick * 1.3) * Math.PI); rig.R.up.rotation.x = -1.5 * k; rig.R.kn.rotation.x = 0.9 * (1 - k); rig.torso.rotation.x -= 0.35 * k; }
    // hit reaction
    if (a.hit > 0) { rig.torso.rotation.x -= a.hit * 0.5; rig.neck.rotation.x = -a.hit * 0.5; } else rig.neck.rotation.x = 0;
    // coat tails trail the motion
    const tail = rig.root.userData.tail; if (tail) tail.rotation.x = lerp(tail.rotation.x, 0.35 * sp * fwd + Math.abs(s) * 0.08 * sp, Math.min(1, dt * 8));
    // roll
    if (a.roll >= 0) {
      const k = a.roll;
      rig.tilt.rotation.x = k * Math.PI * 2; rig.tilt.position.y = Math.sin(k * Math.PI) * 0.45;
      rig.hips.position.y = lerp(0.95, 0.55, Math.sin(k * Math.PI));
      const tk = Math.sin(k * Math.PI);
      rig.L.up.rotation.x = rig.R.up.rotation.x = -1.6 * tk; rig.L.kn.rotation.x = rig.R.kn.rotation.x = 2.0 * tk;
      rig.AR.sh.rotation.x = lerp(rUx, -0.6, tk); rig.AL.sh.rotation.x = lerp(lUx, -0.6, tk); rig.torso.rotation.x = 0.8 * tk;
      rig.tilt.position.z = 0;
    } else if (!a.dead && !a.down) { rig.tilt.rotation.x = 0; rig.tilt.position.y = 0; }
    // death / knockdown: fall backwards with limbs splayed
    if (a.dead > 0 || a.down > 0) {
      const k = Math.max(a.dead, a.down), e = 1 - Math.pow(1 - Math.min(1, k), 3);
      const bounce = k > 1 ? 0 : Math.sin(Math.min(1, k) * Math.PI * 2.2) * 0.06 * (1 - k);
      rig.tilt.rotation.x = -1.5 * e + bounce; rig.tilt.position.y = 0.12 * e; rig.tilt.position.z = -0.5 * e;
      rig.AR.sh.rotation.set(lerp(rUx, -2.6, e), 0, lerp(rUz, 0.6, e)); rig.AL.sh.rotation.set(lerp(lUx, -2.4, e), 0, lerp(lUz, -0.7, e));
      rig.L.up.rotation.x = lerp(rig.L.up.rotation.x, 0.15, e); rig.R.up.rotation.x = lerp(rig.R.up.rotation.x, -0.35, e); rig.L.up.rotation.z = -0.2 * e; rig.R.up.rotation.z = 0.25 * e;
      rig.L.kn.rotation.x = 0.4 * e; rig.R.kn.rotation.x = 0.1 * e; rig.neck.rotation.x = -0.4 * e;
      rig.torso.rotation.set(0, 0, 0);
    }
  }
  function remove(rig) { scene.remove(rig.root); }
  return { makeHuman, animate, remove, MAT };
})();
