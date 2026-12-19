#!/usr/bin/env node
/**
 * import-site-catalog.mjs — the owner's 82-series catalogue into the database.
 *
 * The source is data/site-catalog.json, generated once from the catalog.js in
 * the design he sent (data/site-posters/ holds the 82 posters, original file
 * names untouched). Run it on the server after the app is up:
 *
 *   node scripts/import-site-catalog.mjs             # report only, writes nothing
 *   node scripts/import-site-catalog.mjs --apply     # posters to storage + series rows
 *
 * What it does, per series:
 *   1. uploads the poster through the media service, under posters/<original
 *      name>, so it gets the same 320/720/1600 webp derivatives the app uses;
 *   2. writes ONE series row: Chinese (or Korean) title in `title`, `titleZh`
 *      when the title is Chinese, `titleEn` from the file, country CN/KR,
 *      totalEpisodes, language, and coverImageUrl pointing at that poster.
 *
 * What it deliberately does NOT do: create episodes. The catalogue carries
 * episode COUNTS, not video, and an episode row pointing at nothing is a series
 * the app offers and then cannot play. When he uploads real episodes, those
 * series start working with no change here.
 *
 * Re-running is safe: a series already in the database (same slug, or same
 * Chinese/Korean title) is updated in place, never duplicated, and a poster
 * that is already stored is reused instead of uploaded again.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);

const here = path.dirname(fileURLToPath(import.meta.url));
const backend = path.resolve(here, '..');

const args = process.argv.slice(2);
const apply = args.includes('--apply');
const opt = (name, dflt) => { const i = args.indexOf(name); return i >= 0 && args[i + 1] ? args[i + 1] : dflt; };
const catalogPath = opt('--catalog', path.join(backend, 'data', 'site-catalog.json'));
const posterDir = opt('--posters', path.join(backend, 'data', 'site-posters'));
const dir = opt('--dir', 'posters');

if (!process.env.DB_HOST && !process.env.DB_SOCKET_PATH) {
  console.error('DB_HOST (or DB_SOCKET_PATH) is required: this script writes to the real database.');
  process.exit(1);
}

const settings = require(path.join(backend, 'src/settings.js'));
const db = require(path.join(backend, 'src/db.js'));
const media = require(path.join(backend, 'src/features/media/service.js'));
const { mediaUrl } = require(path.join(backend, 'src/mediaUrl.js'));

const CJK = /[\u3400-\u9FFF]/;
const HANGUL = /[\uAC00-\uD7AF]/;

function slugify(s) {
  return String(s || '')
    .toLowerCase()
    .replace(/[’'"]/g, '')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 90);
}

async function main() {
  const items = JSON.parse(fs.readFileSync(catalogPath, 'utf8'));
  await db.assertReachable();
  await require(path.join(backend, 'src/migrate.js')).runMigrations(db);
  await settings.load();

  const provider = settings.getSetting('media_provider');
  const report = { total: items.length, created: 0, updated: 0, skipped: 0, postersUploaded: 0, postersReused: 0, missingPosters: [], errors: [] };
  const now = new Date().toISOString();

  for (const item of items) {
    const title = String(item.title || '').trim();
    const titleEn = String(item.englishTitle || '').trim();
    if (!title) { report.skipped++; continue; }
    const isZh = CJK.test(title);
    const isKo = HANGUL.test(title);
    const country = item.category === 'korean' ? 'KR' : 'CN';
    const language = isKo ? 'ko' : isZh ? 'zh' : 'en';

    // Match an existing row: same slug, or the same title in any of the three
    // title columns. That keeps a re-run idempotent AND stops a library row that
    // already carries this Chinese title from being duplicated.
    let slug = slugify(titleEn) || `series-${item.sourceId}`;
    let existing = await db.get('SELECT id, slug FROM series WHERE slug=?', slug);
    if (!existing) existing = await db.get('SELECT id, slug FROM series WHERE title=? OR titleZh=? OR titleEn=? LIMIT 1', title, title, titleEn || title);
    if (existing) slug = existing.slug;

    const posterName = item.poster;
    let coverImageUrl = null;
    const posterPath = path.join(posterDir, posterName);
    if (posterName && fs.existsSync(posterPath)) {
      if (apply) {
        try {
          const asset = await media.createFromBuffer({
            fileName: posterName,
            dir,
            buffer: fs.readFileSync(posterPath),
            mime: 'image/jpeg',
            uploadedBy: 'import-site-catalog',
            overwrite: false,
          });
          coverImageUrl = mediaUrl(asset);
          report.postersUploaded++;
        } catch (e) {
          if (e.code === 'DUPLICATE' && e.detail && e.detail.storagePath) {
            coverImageUrl = mediaUrl(e.detail.storagePath);
            report.postersReused++;
          } else {
            report.errors.push(`${title}: poster upload failed: ${e.message}`);
          }
        }
      }
    } else {
      report.missingPosters.push(posterName || title);
    }

    // A row may not advertise episodes the database cannot show. This path
    // created 82 series-site-* cards carrying the source's episodeCount with no
    // episode rows behind them (found 19 Dec). Refuse rather than publish a
    // promise: no rows, no card; and never a claim above the rows that exist.
    const claimed = Number(item.episodeCount) || 0;
    const realRows = existing
      ? Number((await db.get('SELECT COUNT(*) c FROM episodes WHERE seriesId=?', existing.id)).c) || 0
      : 0;
    if (!realRows) {
      (report.refused = report.refused || []).push({ slug, reason: 'no episode rows in the database - not created and not activated' });
      continue;
    }
    if (claimed > realRows) {
      (report.refused = report.refused || []).push({ slug, reason: 'source claims ' + claimed + ' episodes but only ' + realRows + ' row(s) exist - refused' });
      continue;
    }

    if (!apply) continue;

    const fields = {
      title,
      titleZh: isZh ? title : null,
      titleEn: titleEn || null,
      country,
      language,
      totalEpisodes: realRows,
      isCompleted: 1,
      isActive: 1,
      coverImageUrl,
    };
    if (existing) {
      // Only fill what is empty or what this import owns. A title the operator
      // edited in the dashboard is left alone.
      const sets = ['country=?', 'totalEpisodes=?', 'isActive=1'];
      const params = [country, fields.totalEpisodes];
      if (coverImageUrl) { sets.push('coverImageUrl=?'); params.push(coverImageUrl); }
      const row = await db.get('SELECT titleEn, titleZh, language FROM series WHERE id=?', existing.id);
      if (!row.titleEn && titleEn) { sets.push('titleEn=?'); params.push(titleEn); }
      if (!row.titleZh && isZh) { sets.push('titleZh=?'); params.push(title); }
      if (!row.language) { sets.push('language=?'); params.push(language); }
      await db.run(`UPDATE series SET ${sets.join(', ')} WHERE id=?`, ...params, existing.id);
      report.updated++;
    } else {
      const id = `series-site-${item.sourceId}`;
      const cols = ['id', 'slug', 'title', 'titleZh', 'titleEn', 'country', 'language', 'totalEpisodes', 'isCompleted', 'isActive', 'coverImageUrl', 'createdAt'];
      await db.run(
        `INSERT INTO series(${cols.join(',')}) VALUES(${cols.map(() => '?').join(',')})`,
        id, slug, fields.title, fields.titleZh, fields.titleEn, fields.country, fields.language,
        fields.totalEpisodes, 1, 1, fields.coverImageUrl, now,
      );
      report.created++;
    }
  }

  // The catalogue version stamp is what the app's ranking cache watches; a bulk
  // import that skips it leaves stale ordering for up to a minute.
  if (apply && (report.created || report.updated)) {
    await db.run("INSERT INTO meta(`key`,`value`) VALUES('catalogue_version',?) ON DUPLICATE KEY UPDATE `value`=VALUES(`value`)", `${Date.now()}:import`);
  }

  console.log(JSON.stringify({ provider, applied: apply, ...report }, null, 2));
  if (!apply) console.log('DRY RUN: nothing written. Re-run with --apply.');
  await db.close?.();
}

main().catch((e) => { console.error(e); process.exit(1); });
