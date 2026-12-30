/* Scroll scenes, the breathing guide, the journey and the small demos. */
(() => {
  const $ = (s, el = document) => el.querySelector(s), $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const { ramp, lerp, clamp } = window.Coast;

  // Menu
  const nav = $('.nav'), menu = $('.menu');
  const setMenu = (open) => { nav.classList.toggle('open', open); menu.setAttribute('aria-expanded', open); };
  menu.addEventListener('click', () => setMenu(!nav.classList.contains('open')));
  $('#links').addEventListener('click', () => setMenu(false));
  addEventListener('keydown', (e) => { if (e.key === 'Escape' && nav.classList.contains('open')) { setMenu(false); menu.focus(); } });

  const voyage = $('#voyage');
  if (!voyage) return;

  const reduce = matchMedia('(prefers-reduced-motion: reduce)');
  const still = $('#still');
  let paused = reduce.matches, t = 40, last = 0;
  const showPause = () => { still.textContent = paused ? 'Play motion' : 'Pause motion'; still.setAttribute('aria-pressed', paused); };
  still.addEventListener('click', () => { paused = !paused; showPause(); wake(); });
  reduce.addEventListener('change', () => { paused = reduce.matches; showPause(); wake(); });
  showPause();

  // One entry per chapter. Between two of them the scene is mixed.
  const KEYS = [
    { hour: 22, days: 60, storm: 0, lamp: .5, lanterns: 14, back: 4, left: 180 },
    { hour: 22, days: 60, storm: .8, lamp: .35, lanterns: 14, back: 4, left: 180 },
    { hour: 22, days: 60, storm: 1, lamp: .5, lanterns: 14, back: 4, left: 128, breath: 1 },
    { hour: 22, days: 60, storm: .9, lamp: .5, lanterns: 14, back: 4, left: 52, breath: .4 },
    { hour: 22, days: 60, storm: .62, lamp: .5, lanterns: 14, back: 4, left: 0 },
    { hour: 23, days: 60, storm: 0, lamp: .7, lanterns: 15, back: 4, left: 0 },
    { hour: 28.4, days: 1, storm: 0, lamp: .45, lanterns: 1, back: 0, left: 0 },
    { hour: 30.8, days: 30, storm: 0, lamp: .4, lanterns: 18, back: 5, left: 0 },
    { hour: 36, days: 365, storm: 0, lamp: .4, lanterns: 72, back: 11, left: 0 },
  ];
  const BREAK = 4; // the storm breaks between chapter 4 and 5
  const chapters = $$('.chapter');

  function sceneAt(pos) {
    const i = Math.min(Math.floor(pos), KEYS.length - 2), u = pos - i, e = ramp(u, .12, .88);
    const a = KEYS[i], b = KEYS[i + 1], s = { t, part: 0, fall: 1, moon: 120 };
    for (const k of ['hour', 'storm', 'lamp', 'lanterns', 'back', 'left', 'days']) s[k] = lerp(a[k], b[k], e);
    // Days pass faster and faster, as they do.
    if (i >= 6) s.days = Math.exp(lerp(Math.log(a.days), Math.log(b.days), e));
    if (i === BREAK) {
      s.part = ramp(u, .08, .5);
      s.storm = .62 * (1 - ramp(u, .4, .6));
      s.fall = clamp((u - .42) / .42);
      s.lanterns = u < .42 ? 14 : 15;
      s.lamp = .5 + .5 * ramp(u, .05, .35) - .3 * ramp(u, .6, 1);
    }
    const breath = lerp(a.breath || 0, b.breath || 0, e);
    if (breath) s.lamp = lerp(s.lamp, .12 + .88 * breathAt(t), breath);
    return s;
  }

  // Four seconds in, six out.
  const breathAt = (t) => { const x = t % 10; return x < 4 ? ramp(x, 0, 4) : 1 - ramp(x, 4, 10); };

  let quality = 1, slow = 0; // drops a step when a device cannot keep up
  const fit = (canvas) => {
    const w = canvas.clientWidth, h = canvas.clientHeight;
    const d = Math.min(devicePixelRatio || 1, 2, Math.sqrt(2.6e6 / (w * h || 1))) * quality;
    canvas.width = Math.round(w * d); canvas.height = Math.round(h * d);
    const tall = w <= 760 || w / h < .9;
    const k = tall ? Math.min(w / 390, h / 640) : Math.max(h / 545, w / 1150);
    const ox = tall ? w - 390 * k * (w > 500 ? 1.1 : .97) : w * .8 - 292 * k;
    return { ctx: canvas.getContext('2d'), w: w * d, h: h * d, k: k * d, ox: ox * d, oy: h * (tall ? .39 : .63) * d, moon: tall ? -200 : 0 };
  };

  const coast = $('#coast'), night = $('#night');
  let view, nightView, centers = [];
  const measure = () => {
    view = fit(coast);
    nightView = fit(night);
    if (nightView.w / nightView.h < .9) nightView.oy = nightView.h * .5;
    centers = chapters.map((c) => {
      // Where the words are fully in view.
      const box = c.firstElementChild.getBoundingClientRect();
      return box.top + scrollY + box.height / 2;
    });
  };

  // Heads-up display
  const hudStorm = $('.hud-storm'), hudDays = $('.hud-days'), wave = $('#wave'), dot = $('#dot'), clock = $('#clock');
  const daysEl = $('#days'), daysWord = $('#days-word'), ring = $('#ring'), breathWord = $('#breath');
  const waveLen = wave.getTotalLength();
  const text = (el, v) => { if (el.textContent !== v) el.textContent = v; };
  function hud(pos, s) {
    hudStorm.classList.toggle('on', pos > .55 && pos < 4.6);
    hudDays.classList.toggle('on', pos > 5.6);
    const sec = Math.round(s.left), p = wave.getPointAtLength(waveLen * (1 - s.left / 180));
    text(clock, `${sec / 60 | 0}:${String(sec % 60).padStart(2, '0')}`);
    dot.setAttribute('cx', p.x); dot.setAttribute('cy', p.y);
    const d = Math.max(1, Math.round(s.days));
    text(daysEl, String(d)); text(daysWord, d === 1 ? 'smoke-free day' : 'smoke-free days');
    ring.style.transform = `scale(${.55 + .45 * breathAt(t)})`;
    text(breathWord, t % 10 < 4 ? 'Breathe in' : 'Slowly out');
  }

  const tall = () => coast.clientWidth <= 760 || coast.clientWidth / coast.clientHeight < .9;
  function position() {
    // On a phone the words sit at the bottom, so that is where they "arrive".
    const y = scrollY + innerHeight * (tall() ? .7 : .5);
    if (y <= centers[0] || scrollY <= 0) return 0;
    for (let i = 0; i < centers.length - 1; i++) {
      if (y < centers[i + 1]) return i + clamp((y - centers[i]) / (centers[i + 1] - centers[i]));
    }
    return centers.length - 1;
  }

  // Draw only what is on screen, and only while something moves.
  const seen = new Set();
  let queued = false;
  const wake = () => { if (!queued) { queued = true; requestAnimationFrame(frame); } };
  function frame(now) {
    queued = false;
    const gap = now - last, dt = Math.min(.05, gap / 1000);
    if (gap < 200) slow = slow * .95 + gap * .05;
    if (slow > 25 && quality > .5) { quality *= .8; slow = 0; measure(); }
    last = now;
    if (!paused) t += dt;
    if (seen.has(voyage)) {
      let pos = position();
      if (reduce.matches) pos = Math.round(pos);
      const s = sceneAt(pos);
      Coast.draw(view.ctx, view, s);
      hud(pos, s);
    }
    if (seen.has(night.parentElement)) {
      Coast.draw(nightView.ctx, nightView, { t, hour: 22, days: 200, storm: 0, part: 0, fall: 1, lamp: .6, lanterns: 72, back: 11, moon: 60 });
    }
    if (seen.has(path)) walk();
    if (!paused && !document.hidden && seen.size) wake();
  }

  // The tour: the phone follows the words
  const steps = $$('.step'), shots = $$('.frame img');
  const show = (i) => { steps.forEach((s, n) => s.classList.toggle('on', n === i)); shots.forEach((s, n) => s.classList.toggle('on', n === i)); };
  show(0);
  const tour = new IntersectionObserver((es) => es.forEach((e) => { if (e.isIntersecting) show(+e.target.dataset.shot); }), { rootMargin: '-50% 0px -50% 0px' });
  steps.forEach((s) => tour.observe(s));

  // Thirty days, two of them with a cigarette
  const month = $('.month'), kept = $('#kept');
  const count = new IntersectionObserver(([e]) => {
    if (!e.isIntersecting) return;
    count.disconnect();
    month.classList.add('on');
    if (reduce.matches) return;
    const from = performance.now();
    const tick = (now) => { const u = clamp((now - from) / 1500); kept.textContent = Math.round(28 * u); if (u < 1) requestAnimationFrame(tick); };
    requestAnimationFrame(tick);
  }, { threshold: .4 });
  count.observe(month);

  // The journey: a path through twelve places, and Gale who walks it
  const path = $('#path'), svg = $('svg', path), places = $$('li', path), bird = $('#gale'), birdCtx = bird.getContext('2d');
  const lines = $$('path', svg), done = $('.done', svg);
  let way = [], total = 0, walked = 0;
  function lay() {
    const w = path.clientWidth, narrow = innerWidth <= 760, amp = narrow ? 14 : w * .055;
    const pts = places.map((li, i) => [narrow ? 40 + (i % 2 ? amp : -amp) * .8 : w / 2 + (i % 2 ? amp : -amp), li.offsetTop + (narrow ? 50 : 60)]);
    const end = [pts[pts.length - 1][0], path.clientHeight + 20];
    let d = `M${pts[0][0]} ${pts[0][1] - 40}L${pts[0]}`;
    [...pts, end].reduce((a, b) => { const m = (a[1] + b[1]) / 2; d += `C${a[0]} ${m} ${b[0]} ${m} ${b[0]} ${b[1]}`; return b; });
    svg.setAttribute('viewBox', `0 0 ${w} ${path.clientHeight}`);
    lines.forEach((p) => p.setAttribute('d', d));
    total = done.getTotalLength();
    way = Array.from({ length: 401 }, (_, i) => { const p = done.getPointAtLength(total * i / 400); return [p.x, p.y]; });
  }
  let hop = 0, birdAt = 0;
  function walk() {
    const y = innerHeight * .58 - path.getBoundingClientRect().top;
    let i = way.findIndex((p) => p[1] >= y);
    if (i < 0) i = way.length - 1;
    const want = i / 400;
    const before = walked;
    walked = reduce.matches ? want : walked + (want - walked) * .14;
    hop += Math.abs(walked - before) * 260;
    const f = walked * 400, n = Math.min(399, f | 0), u = f - n;
    const x = lerp(way[n][0], way[n + 1][0], u), by = lerp(way[n][1], way[n + 1][1], u);
    // Dots light up behind the bird, one by one.
    const lit = Math.floor(total * walked / 24);
    done.style.strokeDasharray = lit ? `${'0 24 '.repeat(lit)}0 ${total}` : `0 ${total}`;
    places.forEach((li) => li.classList.toggle('on', li.offsetTop + 60 <= by + 30));
    const size = bird.clientWidth;
    bird.style.transform = `translate(${x - size / 2}px, ${by - size * .92}px)`;
    if (t !== birdAt || walked !== before) { birdAt = t; Coast.gale(birdCtx, 192, t, hop); }
  }

  // Try the question
  const REPLIES = {
    passed: 'Then a lantern lights up on your shore. Scroll on to watch it land.',
    strong: 'Then we go one more round, with something different. Some storms take longer. You can also call your person from here.',
    smoked: 'Thank you for being honest. Nothing is taken away. We look at it together for a minute, and change one thing in your plan.',
  };
  $$('.answers button').forEach((b) => b.addEventListener('click', () => {
    $$('.answers button').forEach((x) => x.setAttribute('aria-pressed', x === b));
    $('#reply').textContent = REPLIES[b.dataset.say];
    if (b.dataset.say === 'passed') setTimeout(() => go($('#passed')), reduce.matches ? 1600 : 700);
  }));
  const go = (el) => {
    const box = el.firstElementChild.getBoundingClientRect();
    scrollBy({ top: box.top + box.height / 2 - innerHeight * (tall() ? .7 : .5), behavior: reduce.matches ? 'auto' : 'smooth' });
  };
  // Links to a chapter should land where its words are, not at its edge.
  $$('a[href="#sos"]').forEach((a) => a.addEventListener('click', (e) => { e.preventDefault(); history.pushState(null, '', '#sos'); go($('#sos')); }));

  const visible = new IntersectionObserver((es) => {
    es.forEach((e) => (e.isIntersecting ? seen.add(e.target) : seen.delete(e.target)));
    wake();
  }, { rootMargin: '80px' });
  [voyage, path, night.parentElement].forEach((el) => visible.observe(el));

  const layout = () => { measure(); lay(); wake(); };
  addEventListener('scroll', wake, { passive: true });
  addEventListener('resize', layout);
  document.addEventListener('visibilitychange', wake);
  document.fonts.ready.then(layout);
  layout();
})();
