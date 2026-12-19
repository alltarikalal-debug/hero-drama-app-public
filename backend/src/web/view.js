'use strict';
/**
 * HTML for the public site (WS-WEB).
 *
 * The markup keeps the owner's design class names exactly (card, poster, t10,
 * pick, bento, rev, flow, trust, footer…) because the stylesheet is his, carried
 * over from the design with the fonts self-hosted. Anything that reads data takes
 * it as an argument; nothing here queries the database.
 */

const { esc, attr } = (() => {
  const map = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };
  const esc = (v) => String(v === null || v === undefined ? '' : v).replace(/[&<>"']/g, (c) => map[c]);
  const attr = (v) => esc(v);
  return { esc, attr };
})();

const ICON = {
  play: '<svg aria-hidden="true" fill="currentColor" viewBox="0 0 24 24"><path d="M7 4.6v14.8a1 1 0 0 0 1.53.85l11.8-7.4a1 1 0 0 0 0-1.7L8.53 3.75A1 1 0 0 0 7 4.6Z"/></svg>',
  arrow: '<svg aria-hidden="true" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" viewBox="0 0 24 24"><path d="M5 12h14M13 6l6 6-6 6"/></svg>',
  search: '<svg aria-hidden="true" fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="2" viewBox="0 0 24 24"><circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/></svg>',
  facebook: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M14 8h3V4h-3a4 4 0 0 0-4 4v3H7v4h3v6h4v-6h3l1-4h-4V8.5c0-.3.2-.5.5-.5z"/></svg>',
  instagram: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="3" width="18" height="18" rx="5"/><circle cx="12" cy="12" r="4"/><path d="M17.5 6.5h.01"/></svg>',
  phone: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2z"/></svg>',
  shield: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z"/><path d="m9 12 2 2 4-4"/></svg>',
  lock: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="5" y="11" width="14" height="9" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/></svg>',
  globe: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18"/></svg>',
  captions: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="6" width="18" height="12" rx="2"/><path d="M7 12h4M7 15h8M15 12h2"/></svg>',
  building: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 21V5l8-2v18M12 9h8v12M8 8h.01M8 12h.01M8 16h.01M16 13h.01M16 17h.01M2 21h20"/></svg>',
  pin: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 21s7-6.2 7-11a7 7 0 0 0-14 0c0 4.8 7 11 7 11z"/><circle cx="12" cy="10" r="2.5"/></svg>',
  close: '<svg aria-hidden="true" fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.6" viewBox="0 0 14 14"><path d="M2 2l10 10M12 2 2 12"/></svg>',
};

/* ------------------------------------------------------------- pieces --- */

/**
 * A poster <img>. `sizes` is the CSS width hint for srcset; width/height come
 * from the media row so the browser reserves the box and the page does not jump
 * while posters load on a slow connection.
 */
function posterImg(s, { sizes = '(max-width:760px) 45vw, 300px', lazy = true, cls = '', alt = '' } = {}) {
  const p = s.poster || {};
  if (!p.src) {
    return `<span class="no-poster" role="img" aria-label="${attr(alt || '暂无海报')}"><em>${esc(alt || '暂无海报')}</em></span>`;
  }
  const dims = p.width && p.height ? ` width="${p.width}" height="${p.height}"` : '';
  const srcset = p.srcset ? ` srcset="${attr(p.srcset)}" sizes="${attr(sizes)}"` : '';
  return `<img${cls ? ` class="${cls}"` : ''} src="${attr(p.src)}"${srcset}${dims} alt="${attr(alt)}" loading="${lazy ? 'lazy' : 'eager'}" decoding="async">`;
}

/** One catalogue card, exactly the design's .card/.poster/.card-info shape. */
function card(s, ctx) {
  const { t, href } = ctx;
  const title = ctx.titleOf(s);
  const meta = ctx.metaOf(s);
  return `<article class="card" data-id="${attr(s.id)}">
  <a class="poster" href="${attr(href(s))}" aria-label="${attr(title)}">
    ${posterImg(s, { alt: title, sizes: '(max-width:520px) 45vw, (max-width:1000px) 30vw, 300px' })}
    <span class="orb">${ICON.play}</span>
  </a>
  <div class="card-info">
    <h3><a href="${attr(href(s))}">${esc(title)}</a></h3>
    <p>${esc(s.genreLabel || '')}</p>
    <div class="card-meta">${meta.map((m) => `<span>${esc(m)}</span>`).join('')}</div>
  </div>
</article>`;
}

/** The numbered ranking tile (.tc). */
function rankTile(s, i, ctx) {
  const title = ctx.titleOf(s);
  return `<a class="tc" href="${attr(ctx.href(s))}">
  <b>${i + 1}</b>
  ${posterImg(s, { alt: title, sizes: '(max-width:760px) 60vw, 270px' })}
  <strong>${esc(title)}</strong>
  <small>${esc(ctx.metaOf(s).join(' · '))}</small>
</a>`;
}

/** The compact rank row used beside the featured pick (.rank). */
function rankRow(s, i, ctx) {
  const title = ctx.titleOf(s);
  const score = Number(s.ratingAvg) > 0 ? `★ ${Number(s.ratingAvg).toFixed(1)}` : (Number(s.rankScore) > 0 ? `${ctx.t.trending.score} ${s.rankScore}` : ctx.t.trending.noScore);
  return `<li><a href="${attr(ctx.href(s))}">
    <span class="n" aria-hidden="true">${i + 1}</span>
    ${posterImg(s, { alt: title, sizes: '70px' })}
    <span><strong>${esc(title)}</strong><small>${esc(ctx.metaOf(s).join(' · '))}</small><span class="score">${esc(score)}</span></span>
  </a></li>`;
}

function topbar(locale, t, ctx) {
  const other = locale === 'zh' ? 'en' : 'zh';
  return `<header class="topbar" id="topbar">
<div class="shell topbar-in">
<a class="brand" href="/${locale}" aria-label="Hero Drama">
  <img src="/site/assets/img/logo-mark.png" alt="" width="40" height="40">
  <span>${esc(t.brand)}</span>
</a>
<nav class="nav" id="nav" aria-label="${attr(t.nav.discover)}">
  <a href="/${locale}#discover">${esc(t.nav.discover)}</a>
  <a href="/${locale}#trending">${esc(t.nav.trending)}</a>
  <a href="/${locale}/browse">${esc(t.nav.genres)}</a>
  <a href="/${locale}#about">${esc(t.nav.about)}</a>
  <a href="/${locale}#contact">${esc(t.nav.contact)}</a>
</nav>
<div class="actions">
  <a class="lang" href="${attr(ctx.switchHref)}" hreflang="${other}" aria-label="${attr(t.langSwitchLabel)}">${esc(t.langSwitch)}</a>
  <a class="btn btn-red btn-sm join" href="/${locale}#app">${esc(t.join)}</a>
  <button class="menu-btn" id="menuBtn" type="button" aria-controls="nav" aria-expanded="false" aria-label="menu"><i></i></button>
</div>
</div>
</header>`;
}

function footer(locale, t, ctx) {
  const links = (ctx.footerLinks || []).map((l) => `<a href="${attr(l.url)}">${esc(l.label)}</a>`).join('');
  const soc = [
    ctx.social.facebook ? `<a href="${attr(ctx.social.facebook)}" target="_blank" rel="noopener" aria-label="Facebook">${ICON.facebook}</a>` : '',
    ctx.social.instagram ? `<a href="${attr(ctx.social.instagram)}" target="_blank" rel="noopener" aria-label="Instagram">${ICON.instagram}</a>` : '',
  ].join('');
  return `<footer class="footer" id="about">
<div class="shell footer-top">
  <span>${esc(t.footer.rights)}</span>
  <div class="soc">${soc}</div>
  <nav class="footer-links" aria-label="footer">${links}</nav>
</div>
<div class="shell fmark">
  <a href="/${locale}" aria-label="Hero Drama"><img src="/site/assets/img/logo-mark.png" alt="Hero Drama" width="96" height="96" loading="lazy"></a>
  <p>${esc(t.footer.tagline)}</p>
</div>
<div class="wordmark" aria-hidden="true">Hero Drama</div>
</footer>`;
}

/** One dialog, used for the "coming soon" and Plus notes. */
function dialog(t) {
  return `<dialog id="dlg" aria-labelledby="dlgTitle">
<button class="dlg-x" id="dlgX" type="button" aria-label="${attr(t.player.close)}">${ICON.close}</button>
<div class="dlg"><div class="dlg-body"><h3 id="dlgTitle"></h3><p id="dlgText"></p>
<button class="btn btn-red" id="dlgCta" type="button"><span>${esc(t.player.close)}</span></button></div></div>
</dialog>`;
}

/**
 * The page shell. `body` is the finished main content.
 *
 * Order matters for a phone on a poor connection: the stylesheet is one file,
 * the two fonts that are actually used above the fold are preloaded, and the
 * script is deferred so it never blocks the first paint.
 */
function layout({ locale, t, title, description, canonical, alternate, body, ctx, jsonLd, ogImage }) {
  const htmlLang = locale === 'zh' ? 'zh-CN' : 'en';
  return `<!doctype html>
<html lang="${htmlLang}" dir="ltr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>${esc(title)}</title>
<meta name="description" content="${attr(description)}">
<meta name="theme-color" content="#070506">
<meta name="color-scheme" content="dark">
<link rel="canonical" href="${attr(canonical)}">
${alternate ? `<link rel="alternate" hreflang="${alternate.lang}" href="${attr(alternate.href)}">` : ''}
<meta property="og:type" content="website">
<meta property="og:title" content="${attr(title)}">
<meta property="og:description" content="${attr(description)}">
<meta property="og:url" content="${attr(canonical)}">
<meta property="og:site_name" content="Hero Drama">
${ogImage ? `<meta property="og:image" content="${attr(ogImage)}">` : ''}
<link rel="icon" href="/site/assets/img/favicon.png" type="image/png">
<link rel="apple-touch-icon" href="/site/assets/img/apple-touch-icon.png">
<link rel="preload" as="font" type="font/woff2" href="/site/assets/fonts/hanken-latin.woff2" crossorigin>
<link rel="preload" as="font" type="font/woff2" href="/site/assets/fonts/instrument-latin.woff2" crossorigin>
<link rel="stylesheet" href="/site/site.css?v=1">
${jsonLd ? `<script type="application/ld+json">${JSON.stringify(jsonLd)}</script>` : ''}
<script src="/site/site.js?v=1" defer></script>
</head>
<body>
<a class="skip-link" href="#top">${esc(t.skip)}</a>
<div class="grain" aria-hidden="true"></div>
<div class="prog" id="prog"></div>
${topbar(locale, t, ctx)}
<main id="top">
${body}
</main>
${footer(locale, t, ctx)}
${dialog(t)}
</body>
</html>`;
}

module.exports = { esc, attr, ICON, posterImg, card, rankTile, rankRow, topbar, footer, dialog, layout };
