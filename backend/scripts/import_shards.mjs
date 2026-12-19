#!/usr/bin/env node
// Import curated content shards (catalog-part-*.json, 325 series / 14,735
// episodes) into the backend database. The paths are arguments, so the shards
// can live anywhere; they are not in this repository.
//
// Why this exists (R12 C1/C2): nothing in the repo read the shards. The only
// HTTP import path (POST /admin/series/:id/episodes/import) requires an
// http(s) videoUrl per episode, and every shard episode has videoUrl: "" —
// the packs are ZIPs on Gofile / Drive folders, not streamable files — so the
// shards could never be ingested at all. This importer works directly against
// the DB layer (same pattern as src/seed.js) and imports episodes as
// METADATA-ONLY rows (videoUrl NULL) until a hosting step fills real URLs.
// Metadata-only series are excluded from the public catalogues by the
// playability filter in src/routes.js; they are fully visible in admin.
//
// Honesty rules (no silent created=0):
//   - Every skipped series/episode is reported with its reason.
//   - TOP-UP ONLY on update (2026-12-18): a shard value is written only when
//     the stored one is empty or null. A value a person set in the dashboard
//     is never replaced by an import, and every skip is logged with the
//     series, the field and both values. `--force` restores the old behaviour
//     for the deliberate case where a corrected shard must overwrite a wrong
//     stored value. The failure this removes is silent; the one it adds is one
//     command away.
//   - An existing hosted videoUrl is NEVER erased by an empty shard value.
//   - Updates MERGE (C1 repair): an absent / null / empty shard field
//     never erases a stored non-empty value — for every series field and
//     for episode isFree/coinCost exactly as for hosted URLs. A partial
//     re-import can only add or correct data, never destroy it.
//   - Server-counted fields (viewCount, likeCount, ratingAvg, ratingCount)
//     are never written — they belong to real user behaviour (CONTENT-SPEC §2).
//   - releaseYear: a series with no year at source is written as 2024 with
//     releaseYearDefaulted=1 (owner ruling 2026-12-02); a source year keeps
//     the shard's own releaseYearDefaulted flag.
//
// Usage:
//   node scripts/import_shards.mjs <shard.json> [more shards...]   -> dry run, writes nothing
//   node scripts/import_shards.mjs <shard.json> [...] --apply      -> writes
// DB target: DB_PATH env or backend/data/app.db (same resolution as src/db.js).
// Safe to re-run: series are matched by slug, episodes by (series, number).
import fs from 'node:fs';
import { createRequire } from 'node:module';
import { isEmptyValue, makePickStored } from './import-policy.mjs';
const require = createRequire(import.meta.url);
const { all, get, run, tx } = require('../src/db.js');
const { uid } = require('../src/auth.js');

const args = process.argv.slice(2);
const apply = args.includes('--apply');
const force = args.includes('--force');
const files = args.filter((a) => a !== '--apply' && a !== '--force');
if (!files.length) {
  console.error('usage: node scripts/import_shards.mjs <catalog-part-N.json> [...] [--apply] [--force]');
  process.exit(1);
}

const isHttp = (u) => typeof u === 'string' && /^https?:\/\//i.test(u);
const asInt = (v, dflt = null) => { const n = parseInt(v, 10); return Number.isInteger(n) ? n : dflt; };
const now = () => new Date().toISOString();

const report = {
  mode: apply ? 'apply' : 'dry-run',
  files: [],
  seriesCreated: 0, seriesUpdated: 0, seriesSkipped: [],
  episodesCreated: 0, episodesUpdated: 0, episodesSkipped: [],
  episodesWithVideo: 0, episodesMetadataOnly: 0,
  releaseYearDefaulted: 0, srtSubtitleTotal: 0,
  genreUnmapped: [],
  // Every field the importer declined to overwrite on update: which series,
  // which field, what is stored and what the shard offered. A person's edit
  // that an import would have eaten shows up here by name.
  keptStored: [],
};

/// The top-up rule lives in import-policy.mjs so it can be tested without a
/// database; here it is bound to this run's --force flag and its report.
const pickStored = makePickStored({
  force,
  onSkip: (skip) => {
    report.keptStored.push(skip);
    console.log(`[keep] ${skip.record} ${skip.field}: stored "${skip.stored}" kept over shard "${skip.shard}"`);
  },
});

function importSeries(s) {
  const slug = typeof s.slug === 'string' ? s.slug.trim() : '';
  const title = typeof s.title === 'string' ? s.title.trim() : '';
  if (!slug || !title) {
    report.seriesSkipped.push({ slug: slug || null, title: title || null, reason: !slug ? 'missing slug' : 'missing title' });
    return;
  }
  // Shard genreId holds a genre SLUG (e.g. "revenge"), not a DB genre id.
  // Resolve it; an unmapped genre is preserved in tags (withGenreTag,
  // below) and reported — never invented as a genre row.
  let genreId = null;
  let genreUnmapped = false;
  if (s.genreId) {
    const g = get('SELECT id FROM genres WHERE slug=?', String(s.genreId));
    if (g) genreId = g.id;
    else { genreUnmapped = true; report.genreUnmapped.push({ slug, genre: String(s.genreId) }); }
  }
  // Year / SRT handling splits by path (MERGE RULE, see header): on CREATE
  // an absent year becomes 2024 + releaseYearDefaulted=1 (owner ruling);
  // on UPDATE an absent shard year keeps the stored year AND its flag —
  // a partial re-import must never rewrite a real year into a default.
  const shardYear = asInt(s.releaseYear);
  const shardYearDefaulted = shardYear === null ? null : (s.releaseYearDefaulted ? 1 : 0);
  const shardSrt = asInt(s.srtSubtitleCount);
  const shardTags = Array.isArray(s.tags) ? s.tags.map(String) : null;
  // The unmapped genre name rides in the tag list so it survives in the
  // DATA (the documented behaviour), not only in this run's report.
  const withGenreTag = (list) => {
    const out = [...list];
    if (genreUnmapped && !out.includes(String(s.genreId))) out.push(String(s.genreId));
    return out;
  };
  const provenance = {};
  if (s.sourceLink) provenance.sourceLink = String(s.sourceLink);
  if (s.gofileCode) provenance.gofileCode = String(s.gofileCode);
  if (s.sourceFolderId) provenance.sourceFolderId = String(s.sourceFolderId);

  const eps = Array.isArray(s.episodes) ? s.episodes : [];
  const existing = get('SELECT * FROM series WHERE slug=?', slug);
  let seriesId;
  if (existing) {
    seriesId = existing.id;
    let prevLinks = {};
    try { prevLinks = existing.sourceLinks ? JSON.parse(existing.sourceLinks) : {}; } catch { prevLinks = {}; }
    // TOP-UP ONLY (2026-12-18): a shard value fills an empty stored field and
    // never replaces a non-empty one. The rule this file used to apply only
    // stopped an EMPTY shard field from erasing a value; a shard that carried
    // its own title, cover or Chinese title still overwrote whatever the owner
    // had set in the dashboard, silently. `--force` restores the overwrite for
    // the deliberate correction run, and every skip is logged by name so the
    // question "which of his edits would an import have eaten" has an answer
    // in the output instead of in someone's head.
    const pick = (col, shardValue, stored) =>
        pickStored(existing.slug || seriesId, existing, col, stored !== undefined ? stored : existing[col]);
    const mGenreId = pick('genreId', genreId, existing.genreId);
    const mYearDefaulted = shardYear !== null ? shardYearDefaulted : (existing.releaseYearDefaulted ? 1 : 0);
    if (mYearDefaulted) report.releaseYearDefaulted++;
    const mSrt = shardSrt !== null ? Math.max(0, shardSrt) : (existing.srtSubtitleCount || 0);
    report.srtSubtitleTotal += mSrt;
    let storedTags = [];
    try { const t = JSON.parse(existing.tags || '[]'); if (Array.isArray(t)) storedTags = t.map(String); } catch { storedTags = []; }
    const mTags = JSON.stringify(withGenreTag(shardTags && shardTags.length ? shardTags : storedTags));
    const vTitle = pick('title', title, existing.title);
    const vSynopsis = pick('synopsis', s.synopsis || s.synopsisEn || null, existing.synopsis);
    const vCover = pick('coverImageUrl', s.coverImageUrl || null, existing.coverImageUrl);
    const vHero = pick('heroImageUrl', s.heroImageUrl || null, existing.heroImageUrl);
    const vYear = pick('releaseYear', shardYear, existing.releaseYear);
    // The defaulted flag follows the year that was actually written: a kept
    // stored year keeps its own flag, or a real year would be labelled as the
    // 2024 fallback.
    const vYearDefaulted = vYear === existing.releaseYear
        ? (existing.releaseYearDefaulted ? 1 : 0)
        : mYearDefaulted;
    const vLanguage = pick('language', s.language || null, existing.language);
    const vCompleted = pick('isCompleted', s.isCompleted === undefined ? null : (s.isCompleted ? 1 : 0), existing.isCompleted ? 1 : 0);
    const vTags = pick('tags', mTags, existing.tags);
    const vTitleAr = pick('titleAr', s.titleAr || null, existing.titleAr);
    const vTitleEn = pick('titleEn', s.titleEn || null, existing.titleEn);
    const vTitleZh = pick('titleZh', s.titleZh || null, existing.titleZh);
    const vSynAr = pick('synopsisAr', s.synopsisAr || null, existing.synopsisAr);
    const vSynEn = pick('synopsisEn', s.synopsisEn || null, existing.synopsisEn);
    const vSynZh = pick('synopsisZh', s.synopsisZh || null, existing.synopsisZh);
    run(`UPDATE series SET title=?, synopsis=?, coverImageUrl=?, heroImageUrl=?, genreId=?, releaseYear=?, releaseYearDefaulted=?,
         totalEpisodes=?, language=?, isCompleted=?, tags=?, titleAr=?, titleEn=?, titleZh=?, synopsisAr=?, synopsisEn=?, synopsisZh=?,
         srtSubtitleCount=?, sourceLinks=? WHERE id=?`,
      vTitle, vSynopsis, vCover, vHero, mGenreId,
      vYear, vYearDefaulted,
      Math.max(existing.totalEpisodes || 0, eps.length, asInt(s.totalEpisodes, 0) || 0),
      vLanguage, vCompleted, vTags,
      vTitleAr, vTitleEn, vTitleZh,
      vSynAr, vSynEn, vSynZh,
      mSrt, JSON.stringify({ ...prevLinks, ...provenance }), seriesId);
    report.seriesUpdated++;
  } else {
    // CREATE path: shard values + the documented defaults (owner ruling:
    // no year at source -> 2024, machine-marked as defaulted).
    let releaseYear = shardYear;
    let releaseYearDefaulted;
    if (releaseYear === null) { releaseYear = 2024; releaseYearDefaulted = 1; }
    else releaseYearDefaulted = shardYearDefaulted;
    if (releaseYearDefaulted) report.releaseYearDefaulted++;
    const srtSubtitleCount = shardSrt !== null ? Math.max(0, shardSrt) : 0;
    report.srtSubtitleTotal += srtSubtitleCount;
    const tags = JSON.stringify(withGenreTag(shardTags || []));
    seriesId = 'series-' + slug;
    run(`INSERT INTO series(id,slug,title,synopsis,coverImageUrl,heroImageUrl,genreId,releaseYear,releaseYearDefaulted,totalEpisodes,totalSeasons,
         language,dubLanguages,isCompleted,tags,titleAr,titleEn,titleZh,synopsisAr,synopsisEn,synopsisZh,srtSubtitleCount,sourceLinks,createdAt)
         VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`,
      seriesId, slug, title, s.synopsis || s.synopsisEn || null, s.coverImageUrl || null, s.heroImageUrl || null, genreId,
      releaseYear, releaseYearDefaulted, Math.max(eps.length, asInt(s.totalEpisodes, 0) || 0), asInt(s.totalSeasons, 1) || 1,
      s.language || 'en', '[]', s.isCompleted === false ? 0 : 1, tags,
      s.titleAr || null, s.titleEn || null, s.titleZh || null,
      s.synopsisAr || null, s.synopsisEn || null, s.synopsisZh || null,
      srtSubtitleCount, JSON.stringify(provenance), now());
    report.seriesCreated++;
  }
  const seasonId = seriesId + '-s1';
  if (!get('SELECT 1 x FROM seasons WHERE id=?', seasonId))
    run('INSERT INTO seasons(id,seriesId,seasonNumber,title,episodeCount) VALUES(?,?,?,?,?)', seasonId, seriesId, 1, 'Season 1', 0);

  for (const ep of eps) {
    const n = asInt(ep && (ep.episodeNumber ?? ep.number));
    if (n === null || n < 1) {
      report.episodesSkipped.push({ series: slug, episodeNumber: (ep && ep.episodeNumber) ?? null, reason: 'episodeNumber missing or not a positive integer' });
      continue;
    }
    const videoUrl = isHttp(ep.videoUrl) ? String(ep.videoUrl) : null;
    const ex = get('SELECT * FROM episodes WHERE seriesId=? AND episodeNumber=?', seriesId, n);
    if (ex) {
      // Never erase a hosted URL with an empty shard value.
      // The same top-up rule as the series: an episode's title, description,
      // video, thumbnail, duration, free flag and coin price are the owner's
      // once he has set them. A coin price is money, and a silent revert of one
      // is worse than a series title's.
      const epLabel = ex.id || `${seriesId} ep ${n}`;
      const finalUrl = pickStored(epLabel, ex, 'videoUrl', isHttp(videoUrl) ? videoUrl : null);
      const vEpTitle = pickStored(epLabel, ex, 'title', ep.title || null);
      const vEpDesc = pickStored(epLabel, ex, 'description', ep.description || null);
      const vEpThumb = pickStored(epLabel, ex, 'thumbnailUrl', isHttp(ep.thumbnailUrl) ? ep.thumbnailUrl : null);
      const vEpDur = pickStored(epLabel, ex, 'durationSeconds', asInt(ep.durationSeconds));
      const vEpFree = pickStored(epLabel, ex, 'isFree', ep.isFree === undefined ? null : (ep.isFree ? 1 : 0));
      const parsedCost = asInt(ep.coinCost);
      const vEpCost = pickStored(epLabel, ex, 'coinCost', parsedCost === null ? null : Math.max(0, parsedCost));
      run('UPDATE episodes SET title=?, description=?, videoUrl=?, thumbnailUrl=?, durationSeconds=?, isFree=?, coinCost=?, seasonId=? WHERE id=?',
        vEpTitle ?? ex.title ?? ('Episode ' + n), vEpDesc, finalUrl, vEpThumb, vEpDur,
        vEpFree ?? (ex.isFree ? 1 : 0), vEpCost ?? (ex.coinCost ?? 0), seasonId, ex.id);
      report.episodesUpdated++;
      if (finalUrl) report.episodesWithVideo++; else report.episodesMetadataOnly++;
    } else {
      const free = ep.isFree === undefined ? (n <= 3 ? 1 : 0) : (ep.isFree ? 1 : 0);
      const cost = Math.max(0, asInt(ep.coinCost, free ? 0 : 10) || 0);
      run(`INSERT INTO episodes(id,seriesId,seasonId,seasonNumber,episodeNumber,title,description,videoUrl,thumbnailUrl,durationSeconds,isFree,coinCost,isVipOnly,publishedAt,viewCount,sortOrder)
           VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`,
        uid(), seriesId, seasonId, asInt(ep.seasonNumber, 1) || 1, n, ep.title || ('Episode ' + n), ep.description || null,
        videoUrl, isHttp(ep.thumbnailUrl) ? ep.thumbnailUrl : null, asInt(ep.durationSeconds),
        free, cost, ep.isVipOnly ? 1 : 0, now(), 0, n);
      report.episodesCreated++;
      if (videoUrl) report.episodesWithVideo++; else report.episodesMetadataOnly++;
    }
    if (Array.isArray(ep.dubs)) {
      const epRow = get('SELECT id FROM episodes WHERE seriesId=? AND episodeNumber=?', seriesId, n);
      for (const d of ep.dubs) {
        if (d && d.lang && isHttp(d.videoUrl))
          run('INSERT OR REPLACE INTO episode_dubs(id,episodeId,lang,videoUrl) VALUES(?,?,?,?)', uid(), epRow.id, String(d.lang), String(d.videoUrl));
      }
    }
  }
  const cnt = get('SELECT COUNT(*) c FROM episodes WHERE seriesId=?', seriesId).c;
  run('UPDATE seasons SET episodeCount=? WHERE id=?', cnt, seasonId);
}

const ROLLBACK = Symbol('dry-run rollback');
try {
  tx(() => {
    for (const f of files) {
      const parsed = JSON.parse(fs.readFileSync(f, 'utf8'));
      const list = Array.isArray(parsed) ? parsed : parsed.series;
      if (!Array.isArray(list)) throw new Error(`${f}: expected a { "series": [...] } shard or a bare array`);
      report.files.push({ file: f, series: list.length, episodes: list.reduce((a, s) => a + (Array.isArray(s.episodes) ? s.episodes.length : 0), 0) });
      for (const s of list) importSeries(s);
    }
    if (!apply) throw ROLLBACK;
  });
} catch (e) {
  if (e !== ROLLBACK) { console.error('IMPORT FAILED:', e.message); process.exit(1); }
}
report.genreUnmappedCount = report.genreUnmapped.length;
console.log(JSON.stringify(report, null, 1));
console.log(apply
  ? `[import_shards] applied: series +${report.seriesCreated} created / ${report.seriesUpdated} updated / ${report.seriesSkipped.length} skipped; episodes +${report.episodesCreated} / ${report.episodesUpdated} updated / ${report.episodesSkipped.length} skipped (${report.episodesWithVideo} with video, ${report.episodesMetadataOnly} metadata-only)`
  : '[import_shards] DRY RUN: nothing was written. Re-run with --apply to write the changes above.');
