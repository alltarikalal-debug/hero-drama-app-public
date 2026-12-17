# WS3 → WS0 change request for `src/routes.js`

`backend/src/routes.js` is a shared file (pack rule 10), so WS3 does not edit it.
This folder holds the exact change, ready to apply:

```
git apply backend/src/features/content/patches/routes-ws3.patch
```

Measured on `ws0-on-integration` 27fe4dfb (the rebased base), all against a real
MySQL 8.0.46 server:

| | without the patch | with the patch |
|---|---|---|
| `node test/stream-content.mjs` (WS3) | 31 passed, 2 skipped | **31 passed** |
| `node test/run-tests.mjs` (base suite) | 69/69 | **69/69** |
| `node test/stream-app-contract.mjs` | 16/16 | **16/16** |

The two skipped cases are the public reads: without the patch the CMS routes sit
behind `requireAuth`, so the suite can only reach them with a token and reports
the gate as PENDING instead of pretending to pass.

## What it changes, and why each line is needed

1. **Two requires** for `features/content/publish.js` and `features/content/seo.js`.
   The publication rule and the SEO shape have exactly one definition, in the
   feature module; the catalogue queries read it from there.

2. **`seriesJson()` gains `seo` and `publishing`.** Additive only — no existing
   key is renamed, retyped or removed, which is why the contract gate still
   passes. The app can now show a series' SEO block and whether it is live.

3. **The `PUBLIC` gate gains `/locales`, `/countries`, `/faqs`, `/footer-links`
   and the regexes for `/pages/:slug` and `/series/:id/translations`.**
   Without this every CMS read is behind `requireAuth`: a store reviewer asking
   for the privacy policy, or the website asking for the FAQ, gets `401`. This
   is the line that makes the CMS public at all.

4. **The publication window is added beside the existing playability filter**
   (`PLAYABLE_SQL`, and `playableSqlFor('sr.id')` on the my-list queries), so a
   series must be both playable and inside its window to appear. Sites: the
   ranking cache, `/discover`, `/genres/:id/series`, `/search` (all three
   paths), the home shelves, `/shorts`, both `/for-you` paths, the related list,
   my-list. Plus a `publishState().visible` check in `/series/:id`,
   `/series/:id/episodes` and `/episodes/:id/playback`.

   `publishSql(alias)` expands to a parameter-free predicate:

   ```sql
   (s.isActive=1
    AND (s.publishedAt    IS NULL OR s.publishedAt=''    OR LEFT(s.publishedAt,19)   <=DATE_FORMAT(UTC_TIMESTAMP(),'%Y-%m-%dT%H:%i:%s'))
    AND (s.unpublishedAt  IS NULL OR s.unpublishedAt=''  OR LEFT(s.unpublishedAt,19) > DATE_FORMAT(UTC_TIMESTAMP(),'%Y-%m-%dT%H:%i:%s')))
   ```

   It binds no parameters, so it drops into an existing `WHERE` without
   renumbering the `?` placeholders at any call site.

## Not in the patch, but related

The admin write guard (`adminGuardBody`) refuses a nested object for any key
that is not a JSON column, so the CMS endpoints take the SEO fields **flat**
(`seoTitle`, `seoDescription`, `seoKeywords` as a comma-separated string,
`seoImageUrl`, `seoCanonical`, `seoNoindex`). No change is needed for that; it
is noted here because it shapes the request bodies.

## The dashboard shell (state at the time of writing)

`backend/public/admin/index.html` on 27fe4dfb is still a single 2364-line file
with the markup and both inline scripts, and it lists its 21 nav sections
itself: no `js/000-core.js`, no `boot.js`, nothing reads `/admin/_screens.json`.
So on that base the three WS3 screens are not loaded at all (verified in headless
Chrome: `HD.screens` empty, nav shows only the monolith's sections).

WS0's shell split is being ported to `wip/integration` as one commit with all
twenty screens, which brings `_screens.json`, `boot.js` and the HD registry, and
then these files light up unchanged. Two rules this stream follows so that lands
cleanly:

- each screen registers as `HD.register({ id, title, load })` — `title` is
  optional in the shell and it derives a label from the `id` when it is absent;
- a screen must NOT append its own nav button: the shell builds the nav from the
  registrations, so an extra append would be a duplicate entry.

`index.html` is not touched by this stream and no fallback injects sections into
the monolith.
