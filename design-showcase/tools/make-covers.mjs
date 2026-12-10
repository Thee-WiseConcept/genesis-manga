// Generates placeholder SVG cover art for the Genesis UI showcase.
// Run: node tools/make-covers.mjs   (from the design-showcase folder)
// These are stand-ins for covers that will come from real sources in the app.
import { writeFileSync, mkdirSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const out = join(here, "..", "assets", "covers");
mkdirSync(out, { recursive: true });

// Small seeded RNG so output is stable between runs.
function rng(seed) {
  let s = seed >>> 0;
  return () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296);
}

// Screentone: the halftone dot pattern used in printed manga.
const tone = (id, color, size = 6, r = 1.4, opacity = 0.35) => `
  <pattern id="${id}" width="${size}" height="${size}" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">
    <circle cx="${size / 2}" cy="${size / 2}" r="${r}" fill="${color}" fill-opacity="${opacity}"/>
  </pattern>`;

const wrap = (defs, body) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 600" width="400" height="600">
<defs>${defs}</defs>
${body}
</svg>
`;

const covers = {
  "spring-letter": () => {
    const r = rng(4);
    let petals = "";
    for (let i = 0; i < 46; i++) {
      const x = 40 + r() * 340, y = 40 + r() * 420, s = 4 + r() * 7;
      petals += `<ellipse cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" rx="${s.toFixed(1)}" ry="${(s * 0.6).toFixed(1)}" transform="rotate(${(r() * 180).toFixed(0)} ${x.toFixed(1)} ${y.toFixed(1)})" fill="#f7a8bd" fill-opacity="${(0.55 + r() * 0.45).toFixed(2)}"/>`;
    }
    return wrap(
      `<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fde9ee"/><stop offset="1" stop-color="#f4b9c8"/></linearGradient>${tone("t", "#c2547a", 7, 1.6, 0.28)}`,
      `<rect width="400" height="600" fill="url(#g)"/>
       <circle cx="250" cy="230" r="150" fill="#fff6f2"/>
       <path d="M-10 120 C 90 140 170 190 230 260 S 330 380 420 400" stroke="#5b3a3f" stroke-width="10" fill="none" stroke-linecap="round"/>
       <path d="M120 165 C 140 120 170 100 210 95" stroke="#5b3a3f" stroke-width="5" fill="none" stroke-linecap="round"/>
       <path d="M280 330 C 300 300 330 290 360 292" stroke="#5b3a3f" stroke-width="5" fill="none" stroke-linecap="round"/>
       ${petals}
       <rect y="430" width="400" height="170" fill="url(#t)"/>
       <path d="M150 600 L 170 470 Q 200 440 230 470 L 250 600 Z" fill="#2f2a44"/>
       <circle cx="200" cy="452" r="26" fill="#2f2a44"/>`
    );
  },
  "hollow-garden": () => {
    let arches = "";
    for (let i = 0; i < 5; i++) {
      const x = -40 + i * 110;
      arches += `<path d="M${x} 600 L ${x} 260 Q ${x + 55} 150 ${x + 110} 260 L ${x + 110} 600" stroke="#9fd38a" stroke-opacity=".35" stroke-width="3" fill="none"/>`;
    }
    const r = rng(9);
    let vines = "";
    for (let i = 0; i < 14; i++) {
      const x = r() * 400;
      vines += `<path d="M${x.toFixed(0)} 0 q ${(r() * 40 - 20).toFixed(0)} 80 0 ${(120 + r() * 160).toFixed(0)}" stroke="#4f7a3a" stroke-width="${(2 + r() * 4).toFixed(1)}" fill="none" opacity=".8"/>`;
    }
    return wrap(
      `<radialGradient id="g" cx=".5" cy=".55" r=".7"><stop offset="0" stop-color="#3c5a2a"/><stop offset="1" stop-color="#0b120a"/></radialGradient>${tone("t", "#c9f0a8", 6, 1.2, 0.18)}`,
      `<rect width="400" height="600" fill="url(#g)"/>
       ${arches}
       <rect width="400" height="600" fill="url(#t)"/>
       ${vines}
       <ellipse cx="200" cy="300" rx="22" ry="27" fill="#e9efe3"/>
       <path d="M170 600 L 182 340 Q 200 320 218 340 L 230 600 Z" fill="#e9efe3"/>
       <ellipse cx="200" cy="560" rx="160" ry="30" fill="#0b120a" opacity=".7"/>`
    );
  },
  skyforge: () => {
    const r = rng(21);
    let clouds = "";
    for (let i = 0; i < 9; i++) {
      const x = r() * 400, y = 330 + r() * 230, w = 60 + r() * 120;
      clouds += `<ellipse cx="${x.toFixed(0)}" cy="${y.toFixed(0)}" rx="${w.toFixed(0)}" ry="${(w * 0.28).toFixed(0)}" fill="#ffd9a8" opacity=".55"/>`;
    }
    return wrap(
      `<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ff9f43"/><stop offset=".6" stop-color="#e2582b"/><stop offset="1" stop-color="#7a2a1c"/></linearGradient>${tone("t", "#5a1e10", 7, 1.8, 0.3)}`,
      `<rect width="400" height="600" fill="url(#g)"/>
       <circle cx="300" cy="150" r="70" fill="#ffe1a6" opacity=".85"/>
       <rect width="400" height="260" fill="url(#t)" opacity=".7"/>
       <g fill="#3a1a12">
         <ellipse cx="190" cy="220" rx="150" ry="52"/>
         <path d="M330 220 L 380 180 L 380 260 Z"/>
         <rect x="150" y="268" width="80" height="34" rx="6"/>
         <path d="M120 255 L 160 272 M 260 255 L 220 272" stroke="#3a1a12" stroke-width="4"/>
         <rect x="60" y="214" width="260" height="6" fill="#ffb35c" opacity=".7"/>
       </g>
       ${clouds}
       <path d="M0 600 L 0 520 L 60 480 L 120 530 L 190 470 L 260 540 L 330 490 L 400 530 L 400 600 Z" fill="#2a120c"/>`
    );
  },
  "moonlit-cafe": () => {
    const r = rng(33);
    let stars = "";
    for (let i = 0; i < 40; i++) stars += `<circle cx="${(r() * 400).toFixed(0)}" cy="${(r() * 260).toFixed(0)}" r="${(0.6 + r() * 1.4).toFixed(1)}" fill="#fff" opacity="${(0.4 + r() * 0.6).toFixed(2)}"/>`;
    return wrap(
      `<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0f1a3d"/><stop offset="1" stop-color="#1f2f63"/></linearGradient>${tone("t", "#ffcf7a", 6, 1.3, 0.25)}`,
      `<rect width="400" height="600" fill="url(#g)"/>
       ${stars}
       <circle cx="110" cy="120" r="56" fill="#f6edd0"/>
       <circle cx="132" cy="108" r="50" fill="#16224a"/>
       <path d="M40 600 L 40 300 L 200 230 L 360 300 L 360 600 Z" fill="#0b1230"/>
       <rect x="80" y="340" width="240" height="150" rx="10" fill="#ffb84d"/>
       <rect x="80" y="340" width="240" height="150" rx="10" fill="url(#t)"/>
       <path d="M80 340 h240 v24 h-240 z" fill="#c4572b"/>
       <path d="M80 364 l 30 18 l 30 -18 l 30 18 l 30 -18 l 30 18 l 30 -18 l 30 18 l 30 -18" stroke="#c4572b" stroke-width="6" fill="none"/>
       <circle cx="200" cy="440" r="22" fill="#3b2418"/>
       <path d="M182 428 l 4 -22 l 10 16 Z M218 428 l -4 -22 l -10 16 Z" fill="#3b2418"/>
       <path d="M160 600 Q 200 450 240 600 Z" fill="#3b2418"/>
       <rect x="70" y="520" width="260" height="12" rx="6" fill="#6a3a22"/>`
    );
  },
  "iron-verdict": () => {
    const r = rng(47);
    let rain = "";
    for (let i = 0; i < 90; i++) {
      const x = r() * 460 - 30, y = r() * 600, l = 20 + r() * 40;
      rain += `<line x1="${x.toFixed(0)}" y1="${y.toFixed(0)}" x2="${(x - l * 0.3).toFixed(0)}" y2="${(y + l).toFixed(0)}" stroke="#d9d9d9" stroke-opacity="${(0.15 + r() * 0.3).toFixed(2)}" stroke-width="1.5"/>`;
    }
    return wrap(
      `<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#5c5c5c"/><stop offset="1" stop-color="#151515"/></linearGradient>${tone("t", "#000", 5, 1.3, 0.5)}`,
      `<rect width="400" height="600" fill="url(#g)"/>
       <rect width="400" height="600" fill="url(#t)" opacity=".6"/>
       <rect x="300" y="60" width="10" height="540" fill="#0c0c0c"/>
       <path d="M270 70 h 70 l -10 22 h -50 z" fill="#0c0c0c"/>
       <path d="M250 92 L 360 92 L 420 400 L 190 400 Z" fill="#f2c230" opacity=".16"/>
       <circle cx="305" cy="96" r="9" fill="#f2c230"/>
       <path d="M120 600 L 140 330 Q 165 300 200 300 Q 235 300 255 330 L 280 600 Z" fill="#0e0e0e"/>
       <path d="M150 300 Q 200 230 250 300 Z" fill="#0e0e0e"/>
       <ellipse cx="200" cy="296" rx="70" ry="12" fill="#0e0e0e"/>
       <rect x="140" y="420" width="120" height="10" fill="#f2c230"/>
       ${rain}`
    );
  },
  "starfall-academy": () => {
    const r = rng(58);
    let stars = "";
    for (let i = 0; i < 90; i++) stars += `<circle cx="${(r() * 400).toFixed(0)}" cy="${(r() * 420).toFixed(0)}" r="${(0.5 + r() * 1.6).toFixed(1)}" fill="#fff" opacity="${(0.3 + r() * 0.7).toFixed(2)}"/>`;
    let falls = "";
    for (let i = 0; i < 5; i++) {
      const x = 60 + r() * 300, y = 40 + r() * 200;
      falls += `<line x1="${x.toFixed(0)}" y1="${y.toFixed(0)}" x2="${(x - 70).toFixed(0)}" y2="${(y + 50).toFixed(0)}" stroke="url(#f)" stroke-width="2.5" stroke-linecap="round"/><circle cx="${x.toFixed(0)}" cy="${y.toFixed(0)}" r="3" fill="#fff4c4"/>`;
    }
    return wrap(
      `<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#140b33"/><stop offset=".7" stop-color="#4b2a85"/><stop offset="1" stop-color="#a45fb5"/></linearGradient>
       <linearGradient id="f" x1="1" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff4c4"/><stop offset="1" stop-color="#fff4c4" stop-opacity="0"/></linearGradient>${tone("t", "#1a0c3a", 6, 1.5, 0.4)}`,
      `<rect width="400" height="600" fill="url(#g)"/>
       ${stars}${falls}
       <g fill="#120a2a">
         <rect x="40" y="380" width="320" height="220"/>
         <rect x="70" y="300" width="50" height="120"/><path d="M62 300 L 95 230 L 128 300 Z"/>
         <rect x="175" y="250" width="50" height="160"/><path d="M167 250 L 200 160 L 233 250 Z"/>
         <rect x="280" y="320" width="50" height="100"/><path d="M272 320 L 305 260 L 338 320 Z"/>
       </g>
       <g fill="#ffd27a"><rect x="190" y="290" width="20" height="28" rx="10"/><rect x="85" y="340" width="16" height="22" rx="8"/><rect x="297" y="350" width="16" height="22" rx="8"/></g>
       <rect y="470" width="400" height="130" fill="url(#t)"/>`
    );
  },
  "wild-pitch": () => {
    let lines = "";
    const r = rng(71);
    for (let i = 0; i < 64; i++) {
      const a = (i / 64) * Math.PI * 2 + r() * 0.05;
      const r1 = 70 + r() * 30, r2 = 420;
      const x1 = 230 + Math.cos(a) * r1, y1 = 250 + Math.sin(a) * r1;
      const x2 = 230 + Math.cos(a) * r2, y2 = 250 + Math.sin(a) * r2;
      lines += `<line x1="${x1.toFixed(0)}" y1="${y1.toFixed(0)}" x2="${x2.toFixed(0)}" y2="${y2.toFixed(0)}" stroke="#0d1b2e" stroke-width="${(1 + r() * 3).toFixed(1)}" opacity=".8"/>`;
    }
    return wrap(
      `<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7cc4ff"/><stop offset="1" stop-color="#eef7ff"/></linearGradient>${tone("t", "#1d5fa8", 6, 1.5, 0.35)}`,
      `<rect width="400" height="600" fill="url(#g)"/>
       <rect width="400" height="600" fill="url(#t)" opacity=".5"/>
       ${lines}
       <circle cx="230" cy="250" r="62" fill="#fff" stroke="#0d1b2e" stroke-width="5"/>
       <path d="M188 210 Q 215 250 188 292" stroke="#d6333a" stroke-width="5" fill="none" stroke-dasharray="7 6"/>
       <path d="M272 210 Q 245 250 272 292" stroke="#d6333a" stroke-width="5" fill="none" stroke-dasharray="7 6"/>
       <path d="M0 600 L 0 470 Q 90 420 160 470 L 210 600 Z" fill="#0d1b2e"/>
       <path d="M60 470 L 120 360 L 150 372 L 110 470 Z" fill="#0d1b2e"/>`
    );
  },
};

for (const [name, make] of Object.entries(covers)) {
  writeFileSync(join(out, `${name}.svg`), make());
  console.log("wrote", name + ".svg");
}
