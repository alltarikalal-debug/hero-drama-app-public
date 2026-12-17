'use strict';
/**
 * Reading one comment (WS7).
 *
 * The app has always been able to DELETE a comment by id (`/comments/:id`) and
 * to list a series' comments, but there was no way to read a single one. The
 * client does not call this today; it exists so the surface is complete and
 * covered by the gate before something else starts depending on it.
 *
 * The row shape matches GET /series/:id/comments exactly (id, body, createdAt,
 * userName, mine), so a client that parses one parses the other.
 */
const { wrapDb, resolveUser } = require('../_shared/session');

module.exports = {
  id: 'comments',
  register({ app, db }) {
    const q = wrapDb(db);

    app.get('/comments/:id', async (ctx) => {
      const user = await resolveUser(ctx, db);
      if (!user) {
        ctx.err(ctx.res, 401, 'UNAUTHORIZED', 'Sign in to read comments');
        return true;
      }

      const row = await q.get(
        'SELECT c.id, c.body, c.createdAt, c.userId, u.name FROM series_comments c LEFT JOIN users u ON u.id=c.userId WHERE c.id=?',
        String(ctx.params.id || ''),
      );
      if (!row) {
        ctx.err(ctx.res, 404, 'NOT_FOUND', 'Comment not found');
        return true;
      }

      ctx.ok(ctx.res, {
        comment: {
          id: row.id,
          body: row.body,
          createdAt: row.createdAt,
          userName: row.name || 'Viewer',
          mine: row.userId === user.id,
        },
      });
      return true;
    });
  },
};
