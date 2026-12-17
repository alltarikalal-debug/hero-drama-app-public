// Every poster URL the API can emit has to resolve to a file the server can
// actually serve. The posters are the app's assets (see src/paths.js), so this
// catches the failure that matters: a URL format change, a renumbered set, or a
// deploy that forgot to copy the assets into the image.
//
// Run: node test/poster-urls.mjs
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'posters-'));
process.env.DB_PATH = path.join(tmp, 'app.db');

const { seed } = require('../src/seed.js');
const { posterFile, POSTER_DIR } = require('../src/paths.js');
const { all } = require('../src/db.js');

seed();

const urls = new Set();
for (const row of all('SELECT coverImageUrl, heroImageUrl FROM series')) {
  for (const u of [row.coverImageUrl, row.heroImageUrl]) {
    if (typeof u === 'string' && u.startsWith('/posters/')) urls.add(u);
  }
}

const missing = [];
for (const u of urls) {
  const file = posterFile(u.slice('/posters/'.length));
  if (!file || !fs.existsSync(file)) missing.push(u);
}

const onDisk = fs.readdirSync(POSTER_DIR).filter((f) => /\.(jpe?g|png|webp)$/i.test(f)).length;
console.log(`poster root: ${POSTER_DIR}`);
console.log(`poster URLs emitted by the seeded catalogue: ${urls.size}`);
console.log(`poster files on disk: ${onDisk}`);
if (missing.length) {
  console.error(`MISSING ${missing.length}: ${missing.slice(0, 10).join(', ')}`);
  process.exit(1);
}
console.log('ok   every emitted poster URL resolves to a file');
fs.rmSync(tmp, { recursive: true, force: true });
