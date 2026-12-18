'use strict';
/**
 * WS3 — content & CMS.
 *
 * What the owner can change without a developer:
 *   - publication windows on a series (isActive / publishedAt / unpublishedAt)
 *   - SEO fields on a series and on a CMS page
 *   - CMS pages (privacy, terms, blog, about...), the footer links, the FAQs
 *   - translations for every language beyond Arabic and English
 *
 * Public routes: GET /pages/:slug, /faqs, /footer-links, /locales, /countries,
 * /series/:id/translations. Admin routes live under /admin/... and are gated by
 * the same X-Admin-Token gate as the legacy admin chain (WS1 replaces that gate
 * with staff sessions; these routes inherit whatever that gate becomes).
 *
 * GET /legal is NOT reimplemented here: the legacy handler keeps answering with
 * the old {values, pages} shape, and the feature router runs after it, so this
 * module can never shadow it.
 */
const auth = require('../../auth');
const { all, get, run } = require('../../db');
const { httpError } = require('../../http');
const { normalizeInstant, publishState } = require('./publish');
const { parseSeo, seoColumns, pickSeoInput } = require('./seo');
const translations = require('./translations');

const nowIso = () => new Date().toISOString();
/** Every handler returns true: the feature router treats anything else as "not handled". */
const wrap = (fn) => async (ctx) => { await fn(ctx); return true; };

function str(v, field, max, opts = {}) {
  const s = v === null || v === undefined ? '' : String(v).trim();
  if (opts.required && !s) throw httpError(400, 'VALIDATION', `${field} is required`);
  if (max && s.length > max) throw httpError(400, 'VALIDATION', `${field} is longer than ${max} characters`);
  return s;
}
function intOr(v, field, dflt) {
  if (v === undefined || v === null || v === '') return dflt;
  const n = Number(v);
  if (!Number.isInteger(n)) throw httpError(400, 'VALIDATION', `${field} must be an integer`);
  return n;
}
const flagOr = (v, dflt) => (v === undefined ? dflt : (v ? 1 : 0));
const SLUG = /^[a-z0-9][a-z0-9-]{0,120}$/;

async function assertLocale(code, field = 'locale') {
  const s = str(code, field, 10).toLowerCase();
  if (!s) throw httpError(400, 'VALIDATION', `${field} is required`);
  const row = await get('SELECT code FROM locales WHERE code=? AND isActive=1', s);
  if (!row) throw httpError(400, 'VALIDATION', `${field} "${s}" is not an enabled locale`);
  return row.code;
}

/* ------------------------------------------------------------------ shapes */

function pageJson(p) {
  return {
    id: p.id, slug: p.slug, title: p.title, body: p.body, locale: p.locale,
    isActive: Number(p.isActive) === 1, sortOrder: p.sortOrder, seo: parseSeo(p),
    createdAt: p.createdAt, updatedAt: p.updatedAt,
  };
}
/** Public FAQ shape is {q, a, sortOrder}; id/locale are additive. */
function faqJson(f) {
  return { id: f.id, q: f.question, a: f.answer, locale: f.locale, sortOrder: f.sortOrder, isActive: Number(f.isActive) === 1 };
}
function footerJson(l) {
  return { id: l.id, label: l.label, url: l.url, section: l.section, locale: l.locale, sortOrder: l.sortOrder, isActive: Number(l.isActive) === 1 };
}
function translationJson(t) {
  return { id: t.id, entity: t.entity, entityId: t.entityId, field: t.field, locale: t.locale, value: t.value, updatedAt: t.updatedAt };
}
function contentSeriesJson(s) {
  return {
    id: s.id, slug: s.slug, title: s.title, titleAr: s.titleAr || null, titleEn: s.titleEn || null,
    synopsisAr: s.synopsisAr || null, synopsisEn: s.synopsisEn || null,
    coverImageUrl: s.coverImageUrl || null, genreId: s.genreId || null, totalEpisodes: s.totalEpisodes,
    isActive: Number(s.isActive) === 1, publishedAt: s.publishedAt || null, unpublishedAt: s.unpublishedAt || null,
    state: publishState(s), seo: parseSeo(s),
  };
}

/* ------------------------------------------------------------- registration */

module.exports = {
  id: 'content',
  register({ app, admin }) {
    /* ------------------------------------------------------------ public */

    // A page the operator has hidden is a 404 for the app, exactly like a page
    // that was never written: the CMS switch is the only thing the app sees.
    app.get('/pages/:slug', wrap(async ({ res, url, ok: done, err: fail, params }) => {
      const slug = String(params.slug || '').trim().toLowerCase();
      if (!slug) return fail(res, 400, 'VALIDATION', 'slug is required');
      const want = String(url.searchParams.get('locale') || '').trim().toLowerCase();
      const rows = await all('SELECT * FROM pages WHERE slug=? AND isActive=1 ORDER BY sortOrder, locale', slug);
      if (!rows.length) return fail(res, 404, 'NOT_FOUND', 'Page not found');
      const def = await translations.defaultLocale();
      // Only the language that was asked for, or the default language, may
      // answer: serving a third language instead would show an Arabic reader
      // an English policy because the Arabic one is unpublished.
      const row = rows.find((r) => r.locale === want) || rows.find((r) => r.locale === def);
      if (!row) return fail(res, 404, 'NOT_FOUND', 'Page not found');
      return done(res, {
        page: { slug: row.slug, title: row.title, body: row.body, locale: row.locale, seo: parseSeo(row), updatedAt: row.updatedAt },
      });
    }));

    app.get('/faqs', wrap(async ({ res, url, ok: done }) => {
      const def = await translations.defaultLocale();
      const want = String(url.searchParams.get('locale') || def).trim().toLowerCase();
      let rows = await all('SELECT * FROM faqs WHERE isActive=1 AND locale=? ORDER BY sortOrder, createdAt', want);
      if (!rows.length && want !== def) {
        rows = await all('SELECT * FROM faqs WHERE isActive=1 AND locale=? ORDER BY sortOrder, createdAt', def);
      }
      return done(res, { items: rows.map(faqJson) });
    }));

    app.get('/footer-links', wrap(async ({ res, url, ok: done }) => {
      const def = await translations.defaultLocale();
      const want = String(url.searchParams.get('locale') || def).trim().toLowerCase();
      let rows = await all('SELECT * FROM footer_links WHERE isActive=1 AND locale=? ORDER BY section, sortOrder', want);
      if (!rows.length && want !== def) {
        rows = await all('SELECT * FROM footer_links WHERE isActive=1 AND locale=? ORDER BY section, sortOrder', def);
      }
      return done(res, { items: rows.map(footerJson) });
    }));

    app.get('/locales', wrap(async ({ res, ok: done }) => {
      const rows = await all('SELECT * FROM locales WHERE isActive=1 ORDER BY sortOrder, code');
      const def = (rows.find((r) => Number(r.isDefault) === 1) || {}).code || 'ar';
      return done(res, { items: rows.map((r) => ({ code: r.code, name: r.name, dir: r.dir || 'ltr', default: r.code === def })) });
    }));

    app.get('/countries', wrap(async ({ res, ok: done }) => {
      const rows = await all('SELECT * FROM countries WHERE isActive=1 ORDER BY name');
      return done(res, { items: rows.map((c) => ({ code: c.code, name: c.name, nameAr: c.nameAr || null })) });
    }));

    // Text of one series in any language, with an explicit fallback source.
    app.get('/series/:id/translations', wrap(async ({ res, url, ok: done, err: fail, params }) => {
      const row = await get('SELECT * FROM series WHERE id=? OR slug=?', params.id, params.id);
      if (!row) return fail(res, 404, 'NOT_FOUND', 'Series not found');
      const locale = String(url.searchParams.get('locale') || '').trim().toLowerCase();
      const resolved = await translations.resolveAll({ entity: 'series', entityId: row.id, locale, row });
      return done(res, resolved);
    }));

    /* -------------------------------------------------------------- pages */

    admin.get('/pages', wrap(async ({ res, url, ok: done }) => {
      const slug = String(url.searchParams.get('slug') || '').trim().toLowerCase();
      const rows = slug
        ? await all('SELECT * FROM pages WHERE slug=? ORDER BY locale', slug)
        : await all('SELECT * FROM pages ORDER BY slug, locale');
      return done(res, { items: rows.map(pageJson) });
    }));

    admin.post('/pages', wrap(async ({ res, body, ok: done }) => {
      const slug = str(body.slug, 'slug', 191, { required: true }).toLowerCase();
      if (!SLUG.test(slug)) throw httpError(400, 'VALIDATION', 'slug must be lowercase letters, digits and hyphens');
      const locale = await assertLocale(body.locale === undefined ? await translations.defaultLocale() : body.locale);
      const title = str(body.title, 'title', 255, { required: true });
      if (await get('SELECT id FROM pages WHERE slug=? AND locale=?', slug, locale)) {
        throw httpError(409, 'CONFLICT', `A page "${slug}" already exists in ${locale}`);
      }
      const t = nowIso();
      const cols = {
        id: await auth.uid(), slug, locale, title,
        body: str(body.body, 'body', 1000000) || null,
        isActive: flagOr(body.isActive, 1),
        sortOrder: intOr(body.sortOrder, 'sortOrder', 0),
        ...seoColumns(pickSeoInput(body)),
        createdAt: t, updatedAt: t,
      };
      const keys = Object.keys(cols);
      await run(`INSERT INTO pages(${keys.join(',')}) VALUES(${keys.map(() => '?').join(',')})`, ...keys.map((k) => cols[k]));
      return done(res, { page: pageJson(await get('SELECT * FROM pages WHERE id=?', cols.id)) }, 201);
    }));

    admin.patch('/pages/:id', wrap(async ({ res, body, ok: done, err: fail, params }) => {
      const row = await get('SELECT * FROM pages WHERE id=?', params.id);
      if (!row) return fail(res, 404, 'NOT_FOUND', 'Page not found');
      const cols = {};
      if (body.slug !== undefined) {
        const slug = str(body.slug, 'slug', 191, { required: true }).toLowerCase();
        if (!SLUG.test(slug)) throw httpError(400, 'VALIDATION', 'slug must be lowercase letters, digits and hyphens');
        cols.slug = slug;
      }
      if (body.locale !== undefined) cols.locale = await assertLocale(body.locale);
      if (body.title !== undefined) cols.title = str(body.title, 'title', 255, { required: true });
      if (body.body !== undefined) cols.body = str(body.body, 'body', 1000000) || null;
      if (body.isActive !== undefined) cols.isActive = body.isActive ? 1 : 0;
      if (body.sortOrder !== undefined) cols.sortOrder = intOr(body.sortOrder, 'sortOrder', 0);
      Object.assign(cols, seoColumns(pickSeoInput(body)));
      if (!Object.keys(cols).length) throw httpError(400, 'VALIDATION', 'nothing to update');
      const slug = cols.slug === undefined ? row.slug : cols.slug;
      const locale = cols.locale === undefined ? row.locale : cols.locale;
      const clash = await get('SELECT id FROM pages WHERE slug=? AND locale=? AND id<>?', slug, locale, row.id);
      if (clash) throw httpError(409, 'CONFLICT', `A page "${slug}" already exists in ${locale}`);
      cols.updatedAt = nowIso();
      const keys = Object.keys(cols);
      await run(`UPDATE pages SET ${keys.map((k) => k + '=?').join(',')} WHERE id=?`, ...keys.map((k) => cols[k]), row.id);
      return done(res, { page: pageJson(await get('SELECT * FROM pages WHERE id=?', row.id)) });
    }));

    admin.delete('/pages/:id', wrap(async ({ res, ok: done, err: fail, params }) => {
      const row = await get('SELECT id FROM pages WHERE id=?', params.id);
      if (!row) return fail(res, 404, 'NOT_FOUND', 'Page not found');
      await run('DELETE FROM translations WHERE entity=? AND entityId=?', 'page', row.id);
      await run('DELETE FROM pages WHERE id=?', row.id);
      return done(res, { success: true });
    }));

    /* --------------------------------------------------------------- faqs */

    admin.get('/faqs', wrap(async ({ res, url, ok: done }) => {
      const locale = String(url.searchParams.get('locale') || '').trim().toLowerCase();
      const rows = locale
        ? await all('SELECT * FROM faqs WHERE locale=? ORDER BY sortOrder, createdAt', locale)
        : await all('SELECT * FROM faqs ORDER BY locale, sortOrder, createdAt');
      return done(res, { items: rows.map(faqJson) });
    }));

    admin.post('/faqs', wrap(async ({ res, body, ok: done }) => {
      const locale = await assertLocale(body.locale === undefined ? await translations.defaultLocale() : body.locale);
      const q = str(body.q === undefined ? body.question : body.q, 'q', 2000, { required: true });
      const a = str(body.a === undefined ? body.answer : body.a, 'a', 20000, { required: true });
      const t = nowIso();
      const cols = { id: await auth.uid(), locale, question: q, answer: a, isActive: flagOr(body.isActive, 1), sortOrder: intOr(body.sortOrder, 'sortOrder', 0), createdAt: t, updatedAt: t };
      const keys = Object.keys(cols);
      await run(`INSERT INTO faqs(${keys.join(',')}) VALUES(${keys.map(() => '?').join(',')})`, ...keys.map((k) => cols[k]));
      return done(res, { faq: faqJson(await get('SELECT * FROM faqs WHERE id=?', cols.id)) }, 201);
    }));

    admin.patch('/faqs/:id', wrap(async ({ res, body, ok: done, err: fail, params }) => {
      const row = await get('SELECT * FROM faqs WHERE id=?', params.id);
      if (!row) return fail(res, 404, 'NOT_FOUND', 'FAQ not found');
      const cols = {};
      if (body.locale !== undefined) cols.locale = await assertLocale(body.locale);
      const q = body.q === undefined ? body.question : body.q;
      const a = body.a === undefined ? body.answer : body.a;
      if (q !== undefined) cols.question = str(q, 'q', 2000, { required: true });
      if (a !== undefined) cols.answer = str(a, 'a', 20000, { required: true });
      if (body.isActive !== undefined) cols.isActive = body.isActive ? 1 : 0;
      if (body.sortOrder !== undefined) cols.sortOrder = intOr(body.sortOrder, 'sortOrder', 0);
      if (!Object.keys(cols).length) throw httpError(400, 'VALIDATION', 'nothing to update');
      cols.updatedAt = nowIso();
      const keys = Object.keys(cols);
      await run(`UPDATE faqs SET ${keys.map((k) => k + '=?').join(',')} WHERE id=?`, ...keys.map((k) => cols[k]), row.id);
      return done(res, { faq: faqJson(await get('SELECT * FROM faqs WHERE id=?', row.id)) });
    }));

    admin.delete('/faqs/:id', wrap(async ({ res, ok: done, err: fail, params }) => {
      if (!(await get('SELECT id FROM faqs WHERE id=?', params.id))) return fail(res, 404, 'NOT_FOUND', 'FAQ not found');
      await run('DELETE FROM faqs WHERE id=?', params.id);
      return done(res, { success: true });
    }));

    /* -------------------------------------------------------- footer links */

    admin.get('/footer-links', wrap(async ({ res, ok: done }) => {
      const rows = await all('SELECT * FROM footer_links ORDER BY section, sortOrder, label');
      return done(res, { items: rows.map(footerJson) });
    }));

    admin.post('/footer-links', wrap(async ({ res, body, ok: done }) => {
      const locale = await assertLocale(body.locale === undefined ? await translations.defaultLocale() : body.locale);
      const label = str(body.label, 'label', 255, { required: true });
      const url = str(body.url, 'url', 500, { required: true });
      if (!/^(https?:\/\/|\/)\S*$/i.test(url)) throw httpError(400, 'VALIDATION', 'url must be an http(s) URL or a path starting with /');
      const t = nowIso();
      const cols = {
        id: await auth.uid(), locale, label, url,
        section: str(body.section, 'section', 60) || 'site',
        isActive: flagOr(body.isActive, 1), sortOrder: intOr(body.sortOrder, 'sortOrder', 0),
        createdAt: t, updatedAt: t,
      };
      const keys = Object.keys(cols);
      await run(`INSERT INTO footer_links(${keys.join(',')}) VALUES(${keys.map(() => '?').join(',')})`, ...keys.map((k) => cols[k]));
      return done(res, { link: footerJson(await get('SELECT * FROM footer_links WHERE id=?', cols.id)) }, 201);
    }));

    admin.patch('/footer-links/:id', wrap(async ({ res, body, ok: done, err: fail, params }) => {
      const row = await get('SELECT * FROM footer_links WHERE id=?', params.id);
      if (!row) return fail(res, 404, 'NOT_FOUND', 'Footer link not found');
      const cols = {};
      if (body.locale !== undefined) cols.locale = await assertLocale(body.locale);
      if (body.label !== undefined) cols.label = str(body.label, 'label', 255, { required: true });
      if (body.url !== undefined) {
        const url = str(body.url, 'url', 500, { required: true });
        if (!/^(https?:\/\/|\/)\S*$/i.test(url)) throw httpError(400, 'VALIDATION', 'url must be an http(s) URL or a path starting with /');
        cols.url = url;
      }
      if (body.section !== undefined) cols.section = str(body.section, 'section', 60) || 'site';
      if (body.isActive !== undefined) cols.isActive = body.isActive ? 1 : 0;
      if (body.sortOrder !== undefined) cols.sortOrder = intOr(body.sortOrder, 'sortOrder', 0);
      if (!Object.keys(cols).length) throw httpError(400, 'VALIDATION', 'nothing to update');
      cols.updatedAt = nowIso();
      const keys = Object.keys(cols);
      await run(`UPDATE footer_links SET ${keys.map((k) => k + '=?').join(',')} WHERE id=?`, ...keys.map((k) => cols[k]), row.id);
      return done(res, { link: footerJson(await get('SELECT * FROM footer_links WHERE id=?', row.id)) });
    }));

    admin.delete('/footer-links/:id', wrap(async ({ res, ok: done, err: fail, params }) => {
      if (!(await get('SELECT id FROM footer_links WHERE id=?', params.id))) return fail(res, 404, 'NOT_FOUND', 'Footer link not found');
      await run('DELETE FROM footer_links WHERE id=?', params.id);
      return done(res, { success: true });
    }));

    /* ------------------------------------------------------------ locales */

    admin.get('/locales', wrap(async ({ res, ok: done }) => {
      const rows = await all('SELECT * FROM locales ORDER BY sortOrder, code');
      return done(res, { items: rows.map((r) => ({ code: r.code, name: r.name, dir: r.dir, default: Number(r.isDefault) === 1, isActive: Number(r.isActive) === 1, sortOrder: r.sortOrder })) });
    }));

    // A new language is a row, not a deploy: the app's language picker reads
    // this table, and the translation editor offers whatever is active here.
    admin.post('/locales', wrap(async ({ res, body, ok: done }) => {
      const code = str(body.code, 'code', 10).toLowerCase();
      if (!/^[a-z]{2}(-[a-z0-9]{2,8})?$/.test(code)) {
        throw httpError(400, 'VALIDATION', 'code must be a language code such as "fr" or "pt-BR"');
      }
      if (await get('SELECT code FROM locales WHERE code=?', code)) throw httpError(409, 'CONFLICT', `the language "${code}" already exists`);
      const name = str(body.name, 'name', 80, { required: true });
      const dir = str(body.dir, 'dir', 3).toLowerCase() || 'ltr';
      if (dir !== 'ltr' && dir !== 'rtl') throw httpError(400, 'VALIDATION', 'dir must be ltr or rtl');
      const sortOrder = intOr(body.sortOrder, 'sortOrder', 100);
      await run('INSERT INTO locales(code,name,dir,isDefault,isActive,sortOrder) VALUES(?,?,?,0,?,?)',
        code, name, dir, body.isActive === false ? 0 : 1, sortOrder);
      const fresh = await get('SELECT * FROM locales WHERE code=?', code);
      return done(res, { locale: { code: fresh.code, name: fresh.name, dir: fresh.dir, default: Number(fresh.isDefault) === 1, isActive: Number(fresh.isActive) === 1, sortOrder: fresh.sortOrder } }, 201);
    }));

    // Turning a language on/off is the operator's call; the default one cannot
    // be disabled (the resolver falls back to it).
    admin.patch('/locales/:code', wrap(async ({ res, body, ok: done, err: fail, params }) => {
      const row = await get('SELECT * FROM locales WHERE code=?', String(params.code).toLowerCase());
      if (!row) return fail(res, 404, 'NOT_FOUND', 'Locale not found');
      const cols = {};
      if (body.name !== undefined) cols.name = str(body.name, 'name', 80, { required: true });
      if (body.dir !== undefined) {
        const dir = str(body.dir, 'dir', 3).toLowerCase();
        if (dir !== 'ltr' && dir !== 'rtl') throw httpError(400, 'VALIDATION', 'dir must be ltr or rtl');
        cols.dir = dir;
      }
      if (body.sortOrder !== undefined) cols.sortOrder = intOr(body.sortOrder, 'sortOrder', 0);
      if (body.isActive !== undefined) {
        if (Number(row.isDefault) === 1 && !body.isActive) throw httpError(400, 'VALIDATION', 'the default locale cannot be disabled');
        cols.isActive = body.isActive ? 1 : 0;
      }
      if (!Object.keys(cols).length) throw httpError(400, 'VALIDATION', 'nothing to update');
      const keys = Object.keys(cols);
      await run(`UPDATE locales SET ${keys.map((k) => k + '=?').join(',')} WHERE code=?`, ...keys.map((k) => cols[k]), row.code);
      const fresh = await get('SELECT * FROM locales WHERE code=?', row.code);
      return done(res, { locale: { code: fresh.code, name: fresh.name, dir: fresh.dir, default: Number(fresh.isDefault) === 1, isActive: Number(fresh.isActive) === 1, sortOrder: fresh.sortOrder } });
    }));

    /* ----------------------------------------------- series publishing + SEO */

    admin.get('/content/series', wrap(async ({ res, url, ok: done }) => {
      const q = String(url.searchParams.get('q') || '').trim();
      const rows = q
        ? await all('SELECT * FROM series WHERE title LIKE ? OR titleAr LIKE ? OR titleEn LIKE ? OR slug LIKE ? ORDER BY sortOrder, title LIMIT 500', `%${q}%`, `%${q}%`, `%${q}%`, `%${q}%`)
        : await all('SELECT * FROM series ORDER BY sortOrder, title LIMIT 500');
      return done(res, { items: rows.map(contentSeriesJson), total: rows.length });
    }));

    admin.patch('/content/series/:id', wrap(async ({ res, body, ok: done, err: fail, params }) => {
      const row = await get('SELECT * FROM series WHERE id=?', params.id);
      if (!row) return fail(res, 404, 'NOT_FOUND', 'Series not found');
      const cols = {};
      if (body.isActive !== undefined) cols.isActive = body.isActive ? 1 : 0;
      if (body.publishedAt !== undefined) cols.publishedAt = normalizeInstant(body.publishedAt, 'publishedAt');
      if (body.unpublishedAt !== undefined) cols.unpublishedAt = normalizeInstant(body.unpublishedAt, 'unpublishedAt');
      Object.assign(cols, seoColumns(pickSeoInput(body)));
      if (!Object.keys(cols).length) throw httpError(400, 'VALIDATION', 'nothing to update');
      const pub = cols.publishedAt === undefined ? row.publishedAt : cols.publishedAt;
      const unpub = cols.unpublishedAt === undefined ? row.unpublishedAt : cols.unpublishedAt;
      if (pub && unpub && Date.parse(unpub) <= Date.parse(pub)) {
        throw httpError(400, 'VALIDATION', 'unpublishedAt must be after publishedAt');
      }
      const keys = Object.keys(cols);
      await run(`UPDATE series SET ${keys.map((k) => k + '=?').join(',')} WHERE id=?`, ...keys.map((k) => cols[k]), row.id);
      return done(res, { series: contentSeriesJson(await get('SELECT * FROM series WHERE id=?', row.id)) });
    }));

    /* ------------------------------------------------------- translations */

    admin.get('/content/translations', wrap(async ({ res, url, ok: done }) => {
      const entity = str(url.searchParams.get('entity') || 'series', 'entity', 40);
      const entityId = str(url.searchParams.get('entityId') || '', 'entityId', 64, { required: true });
      translations.assertEntity(entity);
      const row = await translations.loadEntity(entity, entityId);
      if (!row) return fail(res, 404, 'NOT_FOUND', `${entity} not found`);
      const locale = String(url.searchParams.get('locale') || '').trim().toLowerCase();
      const rows = await all('SELECT * FROM translations WHERE entity=? AND entityId=? ORDER BY locale, field', entity, entityId);
      const resolved = await translations.resolveAll({ entity, entityId, locale, row });
      return done(res, { entity, entityId, items: rows.map(translationJson), resolved });
    }));

    admin.put('/content/translations', wrap(async ({ res, body, ok: done }) => {
      const entity = str(body.entity, 'entity', 40, { required: true });
      const field = str(body.field, 'field', 40, { required: true });
      translations.assertEntity(entity, field);
      const entityId = str(body.entityId, 'entityId', 64, { required: true });
      const locale = await assertLocale(body.locale);
      const row = await translations.loadEntity(entity, entityId);
      if (!row) throw httpError(404, 'NOT_FOUND', `${entity} not found`);
      const value = str(body.value, 'value', 200000);
      const existing = await get('SELECT * FROM translations WHERE entity=? AND entityId=? AND field=? AND locale=?', entity, entityId, field, locale);
      // Clearing the box removes the translation instead of storing an empty
      // string, so the resolver falls back to the source text again.
      if (!value) {
        if (existing) await run('DELETE FROM translations WHERE id=?', existing.id);
        return done(res, { translation: null, deleted: !!existing });
      }
      const t = nowIso();
      if (existing) {
        await run('UPDATE translations SET value=?, updatedAt=? WHERE id=?', value, t, existing.id);
        return done(res, { translation: translationJson(await get('SELECT * FROM translations WHERE id=?', existing.id)) });
      }
      const id = await auth.uid();
      await run('INSERT INTO translations(id,entity,entityId,field,locale,value,createdAt,updatedAt) VALUES(?,?,?,?,?,?,?,?)',
        id, entity, entityId, field, locale, value, t, t);
      return done(res, { translation: translationJson(await get('SELECT * FROM translations WHERE id=?', id)) }, 201);
    }));

    admin.delete('/content/translations/:id', wrap(async ({ res, ok: done, err: fail, params }) => {
      if (!(await get('SELECT id FROM translations WHERE id=?', params.id))) return fail(res, 404, 'NOT_FOUND', 'Translation not found');
      await run('DELETE FROM translations WHERE id=?', params.id);
      return done(res, { success: true });
    }));
  },
};
