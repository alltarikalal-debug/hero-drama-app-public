#!/usr/bin/env node
'use strict';
/**
 * Manifest-driven import: series, episodes and subtitle tracks from R2.
 *
 * The uploader writes one manifest.json that names every file it put in the
 * bucket: each series with its catalogue number, titles, poster key, and each
 * episode with its number, video key and per-language subtitle keys. This
 * script reads that manifest and nothing else, so episode order comes from the
 * manifest and never from upload time or from the file names.
 *
 * Subtitles take the same path as a dashboard subtitle upload: the file is
 * fetched, decoded as strict UTF-8, parsed by src/captions.js subtitleReport()
 * into cues, stored as a real WebVTT track by insertUploadedTrack() with its
 * byte size, cue count and first/last/duration. Nothing is recorded as a bare
 * key, and a file the parser rejects is reported by name instead of dropped.
 *
 * A series is imported only when every file it references fetches and parses.
 * Any failure skips that whole series and is printed, so a series is never
 * imported half-built. Re-running is safe: rows are matched by id.
 *
 *   node scripts/import_manifest.js --manifest /tmp/manifest.json
 *   node scripts/import_manifest.js --manifest /tmp/manifest.json --apply
 *
 * Env it needs: the usual DB_* plus R2_PUBLIC_URL (the media base the API
 * already serves covers from), e.g. https://media.example.com.
 */
const fs = require('node:fs');
const { all, get, run } = require('../src/db');
const captions = require('../src/captions');

const argv = process.argv.slice(2);
const opt = (k, d) => { const i = argv.indexOf(k); return i >= 0 ? argv[i + 1] : d; };
const APPLY = argv.includes('--apply');
const MANIFEST = opt('--manifest', '/tmp/manifest.json');
const ONLY = opt('--series', null);
const MEDIA = String(process.env.R2_PUBLIC_URL || '').replace(/\/+$/, '');
const now = () => new Date().toISOString();
const TXTEST = argv.includes('--tx-test');
const CACHE = process.env.IMP_CACHE || '/tmp/impcache';
const crypto = require('node:crypto');
fs.mkdirSync(CACHE, { recursive: true });
const cachePath = (key) => `${CACHE}/${crypto.createHash('sha1').update(key).digest('hex')}`;
const CONC = Number(process.env.IMP_CONC || 8);

/** Map with a small concurrency window; order of results follows the input. */
async function pmap(items, fn) {
  const out = new Array(items.length); let i = 0;
  const workers = Array.from({ length: Math.min(CONC, items.length || 1) }, async () => {
    while (i < items.length) { const k = i++; out[k] = await fn(items[k], k); }
  });
  await Promise.all(workers);
  return out;
}

if (!MEDIA) { console.error('R2_PUBLIC_URL is not set; refusing to guess media URLs.'); process.exit(2); }

const slugify = (t) => String(t || '').normalize('NFKD')
  .replace(/[\u0300-\u036f]/g, '').replace(/[ıİ]/g, 'i').replace(/[şŞ]/g, 's').replace(/[ğĞ]/g, 'g')
  .toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 140) || 'series';

// The manifest carries no "original language" field, so the series language is
// taken from the subtitle languages it ships: the country's own language when
// present, else the first subtitle language. Nothing is invented beyond that.
const COUNTRY_LANG = { TR: 'tr', VN: 'vi', KR: 'ko', CN: 'zh', JP: 'ja', TH: 'th', NG: 'en', CM: 'fr', BJ: 'fr', CI: 'fr', SN: 'fr' };

async function fetchBytes(key) {
  const cp = cachePath(key);
  if (fs.existsSync(cp)) { const buf = fs.readFileSync(cp); return { ok: true, buf, url: `${MEDIA}/${key}`, bytes: buf.length, cached: true }; }
  const url = `${MEDIA}/${key}`;
  let r;
  try { r = await fetch(url); } catch (e) { return { ok: false, error: `fetch failed: ${e.message}`, url }; }
  if (!r.ok) return { ok: false, error: `HTTP ${r.status}`, url };
  const buf = Buffer.from(await r.arrayBuffer());
  fs.writeFileSync(cp, buf);
  return { ok: true, buf, url, bytes: buf.length, type: r.headers.get('content-type') || '' };
}

async function probeVideo(key) {
  const url = `${MEDIA}/${key}`;
  let r;
  try { r = await fetch(url, { method: 'GET', headers: { Range: 'bytes=0-1023' } }); } catch (e) { return { ok: false, error: e.message, url }; }
  if (!r.ok) return { ok: false, error: `HTTP ${r.status}`, url };
  const buf = Buffer.from(await r.arrayBuffer());
  return { ok: true, url, status: r.status, bytes: buf.length, type: r.headers.get('content-type') || '' };
}

async function main() {
  const manifest = JSON.parse(fs.readFileSync(MANIFEST, 'utf8'));
  const seriesList = (manifest.series || []).filter((s) => !ONLY || String(s.number) === String(ONLY));
  if (!seriesList.length) { console.error('manifest has no series'); process.exit(2); }
  console.log(`manifest ${MANIFEST}: ${seriesList.length} series, ${seriesList.reduce((n, s) => n + s.episodes.length, 0)} episodes, media base ${MEDIA}`);
  console.log(APPLY ? 'MODE: APPLY (writing)' : 'MODE: DRY RUN (nothing written)');
  if (TXTEST) {
    if (String(process.env.DB_POOL_MAX || '') !== '1') { console.error('--tx-test needs DB_POOL_MAX=1 so every statement shares one connection'); process.exit(2); }
    await run('START TRANSACTION');
    console.log('MODE: APPLY inside a transaction that is rolled back at the end');
  }

  const summary = [];
  for (const s of seriesList) {
    const sid = s.id || `series-r2-${s.number}`;
    const slug = s.slug || `${slugify(s.titleEn || s.title)}-${s.number}`;
    const failures = [];
    const videoFails = [];
    const epPlans = [];

    const flat = [];
    for (const ep of s.episodes) for (const [lang, key] of Object.entries(ep.subtitles || {})) flat.push({ ep: Number(ep.episode), lang, key });
    const parsed = await pmap(flat, async (t) => {
      const f = await fetchBytes(t.key);
      if (!f.ok) return { ...t, error: f.error };
      const dec = captions.decodeUtf8Strict(f.buf);
      if (dec.error) return { ...t, error: dec.error };
      const rep = captions.subtitleReport(dec.text);
      if (!rep.ok) return { ...t, error: rep.error };
      return { ...t, bytes: f.bytes, vtt: rep.vtt, cueCount: rep.cueCount, firstMs: rep.firstMs, lastMs: rep.lastMs,
        durationMs: rep.durationMs, format: rep.format, skippedBlocks: rep.skippedBlocks };
    });
    for (const r of parsed) if (r.error) failures.push({ episode: r.ep, lang: r.lang, file: r.key, error: r.error });
    for (const ep of s.episodes) {
      const tracks = parsed.filter((r) => !r.error && r.ep === Number(ep.episode))
        .map(({ ep: _e, key, ...t }) => ({ ...t, file: key }));
      if (!tracks.length && !s.allowMissingSubtitles) failures.push({ episode: ep.episode, lang: null, file: ep.video, error: 'episode has no parsable subtitle track' });
      epPlans.push({ episode: Number(ep.episode), videoKey: ep.video, tracks });
    }

    // Every video the manifest names must actually serve bytes before we point
    // a row at it.
    const probes = await pmap(epPlans, async (p) => ({ p, v: await probeVideo(p.videoKey) }));
    for (const { p, v } of probes) if (!v.ok) videoFails.push({ episode: p.episode, file: p.videoKey, error: v.error });

    const langs = [...new Set(epPlans.flatMap((p) => p.tracks.map((t) => t.lang)))].sort();
    const cues = epPlans.reduce((n, p) => n + p.tracks.reduce((m, t) => m + t.cueCount, 0), 0);
    const formats = [...new Set(epPlans.flatMap((p) => p.tracks.map((t) => t.format)))].sort();
    const seriesLang = COUNTRY_LANG[String(s.country || '').toUpperCase()] && langs.includes(COUNTRY_LANG[String(s.country || '').toUpperCase()])
      ? COUNTRY_LANG[String(s.country || '').toUpperCase()] : (langs[0] || null);

    const row = {
      number: s.number, id: sid, slug, title: s.title, titleEn: s.titleEn,
      country: /^[A-Z]{2}$/.test(String(s.country || '')) && s.country !== 'XX' ? s.country : null,
      countryRaw: s.country, language: seriesLang, genres: s.genres || [], castCount: (s.cast || []).length,
      poster: s.poster, episodes: epPlans.length, subtitleFiles: epPlans.reduce((n, p) => n + p.tracks.length, 0),
      langs, formats, cues, failures, videoFails,
      placeholders: s._placeholders || [],
    };

    const existing = await get('SELECT id, slug FROM series WHERE id=? OR slug=?', sid, slug);
    row.exists = !!existing;
    row.episodesInDb = existing ? (await get('SELECT COUNT(*) c FROM episodes WHERE seriesId=?', existing.id)).c : 0;

    if (failures.length || videoFails.length) {
      row.result = 'SKIPPED (not imported: files failed)';
      summary.push(row);
      printSeries(row);
      continue;
    }

    if (!APPLY && !TXTEST) { row.result = 'would import'; summary.push(row); printSeries(row); continue; }

    // ---- write ----
    const tags = JSON.stringify(s.genres || []);
    const srtCount = epPlans.reduce((n, p) => n + p.tracks.length, 0);
    const seriesCols = {
      id: sid, slug, title: s.title || s.titleEn || sid, titleEn: s.titleEn || null,
      synopsis: s.synopsis || null, tagline: s.tagline || null,
      coverImageUrl: s.poster ? `${MEDIA}/${s.poster}` : null,
      country: row.country, language: seriesLang, tags,
      sortOrder: Number(s.number) || 0,
      totalEpisodes: s.totalEpisodes !== undefined ? Number(s.totalEpisodes) : epPlans.length,
      isActive: 1, isCompleted: s.isCompleted === undefined ? 1 : Number(s.isCompleted),
      createdAt: existing ? undefined : now(),
      srtSubtitleCount: srtCount,
    };
    if (existing) {
      const sets = Object.entries(seriesCols).filter(([k, v]) => k !== 'id' && k !== 'createdAt' && v !== undefined)
        .map(([k]) => `${k}=?`).join(', ');
      const vals = Object.entries(seriesCols).filter(([k, v]) => k !== 'id' && k !== 'createdAt' && v !== undefined).map(([, v]) => v);
      await run(`UPDATE series SET ${sets} WHERE id=?`, ...vals, existing.id);
      row.result = `updated series (${existing.id})`;
    } else {
      const keys = Object.keys(seriesCols).filter((k) => seriesCols[k] !== undefined);
      await run(`INSERT INTO series(${keys.join(',')}) VALUES(${keys.map(() => '?').join(',')})`, ...keys.map((k) => seriesCols[k]));
      row.result = 'created series';
    }

    let madeEpisodes = 0; let madeTracks = 0; let keptEpisodes = 0;
    for (const p of epPlans) {
      const epId = `${s.episodeIdPrefix || `ep-r2-${s.number}`}-${String(p.episode).padStart(3, '0')}`;
      const have = await get('SELECT id FROM episodes WHERE id=?', epId);
      if (have) { keptEpisodes++; }
      else {
        await run(`INSERT INTO episodes(id,seriesId,seasonNumber,episodeNumber,title,videoUrl,isFree,publishedAt,sortOrder,viewCount,coinCost,isVipOnly,durationSeconds)
                   VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)`,
          epId, sid, 1, p.episode, null, `${MEDIA}/${p.videoKey}`, 1, null, p.episode, 0, 0, 0, null);
        madeEpisodes++;
      }
      for (const t of p.tracks) {
        const already = await get("SELECT id FROM caption_tracks WHERE episodeId=? AND lang=? AND status='ready'", epId, t.lang);
        if (already) continue;
        await captions.insertUploadedTrack({
          episodeId: epId, lang: t.lang, vtt: t.vtt, bytes: t.bytes, cueCount: t.cueCount,
          firstMs: t.firstMs, lastMs: t.lastMs, durationMs: t.durationMs, label: t.lang.toUpperCase(),
        });
        madeTracks++;
      }
    }
    row.result = `${row.result}; episodes created ${madeEpisodes}, already there ${keptEpisodes}; tracks created ${madeTracks}`;
    summary.push(row);
    printSeries(row);
  }

  if (TXTEST) {
    const ids = summary.map((r) => r.id);
    const ph = ids.map(() => '?').join(',');
    const after = await get(`SELECT COUNT(*) s, COALESCE(SUM(totalEpisodes),0) declared FROM series WHERE id IN (${ph})`, ...ids);
    const eps = await get(`SELECT COUNT(*) e, SUM(CASE WHEN videoUrl IS NOT NULL AND TRIM(videoUrl)<>'' THEN 1 ELSE 0 END) withVideo FROM episodes WHERE seriesId IN (${ph})`, ...ids);
    const tracks = await get(`SELECT COUNT(*) t, SUM(cueCount>0) withCues, SUM(status='ready') ready, SUM(isLive=1) live FROM caption_tracks WHERE episodeId IN (SELECT id FROM episodes WHERE seriesId IN (${ph}))`, ...ids);
    const order = await all(`SELECT seriesId, COUNT(*) n, MIN(episodeNumber) lo, MAX(episodeNumber) hi, COUNT(DISTINCT episodeNumber) distinctN FROM episodes WHERE seriesId IN (${ph}) GROUP BY seriesId ORDER BY seriesId`, ...ids);
    const sample = await get(`SELECT episodeId, lang, cueCount, bytes, firstMs, lastMs, durationMs, status, isLive, LEFT(vtt,60) head FROM caption_tracks WHERE episodeId IN (SELECT id FROM episodes WHERE seriesId IN (${ph})) ORDER BY episodeId, lang LIMIT 1`, ...ids);
    const epSample = await get(`SELECT id, seriesId, episodeNumber, videoUrl FROM episodes WHERE seriesId IN (${ph}) ORDER BY seriesId, episodeNumber LIMIT 1`, ...ids);
    console.log('\nTX-TEST VERIFICATION (inside the transaction, before rollback)');
    console.log(' series rows:', JSON.stringify(after));
    console.log(' episode rows:', JSON.stringify(eps));
    console.log(' caption tracks:', JSON.stringify(tracks));
    console.log(' per-series episode numbering:', JSON.stringify(order));
    console.log(' first episode:', JSON.stringify(epSample));
    console.log(' first track:', JSON.stringify(sample));
    await run('ROLLBACK');
    console.log('ROLLED BACK: nothing was written.');
  }

  const bad = summary.filter((r) => r.result.startsWith('SKIPPED'));
  console.log(`\nTOTAL series ${summary.length}: ${summary.filter((r) => !r.result.startsWith('SKIPPED')).length} ok, ${bad.length} skipped`);
  if (bad.length) {
    console.log('SKIPPED SERIES AND WHY:');
    for (const r of bad) {
      for (const f of [...r.failures, ...r.videoFails]) console.log(`  ${r.number} ${r.title}: episode ${f.episode} ${f.lang || ''} ${f.file}: ${f.error}`);
    }
  }
}

function printSeries(r) {
  const pct = (n) => `${n}`;
  console.log(`\n${r.number} ${r.title}  [${r.result}]`);
  console.log(`  id=${r.id} slug=${r.slug} country=${r.country || '(none)'} raw=${r.countryRaw} language=${r.language} sortOrder=${r.number}`);
  console.log(`  episodes=${pct(r.episodes)} subtitleFiles=${pct(r.subtitleFiles)} langs=${r.langs.join('+')} formats=${r.formats.join('+')} cues=${r.cues}`);
  console.log(`  genres=${JSON.stringify(r.genres)} cast=${r.castCount} placeholders=${JSON.stringify(r.placeholders)}`);
  if (r.exists) console.log(`  already in db: ${r.episodesInDb} episodes`);
  if (r.failures.length) console.log(`  FILE FAILURES: ${JSON.stringify(r.failures)}`);
  if (r.videoFails.length) console.log(`  VIDEO FAILURES: ${JSON.stringify(r.videoFails)}`);
}

main().then(() => process.exit(0)).catch((e) => { console.error('FAILED', e && e.stack || e); process.exit(1); });
