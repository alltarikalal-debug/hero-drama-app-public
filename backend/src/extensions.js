'use strict';
/**
 * Feature discovery (WS0).
 *
 * Every directory under src/features/ that contains a routes.js is a feature.
 * A feature exports:
 *
 *   module.exports = {
 *     id: 'support',
 *     register({ app, admin, helpers, db }) {
 *       app.get('/tickets', handler);          // mounted at /api/v1/tickets
 *       admin.get('/tickets', adminHandler);   // mounted at /api/v1/admin/tickets
 *     },
 *   };
 *
 * The server calls dispatch('app'|'admin', ctx) at the END of the legacy
 * handler chain, so a feature can never shadow an existing route: it only
 * answers paths the legacy chain did not. That is what lets six workstreams
 * add routes without editing routes.js.
 *
 * A feature that throws while loading is reported and skipped, so one broken
 * stream cannot take the API down.
 */
const fs = require('node:fs');
const path = require('node:path');
const { Router } = require('./router');
const helpers = require('./http');
const db = require('./db');

const FEATURES_DIR = path.join(__dirname, 'features');
let loaded = null;

function load({ dir = FEATURES_DIR, log = console } = {}) {
  const features = [];
  let entries = [];
  try { entries = fs.readdirSync(dir, { withFileTypes: true }); } catch { return features; }
  for (const entry of entries.sort((a, b) => a.name.localeCompare(b.name))) {
    if (!entry.isDirectory()) continue;
    const file = path.join(dir, entry.name, 'routes.js');
    if (!fs.existsSync(file)) continue;
    const app = new Router('app');
    const admin = new Router('admin');
    try {
      const mod = require(file);
      if (typeof mod !== 'function' && typeof (mod && mod.register) !== 'function') {
        throw new Error('module must export a register({app, admin, helpers, db}) function');
      }
      (mod.register || mod)({ app, admin, helpers, db });
      features.push({ id: (mod && mod.id) || entry.name, dir: entry.name, app, admin });
    } catch (e) {
      log.error(`[features] ${entry.name} failed to load and was skipped: ${e.message}`);
    }
  }
  return features;
}

function features() { if (!loaded) loaded = load(); return loaded; }

/** Returns true when a feature handled the request. */
async function dispatch(scope, ctx) {
  for (const f of features()) {
    const router = scope === 'admin' ? f.admin : f.app;
    if (!router || !router.routes.length) continue;
    const hit = router.match(ctx.req.method, ctx.path);
    if (!hit) continue;
    const handled = await hit.route.handler({ ...ctx, params: hit.params, ok: helpers.ok, err: helpers.err, helpers, db });
    return handled === true;
  }
  return false;
}

/** Test/maintenance helper: every route a feature registered. */
function routes() {
  const out = [];
  for (const f of features()) {
    for (const r of f.app.list()) out.push({ feature: f.id, scope: 'app', ...r });
    for (const r of f.admin.list()) out.push({ feature: f.id, scope: 'admin', ...r });
  }
  return out;
}

module.exports = { load, dispatch, routes, features, FEATURES_DIR };
