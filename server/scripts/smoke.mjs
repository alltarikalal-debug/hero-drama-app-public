#!/usr/bin/env node
/**
 * End-to-end smoke test against a running server (local wrangler dev or deployed).
 * Prints what each endpoint actually returned — status plus the fields that matter.
 *
 *   node scripts/smoke.mjs --url http://127.0.0.1:8787
 */
const BASE = (process.argv.includes('--url') ? process.argv[process.argv.indexOf('--url') + 1] : process.env.API_URL || 'http://127.0.0.1:8787').replace(/\/$/, '');
const API = `${BASE}/api/v1`;
let token = null;

async function call(method, p, body, extraHeaders = {}) {
  const headers = { 'Content-Type': 'application/json', ...extraHeaders };
  if (token) headers.Authorization = `Bearer ${token}`;
  const res = await fetch(p.startsWith('http') ? p : API + p, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await res.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* non-JSON (VTT) */ }
  return { status: res.status, json, text, headers: res.headers };
}

const line = (label, status, detail) => console.log(`${String(status).padEnd(4)} ${label.padEnd(52)} ${detail}`);
const j = (o) => JSON.stringify(o);

(async () => {
  console.log(`Target: ${BASE}\n`);

  // 1. auth (documented dev path: FIREBASE_AUTH_DEV=1 accepts any non-empty token)
  let r = await call('POST', '/auth/firebase', { idToken: 'smoke-user-1', deviceId: 'smoke-device' });
  token = r.json && r.json.data && r.json.data.tokens.accessToken;
  line('POST /auth/firebase', r.status, r.json ? `user.id=${r.json.data.user.id} coins=${r.json.data.user.coinBalance} accessToken=${token ? 'yes' : 'no'}` : r.text.slice(0, 120));

  // 2. catalogue: categories + discover filters (sort)
  r = await call('GET', '/categories');
  line('GET /categories', r.status, r.json ? `${r.json.data.genres.length} genres: ${r.json.data.genres.slice(0, 3).map((g) => g.slug).join(', ')}...` : r.text.slice(0, 120));

  for (const f of ['popular', 'latest', 'ranking']) {
    r = await call('GET', `/discover?filter=${f}&limit=3`);
    const s = r.json && r.json.data.series || [];
    line(`GET /discover?filter=${f}&limit=3`, r.status, s.map((x) => `${x.title}(${f === 'popular' ? x.viewCount : f === 'latest' ? x.releaseYear : x.rankScore})`).join(' | '));
  }

  r = await call('GET', '/genres/genre-romance/series?limit=3');
  line('GET /genres/genre-romance/series?limit=3', r.status, r.json ? (r.json.data.series || []).map((s) => s.title).join(' | ') : r.text.slice(0, 120));

  r = await call('GET', '/search?q=' + encodeURIComponent('CEO') + '&limit=3');
  line('GET /search?q=CEO&limit=3', r.status, r.json ? (r.json.data.series || []).map((s) => s.title).join(' | ') : r.text.slice(0, 120));

  // 3. a series + its episodes + playback + captions
  r = await call('GET', '/series/series-married-to-the-ceo');
  const seriesId = r.json && r.json.data.series.id;
  line('GET /series/series-married-to-the-ceo', r.status, r.json ? `title=${r.json.data.series.title} episodes=${r.json.data.series.totalEpisodes} resumeEpisode=${r.json.data.resumeEpisodeNumber}` : r.text.slice(0, 120));

  r = await call('GET', `/series/${seriesId}/episodes`);
  const eps = (r.json && r.json.data.episodes) || [];
  const ep = eps[0];
  line(`GET /series/:id/episodes`, r.status, `${eps.length} episodes, first=${ep && ep.id} free=${ep && ep.isFree} videoUrlInList=${ep && 'videoUrl' in ep ? ep.videoUrl : '(absent)'}`);

  r = await call('GET', `/episodes/${ep.id}/playback`);
  line(`GET /episodes/:id/playback`, r.status, r.json ? `videoUrl=${String(r.json.data.videoUrl).slice(0, 60)} qualities=${(r.json.data.qualities || []).map((q) => q.label || q.height).join('/')} captionLanguages=${j(r.json.data.captionLanguages)}` : r.text.slice(0, 160));

  r = await call('GET', `/episodes/${ep.id}/captions`);
  line(`GET /episodes/:id/captions`, r.status, r.json ? j(r.json.data.languages) : r.text.slice(0, 120));

  const capLang = r.json && r.json.data.languages && r.json.data.languages[0] && r.json.data.languages[0].lang;
  if (capLang) {
    const v = await call('GET', `/episodes/${ep.id}/captions/${capLang}`);
    line(`GET /episodes/:id/captions/${capLang}`, v.status, `${v.headers.get('content-type')} ${JSON.stringify(v.text.slice(0, 48))}`);
  }

  // 4. notifications inbox
  r = await call('GET', '/notifications');
  line('GET /notifications', r.status, r.json ? `${r.json.data.items.length} items, unread=${r.json.data.unread}, first=${r.json.data.items[0] ? r.json.data.items[0].title : '-'}` : r.text.slice(0, 120));

  // 5. rewarded ad -> coins, with the daily cap (default 5)
  const balances = [];
  for (let i = 1; i <= 6; i++) {
    r = await call('POST', '/rewards/ad', {});
    balances.push(r.json && r.json.data ? r.json.data.coins : r.text.slice(0, 40));
    line(`POST /rewards/ad (attempt ${i})`, r.status, r.json ? `granted=${r.json.data.coins} balance=${r.json.data.balance !== undefined ? r.json.data.balance : '-'}` : r.text.slice(0, 120));
  }

  // 6. coin ledger: balance + a coin-spending action (episode unlock)
  r = await call('GET', '/me/coins');
  line('GET /me/coins', r.status, r.json ? `balance=${r.json.data.balance}` : r.text.slice(0, 120));

  const locked = eps.find((e) => !e.isFree && !e.isUnlocked);
  if (locked) {
    r = await call('POST', `/episodes/${locked.id}/unlock`, {});
    line(`POST /episodes/${locked.id}/unlock`, r.status, r.json ? `coins=${j(r.json.data.coins || r.json.data)}` : r.text.slice(0, 160));
    const after = await call('GET', '/me/coins');
    line('GET /me/coins (after unlock)', after.status, after.json ? `balance=${after.json.data.balance}` : after.text.slice(0, 120));
    const again = await call('POST', `/episodes/${locked.id}/unlock`, {});
    line('POST /episodes/:id/unlock (second time)', again.status, again.json ? `alreadyUnlocked=${j(again.json.data.alreadyUnlocked || again.json.data.success)}` : again.text.slice(0, 120));
  }

  // 7. daily check-in (streak source) and rewards summary
  r = await call('GET', '/rewards');
  line('GET /rewards', r.status, r.json ? `coins=${r.json.data.coinBalance} currentDay=${r.json.data.currentDay} claimedToday=${r.json.data.claimedToday} streak=${r.json.data.currentStreak}` : r.text.slice(0, 120));
})().catch((e) => { console.error('SMOKE FAILED:', e.message); process.exit(1); });
