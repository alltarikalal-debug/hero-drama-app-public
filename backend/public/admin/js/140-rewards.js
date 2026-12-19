'use strict';
/* ---------- Rewards & Economy ---------- */
let taskCache = [];
async function loadSettingsInto(forms) {
  const r = await get('/settings'); const s = r.settings;
  if (forms.includes('eco')) {
    $('eco_welcome').value = s.welcome_coin_bonus; $('eco_unlock').value = s.episode_unlock_coin_cost;
    $('eco_adAmount').value = s.ad_reward_amount; $('eco_adCap').value = s.ad_daily_cap;
    $('eco_offerDiscount').value = s.offer_discount_percent ?? 30;
    $('ecoCheckin').innerHTML = (s.checkin_amounts || []).map((v, i) => `<div style="width:86px"><label>Day ${i + 1}</label><input type="number" min="0" value="${esc(v)}" data-checkin="${i}"></div>`).join('');
    $('eco_checkin_level').value = s.checkin_level_bonus ?? ''; $('eco_checkin_streak').value = s.checkin_streak_bonus ?? ''; $('eco_checkin_streakcap').value = s.checkin_streak_cap ?? '';
  }
  if (forms.includes('app')) { $('set_maintenance').checked = !!s.maintenance_mode; $('set_ads').checked = !!s.ads_enabled; $('set_premium').value = s.premium_playback_mode;
    // D14/D15: both settings existed in the API and had no field, so the owner
    // could switch Shorts off or write the maintenance sentence only by hand.
    $('set_maintenance_message').value = s.maintenance_message || '';
    $('set_shorts').checked = s.shorts_enabled !== false;
    $('set_ad_ttl').value = s.ad_token_ttl_seconds ?? 600; $('set_ad_min').value = s.ad_min_watch_seconds ?? 15; }
  return s;
}
async function loadRewards() { await loadSettingsInto(['eco']); await loadExtraSettings(); await loadTasks(); }
$('ecoForm').addEventListener('submit', async (e) => {
  e.preventDefault();
  const checkin = [...$('ecoCheckin').querySelectorAll('[data-checkin]')].sort((a, b) => a.dataset.checkin - b.dataset.checkin).map((i) => parseInt(i.value, 10) || 0);
  try { await patch('/settings', { welcome_coin_bonus: num('eco_welcome'), episode_unlock_coin_cost: num('eco_unlock'), ad_reward_amount: num('eco_adAmount'), ad_daily_cap: num('eco_adCap'), offer_discount_percent: Math.min(90, Math.max(1, num('eco_offerDiscount') || 30)), checkin_amounts: checkin, checkin_level_bonus: num('eco_checkin_level'), checkin_streak_bonus: num('eco_checkin_streak'), checkin_streak_cap: num('eco_checkin_streakcap') }); toast('Economy settings saved'); }
  catch (err) { toast(err.message, true); }
});
async function loadTasks() {
  const r = await get('/reward-tasks'); taskCache = r.items || [];
  $('taskRows').innerHTML = taskCache.map((t) => `<tr><td><code>${esc(t.slug)}</code></td><td><strong>${esc(t.title)}</strong><div class="muted small">${esc(t.description || '')}</div></td>
    <td>${fmtNum(t.coins)}</td><td>${esc(t.actionType || '')}</td><td>${fmtNum(t.target)}</td><td>${esc(t.sortOrder)}</td>
    <td>${t.active ? '<span class="badge free">Active</span>' : '<span class="badge">Off</span>'}</td>
    <td class="row"><button class="btn secondary small" data-edit-task="${esc(t.slug)}">Edit</button><button class="btn danger small" data-del-task="${esc(t.slug)}">Delete</button></td></tr>`).join('') || emptyState(8, 'No reward tasks yet', 'Reward tasks pay coins for an action in the app.', 'Add a reward task', 't_title');
}
function resetTaskForm() { $('taskForm').reset(); $('t_origSlug').value = ''; $('t_slug').disabled = false; $('t_active').checked = true; $('taskFormTitle').textContent = 'New Reward Task'; }
$('taskReset').addEventListener('click', resetTaskForm);
$('taskForm').addEventListener('submit', async (e) => {
  e.preventDefault();
  const body = { slug: str('t_slug'), title: str('t_title'), description: str('t_description') || null, coins: num('t_coins') || 0, actionType: str('t_actionType') || null, target: num('t_target') || 1, sortOrder: num('t_sortOrder') || 0, active: $('t_active').checked };
  try { if ($('t_origSlug').value) { delete body.slug; await patch('/reward-tasks/' + encodeURIComponent($('t_origSlug').value), body); toast('Task updated'); } else { await post('/reward-tasks', body); toast('Task created'); } resetTaskForm(); loadTasks(); }
  catch (err) { toast(err.message, true); }
});
$('taskRows').addEventListener('click', async (e) => {
  const ed = e.target.closest('[data-edit-task]'), dl = e.target.closest('[data-del-task]');
  if (ed) { const t = taskCache.find((x) => x.slug === ed.dataset.editTask); if (!t) return;
    $('t_origSlug').value = t.slug; $('t_slug').value = t.slug; $('t_slug').disabled = true; $('t_title').value = t.title || ''; $('t_description').value = t.description || ''; $('t_coins').value = t.coins ?? 0; $('t_actionType').value = t.actionType || ''; $('t_target').value = t.target ?? 1; $('t_sortOrder').value = t.sortOrder ?? 0; $('t_active').checked = !!t.active; $('taskFormTitle').textContent = 'Edit Reward Task'; window.scrollTo({top:0,behavior:'smooth'}); }
  if (dl) { if (!(await confirmDialog('Delete reward task', '*Delete* reward task ' + dl.dataset.delTask + '?', 'Delete', true))) return; try { await del('/reward-tasks/' + encodeURIComponent(dl.dataset.delTask)); toast('Task deleted'); loadTasks(); } catch (err) { toast(err.message, true); } }
});

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'rewards', title: 'Rewards & Economy', nav: 6, load: loadRewards });
