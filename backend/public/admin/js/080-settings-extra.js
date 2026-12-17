'use strict';
/* ---------- free episodes / loyalty / interstitial / push settings ---------- */
$('fe_save').addEventListener('click', async () => {
  try { await patch('/settings', { free_episodes_count: num('fe_free') ?? 3, watch_streak_bonus_pct_per_day: num('fe_streak') ?? 0, watch_streak_bonus_cap_pct: num('fe_cap') ?? 0, watch_level_bonus_pct_per_level: num('fe_level') ?? 0 }); toast('Saved'); } catch (err) { toast(err.message, true); }
});
async function loadExtraSettings() {
  const s = (await get('/settings')).settings;
  $('fe_free').value = s.free_episodes_count; $('fe_streak').value = s.watch_streak_bonus_pct_per_day; $('fe_cap').value = s.watch_streak_bonus_cap_pct; $('fe_level').value = s.watch_level_bonus_pct_per_level;
  $('wm_on').checked = !!s.watermark_enabled; $('wm_op').value = s.watermark_opacity_pct; $('wm_size').value = s.watermark_size_pct;
  $('ia_on').checked = !!s.interstitial_enabled; $('ia_every').value = s.interstitial_every_episodes; $('ia_gap').value = s.interstitial_min_gap_seconds; $('ia_android').value = s.admob_interstitial_android || ''; $('ia_ios').value = s.admob_interstitial_ios || ''; $('os_app').value = s.onesignal_app_id || ''; $('os_key').value = s.onesignal_rest_key || '';
}
