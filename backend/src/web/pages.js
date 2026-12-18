'use strict';
/**
 * The site's pages (WS-WEB).
 *
 * Each section below is one of the design's sections, rendered from rows. Where
 * the design had a made-up number or an invented quote, the section now renders
 * a counted value or is not rendered at all; the list of those decisions is in
 * the report, not hidden in the code.
 */

const V = require('./view');
const { esc, attr, ICON, posterImg, card, rankTile, rankRow } = V;

const COUNTRY = { CN: 'CN', KR: 'KR' };

/* ------------------------------------------------------------ helpers --- */

function titleOf(s, locale) {
  if (locale === 'zh') return s.titleZh || s.title || s.titleEn || s.slug;
  return s.titleEn || s.title || s.titleZh || s.slug;
}

function subTitle(s, locale) {
  // The other language, shown under the main title: both matter to the owner.
  if (locale === 'zh') return s.titleEn && s.titleEn !== titleOf(s, locale) ? s.titleEn : '';
  return s.titleZh && s.titleZh !== titleOf(s, locale) ? s.titleZh : '';
}

function countryLabel(s, t, locale) {
  if (!s.country) return '';
  const map = t.series.country || {};
  if (map[s.country]) return map[s.country];
  if (locale === 'en' && s.countryName) return s.countryName;
  return s.country;
}

function episodesLabel(s, t) {
  const n = Number(s.totalEpisodes) || 0;
  return t.series.episodes.replace('{n}', String(n));
}

function makeCtx({ locale, t, genresById }) {
  const ctx = {
    t,
    locale,
    href: (s) => `/${locale}/series/${encodeURIComponent(s.slug)}`,
    titleOf: (s) => titleOf(s, locale),
    metaOf: (s) => {
      const out = [];
      if (Number(s.totalEpisodes)) out.push(episodesLabel(s, t));
      const c = countryLabel(s, t, locale);
      if (c) out.push(c);
      return out;
    },
    switchHref: '/',
    footerLinks: [],
    social: {},
    // The browse page needs the genre list itself (not just a per-series label),
    // so a visitor can filter by a genre the catalogue actually uses.
    genres: [...((genresById && genresById.values) ? genresById.values() : [])]
      .sort((a, b) => (Number(a.sortOrder) || 0) - (Number(b.sortOrder) || 0))
      .map((g) => ({ slug: g.slug, name: locale === 'zh' ? (g.nameZh || g.name) : g.name })),
  };
  ctx.genreLabel = (s) => {
    const g = s.genreId ? genresById && genresById.get(s.genreId) : null;
    if (!g) return '';
    return locale === 'zh' ? (g.nameZh || g.name) : g.name;
  };
  return ctx;
}

/* ----------------------------------------------------------- sections --- */

function hero(locale, t, d, ctx) {
  const lines = (t.hero.lines || []).map((l) => `<span class="ln"><span>${esc(l)}</span></span>`).join('');
  const film = d.featured
    ? `<a class="hero-film" href="${attr(ctx.href(d.featured))}" aria-label="${attr(ctx.titleOf(d.featured))}">${posterImg(d.featured, { lazy: false, sizes: '(max-width:760px) 36vw, 390px', alt: ctx.titleOf(d.featured) })}</a>`
    : '';
  return `<section class="hero">
${film}
<div class="shell hero-in"><div class="hero-copy">
<h1 class="display">${lines}</h1>
<p class="lede">${esc(t.hero.lede)}</p>
<div class="hero-btns">
<a class="btn btn-red" id="startBtn" href="${locale === 'zh' ? '/zh/browse' : '/en/browse'}"><span>${esc(t.hero.watch)}</span>${ICON.arrow}</a>
<a class="btn btn-line" id="trailerBtn" href="#discover">${ICON.play}<span>${esc(t.hero.browse)}</span></a>
</div>
<div class="facts">${(t.hero.facts || []).map((f) => `<span>${esc(f)}</span>`).join('')}</div>
</div></div>
</section>`;
}

// A user number is only worth showing once it is a positive. Below this many
// real accounts the strip carries the three catalogue numbers and nothing else:
// no placeholder, no dash, no "be the first".
const USER_STAT_MIN = 100;

function numbers(t, d) {
  const c = d.counts;
  // Every figure here is counted from rows on this request; nothing is cached
  // and nothing is written into a template.
  const rows = [
    { n: c.total, label: t.numbers.labels[0] },
    { n: c.episodes, label: t.numbers.labels[3] },
    { n: c.hours, label: t.numbers.hours },
  ];
  if (typeof c.users === 'number' && c.users >= USER_STAT_MIN) rows.push({ n: c.users, label: t.numbers.users });
  return `<section class="numbers" aria-label="${attr(t.numbers.labels[0])}"><div class="shell numbers-in">
${rows.map((r) => `<div class="num"><b>${esc(String(r.n))}</b><span>${esc(r.label || '')}</span></div>`).join('\n')}
</div></section>`;
}

function marquee(t, d) {
  const words = (d.genres || []).map((g) => (t === null ? g.name : g.name)).filter(Boolean);
  if (words.length < 3) return '';
  const one = words.map((w) => `<span>${esc(w)}</span>`).join('');
  return `<div class="mq" aria-hidden="true"><div>${one}${one}</div></div>`;
}

function trendingSection(locale, t, d, ctx) {
  const pick = d.featured;
  if (!pick) return '';
  const rank = d.trending.slice(0, 3);
  const pickTitle = ctx.titleOf(pick);
  const meta = ctx.metaOf(pick);
  return `<section class="block shell" id="trending">
<div class="head"><div><h2 class="h2">${esc(t.trending.title)}</h2><p class="lede">${esc(t.trending.lede)}</p></div></div>
<div class="pick">
  <article class="pick-main">
    ${posterImg(pick, { lazy: false, sizes: '(max-width:1000px) 100vw, 640px', alt: pickTitle })}
    <div class="pick-copy">
      <span class="badge">${esc(t.trending.badge)}</span>
      <h3>${esc(pickTitle)}</h3>
      ${subTitle(pick, locale) ? `<p class="pick-sub">${esc(subTitle(pick, locale))}</p>` : ''}
      <div class="pick-meta">${meta.map((m) => `<span>${esc(m)}</span>`).join('')}</div>
      <a class="btn btn-red" href="${attr(ctx.href(pick))}">${ICON.play}<span>${esc(t.trending.play)}</span></a>
    </div>
  </article>
  <aside class="rank-panel" aria-labelledby="rank-h">
    <div class="rank-head"><h3 id="rank-h">${esc(t.trending.rankHead)}</h3><span class="live">${esc(t.trending.live)}</span></div>
    <ol class="rank">${rank.map((s, i) => rankRow(s, i, ctx)).join('')}</ol>
  </aside>
</div>
</section>`;
}

function latestSection(locale, t, d, ctx) {
  const rows = d.latest.slice(0, 3);
  if (!rows.length) return '';
  return `<section class="block shell" aria-labelledby="resume-h">
<div class="head"><div><h2 class="h2" id="resume-h">${esc(t.latest.title)}</h2><p class="lede">${esc(t.latest.lede)}</p></div><a class="link" href="/${locale}/browse">${esc(t.latest.all)}</a></div>
<div class="resume">${rows.map((s) => `<a class="resume-card" href="${attr(ctx.href(s))}">
  <div class="resume-thumb">${posterImg(s, { alt: ctx.titleOf(s), sizes: '220px' })}</div>
  <div class="resume-info"><strong>${esc(ctx.titleOf(s))}</strong><span>${esc(ctx.metaOf(s).join(' · '))}</span></div>
</a>`).join('')}</div>
</section>`;
}

function cardGrid(rows, ctx) {
  return `<div class="grid">${rows.map((s) => card(s, ctx)).join('')}</div>`;
}

function discoverSection(locale, t, d, ctx) {
  const rows = d.discoverRows || [];
  const count = t.discover.count.replace('{n}', String(d.counts.total));
  return `<section class="block shell" id="discover">
<div class="head"><div><h2 class="h2">${esc(t.discover.title)}</h2><p class="lede">${esc(t.discover.lede)}</p></div></div>
<div class="tools">
  <div class="chips" id="categories" role="group" aria-label="${attr(t.discover.all)}">
    <a class="chip" href="/${locale}/browse" aria-pressed="true">${esc(t.discover.all)}</a>
    <a class="chip" href="/${locale}/browse?country=CN">${esc(t.discover.cn)}</a>
    <a class="chip" href="/${locale}/browse?country=KR">${esc(t.discover.kr)}</a>
  </div>
  <form class="search" action="/${locale}/browse" method="get" role="search">
    <span class="sr">${esc(t.discover.search)}</span>${ICON.search}
    <input id="search" type="search" name="q" placeholder="${attr(t.discover.search)}" autocomplete="off">
  </form>
</div>
<p class="count" id="count" aria-live="polite">${esc(count)}</p>
${cardGrid(rows, ctx)}
<div class="more-row"><a class="btn btn-line" href="/${locale}/browse">${esc(t.discover.more)}</a></div>
</section>`;
}

function plusSection(t) {
  return `<section class="block shell" aria-labelledby="plus-h">
<div class="plus">
  <div class="plus-copy">
    <h2 class="h2" id="plus-h">${esc(t.plus.title)}</h2>
    <p class="lede">${esc(t.plus.lede)}</p>
    <button class="btn btn-brass" data-modal="plus" data-title="${attr(t.modal.plus.title)}" data-text="${attr(t.modal.plus.text)}" type="button"><span>${esc(t.plus.cta)}</span>${ICON.arrow}</button>
    <p class="plus-sub">${esc(t.plus.sub)}</p>
  </div>
  <div class="perks">${(t.plus.perks || []).map((p) => `<div class="perk"><b>${esc(p.b)}</b><span>${esc(p.s)}</span></div>`).join('')}</div>
</div>
</section>`;
}

function rankSection(locale, t, d, ctx) {
  const rows = d.ranking.slice(0, 6);
  if (rows.length < 3) return '';
  return `<section class="block shell rv" id="top10">
<div class="head"><div><h2 class="h2">${esc(t.top.title)}</h2><p class="lede">${esc(t.top.lede)}</p></div></div>
<div class="t10" id="t10">${rows.map((s, i) => rankTile(s, i, ctx)).join('')}</div>
</section>`;
}

function premiereSection(locale, t, d, ctx) {
  const s = d.upcoming;
  if (!s) return '';
  const when = Date.parse(s.publishedAt);
  if (!Number.isFinite(when)) return '';
  return `<section class="block shell rv">
<div class="prem">
  ${posterImg(s, { alt: ctx.titleOf(s), sizes: '100vw' })}
  <div class="prem-in">
    <div>
      <span class="badge">${esc(t.premiere.badge)}</span>
      <h2 class="h2" style="margin:16px 0 10px">${esc(ctx.titleOf(s))}</h2>
      <p class="lede">${esc(t.premiere.lede)}</p>
    </div>
    <div>
      <div class="cd" id="cd" data-at="${attr(new Date(when).toISOString())}">
        <div><b>--</b><small>天</small></div><div><b>--</b><small>时</small></div><div><b>--</b><small>分</small></div><div><b>--</b><small>秒</small></div>
      </div>
      <a class="btn btn-red" href="${attr(ctx.href(s))}" style="margin-top:18px">${esc(t.premiere.cta)}</a>
    </div>
  </div>
</div>
</section>`;
}

function experienceSection(locale, t, d, ctx) {
  const slides = d.latest.slice(0, 4);
  if (slides.length < 2) return '';
  return `<section class="block shell rv" id="experience">
<div class="stage">
  <div>
    <h2 class="h2">${esc(t.why.title)}</h2>
    <p class="lede">${esc(t.experience.caption)}</p>
  </div>
  <div class="phone"><div class="scr">
    <div class="bars" id="bars"><i></i><i></i><i></i><i></i></div>
    ${slides.map((s, i) => posterImg(s, { cls: i === 0 ? 'on' : '', alt: ctx.titleOf(s), sizes: '320px' }).replace('<img', `<img data-t="${attr(ctx.titleOf(s))}" data-s="${attr(ctx.metaOf(s).join(' · '))}"`)).join('')}
    <div class="cap"><b id="capT"></b><small id="capS"></small></div>
  </div></div>
</div>
</section>`;
}

function whySection(locale, t, d, ctx) {
  const items = t.why.items || [];
  const img = d.latest[0];
  const img2 = d.latest[1];
  return `<section class="block shell rv" id="why">
<div class="head"><div><h2 class="h2">${esc(t.why.title)}</h2><p class="lede">${esc(t.why.lede)}</p></div></div>
<div class="bento">
  ${img ? `<div class="bt img w2 h2r">${posterImg(img, { alt: ctx.titleOf(img), sizes: '(max-width:1000px) 50vw, 560px' })}<h3>${esc(items[0].t)}</h3><p>${esc(items[0].s)}</p></div>` : ''}
  ${items.slice(1, 3).map((it) => `<div class="bt"><div class="big">${esc(it.big)}</div><h3>${esc(it.t)}</h3><p>${esc(it.s)}</p></div>`).join('')}
  ${items[3] ? `<div class="bt w2"><div class="big">${esc(items[3].big)}</div><h3>${esc(items[3].t)}</h3><p>${esc(items[3].s)}</p></div>` : ''}
  ${img2 ? `<div class="bt img w2">${posterImg(img2, { alt: ctx.titleOf(img2), sizes: '(max-width:1000px) 50vw, 560px' })}<h3>${esc(t.creator.title)}</h3><p>${esc(t.creator.lede)}</p></div>` : ''}
</div>
</section>`;
}

function voicesSection(t, d) {
  const c = d.counts;
  const rows = [
    { n: c.total, label: t.numbers.labels[0], sub: `${t.discover.cn} ${c.cn}` },
    { n: c.kr, label: t.numbers.labels[2], sub: `${t.discover.kr}` },
    { n: c.episodes, label: t.numbers.labels[3], sub: '' },
  ];
  return `<section class="block shell rv" id="voices">
<div class="head"><div><h2 class="h2">${esc(t.voices.title)}</h2><p class="lede">${esc(t.voices.lede)}</p></div></div>
<div class="rev">${rows.map((r) => `<div class="q"><b>${esc(String(r.n))}</b><p>${esc(r.label)}</p><small>${esc(r.sub)}</small></div>`).join('')}</div>
</section>`;
}

function moodSection(locale, t, d, ctx) {
  const chips = (t.mood.chips || []).filter((c) => (d.genresBySlug || {})[c.genre]);
  if (chips.length < 2) return '';
  const first = chips[0];
  const rows = (d.genrePicks || []).slice(0, 2);
  return `<section class="block shell rv" id="mood">
<div class="head"><div><h2 class="h2">${esc(t.mood.title)}</h2><p class="lede">${esc(t.mood.lede)}</p></div></div>
<div class="chips" id="moods">${chips.map((c, i) => `<a class="chip" href="/${locale}/browse?g=${attr(c.genre)}" aria-pressed="${i === 0 ? 'true' : 'false'}">${esc(c.label)}</a>`).join('')}</div>
${rows.length ? `<div class="mres">${rows.map((s) => card(s, ctx)).join('')}</div>` : ''}
</section>`;
}

function plansSection(t) {
  const list = t.plans.list || [];
  return `<section class="block shell rv" id="plans">
<div class="head"><div><h2 class="h2">${esc(t.plans.title)}</h2><p class="lede">${esc(t.plans.lede)}</p></div></div>
<div class="price">${list.map((p) => `<div class="pl${p.hot ? ' hot' : ''}">
  ${p.hot ? `<span class="badge">${esc(p.hotLabel || '')}</span>` : ''}
  <h3>${esc(p.name)}</h3>
  <div class="pr">${p.price ? `${esc(p.price)}<small>${esc(p.unit || '')}</small>` : esc(t.plans.tba || '')}</div>
  <ul>${(p.items || []).map((i) => `<li>${esc(i)}</li>`).join('')}</ul>
  <button class="btn ${p.hot ? 'btn-brass' : 'btn-line'}" data-modal="plus" data-title="${attr(t.modal.plus.title)}" data-text="${attr(t.modal.plus.text)}" type="button">${esc(p.cta)}</button>
</div>`).join('')}</div>
</section>`;
}

function appSection(locale, t, d) {
  const links = d.storeLinks || {};
  const ios = links.ios ? `<a class="btn btn-red" href="${attr(links.ios)}" target="_blank" rel="noopener">${esc(t.app.ios)}</a>` : `<button class="btn btn-red is-soon" type="button" aria-disabled="true" data-title="${attr(t.modal.soon.title)}" data-text="${attr(t.app.note)}">${esc(t.app.ios)} · ${esc(t.app.soon)}</button>`;
  const and = links.android ? `<a class="btn btn-line" href="${attr(links.android)}" target="_blank" rel="noopener">${esc(t.app.android)}</a>` : `<button class="btn btn-line is-soon" type="button" aria-disabled="true" data-title="${attr(t.modal.soon.title)}" data-text="${attr(t.app.note)}">${esc(t.app.android)} · ${esc(t.app.soon)}</button>`;
  return `<section class="block shell rv" id="app">
<div class="app">
  <div><h2 class="h2">${esc(t.app.title)}</h2><p class="lede">${esc(t.app.lede)}</p><p class="soon-note">${esc(t.app.note)}</p></div>
  <div class="app-btns">${ios}${and}</div>
</div>
</section>`;
}

function faqSection(t, d) {
  if (!d.faqs || !d.faqs.length) return '';
  return `<section class="block shell rv" id="faq">
<div class="head"><div><h2 class="h2">${esc(t.faq.title)}</h2></div></div>
<div class="faq">${d.faqs.map((f) => `<details><summary>${esc(f.q)}</summary><p>${esc(f.a)}</p></details>`).join('')}</div>
</section>`;
}

function ctaSection(locale, t) {
  return `<section class="block shell rv">
<div class="cta"><h2 class="h2">${esc(t.cta.title)}</h2><p class="lede">${esc(t.cta.lede)}</p>
<a class="btn btn-red" href="/${locale}/browse">${esc(t.cta.join)}</a>
<button class="btn btn-line" data-modal="plus" data-title="${attr(t.modal.plus.title)}" data-text="${attr(t.modal.plus.text)}" type="button">${esc(t.cta.plus)}</button></div>
</section>`;
}

function creatorSection(locale, t, d, ctx) {
  const tiles = d.latest.slice(0, 3);
  return `<section class="block shell" id="creator">
<div class="creators">
  <div>
    <h2 class="h2">${esc(t.creator.title)}</h2>
    <p class="lede">${esc(t.creator.lede)}</p>
    <button class="btn btn-line" data-modal="creator" data-title="${attr(t.modal.creator.title)}" data-text="${attr(t.modal.creator.text)}" type="button"><span>${esc(t.creator.cta)}</span>${ICON.arrow}</button>
  </div>
  <div class="board">${tiles.map((s, i) => `<div class="tile${i === 0 ? ' tall' : ''}">${posterImg(s, { alt: ctx.titleOf(s), sizes: '300px' })}<div><strong>${esc(ctx.titleOf(s))}</strong><span>${esc(ctx.metaOf(s).join(' · '))}</span></div></div>`).join('')}</div>
</div>
</section>`;
}

function processSection(t) {
  return `<section class="block shell" id="process">
<div class="head"><div><h2 class="h2">${esc(t.process.title)}</h2><p class="lede">${esc(t.process.lede)}</p></div></div>
<div class="flow">${(t.process.steps || []).map((s) => `<div class="fs"><b>${esc(s.b)}</b><span>${esc(s.s)}</span></div>`).join('')}</div>
</section>`;
}

function trustSection(t) {
  const icons = [ICON.shield, ICON.lock, ICON.captions, ICON.globe];
  return `<div class="shell"><div class="trust rv">${(t.trust || []).map((x, i) => `<div>${icons[i] || ICON.shield}<p><b>${esc(x.b)}</b><span>${esc(x.s)}</span></p></div>`).join('')}</div></div>`;
}

function contactSection(locale, t, d) {
  const c = t.contact;
  const L = c.labels;
  const social = d.social || {};
  const rows = [];
  rows.push({ icon: ICON.building, label: L.company, value: d.company || c.company });
  rows.push({ icon: ICON.globe, label: L.brand, value: c.brandText });
  if (d.location) rows.push({ icon: ICON.pin, label: L.location, value: d.location });
  if (d.phone) rows.push({ icon: ICON.phone, label: L.phone, value: `<a href="tel:${attr(d.phone.replace(/\s/g, ''))}">${esc(d.phone)}</a>`, raw: true });
  if (social.facebook) rows.push({ icon: ICON.facebook, label: L.facebook, value: `<a href="${attr(social.facebook)}" target="_blank" rel="noopener">Facebook</a>`, raw: true });
  if (social.instagram) rows.push({ icon: ICON.instagram, label: L.instagram, value: `<a href="${attr(social.instagram)}" target="_blank" rel="noopener">Instagram</a>`, raw: true });
  return `<section class="block shell" id="contact">
<div class="contact">
  <div>
    <h2 class="h2">${esc(c.title)}</h2>
    <p class="lede">${esc(c.lede)}</p>
    <span class="pillnote">${esc(c.note)}</span>
    <div class="soc">
      ${social.facebook ? `<a href="${attr(social.facebook)}" target="_blank" rel="noopener" aria-label="Facebook">${ICON.facebook}</a>` : ''}
      ${social.instagram ? `<a href="${attr(social.instagram)}" target="_blank" rel="noopener" aria-label="Instagram">${ICON.instagram}</a>` : ''}
    </div>
  </div>
  <dl class="facts-list">${rows.map((r) => `<div class="frow"><dt>${r.icon}${esc(r.label)}</dt><dd>${r.raw ? r.value : `<span>${esc(r.value)}</span>`}</dd></div>`).join('')}</dl>
</div>
</section>`;
}

/* ------------------------------------------------------------- pages --- */

function renderHome({ locale, t, d, ctx }) {
  const sections = [
    hero(locale, t, d, ctx),
    numbers(t, d),
    marquee(t, d),
    trendingSection(locale, t, d, ctx),
    latestSection(locale, t, d, ctx),
    discoverSection(locale, t, d, ctx),
    plusSection(t),
    rankSection(locale, t, d, ctx),
    premiereSection(locale, t, d, ctx),
    experienceSection(locale, t, d, ctx),
    whySection(locale, t, d, ctx),
    voicesSection(t, d),
    moodSection(locale, t, d, ctx),
    plansSection(t),
    appSection(locale, t, d),
    faqSection(t, d),
    ctaSection(locale, t),
    creatorSection(locale, t, d, ctx),
    processSection(t),
    trustSection(t),
    contactSection(locale, t, d),
  ];
  return sections.filter(Boolean).join('\n');
}

function renderBrowse({ locale, t, d, ctx, query }) {
  const rows = d.page.rows;
  const q = query.q || '';
  const country = query.country || '';
  const chip = (label, active, href) => `<a class="chip" href="${attr(href)}" aria-pressed="${active ? 'true' : 'false'}">${esc(label)}</a>`;
  const qs = (over) => {
    const p = new URLSearchParams();
    const merged = { q, country, g: query.genre || '', page: '', ...over };
    for (const [k, v] of Object.entries(merged)) if (v) p.set(k, String(v));
    const s = p.toString();
    return `/${locale}/browse${s ? '?' + s : ''}`;
  };
  const pager = [];
  if (d.page.pages > 1) {
    const cur = d.page.page;
    pager.push(`<nav class="pager" aria-label="pagination">`);
    if (cur > 1) pager.push(`<a class="btn btn-line btn-sm" href="${attr(qs({ page: cur - 1 }))}" rel="prev">${esc(t.discover.prev)}</a>`);
    pager.push(`<span class="pager-n">${esc(t.discover.page.replace('{n}', String(cur)))} / ${esc(String(d.page.pages))}</span>`);
    if (cur < d.page.pages) pager.push(`<a class="btn btn-line btn-sm" href="${attr(qs({ page: cur + 1 }))}" rel="next">${esc(t.discover.next)}</a>`);
    pager.push('</nav>');
  }
  const empty = !rows.length
    ? `<div class="empty show"><h3>${esc(t.discover.emptyTitle)}</h3><p>${esc(t.discover.emptyText)}</p><a class="btn btn-line btn-sm" href="/${locale}/browse">${esc(t.discover.emptyCta)}</a></div>`
    : '';
  return `<section class="block shell" id="discover" style="padding-top:48px">
<div class="head"><div><h1 class="h2">${esc(t.discover.title)}</h1><p class="lede">${esc(t.discover.lede)}</p></div></div>
<div class="tools">
  <div class="chips" id="categories" role="group">
    ${chip(t.discover.all, !country, qs({ country: '', page: '' }))}
    ${chip(t.discover.cn, country === 'CN', qs({ country: 'CN', page: '' }))}
    ${chip(t.discover.kr, country === 'KR', qs({ country: 'KR', page: '' }))}
  </div>
  ${ctx.genres && ctx.genres.length ? `<div class="chips" id="genres" role="group" aria-label="${attr(locale === 'zh' ? '类型' : 'Genres')}">
    ${chip(locale === 'zh' ? '全部类型' : 'All genres', !query.genre, qs({ g: '', page: '' }))}
    ${ctx.genres.map((g) => chip(g.name, query.genre === g.slug, qs({ g: g.slug, page: '' }))).join('')}
  </div>` : ''}
  <form class="search" action="/${locale}/browse" method="get" role="search">
    <span class="sr">${esc(t.discover.search)}</span>${ICON.search}
    <input id="search" type="search" name="q" value="${attr(q)}" placeholder="${attr(t.discover.search)}" autocomplete="off">
    ${country ? `<input type="hidden" name="country" value="${attr(country)}">` : ''}
  </form>
</div>
<p class="count" id="count" aria-live="polite">${esc(t.discover.count.replace('{n}', String(d.page.total)))}</p>
${rows.length ? cardGrid(rows, ctx) : empty}
${pager.join('')}
</section>`;
}

/**
 * The series page.
 *
 * One template, two states: with a playable first episode it renders the
 * preview player; without one it renders the "coming to the app" block. The
 * difference is `d.preview`, and nothing else: the day he adds an episode to a
 * series, the same page starts showing the player.
 */
function renderSeries({ locale, t, d, ctx }) {
  const s = d.series;
  const title = ctx.titleOf(s);
  const sub = subTitle(s, locale);
  const rows = [];
  if (Number(s.totalEpisodes)) rows.push([t.series.meta.episodes, episodesLabel(s, t)]);
  const c = countryLabel(s, t, locale);
  if (c) rows.push([t.series.meta.country, c]);
  if (ctx.genreLabel(s)) rows.push([t.series.meta.genre, ctx.genreLabel(s)]);
  if (s.releaseYear) rows.push([t.series.meta.year, String(s.releaseYear)]);

  const preview = d.preview;
  // The left column holds the one piece of media the page has: the preview
  // player when episode one is playable, the poster when it is not. Showing both
  // would be the same artwork twice.
  const media = preview
    ? `<div class="watch" id="watch" data-src="${attr(preview.url)}" data-error="${attr(t.player.error)}">
  <div class="watch-frame">
    <video id="preview" controls playsinline preload="none" poster="${attr(s.poster && s.poster.src ? s.poster.src : '')}"></video>
    <span class="wm"><img src="/site/assets/img/logo-mark.png" alt="" width="20" height="20"> HERO DRAMA</span>
    <div class="handoff" id="handoff" hidden>
      <b>${esc(t.player.ended)}</b>
      <p>${esc(t.player.endedText)}</p>
      <button class="btn btn-red is-soon" type="button" aria-disabled="true" data-title="${attr(t.modal.soon.title)}" data-text="${attr(t.modal.soon.text)}">${esc(t.player.endedCta)}</button>
    </div>
  </div>
  <button class="btn btn-red play-first" id="playFirst" type="button">${ICON.play}<span>${esc(t.series.preview)}</span></button>
</div>`
    : `<div class="detail-poster">${posterImg(s, { lazy: false, sizes: '(max-width:900px) 60vw, 420px', alt: title })}</div>`;
  const coming = preview ? '' : `<div class="coming" id="coming">
  <b>${esc(t.series.comingTitle)}</b>
  <p>${esc(t.series.comingText)}</p>
  <button class="btn btn-red is-soon" type="button" aria-disabled="true" data-title="${attr(t.modal.soon.title)}" data-text="${attr(t.modal.soon.text)}">${esc(t.series.appCta)}</button>
</div>`;

  const more = (d.more || []).length
    ? `<section class="block shell"><div class="head"><div><h2 class="h2">${esc(t.series.more)}</h2></div></div>${cardGrid(d.more, ctx)}</section>`
    : '';

  return `<section class="block shell detail-wrap">
<a class="back" href="/${locale}/browse">← ${esc(t.series.back)}</a>
<div class="detail">
  <div class="detail-media">${media}</div>
  <div class="detail-info">
    <h1 class="h2">${esc(title)}</h1>
    ${sub ? `<p class="detail-sub">${esc(sub)}</p>` : ''}
    <div class="card-meta detail-meta">${ctx.metaOf(s).map((m) => `<span>${esc(m)}</span>`).join('')}</div>
    ${coming}
    <dl class="detail-facts">${rows.map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${esc(v)}</dd></div>`).join('')}</dl>
    <h2 class="h3">${esc(t.series.synopsis)}</h2>
    <p class="detail-syn">${esc((locale === 'zh' ? (s.synopsisZh || s.synopsis) : (s.synopsisEn || s.synopsis)) || t.series.noSynopsis)}</p>
  </div>
</div>
</section>
${more}`;
}

function renderPage({ locale, t, page }) {
  return `<section class="block shell legal">
<a class="back" href="/${locale}">← ${esc(t.brand)}</a>
<h1 class="h2">${esc(page.title)}</h1>
<div class="prose">${page.body || ''}</div>
</section>`;
}

function renderNotFound({ locale, t }) {
  return `<section class="block shell empty-wrap">
<div class="empty show"><h3>${esc(t.notFound.title)}</h3><p>${esc(t.notFound.text)}</p><a class="btn btn-line btn-sm" href="/${locale}">${esc(t.notFound.cta)}</a></div>
</section>`;
}

module.exports = {
  makeCtx, renderHome, renderBrowse, renderSeries, renderPage, renderNotFound,
  titleOf, countryLabel,
};
