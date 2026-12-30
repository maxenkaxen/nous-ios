// Ur designunderlaget, ordagrant: stilla fåglar, stegens ikoner och fjädrarna.
export const FAGLAR = {
  korp: 'M1 23C1.8 12.5 6.2 3 14.2 2.2 17.2 1.9 19.7 2.9 21.3 4.7 25.8 4.7 30 7.2 31.2 12.6 28.4 11.2 25.6 11.2 22.9 12.3 22.4 15 21 17.2 18.6 18.8 14 21.8 7.8 22.8 1 23ZM17.4 6a1.35 1.35 0 1 0 0 2.7 1.35 1.35 0 0 0 0-2.7Z',
  duva: 'M5 44C5 31 13 27 14.5 18 15.8 10 21 6 27 6 33 6 37.3 9.8 38 15.2L45 19 38 21.6C37.800 26 40.5 30 41.5 35 42.2 39 42 44 42 44ZM29.5 11.0a2.2 2.2 0 1 0 0 4.4 2.2 2.2 0 0 0 0-4.4Z',
  gok: 'M4 44C5 27 12 7 25 7 31 7 35 9.5 36.5 13.5 41 13.3 45 15.5 47 20 43.5 18.8 40 19.2 36.5 21 36 29 37 36 35 44ZM10 32.5 30 29v2.800L9.200 35.4ZM8.600 39 31 35.2V38L8 42ZM28.5 11.6a2.2 2.2 0 1 0 0 4.4 2.2 2.2 0 0 0 0-4.4Z',
  hackspett: 'M8 44C8 35 12 29 12 22L2 11 15 12C18 8 22 6 27 7 31 7.8 33.5 10.5 34.2 14.5L48 18 34.2 21.5C33.800 29 36 36 34 44ZM26.5 12.3a2.2 2.2 0 1 0 0 4.4 2.2 2.2 0 0 0 0-4.4Z',
  uggla: 'M7 5C12 9 17 10 24 10 31 10 36 9 41 5 43 13 44 21 44 29 44 39 36 44 24 44 12 44 4 39 4 29 4 21 5 13 7 5ZM15.5 15.6a6.4 6.4 0 1 0 0 12.8 6.4 6.4 0 0 0 0-12.8ZM15.5 19.2a2.8 2.8 0 1 0 0 5.6 2.8 2.8 0 0 0 0-5.6ZM32.5 15.6a6.4 6.4 0 1 0 0 12.8 6.4 6.4 0 0 0 0-12.8ZM32.5 19.2a2.8 2.8 0 1 0 0 5.6 2.8 2.8 0 0 0 0-5.6ZM24 25.5 27.5 30 24 36 20.5 30Z',
  skata: 'M3 44C4 25 12 7 25 7 31 7 35 9.8 36.2 14.3L46.500 18.5 36.2 21.5C36 29 40 35 40 44ZM17 44C16.500 36 22 30.5 30.5 30.5 33 34 34.5 39 34.5 44ZM28.5 11.8a2.2 2.2 0 1 0 0 4.4 2.2 2.2 0 0 0 0-4.4Z',
  larka: 'M7 44C7 33 13 28 14 20L10 5 21.5 9.5C24 8 28.5 7.8 31.5 10.3 34 12.3 35 15 35.2 17.5L44 21.5 34.8 24C34.500 30 38.5 36 38 44ZM26.8 14.3a2.2 2.2 0 1 0 0 4.4 2.2 2.2 0 0 0 0-4.4Z',
  stork: 'M10 44C10 34 17 31 17 21 17 12 21 6 27.5 6 32 6 34.8 8.8 35.5 12.5L48 27 32.8 20.5C30 24 31 29 34 34 36 38 36 44 36 44ZM27.5 10.6a2.2 2.2 0 1 0 0 4.4 2.2 2.2 0 0 0 0-4.4Z',
};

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
