#!/usr/bin/env node
// Dry-run by default. Usage:
//   node import_library.mjs lib224.json            -> report only, writes nothing
//   BASE=https://<server> ADMIN_TOKEN=... node import_library.mjs lib224.json --apply
// Covers: NEVER taken from external URLs (user rule: only his own posters). Data only: titles, descriptions, episode counts, language, tags, poster URL.
// Pack links (Gofile/Drive) are never sent. Existing series (same title as in
// the server) are PATCHed, new ones are POSTed. Safe to re-run (matched by title).
import fs from 'node:fs';
const [file] = process.argv.slice(2); const apply = process.argv.includes('--apply');
const items = JSON.parse(fs.readFileSync(file, 'utf8'));
const BASE = (process.env.BASE || '').replace(/\/$/, ''); const TOKEN = process.env.ADMIN_TOKEN || '';
const hdr = { 'Content-Type': 'application/json', 'X-Admin-Token': TOKEN };
const isAr = (t) => /[\u0600-\u06FF]/.test(t); const isZh = (t) => /[\u4e00-\u9fff]/.test(t);
const slug = (t, n) => (t.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'series') + '-' + n;
const payload = (x, i) => ({
  slug: slug(x.title, i + 1), title: x.title, titleEn: isZh(x.title) ? undefined : x.title,
  synopsis: x.description || undefined, totalEpisodes: x.episodes, isCompleted: true,
  language: isZh(x.title) ? 'zh' : 'en', tags: [x.platform].filter(Boolean),
});
const rep = { total: items.length, episodes: items.reduce((a, x) => a + (x.episodes || 0), 0),
  noDescription: items.filter((x) => !x.description).length, noPoster: items.filter((x) => !x.poster.kind).length,
  externalPosterUrls: items.filter((x) => x.poster.kind === 'url').length, embeddedPosters: items.filter((x) => x.poster.kind === 'embedded').length };
console.log(JSON.stringify(rep, null, 1));
if (!apply) { console.log('DRY RUN: nothing sent.'); process.exit(0); }
if (!BASE || !TOKEN) { console.error('BASE and ADMIN_TOKEN required'); process.exit(1); }
const r0 = await fetch(BASE + '/api/v1/admin/series', { headers: hdr }); if (!r0.ok) { console.error('list failed', r0.status); process.exit(1); }
const existing = new Map((await r0.json()).items.map((s) => [s.title.toLowerCase(), s.id]));
let created = 0, patched = 0, failed = 0;
for (const [i, x] of items.entries()) {
  const p = payload(x, i); const id = existing.get(x.title.toLowerCase());
  const body = JSON.stringify(Object.fromEntries(Object.entries(p).filter(([, v]) => v !== undefined)));
  const res = id ? await fetch(`${BASE}/api/v1/admin/series/${id}`, { method: 'PATCH', headers: hdr, body })
                 : await fetch(`${BASE}/api/v1/admin/series`, { method: 'POST', headers: hdr, body });
  if (res.ok) id ? patched++ : created++; else { failed++; console.error('fail', x.title, res.status); }
}
console.log({ created, patched, failed });
