'use strict';
/**
 * mediaUrl(): the ONE place a media URL is built (WS2).
 *
 * Every consumer — the dashboard, the media library screen, seriesJson,
 * episodeJson, later streams — calls this and nothing else. No route, screen or
 * app payload concatenates a bucket host, a CDN domain or a storage path by
 * hand. That is what makes switching the provider or the CDN a dashboard action
 * instead of a code change: one function moves, everything follows.
 *
 * Resolution, in order:
 *   1. the asset's own provider (a file imported before a switch keeps working)
 *   2. the configured CDN base (media_cdn) when there is one
 *   3. otherwise this app's own route, which streams the object from wherever
 *      it lives — so a URL is always usable, even before a CDN is chosen
 *
 * Videos are never proxied: the app route answers with a redirect to a signed
 * URL so video bytes never pass through the server.
 */
const settings = require('./settings');
const cdn = require('./cdn');
const { encodeKey } = require('./storage');

const APP_MEDIA_ROUTE = '/api/v1/media/file';

function publicBase() {
  return String(process.env.PUBLIC_BASE_URL || process.env.RENDER_EXTERNAL_URL || '').replace(/\/+$/, '');
}

function absolute(pathOrUrl) {
  if (!pathOrUrl) return pathOrUrl;
  if (/^https?:\/\//i.test(pathOrUrl) || pathOrUrl.startsWith('data:')) return pathOrUrl;
  const base = publicBase();
  return base ? base + (pathOrUrl.startsWith('/') ? pathOrUrl : '/' + pathOrUrl) : pathOrUrl;
}

/** The storage path of an asset (accepts a row, a bare key, or null). */
function keyOf(input) {
  if (!input) return '';
  if (typeof input === 'string') return input;
  return String(input.storagePath || input.key || '');
}

/**
 * Build a URL for one asset or key.
 *
 * @param {object|string|null} input asset row ({provider, storagePath, imageVariants}) or a storage path
 * @param {string|object} [opts] a variant name ('thumb'|'card'|'hero') or {variant, absolute}
 * @returns {string|null} a usable URL, or null when there is nothing to point at
 */
function mediaUrl(input, opts = {}) {
  const options = typeof opts === 'string' ? { variant: opts } : (opts || {});
  if (!input) return null;

  const asset = typeof input === 'string' ? null : input;
  const variant = options.variant || null;
  let key = keyOf(input);
  if (!key) return null;

  if (variant && asset && asset.imageVariants) {
    const variants = typeof asset.imageVariants === 'string' ? safeJson(asset.imageVariants) : asset.imageVariants;
    const entry = variants && variants[variant];
    if (entry && entry.key) key = entry.key;
  }

  const provider = (asset && asset.provider) || settings.get('media_provider');
  const env = process.env;
  const base = cdn.resolveBase({
    cdn: settings.get('media_cdn'),
    cdnUrl: settings.get('media_cdn_base_url'),
    publicUrl: String(env.R2_PUBLIC_URL || '').replace(/\/+$/, ''),
    env,
  });

  // A file on this server's disk can only be reached through this server, or
  // through a CDN the operator pointed at it on purpose ('custom'). The bucket's
  // public domain would 404 for it, so it is not used there.
  const useBase = base.base && (provider !== 'local' || settings.get('media_cdn') === 'custom');

  // Video has no app-route fallback: the public media route refuses it (playback
  // signs its own URLs, entitlement first). Without a CDN or a public bucket URL
  // there is no honest URL to return, so return none instead of a dead one.
  const kind = (asset && asset.kind) || (/\.(mp4|webm|mov|m4v|ts|m3u8)$/i.test(key) ? 'video' : 'image');
  if (!useBase && kind === 'video') return null;

  const url = useBase ? `${base.base}/${encodeKey(key)}` : `${APP_MEDIA_ROUTE}/${encodeKey(key)}`;
  return options.absolute === false ? url : absolute(url);
}

/** Parse a JSON column that may already be an object. */
function safeJson(value) {
  if (!value) return null;
  if (typeof value === 'object') return value;
  try { return JSON.parse(value); } catch { return null; }
}

/**
 * The shape the app consumes for a cover or thumbnail:
 * { url, thumbUrl, blurHash, width, height, variants }
 * Returned for seriesJson/episodeJson so a client never builds a URL.
 */
function mediaDescriptor(input) {
  if (!input) return null;
  const variants = safeJson(input.imageVariants) || null;
  const out = {
    url: mediaUrl(input),
    thumbUrl: variants && variants.thumb ? mediaUrl(input, 'thumb') : null,
    blurHash: input.blurHash || null,
    width: input.width || null,
    height: input.height || null,
    variants: null,
  };
  if (variants) {
    out.variants = {};
    for (const [name, entry] of Object.entries(variants)) {
      out.variants[name] = {
        url: mediaUrl(input, name),
        width: entry && entry.width ? entry.width : null,
        height: entry && entry.height ? entry.height : null,
      };
    }
  }
  return out;
}

/** True when a URL string already points into the media library (for migrations). */
function isMediaUrl(value) {
  const s = String(value || '');
  return s.startsWith(APP_MEDIA_ROUTE + '/') || /\/_variants\//.test(s);
}

module.exports = { mediaUrl, mediaDescriptor, keyOf, absolute, publicBase, isMediaUrl, APP_MEDIA_ROUTE };
