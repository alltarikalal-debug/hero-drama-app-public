// The server's accessory prices must be the app's accessory prices.
//
// POST /accessories/purchase charges the server's own catalogue
// (src/accessory_prices.js). That table is a copy of what the app ships in
// short-drama-mobile/assets/config/accessories.json, and a copy can drift: an
// item added to the app with no server row is unsellable (404), and an item
// whose price moved in one place only is charged the wrong number.
//
// So this compares the two, in both directions, on id, slot and price. It needs
// no server and no database: it is a file comparison with an opinion.
//
//   node test/accessory-prices.mjs   -> exit 0 when the two agree
//
// It fails loudly when either side is empty, because "no differences" between
// two empty lists is the shape of a check that cannot fail.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const { CATALOGUE, priceOf } = require('../src/accessory_prices.js');

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const APP_JSON = path.join(__dirname, '..', '..', 'short-drama-mobile', 'assets', 'config', 'accessories.json');

const failures = [];
const fail = (m) => { failures.push(m); console.log(`FAIL ${m}`); };

if (!fs.existsSync(APP_JSON)) {
  console.log(`::error::the app's accessory catalogue is not at ${APP_JSON}. The comparison cannot run, so it does not pass.`);
  process.exit(1);
}
const app = JSON.parse(fs.readFileSync(APP_JSON, 'utf8'));
const appRows = Array.isArray(app.catalog) ? app.catalog : [];
const serverIds = Object.keys(CATALOGUE);

console.log(`app catalogue: ${appRows.length} item(s) at ${path.relative(process.cwd(), APP_JSON)}`);
console.log(`server table:  ${serverIds.length} item(s) in src/accessory_prices.js`);

if (appRows.length === 0) fail('the app catalogue is empty: an empty list agrees with nothing, so this check would pass for the wrong reason');
if (serverIds.length === 0) fail('the server table is empty: nothing could be sold, and this check would pass for the wrong reason');

const byId = new Map();
for (const row of appRows) {
  const id = String(row && row.id || '');
  if (!id) { fail('an app catalogue row has no id'); continue; }
  if (byId.has(id)) fail(`the app catalogue lists '${id}' twice`);
  byId.set(id, row);
}

// Every item the app sells needs a server row at the same price and slot.
for (const [id, row] of byId) {
  if (!Object.prototype.hasOwnProperty.call(CATALOGUE, id)) {
    fail(`'${id}' is in the app catalogue at ${row.coins} coins but has no server row, so buying it answers 404 UNKNOWN_ITEM`);
    continue;
  }
  const s = CATALOGUE[id];
  if (s.coins !== row.coins) fail(`'${id}' costs ${row.coins} in the app and ${s.coins} on the server`);
  if (s.slot !== row.slot) fail(`'${id}' sits in slot '${row.slot}' in the app and '${s.slot}' on the server`);
}

// And the other direction: a server row the app never offers is a price nobody
// can see, which is how the two drift apart without anyone noticing.
for (const id of serverIds) {
  if (!byId.has(id)) fail(`'${id}' is priced on the server but is not in the app catalogue, so nothing can buy it and its price is unowned`);
}

// The lookup the endpoint actually calls, so a broken priceOf cannot hide
// behind a correct table.
for (const [id, row] of byId) {
  if (priceOf(id) !== row.coins) fail(`priceOf('${id}') returned ${priceOf(id)}, the catalogue says ${row.coins}`);
}
if (priceOf('no-such-item') !== null) fail(`priceOf('no-such-item') returned ${priceOf('no-such-item')}, expected null`);

if (failures.length) {
  console.log('');
  console.log(`::error::the app catalogue and the server price table disagree in ${failures.length} place(s). The server is what a purchase is charged, so fix both sides in the same commit.`);
  process.exit(1);
}
console.log('');
console.log(`PASS ${byId.size} item(s): the app's catalogue and the server's price table agree on every id, slot and price.`);
