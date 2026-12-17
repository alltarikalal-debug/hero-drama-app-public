'use strict';
/**
 * Media settings (WS2).
 *
 * The design puts every stream's defaults in its own features/<stream>/settings.js
 * so nobody edits the shared src/settings.js. These five keys live in the same
 * `settings` table as everything else, so the dashboard switch is a normal
 * setting write and survives a restart.
 *
 * If the shared store later learns these keys (the change is filed as
 * patches/src-settings.js.patch), this module switches to it automatically:
 * reads then come from the one boot-time cache and there is no second cache to
 * go stale. Until then it keeps its own small cache, refreshed at first use and
 * on every write.
 */
const db = require('../../db');

const DEFAULTS = {
  // 'r2' (any S3-compatible bucket) or 'local' (this server's disk)
  media_provider: 'r2',
  // origin | cloudflare | bunny | cloudfront | custom
  media_cdn: 'origin',
  // used by media_cdn = 'custom' (and as an override when set)
  media_cdn_base_url: '',
  // Images only. The JSON body cap in src/server.js (5 MB) is the hard ceiling
  // for an upload through the app; anything bigger goes straight to the bucket.
  media_max_kilobytes: 4096,
  // {thumb, card, hero} target widths in px
  media_image_variants: { thumb: 320, card: 720, hero: 1600 },
  media_webp_quality: 78,
};

const KEYS = Object.keys(DEFAULTS);
const CDN_PROVIDERS = ['origin', 'cloudflare', 'bunny', 'cloudfront', 'custom'];
const PROVIDERS = ['r2', 'local'];

let cache = { ...DEFAULTS };
let loaded = false;

/** True once the shared settings store knows our keys (patch merged). */
function sharedStore() {
  try {
    // eslint-disable-next-line global-require
    const shared = require('../../settings');
    return Object.hasOwn(shared.DEFAULTS || {}, 'media_provider') ? shared : null;
  } catch { return null; }
}

function parse(value, fallback) {
  if (value === undefined || value === null) return fallback;
  if (typeof value !== 'string') return value;
  try { return JSON.parse(value); } catch { return value; }
}

async function load() {
  const shared = sharedStore();
  if (shared) {
    cache = {};
    for (const key of KEYS) cache[key] = shared.getSetting(key);
    loaded = true;
    return { ...cache };
  }
  const rows = await db.all(
    `SELECT \`key\`, \`value\` FROM settings WHERE \`key\` IN (${KEYS.map(() => '?').join(',')})`, ...KEYS);
  const next = { ...DEFAULTS };
  for (const row of rows) {
    if (Object.hasOwn(DEFAULTS, row.key)) next[row.key] = parse(row.value, DEFAULTS[row.key]);
  }
  cache = next;
  loaded = true;
  return { ...cache };
}

/** Synchronous read for URL building on hot paths. */
function get(key) {
  const shared = sharedStore();
  if (shared) {
    const v = shared.getSetting(key);
    return v === undefined ? DEFAULTS[key] : v;
  }
  return cache[key] === undefined ? DEFAULTS[key] : cache[key];
}

function getAll() {
  const out = {};
  for (const key of KEYS) out[key] = get(key);
  return out;
}

/** Called by every media route: cheap once loaded, and self-healing after a write. */
async function ensureLoaded() {
  if (!loaded) { try { await load(); } catch { /* DB down: defaults still answer */ } }
}

/** Validate one key. Returns {value} or {error}. */
function validate(key, raw) {
  const value = parse(raw, raw);
  switch (key) {
    case 'media_provider':
      if (!PROVIDERS.includes(value)) return { error: `media_provider must be one of ${PROVIDERS.join('|')}` };
      return { value };
    case 'media_cdn':
      if (!CDN_PROVIDERS.includes(value)) return { error: `media_cdn must be one of ${CDN_PROVIDERS.join('|')}` };
      return { value };
    case 'media_cdn_base_url': {
      if (typeof value !== 'string') return { error: 'media_cdn_base_url must be a string' };
      const v = value.trim().replace(/\/+$/, '');
      if (v && !/^https?:\/\/[^\s]+$/i.test(v)) return { error: 'media_cdn_base_url must be an http(s) URL' };
      return { value: v };
    }
    case 'media_max_kilobytes': {
      const n = Number(value);
      if (!Number.isInteger(n) || n < 16 || n > 4096) return { error: 'media_max_kilobytes must be an integer between 16 and 4096 (the 5 MB JSON body cap is the ceiling)' };
      return { value: n };
    }
    case 'media_image_variants': {
      // eslint-disable-next-line global-require
      const { normaliseSizes, SIZE_ORDER } = require('./imageVariants');
      if (value && typeof value === 'object' && !Array.isArray(value)) {
        for (const name of Object.keys(value)) {
          if (!SIZE_ORDER.includes(name)) return { error: `media_image_variants may only contain ${SIZE_ORDER.join(', ')}` };
          const n = Number(value[name]);
          if (!Number.isInteger(n) || n < 32 || n > 4096) return { error: `media_image_variants.${name} must be an integer width between 32 and 4096` };
        }
      } else {
        return { error: 'media_image_variants must be an object like {"thumb":320,"card":720,"hero":1600}' };
      }
      return { value: normaliseSizes(value) };
    }
    case 'media_webp_quality': {
      const n = Number(value);
      if (!Number.isInteger(n) || n < 1 || n > 100) return { error: 'media_webp_quality must be an integer between 1 and 100' };
      return { value: n };
    }
    default:
      return { error: `Unknown media setting: ${key}` };
  }
}

/** Validate + persist a partial patch. Returns {settings} or {error}. */
async function update(patch) {
  if (!patch || typeof patch !== 'object' || Array.isArray(patch)) return { error: 'Body must be an object' };
  const clean = {};
  for (const [key, raw] of Object.entries(patch)) {
    if (!Object.hasOwn(DEFAULTS, key)) return { error: `Unknown media setting: ${key}` };
    const result = validate(key, raw);
    if (result.error) return { error: result.error };
    clean[key] = result.value;
  }
  const shared = sharedStore();
  if (shared) {
    const result = await shared.updateSettings(clean);
    if (result.error) return result;
    cache = { ...cache, ...clean };
    return { settings: getAll() };
  }
  for (const [key, value] of Object.entries(clean)) {
    await db.run('INSERT INTO settings(`key`,`value`) VALUES(?,?) ON DUPLICATE KEY UPDATE `value`=VALUES(`value`)',
      key, JSON.stringify(value));
  }
  cache = { ...cache, ...clean };
  loaded = true;
  return { settings: getAll() };
}

module.exports = {
  DEFAULTS, KEYS, CDN_PROVIDERS, PROVIDERS, load, ensureLoaded, get, getAll, update, validate,
  resetForTests: () => { cache = { ...DEFAULTS }; loaded = false; },
};
