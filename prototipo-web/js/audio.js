// Procedural audio: every sound and the score are synthesized with Web Audio.
const Sfx = (() => {
  let ctx = null, master, bus, musicBus, musicLP, verb, verbIn, noise;
  let rate = 1, ok = false;
  const S = { level: 0, step: 0, next: 0, timer: null, bpm: 102 };

  function impulse(sec, decay) {
    const len = Math.floor(ctx.sampleRate * sec), b = ctx.createBuffer(2, len, ctx.sampleRate);
    for (let c = 0; c < 2; c++) { const d = b.getChannelData(c); for (let i = 0; i < len; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / len, decay); }
    return b;
  }
  function init() {
    if (ctx) { if (ctx.state === 'suspended') ctx.resume(); return; }
    try {
      ctx = new (window.AudioContext || window.webkitAudioContext)();
      const comp = ctx.createDynamicsCompressor(); comp.threshold.value = -12; comp.ratio.value = 5; comp.attack.value = 0.002; comp.release.value = 0.2;
      master = ctx.createGain(); master.gain.value = 0.85; master.connect(comp); comp.connect(ctx.destination);
      bus = ctx.createGain(); bus.connect(master);
      verb = ctx.createConvolver(); verb.buffer = impulse(2.4, 2.6);
      verbIn = ctx.createGain(); verbIn.gain.value = 0.9; verbIn.connect(verb); const vg = ctx.createGain(); vg.gain.value = 0.32; verb.connect(vg); vg.connect(master);
      musicLP = ctx.createBiquadFilter(); musicLP.type = 'lowpass'; musicLP.frequency.value = 16000; musicLP.Q.value = 0.8;
      musicBus = ctx.createGain(); musicBus.gain.value = 0; musicBus.connect(musicLP); musicLP.connect(master);
      const sendM = ctx.createGain(); sendM.gain.value = 0.18; musicBus.connect(sendM); sendM.connect(verbIn);
      noise = ctx.createBuffer(1, ctx.sampleRate * 2, ctx.sampleRate);
      const d = noise.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
      ok = true;
      S.timer = setInterval(sched, 25);
    } catch (e) { ok = false; }
  }
  const now = () => ctx.currentTime;
  function out(node, pan, send) {
    let n = node;
    if (pan && ctx.createStereoPanner) { const p = ctx.createStereoPanner(); p.pan.value = Math.max(-1, Math.min(1, pan)); n.connect(p); n = p; }
    n.connect(bus);
    if (send) { const s = ctx.createGain(); s.gain.value = send; n.connect(s); s.connect(verbIn); }
  }
  function nz(o) {
    if (!ok) return;
    const t = now() + (o.delay || 0), dur = (o.dur || 0.1) / rate;
    const src = ctx.createBufferSource(); src.buffer = noise; src.playbackRate.value = rate;
    const f = ctx.createBiquadFilter(); f.type = o.type || 'lowpass'; f.Q.value = o.q || 0.7;
    f.frequency.setValueAtTime((o.f || 1000) * rate, t);
    if (o.f2) f.frequency.exponentialRampToValueAtTime(o.f2 * rate, t + dur);
    const g = ctx.createGain(); g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(o.g || 0.5, t + (o.a || 0.002));
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    src.connect(f); f.connect(g); out(g, o.pan, o.send);
    src.start(t, Math.random() * 1.5); src.stop(t + dur + 0.05);
  }
  function tn(o) {
    if (!ok) return;
    const t = now() + (o.delay || 0), dur = (o.dur || 0.1) / rate;
    const os = ctx.createOscillator(); os.type = o.w || 'sine';
    os.frequency.setValueAtTime((o.f || 440) * rate, t);
    if (o.f2) os.frequency.exponentialRampToValueAtTime(o.f2 * rate, t + dur);
    const g = ctx.createGain(); g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(o.g || 0.3, t + (o.a || 0.003));
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    os.connect(g); out(g, o.pan, o.send); os.start(t); os.stop(t + dur + 0.05);
  }
  const api = {
    init, get ready() { return ok; },
    setTime(ts) {
      rate = 0.55 + 0.45 * ts;
      if (ok) musicLP.frequency.setTargetAtTime(380 + 15600 * ts * ts, now(), 0.06);
    },
    music(level) { S.level = level; if (!ok) return; musicBus.gain.setTargetAtTime(level === 0 ? 0 : level === 1 ? 0.42 : 0.55, now(), 0.8); },
    shot(pan = 0, dist = 0) {
      const far = Math.min(1, dist / 30), gm = 1 - far * 0.6;
      nz({ type: 'bandpass', f: 2600, f2: 500, q: 0.9, g: 0.9 * gm, dur: 0.09, pan, send: 0.5 });
      nz({ type: 'lowpass', f: 1600, f2: 120, g: 0.7 * gm, dur: 0.32, pan, send: 0.6 });
      tn({ f: 140, f2: 38, g: 0.8 * gm, dur: 0.2, pan });
    },
    eshot(pan = 0, dist = 0) {
      const gm = 1 - Math.min(1, dist / 34) * 0.65;
      nz({ type: 'bandpass', f: 3400, f2: 700, q: 1.2, g: 0.45 * gm, dur: 0.08, pan, send: 0.7 });
      nz({ type: 'lowpass', f: 1200, f2: 150, g: 0.4 * gm, dur: 0.28, pan, send: 0.7 });
      tn({ f: 180, f2: 60, g: 0.3 * gm, dur: 0.14, pan });
    },
    shells() { for (let i = 0; i < 3; i++) tn({ f: 3200 + Math.random() * 2600, g: 0.04, dur: 0.05, delay: 0.28 + i * 0.07 + Math.random() * 0.04, pan: Math.random() - 0.5 }); },
    flesh(pan) { nz({ type: 'lowpass', f: 700, f2: 150, g: 0.6, dur: 0.12, pan }); tn({ f: 90, f2: 45, g: 0.4, dur: 0.1, pan }); },
    head(pan) { nz({ type: 'bandpass', f: 1400, f2: 300, g: 0.6, dur: 0.12, pan, send: 0.3 }); tn({ f: 70, f2: 35, g: 0.6, dur: 0.18, pan }); },
    wall(pan) { nz({ type: 'highpass', f: 2200, g: 0.18, dur: 0.05, pan, send: 0.4 }); if (Math.random() < 0.3) tn({ w: 'triangle', f: 2400, f2: 1400, g: 0.05, dur: 0.25, pan, send: 0.6 }); },
    punch(pan) { nz({ type: 'lowpass', f: 1100, f2: 200, g: 0.9, dur: 0.12, pan, send: 0.2 }); tn({ f: 110, f2: 45, g: 0.7, dur: 0.14, pan }); },
    slam() { nz({ type: 'lowpass', f: 500, f2: 60, g: 0.9, dur: 0.4, send: 0.4 }); tn({ f: 70, f2: 30, g: 0.9, dur: 0.35 }); },
    whoosh(pan) { nz({ type: 'bandpass', f: 600, f2: 2600, q: 1.5, g: 0.22, dur: 0.22, a: 0.08, pan }); },
    slowIn() { tn({ f: 420, f2: 55, g: 0.35, dur: 0.9, send: 0.6 }); nz({ type: 'bandpass', f: 3000, f2: 200, q: 2, g: 0.25, dur: 0.8, a: 0.05, send: 0.8 }); },
    slowOut() { nz({ type: 'bandpass', f: 200, f2: 2400, q: 2, g: 0.18, dur: 0.5, a: 0.2, send: 0.6 }); },
    tick(hi) { tn({ w: 'square', f: hi ? 2600 : 2100, g: 0.05, dur: 0.025, send: 0.5 }); },
    beat() { tn({ f: 62, f2: 40, g: 0.55, dur: 0.14 }); tn({ f: 58, f2: 38, g: 0.4, dur: 0.14, delay: 0.2 }); },
    laser(pan) { tn({ f: 1900, g: 0.05, dur: 0.07, pan }); },
    reload() { nz({ type: 'highpass', f: 3000, g: 0.25, dur: 0.03 }); nz({ type: 'bandpass', f: 1800, g: 0.3, dur: 0.04, delay: 0.55 }); tn({ w: 'triangle', f: 900, g: 0.08, dur: 0.03, delay: 0.56 }); },
    empty() { tn({ w: 'square', f: 1600, g: 0.06, dur: 0.02 }); },
    knife(pan) { nz({ type: 'highpass', f: 4000, f2: 7000, g: 0.2, dur: 0.12, a: 0.03, pan }); },
    glass(pan) { nz({ type: 'highpass', f: 5000, g: 0.25, dur: 0.18, pan, send: 0.4 }); for (let i = 0; i < 4; i++) tn({ f: 3000 + Math.random() * 4000, g: 0.04, dur: 0.12, delay: Math.random() * 0.15, pan, send: 0.5 }); },
    hurt() { nz({ type: 'lowpass', f: 400, f2: 80, g: 0.8, dur: 0.18 }); tn({ w: 'sawtooth', f: 90, f2: 50, g: 0.12, dur: 0.15 }); },
    perfect() { tn({ w: 'triangle', f: 1320, g: 0.12, dur: 0.6, send: 0.9 }); tn({ w: 'triangle', f: 1980, g: 0.06, dur: 0.8, delay: 0.05, send: 0.9 }); },
    logo() {
      tn({ f: 55, f2: 28, g: 0.9, dur: 3.2, a: 0.01, send: 0.8 });
      nz({ type: 'lowpass', f: 900, f2: 60, g: 0.7, dur: 2.2, send: 0.9 });
      tn({ w: 'sawtooth', f: 110, g: 0.05, dur: 3.5, a: 0.8, send: 0.9 });
      tn({ w: 'sine', f: 880, g: 0.05, dur: 3, a: 1.2, delay: 0.3, send: 1 });
    },
    titleHit() { tn({ f: 46, f2: 30, g: 0.8, dur: 2.5, send: 0.9 }); nz({ type: 'bandpass', f: 4000, f2: 300, q: 1, g: 0.3, dur: 1.6, send: 1 }); tn({ w: 'triangle', f: 1760, g: 0.05, dur: 2.4, send: 1 }); },
    ui() { tn({ w: 'triangle', f: 1200, g: 0.05, dur: 0.05 }); },
    door(pan) { nz({ type: 'lowpass', f: 300, f2: 90, g: 0.5, dur: 0.3, pan, send: 0.5 }); }
  };

  // Score: a slow, dark minor-key pulse. Level 1 adds drums, level 2 adds the driving arp.
  const N = n => 440 * Math.pow(2, (n - 69) / 12);
  const bassSeq = [38, 0, 38, 0, 38, 41, 0, 38, 36, 0, 36, 0, 33, 0, 36, 0];
  const chords = [[62, 65, 69], [58, 62, 65], [60, 64, 67], [57, 60, 64]];
  const arp = [74, 77, 81, 77, 74, 72, 69, 72];
  function mtone(t, f, dur, g, w, cut) {
    const os = ctx.createOscillator(); os.type = w; os.frequency.value = f;
    const fl = ctx.createBiquadFilter(); fl.type = 'lowpass'; fl.frequency.setValueAtTime(cut, t); fl.frequency.exponentialRampToValueAtTime(Math.max(80, cut * 0.25), t + dur);
    const gg = ctx.createGain(); gg.gain.setValueAtTime(0.0001, t); gg.gain.exponentialRampToValueAtTime(g, t + 0.01); gg.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    os.connect(fl); fl.connect(gg); gg.connect(musicBus); os.start(t); os.stop(t + dur + 0.05);
  }
  function mnoise(t, type, f, dur, g) {
    const s = ctx.createBufferSource(); s.buffer = noise; const fl = ctx.createBiquadFilter(); fl.type = type; fl.frequency.value = f;
    const gg = ctx.createGain(); gg.gain.setValueAtTime(g, t); gg.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    s.connect(fl); fl.connect(gg); gg.connect(musicBus); s.start(t, Math.random()); s.stop(t + dur + 0.02);
  }
  function kick(t) {
    const os = ctx.createOscillator(); os.frequency.setValueAtTime(130, t); os.frequency.exponentialRampToValueAtTime(42, t + 0.12);
    const g = ctx.createGain(); g.gain.setValueAtTime(0.9, t); g.gain.exponentialRampToValueAtTime(0.0001, t + 0.35);
    os.connect(g); g.connect(musicBus); os.start(t); os.stop(t + 0.4);
  }
  function sched() {
    if (!ok || S.level === 0) { if (ctx) S.next = ctx.currentTime + 0.05; return; }
    const spb = 60 / S.bpm / 4;
    while (S.next < ctx.currentTime + 0.12) {
      const t = S.next, st = S.step % 16, bar = Math.floor(S.step / 16) % 4;
      const b = bassSeq[st]; if (b) { mtone(t, N(b - 12), spb * 1.8, 0.32, 'sawtooth', 700); mtone(t, N(b - 12) * 1.005, spb * 1.8, 0.2, 'square', 400); }
      if (st === 0) chords[bar].forEach(n => mtone(t, N(n - 12), spb * 15, 0.05, 'triangle', 1800));
      if (S.level >= 1) {
        if (st % 4 === 0) kick(t);
        if (st % 2 === 1) mnoise(t, 'highpass', 8000, 0.03, 0.07);
        if (st === 4 || st === 12) mnoise(t, 'bandpass', 1700, 0.18, 0.28);
      }
      if (S.level >= 2 && st % 2 === 0) mtone(t, N(arp[(st / 2 + bar) % 8]), spb * 1.2, 0.05, 'square', 2400);
      S.next += spb; S.step++;
    }
  }
  return api;
})();
