'use strict';
/**
 * Translations (WS3).
 *
 * Arabic and English are NOT stored here: `titleAr`/`titleEn` (and the
 * synopsis twins) stay the source of truth for those two languages. This table
 * only ADDS further locales, and the resolver below never returns nothing:
 *
 *   1. an exact row for the requested locale
 *   2. the default locale's row (from `locales`)
 *   3. `titleAr` for Arabic, `titleEn` for English
 *   4. `titleAr`, then `titleEn`, then the base column
 *
 * Every answer says where it came from (`source`) and whether it fell back, so
 * the app can tell a real translation from a fallback if it wants to.
 */
const { all, get } = require('../../db');
const { httpError } = require('../../http');

const ENTITY_TABLES = { series: 'series', page: 'pages', faq: 'faqs' };

const ENTITY_FIELDS = {
  series: {
    title: { ar: 'titleAr', en: 'titleEn', base: 'title' },
    synopsis: { ar: 'synopsisAr', en: 'synopsisEn', base: 'synopsis' },
    tagline: { base: 'tagline' },
  },
  page: {
    title: { base: 'title' },
    body: { base: 'body' },
  },
  faq: {
    question: { base: 'question' },
    answer: { base: 'answer' },
  },
};

function assertEntity(entity, field) {
  const fields = ENTITY_FIELDS[entity];
  if (!fields) throw httpError(400, 'VALIDATION', `entity must be one of ${Object.keys(ENTITY_FIELDS).join(', ')}`);
  if (field !== undefined && field !== null && !fields[field]) {
    throw httpError(400, 'VALIDATION', `field for ${entity} must be one of ${Object.keys(fields).join(', ')}`);
  }
  return fields;
}

/** The row a translation belongs to, or null when the entity does not exist. */
async function loadEntity(entity, entityId) {
  const table = ENTITY_TABLES[entity];
  if (!table) throw httpError(400, 'VALIDATION', `entity must be one of ${Object.keys(ENTITY_TABLES).join(', ')}`);
  return get(`SELECT * FROM \`${table}\` WHERE id=?`, String(entityId));
}

async function defaultLocale() {
  const row = await get('SELECT code FROM locales WHERE isDefault=1 AND isActive=1 ORDER BY sortOrder, code LIMIT 1');
  return row ? row.code : 'ar';
}

/** field|locale -> value, for one entity. */
async function slotMap(entity, entityId) {
  const rows = await all('SELECT field, locale, value FROM translations WHERE entity=? AND entityId=?', entity, entityId);
  const map = new Map();
  const locales = new Set();
  for (const r of rows) {
    map.set(`${r.field}|${r.locale}`, r.value);
    locales.add(r.locale);
  }
  return { map, locales: [...locales].sort() };
}

/**
 * Resolve one field for one locale. `map` is the slot map from slotMap();
 * `row` is the entity row (so titleAr/titleEn can answer for ar/en).
 */
function resolveOne({ entity, field, locale, row, map, fallbackLocale }) {
  const spec = ENTITY_FIELDS[entity][field];
  const want = String(locale || '').trim().toLowerCase();
  const exact = want ? map.get(`${field}|${want}`) : undefined;
  if (exact !== undefined && exact !== null && String(exact) !== '') {
    return { value: exact, locale: want, source: 'translation', fallback: false };
  }
  const ar = spec.ar ? row[spec.ar] : null;
  const en = spec.en ? row[spec.en] : null;
  if (want === 'ar' && ar) return { value: ar, locale: 'ar', source: spec.ar, fallback: false };
  if (want === 'en' && en) return { value: en, locale: 'en', source: spec.en, fallback: false };
  if (fallbackLocale && fallbackLocale !== want) {
    const def = map.get(`${field}|${fallbackLocale}`);
    if (def !== undefined && def !== null && String(def) !== '') {
      return { value: def, locale: fallbackLocale, source: 'translation', fallback: true };
    }
  }
  if (ar) return { value: ar, locale: 'ar', source: spec.ar, fallback: true };
  if (en) return { value: en, locale: 'en', source: spec.en, fallback: true };
  return { value: row[spec.base] || null, locale: 'base', source: spec.base, fallback: true };
}

/** Every translatable field of one entity, resolved for one locale. */
async function resolveAll({ entity, entityId, locale, row }) {
  const fields = assertEntity(entity);
  const entityRow = row || await loadEntity(entity, entityId);
  if (!entityRow) return null;
  const { map, locales } = await slotMap(entity, entityId);
  const fallbackLocale = await defaultLocale();
  const out = {};
  for (const field of Object.keys(fields)) {
    out[field] = resolveOne({ entity, field, locale, row: entityRow, map, fallbackLocale });
  }
  return { locale: String(locale || fallbackLocale).toLowerCase(), fallbackLocale, fields: out, available: locales };
}

module.exports = { ENTITY_TABLES, ENTITY_FIELDS, assertEntity, loadEntity, defaultLocale, slotMap, resolveOne, resolveAll };
