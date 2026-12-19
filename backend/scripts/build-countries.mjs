// Generates backend/data/countries.json (WS3).
// Codes and names come from the ICU/CLDR region data that ships with Node's
// Intl.DisplayNames, so the list is not typed by hand.
import fs from 'node:fs';

const en = new Intl.DisplayNames(['en'], { type: 'region' });
const ar = new Intl.DisplayNames(['ar'], { type: 'region' });
// Aggregates and reserved codes are not countries the app can list.
const SKIP = new Set(['ZZ', 'EU', 'EZ', 'UN', 'QO', 'XA', 'XB', 'AC', 'CP', 'DG', 'EA', 'IC', 'TA']);

const out = [];
for (let a = 65; a <= 90; a++) {
  for (let b = 65; b <= 90; b++) {
    const code = String.fromCharCode(a) + String.fromCharCode(b);
    if (SKIP.has(code)) continue;
    let name;
    try { name = en.of(code); } catch { continue; }
    if (!name || name === code) continue;
    let nameAr = null;
    try { nameAr = ar.of(code); } catch { nameAr = null; }
    if (nameAr === code) nameAr = null;
    out.push({ code, name, nameAr });
  }
}
out.sort((x, y) => x.name.localeCompare(y.name));
fs.writeFileSync(new URL('../data/countries.json', import.meta.url), JSON.stringify(out, null, 1) + '\n');
console.log('countries', out.length, JSON.stringify(out.find((c) => c.code === 'EG')));
