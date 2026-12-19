// CONFIG FEATURE KEYS — the /config features block and the app's reads must agree.
//
// The bug this guards: the block was snake_case and the app reads camelCase with a
// lookup that falls back to `true`. Every multi-word flag therefore read as ON no
// matter what the dashboard said - the owner flipped a switch and nothing happened.
//
// It needs no database: it loads the real featuresFromSettings() from src/, drives it
// with a stub settings object, and compares the result with the keys the app actually
// asks for (read out of short-drama-mobile/lib, not from a list kept by hand here).
//
// Run: node test/config-feature-keys.mjs

import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.join(__dirname, '..');
const APP_LIB = path.join(BACKEND, '..', 'short-drama-mobile', 'lib');
const require = createRequire(import.meta.url);
const { featuresFromSettings, FEATURE_FLAGS, LEGACY_FLAGS } = require(path.join(BACKEND, 'src', 'config-features.js'));

const lines = [];
function log(...a) { const s = a.join(' '); lines.push(s); console.log(s); }
let passed = 0, failed = 0; const failures = [];
function testCase(name, fn) {
  try { fn(); passed++; log(`PASS ${name}`); }
  catch (e) { failed++; failures.push(`${name}: ${e.message}`); log(`FAIL ${name} -- ${e.message}`); }
}
function assert(cond, msg) { if (!cond) throw new Error(msg || 'assertion failed'); }
function assertEq(a, b, msg) { if (a !== b) throw new Error(`${msg || 'not equal'} (expected ${JSON.stringify(b)}, got ${JSON.stringify(a)})`); }

// Every feature('key') the app asks for, straight out of the app tree.
function appFeatureKeys() {
  assert(fs.existsSync(APP_LIB), `the app tree is part of this repo (looked for ${APP_LIB})`);
  const keys = new Set();
  const walk = (dir) => {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
      const p = path.join(dir, entry.name);
      if (entry.isDirectory()) walk(p);
      else if (entry.name.endsWith('.dart')) {
        const src = fs.readFileSync(p, 'utf8');
        for (const m of src.matchAll(/feature\(\s*'([A-Za-z0-9_]+)'\s*\)/g)) keys.add(m[1]);
      }
    }
  };
  walk(APP_LIB);
  return keys;
}

const canonical = new Map(FEATURE_FLAGS);
const legacy = new Map(LEGACY_FLAGS);
const served = new Set([...canonical.keys(), ...legacy.keys()]);

testCase('every key the app reads is served by /config', () => {
  const keys = appFeatureKeys();
  assert(keys.size >= 20, `the app reads a real set of feature keys (found ${keys.size}: ${[...keys].sort().join(', ')})`);
  const missing = [...keys].filter((k) => !served.has(k)).sort();
  assertEq(missing.join(', '), '', 'feature keys the app reads but /config does not serve');
});

testCase('every canonical key is camelCase, and every snake_case key is one of the compatibility ones', () => {
  for (const key of canonical.keys()) {
    assert(/^[a-z][a-zA-Z0-9]*$/.test(key), `${key} is not camelCase`);
  }
  const servedKeys = Object.keys(featuresFromSettings({}));
  const snake = servedKeys.filter((k) => k.includes('_')).sort();
  const allowed = [...legacy.keys()].filter((k) => k.includes('_')).sort();
  assertEq(snake.join(', '), allowed.join(', '), 'the only snake_case keys served are the ones in LEGACY_FLAGS');
});

testCase('every compatibility key has a canonical twin and carries its value', () => {
  // Same setting -> same value on both names. A legacy key with no twin would be a
  // fact with only an old name left, which is how the block got into this state.
  const bySetting = new Map([...canonical].map(([key, setting]) => [setting, key]));
  const twin = new Map();
  for (const [key, setting] of legacy) {
    // paywall_daily_cap is the one legacy key whose canonical home is the root of
    // the response (paywallDailyCap), not a features key. It still has to follow
    // its setting, which the next case checks.
    if (key === 'paywall_daily_cap') continue;
    const canon = bySetting.get(setting);
    assert(canon, `legacy key ${key} reads setting ${setting}, which no canonical key covers`);
    twin.set(key, canon);
  }
  for (const [key, setting] of FEATURE_FLAGS) {
    const S = {};
    for (const [, s2] of FEATURE_FLAGS) S[s2] = false;
    for (const [, s2] of LEGACY_FLAGS) S[s2] = false;
    S[setting] = true;
    const out = featuresFromSettings(S);
    for (const [lkey, canon] of twin) {
      if (canon !== key) continue;
      assertEq(out[lkey], true, `${lkey} must follow its canonical twin ${canon}`);
    }
  }
});

testCase('each canonical key reads its own setting and nothing else', () => {
  // One setting on at a time: exactly its own key (and any legacy twin) may follow.
  const twin = new Map([...legacy].map(([key, setting]) => [setting, key]));
  for (const [key, setting] of canonical) {
    const S = {};
    for (const [, s] of FEATURE_FLAGS) S[s] = false;
    for (const [, s] of LEGACY_FLAGS) S[s] = false;
    S[setting] = true;
    const out = featuresFromSettings(S);
    const on = Object.keys(out).filter((k) => out[k] === true).sort();
    const expected = [...new Set([key, ...(twin.has(setting) ? [twin.get(setting)] : [])])].sort();
    assertEq(on.join(','), expected.join(','), `setting ${setting} must light only ${key}${twin.has(setting) ? ' and ' + twin.get(setting) : ''}`);
  }
});

testCase('the compatibility keys carry the same value as their canonical twin', () => {
  const S = {};
  for (const [, s] of FEATURE_FLAGS) S[s] = true;
  for (const [, s] of LEGACY_FLAGS) S[s] = false;
  const off = featuresFromSettings(S);
  assertEq(off.paywall_daily_cap, false, 'paywall_daily_cap follows its own setting');
  assertEq(off.weather_events, off.weatherEvents, 'weather_events follows features.weatherEvents');
  S.exp_weather_enabled = true; S.paywall_daily_cap = true;
  const on = featuresFromSettings(S);
  assertEq(on.weather_events, true, 'weather_events follows the weather setting');
  assertEq(on.weatherEvents, true, 'weatherEvents follows the weather setting');
});

testCase('routes.js serves the block from this module and keeps the root paywallDailyCap', () => {
  const src = fs.readFileSync(path.join(BACKEND, 'src', 'routes.js'), 'utf8');
  assert(src.includes('features: featuresFromSettings(S)'), 'GET /config builds features from featuresFromSettings(S)');
  assert(/paywallDailyCap:\s*!!S\.paywall_daily_cap/.test(src), 'the canonical paywall flag is still at the root of the body');
  const inline = /features:\s*\{/.test(src);
  assert(!inline, 'no second, inline features block left behind in routes.js');
});

log('');
log(`SUMMARY: ${passed} passed, ${failed} failed`);
fs.writeFileSync(path.join(__dirname, 'CONFIG_FEATURE_KEYS_RUN.txt'), lines.join('\n') + '\n');
if (failed) { console.error(failures.join('\n')); process.exit(1); }
process.exit(0);
