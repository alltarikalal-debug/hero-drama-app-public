// node scripts/seed-trial-catalogue.mjs --db <path> [--apply]
// Seeds the four offline trial series into a database as real rows, so the offline
// bundle can be generated from the database instead of hand-edited. Values come from
// the committed bundle (short-drama-mobile/assets/mock/series.json) and the episode
// files that exist in the repo, which is exactly the payload the app ships today:
// 4 series, 10 episodes, every one pointing at a local asset.
//
// Idempotent: re-running replaces the same four series and their episodes and touches
// nothing else. Without --apply it prints what it would write and exits.
import fs from 'node:fs';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';

const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i > 0 ? process.argv[i + 1] : d; };
const DB = arg('db', '');
const APPLY = process.argv.includes('--apply');
if (!DB) { console.error('need --db <path to a hero drama sqlite file>'); process.exit(2); }
if (!fs.existsSync(DB)) { console.error(`no such database: ${DB} (boot the server once with DB_PATH=${DB} to create the schema)`); process.exit(2); }

const REPO = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');
const MOCK = path.join(REPO, 'short-drama-mobile/assets/mock');
const EPS_DIR = path.join(REPO, 'short-drama-mobile/assets/episodes');

const series = JSON.parse(fs.readFileSync(path.join(MOCK, 'series.json'), 'utf8'));
const genreFile = JSON.parse(fs.readFileSync(path.join(MOCK, 'genres.json'), 'utf8'));
const homeFile = JSON.parse(fs.readFileSync(path.join(MOCK, 'home.json'), 'utf8'));
if (!Array.isArray(series) || !series.length) { console.error('series.json holds no series'); process.exit(1); }

const filesBySlug = new Map();
for (const f of fs.readdirSync(EPS_DIR)) {
  const m = /^(.+)_ep(\d+)\.mp4$/.exec(f);
  if (!m) continue;
  if (!filesBySlug.has(m[1])) filesBySlug.set(m[1], []);
  filesBySlug.get(m[1]).push({ n: Number(m[2]), file: f });
}
for (const list of filesBySlug.values()) list.sort((a, b) => a.n - b.n);

const db = new DatabaseSync(DB);
const now = new Date().toISOString();
const plan = [];
for (const s of series) {
  const slug = String(s.slug || s.id).replace(/^trial-/, '');
  const eps = filesBySlug.get(slug) || [];
  if (!eps.length) { console.error(`no local episode files for ${slug} - a series that cannot play offline is not a trial payload`); process.exit(1); }
  plan.push({ s, eps });
}
console.log(`series: ${plan.length}, episodes: ${plan.reduce((n, p) => n + p.eps.length, 0)}`);
for (const { s, eps } of plan) console.log(`  ${s.id}  ${eps.length} ep  ${eps.map((e) => e.file).join(' ')}`);
if (!APPLY) { console.log('dry run - pass --apply to write'); process.exit(0); }

const seriesCols = ['id', 'slug', 'title', 'synopsis', 'tagline', 'coverImageUrl', 'heroImageUrl', 'trailerUrl',
  'gradientStart', 'gradientEnd', 'genreId', 'releaseYear', 'totalEpisodes', 'totalSeasons', 'language',
  'dubLanguages', 'isVipOnly', 'isExclusive', 'isNew', 'isHot', 'isCompleted', 'isDubbed', 'viewCount',
  'likeCount', 'ratingAvg', 'ratingCount', 'rankScore', 'isFeatured', 'sortOrder', 'tags', 'createdAt'];
const j = (v) => JSON.stringify(v ?? null);
const b = (v) => (v ? 1 : 0);
const insSeries = db.prepare(`INSERT OR REPLACE INTO series(${seriesCols.join(',')}) VALUES (${seriesCols.map(() => '?').join(',')})`);
const insEp = db.prepare(`INSERT OR REPLACE INTO episodes(id,seriesId,seasonNumber,episodeNumber,title,description,videoUrl,thumbnailUrl,durationSeconds,isFree,coinCost,isVipOnly,publishedAt,sortOrder) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)`);
const delEp = db.prepare('DELETE FROM episodes WHERE seriesId=?');
const insGenre = db.prepare('INSERT OR REPLACE INTO genres(id,slug,name,description,iconUrl,colorHex,sortOrder) VALUES (?,?,?,?,?,?,?)');
const insSection = db.prepare('INSERT OR REPLACE INTO home_sections(id,slug,title,subtitle,sectionType,sortOrder,locale) VALUES (?,?,?,?,?,?,?)');
const insItem = db.prepare('INSERT OR REPLACE INTO home_section_items(sectionId,seriesId,sortOrder) VALUES (?,?,?)');
const delItems = db.prepare('DELETE FROM home_section_items WHERE sectionId=?');

db.exec('BEGIN');
try {
  for (const { s, eps } of plan) {
    insSeries.run(s.id, s.slug, s.title, s.synopsis ?? null, s.tagline ?? null, s.coverImageUrl ?? null,
      s.heroImageUrl ?? null, s.trailerUrl ?? null, s.gradientStart ?? null, s.gradientEnd ?? null,
      s.genreId ?? null, s.releaseYear ?? null, eps.length, s.totalSeasons ?? 1, s.language ?? 'en',
      j(s.dubLanguages ?? []), b(s.isVipOnly), b(s.isExclusive), b(s.isNew), b(s.isHot), b(s.isCompleted),
      b(s.isDubbed), s.viewCount ?? 0, s.likeCount ?? 0, s.ratingAvg ?? 0, s.ratingCount ?? 0,
      s.rankScore ?? 0, b(s.isFeatured), s.sortOrder ?? 0, j(s.tags ?? []), s.createdAt ?? now);
    delEp.run(s.id);
    eps.forEach((e, i) => {
      const num = i + 1;
      insEp.run(`${s.id}-ep${num}`, s.id, 1, num, `Episode ${num}`,
        `${s.title} - episode ${num}, bundled for offline playback.`,
        `asset:assets/episodes/${e.file}`, s.coverImageUrl ?? null, null, 1, 0, 0, now, num);
    });
  }
  // Genres and the home shelves, so /genres and /home answer with the payload's own
  // rows instead of a synthesised default. Without these two the generated bundle
  // loses sec-hero and sec-all and invents a genre list.
  (genreFile.genres || []).forEach((g, i) => {
    // Order matters: /genres sorts by sortOrder, and the payload's order is the app's
    // chip order, so the file's own order is what gets written.
    insGenre.run(g.id, g.slug ?? g.id, g.name, g.description ?? null, g.iconUrl ?? null, g.colorHex ?? null, i + 1);
  });
  for (const sec of homeFile) {
    insSection.run(sec.id, sec.slug, sec.title, sec.subtitle ?? null, sec.sectionType, sec.sortOrder ?? 0, 'en');
    delItems.run(sec.id);
    (sec.ids || []).forEach((sid, i) => insItem.run(sec.id, sid, i + 1));
  }
  db.exec('COMMIT');
} catch (e) { db.exec('ROLLBACK'); console.error('rolled back:', e.message); process.exit(1); }
const n = db.prepare('SELECT count(*) c FROM episodes').get().c;
const ng = db.prepare('SELECT count(*) c FROM genres').get().c;
const nh = db.prepare('SELECT count(*) c FROM home_sections').get().c;
const ni = db.prepare('SELECT count(*) c FROM home_section_items').get().c;
console.log(`wrote ${plan.length} series, ${n} episodes, ${ng} genres, ${nh} home sections, ${ni} shelf items into ${DB}`);
