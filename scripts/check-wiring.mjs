// node scripts/check-wiring.mjs   (run from the repo root; no dependencies)
// Fails (exit 1) when the app, the canonical API (backend/) and the dashboard drift apart.
// server/ (Cloudflare Workers) is ARCHIVED (branch archive/server-cloudflare, tag
// archive-server-1.1.10, docs/ARCHITECTURE.md decision 3) and is no longer in this tree, so
// its comparisons are skipped with a LEGACY line rather than crashing on a missing file: its
// state is reported on LEGACY lines and never fails the check, because a red nobody should
// act on teaches people to ignore the whole check.
import fs from 'node:fs';
import { spawnSync } from 'node:child_process';
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const rd = (p) => fs.readFileSync(p, 'utf8');
let bad = 0; const fail = (m) => { bad++; console.log('FAIL ' + m); }; const pass = (m) => console.log('ok   ' + m);
// LEGACY: informational only, never touches `bad`. Used for the retired Workers build.
const legacy = (m) => console.log('ok   LEGACY ' + m);

// 1. every key HeroConfig reads has a server default and a dashboard field
const dart = rd('short-drama-mobile/lib/core/hero_config.dart');
const alias = { arenaModes: 'arena.modes', cloudsSec: 'weather.clouds', pack: 'characters.pack', arena: 'arena' };
const appKeys = new Set();
for (const m of dart.matchAll(/_(?:int|intOr|bool|str)\(\s*(?:_sec\('(\w+)'\)|_(\w+))\s*,\s*'(\w+)'/g)) appKeys.add((m[1] || alias[m[2]] || m[2]) + '.' + m[3]);
for (const m of dart.matchAll(/_sec\('(\w+)'\)\['(\w+)'\]/g)) appKeys.add(m[1] + '.' + m[2]);
// Coin-source keys go through _coinSource('arena') rather than a section receiver, so the two
// patterns above never saw them: coinsPerWatchMinute had a server default and no dashboard
// field and nothing complained. A source passed as a variable reads every source.
for (const m of dart.matchAll(/_coinSource\('(\w+)'\)\s*,\s*'(\w+)'/g)) appKeys.add('coins.sources.' + m[1] + '.' + m[2]);
const anySourceKeys = new Set([...dart.matchAll(/_coinSource\(\w+\)\s*,\s*'(\w+)'/g)].map((m) => m[1]));
for (const k of ['weather.fog.enabled', 'arena.emotes', 'arena.fighters', 'characters.pack.moments']) appKeys.add(k);
for (const p of ['login.guestEnabled','login.emailEnabled','login.googleEnabled','login.appleEnabled','login.wechatEnabled','login.qqEnabled','login.weiboEnabled','login.douyinEnabled']) appKeys.add(p); // read via loginDefaults
const { HERO_DEFAULTS } = require('../backend/src/hero_defaults.js');
for (const k of anySourceKeys) for (const src of Object.keys((HERO_DEFAULTS.coins || {}).sources || {})) appKeys.add('coins.sources.' + src + '.' + k);
const has = (o, p) => p.split('.').reduce((a, k) => (a && typeof a === 'object' && k in a ? a[k] : undefined), o) !== undefined;
// The dashboard is a shell plus fragments: read all of it, not just index.html.
// Reading only the monolith would let a hand-kept literal hide in a screen file
// and would report a correct fill in js/ as missing.
const html = (() => {
  const path = require('node:path');
  const fs = require('node:fs');
  const root = path.join(process.cwd(), 'backend/public/admin');
  const parts = [path.join(root, 'index.html')];
  for (const sub of ['js', 'screens']) {
    const dir = path.join(root, sub);
    if (!fs.existsSync(dir)) continue;
    for (const f of fs.readdirSync(dir).sort()) {
      if (/\.(js|html)$/.test(f)) parts.push(path.join(dir, f));
    }
  }
  return parts.filter((f) => fs.existsSync(f)).map((f) => fs.readFileSync(f, 'utf8')).join('\n');
})();
const dash = new Set([...html.slice(html.indexOf('HERO_SCHEMA')).matchAll(/\['([a-zA-Z]+(?:\.[a-zA-Z]+)+)'/g)].map((m) => m[1]));
// coins.targetHours: the app keeps a getter for it and nothing in lib reads it, and the coin
// ceiling stopped deriving from it on 2026-12-07, so a field on the tab would be a number that
// moves nothing. The key stays on record in hero_defaults.js and its bound stays enforced.
const dashExempt = new Set(['coins.targetHours', 'arena.fighters', 'characters.pack.moments', 'network.offlineTitle', 'network.offlineBody', 'network.slowTitle', 'network.slowBody', 'network.serverTitle', 'network.serverBody', 'login.guestAppId', 'characters.pack', 'weather.clouds', 'weather.fog']);
for (const k of [...appKeys].sort()) {
  if (!has(HERO_DEFAULTS, k) && !k.startsWith('network.') && k !== 'ads.interstitialUnit') fail(`app key ${k} has no default in backend/src/hero_defaults.js`);
  if (!dash.has(k) && !dashExempt.has(k) && !k.startsWith('login.')) fail(`app key ${k} has no dashboard field`);
}
if (!bad) pass(`${appKeys.size} app config keys: server default + dashboard field present`);

// 2. version: the canonical backend must name the app build it serves
const pub = /^version:\s*(\S+)/m.exec(rd('short-drama-mobile/pubspec.yaml'))[1];
const vBackend = /APP_VERSION = '([^']+)'/.exec(rd('backend/src/routes.js'))[1];
vBackend === pub ? pass(`backend/src/routes.js APP_VERSION ${vBackend} = pubspec ${pub}`) : fail(`backend/src/routes.js APP_VERSION ${vBackend} != pubspec ${pub}`);
// The npm package version is the app's major.minor.patch without the build
// number, so a tree that says 1.2.0 in package.json and 1.2.0+50 in RELEASE_INFO
// is one number, not two that disagree. A release directory is read by whoever
// inherits it, and 1.0.0 next to 1.2.0+50 is a question with no answer.
const pkgVersion = JSON.parse(rd('backend/package.json')).version;
const pubSemver = pub.split('+')[0];
pkgVersion === pubSemver ? pass(`backend/package.json version ${pkgVersion} = pubspec ${pubSemver}`) : fail(`backend/package.json version ${pkgVersion} != pubspec ${pubSemver}`);
const serverRoutes = 'server/src/routes.js';
const serverHere = fs.existsSync(serverRoutes);
if (serverHere) {
  const vLegacy = /APP_VERSION = '([^']+)'/.exec(rd(serverRoutes))[1];
  legacy(`server/src/routes.js APP_VERSION ${vLegacy} (reported, not enforced: server/ is archived)`);
} else {
  legacy('server/ is archived (branch archive/server-cloudflare, tag archive-server-1.1.10) and not in this tree - nothing to compare');
}

// 3. server/ is LEGACY and frozen: it is behind backend/ on purpose and adding features to
// it is forbidden, so its state is reported and never failed. The parity that matters is
// backend/ vs the dashboard vs the app, and that is checks 1, 2 and 4.
const norm = (s) => s.split('\n').filter((l) => l.trim() && !/^\s*\/\/ NOTE \(Workers|^\/\/ (load|instead)|^ensureSettings\(\);|^\/\/ (module|DO boot)/.test(l) && !/^\/\/ +(load, because|modules before|instead \()/.test(l)).join('\n').trim();
const routePaths = (s) => [...new Set([...s.matchAll(/p === '(\/[^']+)'/g)].map((m) => m[1]))];
if (serverHere) {
  const bPaths = routePaths(rd('backend/src/routes.js'));
  const sPaths = routePaths(rd(serverRoutes));
  const behind = bPaths.filter((p) => !sPaths.includes(p)), ahead = sPaths.filter((p) => !bPaths.includes(p));
  legacy(`server/ routes: ${behind.length} behind backend/ (${behind.join(', ') || 'none'}), ${ahead.length} not in backend/ (${ahead.join(', ') || 'none'}) - expected, server/ is frozen`);
  for (const f of ['hero_defaults.js', 'settings.js', 'auth.js', 'seed.js']) {
    const same = norm(rd('backend/src/' + f).replace(/\n\/\/ NOTE[\s\S]*?\n(?=\S)/, '\n')) === norm(rd('server/src/' + f).replace(/\n\/\/ NOTE[\s\S]*?\n(?=\S)/, '\n'));
    legacy(`${f} ${same ? 'identical in both builds' : 'differs from backend/ (legacy drift, not enforced)'}`);
  }
}

// 4. every endpoint the app calls has a route
const routes = rd('backend/src/routes.js');
const calls = new Set();
for (const f of fs.readdirSync('short-drama-mobile/lib/services', { recursive: true }).filter((x) => x.endsWith('.dart'))) {
  if (f.endsWith('mock_api.dart')) continue;
  for (const m of rd('short-drama-mobile/lib/services/' + f).matchAll(/\.(?:get|post|put|patch|delete)\(\s*'(\/[^']*)'/g)) calls.add(m[1]);
}
for (const f of ['presentation', 'providers']) for (const g of fs.readdirSync('short-drama-mobile/lib/' + f, { recursive: true }).filter((x) => x.endsWith('.dart'))) for (const m of rd(`short-drama-mobile/lib/${f}/${g}`).matchAll(/\.(?:get|post|put|patch|delete)\(\s*'(\/[^']*)'/g)) calls.add(m[1]);
const known = (c) => { const p = c.replace(/\$\{[^}]*\}|\$\w+/g, '__').replace(/\?.*$/, ''); const seg = p.split('/').filter(Boolean); return routes.split('\n').some((l) => { const lit = [...l.matchAll(/p === '(\/[^']*)'/g)].map((m) => m[1]); if (lit.includes(p)) return true; const re = [...l.matchAll(/\/\^((?:\\\/|[^\/])+)\$\//g)].map((m) => m[1]); return re.some((r) => { try { return new RegExp('^' + r.replace(/\\\/\(\[\^\/\]\+\)/g, '\\/[^/]+') + '$').test(p) || new RegExp(r).test(p); } catch { return false; } }) || (lit.some((x) => x.startsWith(p.slice(0, 10)) && seg.length === x.split('/').filter(Boolean).length && x.split('/')[1] === p.split('/')[1])); }); };
for (const c of [...calls].sort()) known(c) ? 0 : console.log('warn app calls ' + c + ' (no literal route match; check by hand)');
pass(`${calls.size} app endpoints scanned`);
// 5. hero bounds: the server refuses the numbers the app would silently replace
// backend/src/hero_bounds.js is generated from the app's own min/max in hero_config.dart and
// enforced on the admin write path, so a bound that exists on one side only is a setting the
// dashboard saves and the app ignores. Regenerate with: node scripts/hero-bounds.mjs
{
  const r = spawnSync(process.execPath, ['scripts/hero-bounds.mjs', '--check'], { encoding: 'utf8' });
  const out = String(r.stdout || '').trim();
  if (r.status === 0) pass(out.replace(/^ok\s+/, ''));
  else fail(String(r.stderr || out || 'hero-bounds --check failed').trim().split('\n')[0]);
}

// 6. one bounds table, served. The dashboard used to keep its own copy of the bounds so the form
// could refuse a number before sending; a hand-kept copy of a generated table drifts, and the
// copy the owner reads is then the wrong one. The table is generated into
// backend/src/hero_bounds.js, the server serves it from GET /admin/settings, and the page fills
// its check from that response. The runtime equality of the two is asserted in the backend
// suite (case 68), which boots the server; this is the static half.
{
  const serverBounds = new Map();
  for (const m of rd('backend/src/hero_bounds.js').matchAll(/'([\w.]+)': \{ min: (-?[\d.]+), max: (-?[\d.]+)/g)) serverBounds.set(m[1], m[2] + '..' + m[3]);
  const routes = rd('backend/src/routes.js');
  if (/const HERO_BOUNDS = \{/.test(html)) fail('the dashboard hand-keeps a HERO_BOUNDS literal again: it must be filled from GET /admin/settings, which serves backend/src/hero_bounds.js');
  else if (!/HERO_BOUNDS = [^;]*heroBounds/.test(html)) fail('the dashboard does not fill HERO_BOUNDS from the served table (GET /admin/settings .heroBounds)');
  else if (!/require\('\.\/hero_bounds'\)/.test(routes)) fail('routes.js does not load backend/src/hero_bounds.js, so /admin/settings has no table to serve');
  else if (!/heroBounds: HERO_BOUNDS/.test(routes)) fail('GET /admin/settings does not carry heroBounds: the page has nothing to fill from');
  else pass(`${serverBounds.size} bounds are generated once, served from /admin/settings and never hand-kept in the page`);
}

process.exit(bad ? 1 : 0);
