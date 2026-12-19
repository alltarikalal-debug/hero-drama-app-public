// The per-episode subtitle editor, against the real routes and a real database.
//
// Boots backend/src/server.js on a throwaway MySQL database (test/lib/mysql-test-db.mjs),
// uploads a human-made Arabic SRT, then drives the editor exactly as the
// dashboard does: read the cues, fix a timing and a line, save, publish, fetch
// what the player is served, unpublish, and check the player is served nothing.
//
// It also pins the two rules the feature exists for:
//   - no track is ever generated or translated (the only way a track appears is
//     an upload; there is no generate endpoint left to call);
//   - a viewer is served a track only while it is published.
//
//   DB_HOST=127.0.0.1 DB_PORT=3306 DB_USER=hero DB_PASSWORD=... \
//   node test/subtitle-editor.mjs
import { spawn } from 'node:child_process';
import net from 'node:net';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createTestDatabase, dropTestDatabase, testDatabaseEnv } from './lib/mysql-test-db.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.join(__dirname, '..');
const ADMIN_TOKEN = 'sub-editor-admin';
const log = (...a) => console.log(a.join(' '));
let failures = 0;
function check(label, cond, detail) {
  if (cond) { log('  PASS ' + label); return true; }
  failures += 1; log('  FAIL ' + label + (detail !== undefined ? ' :: ' + JSON.stringify(detail).slice(0, 600) : ''));
  return false;
}
const freePort = () => new Promise((res, rej) => { const s = net.createServer(); s.listen(0, '127.0.0.1', () => { const p = s.address().port; s.close(() => res(p)); }); s.on('error', rej); });
const b64 = (s) => Buffer.from(s, 'utf8').toString('base64');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const AR_SRT = [
  '1', '00:00:01,120 --> 00:00:03,880', 'أنا مش خايف منك.', '',
  '2', '00:00:04,200 --> 00:00:07,450', 'البيت ده بتاعي، وأنا اللي هقرر.', '',
  '3', '00:00:08,000 --> 00:00:10,900', 'سيبها في حالها يا يلان.', '',
].join('\n');
const ZH_VTT = ['WEBVTT', '', '00:00:01.000 --> 00:00:02.500', '我不怕你。', '', '00:00:03.000 --> 00:00:05.000', '这房子是我的。', ''].join('\n');
const EN_SRT = ['1', '00:00:01,000 --> 00:00:02,500', 'I am not afraid of you.', '', '2', '00:00:03,000 --> 00:00:05,000', 'This house is mine.', '', '3', '00:00:06,000 --> 00:00:07,500', 'Leave her alone.', ''].join('\n');

const dbName = await createTestDatabase('editor');
const port = await freePort();
const BASE = `http://127.0.0.1:${port}`;
const API = BASE + '/api/v1';
let serverLog = '';
// The child gets its own environment. Two things must be true for this suite to
// be about subtitles and not about auth:
//   - NODE_ENV is development, because the server refuses to start in production
//     with AUTH_DEV_MODE on (a good refusal: dev mode makes every user
//     impersonable);
//   - no FIREBASE_PROJECT_ID, because auth.firebaseAuthMode() prefers real
//     verification over dev mode when a project is configured. On a box that
//     serves production, FIREBASE_PROJECT_ID is in the environment, and leaving
//     it there is what made this suite fail at sign-in with a made-up token.
const childEnv = {
  ...process.env,
  PORT: String(port),
  ...testDatabaseEnv(dbName),
  NODE_ENV: 'development',
  AUTH_DEV_MODE: '1',
  FIREBASE_AUTH_DEV: '1',
  ADMIN_TOKEN,
  JWT_SECRET: 'editor-jwt-secret-1234567890-abcdef',
};
delete childEnv.FIREBASE_PROJECT_ID;
delete childEnv.FIREBASE_JWKS_URL;
const child = spawn(process.execPath, [path.join(BACKEND, 'src', 'server.js')], {
  cwd: BACKEND,
  env: childEnv,
  stdio: ['ignore', 'pipe', 'pipe'],
});
child.stdout.on('data', (d) => { serverLog += d; });
child.stderr.on('data', (d) => { serverLog += d; });
async function req(method, p, { token, body, admin } = {}) {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = 'Bearer ' + token;
  if (admin) headers['X-Admin-Token'] = ADMIN_TOKEN;
  const res = await fetch(API + p, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await res.text();
  let json = null; try { json = JSON.parse(text); } catch { /* raw VTT */ }
  return { status: res.status, json, text, headers: res.headers };
}
const show = (label, r) => log(`${label}\n  -> HTTP ${r.status} ${r.text.length > 400 ? r.text.slice(0, 400) + '…' : r.text}`);

try {
  let up = false;
  for (let i = 0; i < 150; i++) { try { if ((await fetch(BASE + '/health')).ok) { up = true; break; } } catch { /* booting */ } await sleep(100); }
  if (!up) throw new Error('server did not start: ' + serverLog);
  log(`Server booted on ${BASE} (database ${dbName})`);

  await req('PATCH', '/admin/settings', { admin: true, body: { captions_enabled: true, premium_playback_mode: 'disabled' } });
  const ser = await req('POST', '/admin/series', { admin: true, body: { slug: 'editor-test', title: 'Editor Test', totalEpisodes: 1 } });
  const seriesId = ser.json?.data?.id || ser.json?.data?.series?.id;
  check('series created', !!seriesId, ser.json);
  const ep = await req('POST', '/admin/episodes', { admin: true, body: { seriesId, episodeNumber: 1, title: 'Episode 1', videoUrl: 'https://cdn.example.com/e1.mp4', durationSeconds: 60, isFree: true } });
  const epId = ep.json?.data?.id || ep.json?.data?.episode?.id;
  check('episode created', !!epId, ep.json);
  const auth = await req('POST', '/auth/firebase', { body: { idToken: 'editor-viewer-1' } });
  const tok = auth.json?.data?.tokens?.accessToken;
  // Report what the server answered instead of dying on a property read: a
  // sign-in failure here is either an environment problem (a real
  // FIREBASE_PROJECT_ID left in the environment) or a real one, and the body
  // says which.
  check('viewer signed in', !!tok, { status: auth.status, body: auth.json || auth.text.slice(0, 300) });
  if (!tok) throw new Error('cannot continue without a viewer session: ' + JSON.stringify(auth.json || auth.text).slice(0, 300));

  // 1. a human Arabic file is imported as a version, and it is live because it is the first for ar
  const arUp = await req('POST', `/admin/episodes/${epId}/subtitles`, { admin: true, body: { lang: 'ar', filename: 'ep1.ar.srt', dataBase64: b64(AR_SRT) } });
  show('POST /admin/episodes/:id/subtitles {ar}', arUp);
  const ar = arUp.json?.data || {};
  check('imported', arUp.status === 200, arUp.json);
  check('3 cues, first 00:00:01.120, last 00:00:10.900', ar.cueCount === 3 && ar.firstTimecode === '00:00:01.120' && ar.lastTimecode === '00:00:10.900', ar);
  check('first Arabic track is live', ar.isLive === true, ar.isLive);
  const trackId = ar.trackId;

  // 2. the editor reads the track back as cues
  const open = await req('GET', `/admin/episodes/${epId}/subtitles/${trackId}`, { admin: true });
  show('GET /admin/episodes/:id/subtitles/:trackId', open);
  const cues = open.json?.data?.cues || [];
  check('editor gets the episode and its video', open.json?.data?.episode?.videoUrl === 'https://cdn.example.com/e1.mp4', open.json?.data?.episode);
  check('editor gets 3 cues with ms timing', cues.length === 3 && cues[0].start === 1120 && cues[0].end === 3880, cues[0]);
  check('cue text is the file text', cues[0].text === 'أنا مش خايف منك.', cues[0].text);

  // 3. a bad cue is refused with its line number, and nothing is written
  const bad = await req('POST', `/admin/episodes/${epId}/subtitles/${trackId}/cues`, { admin: true, body: { cues: [...cues, { start: 9000, end: 8000, text: 'backwards' }] } });
  show('POST .../cues with an end before its start', bad);
  check('refused', bad.status === 400, bad.status);
  check('the refusal names the cue', /cue 4/.test(bad.json?.error?.message || ''), bad.json?.error?.message);

  // 4. fixing a timing and a line saves onto the same track and stays published
  const edited = cues.map((c, i) => (i === 0 ? { ...c, start: 1000, end: 3900 } : i === 1 ? { ...c, text: 'البيت ده بيتي، وأنا اللي هقرر.' } : c));
  const saved = await req('POST', `/admin/episodes/${epId}/subtitles/${trackId}/cues`, { admin: true, body: { cues: edited } });
  show('POST .../cues (edited)', saved);
  check('saved', saved.status === 200, saved.json);
  check('still the same track, still live', saved.json?.data?.trackId === trackId && saved.json?.data?.isLive === true, saved.json?.data);
  check('first timecode moved to 00:00:01.000', saved.json?.data?.firstTimecode === '00:00:01.000', saved.json?.data?.firstTimecode);
  const reread = await req('GET', `/admin/episodes/${epId}/subtitles/${trackId}`, { admin: true });
  check('the edited line is stored', (reread.json?.data?.cues || [])[1]?.text === 'البيت ده بيتي، وأنا اللي هقرر.', reread.json?.data?.cues?.[1]?.text);
  check('the edited timing is stored', (reread.json?.data?.cues || [])[0]?.start === 1000, reread.json?.data?.cues?.[0]?.start);

  // 5. what an entitled viewer is served while the track is published
  const play = await req('GET', `/episodes/${epId}/playback`, { token: tok });
  check('playback lists the published language', JSON.stringify(play.json?.data?.captionLanguages) === '["ar"]', play.json?.data?.captionLanguages);
  const served = await req('GET', `/episodes/${epId}/captions/ar`, { token: tok });
  check('the player gets the WebVTT', served.status === 200 && served.text.startsWith('WEBVTT'), served.text.slice(0, 60));
  check('the served bytes carry the edited line', served.text.includes('البيت ده بيتي'), served.text.slice(0, 200));

  // 6. unpublish: the row stays, the player gets nothing
  const off = await req('POST', `/admin/subtitles/${trackId}/unpublish`, { admin: true, body: {} });
  show('POST /admin/subtitles/:id/unpublish', off);
  check('unpublished', off.status === 200 && off.json?.data?.isLive === false, off.json?.data);
  const play2 = await req('GET', `/episodes/${epId}/playback`, { token: tok });
  check('playback no longer lists ar', JSON.stringify(play2.json?.data?.captionLanguages) === '[]', play2.json?.data?.captionLanguages);
  const served2 = await req('GET', `/episodes/${epId}/captions/ar`, { token: tok });
  check('the player is served nothing (404)', served2.status === 404, served2.status);
  const still = await req('GET', `/admin/episodes/${epId}/subtitles`, { admin: true });
  check('the track and its cues are still in the dashboard', (still.json?.data?.tracks || []).length === 1 && still.json.data.tracks[0].cueCount === 3, still.json?.data?.tracks);

  // 7. publish again, then export both formats
  const on = await req('POST', `/admin/subtitles/${trackId}/publish`, { admin: true, body: {} });
  check('published again', on.json?.data?.isLive === true, on.json?.data);
  const srt = await req('GET', `/admin/subtitles/${trackId}/export?format=srt`, { admin: true });
  check('SRT export is SRT', srt.status === 200 && /^1\n00:00:01,000 --> 00:00:03,900\n/.test(srt.text), srt.text.slice(0, 80));
  const vtt = await req('GET', `/admin/subtitles/${trackId}/export?format=vtt`, { admin: true });
  check('VTT export is VTT', vtt.status === 200 && vtt.text.startsWith('WEBVTT'), vtt.text.slice(0, 40));

  // 8. a second language rides the same rules
  const zhUp = await req('POST', `/admin/episodes/${epId}/subtitles`, { admin: true, body: { lang: 'zh', filename: 'ep1.zh.vtt', dataBase64: b64(ZH_VTT) } });
  check('Chinese track imported', zhUp.status === 200 && zhUp.json?.data?.cueCount === 2, zhUp.json?.data);
  const langs = await req('GET', `/episodes/${epId}/playback`, { token: tok });
  check('playback lists ar and zh', JSON.stringify(langs.json?.data?.captionLanguages) === '["ar","zh"]', langs.json?.data?.captionLanguages);
  // 9. the drift warning: a save that drops most of the cues says so
  const enUp = await req('POST', `/admin/episodes/${epId}/subtitles`, { admin: true, body: { lang: 'en', filename: 'ep1.en.srt', dataBase64: b64(EN_SRT) } });
  check('English track imported for comparison', enUp.status === 200 && enUp.json?.data?.cueCount === 3, enUp.json?.data);
  const zhTrack = zhUp.json?.data?.trackId;
  const zhOpen = await req('GET', `/admin/episodes/${epId}/subtitles/${zhTrack}`, { admin: true });
  const zhCues = zhOpen.json?.data?.cues || [];
  check('the Chinese track reads back for editing', zhCues.length === 2, zhCues.length);
  const shrunk = await req('POST', `/admin/episodes/${epId}/subtitles/${zhTrack}/cues`, { admin: true, body: { cues: [zhCues[0]] } });
  check('a save that drops most cues is still saved (warn, never block)', shrunk.status === 200, shrunk.json);
  check('and the answer warns against the English count', typeof shrunk.json?.data?.warning === 'string' && /English/.test(shrunk.json.data.warning), shrunk.json?.data);

  // 10. entitlement: a locked episode's subtitles ride behind the playback gate
  // Episode 5, not 2: the first episodes of a series are free whatever isFree
  // says (isFreeEp: isFree || episodeNumber <= free_episodes_count), and a
  // sequential-unlock rule needs episode n-1 to exist. 5 is past the free window
  // and has no previous episode in this series, so the only thing standing
  // between the viewer and the subtitles is the gate itself.
  const lockedEp = await req('POST', '/admin/episodes', { admin: true, body: { seriesId, episodeNumber: 5, title: 'Locked', videoUrl: 'https://cdn.example.com/e5.mp4', durationSeconds: 60, isFree: false, coinCost: 10 } });
  const lockedId = lockedEp.json?.data?.id || lockedEp.json?.data?.episode?.id;
  check('locked episode created', !!lockedId, lockedEp.json);
  const lockedUp = await req('POST', `/admin/episodes/${lockedId}/subtitles`, { admin: true, body: { lang: 'ar', filename: 'ep2.ar.srt', dataBase64: b64(AR_SRT) } });
  check('the locked episode has a published Arabic track', lockedUp.json?.data?.isLive === true, lockedUp.json?.data);
  const lockedPlay = await req('GET', `/episodes/${lockedId}/playback`, { token: tok });
  check('playback of a locked episode is refused', lockedPlay.status === 403, { status: lockedPlay.status, body: lockedPlay.json });
  const lockedCaps = await req('GET', `/episodes/${lockedId}/captions/ar`, { token: tok });
  check('its subtitles are refused to a viewer who has not unlocked it', lockedCaps.status === 403, { status: lockedCaps.status, body: lockedCaps.json });
  const lockedList = await req('GET', `/episodes/${lockedId}/captions`, { token: tok });
  check('and no language list leaks either', JSON.stringify(lockedList.json?.data?.languages) === '[]', lockedList.json?.data);
  const unlock = await req('POST', `/episodes/${lockedId}/unlock`, { token: tok, body: {} });
  check('the viewer unlocks it with coins', unlock.status === 200, unlock.json);
  const servedAfter = await req('GET', `/episodes/${lockedId}/captions/ar`, { token: tok });
  check('and is then served the subtitles', servedAfter.status === 200 && servedAfter.text.startsWith('WEBVTT'), { status: servedAfter.status, head: servedAfter.text.slice(0, 40) });
  const playAfter = await req('GET', `/episodes/${lockedId}/playback`, { token: tok });
  check('and playback now lists the language', JSON.stringify(playAfter.json?.data?.captionLanguages) === '["ar"]', playAfter.json?.data?.captionLanguages);

} catch (e) {
  failures += 1;
  log('SUITE ERROR: ' + (e && e.stack || e));
  if (serverLog) log('server log tail:\n' + serverLog.slice(-2000));
} finally {
  try { child.kill('SIGKILL'); } catch { /* gone */ }
  await dropTestDatabase(dbName);
  log(`\nSUMMARY: ${failures === 0 ? 'all checks passed' : failures + ' check(s) failed'}`);
  process.exit(failures === 0 ? 0 : 1);
}
