'use strict';
/**
 * The daily missions list and its claim (WS7).
 *
 * The client does not call either route today: the missions screen builds its
 * board locally from the watch log. They exist so the app-facing surface is
 * complete and the gate covers it, and they are deliberately thin:
 *
 *   GET  /missions        -> the missions array the /rewards payload already
 *                            carries, nothing else
 *   POST /missions/claim  -> POST /rewards/missions/:slug/claim, forwarded
 *
 * The forwarding is the point. That claim already does the whole job (target
 * reached, one claim per mission per day, ledger row, XP) and it is the only
 * place mission coins are paid, so a second implementation here would be a
 * second place for the payout rules to drift. Instead this module re-enters the
 * legacy handler with the rewritten path and returns its status and body
 * verbatim, so a caller sees exactly the same codes the old route gives
 * (403 MISSION_INCOMPLETE, 409 ALREADY_CLAIMED, 200 { success, coins, balance }).
 *
 * The list is read the same way — by asking /rewards for its missions array and
 * projecting it — so the two can never disagree about progress or claimed
 * state. It costs one extra /rewards computation per list call; correctness is
 * worth more than that query here, and the route is not on a hot path.
 */
const routes = require('../../routes');

/** A response object that records what the legacy handler wrote instead of sending it. */
function capture() {
  const out = { status: 0, body: null, wrote: false };
  const res = {
    headersSent: false,
    writeHead(status) { out.status = status; return res; },
    setHeader() { return res; },
    end(chunk) {
      out.wrote = true;
      if (chunk === undefined || chunk === null) { out.body = null; return; }
      try { out.body = JSON.parse(String(chunk)); } catch { out.body = null; }
    },
  };
  return { res, out };
}

/** Re-run a legacy request on a different path and forward whatever it answered. */
async function forward(ctx, pathAndQuery, body) {
  const { res: sink, out } = capture();
  const url = new URL('http://missions.internal/api/v1' + pathAndQuery);
  await routes.handle(ctx.req, sink, url, body === undefined ? ctx.body : body);
  if (!out.wrote) {
    ctx.err(ctx.res, 502, 'UPSTREAM_FAILED', 'The rewards handler answered nothing');
    return true;
  }
  const status = out.status || 200;
  const payload = out.body || { error: { code: 'UPSTREAM_FAILED', message: 'The rewards handler answered no body' } };
  ctx.helpers.send(ctx.res, status, payload);
  return true;
}

module.exports = {
  id: 'missions',
  register({ app }) {
    app.get('/missions', async (ctx) => {
      const { res: sink, out } = capture();
      await routes.handle(ctx.req, sink, new URL('http://missions.internal/api/v1/rewards'), {});
      // An error from /rewards (401 without a token, 503 in maintenance) is forwarded
      // as it stands, so the caller reads the same code it would have read there.
      if (out.body && out.body.error) {
        ctx.helpers.send(ctx.res, out.status || 502, out.body);
        return true;
      }
      if (!out.wrote || !out.body || !out.body.data) {
        ctx.err(ctx.res, 502, 'UPSTREAM_FAILED', 'The rewards payload could not be read');
        return true;
      }
      ctx.ok(ctx.res, { items: Array.isArray(out.body.data.missions) ? out.body.data.missions : [] });
      return true;
    });

    app.post('/missions/claim', async (ctx) => {
      const slug = ctx.body && typeof ctx.body.slug === 'string' ? ctx.body.slug.trim() : '';
      if (!slug) {
        ctx.err(ctx.res, 400, 'VALIDATION', 'slug is required');
        return true;
      }
      return forward(ctx, `/rewards/missions/${encodeURIComponent(slug)}/claim`, {});
    });
  },
};
