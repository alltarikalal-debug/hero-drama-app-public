// Suite 10: coin bubble notification foundation (parked). Runs the job in-process on a temp DB with a pinned clock.
import os from 'node:os'; import path from 'node:path'; import fs from 'node:fs'; import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'bubble-')); process.env.DB_PATH = path.join(tmp, 'a.db');
const db = require('../src/db'); const settings = require('../src/settings'); const routes = require('../src/routes');
let fail = 0; const t = (n, f) => { try { f(); console.log('PASS ' + n); } catch (e) { fail++; console.log('FAIL ' + n + ' -- ' + e.message); } };
const eq = (a, b, m) => { if (a !== b) throw new Error(`${m}: expected ${b}, got ${a}`); };
const RealDate = Date; const pin = (h, m) => { const base = new RealDate(); const fixed = new RealDate(base.getFullYear(), base.getMonth(), base.getDate(), h, m, 0).getTime(); globalThis.Date = class extends RealDate { constructor(...a) { a.length ? super(...a) : super(fixed); } static now() { return fixed; } }; };
const unpin = () => { globalThis.Date = RealDate; };
const at = (h, m = 0) => { const n = new RealDate(); return new RealDate(n.getFullYear(), n.getMonth(), n.getDate(), h, m).toISOString(); };
const mk = (id, seen) => { db.run('INSERT INTO users(id,firebaseUid,createdAt,updatedAt) VALUES(?,?,?,?)', id, 'f-' + id, at(0), seen); };
const rows = () => { try { return db.all('SELECT userId,status FROM bubble_notifications ORDER BY userId'); } catch { return null; } };
mk('away', at(5)); mk('recent', at(11, 30)); // 12:00 slot, quiet window starts 09:00
t('flag off by default: job does not run, no table, no rows', () => { pin(12, 2); const r = routes.runBubbleNotifyJob(); unpin(); eq(r.ran, false, 'ran'); eq(rows(), null, 'table must not exist'); });
settings.updateSettings({ hero_json: JSON.stringify({ bubbleNotify: { enabled: true } }) });
t('flag on, inside slot start window: away user due, recent user suppressed', () => { pin(12, 2); const r = routes.runBubbleNotifyJob(); unpin(); eq(r.ran, true, 'ran'); const x = rows(); eq(x.length, 2, 'rows'); eq(x.find((y) => y.userId === 'away').status, 'due', 'away'); eq(x.find((y) => y.userId === 'recent').status, 'suppressed', 'recent'); });
t('idempotent: second tick in the same slot adds nothing', () => { pin(12, 9); routes.runBubbleNotifyJob(); unpin(); eq(rows().length, 2, 'rows'); });
t('late tick (more than 15 min after the slot start) does nothing', () => { pin(18, 40); const r = routes.runBubbleNotifyJob(); unpin(); eq(r.ran, false, 'ran'); eq(rows().length, 2, 'rows'); });
t('next slot (18:00) records a fresh row per user', () => { pin(18, 3); routes.runBubbleNotifyJob(); unpin(); eq(rows().length, 4, 'rows'); });
settings.updateSettings({ hero_json: '{}' });
t('flag back off: nothing new is written', () => { pin(0, 1); const r = routes.runBubbleNotifyJob(); unpin(); eq(r.ran, false, 'ran'); eq(rows().length, 4, 'rows'); });
fs.rmSync(tmp, { recursive: true, force: true }); console.log(fail ? 'FAILED ' + fail : 'ALL PASS'); process.exit(fail ? 1 : 0);
