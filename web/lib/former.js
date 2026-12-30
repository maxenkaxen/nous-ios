// Ur designunderlaget, ordagrant: stegens ikoner och fjädrarna.
export const IKONER = {
  mejl: [["M3.500 6.5h17v12h-17Z", ""], ["M3.500 6.5 12 13l8.500-6.5", "a-flap"]], // Läser mejl
  webb: [["M12 3.5a8.500 8.5 0 1 0 0 17 8.5 8.5 0 0 0 0-17ZM3.500 12h17", ""], ["M12 3.5c5 4.5 5 12.5 0 17-5-4.5-5-12.5 0-17Z", "a-turn"]], // Söker på webben
  kod: [["M3.500 5h17v14h-17Z", ""], ["m7 9.5 3 2.5-3 2.5", ""], ["M12.500 14.5h4", "a-blink"]], // Kör ett test
  kalender: [["M4 6h16v14H4ZM4 10h16M8.500 3.5V6M15.500 3.5V6", ""], ["m8.800 14.8 2.2 2.2 4.2-4.3", "a-draw l12"]], // Bokar en tid
  penna: [["M4 7h16", "a-draw l18"], ["M4 12h16", "a-draw l18 d2"], ["M4 17h9", "a-draw l12 d3"]], // Skriver
  upp: [["M12 3.5a8.500 8.5 0 1 0 0 17 8.5 8.5 0 0 0 0-17Z", "a-draw l54"], ["M12 16V8.500M8.500 12 12 8.5l3.500 3.5", "a-rise"]], // Skickar
  ljud: [["M4 10v4M20 10v4", "a-eq"], ["M8 6.5v11M16 6.5v11", "a-eq d2"], ["M12 4v16", "a-eq d3"]], // Lyssnar
  klocka: [["M12 3.5a8.500 8.5 0 1 0 0 17 8.5 8.5 0 0 0 0-17Z", ""], ["M12 12h3.500", ""], ["M12 12V7", "a-hand"]], // Väntar
  nyckel: [["M7.500 8.5a3.500 3.5 0 1 0 0 7 3.5 3.5 0 0 0 0-7ZM11 12h9.500M17 12v3M20.300 12v2.500", "a-key"]], // Loggar in
  lamna: [["M5.500 9.5a2.500 2.5 0 1 0 0 5 2.5 2.5 0 0 0 0-5ZM18.500 9.5a2.500 2.5 0 1 0 0 5 2.5 2.5 0 0 0 0-5Z", ""], ["M8.800 12h.4", "a-pass"]], // Lämnar över
  kort: [["M3 6h18v12H3ZM3 10h18", ""], ["M6.500 14.5h5", "a-draw l8"]], // Betalar
  klar: [["M12 3.5a8.500 8.5 0 1 0 0 17 8.5 8.5 0 0 0 0-17Z", "a-draw l54"], ["m8.300 12.3 2.6 2.6 5-5.3", "a-draw l12 d2"]], // Klar
};
export const ikon = (namn, storlek = 20, rorlig = true) => `<svg class="ikon${rorlig ? '' : ' still'}" aria-hidden="true" width="${storlek}" height="${storlek}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">${IKONER[namn].map(([d, k]) => `<path class="${k}" d="${d}"/>`).join('')}</svg>`;

// W = 390, H = 500. d = strålarna, r = skaftet.
export function fjader(W, H) {
  let d = '', r = '';
  const N = 92;
  for (let i = 0; i <= N; i++) {
    const t = i / N, y = H * (0.93 - 0.79 * t), x = W / 2 - 18 + 34 * Math.sin(t * 2.1);
    const env = Math.pow(Math.max(0, Math.min(1, (t - 0.12) / 0.3)), 0.5) * Math.pow(1 - Math.pow(t, 3.2), 0.8);
    const L = 118 * env * (i > 38 && i < 42 ? 0.6 : i > 66 && i < 69 ? 0.7 : 1), Q = 70 * env * (i > 52 && i < 56 ? 0.62 : 1);
    if (t > 0.13) d += `M${x.toFixed(1)} ${y.toFixed(1)}q${(-L * 0.5).toFixed(1)} ${(-L * 0.16).toFixed(1)} ${(-L * 0.72).toFixed(1)} ${(-L * 0.8).toFixed(1)}M${x.toFixed(1)} ${y.toFixed(1)}q${(Q * 0.55).toFixed(1)} ${(-Q * 0.3).toFixed(1)} ${(Q * 0.74).toFixed(1)} ${(-Q * 1.15).toFixed(1)}`;
    r += (i ? 'L' : 'M') + x.toFixed(1) + ' ' + y.toFixed(1);
  }
  return { d, r };
}

export const ROSTER = [{ name: 'Saga', speed: 5.2, k: 0.42 }, { name: 'Brage', speed: 2.8, k: 0.2 }, { name: 'Embla', speed: 4, k: 0.3 }];
// clock = sekunder som rösten har låtit; stå still när den är pausad. Byt gärna "breath" mot ljudets verkliga styrka, 0 till 1.
export function rostfjader(clock, rost, breath = 0.72 + 0.28 * Math.sin(clock * 1.7) * Math.sin(clock * 0.6 + 1)) {
  const v = ROSTER[rost], c = clock * v.speed, N = 62;
  let d = '';
  for (let i = 0; i <= N; i++) {
    const t = i / N, y = 396 - 338 * t;
    const env = Math.pow(Math.min(1, t / 0.28 + 0.12), 0.7) * Math.pow(1 - Math.pow(t, 2.8), 0.75);
    const l = 0.5 + 0.5 * breath * Math.abs(Math.sin(i * v.k - c) + 0.6 * Math.sin(i * v.k * 2.3 + c * 0.7)) / 1.2;
    const r = 0.5 + 0.5 * breath * Math.abs(Math.sin(i * v.k * 0.9 - c * 1.1 + 1) + 0.6 * Math.sin(i * v.k * 1.9 + c * 0.5)) / 1.2;
    const L = 158 * env * l, R = 158 * env * r;
    d += `M195 ${y.toFixed(1)}q${(-L * 0.55).toFixed(1)} ${(-L * 0.06).toFixed(1)} ${(-L).toFixed(1)} ${(-L * 0.42).toFixed(1)}M195 ${y.toFixed(1)}q${(R * 0.55).toFixed(1)} ${(-R * 0.06).toFixed(1)} ${R.toFixed(1)} ${(-R * 0.42).toFixed(1)}`;
  }
  return d;
}
