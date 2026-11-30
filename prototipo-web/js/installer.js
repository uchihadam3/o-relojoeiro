// Installer: the game must be installed before it can be played.
// Real work happens in each step (device check, graphics benchmark, shader build, light bake, audio, save file, offline cache).
// When the game is hosted on a normal https site it can also be installed on the phone/PC as an app (PWA) and played offline.
window.Installer = (() => {
  const G = window.__game, $ = id => document.getElementById(id);
  const VERSION = '1.0';
  let deferred = null;
  addEventListener('beforeinstallprompt', e => { e.preventDefault(); deferred = e; if (G.installed) $('iDevice').hidden = false; });
  const standalone = matchMedia('(display-mode: standalone)').matches || matchMedia('(display-mode: fullscreen)').matches || navigator.standalone;
  const ios = /iPhone|iPad|iPod/.test(navigator.userAgent);

  // dial ticks
  (() => { let h = ''; for (let i = 0; i < 60; i++) { const a = i / 60 * Math.PI * 2, r1 = i % 5 ? 76 : 70; h += `<line x1="${100 + Math.sin(a) * r1}" y1="${100 - Math.cos(a) * r1}" x2="${100 + Math.sin(a) * 80}" y2="${100 - Math.cos(a) * 80}" stroke="#d9a441" stroke-opacity=".5" stroke-width="${i % 5 ? 0.6 : 1.4}"/>`; } $('iTicks').innerHTML = h; })();
  function progress(p) {
    $('iArc').style.strokeDashoffset = 553 * (1 - p);
    $('iHand').style.transform = `rotate(${p * 360}deg)`;
    $('iPct').textContent = Math.round(p * 100) + '%';
  }
  const wait = ms => new Promise(r => setTimeout(r, ms));
  const frame = () => new Promise(r => requestAnimationFrame(() => r()));

  const STEPS = [
    ['Verificando o aparelho', async () => {
      const gl = Eng.renderer.getContext(); let gpu = '';
      try { const ext = gl.getExtension('WEBGL_debug_renderer_info'); if (ext) gpu = gl.getParameter(ext.UNMASKED_RENDERER_WEBGL); } catch (e) { }
      gpu = (gpu || 'placa de vídeo').replace(/ANGLE \(|\)$|Direct3D.*|vs_.*$/g, '').split(',').slice(0, 2).join(' ').trim().slice(0, 48);
      return `${isTouch ? 'Celular/tablet' : 'Computador'} · ${screen.width}×${screen.height} · ${gpu}`;
    }],
    ['Ajustando os gráficos', async () => {
      Eng.setQuality('high'); await frame(); await frame();
      // the game loop keeps rendering; time real frames at high quality
      const t0 = performance.now(); for (let i = 0; i < 24; i++) await frame();
      const ms = (performance.now() - t0) / 24;
      const q = ms < 20 && !isTouch ? 'high' : 'low'; Eng.setQuality(q); G.save.quality = q;
      return `${Eng.Q[q].label} · ${Math.round(ms)} ms por quadro no teste`;
    }],
    ['Compilando shaders', async () => { const t0 = performance.now(); G.prepShaders(); return `pronto em ${Math.round(performance.now() - t0)} ms`; }],
    ['Preparando a iluminação do Clube Hélio', async () => { G.prepLight(); return 'reflexos de neon calculados'; }],
    ['Montando o áudio', async () => { Sfx.init(); return Sfx.ready ? 'sintetizador e trilha prontos' : 'sem áudio neste navegador'; }],
    ['Criando o arquivo de save', async () => {
      G.save.installed = { v: VERSION, at: new Date().toISOString() }; G.persist();
      let ok = false; try { ok = !!JSON.parse(localStorage.getItem('relojoeiro.save.v1') || 'null'); } catch (e) { }
      return ok ? 'progresso, câmera e qualidade serão guardados' : { warn: 'este navegador não guarda dados: o progresso some ao fechar' };
    }],
    ['Deixando o jogo offline', async () => {
      if (!('serviceWorker' in navigator) || !/^https?:$/.test(location.protocol)) return { warn: 'disponível quando o jogo estiver hospedado no seu site' };
      try {
        const reg = await Promise.race([navigator.serviceWorker.register('sw.js'), wait(3000).then(() => { throw 0; })]);
        await Promise.race([navigator.serviceWorker.ready, wait(6000)]);
        return reg && reg.active ? 'arquivos guardados no aparelho, joga sem internet' : { warn: 'não deu para guardar offline agora; abra de novo com internet' };
      } catch (e) { return { warn: 'disponível quando o jogo estiver hospedado no seu site' }; }
    }]
  ];

  function renderSteps() { $('iSteps').innerHTML = STEPS.map(s => `<li>${s[0]}<small></small></li>`).join(''); }
  async function run() {
    $('iStart').hidden = true; $('iNote').textContent = 'Instalando…';
    Sfx.init();
    const lis = [...$('iSteps').children];
    for (let i = 0; i < STEPS.length; i++) {
      const li = lis[i]; li.className = 'run'; progress(i / STEPS.length + 0.02);
      await frame(); await wait(120);
      const t0 = performance.now(); let res;
      try { res = await STEPS[i][1](); } catch (e) { res = { warn: 'ignorado neste aparelho' }; }
      const left = 520 - (performance.now() - t0); if (left > 0) await wait(left);
      li.className = res && res.warn ? 'warn' : 'ok'; li.querySelector('small').textContent = res && res.warn ? res.warn : res || '';
      progress((i + 1) / STEPS.length); try { Sfx.ui(); } catch (e) { }
    }
    G.setInstalled(true);
    $('iNote').textContent = deviceNote();
    $('iPlay').hidden = false; $('iPlay').classList.remove('hide'); $('iPlay').focus({ preventScroll: true });
    if (deferred) $('iDevice').hidden = false;
    try { Sfx.titleHit(); } catch (e) { }
  }
  function deviceNote() {
    if (standalone) return 'Instalado como app neste aparelho.';
    if (deferred) return 'Instalação concluída. Também dá para instalar como app no aparelho.';
    if (ios) return 'Instalação concluída. No iPhone, para ter o ícone na tela: Compartilhar → Adicionar à Tela de Início (na versão hospedada).';
    return 'Instalação concluída. Seu save fica guardado neste navegador.';
  }
  function open() {
    G.hideAll(); renderSteps(); progress(0);
    $('iStart').hidden = false; $('iPlay').hidden = true; $('iDevice').hidden = true;
    $('iNote').textContent = 'O jogo precisa ser instalado antes de jogar. Leva poucos segundos e ocupa cerca de 2 MB.';
    $('installer').classList.remove('hide'); $('installer').classList.add('on');
    setTimeout(() => $('iStart').focus({ preventScroll: true }), 60);
  }
  async function uninstall() {
    try { if ('serviceWorker' in navigator) (await navigator.serviceWorker.getRegistrations()).forEach(r => r.unregister()); } catch (e) { }
    try { if (window.caches) (await caches.keys()).forEach(k => caches.delete(k)); } catch (e) { }
    G.uninstall(); open();
  }
  $('iStart').addEventListener('click', run);
  $('iPlay').addEventListener('click', () => { $('installer').classList.add('hide'); $('installer').classList.remove('on'); $('boot').classList.remove('hide'); $('boot').classList.add('on'); G.bootGo(); });
  $('iDevice').addEventListener('click', async () => { if (!deferred) return; deferred.prompt(); try { const c = await deferred.userChoice; if (c.outcome === 'accepted') { $('iDevice').hidden = true; $('iNote').textContent = 'Instalado como app. Pode abrir pelo ícone, até sem internet.'; } } catch (e) { } deferred = null; });

  if (!G.installed) open();
  return { open, uninstall };
})();
