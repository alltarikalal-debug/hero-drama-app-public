// node scripts/hero-bounds.mjs           -- regenerate backend/src/hero_bounds.js
// node scripts/hero-bounds.mjs --check   -- fail (exit 1) if the two have drifted apart
//
// The app states the bounds for every hero setting where it reads it, in
// short-drama-mobile/lib/core/hero_config.dart (`_int(..., min: x, max: y)`), and it clamps
// or falls back to the default when a stored value is outside them. The server stores
// hero_json as the operator typed it, so without the same table an out-of-range value is
// accepted, reported as saved, and then silently ignored by the app: the dashboard shows one
// number and the app runs another. This script reads the app's own bounds and writes them
// into backend/src/hero_bounds.js, which the admin write path enforces.
//
// The table is generated, never hand-edited: run this after touching hero_config.dart, and
// `--check` (also run by scripts/check-wiring.mjs) fails when a bound is added, removed or
// changed on one side only.
//
// Two numbers for one field
// -------------------------
// The app's number is what the app tolerates, which for a slider is its slider limit, not a
// policy. Where the server must be tighter, the field gets a row in OVERRIDES below: the
// server's bound is what is enforced, the app's bound is recorded beside it so the pair is
// visible in one place instead of scattered through the code, and the drift check still
// compares the app's side against hero_config.dart. If the app's bound moves, the check
// fails, which is the prompt to re-read the reason rather than a silent loosening.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
const require = createRequire(import.meta.url);
const { HERO_DEFAULTS } = require('../backend/src/hero_defaults.js');

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const DART = path.join(ROOT, 'short-drama-mobile/lib/core/hero_config.dart');
const OUT = path.join(ROOT, 'backend/src/hero_bounds.js');

// Server-side overrides: the server enforces a tighter bound than the app allows.
// Each one states the reason, because the next reader will otherwise "fix" the difference.
// Empty since the app's clamp came down to the policy: ads.rewardedDailyAds is
// 0..100 on both sides now, so there is nothing for the server to enforce more
// tightly. One number, one place.
const OVERRIDES = {};

// Bounds the app does not state yet but the server stores and serves.
const SERVER_ONLY = {
  'bubbles.checkSeconds': {
    min: 5,
    max: 600,
    why: 'A roll interval in seconds. The key is served today and the app reads it when the app lane ships the read; 5..600 is the range the value can mean anything in.',
  },
};

// How a receiver in the Dart names the section of the hero object it reads from.
const receiverPath = (expr) => {
  const sec = /^_sec\('([\w]+)'\)$/.exec(expr);
  if (sec) return sec[1];
  const src = /^_coinSource\('([\w]+)'\)$/.exec(expr);
  if (src) return 'coins.sources.' + src[1];
  // A source passed as a variable: the same bound applies to every source, so the rows are
  // expanded over the sources the config ships (see parse below).
  if (/^_coinSource\([\w]+\)$/.test(expr)) return 'coins.sources.*';
  const named = {
    _cloudsSec: 'weather.clouds',
    _packSec: 'characters.pack',
    _arena: 'arena',
    _arenaModes: 'arena.modes',
    _coins: 'coins',
    _thief: 'thief',
  }[expr];
  if (named) return named;
  return null;
};

const parse = (src) => {
  const table = {};
  const unknown = [];
  // _int(<receiver>, 'key', default [, min: n] [, max: n]) and its siblings.
  const re = /_(int|intOr|dblOr)\(\s*([^,]+?)\s*,\s*'([\w]+)'\s*,\s*[^,)]*([^;]*)\)/g;
  let m;
  while ((m = re.exec(src))) {
    const [, kind, recv, key, rest] = m;
    const prefix = receiverPath(recv.trim());
    if (!prefix) { unknown.push(`${recv.trim()}.${key}`); continue; }
    const min = /min:\s*(-?[\d.]+)/.exec(rest);
    const max = /max:\s*(-?[\d.]+)/.exec(rest);
    const dfltMax = kind === 'dblOr' ? 1000000 : 1000000000;
    const bound = {
      min: min ? Number(min[1]) : 0,
      max: max ? Number(max[1]) : dfltMax,
      kind: kind === 'dblOr' ? 'num' : 'int',
    };
    const paths = prefix.endsWith('.*')
      ? Object.keys(prefix.slice(0, -2).split('.').reduce((a, k) => (a && typeof a === 'object' ? a[k] : undefined), HERO_DEFAULTS) || {})
        .map((k) => `${prefix.slice(0, -1)}${k}`)
      : [prefix];
    for (const p of paths) table[`${p}.${key}`] = { ...bound };
  }
  return { table, unknown };
};

const rows = (obj) => Object.keys(obj).sort().map((k) => {
  const b = obj[k];
  const range = b.kind === 'num' ? `{ min: ${b.min}, max: ${b.max}, kind: 'num' }` : `{ min: ${b.min}, max: ${b.max} }`;
  return `  '${k}': ${range},`;
}).join('\n');

const overrideRows = (app) => Object.keys(OVERRIDES).sort().map((k) => {
  const o = OVERRIDES[k];
  const a = app[k] || {};
  return `  '${k}': { min: ${o.min}, max: ${o.max}, appMin: ${a.min}, appMax: ${a.max}, why: ${JSON.stringify(o.why)} },`;
}).join('\n');

const serverOnlyRows = () => Object.keys(SERVER_ONLY).sort().map((k) => {
  const o = SERVER_ONLY[k];
  return `  '${k}': { min: ${o.min}, max: ${o.max}, why: ${JSON.stringify(o.why)} },`;
}).join('\n');

const render = (app) => `'use strict';
// GENERATED by scripts/hero-bounds.mjs from short-drama-mobile/lib/core/hero_config.dart.
// Do not edit by hand: run \\\`node scripts/hero-bounds.mjs\\\` and commit the result.
//
// APP_BOUNDS is exactly what the app states (hero_config.dart: \\\`_int(..., min: x, max: y)\\\`,
// \\\`_intOr\\\` for the ones that fall back to the default instead of clamping, \\\`_dblOr\\\` for
// decimals). HERO_OVERRIDES are the fields where the server is deliberately tighter; each
// carries the app's number beside it and the reason. SERVER_ONLY are bounds the app does not
// state yet. HERO_BOUNDS is what the admin write path enforces: the app's bound, unless an
// override replaces it.
const APP_BOUNDS = {
${rows(app)}
};

const HERO_OVERRIDES = {
${overrideRows(app)}
};

const SERVER_ONLY = {
${serverOnlyRows()}
};

const HERO_BOUNDS = {};
for (const [k, b] of Object.entries(APP_BOUNDS)) HERO_BOUNDS[k] = { ...b };
for (const [k, b] of Object.entries(SERVER_ONLY)) HERO_BOUNDS[k] = { min: b.min, max: b.max, kind: b.kind || 'int', serverOnly: true };
for (const [k, b] of Object.entries(HERO_OVERRIDES)) HERO_BOUNDS[k] = { min: b.min, max: b.max, kind: (APP_BOUNDS[k] || {}).kind || 'int', overridden: true, appMin: b.appMin, appMax: b.appMax };

const isInt = (v) => typeof v === 'number' && Number.isFinite(v) && Number.isInteger(v);
const isNum = (v) => typeof v === 'number' && Number.isFinite(v);

/**
 * Check every bounded hero value in place, and delete the ones the caller cleared.
 * A null, undefined or empty-string value means "use the app default" (that is what the
 * dashboard form does when a field is emptied), so it is removed rather than stored as null:
 * a stored null is a value nobody can render.
 * Returns { error } naming the field and its range, or { cleared: [paths] }.
 */
const validateHeroValues = (obj) => {
  if (!obj || typeof obj !== 'object' || Array.isArray(obj)) return { error: 'hero_json must be a JSON object' };
  const cleared = [];
  for (const [dotted, b] of Object.entries(HERO_BOUNDS)) {
    const ks = dotted.split('.');
    let parent = obj;
    for (let i = 0; i < ks.length - 1; i++) {
      const k = ks[i];
      const next = parent[k];
      if (next === undefined) { parent = null; break; }
      if (!next || typeof next !== 'object' || Array.isArray(next)) {
        return { error: \`\${dotted} must be a number, but \${ks.slice(0, i + 1).join('.')} is \${JSON.stringify(next)}\` };
      }
      parent = next;
    }
    if (!parent) continue;
    const last = ks[ks.length - 1];
    if (!Object.hasOwn(parent, last)) continue;
    const v = parent[last];
    if (v === null || v === undefined || (typeof v === 'string' && v.trim() === '')) { delete parent[last]; cleared.push(dotted); continue; }
    // A numeric string is what a form sends; store it as a number so the app and the
    // database hold the same thing.
    const n = typeof v === 'string' ? Number(v) : v;
    const ok = b.kind === 'num' ? isNum(n) : isInt(n);
    const label = b.kind === 'num' ? 'a number' : 'a whole number';
    if (!ok || n < b.min || n > b.max) {
      return { error: \`\${dotted} must be \${label} from \${b.min} to \${b.max}, got \${JSON.stringify(v)}\` };
    }
    parent[last] = n;
  }
  return { cleared };
};

module.exports = { validateHeroValues, HERO_BOUNDS };
`;

const { table, unknown } = parse(fs.readFileSync(DART, 'utf8'));
if (unknown.length) {
  console.error('FAIL: unrecognised section receiver in hero_config.dart: ' + unknown.join(', '));
  process.exit(1);
}
for (const k of Object.keys(OVERRIDES)) {
  if (!table[k]) { console.error(`FAIL: override for ${k} but the app states no bound for it`); process.exit(1); }
  if (OVERRIDES[k].max >= table[k].max && OVERRIDES[k].min <= table[k].min) {
    console.error(`FAIL: override for ${k} is not tighter than the app's bound (${table[k].min}..${table[k].max})`);
    process.exit(1);
  }
}
const wanted = render(table);
const overKeys = Object.keys(OVERRIDES);
const summary = `hero bounds: ${Object.keys(table).length} settings match hero_config.dart`
  + (overKeys.length
    ? ` (${overKeys.length} server override: ${overKeys.map((k) => `${k} ${OVERRIDES[k].min}..${OVERRIDES[k].max}, app allows ${table[k].min}..${table[k].max}`).join('; ')})`
    : '')
  + `, ${Object.keys(SERVER_ONLY).length} server-only`;

if (process.argv.includes('--check')) {
  const have = fs.existsSync(OUT) ? fs.readFileSync(OUT, 'utf8') : '';
  if (have !== wanted) {
    console.error(`FAIL: backend/src/hero_bounds.js is out of date with hero_config.dart (${Object.keys(table).length} bounded settings in the app). Run: node scripts/hero-bounds.mjs`);
    process.exit(1);
  }
  console.log('ok   ' + summary);
} else {
  fs.writeFileSync(OUT, wanted);
  console.log('wrote ' + path.relative(ROOT, OUT) + ': ' + summary);
}
