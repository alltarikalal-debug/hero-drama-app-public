'use strict';
/* ---------- Legal & Store pages ---------- */
let _lg = { values: {}, pages: {} };
function lgShowPage() { const p = (_lg.pages || {})[$('lg_page').value] || {}; $('lg_en').value = p.en || ''; $('lg_zh').value = p.zh || ''; }
function lgKeepPage() { const k = $('lg_page').dataset.cur; if (!k) return; _lg.pages = _lg.pages || {}; const en = $('lg_en').value.trim(), zh = $('lg_zh').value.trim(); if (en || zh) _lg.pages[k] = { en, zh }; else delete _lg.pages[k]; }
async function loadLegal() {
  const st = (await get('/settings')).settings; let o = {}; try { o = JSON.parse(st.legal_json || '{}'); } catch (e) { o = {}; }
  _lg = { values: o.values || {}, pages: o.pages || {} }; const v = _lg.values;
  $('lg_company').value = v.company || ''; $('lg_address').value = v.address || ''; $('lg_email').value = v.supportEmail || ''; $('lg_dmca').value = v.dmcaEmail || ''; $('lg_law').value = v.jurisdiction || ''; $('lg_phone').value = v.phone || ''; $('lg_country').value = v.country || ''; $('lg_domain').value = v.domain || ''; $('lg_seal').value = v.sealUrl || ''; $('lg_date').value = v.effectiveDate || '';
  $('lg_page').dataset.cur = $('lg_page').value; lgShowPage();
}
$('lg_page').addEventListener('focus', () => { $('lg_page').dataset.cur = $('lg_page').value; });
$('lg_page').addEventListener('change', () => { const next = $('lg_page').value; $('lg_page').value = $('lg_page').dataset.cur || next; lgKeepPage(); $('lg_page').value = next; $('lg_page').dataset.cur = next; lgShowPage(); });
$('lg_save').addEventListener('click', async () => {
  lgKeepPage();
  const values = { company: $('lg_company').value.trim(), address: $('lg_address').value.trim(), supportEmail: $('lg_email').value.trim(), dmcaEmail: $('lg_dmca').value.trim(), jurisdiction: $('lg_law').value.trim(), phone: $('lg_phone').value.trim(), country: $('lg_country').value.trim(), domain: $('lg_domain').value.trim(), sealUrl: $('lg_seal').value.trim(), effectiveDate: $('lg_date').value.trim() };
  try { await patch('/settings', { legal_json: JSON.stringify({ values, pages: _lg.pages || {} }) }); $('lg_msg').textContent = '✓ Saved. The app picks it up on next launch.'; $('lg_msg').style.color = 'var(--ok)'; toast('Legal settings saved'); }
  catch (err) { $('lg_msg').textContent = 'Failed: ' + err.message; $('lg_msg').style.color = 'var(--danger)'; }
});

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'legal', title: 'Legal & Store', nav: 11, load: loadLegal });
