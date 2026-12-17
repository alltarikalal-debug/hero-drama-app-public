'use strict';
/* ---------- shared helpers (Phase 2) ---------- */
const parseCsv = (v) => String(v || '').split(',').map((t) => t.trim()).filter(Boolean);
const parseIntCsv = (v) => parseCsv(v).map((t) => parseInt(t, 10)).filter((n) => !isNaN(n));
const itemsOf = (r, key) => Array.isArray(r) ? r : ((r && (r.items || (key && r[key]))) || []);
async function patchSettings(body, okMsg) { await patch('/settings', body); if (okMsg) toast(okMsg); }
function toLocalInput(iso) { if (!iso) return ''; const d = new Date(iso); if (isNaN(d)) return ''; return new Date(d.getTime() - d.getTimezoneOffset() * 60000).toISOString().slice(0, 16); }
function chipFor(status) { const s = String(status || '').toLowerCase(); if (['ready','done','completed','complete','success','succeeded'].includes(s)) return 'ok'; if (['failed','error'].includes(s)) return 'err'; return 'warn'; }
