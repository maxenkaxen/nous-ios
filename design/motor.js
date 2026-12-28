/* Nous levande linjer. Ren matematik: samma formler går att flytta till SwiftUI (Canvas + TimelineView).
   Punkterna ligger i nous-art.json. Alla vinklar i radianer, alla tider i sekunder. */
(function (root) {
  const TAU = Math.PI * 2, N = 72;
  const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
  const smooth = (x) => { x = clamp(x); return x * x * (3 - 2 * x); };
  const easeOut = (x) => 1 - Math.pow(1 - clamp(x), 3);
  const lerp = (a, b, m) => a + (b - a) * m;
  const rot = (x, y, cx, cy, a) => { const c = Math.cos(a), s = Math.sin(a), u = x - cx, v = y - cy; return [cx + u * c - v * s, cy + u * s + v * c]; };
  const wave = (t, i) => 12 * Math.sin(t * 0.8 + i * 1.7);

  /* Rörelsen för varje motiv. Ger [x, y] för en punkt. o = { t, open, touch }. extra() ritar det som inte är linjer. */
  const MOVES = {
    hands(o) {
      const c = o.t % 7, auto = smooth((c - 2) / 1.3) * (1 - smooth((c - 4) / 1.5));
      const k = o.touch == null ? auto : o.touch, idle = Math.sin(o.t * 1.1) * (1 - k);
      return {
        glow: [733, 632, 120 + 60 * k, 0.55 + 0.45 * k], spark: k > 0.9 ? [733, 632, (k - 0.9) * 10] : null,
        at(s, x, y) {
          const l = s.g === 'l', w = l ? smooth((x - 212) / 480) : smooth((1252 - x) / 480), d = l ? 1 : -1;
          return [x + d * w * (-7 + 21 * k + 3 * idle), y - d * w * (12 * k - 3 + 2.5 * idle)];
        }
      };
    },
    think(o) {
      const b = Math.sin(o.t * 1.4), nod = 0.05 * Math.sin(o.t * 0.8) + 0.015 * Math.sin(o.t * 2.1);
      const c = o.t % 3.2, tap = Math.max(0, Math.sin(clamp((c - 0.4) / 0.36) * Math.PI)) + Math.max(0, Math.sin(clamp((c - 0.95) / 0.36) * Math.PI));
      const dots = [0, 1, 2, 3].map((i) => { const p = (o.t / 3.4 + i / 4) % 1; return [712 + Math.sin(p * 5 + i * 2) * 26, 84 - p * 120, 3.5 + 4 * (1 - p), Math.sin(p * Math.PI)]; });
      return {
        glow: [705, 170, 150, 0.6 + 0.4 * Math.sin(o.t * 1.4)], dots,
        at(s, x, y) {
          if (s.g === 'rock') return [x, y];
          const up = smooth((640 - y) / 420);
          x += (x - 600) * 0.018 * b * up; y -= 6 * b * up;
          const h = smooth((330 - y) / 110);
          if (h > 0) [x, y] = rot(x, y, 640, 300, nod * h);
          if (s.g === 'far') [x, y] = rot(x, y, 712, 752, 0.13 * tap * smooth((y - 750) / 60));
          return [x, y];
        }
      };
    },
    lant(o) {
      const sx = 26 * Math.sin(o.t * 0.9), sy = 7 * Math.sin(o.t * 1.8), a = -0.15 * Math.cos(o.t * 0.9 - 0.5) + 0.02 * Math.sin(o.t * 3.1);
      const px = 800 + sx, py = 594 + sy, L = rot(px, py + 212, px, py, a), f = 1 + 0.05 * Math.sin(o.t * 11) + 0.04 * Math.sin(o.t * 17.3);
      const seen = [[684, 742], [700, 860], [930, 900], [712, 660], [900, 860], [668, 806], [880, 930], [742, 926], [962, 850]];
      return {
        glow: [L[0], L[1], 175 * f, 1],
        stars: seen.map(([x, y], i) => { const d = Math.hypot(x - L[0], y - L[1]); return [x, y, 7 + (i % 3) * 2, Math.exp(-Math.pow(d / 118, 4)) * (0.65 + 0.35 * Math.sin(o.t * 3 + i * 2))]; }),
        at(s, x, y) {
          if (s.g === 'hand') { const w = smooth((1330 - x) / 420); return [x + sx * w, y + sy * w]; }
          if (s.g === 'flame') { const h = clamp((830 - y) / 46); x += h * h * (4 * Math.sin(o.t * 7) + 2.5 * Math.sin(o.t * 12.7)); y -= h * 5 * Math.sin(o.t * 9.3); }
          return rot(x + sx, y + sy, px, py, a);
        }
      };
    },
    comp(o) {
      const c = 0.5 - 0.5 * Math.cos(o.t * 1.25), d = 0.24 * c, half = 0.823 - d, dy = 912 - 320 * Math.cos(half) - 694, hy = 694 + dy, sw = 5 * Math.sin(o.t * 0.62);
      const foot = 320 * Math.sin(half);
      return {
        glow: [614 + sw, hy, 130, 0.65 + 0.35 * c], line: [612 + sw - foot, 612 + sw + foot, 926, c],
        at(s, x, y, i) {
          if (s.g === 'arc') return [x, y];
          if (s.g === 'ray') { const r = Math.hypot(x - 615, y - 350), k = 1 + 0.05 * Math.sin(o.t * 2.4 - s.i * 0.7) * ((r - 200) / 46); return [615 + (x - 615) * k, 350 + (y - 350) * k]; }
          if (s.g === 'legl' || s.g === 'legr') { const q = rot(x, y, 612, 694, s.g === 'legl' ? -d : d); return [q[0] + sw, q[1] + dy]; }
          const w = smooth((y - 372) / 230); return [x + sw * w, y + dy * w];
        }
      };
    },
    icar(o) {
      const bob = 4 * Math.sin(o.t * 1.2), kick = (p) => 0.13 * Math.sin(o.t * 3 + p) + 0.03;
      return {
        glow: [740, 520, 170, 0.5], cut: 527,
        at(s, x, y, i) {
          if (s.g === 'wave') return [x + wave(o.t, s.i), y + 2 * Math.sin(o.t * 1.3 + x * 0.02)];
          if (s.g === 'rip') { const p = (o.t * 0.3 + s.i / 3) % 1, k = 0.55 + 0.75 * p; return [712 + (x - 712) * k, 528 + (y - 528) * k]; }
          if (s.g[0] === 'f') {
            const n = +s.g[1], p = (o.t / 8 + [0.45, 0.8, 0.12][n]) % 1, c = [[466, 262], [430, 444], [590, 160]][n];
            const q = rot(x, y, c[0], c[1], 0.5 * Math.sin(p * TAU * 2 + n));
            return [q[0] + [452, 420, 566][n] - c[0] + 34 * Math.sin(p * TAU * 2), q[1] + 120 + p * 360 - c[1]];
          }
          const u = i / (N - 1), far = smooth((u - 0.17) / 0.1) * (1 - smooth((u - 0.74) / 0.1)), one = s.g === 'leg1';
          const q = rot(x, y, one ? 676 : 812, one ? 388 : 420, kick(one ? 0 : 2.2) * far);
          return [q[0], q[1] + bob * (one ? 1 : -1)];
        },
        fade(s) {
          if (s.g === 'rip') return Math.sin(((o.t * 0.3 + s.i / 3) % 1) * Math.PI);
          if (s.g[0] === 'f') return clamp(Math.sin(((o.t / 8 + [0.45, 0.8, 0.12][+s.g[1]]) % 1) * Math.PI) * 2.6);
          return 1;
        }
      };
    },
    shell(o) {
      const op = o.open == null ? 1 : clamp(o.open), e = op < 1 ? 1 + 2.2 * Math.pow(op - 1, 3) + 1.2 * Math.pow(op - 1, 2) : 1;
      const f = lerp(0.1, 1, e) - 0.05 * (0.5 - 0.5 * Math.cos(o.t * 1.2)) * op;
      return {
        glow: [500, 500, 190 * (0.5 + 0.5 * op), 0.6 + 0.4 * Math.sin(o.t * 1.2)], pearl: [500, 548 + 2 * Math.sin(o.t * 1.2), 17 * smooth((op - 0.45) / 0.4)],
        at(s, x, y) {
          if (s.g === 'wave') return [x + wave(o.t, s.i), y + 2.5 * Math.sin(o.t * 1.4 + x * 0.018)];
          if (s.g === 'base') return [x, y];
          const a = Math.atan2((y - 600) , (x - 500) / 1.18) + Math.PI / 2, r = Math.hypot((x - 500) / 1.18, y - 600), A = a * f - Math.PI / 2, k = r * (0.86 + 0.14 * f);
          return [500 + 1.18 * k * Math.cos(A), 600 + k * Math.sin(A)];
        }
      };
    }
  };

  let ART = null;
  function load(json) {
    ART = json;
    for (const k in ART) {
      const n = {};
      ART[k].strokes.forEach((s) => { s.i = n[s.g] = (n[s.g] == null ? -1 : n[s.g]) + 1; let L = 0; for (let i = 2; i < s.p.length; i += 2) L += Math.hypot(s.p[i] - s.p[i - 2], s.p[i + 1] - s.p[i - 1]); s.len = L; });
      ART[k].order = ART[k].strokes.map((_, i) => i).sort((a, b) => ART[k].strokes[b].len - ART[k].strokes[a].len);
    }
  }

  /* Ett motiv vid en viss tid, i skärmens punkter. box = { cx, cy, w } */
  function pose(name, box, o) {
    const art = ART[name], [vx, vy, vw, vh] = art.view, k = box.w / vw, ox = box.cx - (vx + vw / 2) * k, oy = box.cy - (vy + vh / 2) * k;
    const mv = MOVES[name](o), px = (x, y) => [ox + x * k, oy + y * k];
    const lines = art.order.map((j) => {
      const s = art.strokes[j], pts = new Array(N);
      for (let i = 0; i < N; i++) { const q = mv.at(s, s.p[2 * i], s.p[2 * i + 1], i); pts[i] = px(q[0], q[1]); }
      return { pts, w: s.w / 4.7, a: s.a, b: s.b, o: mv.fade ? mv.fade(s) : 1 };
    });
    return { lines, mv, k, px };
  }

  function ribbon(ctx, l, px, show) {
    const n = Math.max(2, Math.round(N * show)), P = l.pts, L = [], R = [];
    if (show <= 0.02 || l.o <= 0.01) return;
    for (let i = 0; i < n; i++) {
      const a = P[Math.max(0, i - 1)], b = P[Math.min(N - 1, i + 1)], dx = b[0] - a[0], dy = b[1] - a[1], d = Math.hypot(dx, dy) || 1, u = i / (N - 1);
      let h = Math.min(Math.pow(clamp(u / l.a), 0.7), Math.pow(clamp((1 - u) / l.b), 0.7)) * (0.86 + 0.14 * Math.sin(u * Math.PI * 3));
      if (show < 1) h = Math.min(h, Math.pow(clamp((n - 1 - i) / 7), 0.7));
      h = (h * l.w * px) / 2 + 0.14;
      L.push([P[i][0] - (dy / d) * h, P[i][1] + (dx / d) * h]); R.push([P[i][0] + (dy / d) * h, P[i][1] - (dx / d) * h]);
    }
    ctx.globalAlpha = clamp(l.o); ctx.beginPath(); ctx.moveTo(L[0][0], L[0][1]);
    for (let i = 1; i < n; i++) ctx.lineTo(L[i][0], L[i][1]);
    for (let i = n - 1; i >= 0; i--) ctx.lineTo(R[i][0], R[i][1]);
    ctx.closePath(); ctx.fill();
  }

  function mix(A, B, m) {
    const n = Math.max(A.length, B.length), out = [];
    const mid = (l) => l.pts[N >> 1];
    for (let i = 0; i < n; i++) {
      const e = smooth((m * 1.35 - (i / n) * 0.35)), a = A[i], b = B[i];
      if (a && b) {
        const flip = Math.hypot(a.pts[0][0] - b.pts[0][0], a.pts[0][1] - b.pts[0][1]) > Math.hypot(a.pts[0][0] - b.pts[N - 1][0], a.pts[0][1] - b.pts[N - 1][1]);
        const pts = a.pts.map((p, j) => { const q = b.pts[j], r = flip ? a.pts[N - 1 - j] : p, dx = q[0] - r[0], dy = q[1] - r[1], s = Math.sin(e * Math.PI) * Math.sin((j / (N - 1)) * Math.PI) * 0.22 * (i % 2 ? 1 : -1); return [lerp(r[0], q[0], e) - dy * s, lerp(r[1], q[1], e) + dx * s]; });
        out.push({ pts, w: lerp(a.w, b.w, e), a: lerp(a.a, b.a, e), b: lerp(a.b, b.b, e), o: lerp(a.o, b.o, e) });
      } else {
        const l = a || b, g = a ? e : 1 - e, to = mid((a ? B : A)[i % (a ? B : A).length]);
        out.push({ ...l, pts: l.pts.map((p) => [lerp(p[0], to[0], g), lerp(p[1], to[1], g)]), o: l.o * (1 - g) });
      }
    }
    return out;
  }

  function glow(ctx, c, x, y, r, a) {
    if (a <= 0 || r <= 0) return;
    const g = ctx.createRadialGradient(x, y, 0, x, y, r);
    g.addColorStop(0, `rgba(${c},${0.36 * a})`); g.addColorStop(0.45, `rgba(${c},${0.13 * a})`); g.addColorStop(1, `rgba(${c},0)`);
    ctx.globalAlpha = 1; ctx.fillStyle = g; ctx.fillRect(x - r, y - r, 2 * r, 2 * r);
  }
  function star(ctx, x, y, r) { ctx.beginPath(); for (let i = 0; i < 8; i++) { const a = (i * Math.PI) / 4, q = i % 2 ? r * 0.24 : r; ctx.lineTo(x + Math.sin(a) * q, y - Math.cos(a) * q); } ctx.closePath(); ctx.fill(); }

  function extras(ctx, P, look, a) {
    const { mv, k, px } = P; if (a <= 0.01) return;
    ctx.fillStyle = ctx.strokeStyle = look.line;
    if (mv.dots) mv.dots.forEach(([x, y, r, o]) => { const q = px(x, y); ctx.globalAlpha = a * o; ctx.beginPath(); ctx.arc(q[0], q[1], Math.max(0.9, r * k), 0, TAU); ctx.fill(); });
    if (mv.stars) mv.stars.forEach(([x, y, r, o]) => { const q = px(x, y); ctx.globalAlpha = a * o; star(ctx, q[0], q[1], Math.max(2.4, r * k)); });
    if (mv.spark) { const q = px(mv.spark[0], mv.spark[1]); ctx.globalAlpha = a * mv.spark[2]; star(ctx, q[0], q[1], 13 * mv.spark[2]); }
    if (mv.line) { const p = px(mv.line[0], mv.line[2]), q = px(mv.line[1], mv.line[2]); ctx.globalAlpha = a * 0.55; ctx.lineWidth = 1; ctx.setLineDash([1, 5]); ctx.lineCap = 'round'; ctx.beginPath(); ctx.moveTo(p[0], p[1]); ctx.lineTo(q[0], q[1]); ctx.stroke(); ctx.setLineDash([]); }
    if (mv.pearl && mv.pearl[2] > 0.5) { const q = px(mv.pearl[0], mv.pearl[1]); ctx.globalAlpha = a; ctx.beginPath(); ctx.arc(q[0], q[1], mv.pearl[2] * k, 0, TAU); ctx.fillStyle = look.back; ctx.fill(); ctx.lineWidth = 1.3; ctx.stroke(); }
  }

  /* s = { name, box, prev, prevBox, m, show, t, open, touch, alpha, fadeX: [x0, x1] } , look = { line, back, glow: 'r,g,b', px } */
  function draw(ctx, s, look) {
    const B = pose(s.name, s.box, s), al = s.alpha == null ? 1 : s.alpha, m = s.prev ? clamp(s.m) : 1;
    const A = m < 1 ? pose(s.prev, s.prevBox || s.box, { ...s, open: 1, touch: s.prevTouch }) : null;
    const g = (P, a) => { const [x, y, r, o] = P.mv.glow, q = P.px(x, y); glow(ctx, look.glow, q[0], q[1], r * P.k, o * a * al); };
    ctx.save();
    if (A) g(A, 1 - m); g(B, smooth(m) * smooth(s.show == null ? 1 : s.show));
    if (A) extras(ctx, A, look, al * (1 - m * 3));
    ctx.fillStyle = look.line;
    const lines = A ? mix(A.lines, B.lines, m) : B.lines, n = lines.length;
    lines.forEach((l, i) => { l.o *= al; ribbon(ctx, l, look.px || 1.45, s.show == null || s.show >= 1 ? 1 : easeOut(s.show * 1.7 - (i / n) * 0.7)); });
    extras(ctx, B, look, al * clamp(m * 3 - 2) * smooth((s.show == null ? 1 : s.show) * 2 - 1));
    ctx.restore();
  }
  root.NousArt = { load, draw, names: Object.keys(MOVES), ready: () => !!ART };
})(typeof window === 'undefined' ? globalThis : window);
