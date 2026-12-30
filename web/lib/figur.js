// Huginflocken som enkla former: en färg, två ögon och en näbb. Formen är platt men räknas ut i 3D,
// så ögon, näbb, tofs och stjärt vandrar runt kroppen när fågeln vrider sig.
const { sin, cos, abs, max, min, sqrt, hypot, PI, sign } = Math, G = PI / 180
const smin = (a, b, k) => { const h = max(k - abs(a - b), 0) / k; return min(a, b) - h * h * k / 4 }
// 2D-avstånd. En kon med runda ändar ser likadan ut från alla håll, så skuggbilden av den i 3D är samma form i 2D.
const kon = (px, py, ax, ay, bx, by, r1, r2) => { const dx = bx - ax, dy = by - ay, l = hypot(dx, dy); if (l <= abs(r1 - r2) + 1e-4) return min(hypot(px - ax, py - ay) - r1, hypot(px - bx, py - by) - r2)
  const x = px - ax, y = py - ay, u = (x * dx + y * dy) / l, v = abs(x * dy - y * dx) / l, b = (r1 - r2) / l, a = sqrt(1 - b * b), k = -b * v + a * u; return k < 0 ? hypot(u, v) - r1 : k > a * l ? hypot(u - l, v) - r2 : a * v + b * u - r1 }
const lada = (x, y, w, h, r) => { const a = abs(x) - w + r, b = abs(y) - h + r; return min(max(a, b), 0) + hypot(max(a, 0), max(b, 0)) - r }
const agg = (x, y, w, h) => { const a = hypot(x / w, y / h), b = hypot(x / (w * w), y / (h * h)); return b < 1e-6 ? -min(w, h) : a * (a - 1) / b }
// y räknas uppåt från linan. kropp(x, y) är formen, oga = [höjd, bredd, höjd och djup på ytan där ansiktet sitter]
// trekant med runda hörn: höljet runt tre cirklar
const tri = (x, y, b, r, h, s) => { const d = min(kon(x, y, -b, r, b, r, r, r), kon(x, y, -b, r, 0, h, r, s), kon(x, y, b, r, 0, h, r, s)); return y > r && y < h && abs(x) < b * (h - y) / (h - r) ? min(d, -s * .9) : d }
// Varje fågel är en enkel form, en näbb och en enda egenhet.
const F = {
  // boll med tung, krökt näbb
  korp: { kropp: (x, y) => agg(x, y - 17, 17.5, 17), yta: [20, 17.5, 17, 17.5], oga: [5, 17.5, 2.7, 6], nabb: [[3.3, 16.2, 13, 2.1, 4.4], [8.2, 31, .8]] },
  // droppe med liten näbb
  duva: { kropp: (x, y) => smin(agg(x, y - 13.5, 17.5, 13.5), hypot(x, y - 26.5) - 9.5, 17), yta: [21, 14, 17, 14], oga: [3, 17, 2.4, 5.2], nabb: [[2.4, 16, 12.5, 1.6, 2.8], [10.8, 27, .7]] },
  // trekant med tofs och lång näbb
  hackspett: { kropp: (x, y) => tri(x, y, 11.5, 6, 29, 5.6), yta: [18, 10.8, 18, 10.8], oga: [1.2, 24, 2.15, 4.8], nabb: [[2, 11.8, 10, 1.3, 3], [9, 34.5, .55]], delar: [[[0, 29.5, 0, 5.4, 4], [0, 39, -14, .9]]] },
  // piller med två ränder
  gok: { kropp: (x, y) => lada(x, y - 18.5, 13.5, 18.5, 13.5), yta: [25, 13.5, 14, 13.5], oga: [3, 18, 2.4, 5.3], nabb: [[2.4, 20, 10, 1.6, 3], [14, 24.5, .7]], band: [[13.6, 1.5], [8, 1.5]], bredd: 13.5 },
  // fyrkant med öron och runda ögon
  uggla: { kropp: (x, y) => lada(x, y - 16, 18, 16, 10), yta: [18, 19, 16, 17], oga: [1, 21, 4.9, 5.2], nabb: [[1.5, 14.6, 15.5, 1.2, 4], [7.6, 22.5, .7]], delar: [[[-11.5, 26, 0, 5, 5], [-15.6, 38, 0, 1.2]], [[11.5, 26, 0, 5, 5], [15.6, 38, 0, 1.2]]] },
  // boll med lång stjärt
  skata: { kropp: (x, y) => hypot(x, y - 15) - 15, yta: [17.5, 15, 15, 15], oga: [4.5, 18, 2.4, 5.4], nabb: [[2.4, 13.8, 11, 1.7, 3], [8.4, 27, .7]], delar: [[[0, 13, -8, 4.6, 5], [0, 36, -25, 1.9]]] },
  // moln
  larka: { kropp: (x, y) => agg(x, y - 13, 15.5, 13), yta: [14.5, 15.2, 13, 15], oga: [3, 17, 2.3, 5], nabb: [[2.2, 10, 11, 1.5, 2.6], [5.2, 26, .7]], delar: [[[0, 24.5, 6, 5.6, 1.2], [0, 25, 6, 5.6]], [[0, 27, -4, 6.4, 1.2], [0, 27.4, -4, 6.4]], [[0, 20.5, -12.5, 5.6, 1.2], [0, 20.9, -12.5, 5.6]]] },
  // hög hals och lång näbb
  stork: { kropp: (x, y) => smin(lada(x, y - 28, 8.6, 13.5, 8.6), agg(x, y - 9, 14.5, 9), 9), yta: [32, 8.8, 11, 9], oga: [2, 22, 1.95, 4.4], nabb: [[1.5, 27, 6, 1.4, 3], [20.5, 32.5, .6]] },
}
// kontur med marscherande rutor, sammanfogad till hela slingor
const X0 = -36, Y0 = -6, B = 6, TATT = 96, GLEST = 60, K = (TATT + 1) ** 2, v = new Float32Array(K), hp = new Int32Array(K * 2), PX = new Float32Array(K * 2), PY = new Float32Array(K * 2)
const kontur = (f, N) => {
  const D = 72 / N, M = N + 1
  hp.fill(-1); const start = []
  // punkt på vågrät kant = 2·index, på lodrät = 2·index + 1
  const h = (q) => { const a = v[q], b = v[q + 1], i = q % M, j = (q / M) | 0; PX[2 * q] = X0 + (i + a / (a - b)) * D; PY[2 * q] = Y0 + j * D; return 2 * q }
  const w = (q) => { const a = v[q], b = v[q + M], i = q % M, j = (q / M) | 0; PX[2 * q + 1] = X0 + i * D; PY[2 * q + 1] = Y0 + (j + a / (a - b)) * D; return 2 * q + 1 }
  const P = (p, q) => { hp[p] = q; start.push(p) }
  for (let J = 0; J < N; J += B) for (let I = 0; I < N; I += B) {
    if (abs(f(X0 + (I + B / 2) * D, Y0 + (J + B / 2) * D)) > B * D * 1.15) continue
    for (let j = J; j <= J + B; j++) for (let i = I; i <= I + B; i++) v[j * M + i] = f(X0 + i * D, Y0 + j * D)
    for (let j = J; j < J + B; j++) for (let i = I; i < I + B; i++) { const q = j * M + i, m = (v[q] < 0) | (v[q + 1] < 0) << 1 | (v[q + M + 1] < 0) << 2 | (v[q + M] < 0) << 3
      switch (m) { case 1: P(h(q), w(q)); break; case 2: P(w(q + 1), h(q)); break; case 3: P(w(q + 1), w(q)); break; case 4: P(h(q + M), w(q + 1)); break; case 5: P(h(q), w(q)); P(h(q + M), w(q + 1)); break; case 6: P(h(q + M), h(q)); break; case 7: P(h(q + M), w(q)); break
        case 8: P(w(q), h(q + M)); break; case 9: P(h(q), h(q + M)); break; case 10: P(w(q + 1), h(q)); P(w(q), h(q + M)); break; case 11: P(w(q + 1), h(q + M)); break; case 12: P(w(q), w(q + 1)); break; case 13: P(h(q), w(q + 1)); break; case 14: P(w(q), h(q)) } } }
  const ut = []; for (const s0 of start) { if (hp[s0] < 0) continue; const s = []; let k = s0; while (k >= 0 && hp[k] >= 0) { const n = hp[k]; hp[k] = -1; s.push([PX[k], PY[k]]); k = n } if (s.length > 5) ut.push(s) }
  return ut
}
const T = (n) => n.toFixed(2)
// mjuk linje genom mittpunkterna, så att inga hörn syns ens i stort format
const bana = (s) => { const n = s.length, m = (i) => { const a = s[i % n], b = s[(i + 1) % n]; return [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2] }; const [x, y] = m(n - 1); let d = 'M' + T(x) + ' ' + T(-y); for (let i = 0; i < n; i++) { const e = m(i); d += 'Q' + T(s[i][0]) + ' ' + T(-s[i][1]) + ' ' + T(e[0]) + ' ' + T(-e[1]) } return d + 'Z' }
const holje = (kulor) => { const p = []; for (const [x, y, , r] of kulor) for (let i = 0; i < 24; i++) p.push([x + r * cos(i * PI / 12), y + r * sin(i * PI / 12)]); p.sort((a, b) => a[0] - b[0] || a[1] - b[1])
  const halva = (l) => { const h = []; for (const q of l) { while (h.length > 1) { const a = h[h.length - 2], b = h[h.length - 1]; if ((b[0] - a[0]) * (q[1] - a[1]) - (b[1] - a[1]) * (q[0] - a[0]) > 0) break; h.pop() } h.push(q) } h.pop(); return h }
  return 'M' + [...halva(p), ...halva(p.reverse())].map((q) => T(q[0]) + ' ' + T(-q[1])).join('L') + 'Z' }
/** o: vrid och luta i grader, blund 0..1, glad 0/1, ly blick upp och ner i grader, stor ögonstorlek, liten för ett glesare rutnät. Ger banor med y nedåt och linan på noll. */
export const figur = (fagel, o = {}) => {
  const f = F[fagel] ?? F.korp, a = (o.vrid ?? 0) * G, b = (o.luta ?? 0) * G, ca = cos(a), sa = sin(a), cb = cos(b), sb = sin(b), [ym, rx, ry, rz] = f.yta
  // vrid runt kroppens mitt; luta runt ansiktets höjd
  const vr = (x, y, z) => { const X = x * ca + z * sa, Z = z * ca - x * sa, Y = y - ym; return [X, ym + Y * cb + Z * sb, Z * cb - Y * sb] }
  const kedja = (k) => k.map(([x, y, z, r, s]) => [...vr(x, y, z), r, s]), delar = (f.delar || []).map(kedja), [nw, ny, nz, nr, nh] = f.nabb[0], [ty, tz, tr] = f.nabb[1], A = vr(-nw, ny, nz), Bn = vr(nw, ny, nz), Cn = vr(0, ny - nh, nz), Tn = vr(0, ty, tz)
  const sdK = (k, x, y, s) => { let d = 1e9; for (let i = 1; i < k.length; i++) { const p = k[i - 1], q = k[i], e = kon(x, y, p[0], p[1], q[0], q[1], p[3], q[3]); d = i === 1 ? e : smin(d, e, s) } return d }
  const kant = kontur((x, y) => { let d = f.kropp(x, y); for (const k of delar) d = smin(d, sdK(k, x, y, 3), k[0][4]); return d }, o.liten ? GLEST : TATT), kropp = kant.map(bana).join('')
  // näbben är höljet runt fyra kulor: tre vid roten och en i spetsen. Framifrån en trekant, från sidan en spets.
  const nd = holje([[...A, nr], [...Bn, nr], [...Cn, nr * .8], [...Tn, tr]])
  // punkt på ansiktets yta: lon/lat i radianer
  const ae = a - 24 * G * sin(a), ce = cos(ae), se = sin(ae), ve = (x, y, z) => { const X = x * ce + z * se, Z = z * ce - x * se, Y = y - ym; return [X, ym + Y * cb + Z * sb, Z * cb - Y * sb] }
  const yta = (lon, lat) => ve(rx * sin(lon) * cos(lat), ym + ry * sin(lat), rz * cos(lon) * cos(lat))
  const form = (pts) => { let syns = 0; const s = pts.map(([lon, lat]) => { const p = yta(lon, lat); if (p[2] > 0) { syns++; return [p[0], p[1]] } const x = p[0], y = p[1] - ym, k = 1 / max(1e-3, hypot(x / rx, y / ry)); return [x * k, ym + y * k] }); return syns ? s : null }
  const [oy, gap, w, h] = f.oga, ut = [], st = o.stor ?? 1
  for (const s of [-1, 1]) { const lon0 = s * gap * G, lat0 = oy / ry + (o.ly ?? 0) * G, W = w * st, H = max(h * st * (1 - (o.blund ?? 0)), 1.15), p = [], djup = min(1, max(0, yta(lon0, lat0)[2] / rz * 4)); if (djup < .1) continue
    if (o.glad) { const R = min(max(w * 1.25, 2.7), 4.4), t = .95; for (let i = 0; i <= 14; i++) { const q = PI * i / 14; p.push([cos(q) * (R + t), sin(q) * (R + t) - R * .5]) } for (let i = 14; i >= 0; i--) { const q = PI * i / 14; p.push([cos(q) * (R - t), sin(q) * (R - t) - R * .5]) } }
    else { const r = min(W, H), n = 9; for (const [cx, cy, q0] of [[W - r, H - r, 0], [r - W, H - r, PI / 2], [r - W, r - H, PI], [W - r, r - H, PI * 1.5]]) for (let i = 0; i <= n; i++) { const q = q0 + i / n * PI / 2; p.push([cx + r * cos(q), cy + r * sin(q)]) } }
    const m = form(p.map(([x, y]) => [lon0 + x * djup / rx, lat0 + y / ry])); if (m) ut.push(bana(m)) }
  const marken = []
  for (const [y, t] of f.band || []) { const n = 18, la = -150 * G, lb = -38 * G
    for (const sida of [1, -1]) { const mitt = (la + lb) / 2 * sida + a, hel = -2 * PI * Math.round(mitt / (2 * PI)); let syns = 0
      const punkt = (i, h) => { const lon = la + (lb - la) * i / n, L = lon * sida + a + hel, l = max(-PI / 2, min(PI / 2, L)); if (l === L) syns++; return [f.bredd * 1.01 * sin(l), y + h + (lon - la) * 1.7 - cos(l) * 2.2 * sb] }
      const s = []; for (let i = 0; i <= n; i++) s.push(punkt(i, t)); for (let i = n; i >= 0; i--) s.push(punkt(i, -t)); const tj = max(0, min(1, (syns / (2 * n + 2) - .3) * 4)); if (tj > .35) { const m = s.length - 1; for (let i = 0; i <= n; i++) { const p = s[i], q = s[m - i], c = (p[1] + q[1]) / 2; p[1] = c + (p[1] - c) * tj; q[1] = c + (q[1] - c) * tj } marken.push(bana(s)) } } }
  return { kropp, kant, nabb: nd, ogon: ut, marken, fram: (A[2] + Bn[2]) / 2 > -1 }
}
export const FIGURER = Object.keys(F)
