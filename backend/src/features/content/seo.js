'use strict';
/**
 * SEO fields (WS3).
 *
 * Every SEO field is a real column (seoTitle, seoDescription, seoKeywords,
 * seoImageUrl, seoCanonical, seoNoindex) on both `series` and `pages`, so a
 * missing value is a NULL the database understands rather than a JSON blob
 * nothing can query.
 *
 * The API always speaks the same object shape:
 *   { title, description, keywords[], imageUrl, canonical, noindex }
 * with null for "not set" — the app then falls back to the entity's own title.
 */
const { httpError } = require('../../http');

const COLUMNS = {
  title: 'seoTitle',
  description: 'seoDescription',
  keywords: 'seoKeywords',
  imageUrl: 'seoImageUrl',
  canonical: 'seoCanonical',
  noindex: 'seoNoindex',
};

function text(v, max, field) {
  const s = v === null || v === undefined ? '' : String(v).trim();
  if (s.length > max) throw httpError(400, 'VALIDATION', `${field} is longer than ${max} characters`);
  return s;
}

function url(v, field) {
  const s = text(v, 500, field);
  if (!s) return '';
  if (!/^(https?:\/\/|\/)\S*$/i.test(s)) throw httpError(400, 'VALIDATION', `${field} must be an http(s) URL or a path starting with /`);
  return s;
}

function keywords(v) {
  if (v === null || v === undefined || v === '') return [];
  const list = Array.isArray(v) ? v : String(v).split(',');
  const out = [];
  for (const k of list) {
    const s = String(k === null || k === undefined ? '' : k).trim();
    if (!s) continue;
    if (s.length > 60) throw httpError(400, 'VALIDATION', 'each keyword must be 60 characters or fewer');
    if (!out.includes(s)) out.push(s);
  }
  if (out.length > 30) throw httpError(400, 'VALIDATION', 'at most 30 keywords');
  return out;
}

/** Row -> the API shape. */
function parseSeo(row) {
  if (!row) return { title: null, description: null, keywords: [], imageUrl: null, canonical: null, noindex: false };
  let list = [];
  const raw = row.seoKeywords;
  if (Array.isArray(raw)) list = raw;
  else if (typeof raw === 'string' && raw.trim() !== '') {
    try { const j = JSON.parse(raw); list = Array.isArray(j) ? j : keywords(raw); }
    catch { list = keywords(raw); }
  }
  return {
    title: row.seoTitle || null,
    description: row.seoDescription || null,
    keywords: list,
    imageUrl: row.seoImageUrl || null,
    canonical: row.seoCanonical || null,
    noindex: Number(row.seoNoindex || 0) === 1,
  };
}

/** API input -> { column: value } for the columns actually supplied. */
function seoColumns(input) {
  if (input === null || input === undefined) return {};
  if (typeof input !== 'object' || Array.isArray(input)) throw httpError(400, 'VALIDATION', 'seo must be an object');
  const out = {};
  if (input.title !== undefined) out[COLUMNS.title] = text(input.title, 255, 'seo.title') || null;
  if (input.description !== undefined) out[COLUMNS.description] = text(input.description, 2000, 'seo.description') || null;
  if (input.keywords !== undefined) {
    const list = keywords(input.keywords);
    out[COLUMNS.keywords] = list.length ? JSON.stringify(list) : null;
  }
  if (input.imageUrl !== undefined) out[COLUMNS.imageUrl] = url(input.imageUrl, 'seo.imageUrl') || null;
  if (input.canonical !== undefined) out[COLUMNS.canonical] = url(input.canonical, 'seo.canonical') || null;
  if (input.noindex !== undefined) out[COLUMNS.noindex] = input.noindex ? 1 : 0;
  return out;
}

// The admin write-surface guard in routes.js refuses a nested object for any key
// that is not a JSON column, so the dashboard sends the SEO fields flat
// (seoTitle, seoDescription, ...). A nested `seo` object is still accepted when
// a caller can send one, and the flat keys win when both are present.
const FLAT_KEYS = {
  seoTitle: 'title',
  seoDescription: 'description',
  seoKeywords: 'keywords',
  seoImageUrl: 'imageUrl',
  seoCanonical: 'canonical',
  seoNoindex: 'noindex',
};

function pickSeoInput(body) {
  if (!body || typeof body !== 'object') return null;
  const out = {};
  for (const [flat, key] of Object.entries(FLAT_KEYS)) {
    if (body[flat] !== undefined) out[key] = body[flat];
  }
  const nested = body.seo && typeof body.seo === 'object' && !Array.isArray(body.seo) ? body.seo : null;
  if (nested) for (const [k, v] of Object.entries(nested)) if (out[k] === undefined) out[k] = v;
  return Object.keys(out).length ? out : null;
}

module.exports = { parseSeo, seoColumns, pickSeoInput, COLUMNS, FLAT_KEYS };
