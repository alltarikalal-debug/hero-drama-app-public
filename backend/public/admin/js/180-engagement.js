'use strict';
/* ---------- Engagement Lab ---------- */
function chestRow(threshold, coins) { const d = document.createElement('div'); d.className = 'mrow'; d.innerHTML = `<div><label>Threshold</label><input type="number" min="0" value="${esc(threshold ?? '')}" data-chest-threshold placeholder="e.g. 10 episodes"></div><div><label>Coins</label><input type="number" min="0" value="${esc(coins ?? '')}" data-chest-coins></div><button type="button" class="btn danger small">Remove</button>`; d.querySelector('button').addEventListener('click', () => d.remove()); return d; }
$('addChest').addEventListener('click', () => $('chestRows').appendChild(chestRow('', '')));
function collectChests() { return [...$('chestRows').querySelectorAll('.mrow')].map((r) => ({ threshold: parseInt(r.querySelector('[data-chest-threshold]').value, 10), coins: parseInt(r.querySelector('[data-chest-coins]').value, 10) })).filter((m) => !isNaN(m.threshold) && !isNaN(m.coins)); }
async function loadEngagement() {
  const r = await get('/settings'); const s = r.settings || {};
  $('lab_wheel_enabled').checked = !!s.wheel_enabled;
  $('lab_wheel_segments').value = (s.wheel_segments || []).join(',');
  $('lab_wheel_weights').value = '';
  $('lab_wheel_weights').placeholder = (s.wheel_weights && s.wheel_weights.length) ? 'current: ' + s.wheel_weights.join(',') + ' — leave blank to keep' : 'e.g. 30,25,15,10,8,5,2,5';
  $('lab_wheel_free').value = s.wheel_free_spins_per_day ?? '';
  $('lab_wheel_extra').value = s.wheel_extra_spin_cost ?? '';
  $('lab_wheel_paid').value = s.wheel_paid_spins_per_day ?? '';
  $('lab_wheel_mult').value = s.wheel_max_payout_multiplier ?? '';
  $('lab_chests_enabled').checked = !!s.chests_enabled;
  $('chestRows').innerHTML = ''; (s.chest_milestones || []).forEach((m) => $('chestRows').appendChild(chestRow(m.threshold, m.coins)));
  $('lab_watch_enabled').checked = !!s.watch_time_enabled;
  $('lab_watch_coins').value = s.watch_time_coins_per_block ?? ''; $('lab_watch_minutes').value = s.watch_time_block_minutes ?? ''; $('lab_watch_cap').value = s.watch_time_daily_cap_coins ?? '';
  $('lab_ref_enabled').checked = !!s.referrals_enabled;
  $('lab_ref_referrer').value = s.referral_bonus_referrer ?? ''; $('lab_ref_referee').value = s.referral_bonus_referee ?? ''; $('lab_ref_cap').value = s.referral_daily_reward_cap ?? '';
  $('lab_missions_enabled').checked = !!s.missions_enabled;
  await Promise.all([loadMissions(), loadEvents()]);
}
$('wheelForm').addEventListener('submit', async (e) => { e.preventDefault();
  const segs = parseIntCsv($('lab_wheel_segments').value);
  const body = { wheel_enabled: $('lab_wheel_enabled').checked, wheel_segments: segs, wheel_free_spins_per_day: num('lab_wheel_free'), wheel_extra_spin_cost: num('lab_wheel_extra'), wheel_paid_spins_per_day: num('lab_wheel_paid'), wheel_max_payout_multiplier: num('lab_wheel_mult') };
  let w = parseIntCsv($('lab_wheel_weights').value);
  // One weight per segment, always. Changing the segment count used to leave
  // the stored weights at their old length and the save came back 400
  // "wheel_weights length (8) must equal wheel_segments length (3)". Even
  // weights are the honest default and are shown in the field before saving.
  let evenNote = '';
  if (segs.length && w.length !== segs.length) {
    const even = Math.max(1, Math.round(100 / segs.length));
    w = segs.map(() => even);
    $('lab_wheel_weights').value = w.join(',');
    // One toast at a time: this explanation rides on the save toast, because a second
    // toast would replace it and the operator would see only 'saved'.
    evenNote = ' - weights set to even (' + segs.length + ' x ' + even + '), edit them to change the odds';
  }
  if (w.length) body.wheel_weights = w;
  Object.keys(body).forEach((k) => body[k] === undefined && delete body[k]);
  try { await patchSettings(body, 'Wheel settings saved' + evenNote); } catch (err) { toast(err.message, true); } });
$('chestForm').addEventListener('submit', async (e) => { e.preventDefault();
  try { await patchSettings({ chests_enabled: $('lab_chests_enabled').checked, chest_milestones: collectChests() }, 'Chest settings saved'); } catch (err) { toast(err.message, true); } });
$('watchForm').addEventListener('submit', async (e) => { e.preventDefault();
  const body = { watch_time_enabled: $('lab_watch_enabled').checked, watch_time_coins_per_block: num('lab_watch_coins'), watch_time_block_minutes: num('lab_watch_minutes'), watch_time_daily_cap_coins: num('lab_watch_cap') };
  Object.keys(body).forEach((k) => body[k] === undefined && delete body[k]);
  try { await patchSettings(body, 'Watch-time settings saved'); } catch (err) { toast(err.message, true); } });
$('refForm').addEventListener('submit', async (e) => { e.preventDefault();
  const body = { referrals_enabled: $('lab_ref_enabled').checked, referral_bonus_referrer: num('lab_ref_referrer'), referral_bonus_referee: num('lab_ref_referee'), referral_daily_reward_cap: num('lab_ref_cap') };
  Object.keys(body).forEach((k) => body[k] === undefined && delete body[k]);
  try { await patchSettings(body, 'Referral settings saved'); } catch (err) { toast(err.message, true); } });
$('lab_missions_enabled').addEventListener('change', async (e) => { try { await patchSettings({ missions_enabled: e.target.checked }, 'Missions ' + (e.target.checked ? 'enabled' : 'disabled')); } catch (err) { e.target.checked = !e.target.checked; toast(err.message, true); } });

/* Missions CRUD */
let missionCache = [];
async function loadMissions() {
  const r = await get('/missions'); missionCache = itemsOf(r, 'missions');
  $('missionRows').innerHTML = missionCache.map((m) => `<tr><td><code>${esc(m.slug)}</code></td><td><strong>${esc(m.title)}</strong><div class="muted small">${esc(m.description || '')}</div></td>
    <td>${esc(m.metric)}</td><td>${fmtNum(m.target)}</td><td>${fmtNum(m.coins)}</td>
    <td>${m.active ? '<span class="badge free">Active</span>' : '<span class="badge">Off</span>'}</td>
    <td class="row"><button class="btn secondary small" data-edit-mission="${esc(m.slug)}">Edit</button><button class="btn danger small" data-del-mission="${esc(m.slug)}">Delete</button></td></tr>`).join('') || emptyState(7, 'No missions yet', 'Missions are goals that run for a set time. Add the first one above.', 'Add a mission', 'm_title');
}
function resetMissionForm() { $('missionForm').reset(); $('m_origSlug').value = ''; $('m_slug').disabled = false; $('m_active').checked = true; $('missionFormTitle').textContent = 'New Mission'; }
$('missionReset').addEventListener('click', resetMissionForm);
$('missionForm').addEventListener('submit', async (e) => { e.preventDefault();
  const body = { slug: str('m_slug'), title: str('m_title'), description: str('m_description') || null, metric: $('m_metric').value, target: num('m_target') || 1, coins: num('m_coins') || 0, sortOrder: num('m_sortOrder') || 0, active: $('m_active').checked };
  try { if ($('m_origSlug').value) { delete body.slug; await patch('/missions/' + encodeURIComponent($('m_origSlug').value), body); toast('Mission updated'); } else { await post('/missions', body); toast('Mission created'); } resetMissionForm(); loadMissions(); }
  catch (err) { toast(err.message, true); } });
$('missionRows').addEventListener('click', async (e) => {
  const ed = e.target.closest('[data-edit-mission]'), dl = e.target.closest('[data-del-mission]');
  if (ed) { const m = missionCache.find((x) => x.slug === ed.dataset.editMission); if (!m) return;
    $('m_origSlug').value = m.slug; $('m_slug').value = m.slug; $('m_slug').disabled = true; $('m_title').value = m.title || ''; $('m_description').value = m.description || ''; $('m_metric').value = m.metric || 'watch_episodes'; $('m_target').value = m.target ?? 1; $('m_coins').value = m.coins ?? 0; $('m_sortOrder').value = m.sortOrder ?? 0; $('m_active').checked = !!m.active; $('missionFormTitle').textContent = 'Edit Mission'; window.scrollTo({top:0,behavior:'smooth'}); }
  if (dl) { if (!(await confirmDialog('Delete mission', '*Delete* mission ' + dl.dataset.delMission + '?', 'Delete', true))) return; try { await del('/missions/' + encodeURIComponent(dl.dataset.delMission)); toast('Mission deleted'); loadMissions(); } catch (err) { toast(err.message, true); } }
});

/* Events CRUD */
let eventCache = [];
async function loadEvents() {
  const r = await get('/events'); eventCache = itemsOf(r, 'events');
  $('eventRows').innerHTML = eventCache.map((ev) => `<tr><td><strong>${esc(ev.name)}</strong></td><td>×${esc(ev.multiplier)}</td>
    <td class="small muted">${esc(ev.startsAt || '')}</td><td class="small muted">${esc(ev.endsAt || '')}</td>
    <td>${ev.active ? '<span class="badge free">Active</span>' : '<span class="badge">Off</span>'}</td>
    <td class="row"><button class="btn secondary small" data-edit-event="${esc(ev.id)}">Edit</button><button class="btn danger small" data-del-event="${esc(ev.id)}">Delete</button></td></tr>`).join('') || emptyState(6, 'No events yet', 'Events run for a set window, like a double-coins weekend.', 'Add an event', 'ev_name');
}
function resetEventForm() { $('eventForm').reset(); $('ev_id').value = ''; $('ev_multiplier').value = 2; $('ev_active').checked = true; $('eventFormTitle').textContent = 'New Event'; }
$('eventReset').addEventListener('click', resetEventForm);
$('eventForm').addEventListener('submit', async (e) => { e.preventDefault();
  const body = { name: str('ev_name'), multiplier: num('ev_multiplier'), startsAt: $('ev_starts').value ? new Date($('ev_starts').value).toISOString() : null, endsAt: $('ev_ends').value ? new Date($('ev_ends').value).toISOString() : null, active: $('ev_active').checked };
  Object.keys(body).forEach((k) => body[k] === undefined && delete body[k]);
  try { if ($('ev_id').value) { await patch('/events/' + encodeURIComponent($('ev_id').value), body); toast('Event updated'); } else { await post('/events', body); toast('Event created'); } resetEventForm(); loadEvents(); }
  catch (err) { toast(err.message, true); } });
$('eventRows').addEventListener('click', async (e) => {
  const ed = e.target.closest('[data-edit-event]'), dl = e.target.closest('[data-del-event]');
  if (ed) { const ev = eventCache.find((x) => String(x.id) === ed.dataset.editEvent); if (!ev) return;
    $('ev_id').value = ev.id; $('ev_name').value = ev.name || ''; $('ev_multiplier').value = ev.multiplier ?? 1; $('ev_starts').value = toLocalInput(ev.startsAt); $('ev_ends').value = toLocalInput(ev.endsAt); $('ev_active').checked = !!ev.active; $('eventFormTitle').textContent = 'Edit Event'; window.scrollTo({top:0,behavior:'smooth'}); }
  if (dl) { if (!(await confirmDialog('Delete event', '*Delete* this event?', 'Delete', true))) return; try { await del('/events/' + encodeURIComponent(dl.dataset.delEvent)); toast('Event deleted'); loadEvents(); } catch (err) { toast(err.message, true); } }
});

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'engagement', title: 'Engagement Lab', nav: 14, load: loadEngagement });
