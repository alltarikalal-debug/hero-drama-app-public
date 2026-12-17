'use strict';
/* ---------- Feature Flags ---------- */
const PLAYER_FLAGS = [
  ['player_swipe_next_episode','Swipe for next episode'], ['player_double_tap_seek','Double-tap seek ±10s'], ['player_long_press_2x','Long-press 2× speed'],
  ['player_edge_brightness_volume','Edge brightness/volume'], ['player_speed_menu','Speed menu'], ['player_quality_selector','Quality selector'],
  ['player_auto_next','Auto-next countdown'], ['player_binge_mode','Binge mode'], ['player_pip','Picture-in-Picture'], ['player_scrub_chapters','Scrub chapters'],
  ['player_skip_intro','Skip intro button'], ['player_lock_controls','Lock controls'], ['player_sleep_timer','Sleep timer'], ['player_share_moment','Share moment']];
const ECO_FLAGS = [
  ['wheel_enabled','Lucky wheel'], ['chests_enabled','Treasure chests'], ['missions_enabled','Missions'],
  ['referrals_enabled','Referrals'], ['watch_time_enabled','Watch-time rewards'], ['captions_enabled','Captions'],
  ['paywall_daily_cap','Launch paywall: max once per 24h']];
function flagRow([key, label]) { return `<div class="flag-row"><span>${esc(label)}</span><span class="spacer"></span><span class="muted small"><code>${esc(key)}</code></span><label class="switch"><input type="checkbox" data-flag="${esc(key)}"><span class="track"></span></label></div>`; }
$('flagsPlayer').innerHTML = PLAYER_FLAGS.map(flagRow).join('');
const EXP_FLAGS = [['exp_weather_enabled','Weather events'], ['exp_danmaku_enabled','Flying comments (danmaku)'], ['exp_daily_hub_enabled','Daily hub (fortune, quest, peak hour)']];
$('flagsExp').innerHTML = EXP_FLAGS.map(flagRow).join('');
$('flagsExp').addEventListener('change', (e) => onFlagChange(e));
$('exp_save').addEventListener('click', async () => { try { await patchSettings({ exp_danmaku_gap_seconds: Math.max(4, parseInt($('exp_gap').value, 10) || 9), exp_peak_hour: Math.min(23, Math.max(0, parseInt($('exp_peak').value, 10) || 0)), exp_featured_series_id: Math.max(0, parseInt($('exp_feat').value, 10) || 0), exp_watcher_seconds: $('exp_watch').value.replace(/\s/g, '') }, 'Saved'); } catch (err) { toast(err.message, true); } });
$('flagsEconomy').innerHTML = ECO_FLAGS.map(flagRow).join('');
async function loadFlags() {
  const r = await get('/settings'); const s = r.settings || {};
  document.querySelectorAll('[data-flag]').forEach((el) => { el.checked = !!s[el.dataset.flag]; });
  $('exp_gap').value = s.exp_danmaku_gap_seconds ?? 9; $('exp_peak').value = s.exp_peak_hour ?? 0; $('exp_feat').value = s.exp_featured_series_id ?? 0; $('exp_watch').value = s.exp_watcher_seconds ?? '';
}
async function onFlagChange(e) { const el = e.target.closest('[data-flag]'); if (!el) return;
  try { await patchSettings({ [el.dataset.flag]: el.checked }, (el.checked ? 'Enabled: ' : 'Disabled: ') + el.dataset.flag); } catch (err) { el.checked = !el.checked; toast(err.message, true); } }
$('flagsPlayer').addEventListener('change', onFlagChange);
$('flagsEconomy').addEventListener('change', onFlagChange);

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'flags', title: 'Feature Flags', nav: 15, load: loadFlags });
