'use strict';
/**
 * The public website (WS-WEB): one request in, real HTML out.
 *
 * Mounted from src/server.js by a single line, after the static and dashboard
 * handlers and before the /api branch, so it can never shadow an API route:
 *
 *     if (!url.pathname.startsWith('/api/') && await require('./web').handle(req, res, url)) return;
 *
 * Why server-rendered and not a single-page app: the page is the product here.
 * A phone on a poor connection gets one HTML document with the posters already
 * in it, and a crawler gets the same document. There is no build step, no
 * client framework and no second request to make the page appear.
 *
 * Everything a page shows comes from the database at request time, so a series
 * added in the dashboard is on the site on the next request. There is nothing to
 * deploy.
 */
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');
const crypto = require('node:crypto');

const data = require('./data');
const { copyFor, LOCALES, DEFAULT_LOCALE } = require('./copy');
const P = require('./pages');
const V = require('./view');

const ASSETS = path.join(__dirname, 'assets');
const SITE_VERSION = '1';

const MIME = {
  '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.woff2': 'font/woff2',
  '.png': 'image/png',
  '.webp': 'image/webp',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.txt': 'text/plain; charset=utf-8',
};

/* ------------------------------------------------------------- helpers --- */

function send(req, res, status, body, type, { cache = 'public, max-age=60', compress = true, headers = {} } = {}) {
  const buf = Buffer.isBuffer(body) ? body : Buffer.from(String(body), 'utf8');
  const etag = `W/"${crypto.createHash('sha1').update(buf).digest('base64url').slice(0, 20)}"`;
  if (req.headers['if-none-match'] === etag) {
    res.writeHead(304, { ETag: etag, 'Cache-Control': cache });
    res.end();
    return true;
  }
  const accept = String(req.headers['accept-encoding'] || '');
  const canZip = compress && buf.length > 1024 && /\b(gzip|deflate|br)\b/.test(accept);
  const head = { 'Content-Type': type, ETag: etag, 'Cache-Control': cache, Vary: 'Accept-Encoding', ...headers };
  if (!canZip) {
    res.writeHead(status, { ...head, 'Content-Length': buf.length });
    res.end(req.method === 'HEAD' ? undefined : buf);
    return true;
  }
  const zipped = /\bbr\b/.test(accept)
    ? zlib.brotliCompressSync(buf, { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 5 } })
    : zlib.gzipSync(buf, { level: 6 });
  res.writeHead(status, { ...head, 'Content-Encoding': /\bbr\b/.test(accept) ? 'br' : 'gzip', 'Content-Length': zipped.length });
  res.end(req.method === 'HEAD' ? undefined : zipped);
  return true;
}

function localeFrom(pathname) {
  const m = /^\/(zh|en)(?:\/|$)/.exec(pathname);
  return m ? m[1] : null;
}

/** Absolute URL for canonicals; falls back to the request's own host. */
function origin(req) {
  // Canonical URLs, og:url, the sitemap and robots.txt must name the public
  // brand host, not whatever host happened to serve the request. SITE_ORIGIN
  // exists for exactly that: the API's PUBLIC_BASE_URL stays on the API host,
  // while every link we publish points at the real site.
  const env = String(process.env.SITE_ORIGIN || process.env.PUBLIC_BASE_URL || process.env.RENDER_EXTERNAL_URL || '').replace(/\/+$/, '');
  if (env) return env;
  const proto = String(req.headers['x-forwarded-proto'] || 'https').split(',')[0];
  const host = String(req.headers['x-forwarded-host'] || req.headers.host || 'localhost');
  return `${proto}://${host}`;
}

function siteSettings() {
  const web = data.siteSettings();
  const social = web.social && typeof web.social === 'object' ? web.social : {};
  return {
    web,
    copy: web.copy && typeof web.copy === 'object' ? web.copy : {},
    social: {
      facebook: social.facebook || 'https://www.facebook.com/profile.php?id=1340333599167943',
      instagram: social.instagram || 'https://www.instagram.com/heroapp2026',
    },
    company: web.company || '',
    phone: web.phone || '',
    location: web.location || '',
    stores: web.stores && typeof web.stores === 'object' ? web.stores : {},
  };
}

async function context(locale, t, extra = {}) {
  const genres = await data.genres();
  const genresById = new Map(genres.map((g) => [g.id, { ...g, nameZh: data.GENRE_ZH[g.slug] || g.name }]));
  const ctx = P.makeCtx({ locale, t, genresById });
  const web = siteSettings();
  ctx.social = web.social;
  ctx.footerLinks = await data.footerLinks(locale);
  return Object.assign(ctx, extra);
}

/* --------------------------------------------------------------- legal --- */
/**
 * The three legal documents the app and the Play listing link to. They are
 * generated from the app's own legal text (see deploy-legal.md) and must be
 * served at exactly /privacy, /terms and /delete-account, which today reach
 * this app and would otherwise fall through to the API's JSON 404.
 *
 * They are rendered inside the site's own layout, so a visitor arriving from a
 * store review still sees the site header and footer rather than a bare
 * document. Only the <main> content is taken from each file: its own <style>
 * and <header>/<footer> would fight the site's CSS and chrome.
 */
const LEGAL = (() => {
  const dir = path.join(__dirname, '../../public/legal');
  const out = new Map();
  for (const slug of ['privacy', 'terms', 'delete-account']) {
    let raw;
    try { raw = fs.readFileSync(path.join(dir, slug + '.html'), 'utf8'); } catch { continue; }
    const main = /<main[^>]*>([\s\S]*?)<\/main>/i.exec(raw);
    let body = main ? main[1].trim() : raw;
    // The document carries its own <h1>; the layout renders the title, so drop
    // the duplicate rather than showing it twice.
    body = body.replace(/^\s*<h1[^>]*>[\s\S]*?<\/h1>/i, '').trim();
    // Cloudflare's Email Address Obfuscation rewrites a visible address into
    // "[email protected]" and restores it with JavaScript, so anything that
    // reads the source (a store reviewer's fetcher) sees no contact address at
    // all. The <!--email_off--> markers are Cloudflare's own opt-out.
    body = `<!--email_off-->${body}<!--/email_off-->`;
    // The document's own footer carries the cross-links between the three
    // legal pages and the support mailto. It is content, not chrome, so keep it
    // and drop only its markup wrapper.
    const foot = /<footer[^>]*>([\s\S]*?)<\/footer>/i.exec(raw);
    if (foot) body += `\n<div class="legal-doc-footer">${foot[1].trim()}</div>`;
    const titleTag = /<title>([\s\S]*?)<\/title>/i.exec(raw);
    const h1 = /<h1[^>]*>([\s\S]*?)<\/h1>/i.exec(raw);
    const title = (h1 ? h1[1] : (titleTag ? titleTag[1] : slug))
      .replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').replace(/\s*\|\s*HERO DRAMA\s*$/i, '').trim();
    out.set('/' + slug, { slug: '/' + slug, title, body, doc: raw });
  }
  return out;
})();

async function legalPage(req, res, locale, page, pathname) {
  // These three documents are complete pages of their own (their own style,
  // header and footer) and are served exactly as written. The only things added
  // are the canonical host, which must be the public brand host rather than
  // whatever host happened to serve the request, and Cloudflare's email-off
  // markers so a plain fetch still sees the support address.
  const canonical = `${origin(req)}${pathname}`;
  if (page.doc) {
    const tags = `<link rel="canonical" href="${canonical}">\n<meta property="og:url" content="${canonical}">\n<meta property="og:type" content="website">\n`;
    let html = page.doc.replace(/<\/head>/i, tags + '</head>');
    html = html.replace(/<body([^>]*)>/i, '<body$1>\n<!--email_off-->').replace(/<\/body>/i, '<!--/email_off-->\n</body>');
    return send(req, res, 200, html, 'text/html; charset=utf-8');
  }
  const web = siteSettings();
  const t = copyFor(locale, web.copy);
  const ctx = await context(locale, t);
  const body = P.renderPage({ locale, t, page });
  const html = V.layout({
    locale, t, title: `${page.title}｜Hero Drama`, description: page.title,
    canonical, body, ctx,
  });
  return send(req, res, 200, html, 'text/html; charset=utf-8');
}

/* --------------------------------------------------------------- pages --- */

async function homePage(req, res, locale) {
  const web = siteSettings();
  const t = copyFor(locale, web.copy);
  const [counts, latestAll, trendingAll, rankingAll, upcoming, genres] = await Promise.all([
    data.counts(), data.newest(24), data.trending(12), data.ranking(18), data.upcoming(), data.genres(),
  ]);
  // A rail only ever shows a series whose poster the server can deliver; the
  // design's placeholder exists, but a page of grey boxes sells nothing.
  const art = (r) => Boolean(r.poster && r.poster.src);
  const latest = latestAll.filter(art).slice(0, 8);
  const trending = trendingAll.filter(art).slice(0, 3);
  const ranking = rankingAll.filter(art).slice(0, 6);
  const featured = trending[0] || latest[0] || trendingAll[0] || latestAll[0] || null;
  const ctx = await context(locale, t);
  const genresBySlug = {};
  for (const g of genres) genresBySlug[g.slug] = g;
  const moodGenre = ((t.mood && t.mood.chips) || []).find((c) => genresBySlug[c.genre]);
  const genrePicks = moodGenre ? await data.byGenreSlug(moodGenre.genre, 2) : [];
  const d = {
    counts, latest, trending, ranking, upcoming, genres, genresBySlug, genrePicks,
    featured, discoverRows: latest.slice(0, 12),
    faqs: await data.faqs(locale),
    social: web.social, company: web.company, phone: web.phone, location: web.location,
    storeLinks: web.stores,
  };
  const body = P.renderHome({ locale, t, d, ctx });
  const title = locale === 'zh' ? 'Hero Drama｜每一段故事，都值得被感受' : 'Hero Drama | Every story deserves to be felt';
  const description = locale === 'zh'
    ? 'Hero Drama，沉浸式微短剧平台。精选中国与韩国竖屏短剧，发现下一段让你心动的故事。'
    : 'Hero Drama, an immersive short-drama platform. Chinese and Korean vertical series, and the next story you cannot put down.';
  const canonical = `${origin(req)}/${locale}`;
  const html = V.layout({
    locale, t, title, description, canonical, body, ctx,
    alternate: { lang: locale === 'zh' ? 'en' : 'zh-CN', href: `${origin(req)}/${locale === 'zh' ? 'en' : 'zh'}` },
    ogImage: featured && featured.poster && featured.poster.src ? `${origin(req)}${featured.poster.src.startsWith('http') ? '' : ''}${featured.poster.src}` : undefined,
    jsonLd: {
      '@context': 'https://schema.org',
      '@graph': [
        { '@type': 'Organization', name: 'Hero Drama', url: `${origin(req)}/${locale}`, logo: `${origin(req)}/site/assets/img/logo-mark.png` },
        { '@type': 'WebSite', name: 'Hero Drama', url: `${origin(req)}/${locale}`, inLanguage: locale === 'zh' ? 'zh-CN' : 'en' },
      ],
    },
  });
  return send(req, res, 200, html, 'text/html; charset=utf-8');
}

async function browsePage(req, res, locale, url) {
  const web = siteSettings();
  const t = copyFor(locale, web.copy);
  const q = String(url.searchParams.get('q') || '').slice(0, 80);
  const country = ['CN', 'KR'].includes(url.searchParams.get('country') || '') ? url.searchParams.get('country') : '';
  const genre = String(url.searchParams.get('g') || '').slice(0, 60);
  const page = Math.max(1, parseInt(url.searchParams.get('page') || '1', 10) || 1);
  const result = await data.browse({ q, country, genre, page, per: 24 });
  const ctx = await context(locale, t);
  const d = { page: result };
  const body = P.renderBrowse({ locale, t, d, ctx, query: { q, country, genre } });
  const title = `${t.discover.title}${q ? ` · ${q}` : ''}｜Hero Drama`;
  const description = locale === 'zh'
    ? `Hero Drama 片库：${result.total} 部中国与韩国竖屏短剧，按地区筛选与搜索。`
    : `The Hero Drama library: ${result.total} Chinese and Korean vertical series, with region filters and search.`;
  const html = V.layout({
    locale, t, title, description,
    canonical: `${origin(req)}/${locale}/browse${page > 1 ? `?page=${page}` : ''}`,
    body, ctx,
    alternate: { lang: locale === 'zh' ? 'en' : 'zh-CN', href: `${origin(req)}/${locale === 'zh' ? 'en' : 'zh'}/browse` },
  });
  return send(req, res, 200, html, 'text/html; charset=utf-8');
}

async function seriesPage(req, res, locale, slug) {
  const web = siteSettings();
  const t = copyFor(locale, web.copy);
  const s = await data.bySlug(slug);
  if (!s) return notFoundPage(req, res, locale, t, 404);
  const ctx = await context(locale, t);
  const preview = await data.previewEpisode(s);
  const [moreRows, playable] = await Promise.all([
    s.genreId ? data.byGenreSlug((await data.genres()).find((g) => g.id === s.genreId)?.slug || '', 5) : Promise.resolve([]),
    data.playableCount(s.id),
  ]);
  const more = (moreRows.length ? moreRows : await data.newest(5)).filter((r) => r.id !== s.id).slice(0, 4);
  const d = { series: s, preview, more, playable };
  const body = P.renderSeries({ locale, t, d, ctx });
  const name = P.titleOf(s, locale);
  const title = `${name}｜Hero Drama`;
  const description = (locale === 'zh' ? (s.synopsisZh || s.synopsis) : (s.synopsisEn || s.synopsis))
    || (locale === 'zh' ? `${name}，Hero Drama 短剧。共 ${s.totalEpisodes} 集。` : `${name}, a Hero Drama short series. ${s.totalEpisodes} episodes.`);
  const html = V.layout({
    locale, t, title, description,
    canonical: `${origin(req)}/${locale}/series/${encodeURIComponent(s.slug)}`,
    body, ctx,
    ogImage: s.poster && s.poster.src ? s.poster.src : undefined,
    alternate: { lang: locale === 'zh' ? 'en' : 'zh-CN', href: `${origin(req)}/${locale === 'zh' ? 'en' : 'zh'}/series/${encodeURIComponent(s.slug)}` },
    jsonLd: {
      '@context': 'https://schema.org',
      '@type': 'TVSeries',
      name: locale === 'zh' ? (s.titleZh || s.title) : (s.titleEn || s.title),
      alternateName: s.titleEn || s.title,
      numberOfEpisodes: Number(s.totalEpisodes) || undefined,
      inLanguage: s.language || undefined,
      image: s.poster && s.poster.src ? s.poster.src : undefined,
      url: `${origin(req)}/${locale}/series/${encodeURIComponent(s.slug)}`,
    },
  });
  return send(req, res, 200, html, 'text/html; charset=utf-8');
}

async function cmsPage(req, res, locale, slug) {
  const web = siteSettings();
  const t = copyFor(locale, web.copy);
  const page = await data.pageBySlug(slug, locale);
  if (!page) return notFoundPage(req, res, locale, t, 404);
  const ctx = await context(locale, t);
  const body = P.renderPage({ locale, t, page });
  const html = V.layout({
    locale, t, title: `${page.title}｜Hero Drama`, description: page.title,
    canonical: `${origin(req)}/${locale}/p/${encodeURIComponent(slug)}`, body, ctx,
  });
  return send(req, res, 200, html, 'text/html; charset=utf-8');
}

async function notFoundPage(req, res, locale, t, status) {
  const copy = t || copyFor(locale || DEFAULT_LOCALE, siteSettings().copy);
  const loc = locale || DEFAULT_LOCALE;
  const ctx = await context(loc, copy);
  const body = P.renderNotFound({ locale: loc, t: copy });
  const html = V.layout({ locale: loc, t: copy, title: `404｜Hero Drama`, description: copy.notFound.text, canonical: `${origin(req)}/${loc}`, body, ctx });
  return send(req, res, status || 404, html, 'text/html; charset=utf-8');
}

/* -------------------------------------------------------------- static --- */

function serveAsset(req, res, rel) {
  // Two shapes reach here: /site/site.css (a file in assets/) and
  // /site/assets/img/x.png (the design's own relative URLs). Both resolve
  // inside assets/, and anything that tries to leave it is refused.
  const stripped = String(rel || '').replace(/^assets\//, '');
  const clean = path.normalize(stripped).replace(/^([.][.][/\\])+/, '');
  const file = path.join(ASSETS, clean);
  if (!file.startsWith(ASSETS + path.sep)) return false;
  const ext = path.extname(file).toLowerCase();
  if (!MIME[ext]) return false;
  let stat;
  try { stat = fs.statSync(file); } catch { return false; }
  if (!stat.isFile()) return false;
  const immutable = ext === '.woff2' || ext === '.png' || ext === '.webp';
  const type = MIME[ext];
  const cache = immutable ? 'public, max-age=31536000, immutable' : 'public, max-age=300';
  const etag = `W/"${stat.size.toString(16)}-${Math.floor(stat.mtimeMs).toString(16)}"`;
  if (req.headers['if-none-match'] === etag) {
    res.writeHead(304, { ETag: etag, 'Cache-Control': cache });
    res.end();
    return true;
  }
  const compress = ext === '.css' || ext === '.js' || ext === '.svg';
  const body = fs.readFileSync(file);
  return send(req, res, 200, body, type, { cache, compress });
}

/* -------------------------------------------------------------- routes --- */

async function sitemap(req, res) {
  const base = origin(req);
  const rows = await data.newest(5000);
  const urls = [];
  for (const loc of LOCALES) {
    urls.push(`<url><loc>${base}/${loc}</loc><changefreq>daily</changefreq><priority>1.0</priority></url>`);
    urls.push(`<url><loc>${base}/${loc}/browse</loc><changefreq>daily</changefreq><priority>0.8</priority></url>`);
  }
  for (const s of rows) {
    for (const loc of LOCALES) {
      urls.push(`<url><loc>${base}/${loc}/series/${encodeURIComponent(s.slug)}</loc><changefreq>weekly</changefreq><priority>0.6</priority></url>`);
    }
  }
  const xml = `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls.join('\n')}\n</urlset>\n`;
  return send(req, res, 200, xml, 'application/xml; charset=utf-8', { cache: 'public, max-age=3600' });
}

async function handle(req, res, url) {
  const p = url.pathname;
  if (req.method !== 'GET' && req.method !== 'HEAD') return false;

  if (p === '/robots.txt') {
    const body = `User-agent: *\nAllow: /\nDisallow: /api/\nDisallow: /admin\nSitemap: ${origin(req)}/sitemap.xml\n`;
    return send(req, res, 200, body, 'text/plain; charset=utf-8', { cache: 'public, max-age=3600' });
  }
  if (p === '/sitemap.xml') return sitemap(req, res);

  if (p === '/site' || p.startsWith('/site/')) {
    // /site/assets/img/x.png -> <web>/assets/img/x.png, so the design's own
    // relative url(assets/...) inside site.css resolves from /site/site.css.
    const rel = p.replace(/^\/site\/?/, '');
    if (serveAsset(req, res, rel)) return true;
    return false;
  }

  // Legal documents live at the bare paths the app and the Play listing use.
  if (LEGAL.has(p)) return legalPage(req, res, 'en', LEGAL.get(p), p);

  // The root picks the default language. A visitor who has chosen a language is
  // already on /zh or /en, so this redirect only runs once.
  if (p === '/') {
    res.writeHead(302, { Location: `/${DEFAULT_LOCALE}`, 'Cache-Control': 'public, max-age=300' });
    res.end();
    return true;
  }

  const locale = localeFrom(p);
  if (!locale) return false;
  const rest = p.slice(locale.length + 1) || '/';

  if (LEGAL.has(rest)) return legalPage(req, res, locale, LEGAL.get(rest), `/${locale}${rest}`);
  if (rest === '/' || rest === '') return homePage(req, res, locale);
  if (rest === '/browse' || rest === '/browse/') return browsePage(req, res, locale, url);
  const series = /^\/series\/([^/]+)\/?$/.exec(rest);
  if (series) return seriesPage(req, res, locale, decodeURIComponent(series[1]));
  const cms = /^\/p\/([^/]+)\/?$/.exec(rest);
  if (cms) return cmsPage(req, res, locale, decodeURIComponent(cms[1]));

  return notFoundPage(req, res, locale, null, 404);
}

module.exports = { handle };
