/* ---------- Public website copy (WS-WEB) ----------
 * The site's words live in the `web_site` setting (src/settings.js), read by
 * src/web/copy.js on every request. This screen edits that one object: the
 * headline and intro line per language, plus the contact and store links.
 * Anything left empty falls back to the site's own defaults, so a blank field
 * is never a blank headline.
 */
const WS = { data: {} };

function wsLoad(locale) {
  const copy = (WS.data.copy && WS.data.copy[locale]) || {};
  const hero = copy.hero || {};
  const lines = hero.lines || [];
  ['ws_l1', 'ws_l2', 'ws_l3', 'ws_l4'].forEach((id, i) => { $(id).value = lines[i] || ''; });
  $('ws_lede').value = hero.lede || '';
}

function wsFill() {
  const d = WS.data;
  $('ws_company').value = d.company || '';
  $('ws_phone').value = d.phone || '';
  $('ws_location').value = d.location || '';
  const s = d.social || {}, st = d.stores || {};
  $('ws_facebook').value = s.facebook || '';
  $('ws_instagram').value = s.instagram || '';
  $('ws_ios').value = st.ios || '';
  $('ws_android').value = st.android || '';
  wsLoad($('ws_locale').value);
}

async function loadWebsiteScreen() {
  const r = await get('/settings');
  const raw = (r.settings || {}).web_site;
  let obj = {};
  if (raw) { try { obj = typeof raw === 'string' ? JSON.parse(raw) : raw; } catch (e) { obj = {}; } }
  WS.data = obj && typeof obj === 'object' ? obj : {};
  wsFill();
}

$('ws_locale').addEventListener('change', () => wsLoad($('ws_locale').value));

$('ws_save').addEventListener('click', async () => {
  const next = JSON.parse(JSON.stringify(WS.data || {}));
  const locale = $('ws_locale').value;
  next.copy = next.copy || {};
  next.copy[locale] = next.copy[locale] || {};
  const lines = ['ws_l1', 'ws_l2', 'ws_l3', 'ws_l4'].map((id) => $(id).value.trim()).filter(Boolean);
  next.copy[locale].hero = { lines, lede: $('ws_lede').value.trim() };
  next.company = $('ws_company').value.trim();
  next.phone = $('ws_phone').value.trim();
  next.location = $('ws_location').value.trim();
  next.social = { facebook: $('ws_facebook').value.trim(), instagram: $('ws_instagram').value.trim() };
  next.stores = { ios: $('ws_ios').value.trim(), android: $('ws_android').value.trim() };
  try {
    const r = await patch('/settings', { web_site: next });
    const raw = (r.settings || {}).web_site;
    WS.data = typeof raw === 'string' ? JSON.parse(raw) : (raw || next);
    wsFill();
    $('ws_msg').textContent = 'Saved. The site is already showing it.';
    toast('Website copy saved');
  } catch (e) { $('ws_msg').textContent = e.message; toast(e.message, true); }
});

HD.register({ id: 'website', title: 'Website', load: loadWebsiteScreen });
