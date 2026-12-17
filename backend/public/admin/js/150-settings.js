'use strict';
/* ---------- App Settings ---------- */
async function loadAppSettings() { await loadSettingsInto(['app']); await loadExtraSettings(); }
$('appSettingsForm').addEventListener('submit', async (e) => {
  e.preventDefault();
  const body = { maintenance_mode: $('set_maintenance').checked, ads_enabled: $('set_ads').checked, premium_playback_mode: $('set_premium').value,
    maintenance_message: $('set_maintenance_message').value.trim(), shorts_enabled: $('set_shorts').checked,
    ad_token_ttl_seconds: Math.min(3600, Math.max(60, num('set_ad_ttl') || 600)), ad_min_watch_seconds: Math.min(120, Math.max(0, num('set_ad_min') ?? 15)),
    watermark_enabled: $('wm_on').checked, watermark_opacity_pct: Math.min(100, Math.max(5, num('wm_op') || 35)), watermark_size_pct: Math.min(40, Math.max(4, num('wm_size') || 12)),
    interstitial_enabled: $('ia_on').checked, interstitial_every_episodes: Math.max(1, num('ia_every') || 3), interstitial_min_gap_seconds: num('ia_gap') ?? 120,
    admob_interstitial_android: str('ia_android'), admob_interstitial_ios: str('ia_ios'), onesignal_app_id: str('os_app'), onesignal_rest_key: str('os_key') };
  try { await patch('/settings', body);
    $('settingsResult').textContent = '✓ Saved: every setting on this page.'; $('settingsResult').style.color = 'var(--ok)'; toast('All settings on this page saved');
  } catch (err) { $('settingsResult').textContent = 'Failed: ' + err.message; $('settingsResult').style.color = 'var(--danger)'; toast('Save failed: ' + err.message, true); }
});

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'settings', title: 'App Settings', nav: 13, load: loadAppSettings });
