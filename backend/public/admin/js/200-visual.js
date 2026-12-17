'use strict';
/* ---------- Visual & Theme ---------- */
const THEME_GRADIENTS = ['linear-gradient(135deg,#d90452,#ff2e7e)','linear-gradient(135deg,#6a11cb,#2575fc)','linear-gradient(135deg,#f7971e,#ffd200)','linear-gradient(135deg,#11998e,#38ef7d)','linear-gradient(135deg,#8e2de2,#4a00e0)','linear-gradient(135deg,#fc4a1a,#f7b733)','linear-gradient(135deg,#232526,#414345)'];
let visualThemePreset = 1;
function renderSwatches() { $('themeSwatches').innerHTML = THEME_GRADIENTS.map((g, i) => `<button type="button" class="swatch ${visualThemePreset === i + 1 ? 'sel' : ''}" data-theme="${i + 1}" style="background:${g}" title="Preset ${i + 1}">${i + 1}</button>`).join(''); }
$('themeSwatches').addEventListener('click', (e) => { const b = e.target.closest('[data-theme]'); if (!b) return; visualThemePreset = parseInt(b.dataset.theme, 10); renderSwatches(); });
$('vt_accent_text').addEventListener('input', () => { const v = str('vt_accent_text'); if (/^#[0-9a-fA-F]{6}$/.test(v)) $('vt_accent_color').value = v; });
$('vt_accent_color').addEventListener('input', () => { $('vt_accent_text').value = $('vt_accent_color').value; });
async function loadVisual() {
  const r = await get('/settings'); const s = r.settings || {};
  visualThemePreset = Math.min(7, Math.max(1, parseInt(s.default_theme_preset, 10) || 1)); renderSwatches();
  $('vt_confetti').checked = !!s.confetti_enabled; $('vt_haptics').checked = !!s.haptics_enabled;
  $('vt_accent_text').value = s.accent_color_override || ''; if (/^#[0-9a-fA-F]{6}$/.test(s.accent_color_override || '')) $('vt_accent_color').value = s.accent_color_override;
  $('vt_auto_next').value = s.auto_next_countdown_seconds ?? ''; $('vt_skip_window').value = s.skip_intro_window_seconds ?? ''; $('vt_skip_to').value = s.skip_intro_to_seconds ?? '';
}
$('visualForm').addEventListener('submit', async (e) => { e.preventDefault();
  const accent = str('vt_accent_text'); if (accent && !/^#[0-9a-fA-F]{6}$/.test(accent)) { toast('Accent color must be empty or #RRGGBB', true); return; }
  const body = { default_theme_preset: visualThemePreset, confetti_enabled: $('vt_confetti').checked, haptics_enabled: $('vt_haptics').checked, accent_color_override: accent, auto_next_countdown_seconds: num('vt_auto_next'), skip_intro_window_seconds: num('vt_skip_window'), skip_intro_to_seconds: num('vt_skip_to') };
  Object.keys(body).forEach((k) => body[k] === undefined && delete body[k]);
  try { await patch('/settings', body); $('visualResult').textContent = '✓ Visual settings saved.'; $('visualResult').style.color = 'var(--ok)'; toast('Visual settings saved'); }
  catch (err) { $('visualResult').textContent = 'Failed: ' + err.message; $('visualResult').style.color = 'var(--danger)'; } });

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'visual', title: 'Visual & Theme', nav: 16, load: loadVisual });
