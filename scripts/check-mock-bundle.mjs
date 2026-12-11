// node scripts/check-mock-bundle.mjs   (run from the repo root; no dependencies)
// The offline bundle in short-drama-mobile/assets/mock/ is hand-maintained: no script
// generates it and nothing else validates it, so it drifts from what the app reads
// silently and the app falls back to a built-in default that nobody chose. This check
// fails when the bundle stops carrying a value the app actually reads, so the drift is
// a red line instead of a quiet default. Keys that are deliberately absent offline are
// listed in ALLOWED with the reason, and the check prints them so the list stays honest.
import fs from 'node:fs';
const rd = (p) => fs.readFileSync(p, 'utf8');
const MOCK = 'short-drama-mobile/assets/mock/';
let bad = 0;
const fail = (m) => { bad++; console.log('FAIL ' + m); };
const pass = (m) => console.log('ok   ' + m);
const info = (m) => console.log('info ' + m);

// Deliberately absent offline, with the reason. Everything else the app reads must be
// in the bundle, because otherwise offline and remote disagree with no record of why.
const ALLOWED = new Map([
  ['ads.interstitialUnit', 'per-build ad unit id; an offline demo never requests an ad'],
  ['ads.rewardedUnit', 'per-build ad unit id; an offline demo never requests an ad'],
  ['ads.bannerUnit', 'per-build ad unit id; an offline demo never requests an ad'],
  ['push.appId', 'per-build OneSignal app id'],
  ['network.offlineTitle', 'user-facing copy the app owns; the server never sends it either'],
  ['network.offlineBody', 'user-facing copy the app owns; the server never sends it either'],
  ['network.slowTitle', 'user-facing copy the app owns; the server never sends it either'],
  ['network.slowBody', 'user-facing copy the app owns; the server never sends it either'],
  ['network.serverTitle', 'user-facing copy the app owns; the server never sends it either'],
  ['network.serverBody', 'user-facing copy the app owns; the server never sends it either'],
]);

// 1. every hero path the app reads, against the bundle's hero block
const dart = rd('short-drama-mobile/lib/core/hero_config.dart');
const alias = { arenaModes: 'arena.modes', cloudsSec: 'weather.clouds', pack: 'characters.pack', arena: 'arena' };
const appKeys = new Set();
for (const m of dart.matchAll(/_(?:int|intOr|bool|str)\(\s*(?:_sec\('(\w+)'\)|_(\w+))\s*,\s*'(\w+)'/g)) appKeys.add((m[1] || alias[m[2]] || m[2]) + '.' + m[3]);
for (const m of dart.matchAll(/_sec\('(\w+)'\)\['(\w+)'\]/g)) appKeys.add(m[1] + '.' + m[2]);
for (const k of ['weather.fog.enabled', 'arena.emotes', 'arena.fighters', 'characters.pack.moments']) appKeys.add(k);
for (const p of ['login.guestEnabled', 'login.emailEnabled', 'login.googleEnabled', 'login.appleEnabled', 'login.wechatEnabled', 'login.qqEnabled', 'login.weiboEnabled', 'login.douyinEnabled']) appKeys.add(p);
// Dynamic reads the accessor regex cannot see: cn_auth_service.dart calls
// HeroConfig.loginKey(slug(p)) for each Chinese provider, and hero_config.dart
// _coinSource(source) reads coins.sources[source] by name. A key read this way is
// as real as one written out, so it is listed here rather than left to chance.
for (const p of ['wechat', 'qq', 'weibo', 'douyin']) appKeys.add('login.' + p + 'AppId');
for (const src of ['arena', 'bubble', 'games', 'mission', 'thief']) for (const f of ['dailyCap', 'maxUnits']) appKeys.add(`coins.sources.${src}.${f}`);
for (const f of ['averageEpisodeSeconds', 'coinsPerWatchMinute', 'coinsPerStreakDay', 'dailyCap']) appKeys.add('coins.sources.arena.' + f);

const cfg = JSON.parse(rd(MOCK + 'config.json'));
const has = (o, p) => p.split('.').reduce((a, k) => (a && typeof a === 'object' && k in a ? a[k] : undefined), o) !== undefined;
const heroKeys = new Set();
const walk = (o, pre, out) => { if (o && typeof o === 'object' && !Array.isArray(o)) for (const k of Object.keys(o)) walk(o[k], pre + k + '.', out); else out.add(pre.slice(0, -1)); };
walk(cfg.hero || {}, '', heroKeys);

// What the server can send: GET /config carries the stored hero_json under `hero`, so
// every path in the full default set is a value the dashboard can set and the app can
// receive online. A path in that set that the bundle lacks is real drift: online the app
// shows what the dashboard set, offline it shows a built-in default. A path neither side
// sends is the app's own default on both, which is not drift and is reported as info.
const { heroEffective } = await import('../backend/src/hero_defaults.js');
const server = new Set();
walk(heroEffective({}), '', server);
let allowedHit = 0, appOwned = 0;
for (const k of [...appKeys].sort()) {
  if (has(cfg.hero, k)) continue;
  if (ALLOWED.has(k)) { allowedHit++; console.log('ok   ALLOWED hero ' + k + ' — ' + ALLOWED.get(k)); continue; }
  if (!server.has(k)) { appOwned++; info('app-owned default, neither side sends it: ' + k); continue; }
  fail(`hero ${k} is read by the app, the server can send it, and ${MOCK}config.json hero does not carry it`);
}
if (!bad) pass(`all ${appKeys.size} hero paths the app reads match the bundle (${allowedHit} allowed absent, ${appOwned} app-owned)`);

// 2. every top-level /config section the app reads
const acs = rd('short-drama-mobile/lib/services/app_config_service.dart');
const sections = new Set([...acs.matchAll(/data\['(\w+)'\]/g)].map((m) => m[1]));
for (const s of [...sections].sort()) if (!(s in cfg)) fail(`config section ${s} is read by app_config_service.dart but missing from ${MOCK}config.json`);
pass(`${sections.size} /config sections the app reads are present`);

// 3. rewards keys the app reads that the server sends
const rewards = JSON.parse(rd(MOCK + 'rewards.json'));
for (const k of ['wheel.paidSpinsPerDay', 'wheel.paidUsed', 'referralApplyBy']) if (!has(rewards, k)) fail(`rewards.json is missing ${k}, which GET /rewards sends and the app reads`);
pass('rewards.json carries the wheel and referral keys the server sends');

// 4. bundle integrity: every series id a home section references must exist
const series = JSON.parse(rd(MOCK + 'series.json'));
const home = JSON.parse(rd(MOCK + 'home.json'));
const ids = new Set(series.map((s) => s.id));
let dangling = 0;
for (const sec of home) for (const id of sec.ids || []) if (!ids.has(id)) { dangling++; fail(`home.json section ${sec.id || sec.title} references ${id}, which is not in series.json`); }
if (!dangling) pass(`${home.length} home sections reference only ids that exist in series.json`);

// 5. informational: hero keys the bundle carries that the server never sends. A key
// nobody reads is a claim about the product that nothing backs; this list is the input
// to deciding whether to drop it from the bundle or send it from the server.
const extra = [...heroKeys].filter((k) => !server.has(k)).sort();
info(`${extra.length} hero keys in the bundle that the server never sends:`);
for (const k of extra) info('  ' + k + (appKeys.has(k) ? '  [the app reads it]' : ''));

console.log(bad ? `\nRESULT: ${bad} problem(s)` : '\nRESULT: ALL PASS');
process.exit(bad ? 1 : 0);
