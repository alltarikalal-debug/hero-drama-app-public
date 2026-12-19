'use strict';
/**
 * Media routes (WS2). Mounted by the WS0 feature registry:
 *   admin.* -> /api/v1/admin/...      (behind the admin session/token)
 *   app.*   -> /api/v1/...            (public)
 *
 * Nothing here edits routes.js or server.js: the registry discovers
 * src/features/media/routes.js and mounts both routers. Admin auth is whatever
 * the shared admin handler enforces before dispatch reaches us.
 */
const service = require('./service');
const storageModule = require('./storage');
const settings = require('./settings');
const imageVariants = require('./imageVariants');
const cdn = require('./cdn');
const { mediaUrl } = require('./mediaUrl');

/** Turn a thrown Media/Storage error into the app's error envelope. */
function fail(err, res, helpers) {
  const status = err.status || (err instanceof storageModule.StorageError ? 502 : 500);
  const code = err.code || 'MEDIA_ERROR';
  const message = err.message || 'Media operation failed';
  if (status >= 500) console.error('[media]', code, message, err.detail || '');
  helpers.err(res, status, code, message);
  return true;
}

function bodyOf(ctx) {
  return ctx.body && typeof ctx.body === 'object' ? ctx.body : {};
}

function actorOf(ctx) {
  // WS1 will put the staff member here; until then the shared admin token is
  // the only identity, and the audit row says so rather than inventing a user.
  return (ctx.req.headers['x-staff-id'] || 'admin-token');
}

function decodeBase64Image(body) {
  const raw = body.dataBase64 || body.data || body.contentBase64;
  if (typeof raw !== 'string' || !raw) throw new service.MediaError(400, 'NO_DATA', 'dataBase64 is required (the file, base64-encoded)');
  const match = /^data:[^;,]+;base64,([\s\S]*)$/.exec(raw);
  const payload = (match ? match[1] : raw).replace(/\s/g, '');
  if (!/^[A-Za-z0-9+/=_-]+$/.test(payload)) throw new service.MediaError(400, 'BAD_DATA', 'dataBase64 is not valid base64');
  const buf = Buffer.from(payload, 'base64');
  if (!buf.length) throw new service.MediaError(400, 'EMPTY_FILE', 'The uploaded file is empty');
  return buf;
}

async function registerAdmin(admin, helpers) {
  const get = (p, h) => admin.get(p, h);
  const post = (p, h) => admin.post(p, h);
  const del = (p, h) => admin.delete(p, h);

  // --- list -----------------------------------------------------------------
  get('/media', async (ctx) => {
    try {
      const q = ctx.url.searchParams;
      const out = await service.list({
        kind: q.get('kind') || undefined,
        q: q.get('q') || undefined,
        provider: q.get('provider') || undefined,
        limit: q.get('limit') || 50,
        offset: q.get('offset') || 0,
      });
      out.stats = await service.stats();
      return helpers.ok(ctx.res, out), true;
    } catch (e) { return fail(e, ctx.res, helpers); }
  });

  // --- storage panel --------------------------------------------------------
  get('/media/storage', async (ctx) => {
    try { helpers.ok(ctx.res, await service.storageStatus()); return true; } catch (e) { return fail(e, ctx.res, helpers); }
  });

  post('/media/storage', async (ctx) => {
    try {
      const body = bodyOf(ctx);
      const patch = {};
      for (const key of ['media_provider', 'media_cdn', 'media_cdn_base_url', 'media_max_kilobytes', 'media_image_variants', 'media_webp_quality']) {
        if (body[key] !== undefined) patch[key] = body[key];
      }
      if (!Object.keys(patch).length) return helpers.err(ctx.res, 400, 'NO_CHANGES', 'Nothing to change'), true;
      const result = await settings.update(patch);
      if (result.error) return helpers.err(ctx.res, 400, 'VALIDATION', result.error), true;
      await service.audit('settings', { actor: actorOf(ctx), detail: patch });
      helpers.ok(ctx.res, { settings: result.settings, storage: await service.storageStatus() });
      return true;
    } catch (e) { return fail(e, ctx.res, helpers); }
  });

  // --- health check ---------------------------------------------------------
  post('/media/health', async (ctx) => {
    try {
      await settings.ensureLoaded();
      const provider = settings.get('media_provider');
      const health = await storageModule.healthCheck(provider);
      const cdnInfo = cdn.describe({
        cdn: settings.get('media_cdn'),
        cdnUrl: settings.get('media_cdn_base_url'),
        publicUrl: String(process.env.R2_PUBLIC_URL || ''),
      });
      // An unhealthy storage is a 200 with ok:false: the check ran, the answer
      // is "no". A 5xx here would look like the check itself broke.
      helpers.ok(ctx.res, { ...health, cdn: cdnInfo, derivatives: { available: imageVariants.available(), reason: imageVariants.unavailableReason() || null } });
      return true;
    } catch (e) { return fail(e, ctx.res, helpers); }
  });
  get('/media/health', async (ctx) => {
    try {
      await settings.ensureLoaded();
      const health = await storageModule.healthCheck(settings.get('media_provider'));
      helpers.ok(ctx.res, health);
      return true;
    } catch (e) { return fail(e, ctx.res, helpers); }
  });

  // --- upload (images and small files go through the app) -------------------
  post('/media/upload', async (ctx) => {
    try {
      const body = bodyOf(ctx);
      const buffer = decodeBase64Image(body);
      const item = await service.createFromBuffer({
        fileName: body.fileName,
        dir: body.dir,
        buffer,
        mime: body.mime,
        uploadedBy: actorOf(ctx),
        overwrite: body.overwrite === true,
      });
      helpers.ok(ctx.res, item, 201);
      return true;
    } catch (e) { return fail(e, ctx.res, helpers); }
  });

  // --- direct upload for video (bytes never touch this server) --------------
  post('/media/presign', async (ctx) => {
    try {
      const body = bodyOf(ctx);
      helpers.ok(ctx.res, await service.presignUpload({
        fileName: body.fileName, dir: body.dir, mime: body.mime, sizeBytes: body.sizeBytes, uploadedBy: actorOf(ctx),
      }));
      return true;
    } catch (e) { return fail(e, ctx.res, helpers); }
  });

  post('/media/complete', async (ctx) => {
    try {
      const body = bodyOf(ctx);
      helpers.ok(ctx.res, await service.completeDirectUpload({
        key: body.key, fileName: body.fileName, mime: body.mime, uploadedBy: actorOf(ctx),
      }), 201);
      return true;
    } catch (e) { return fail(e, ctx.res, helpers); }
  });

  // --- import what is already in the bucket ---------------------------------
  post('/media/import', async (ctx) => {
    try {
      const body = bodyOf(ctx);
      helpers.ok(ctx.res, await service.importFromBucket({
        prefix: body.prefix || '', dryRun: body.dryRun !== false, limit: body.limit || 200, actor: actorOf(ctx),
      }));
      return true;
    } catch (e) { return fail(e, ctx.res, helpers); }
  });

  // --- one asset ------------------------------------------------------------
  get('/media/:id', async (ctx) => {
    try {
      const item = await service.getById(ctx.params.id);
      if (!item) return helpers.err(ctx.res, 404, 'NOT_FOUND', 'Media asset not found'), true;
      helpers.ok(ctx.res, item);
      return true;
    } catch (e) { return fail(e, ctx.res, helpers); }
  });

  post('/media/:id/replace', async (ctx) => {
    try {
      const body = bodyOf(ctx);
      const existing = await service.findById(ctx.params.id);
      if (!existing) return helpers.err(ctx.res, 404, 'NOT_FOUND', 'Media asset not found'), true;
      const item = await service.createFromBuffer({
        fileName: body.fileName || existing.fileName,
        dir: body.dir === undefined ? existing.dir : body.dir,
        buffer: decodeBase64Image(body),
        mime: body.mime || existing.mime,
        uploadedBy: actorOf(ctx),
        overwrite: true,
      });
      helpers.ok(ctx.res, item);
      return true;
    } catch (e) { return fail(e, ctx.res, helpers); }
  });

  post('/media/:id/regenerate', async (ctx) => {
    try {
      helpers.ok(ctx.res, await service.regenerate(ctx.params.id, { actor: actorOf(ctx) }));
      return true;
    } catch (e) { return fail(e, ctx.res, helpers); }
  });

  post('/media/:id/move', async (ctx) => {
    try {
      const body = bodyOf(ctx);
      helpers.ok(ctx.res, await service.move(ctx.params.id, {
        toProvider: body.toProvider, actor: actorOf(ctx),
      }));
      return true;
    } catch (e) { return fail(e, ctx.res, helpers); }
  });

  del('/media/:id', async (ctx) => {
    try {
      helpers.ok(ctx.res, await service.remove(ctx.params.id, { actor: actorOf(ctx) }));
      return true;
    } catch (e) { return fail(e, ctx.res, helpers); }
  });
}

/**
 * Public read: GET /api/v1/media/file/<key...>
 *
 * The URL mediaUrl() falls back to when no CDN is configured. Images stream
 * only when registered, either directly or in a registered image's variant metadata.
 * Video belongs to the separate, entitlement-checked playback path.
 */
async function registerApp(app, helpers) {
  const PREFIX = '/media/file/';
  const handler = async (ctx) => {
    try {
      await settings.ensureLoaded();
      let key;
      try { key = decodeURIComponent(ctx.path.slice(PREFIX.length)); } catch { key = ctx.path.slice(PREFIX.length); }
      if (!key || key.includes('..') || key.startsWith('_health/') || key.includes('/_health/')) {
        helpers.err(ctx.res, 404, 'NOT_FOUND', 'Not found');
        return true;
      }
      const findRegistered = async (candidate) => await service.findByKey(settings.get('media_provider'), candidate)
        || await service.findByKey('local', candidate);
      let row = await findRegistered(key);
      let derivative = null;
      if (!row) {
        // Derivatives do not have separate rows. Resolve the deterministic parent
        // key, then require that this exact derivative is recorded on that image.
        const match = /^(.*\/)?_variants\/([^/]+)\.(thumb|card|hero)\.webp$/.exec(key);
        if (match) {
          const parent = await findRegistered((match[1] || '') + match[2]);
          let variants = null;
          try {
            const data = parent && parent.imageVariants;
            variants = typeof data === 'string' ? JSON.parse(data) : data;
          } catch { /* no registered variant */ }
          if (parent && parent.kind === 'image' && variants?.[match[3]]?.key === key) {
            row = parent;
            derivative = variants[match[3]];
          }
        }
      }
      if (!row) {
        helpers.err(ctx.res, 404, 'NOT_FOUND', 'Not found');
        return true;
      }
      if (row.kind === 'video' || /\.(mp4|webm|mov|m4v|ts|m3u8|m4s)$/i.test(key)) {
        helpers.err(ctx.res, 404, 'NOT_FOUND', 'Video is not served by the media route; playback signs its own URLs');
        return true;
      }

      const object = await service.storageFor(row.provider).getObject(key);
      const type = derivative ? 'image/webp' : row.mime || object.contentType || 'application/octet-stream';
      ctx.res.writeHead(200, {
        'Content-Type': type,
        'Content-Length': String(object.bytes),
        'Cache-Control': 'public, max-age=31536000, immutable',
        'Access-Control-Allow-Origin': '*',
        'X-Content-Type-Options': 'nosniff',
      });
      ctx.res.end(object.body);
      return true;
    } catch (e) {
      const status = e.status === 404 ? 404 : 502;
      if (status >= 500) console.error('[media] serve failed', e.message);
      helpers.err(ctx.res, status, status === 404 ? 'NOT_FOUND' : 'UPSTREAM', status === 404 ? 'Not found' : 'Media could not be read from storage');
      return true;
    }
  };

  // The shared router only matches whole segments; a storage key has slashes,
  // so this route is registered as a prefix route on the same router object
  // (no shared file changes, and it still cannot shadow a legacy route because
  // features are dispatched last).
  const escape = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  app.routes.push({ method: 'GET', pattern: PREFIX + '*', rx: new RegExp('^' + escape(PREFIX) + '(.+)$'), names: [], handler });
  // HEAD on the same path, so a CDN or a browser can probe a file.
  app.routes.push({ method: 'HEAD', pattern: PREFIX + '*', rx: new RegExp('^' + escape(PREFIX) + '(.+)$'), names: [], handler });
}

module.exports = {
  id: 'media',
  register({ app, admin, helpers, db }) {
    // Use the data module the registry mounted us with, never a second pool.
    if (db) service.useDb(db);
    registerAdmin(admin, helpers).catch((e) => console.error('[media] admin routes failed to register:', e.message));
    registerApp(app, helpers);
  },
};
