'use strict';
/**
 * CDN selection (WS2).
 *
 * The bucket is one thing; the network in front of it is another, and the
 * owner switches them independently from the dashboard (`media_cdn`):
 *
 *   origin      no CDN: use the bucket's own public URL (R2_PUBLIC_URL)
 *   cloudflare  a custom domain / Cloudflare-fronted host on R2 (R2_PUBLIC_URL)
 *   bunny       Bunny CDN pull zone          (BUNNY_CDN_BASE_URL)
 *   cloudfront  CloudFront distribution      (CLOUDFRONT_CDN_BASE_URL)
 *   custom      any base URL                 (media_cdn_base_url setting)
 *
 * When the chosen network has no base URL configured, this module does not
 * invent one and does not silently fall back to a different network: it says so
 * in `warning`, and mediaUrl() serves the file through the app instead. A wrong
 * URL that 404s in the app is worse than a slower one that works.
 */
const envBase = (env, name) => String(env[name] || '').replace(/\/+$/, '');

/**
 * @param {object} o
 * @param {string} o.cdn      media_cdn setting
 * @param {string} [o.cdnUrl] media_cdn_base_url setting
 * @param {string} [o.publicUrl] R2_PUBLIC_URL
 * @param {object} [o.env]
 * @returns {{base:string, source:string, warning:string}}
 */
function resolveBase({ cdn = 'origin', cdnUrl = '', publicUrl = '', env = process.env } = {}) {
  const clean = (v) => String(v || '').replace(/\/+$/, '');
  switch (cdn) {
    case 'origin':
      if (clean(publicUrl)) return { base: clean(publicUrl), source: 'R2_PUBLIC_URL', warning: '' };
      return { base: '', source: 'app', warning: '' };
    case 'cloudflare':
      if (clean(publicUrl)) return { base: clean(publicUrl), source: 'R2_PUBLIC_URL', warning: '' };
      return { base: '', source: 'app', warning: 'media_cdn is cloudflare but R2_PUBLIC_URL is not set; media is served through the app instead' };
    case 'bunny': {
      const base = envBase(env, 'BUNNY_CDN_BASE_URL');
      if (base) return { base, source: 'BUNNY_CDN_BASE_URL', warning: '' };
      return { base: '', source: 'app', warning: 'media_cdn is bunny but BUNNY_CDN_BASE_URL is not set; media is served through the app instead' };
    }
    case 'cloudfront': {
      const base = envBase(env, 'CLOUDFRONT_CDN_BASE_URL');
      if (base) return { base, source: 'CLOUDFRONT_CDN_BASE_URL', warning: '' };
      return { base: '', source: 'app', warning: 'media_cdn is cloudfront but CLOUDFRONT_CDN_BASE_URL is not set; media is served through the app instead' };
    }
    case 'custom':
      if (clean(cdnUrl)) return { base: clean(cdnUrl), source: 'media_cdn_base_url', warning: '' };
      return { base: '', source: 'app', warning: 'media_cdn is custom but media_cdn_base_url is empty; media is served through the app instead' };
    default:
      return { base: '', source: 'app', warning: `Unknown media_cdn value "${cdn}"; media is served through the app` };
  }
}

/** What the dashboard shows about the current network, without leaking anything. */
function describe({ cdn, cdnUrl, publicUrl, env = process.env } = {}) {
  const resolved = resolveBase({ cdn, cdnUrl, publicUrl, env });
  const available = {
    origin: Boolean(String(publicUrl || '')),
    cloudflare: Boolean(String(publicUrl || '')),
    bunny: Boolean(envBase(env, 'BUNNY_CDN_BASE_URL')),
    cloudfront: Boolean(envBase(env, 'CLOUDFRONT_CDN_BASE_URL')),
    custom: Boolean(String(cdnUrl || '')),
  };
  return { cdn, base: resolved.base, source: resolved.source, warning: resolved.warning, available };
}

module.exports = { resolveBase, describe, PROVIDERS: ['origin', 'cloudflare', 'bunny', 'cloudfront', 'custom'] };
