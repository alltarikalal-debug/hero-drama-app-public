'use strict';
/* ---------- Episodes ---------- */
let epCache = [];
function dubRow(lang, url) { const d = document.createElement('div'); d.className = 'dub-row'; d.innerHTML = `<input placeholder="lang (e.g. es)" value="${esc(lang || '')}" data-dub-lang><input placeholder="Dub video URL" value="${esc(url || '')}" data-dub-url><button type="button" class="btn danger small">Remove</button>`; d.querySelector('button').addEventListener('click', () => d.remove()); return d; }
$('addDub').addEventListener('click', () => $('dubRows').appendChild(dubRow()));
function blurRow(b) { b = b || {}; const d = document.createElement('div'); d.className = 'dub-row blur-row'; const pc = (v, def) => Math.round((v == null ? def : v) * 100); d.innerHTML = `<input type="number" min="0" step="0.1" placeholder="from s" value="${b.from ?? ''}" data-b="from" title="From second"><input type="number" min="0" step="0.1" placeholder="to s" value="${b.to ?? ''}" data-b="to" title="To second"><input type="number" min="0" max="100" placeholder="x %" value="${pc(b.x, 0)}" data-b="x" title="Left %"><input type="number" min="0" max="100" placeholder="y %" value="${pc(b.y, 0)}" data-b="y" title="Top %"><input type="number" min="1" max="100" placeholder="w %" value="${pc(b.w, 1)}" data-b="w" title="Width %"><input type="number" min="1" max="100" placeholder="h %" value="${pc(b.h, 1)}" data-b="h" title="Height %"><input type="number" min="2" max="40" placeholder="blur" value="${b.sigma ?? 14}" data-b="sigma" title="Blur strength 2-40"><button type="button" class="btn danger small" onclick="this.parentNode.remove()">x</button>`; return d; }
$('addBlur').addEventListener('click', () => $('blurRows').appendChild(blurRow()));
function collectBlur() { return [...$('blurRows').querySelectorAll('.blur-row')].map((r) => { const g = (k) => parseFloat(r.querySelector('[data-b="' + k + '"]').value); const pc = (k, d) => { const v = g(k); return isNaN(v) ? d : v / 100; }; return { from: g('from'), to: g('to'), x: pc('x', 0), y: pc('y', 0), w: pc('w', 1), h: pc('h', 1), sigma: isNaN(g('sigma')) ? 14 : g('sigma') }; }).filter((b) => !isNaN(b.from) && !isNaN(b.to) && b.to > b.from); }
function collectDubs() { return [...$('dubRows').querySelectorAll('.dub-row')].map((r) => ({ lang: r.querySelector('[data-dub-lang]').value.trim(), videoUrl: r.querySelector('[data-dub-url]').value.trim() })).filter((d) => d.lang && d.videoUrl); }
async function loadEpisodesSection() {
  await refreshSeries();
  const prev = $('epSeriesPick').value;
  $('epSeriesPick').innerHTML = cache.series.map((s) => `<option value="${esc(s.id)}">${esc(s.title)}</option>`).join('');
  if (prev && cache.series.some((s) => s.id === prev)) $('epSeriesPick').value = prev;
  await loadEpisodes(); await loadCast();
}
async function loadEpisodes() {
  const sid = $('epSeriesPick').value; if (!sid) { $('epRows').innerHTML = emptyState(8, 'No series yet', 'Episodes belong to a series. Create one, then come back.', 'Go to Series', 'section:series'); return; }
  const r = await get('/episodes?seriesId=' + encodeURIComponent(sid)); epCache = r.items || [];
  $('epRows').innerHTML = epCache.map((ep) => `<tr><td>${esc(ep.episodeNumber)}</td><td class="row" style="flex-wrap:nowrap">${ep.thumbnailUrl ? `<img class="thumb" src="${esc(ep.thumbnailUrl)}" alt="">` : '<div class="thumb" style="display:flex;align-items:center;justify-content:center;font-size:10px;color:var(--muted)">none</div>'}<span><strong>${esc(ep.title || '')}</strong><div class="muted small">${esc(ep.videoUrl || '')}</div></span></td>
    <td>${ep.durationSeconds ? esc(ep.durationSeconds) + 's' : ''}</td>
    <td>${ep.isFree ? '<span class="badge free">Free</span>' : ''} ${ep.isVipOnly ? '<span class="badge vip">VIP</span>' : ''}</td>
    <td>${fmtNum(ep.coinCost)}</td><td>${fmtNum(ep.viewCount)}</td><td>${(ep.dubs || []).map((d) => esc(d.lang)).join(', ')}</td>
    <td class="row"><button class="btn secondary small" data-pic-ep="${esc(ep.id)}">Picture</button><button class="btn secondary small" data-edit-ep="${esc(ep.id)}">Edit</button><button class="btn danger small" data-del-ep="${esc(ep.id)}">Delete</button></td></tr>`).join('') || emptyState(8, 'No episodes yet', 'Episodes you add for this series are listed here.', 'Add an episode', 'e_title');
  fillSubEpisodes();
  loadSubVersions().catch((e) => toast(e.message, true));
}
$('epSeriesPick').addEventListener('change', () => { loadEpisodes().catch((e) => toast(e.message, true)); loadCast().catch((e) => toast(e.message, true)); });

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'episodes', title: 'Episodes', nav: 3, load: loadEpisodesSection });
