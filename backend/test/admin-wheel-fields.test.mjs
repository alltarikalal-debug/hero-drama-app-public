// D8: the wheel's paid spins per day and max payout multiplier need dashboard
// fields, or the only way to set them is the database.
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const html = readFileSync(path.join(here, '..', 'public', 'admin', 'index.html'), 'utf8');
let failures = 0;
const check = (ok, msg) => { if (!ok) { failures += 1; console.log('FAIL ' + msg); } else { console.log('ok   ' + msg); } };

for (const [id, key] of [['lab_wheel_paid', 'wheel_paid_spins_per_day'], ['lab_wheel_mult', 'wheel_max_payout_multiplier']]) {
  check(html.includes(`id="${id}"`), `field ${id} exists`);
  check(new RegExp(`\\$\\('${id}'\\)\\.value = s\\.${key}`).test(html), `${id} is filled from ${key}`);
  check(new RegExp(`${key}: num\\('${id}'\\)`).test(html), `${id} is sent as ${key}`);
}
// Left without fields on purpose (owner decision): these two stay database-only.
check(!html.includes('ad_token_ttl_seconds'), 'ad_token_ttl_seconds has no field');
check(!html.includes('ad_min_watch_seconds'), 'ad_min_watch_seconds has no field');
console.log(failures === 0 ? '\nall checks passed' : `\n${failures} failed`);
process.exit(failures === 0 ? 0 : 1);
