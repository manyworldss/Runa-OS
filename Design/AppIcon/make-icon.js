// Runa's icon: the moon rising behind two ribbons that follow the day's arc, on a dusk
// in Runa's own colours: an Iris dusk by default, Slate's night for the dark icon. The outer ribbon is your waking day and the horizon
// the moon rises from; the inner one is what's booked. Owner's pick (Dec 18), drawn in
// the style of the original icon (soft depth, glassy ribbons, a pearl moon) but not its colours.
//
// Writes every picture the app uses from one drawing, so they can't drift apart:
//   - the iOS icon: default, dark and tinted, 1024 px, square and opaque (iOS rounds it);
//   - the Mac icon, 16 to 1024 px, on the Mac's rounded square with its shadow;
//   - LaunchMark: the icon as a rounded tile at 180 pt (2x and 3x), for the launch
//     screen and the welcome screen, by day and at night;
//   - flat layers (background, moon, ribbons) as SVG, for Icon Composer;
//   - preview-sizes.png, every version side by side.
//
//     npm install playwright        (once; it brings its own Chromium)
//     node Design/AppIcon/make-icon.js        (from the repo root)
const path = require('path');
const fs = require('fs');
const { execFileSync } = require('child_process');
const { chromium } = require('playwright');

const HERE = __dirname;
const ROOT = path.resolve(HERE, '../..');
const ICON_SETS = [path.join(ROOT, 'Runa/Runa/Assets.xcassets/AppIcon.appiconset'), path.join(HERE, 'AppIcon.appiconset')];
const LAUNCH_SET = path.join(ROOT, 'Runa/Runa/Assets.xcassets/LaunchMark.imageset');
const LAYERS = path.join(HERE, 'layers');

// MARK: The drawing (a 1024 square)

const rad = d => d * Math.PI / 180;
const f = n => n.toFixed(1);

/// A ribbon along a circle (centre cx, cy; radius r) from angle a0 to a1 in degrees
/// (0 = right, 90 = up), tapering to fine tips at both ends, thickest at `peak` (0 to 1).
function ribbon(cx, cy, r, a0, a1, max, peak = 0.5, tip = 2, power = 0.8, steps = 180) {
  const out = [], inn = [];
  for (let i = 0; i <= steps; i++) {
    const s = i / steps, a = rad(a0 + (a1 - a0) * s);
    const u = s < peak ? s / peak : (1 - s) / (1 - peak);
    const w = tip + (max - tip) * Math.pow(Math.sin(Math.PI / 2 * u), power);
    out.push([cx + (r + w / 2) * Math.cos(a), cy - (r + w / 2) * Math.sin(a)]);
    inn.push([cx + (r - w / 2) * Math.cos(a), cy - (r - w / 2) * Math.sin(a)]);
  }
  return 'M ' + out.concat(inn.reverse()).map(([x, y]) => `${f(x)} ${f(y)}`).join(' L ') + ' Z';
}

// Both ribbons share one centre, so they read as the same arc. The moon sits on that
// centre line; everything of it inside the outer ribbon's top edge plus one even gap is
// hidden, so it rises from behind the ribbon.
const ARC = { cx: 512, cy: 1000, r: 488, max: 96, gap: 22 };
const OUTER = ribbon(ARC.cx, ARC.cy, ARC.r, 160, 20, ARC.max, 0.5);
const INNER = ribbon(ARC.cx, ARC.cy, ARC.r - 138, 147, 33, 82, 0.5);
const MOON = { cx: 512, cy: 448, r: 212 };
const HORIZON = ARC.r + ARC.max / 2 + ARC.gap;

// Only Runa's own colours (Shared/Palette.swift): Slate's page, card and text shades,
// Iris (the default accent: #6A55A8 by day, #B7A6EC at night) and Plum (#8A4A8C) for
// the warm end of the dusk. In-between stops are mixes of those, nothing new.
const VARIANTS = {
  // Default: an Iris dusk (Slate night into Iris, warming toward Plum at the foot), lilac
  // ribbons, a white moon.
  light: {
    sky: [['0', '#241E3D'], ['0.5', '#4A3C82'], ['0.82', '#6A55A8'], ['1', '#7D4E97']],
    sheen: 0.08,
    moon: [['0', '#FFFFFF'], ['0.5', '#F5F6F8'], ['0.85', '#DCD4F4'], ['1', '#B7A6EC']],
    glow: '#F5F6F8', glowOpacity: 0.32,
    ribbon: [['0', '#C9BCF2'], ['0.5', '#B7A6EC'], ['1', '#8571C4']],
    rim: '#FFFFFF', rimOpacity: 0.8, shade: '#0A0B0D', shadeOpacity: 0.45, moonShade: '#6A55A8',
  },
  // Dark: Slate at night (#0A0B0D into its card grey #16181C), the moon and the Iris
  // ribbons lit against it, as the app looks after dark. No purple sky, so it reads as
  // its own icon rather than the default dimmed.
  dark: {
    sky: [['0', '#16181C'], ['1', '#0A0B0D']],
    sheen: 0.05,
    moon: [['0', '#FFFFFF'], ['0.55', '#F5F6F8'], ['0.9', '#D6CCF4'], ['1', '#B7A6EC']],
    glow: '#B7A6EC', glowOpacity: 0.55,
    ribbon: [['0', '#C9BCF2'], ['0.5', '#B7A6EC'], ['1', '#8F7CCB']],
    rim: '#FFFFFF', rimOpacity: 0.7, shade: '#000000', shadeOpacity: 0.7, moonShade: '#6A55A8',
    ribbonGlow: '#6A55A8',
  },
  // Tinted: greys on black. iOS reads brightness as how strongly to tint, so the moon
  // tints fully and the ribbons softer.
  tinted: {
    sky: [['0', '#000000'], ['1', '#000000']],
    sheen: 0,
    moon: [['0', '#FFFFFF'], ['0.7', '#F2F2F2'], ['1', '#DADADA']],
    glow: '#FFFFFF', glowOpacity: 0.18,
    ribbon: [['0', '#A6A6A6'], ['1', '#868686']],
    rim: '#FFFFFF', rimOpacity: 0.5, shade: '#000000', shadeOpacity: 0, moonShade: '#808080',
  },
};

/// The same moonrise in other colours, to choose in Settings (Dec 21). Purple is the
/// default and the one on the App Store. Each has its own dusk and ribbons; the dark one
/// keeps Slate's night with ribbons in its colour; the tinted one is shared, since iOS
/// colours it anyway.
const OTHERS = {
  Blue: { sky: ['#0F1A36', '#20407E', '#2F62B4', '#4A8CC2'], ribbon: ['#C6DAF8', '#9DBCF2', '#6A93D6'], tail: ['#DCE8FB', '#9DBCF2'], shade: '#2D62A8' },
  Gold: { sky: ['#2B1736', '#7D3450', '#DC7F33', '#F6C04A'], ribbon: ['#FCE9B8', '#F2C94C', '#CF9420'], tail: ['#FDF1D3', '#F2D37A'], shade: '#A8620F' },
  Graphite: { sky: ['#17191E', '#31353D', '#565C67', '#7B828E'], ribbon: ['#E8EAEE', '#C6CBD3', '#8F95A1'], tail: ['#E6E8EC', '#B4BAC4'], shade: '#565C67' },
};
for (const [name, c] of Object.entries(OTHERS)) {
  const ribbon = [['0', c.ribbon[0]], ['0.5', c.ribbon[1]], ['1', c.ribbon[2]]];
  VARIANTS[`${name}-light`] = {
    ...VARIANTS.light, ribbon, moonShade: c.shade,
    sky: [['0', c.sky[0]], ['0.5', c.sky[1]], ['0.82', c.sky[2]], ['1', c.sky[3]]],
    moon: [['0', '#FFFFFF'], ['0.5', '#F5F6F8'], ['0.85', c.tail[0]], ['1', c.tail[1]]],
  };
  VARIANTS[`${name}-dark`] = {
    ...VARIANTS.dark, ribbon, moonShade: c.shade, glow: c.ribbon[1], ribbonGlow: c.shade,
    moon: [['0', '#FFFFFF'], ['0.55', '#F5F6F8'], ['0.9', c.tail[0]], ['1', c.tail[1]]],
  };
}

const stops = list => list.map(([o, c]) => `<stop offset="${o}" stop-color="${c}"/>`).join('');

/// The icon's artwork in a 1024 square, with ids made unique by `id`.
function art(v, id) {
  const V = VARIANTS[v];
  return `
  <defs>
    <linearGradient id="sky-${id}" x1="0" y1="0" x2="0" y2="1">${stops(V.sky)}</linearGradient>
    <radialGradient id="sheen-${id}" cx="0.5" cy="-0.1" r="0.9">
      <stop offset="0" stop-color="#FFFFFF" stop-opacity="${V.sheen}"/><stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/></radialGradient>
    <radialGradient id="moon-${id}" cx="0.34" cy="0.28" r="0.82">${stops(V.moon)}</radialGradient>
    <linearGradient id="rib-${id}" x1="0" y1="0" x2="0" y2="1">${stops(V.ribbon)}</linearGradient>
    <linearGradient id="rim-${id}" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="${V.rim}" stop-opacity="0"/><stop offset="0.5" stop-color="${V.rim}" stop-opacity="${V.rimOpacity}"/><stop offset="1" stop-color="${V.rim}" stop-opacity="0.1"/></linearGradient>
    <filter id="glow-${id}" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="38"/></filter>
    <filter id="soft-${id}" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="3"/></filter>
    <filter id="drop-${id}" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dx="0" dy="16" stdDeviation="18" flood-color="${V.shade}" flood-opacity="${V.shadeOpacity}"/></filter>
    <filter id="inner-${id}" x="-10%" y="-10%" width="120%" height="120%">
      <feGaussianBlur in="SourceAlpha" stdDeviation="14"/><feOffset dx="-10" dy="-14" result="o"/>
      <feComposite in="SourceAlpha" in2="o" operator="out" result="edge"/>
      <feFlood flood-color="${V.moonShade}" flood-opacity="0.35"/><feComposite in2="edge" operator="in" result="shade"/>
      <feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="shade"/></feMerge></filter>
    <mask id="horizon-${id}" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024">
      <rect width="1024" height="1024" fill="white"/><circle cx="${ARC.cx}" cy="${ARC.cy}" r="${HORIZON}" fill="black"/></mask>
    <clipPath id="co-${id}"><path d="${OUTER}"/></clipPath>
    <clipPath id="ci-${id}"><path d="${INNER}"/></clipPath>
  </defs>
  <rect width="1024" height="1024" fill="url(#sky-${id})"/>
  <rect width="1024" height="1024" fill="url(#sheen-${id})"/>
  <g mask="url(#horizon-${id})">
    <circle cx="${MOON.cx}" cy="${MOON.cy}" r="${MOON.r}" fill="${V.glow}" opacity="${V.glowOpacity}" filter="url(#glow-${id})"/>
    <circle cx="${MOON.cx}" cy="${MOON.cy}" r="${MOON.r}" fill="url(#moon-${id})" filter="url(#inner-${id})"/>
  </g>
  ${V.ribbonGlow ? `<path d="${OUTER}" fill="${V.ribbonGlow}" opacity="0.35" filter="url(#glow-${id})"/><path d="${INNER}" fill="${V.ribbonGlow}" opacity="0.3" filter="url(#glow-${id})"/>` : ''}
  ${[['o', OUTER], ['i', INNER]].map(([k, d]) => `
  <g filter="url(#drop-${id})"><path d="${d}" fill="url(#rib-${id})"/></g>
  <path d="${d}" fill="none" stroke="url(#rim-${id})" stroke-width="10" clip-path="url(#c${k}-${id})" filter="url(#soft-${id})" transform="translate(0 4)"/>`).join('')}`;
}

// MARK: Shapes the artwork is put in

// Every drawing gets its own ids, so several on one page (the preview) don't share gradients.
let drawn = 0;
const uid = k => `${k}${drawn++}`;

/// iOS: the full square; iOS rounds the corners itself.
const square = (v, px) => `<svg xmlns="http://www.w3.org/2000/svg" width="${px}" height="${px}" viewBox="0 0 1024 1024">${art(v, uid('a'))}</svg>`;

/// The Mac's icon grid: an 824 rounded square centred on 1024, with a soft shadow.
const mac = (px, id = uid('m')) => `<svg xmlns="http://www.w3.org/2000/svg" width="${px}" height="${px}" viewBox="0 0 1024 1024">
  <defs>
    <clipPath id="body-${id}"><rect x="100" y="100" width="824" height="824" rx="185"/></clipPath>
    <filter id="shadow-${id}" x="-20%" y="-20%" width="140%" height="140%"><feDropShadow dx="0" dy="10" stdDeviation="14" flood-color="#000" flood-opacity="0.3"/></filter>
  </defs>
  <rect x="100" y="100" width="824" height="824" rx="185" fill="#241E3D" filter="url(#shadow-${id})"/>
  <g clip-path="url(#body-${id})"><g transform="translate(100 100) scale(${824 / 1024})">${art('light', id)}</g></g>
  <rect x="101" y="101" width="822" height="822" rx="184" fill="none" stroke="#FFFFFF" stroke-opacity="0.16" stroke-width="2"/>
</svg>`;

/// LaunchMark: the icon as a tile with iOS's corner (a little under a quarter of its
/// width), transparent outside, so it sits on the launch background.
const tile = (v, px, id = uid('t')) => `<svg xmlns="http://www.w3.org/2000/svg" width="${px}" height="${px}" viewBox="0 0 1024 1024">
  <defs><clipPath id="shape-${id}"><rect width="1024" height="1024" rx="229"/></clipPath></defs>
  <g clip-path="url(#shape-${id})">${art(v, id)}</g>
  <rect x="3" y="3" width="1018" height="1018" rx="226" fill="none" stroke="#FFFFFF" stroke-opacity="${v === 'dark' ? 0.14 : 0.12}" stroke-width="6"/>
</svg>`;

/// Flat layers for Icon Composer: the system adds the glass, depth and dark/tinted modes.
function layerFiles() {
  const L = VARIANTS.light;
  return {
    'background.svg': `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"><defs><linearGradient id="s" x1="0" y1="0" x2="0" y2="1">${stops(L.sky)}</linearGradient></defs><rect width="1024" height="1024" fill="url(#s)"/></svg>`,
    'moon.svg': `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"><defs><mask id="h" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024"><rect width="1024" height="1024" fill="white"/><circle cx="${ARC.cx}" cy="${ARC.cy}" r="${HORIZON}" fill="black"/></mask></defs><circle cx="${MOON.cx}" cy="${MOON.cy}" r="${MOON.r}" fill="#F5F6F8" mask="url(#h)"/></svg>`,
    'ribbons.svg': `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"><path d="${OUTER}" fill="#B7A6EC"/><path d="${INNER}" fill="#B7A6EC"/></svg>`,
  };
}

// MARK: Writing the files

async function render(page, svg, px, file, transparent) {
  await page.setViewportSize({ width: px, height: px });
  await page.setContent(`<!doctype html><html><body style="margin:0;background:${transparent ? 'transparent' : '#000'}">${svg}</body></html>`);
  await page.screenshot({ path: file, omitBackground: transparent, clip: { x: 0, y: 0, width: px, height: px } });
}

/// The App Store refuses an iOS icon with an alpha channel, so those are flattened to RGB.
function flatten(file) {
  execFileSync('python3', ['-c', `from PIL import Image; Image.open(${JSON.stringify(file)}).convert('RGB').save(${JSON.stringify(file)})`]);
}

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ deviceScaleFactor: 1 });
  for (const dir of ICON_SETS) {
    for (const v of ['light', 'dark', 'tinted']) {
      const file = path.join(dir, `icon-${v}.png`);
      await render(page, square(v, 1024), 1024, file, false);
      flatten(file);
    }
    for (const px of [16, 32, 64, 128, 256, 512, 1024]) {
      await render(page, mac(px), px, path.join(dir, `mac-${px}.png`), true);
    }
  }
  for (const [v, name] of [['light', 'day'], ['dark', 'night']]) {
    for (const scale of [2, 3]) {
      await render(page, tile(v, 180 * scale), 180 * scale, path.join(LAUNCH_SET, `launch-${name}@${scale}x.png`), true);
    }
  }
  // The other colours: an iOS icon set each, and a small picture of every icon for Settings.
  const ASSETS = path.join(ROOT, 'Runa/Runa/Assets.xcassets');
  const info = { author: 'xcode', version: 1 };
  for (const name of Object.keys(OTHERS)) {
    const dir = path.join(ASSETS, `AppIcon${name}.appiconset`);
    fs.mkdirSync(dir, { recursive: true });
    const image = (filename, value) => ({
      ...(value ? { appearances: [{ appearance: 'luminosity', value }] } : {}), filename, idiom: 'universal', platform: 'ios', size: '1024x1024',
    });
    for (const [v, file] of [[`${name}-light`, 'icon-light.png'], [`${name}-dark`, 'icon-dark.png'], ['tinted', 'icon-tinted.png']]) {
      await render(page, square(v, 1024), 1024, path.join(dir, file), false);
      flatten(path.join(dir, file));
    }
    fs.writeFileSync(path.join(dir, 'Contents.json'), JSON.stringify({
      images: [image('icon-light.png'), image('icon-dark.png', 'dark'), image('icon-tinted.png', 'tinted')], info }, null, 2) + '\n');
  }
  for (const [v, name] of [['light', 'Purple'], ...Object.keys(OTHERS).map(n => [`${n}-light`, n])]) {
    const dir = path.join(ASSETS, `IconPreview${name}.imageset`);
    fs.mkdirSync(dir, { recursive: true });
    await render(page, square(v, 192), 192, path.join(dir, 'icon.png'), false);
    fs.writeFileSync(path.join(dir, 'Contents.json'), JSON.stringify({ images: [{ filename: 'icon.png', idiom: 'universal' }], info }, null, 2) + '\n');
  }

  fs.mkdirSync(LAYERS, { recursive: true });
  for (const [name, svg] of Object.entries(layerFiles())) fs.writeFileSync(path.join(LAYERS, name), svg);

  // Every version side by side, at the sizes people see.
  const show = (svg, label) => `<figure>${svg}<figcaption>${label}</figcaption></figure>`;
  const rounded = (v, px) => `<div style="width:${px}px;height:${px}px;border-radius:${px * 0.2237}px;overflow:hidden">${square(v, px)}</div>`;
  const sheet = `<!doctype html><html><head><meta charset="utf-8"><style>
    body { margin: 0; padding: 28px; background: #0E0E12; color: #9A96A8; font: 13px -apple-system, Inter, Arial, sans-serif; width: 1120px; }
    .row { display: flex; align-items: flex-end; gap: 26px; margin-bottom: 26px; } figure { margin: 0; text-align: center; } figcaption { margin-top: 8px; }
  </style></head><body>
    <div class="row">${show(rounded('light', 300), 'Default')}${show(rounded('dark', 300), 'Dark')}${show(rounded('tinted', 300), 'Tinted (iOS colours it)')}</div>
    <div class="row">${Object.keys(OTHERS).map(n => show(rounded(`${n}-light`, 180), n)).join('')}${Object.keys(OTHERS).map(n => show(rounded(`${n}-dark`, 120), `${n}, dark`)).join('')}</div>
    <div class="row">${[180, 120, 76, 60, 40, 29].map(px => show(rounded('light', px), px)).join('')}${show(mac(128), 'Mac')}</div>
  </body></html>`;
  await page.setViewportSize({ width: 1176, height: 800 });
  await page.setContent(sheet);
  await page.screenshot({ path: path.join(HERE, 'preview-sizes.png'), fullPage: true });
  await browser.close();
  console.log('Wrote the iOS and Mac icons, LaunchMark, layers/ and preview-sizes.png');
})();
