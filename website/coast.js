/* The coast of the Keeplight app, drawn on a canvas.
   Ported from lib/features/coast and lib/features/companion, so the website
   and the app show the same place. The world is 390 wide, y = 0 is the horizon. */
(() => {
  const { sin, cos, PI, min, max, abs, pow, floor } = Math;
  const lerp = (a, b, t) => a + (b - a) * t;
  const clamp = (x, a = 0, b = 1) => min(b, max(a, x));
  const ramp = (x, a, b) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t); };
  const noise = (i, s = 0) => { const x = sin(i * 127.1 + s * 311.7) * 43758.5453; return x - floor(x); };
  const hex = (h) => [h >> 16 & 255, h >> 8 & 255, h & 255];
  const mix = (a, b, t) => { t = clamp(t); return [0, 1, 2].map((i) => a[i] + (b[i] - a[i]) * t); };
  const css = (c, a = 1) => `rgba(${c[0] | 0},${c[1] | 0},${c[2] | 0},${clamp(a).toFixed(3)})`;

  const SHADE = hex(0x0B1722), BLACK = hex(0x05101A), WHITE = [255, 255, 255];
  const sky = (top, mid, low, sea, deep, land, far, smog, cloud, night) =>
    ({ top: hex(top), mid: hex(mid), low: hex(low), sea: hex(sea), deep: hex(deep), land: hex(land), far: hex(far), smog: hex(smog), cloud: hex(cloud), night });
  const NIGHT = sky(0x071421, 0x10293C, 0x28495A, 0x1B3D4E, 0x0A1C29, 0x122B33, 0x1A3645, 0x4B5358, 0x1C2E3D, 1);
  const DAWN = sky(0x27496A, 0x7D86A0, 0xF1B48E, 0x6E8797, 0x274657, 0x2C4A4C, 0x6B7A8A, 0x8E8784, 0x5B6880, .45);
  const DAY = sky(0x2C6E92, 0x63A3B8, 0xBFDDD9, 0x3F8C9A, 0x1B5568, 0x3F6D55, 0x7DA9AE, 0xA0A49D, 0x6E8797, 0);
  const HOURS = [[0, NIGHT], [5.2, NIGHT], [6.8, DAWN], [9, DAY], [16, DAY], [24, DAY]];
  const inkAt = (h) => {
    if (h >= 20) return NIGHT;
    let i = 0;
    while (HOURS[i + 1][0] < h) i++;
    const [h0, a] = HOURS[i], [h1, b] = HOURS[i + 1], t = ramp(h, h0, h1), o = {};
    for (const k in a) o[k] = k === 'night' ? lerp(a[k], b[k], t) : mix(a[k], b[k], t);
    return o;
  };

  // One soft light per colour, stamped many times.
  const sprites = new Map();
  const glow = (c, x, y, r, col, a) => {
    if (a <= .004) return;
    let s = sprites.get(col);
    if (!s) {
      s = document.createElement('canvas');
      s.width = s.height = 64;
      const g = s.getContext('2d'), k = hex(col), f = g.createRadialGradient(32, 32, 0, 32, 32, 32);
      f.addColorStop(0, css(k)); f.addColorStop(.32, css(k, .4)); f.addColorStop(1, css(k, 0));
      g.fillStyle = f; g.fillRect(0, 0, 64, 64);
      sprites.set(col, s);
    }
    c.globalAlpha = clamp(a);
    c.drawImage(s, x - r, y - r, r * 2, r * 2);
    c.globalAlpha = 1;
  };

  const paths = new Map();
  const path = (d) => { let p = paths.get(d); if (!p) paths.set(d, p = new Path2D(d)); return p; };
  const fill = (c, d, col, a) => { c.fillStyle = css(col, a); c.fill(typeof d === 'string' ? path(d) : d); };
  const line = (c, d, col, w, a) => {
    c.strokeStyle = css(col, a); c.lineWidth = w; c.lineCap = c.lineJoin = 'round';
    c.stroke(typeof d === 'string' ? path(d) : d);
  };
  const rect = (c, x, y, w, h, col, a) => { c.fillStyle = css(col, a); c.fillRect(x, y, w, h); };
  const oval = (c, x, y, w, h, col, a) => { c.beginPath(); c.ellipse(x, y, w / 2, h / 2, 0, 0, PI * 2); c.fillStyle = css(col, a); c.fill(); };

  // Points along the shore and the way up to the door, where lanterns stand.
  const along = (start, curves) => {
    const pts = [start];
    let p = start;
    for (const q of curves) {
      for (let i = 1; i <= 40; i++) {
        const t = i / 40, u = 1 - t;
        pts.push([0, 1].map((k) => u * u * u * p[k] + 3 * u * u * t * q[k] + 3 * u * t * t * q[k + 2] + t * t * t * q[k + 4]));
      }
      p = [q[4], q[5]];
    }
    const len = [0];
    for (let i = 1; i < pts.length; i++) len.push(len[i - 1] + Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]));
    return (f) => {
      const want = clamp(f) * len[len.length - 1];
      let i = 1;
      while (i < len.length - 1 && len[i] < want) i++;
      const t = (want - len[i - 1]) / (len[i] - len[i - 1] || 1);
      return [lerp(pts[i - 1][0], pts[i][0], t), lerp(pts[i - 1][1], pts[i][1], t)];
    };
  };
  const shoreAt = along([236, -2], [[226, 26, 262, 44, 250, 70], [236, 98, 150, 92, 92, 116], [50, 134, 20, 150, -30, 156]]);
  const wayAt = along([297, -30], [[309, -14, 327, 9, 312, 41], [298, 76, 242, 115, 224, 176]]);
  const spots = [];
  for (let n = 0; n < 72; n++) {
    let x, y;
    if (n < 34) {
      [x, y] = shoreAt(.04 + .9 * (((n * 13 + 5) % 34) + .5) / 34);
    } else {
      const j = (n - 34) * 15 % 38, f = .06 + .9 * ((j >> 1) + .5) / 19;
      [x, y] = wayAt(f);
      x += j % 2 ? 7 + 5 * f : -13 - 5 * f;
    }
    const near = ramp(y, 0, 150);
    spots.push({ x: x + 3 + 5 * noise(n, 11), y: y + 3 + 5 * noise(n, 13), up: 7 + 9 * near + 3 * noise(n, 12), near, n });
  }
  const LAMP = [292, -168];

  /* ---- what comes back to the coast ---- */
  const sway = (c, x, y, a) => { c.translate(x, y); c.rotate(a); };
  const animals = {
    gulls: [150, -120, 58, 1, (c, t, k) => {
      for (let i = 0; i < 4; i++) {
        const a = t * .13 + i * 1.7, x = 76 * sin(a), y = 26 * sin(a * 2 + i) - i * 12;
        const f = sin(t * 3.4 + i * 2) * ramp(sin(t * .5 + i), -.2, .5), s = 13 - i * 1.4;
        const p = new Path2D();
        p.moveTo(x - s, y - 3 - f * 6);
        p.quadraticCurveTo(x - s * .4, y - 6 + f * 2, x, y);
        p.quadraticCurveTo(x + s * .4, y - 6 + f * 2, x + s, y - 3 - f * 6);
        line(c, p, k(0xF5F2E9), 3);
      }
    }],
    sailboat: [96, 14, 40, 1, (c, t, k) => {
      sway(c, 8 * sin(t * .07), 1.6 * sin(t), .04 * sin(t * .7));
      line(c, 'M0-8V-98', k(0x6B5A45), 3);
      fill(c, 'M4-94Q38-50 42-18Q22-15 4-18Z', k(0xF7F1E3));
      fill(c, 'M-4-84Q-22-50-34-18Q-18-16-4-18Z', k(0xF0A35E));
      fill(c, 'M-40-11H46L34 5H-28Z', k(0x34596A));
      line(c, 'M-38-11H44', k(0xF7F1E3), 2.4);
    }],
    poppies: [278, 2, 24, 0, (c, t, k) => {
      for (let i = 0; i < 6; i++) {
        const x = -38 + i * 15, h = 40 + 34 * noise(i, 18), tx = x + 6 * sin(t * .9 + i * 1.4);
        line(c, new Path2D(`M${x} 3Q${x - 3} ${-h * .5} ${tx} ${-h}`), k(0x7E9C63), 2.8);
        for (let p = 0; p < 4; p++) {
          const a = p * PI / 2 + .6 + i;
          oval(c, tx + cos(a) * 6, -h + sin(a) * 4.2, 15, 12, k(i % 2 ? 0xF2B14F : 0xEE8A5E));
        }
        oval(c, tx, -h, 7.2, 7.2, k(0x4A3524));
      }
    }],
    grass: [258, -31, 20, 0, (c, t, k) => {
      for (let i = 0; i < 13; i++) {
        const x = -42 + i * 7, h = 34 + 44 * noise(i, 3), l = (noise(i, 4) - .5) * 26 + 7 * sin(t * 1.1 + i * .5);
        fill(c, new Path2D(`M${x - 2.6} 2Q${x + l * .2} ${-h * .6} ${x + l} ${-h}Q${x + l * .3 + 3} ${-h * .5} ${x + 3} 2Z`), k(i % 2 ? 0xA5B878 : 0x7FA06B));
      }
    }],
    thrift: [334, -30, 20, 0, (c, t, k) => {
      oval(c, 0, -6, 80, 24, k(0x6F8F62));
      for (let i = 0; i < 8; i++) {
        const x = -32 + i * 9.2, h = 34 + 24 * noise(i, 8), tx = x + 4 * sin(t * 1.2 + i);
        line(c, new Path2D(`M${x}-8L${tx} ${-h}`), k(0x6F8F62), 2.4);
        oval(c, tx, -h, 15, 15, k(0xE59AB4));
        oval(c, tx - 2, -h - 2.4, 6.8, 6.8, k(0xF6C6D5));
      }
    }],
    pine: [350, -28, 62, 0, (c, t, k) => {
      fill(c, 'M-4 4Q-1-44-10-80L-4-82Q8-44 6 4Z', k(0x6A5544));
      for (const [x, y, w, h, tone] of [[4, -42, 54, 20, 0x3E6B57], [-2, -62, 78, 25, 0x4B7D64], [8, -84, 62, 24, 0x5C9075]]) {
        oval(c, x + 8 + 2 * sin(t * .6) * (-y / 60), y, w, h, k(tone));
      }
    }],
    dinghy: [186, 66, 34, 1, (c, t, k) => {
      sway(c, 0, 2 * sin(t * 1.1), .045 * sin(t * .9));
      fill(c, 'M-48-24L50-27Q44-4 26 2H-32Q-45-6-48-24Z', k(0xC46F4E));
      fill(c, 'M-48-24L50-27L47-18L-46-15Z', k(0xF0E4CC));
      line(c, 'M-18-26L26-40', k(0xB99B6D), 3.4);
    }],
    heron: [238, 92, 40, 0, (c, t, k) => {
      const dark = k(0x4B6573), dip = ramp(sin(t * .33), .82, .97), x = lerp(20, 36, dip), y = lerp(-88, -48, dip);
      line(c, 'M-5 0L-4-36M6 0L3-36', dark, 2.4);
      fill(c, 'M-34-34Q-14-62 12-56Q22-48 12-38Q-8-28-34-34Z', k(0x9DB2BD));
      fill(c, 'M-34-34Q-12-50 8-46Q-8-30-34-34Z', dark);
      line(c, new Path2D(`M12-52C32-62 2-76 ${x} ${y}`), k(0xC7D5DB), 6.4);
      oval(c, x, y, 12, 12, k(0xDDE7EA));
      fill(c, new Path2D(`M${x + 3} ${y - 3}L${x + 26} ${y + 3 + dip * 8}L${x + 3} ${y + 3}Z`), k(0xE5A94E));
      line(c, new Path2D(`M${x - 1} ${y - 4}L${x - 15} ${y - 5}`), dark, 2.6);
    }],
    trawler: [24, 24, 44, 1, (c, t, k) => {
      sway(c, 0, 1.5 * sin(t * .8 + 1), .022 * sin(t * .6));
      fill(c, 'M-48-22L36-20Q46-24 54-32Q50-4 40 5H-42Z', k(0x2F6472));
      rect(c, -44, -4, 88, 5, k(0xC9614A));
      rect(c, -6, -48, 28, 28, k(0xF3ECDC));
      rect(c, -10, -52, 36, 5, k(0xC9614A));
      rect(c, -1, -43, 8, 9, k(0xFFD27A));
      rect(c, 10, -43, 8, 9, k(0xFFD27A));
      line(c, 'M-24-20V-76M-24-72L-46-34', k(0x6B5A45), 2.6);
    }],
    dolphins: [150, 34, 42, 1, (c, t, k) => {
      for (let i = 0; i < 2; i++) {
        const cycle = (t * .16 + i * .16) % 1;
        if (cycle > .42) continue;
        const u = cycle / .42;
        c.save();
        c.beginPath(); c.rect(-120, -130, 260, 130); c.clip();
        sway(c, lerp(-60, 50, u) + i * 22, 14 - 58 * sin(u * PI), lerp(-.85, .95, u));
        c.scale(.62, .62);
        fill(c, 'M-40 4Q-12-22 24-9Q34-5 48-2Q34 5 22 6Q-8 14-40 4Z', k(0x6E94A6));
        fill(c, 'M-38 4L-58-8L-52 5L-56 16Z', k(0x6E94A6));
        fill(c, 'M-6-13L-14-30L8-13Z', k(0x547A8D));
        c.restore();
      }
    }],
    ship: [182, 6, 44, 1, (c, t, k) => {
      c.translate(6 * sin(t * .05), sin(t * .7));
      line(c, 'M-24-12V-92M4-12V-100M30-12V-90', k(0x6B5A45), 2.6);
      for (const [x, top] of [[-24, -88], [4, -98], [30, -86]]) {
        for (let i = 0; i < 3; i++) {
          const y = top + i * 25, w = 9 + i * 2.6;
          fill(c, `M${x - w} ${y}Q${x} ${y - 3} ${x + w} ${y}Q${x + w + 6} ${y + 11} ${x + w + 1} ${y + 21}Q${x} ${y + 17} ${x - w - 1} ${y + 21}Q${x - w + 5} ${y + 11} ${x - w} ${y}Z`, k(i === 1 ? 0xF1E6CF : 0xFBF6EA));
        }
      }
      fill(c, 'M-48-20L46-14L64-24Q50 2 38 5H-36Q-47-4-48-20Z', k(0x5A4334));
      line(c, 'M-46-10L46-5', k(0xE5B65C), 2.4);
    }],
  };
  const ORDER = Object.keys(animals);

  function returned(c, ink, t, count, atSea) {
    const k = (h) => mix(hex(h), hex(0x0E2433), ink.night * .42);
    ORDER.forEach((name, i) => {
      const [x, y, size, sea, draw] = animals[name], a = clamp(count - i);
      if (!!sea !== atSea || a <= 0) return;
      c.save();
      c.translate(x, y);
      c.scale(size / 100, size / 100);
      c.globalAlpha = a;
      draw(c, t, k);
      c.restore();
    });
  }

  function lighthouse(c, ink) {
    c.save();
    c.translate(292, -34);
    const d = (h) => mix(hex(h), SHADE, .5 * ink.night);
    const cap = d(0x2F4F5C), lit = mix(cap, hex(0xFFD27A), .35 + .6 * ink.night);
    const tower = path('M-15 2L-9.5-112H9.5L15 2Z');
    fill(c, tower, d(0xEFE9DB));
    c.save(); c.clip(tower);
    rect(c, -20, -74, 40, 24, d(0x4F7F8C));
    rect(c, 3.5, -120, 17, 124, SHADE, .17);
    c.restore();
    for (const y of [-92, -40]) { c.beginPath(); c.roundRect(-3.2, y - 3.5, 4.4, 7, 2.2); c.fillStyle = css(lit); c.fill(); }
    c.fillStyle = css(cap);
    c.beginPath(); c.roundRect(-5, -15, 10, 17, [5, 5, 0, 0]); c.fill();
    c.beginPath(); c.roundRect(-15, -117, 30, 5, 1.6); c.fill();
    line(c, 'M-14-123H14M-14-117V-123M-7-117V-123M7-117V-123M14-117V-123', cap, 1.2);
    const g = c.createLinearGradient(0, -143, 0, -117);
    g.addColorStop(0, '#FFE9B5'); g.addColorStop(1, '#FFB949');
    c.fillStyle = g; c.fillRect(-8, -143, 16, 26);
    line(c, 'M-8-143V-117M0-143V-117M8-143V-117', cap, 1.3);
    fill(c, 'M-11.5-142Q-9-155 0-157Q9-155 11.5-142Z', cap);
    line(c, 'M0-157V-164', cap, 1.6);
    oval(c, 0, -165, 3.6, 3.6, cap);
    c.restore();
  }

  const HOMES = [[14, 15, 17], [34, 18, 23], [57, 13, 15], [74, 17, 27], [95, 15, 18], [114, 18, 21], [136, 13, 14]];

  /* view: { w, h, k, ox, oy } in canvas pixels.
     s: { t, hour, days, storm, lamp, part, fall, lanterns, back } */
  function coast(c, view, s) {
    const { w, h, k, ox, oy } = view, { t, storm, lamp } = s;
    const clear = 1 - Math.exp(-s.days / 27), ink = inkAt(s.hour % 24);
    const l = -ox / k, r = (w - ox) / k, top = -oy / k, bottom = (h - oy) / k;
    c.setTransform(k, 0, 0, k, ox, oy);

    // Sky
    const dull = (1 - clear) * .42, sk = (x) => css(mix(mix(x, ink.smog, dull), ink.cloud, storm * .55));
    let g = c.createLinearGradient(0, max(top, -420), 0, 0);
    g.addColorStop(0, sk(ink.top)); g.addColorStop(.58, sk(ink.mid)); g.addColorStop(1, sk(ink.low));
    c.fillStyle = g; c.fillRect(l, top, r - l, 3 - top);
    const show = ink.night * ramp(clear, .04, .75) * (1 - storm);
    if (show > .02) {
      const n = (24 + 96 * clear) * clamp((r - l) / 390, 1, 2.2) | 0;
      for (let i = 0; i < n; i++) {
        const y = -70 - noise(i, 2) * 380;
        if (y < top) continue;
        const tw = .62 + .38 * sin(t * (.6 + noise(i, 5)) + i * 2.1);
        glow(c, l + noise(i, 1) * (r - l), y, 1.4 + 2.4 * noise(i, 3) * noise(i, 4), 0xFFF6DE, show * tw * (.45 + .55 * noise(i, 6)));
      }
    }
    const day = 1 - ink.night > .55, mx = s.moon + (day ? 40 : 0), my = view.moon || (day ? -262 : -270);
    const ma = (.25 + .75 * clear) * (1 - storm), body = day ? 0xFFEFC9 : 0xF2EBD8;
    glow(c, mx, my, 62, body, .3 * ma);
    oval(c, mx, my, 30, 30, hex(body), ma);
    if (!day) { oval(c, mx - 4, my - 3, 6, 6, hex(0xD9D2BF), ma); oval(c, mx + 5, my + 4, 4.4, 4.4, hex(0xD9D2BF), ma); }

    // Far land
    const far = mix(ink.far, ink.smog, (1 - clear) * .6);
    fill(c, new Path2D(`M${l} 0V-26Q-150-52-60-30Q20-34 45-28Q70-22 95-26Q120-30 145-20Q170-10 206 0Z`), mix(far, ink.low, .35));
    fill(c, new Path2D(`M${l} 1V-10Q-120-30-30-14Q40-20 68-18Q96-16 118-17Q140-18 158-11Q176-4 190 1Z`), far);

    // Sea
    const murk = (1 - clear) * .5;
    const near = mix(mix(ink.deep, ink.smog, murk * .55), ink.cloud, storm * .5);
    g = c.createLinearGradient(0, 0, 0, 230);
    g.addColorStop(0, css(mix(mix(ink.sea, ink.smog, murk), ink.cloud, storm * .6))); g.addColorStop(1, css(near));
    c.fillStyle = g; c.fillRect(l, 0, r - l, bottom);
    const crest = mix(ink.low, WHITE, .3);
    for (let i = 0; i < 9; i++) {
      const f = i / 8, y = 7 + 215 * pow(f, 1.5);
      if (y > bottom + 12) break;
      const amp = (.7 + 3.4 * f) * (1 + storm * 2.6), len = 26 + 62 * f, sp = .35 + .3 * f, p = new Path2D();
      for (let x = l - 10; x <= min(r, 330) + 10; x += 9 + 7 * f) {
        const yy = y + amp * sin(x / len * 2 + t * sp + i * 1.9) + amp * .5 * sin(x / len * 3.3 - t * sp * .7 + i);
        x === l - 10 ? p.moveTo(x, yy) : p.lineTo(x, yy);
      }
      if (storm > .02 || i > 3) {
        const b = new Path2D(p);
        b.lineTo(r + 20, bottom + 40); b.lineTo(l - 20, bottom + 40); b.closePath();
        fill(c, b, near, .16 + .22 * storm);
      }
      line(c, p, crest, .9 + 1.3 * f, (.1 + .14 * clear + .2 * storm) * (1 - f * .3));
    }
    const ra = (.2 + .8 * ink.night) * (.25 + .75 * lamp);
    for (let i = 0; i < 12; i++) {
      const y = 5 + i * 5.4, half = (4 + i * 1.6) * (.7 + .3 * sin(t * .9 + i * 2.6)), x = 212 - i * 2.4 + 3 * sin(t * 1.1 + i * 1.7);
      line(c, new Path2D(`M${x - half} ${y}H${x + half}`), hex(0xFFD88F), 1.8, ra * .55 * (1 - i / 13));
    }

    returned(c, ink, t, s.back, true);
    smog(c, ink, l, r, clear, t, true);

    // Village
    const wall = mix(mix(ink.land, ink.far, .5), ink.smog, (1 - clear) * .35), roof = mix(wall, SHADE, .35);
    let n = 0;
    for (const [x, hw, hh] of HOMES) {
      rect(c, x, -7 - hh, hw, hh + 5, wall);
      fill(c, `M${x - 2} ${-7 - hh}L${x + hw / 2} ${-16 - hh}L${x + hw + 2} ${-7 - hh}Z`, roof);
      for (let row = 0; row < (hh > 20 ? 2 : 1); row++) for (let col = 0; col < 2; col++) {
        const on = ramp(2 + 19 * clear - noise(n++ * 7 + 3, 9) * 21, 0, 1.5) * (.25 + .75 * ink.night);
        const wx = x + hw * (.3 + .42 * col), wy = -hh - 1 + row * 9;
        rect(c, wx - 1.55, wy - 2.1, 3.1, 4.2, mix(roof, hex(0xFFD27A), on));
        glow(c, wx, wy, 9, 0xFFC55C, .34 * on);
      }
    }

    // Beam
    const strength = (.28 + .72 * ink.night) * (.4 + .6 * lamp) * (1 - .35 * storm);
    for (const side of [0, PI]) {
      const x = cos(t * .42 + side), z = sin(t * .42 + side), dir = x < 0 ? -1 : 1;
      const len = (330 + max(0, -l) * .7) * abs(x) + 24, spread = 13 + 26 * (z * .5 + .5) * len / 330;
      const a = strength * (.24 + .16 * z) * (.55 + .45 * abs(x));
      g = c.createLinearGradient(LAMP[0], 0, LAMP[0] + dir * len, 0);
      const bc = hex(0xFFE2A6);
      g.addColorStop(0, css(bc, a)); g.addColorStop(.45, css(bc, a * .32)); g.addColorStop(1, css(bc, 0));
      c.fillStyle = g;
      c.beginPath();
      c.moveTo(LAMP[0], LAMP[1] - 3); c.lineTo(LAMP[0] + dir * len, LAMP[1] - spread - 8);
      c.lineTo(LAMP[0] + dir * len, LAMP[1] + spread - 8); c.lineTo(LAMP[0], LAMP[1] + 3);
      c.fill();
    }

    // Headland
    const land = mix(ink.land, ink.smog, (1 - clear) * .28), L = l - 30, R = r + 30, B = bottom + 40;
    fill(c, new Path2D(`M212 3C226-4 226-24 246-30C276-38 320-37 350-30C372-26 392-34 ${max(R, 420)}-40V${B}H${L}V158C20 150 50 134 92 116C150 92 236 98 250 70C262 44 226 26 236 8Z`), land);
    fill(c, new Path2D(`M212 3C226-4 226-24 246-30C250-14 262 0 256 14C254 30 276 46 262 74C252 98 170 104 104 124C60 138 20 156 ${L} 164V158C20 150 50 134 92 116C150 92 236 98 250 70C262 44 226 26 236 8Z`), mix(land, BLACK, .35));
    fill(c, new Path2D(`M294-34C306-14 322 10 306 40C290 74 232 112 214 176L190 ${max(B, 260)}H222L234 176C252 118 306 78 318 42C332 8 314-16 300-34Z`), mix(land, ink.low, .16));

    lighthouse(c, ink);
    const flick = 1 + .02 * sin(t * 3.1) + .015 * sin(t * 7.3), hn = .45 + .55 * max(ink.night, storm), hr = (34 + 118 * lamp) * flick;
    glow(c, LAMP[0], LAMP[1], hr, 0xFFC55C, .5 * hn);
    glow(c, LAMP[0], LAMP[1], hr * .45, 0xFFE6B0, .75 * hn);
    oval(c, LAMP[0], LAMP[1], 10.4, 10.4, hex(0xFFF4D6));

    returned(c, ink, t, s.back, false);

    // Lanterns. The last one may still be on its way down from the lamp.
    const post = mix(ink.land, BLACK, .55), gl = .35 + .65 * max(ink.night, storm * .8);
    for (const p of spots) {
      const flying = s.fall < 1 && p.n === s.lanterns - 1, born = flying ? s.fall : clamp(s.lanterns - p.n);
      if (born <= 0) continue;
      let x = p.x, y = p.y - p.up;
      if (flying) {
        const e = born * born * (3 - 2 * born);
        x = lerp(LAMP[0], x, e); y = lerp(LAMP[1], y, e) - 46 * sin(born * PI);
      } else {
        line(c, new Path2D(`M${p.x} ${p.y}V${y}`), post, 1.1, born);
      }
      const size = (2 + 2 * p.near) * (flying ? 2.6 : 1);
      glow(c, x, y, size * 4.3 * (1 + .1 * sin(t * (1.6 + noise(p.n, 7)) + p.n)), 0xFFB43D, flying ? .7 * min(1, born * 6) : .5 * gl * born);
      glow(c, x, y, size * 1.9, 0xFFEDC2, min(1, born * 6));
    }

    smog(c, ink, l, r, clear, t, false);
    if (storm > .01) clouds(c, ink, l, r, top, s);
    if (storm > .15) {
      const a = ramp(storm, .15, 1) * (1 - s.part), wide = r - l + 80, H = bottom + 250, count = 80 * a * clamp((r - l) / 390, 1, 2.4) | 0;
      const p = new Path2D();
      for (let i = 0; i < count; i++) {
        const y = -250 + (noise(i, 71) * H + t * (260 + 120 * noise(i, 72))) % H, x = l + (noise(i, 73) * wide + (y + 250) * .22) % wide - 40;
        p.moveTo(x, y); p.lineTo(x + 3.4, y + 15);
      }
      line(c, p, hex(0xC6D8E4), 1.1, .26 * a);
    }
  }

  function smog(c, ink, l, r, clear, t, back) {
    const amount = clamp(pow(1 - clear, 1.25) * (back ? .92 : .6));
    if (amount < .02) return;
    const g = c.createLinearGradient(0, -210, 0, 60);
    [[0, 0], [.45, .5], [.74, .62], [1, 0]].forEach(([at, a]) => g.addColorStop(at, css(ink.smog, a * amount)));
    c.fillStyle = g; c.fillRect(l, -210, r - l, 270);
    const s = back ? 0 : 20, col = ink.smog.map(Math.round), key = col[0] << 16 | col[1] << 8 | col[2];
    if (sprites.size > 40) sprites.clear();
    for (let i = 0; i < (back ? 7 : 5); i++) {
      const width = 190 + 130 * noise(i, 21 + s), span = r - l + width * 2;
      c.save();
      c.translate(l - width + (noise(i, 22 + s) * span + t * (2 + 3 * noise(i, 23))) % span, -150 + 180 * noise(i, 24 + s));
      c.scale(1, .2 + .09 * noise(i, 25));
      glow(c, 0, 0, width, key, .62 * amount);
      c.restore();
    }
  }

  function clouds(c, ink, l, r, top, s) {
    const o = s.part, open = o < .5 ? 4 * o * o * o : 1 - pow(-2 * o + 2, 3) / 2;
    for (let bank = 0; bank < 3; bank++) {
      const arrive = ramp(s.storm, bank * .12, .55 + bank * .16);
      if (arrive <= 0) continue;
      const y = max(top + 14, -352) + bank * 44 - 190 * (1 - arrive) - open * 60, slide = -130 * (1 - arrive);
      const col = mix(mix(ink.cloud, hex(0x0A141E), .5 - .16 * bank), hex(0x7E95AC), .08 * bank);
      const gap = open * (300 + 60 * bank) * max(1, (r - l) / 700), p = new Path2D();
      const puff = (x, v, a, b) => { p.moveTo(x + a, v); p.ellipse(x, v, a, b, 0, 0, PI * 2); };
      const mass = (from, to) => {
        if (to <= from) return;
        p.rect(from, top - 10, to - from, max(0, y - top + 10));
        for (let i = 0; i < (to - from) / 52 + 1; i++) {
          const rad = 46 + 26 * noise(i, 60 + bank);
          puff(from + i * 52 + 7 * sin(s.t * .22 + i + bank * 2), y + 16 * noise(i, 50 + bank), rad * 1.15, rad * .675);
        }
      };
      if (open <= 0) mass(l - 130 + slide, r + 60);
      else {
        mass(l - 130 - (LAMP[0] - gap - l) % 52, LAMP[0] - gap); mass(LAMP[0] + gap, r + 160);
        for (const x of [LAMP[0] - gap, LAMP[0] + gap]) for (let v = y; v > top - 60; v -= 58) puff(x, v, 54, 54);
      }
      fill(c, p, col, (.94 - .1 * bank) * (1 - open));
    }
  }

  /* Gale, the small seabird. 120 units square. */
  function gale(c, size, t, hop = 0) {
    const CREAM = hex(0xF8F1E1), SLATE = hex(0x557587), DEEP = hex(0x38566A), BEAK = hex(0xF2A147), INK = hex(0x13222C);
    c.setTransform(size / 120, 0, 0, size / 120, 0, 0);
    c.clearRect(0, 0, 120, 120);
    const b = .016 * sin(t * 1.9), up = abs(sin(hop)) * 5;
    oval(c, 60, 111, 56 - up * 2, 7, INK, .2);
    c.translate(0, -up);
    line(c, 'M50 98V109M45 110L50 106.5L56 110M68 98V109M63 110L68 106.5L74 110', BEAK, 3.6);
    c.translate(60, 104); c.rotate(.04 * sin(hop)); c.scale(1 + b * .6, 1 + b);
    fill(c, 'M-26-24Q-44-24-52-33Q-47-14-24-9Z', DEEP);
    const body = path('M0-84C23-84 34-60 34-34C34-10 19-2 0-2C-19-2-34-10-34-34C-34-60-23-84 0-84Z');
    fill(c, body, CREAM);
    c.save(); c.clip(body);
    fill(c, 'M-40 0V-90H6Q-25-74-21-40Q-20-8 12 0Z', hex(0xE3D6BE));
    fill(c, 'M-40-58Q-14-56 2-70Q16-80 34-78L30-100H-40Z', SLATE);
    oval(c, -7.5, -49, 8, 5, hex(0xF0A08B), .5); oval(c, 27, -49, 8, 5, hex(0xF0A08B), .5);
    c.restore();
    c.save(); c.translate(-3, -82); c.rotate(-.4 + .08 * sin(t * 1.2) + .2 * sin(hop * 2));
    for (const [a, l] of [[-.36, 13], [0, 18], [.36, 12]]) {
      c.save(); c.rotate(a); fill(c, `M-2.8 2Q-4.4 ${-l * .6} 0 ${-l}Q4.4 ${-l * .6} 2.8 2Z`, SLATE); c.restore();
    }
    c.restore();
    c.save(); c.translate(-15, -46); c.rotate(.12 * abs(sin(hop)));
    fill(c, 'M-6-8C8-13 17 0 12 14C7 28-7 34-20 34C-14 26-17 2-6-8Z', SLATE);
    line(c, 'M4 13Q-1 23-11 27', DEEP, 2.6);
    c.restore();
    const blink = t % 4.3 < .16 ? .1 : 1;
    for (const [x, y] of [[1, -58], [21, -59]]) {
      oval(c, x, y, 8.6, 10.4 * blink, INK);
      if (blink === 1) oval(c, x - 1.5, y - 2.2, 3.2, 3.2, WHITE);
    }
    c.translate(12.5, -51);
    fill(c, 'M-6 .4Q1-7.4 10 .6Q11.4 3.6 9 4.4Q2 1.8-6 .4Z', BEAK);
  }

  window.Coast = { draw: coast, gale, ramp, lerp, clamp };
})();
