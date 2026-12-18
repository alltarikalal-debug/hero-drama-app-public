'use strict';
/**
 * Media library logic (WS2).
 *
 * The rules this file exists to keep, in order of how much damage breaking them
 * would do:
 *
 *  1. The original filename is preserved character for character, and the R2
 *     key is the full path. No slug, no random suffix, no renamed extension.
 *     `fileName` and `storagePath` are stored separately so a future rename can
 *     be a metadata change instead of a re-upload.
 *  2. An existing object is never overwritten silently: the upload carries
 *     If-None-Match: * and the database has a unique (provider, key). Overwrite
 *     is a separate, explicit action on a named asset.
 *  3. Import registers objects, move re-points the row at an object that is
 *     already in the other store (a HEAD, never a copy through this process),
 *     and delete unlinks the row. None of those actions remove media objects.
 *  4. The dashboard uploads videos straight to the bucket with a presigned PUT.
 */
const crypto = require('node:crypto');
const path = require('node:path');
// The registry passes its data module into register(); this default keeps the
// module usable on its own (tests, scripts) and is replaced by useDb() at mount.
let db = require('../../db');
const auth = require('../../auth');
const settings = require('./settings');
const storageModule = require('./storage');
const imageVariants = require('./imageVariants');
const { mediaUrl } = require('./mediaUrl');

const { StorageError } = storageModule;

/**
 * Point the stream at the data module the registry mounted it with. Every call
 * in this file is awaited, so an async (MySQL) and a synchronous module both
 * work, and nothing here opens its own transaction.
 */
function useDb(mod) {
  if (mod && typeof mod.all === 'function' && typeof mod.run === 'function') db = mod;
}

const IMAGE_MIME = /^image\/(png|jpe?g|webp|gif|avif|tiff?|bmp)$/i;
const VIDEO_MIME = /^video\//i;

class MediaError extends Error {
  constructor(status, code, message, detail) {
    super(message);
    this.status = status;
    this.code = code;
    this.detail = detail;
  }
}

const now = () => new Date().toISOString();
const sha256 = (buf) => crypto.createHash('sha256').update(buf).digest('hex');
const hashKey = (provider, key) => sha256(Buffer.from(`${provider}\n${key}`, 'utf8'));

/** Mime from an extension, for imports where the bucket does not tell us. */
const EXT_MIME = {
  '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.webp': 'image/webp',
  '.gif': 'image/gif', '.avif': 'image/avif', '.svg': 'image/svg+xml', '.bmp': 'image/bmp',
  '.mp4': 'video/mp4', '.webm': 'video/webm', '.mov': 'video/quicktime', '.m4v': 'video/x-m4v',
  '.m3u8': 'application/vnd.apple.mpegurl', '.ts': 'video/mp2t', '.vtt': 'text/vtt',
  '.srt': 'application/x-subrip', '.json': 'application/json', '.pdf': 'application/pdf',
};

function mimeForName(fileName) {
  return EXT_MIME[path.extname(String(fileName)).toLowerCase()] || 'application/octet-stream';
}

function kindFor(mime) {
  if (IMAGE_MIME.test(mime)) return 'image';
  if (VIDEO_MIME.test(mime)) return 'video';
  if (/^text\/vtt|application\/x-subrip|application\/json|application\/pdf/i.test(mime)) return 'document';
  return 'other';
}

/**
 * Validate a directory prefix. It is a path, not a name: slashes are structure,
 * but nothing may climb out of the bucket root or hide a control character.
 */
function normaliseDir(dir) {
  const raw = String(dir === undefined || dir === null ? '' : dir).trim();
  if (!raw) return '';
  const cleaned = raw.replace(/\\/g, '/').replace(/^\/+/, '').replace(/\/+$/, '');
  if (!cleaned) return '';
  if (cleaned.length > 400) throw new MediaError(400, 'BAD_DIR', 'dir is too long (max 400 characters)');
  for (const seg of cleaned.split('/')) {
    if (!seg || seg === '.' || seg === '..') throw new MediaError(400, 'BAD_DIR', 'dir may not contain empty, "." or ".." segments');
  }
  if (/[\u0000-\u001f]/.test(cleaned)) throw new MediaError(400, 'BAD_DIR', 'dir may not contain control characters');
  return cleaned;
}

/**
 * Validate an original filename, then return it EXACTLY as given.
 *
 * Everything printable is allowed — spaces, "#", "&", Arabic, emoji, "50%" — and
 * nothing is trimmed, slugged or re-extensioned. Only the things that are not a
 * name (a slash, a NUL, a control character, "." / "..") are refused, because
 * those would silently change the path the caller asked for.
 */
function normaliseFileName(fileName) {
  if (typeof fileName !== 'string') throw new MediaError(400, 'BAD_NAME', 'fileName is required');
  if (!fileName) throw new MediaError(400, 'BAD_NAME', 'fileName is required');
  if (fileName.length > 255) throw new MediaError(400, 'BAD_NAME', 'fileName is too long (max 255 characters)');
  if (fileName === '.' || fileName === '..') throw new MediaError(400, 'BAD_NAME', 'fileName may not be "." or ".."');
  if (/[\/\\]/.test(fileName)) throw new MediaError(400, 'BAD_NAME', 'fileName may not contain "/" or "\\"; put the folder in dir');
  if (/[\u0000-\u001f\u007f]/.test(fileName)) throw new MediaError(400, 'BAD_NAME', 'fileName may not contain control characters');
  return fileName;
}

/** The R2 object key: the full path, built from the folder and the exact name. */
function buildKey(dir, fileName) {
  return dir ? `${dir}/${fileName}` : fileName;
}

/** Split a key back into {dir, fileName} (used by import and by the complete step). */
function splitKey(key) {
  const clean = String(key).replace(/^\/+/, '');
  const slash = clean.lastIndexOf('/');
  return slash < 0 ? { dir: '', fileName: clean } : { dir: clean.slice(0, slash), fileName: clean.slice(slash + 1) };
}

function validateKey(key) {
  if (typeof key !== 'string' || !key) throw new MediaError(400, 'BAD_KEY', 'key is required');
  if (key.length > 1000) throw new MediaError(400, 'BAD_KEY', 'key is too long (max 1000 characters)');
  const clean = key.replace(/^\/+/, '');
  for (const seg of clean.split('/')) {
    if (!seg || seg === '.' || seg === '..') throw new MediaError(400, 'BAD_KEY', 'key may not contain empty, "." or ".." segments');
  }
  if (/[\u0000-\u001f\u007f]/.test(clean)) throw new MediaError(400, 'BAD_KEY', 'key may not contain control characters');
  return clean;
}

/** The storage client for the configured provider. */
async function storage() {
  await settings.ensureLoaded();
  return storageModule.getStorage(settings.get('media_provider'));
}

function storageFor(provider) {
  return storageModule.getStorage(provider || settings.get('media_provider'));
}

/** Serialise a row for the dashboard: where it lives, how to reach it, what it is. */
function present(row) {
  if (!row) return null;
  const variants = typeof row.imageVariants === 'string' ? safeJson(row.imageVariants) : row.imageVariants;
  return {
    id: row.id,
    fileName: row.fileName,
    storagePath: row.storagePath,
    dir: row.dir,
    provider: row.provider,
    mime: row.mime,
    kind: row.kind,
    sizeBytes: Number(row.sizeBytes || 0),
    width: row.width === null ? null : Number(row.width),
    height: row.height === null ? null : Number(row.height),
    checksum: row.checksum || null,
    blurHash: row.blurHash || null,
    imageVariants: variants || null,
    optimizedAt: row.optimizedAt || null,
    optimizeError: row.optimizeError || null,
    origin: row.origin,
    uploadedBy: row.uploadedBy || null,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    url: mediaUrl(row),
    thumbUrl: variants && variants.thumb ? mediaUrl(row, 'thumb') : null,
    variantUrls: variants ? Object.fromEntries(Object.keys(variants).map((n) => [n, mediaUrl(row, n)])) : null,
  };
}

function safeJson(v) {
  if (!v) return null;
  if (typeof v === 'object') return v;
  try { return JSON.parse(v); } catch { return null; }
}

async function audit(action, { assetId, storagePath, provider, detail, actor }) {
  try {
    await db.run('INSERT INTO media_audit(action,assetId,storagePath,provider,detail,actor,createdAt) VALUES(?,?,?,?,?,?,?)',
      action, assetId || null, storagePath || null, provider || null,
      detail === undefined ? null : (typeof detail === 'string' ? detail : JSON.stringify(detail)),
      actor || null, now());
  } catch (e) {
    // An audit write must never turn a completed operation into a 500.
    console.error('[media] audit write failed:', e.message);
  }
}

async function findById(id) {
  return db.get('SELECT * FROM media_assets WHERE id=?', id);
}

async function findByKey(provider, key) {
  return db.get('SELECT * FROM media_assets WHERE provider=? AND storagePathHash=?', provider, hashKey(provider, key));
}

// ------------------------------------------------------------------ upload ---

/**
 * Store one uploaded file.
 *
 * @param {object} o
 * @param {string} o.fileName  original name, preserved exactly
 * @param {string} [o.dir]     folder inside the bucket
 * @param {Buffer} o.buffer    the bytes (images only: video goes direct)
 * @param {string} [o.mime]
 * @param {boolean} [o.overwrite] explicit permission to replace an existing key
 */
async function createFromBuffer({ fileName, dir = '', buffer, mime, uploadedBy, overwrite = false }) {
  await settings.ensureLoaded();
  const cleanDir = normaliseDir(dir);
  const cleanName = normaliseFileName(fileName);
  const key = buildKey(cleanDir, cleanName);
  validateKey(key);
  if (!Buffer.isBuffer(buffer) || !buffer.length) throw new MediaError(400, 'EMPTY_FILE', 'The uploaded file is empty');

  const maxKb = Number(settings.get('media_max_kilobytes')) || 4096;
  if (buffer.length > maxKb * 1024) {
    throw new MediaError(413, 'TOO_LARGE', `Image is ${Math.round(buffer.length / 1024)} KB; the limit is ${maxKb} KB (set media_max_kilobytes, or upload video directly to the bucket)`);
  }

  const type = String(mime || mimeForName(cleanName));
  const kind = kindFor(type);
  if (kind === 'video') {
    throw new MediaError(400, 'VIDEO_DIRECT', 'Video does not go through the app server: call POST /admin/media/presign and upload straight to the bucket');
  }

  const provider = settings.get('media_provider');
  const store = storageFor(provider);

  const existing = await findByKey(provider, key);
  if (existing && !overwrite) {
    throw new MediaError(409, 'DUPLICATE', `"${key}" already exists in ${provider}. Replacing it is an explicit action.`, { id: existing.id, storagePath: key });
  }

  // The object write happens first: a row without an object would be a lie the
  // dashboard shows forever. If the row write fails, leave the object intact.
  await store.putObject(key, buffer, {
    contentType: type,
    ifNoneMatch: existing ? undefined : '*',
    cacheControl: 'public, max-age=31536000, immutable',
  });

  const derived = await derive(buffer, type);
  const variants = await storeVariants(store, key, derived, { overwrite: Boolean(existing) });
  const stamp = now();
  const id = existing ? existing.id : auth.uid();
  const row = {
    id,
    provider,
    storagePath: key,
    storagePathHash: hashKey(provider, key),
    fileName: cleanName,
    dir: cleanDir,
    mime: type,
    kind,
    sizeBytes: buffer.length,
    width: derived.width,
    height: derived.height,
    checksum: sha256(buffer),
    imageVariants: variants ? JSON.stringify(variants) : null,
    blurHash: derived.blurHash || null,
    optimizedAt: derived.optimizedAt || null,
    // optimizeError is VARCHAR(500) (0050_media.sql). An optimizer failure can carry
    // a message longer than that, and MySQL refuses the row instead of truncating it,
    // so a degraded upload turned into a 500. Cut it here and say it was cut: the row
    // still records why derivatives are off, and the upload still succeeds.
    optimizeError: derived.error ? `${String(derived.error).slice(0, 480)} [truncated]` : null,
    uploadedBy: uploadedBy || null,
    origin: existing ? existing.origin : 'upload',
    createdAt: existing ? existing.createdAt : stamp,
    updatedAt: stamp,
  };

  if (existing) {
    await db.run(`UPDATE media_assets SET provider=?, storagePath=?, storagePathHash=?, fileName=?, dir=?, mime=?, kind=?,
      sizeBytes=?, width=?, height=?, checksum=?, imageVariants=?, blurHash=?, optimizedAt=?, optimizeError=?, updatedAt=?
      WHERE id=?`,
    row.provider, row.storagePath, row.storagePathHash, row.fileName, row.dir, row.mime, row.kind,
    row.sizeBytes, row.width, row.height, row.checksum, row.imageVariants, row.blurHash,
    row.optimizedAt, row.optimizeError, row.updatedAt, id);
  } else {
    await db.run(`INSERT INTO media_assets(id,provider,storagePath,storagePathHash,fileName,dir,mime,kind,sizeBytes,width,height,
      checksum,imageVariants,blurHash,optimizedAt,optimizeError,uploadedBy,origin,createdAt,updatedAt)
      VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`,
    row.id, row.provider, row.storagePath, row.storagePathHash, row.fileName, row.dir, row.mime, row.kind,
    row.sizeBytes, row.width, row.height, row.checksum, row.imageVariants, row.blurHash, row.optimizedAt,
    row.optimizeError, row.uploadedBy, row.origin, row.createdAt, row.updatedAt);
  }

  await audit(existing ? 'replace' : 'upload', {
    assetId: id, storagePath: key, provider, detail: { bytes: buffer.length, mime: type }, actor: uploadedBy,
  });
  return present(await findById(id));
}

/** Write the three WebP derivatives + blurhash, or explain why they are missing. */
async function derive(buffer, mime) {
  if (!IMAGE_MIME.test(mime)) return { width: null, height: null, variants: null, blurHash: null, optimizedAt: null, error: null };
  if (!imageVariants.available()) {
    return { width: null, height: null, variants: null, blurHash: null, optimizedAt: null, error: imageVariants.unavailableReason() };
  }
  try {
    const out = await imageVariants.generate(buffer, {
      sizes: imageVariants.normaliseSizes(settings.get('media_image_variants')),
      quality: settings.get('media_webp_quality'),
    });
    return { width: out.width, height: out.height, variants: out.variants, blurHash: out.blurHash, optimizedAt: now(), error: null };
  } catch (e) {
    // A file that is not a decodable image is stored as-is; the reason travels
    // with the row so the screen can say "derivatives failed: <why>".
    return { width: null, height: null, variants: null, blurHash: null, optimizedAt: null, error: `derivative generation failed: ${e.message}`.slice(0, 500) };
  }
}

/** Upload the derivative objects for a derived image and return the stored variant map. */
async function storeVariants(store, key, derived, { overwrite = false } = {}) {
  if (!derived.variants) return null;
  const stored = {};
  for (const [name, v] of Object.entries(derived.variants)) {
    const vKey = imageVariants.variantKeyFor(key, name);
    // A derivative is only ever overwritten together with its original, in the
    // same explicit replace; on a fresh upload it is still created-if-absent.
    await store.putObject(vKey, v.buffer, {
      contentType: 'image/webp', ifNoneMatch: overwrite ? undefined : '*', cacheControl: 'public, max-age=31536000, immutable',
    });
    stored[name] = { key: vKey, width: v.width, height: v.height, bytes: v.bytes, contentType: 'image/webp' };
  }
  return stored;
}

/** A presigned PUT so the browser uploads a video straight to the bucket. */
async function presignUpload({ fileName, dir = '', mime, sizeBytes, uploadedBy }) {
  await settings.ensureLoaded();
  const cleanDir = normaliseDir(dir);
  const cleanName = normaliseFileName(fileName);
  const key = buildKey(cleanDir, cleanName);
  validateKey(key);
  const provider = settings.get('media_provider');
  if (provider !== 'r2') {
    throw new MediaError(400, 'NOT_SUPPORTED', 'Direct upload needs an S3-compatible provider (media_provider = r2); with the local provider the file must go through POST /admin/media/upload');
  }
  const type = String(mime || mimeForName(cleanName));
  const store = storageFor(provider);
  const existing = await findByKey(provider, key);
  if (existing) {
    throw new MediaError(409, 'DUPLICATE', `"${key}" already exists in ${provider}. Replacing it is an explicit action.`, { id: existing.id, storagePath: key });
  }
  const signed = store.presignPut(key, { expiresIn: 900, contentType: type });
  await audit('presign', { storagePath: key, provider, detail: { mime: type, sizeBytes: sizeBytes || null }, actor: uploadedBy });
  return {
    key, fileName: cleanName, dir: cleanDir, mime: type, kind: kindFor(type),
    uploadUrl: signed.url, method: signed.method, expiresIn: signed.expiresIn,
    headers: signed.headers, provider,
  };
}

/**
 * Record an object that was uploaded straight to the bucket.
 *
 * The bucket is the source of truth here: the size and content type come from a
 * HEAD, not from what the browser claimed, so the row cannot describe a file
 * that is not there.
 */
async function completeDirectUpload({ key, fileName, mime, uploadedBy }) {
  await settings.ensureLoaded();
  const cleanKey = validateKey(key);
  const provider = settings.get('media_provider');
  const store = storageFor(provider);
  const existing = await findByKey(provider, cleanKey);
  if (existing) throw new MediaError(409, 'DUPLICATE', `"${cleanKey}" is already registered`, { id: existing.id });

  let head;
  try {
    head = await store.headObject(cleanKey);
  } catch (e) {
    throw new MediaError(409, 'NOT_UPLOADED', `The object is not in the bucket yet (${e.message}). Upload it to the signed URL first.`);
  }

  const parts = splitKey(cleanKey);
  const cleanName = fileName ? normaliseFileName(fileName) : parts.fileName;
  const type = String(mime || head.contentType || mimeForName(cleanName));
  const id = auth.uid();
  const stamp = now();
  await db.run(`INSERT INTO media_assets(id,provider,storagePath,storagePathHash,fileName,dir,mime,kind,sizeBytes,width,height,
    checksum,imageVariants,blurHash,optimizedAt,optimizeError,uploadedBy,origin,createdAt,updatedAt)
    VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`,
  id, provider, cleanKey, hashKey(provider, cleanKey), cleanName, parts.dir, type, kindFor(type),
  head.bytes || 0, null, null, null, null, null, null, null, uploadedBy || null, 'direct', stamp, stamp);
  await audit('complete', { assetId: id, storagePath: cleanKey, provider, detail: { bytes: head.bytes }, actor: uploadedBy });
  return present(await findById(id));
}

// ---------------------------------------------------------------- variants ---

/** Generate + store derivatives for an asset that has none (or re-do them). */
async function regenerate(id, { actor } = {}) {
  const row = await findById(id);
  if (!row) throw new MediaError(404, 'NOT_FOUND', 'Media asset not found');
  if (row.kind !== 'image') throw new MediaError(400, 'NOT_AN_IMAGE', 'Derivatives are only generated for images');
  const store = storageFor(row.provider);
  const original = await store.getObject(row.storagePath);
  const derived = await derive(original.body, row.mime);
  const variants = await storeVariants(store, row.storagePath, derived);
  await db.run('UPDATE media_assets SET width=?, height=?, imageVariants=?, blurHash=?, optimizedAt=?, optimizeError=?, updatedAt=? WHERE id=?',
    derived.width, derived.height, variants ? JSON.stringify(variants) : null, derived.blurHash,
    derived.optimizedAt, derived.error, now(), id);
  await audit('regenerate', { assetId: id, storagePath: row.storagePath, provider: row.provider, actor });
  return present(await findById(id));
}

// ------------------------------------------------------------------- read ---

/** Paginated listing for the library screen. */
async function list({ kind, q, provider, limit = 50, offset = 0 } = {}) {
  const where = [];
  const params = [];
  if (kind) { where.push('kind=?'); params.push(String(kind)); }
  if (provider) { where.push('provider=?'); params.push(String(provider)); }
  if (q) {
    // LOCATE, not LIKE: a filename may contain % or _ and must match literally.
    where.push('(LOCATE(?, fileName) > 0 OR LOCATE(?, storagePath) > 0)');
    params.push(String(q), String(q));
  }
  const clause = where.length ? ' WHERE ' + where.join(' AND ') : '';
  const safeLimit = Math.min(200, Math.max(1, Number(limit) || 50));
  const safeOffset = Math.max(0, Number(offset) || 0);
  const total = (await db.get(`SELECT COUNT(*) c FROM media_assets${clause}`, ...params)).c;
  const rows = await db.all(`SELECT * FROM media_assets${clause} ORDER BY createdAt DESC, id DESC LIMIT ${safeLimit} OFFSET ${safeOffset}`, ...params);
  return { items: rows.map(present), total: Number(total), limit: safeLimit, offset: safeOffset };
}

async function getById(id) {
  const row = await findById(id);
  if (!row) return null;
  const item = present(row);
  item.inUse = await usageOfAsset(row);
  const describe = storageFor(row.provider).describe();
  item.physical = {
    provider: row.provider,
    bucket: describe.bucket,
    endpointHost: describe.endpointHost,
    region: describe.region,
    key: row.storagePath,
    publicUrl: describe.publicUrl,
    objectUrl: describe.provider === 'local' ? null : storageFor(row.provider).objectUrl(row.storagePath),
  };
  return item;
}

/**
 * Where a stored path is referenced.
 *
 * Delete must refuse to remove a file the catalog is using, so the check has to
 * look at every column that can hold a media reference. LOCATE keeps a filename
 * with "%" or "_" literal.
 */
const REFERENCE_COLUMNS = [
  ['series', 'coverImageUrl', 'series.coverImageUrl'],
  ['series', 'heroImageUrl', 'series.heroImageUrl'],
  ['series', 'trailerUrl', 'series.trailerUrl'],
  ['episodes', 'videoUrl', 'episodes.videoUrl'],
  ['episodes', 'thumbnailUrl', 'episodes.thumbnailUrl'],
  ['episode_dubs', 'videoUrl', 'episode_dubs.videoUrl'],
  ['sponsors', 'logoUrl', 'sponsors.logoUrl'],
];

async function usageOf(key) {
  const refs = [];
  for (const [table, column, label] of REFERENCE_COLUMNS) {
    let rows = [];
    try {
      rows = await db.all(`SELECT id FROM ${table} WHERE LOCATE(?, ${column}) > 0 LIMIT 20`, String(key));
    } catch { continue; } // a table that this deployment does not have cannot hold a reference
    for (const r of rows) refs.push({ table, column, label, id: r.id });
  }
  return { count: refs.length, references: refs };
}

/** Library removal also takes its derivatives off the public app route. */
async function usageOfAsset(row) {
  const variants = typeof row.imageVariants === 'string' ? safeJson(row.imageVariants) : row.imageVariants;
  const files = [row.storagePath, ...Object.values(variants || {}).map((v) => v?.key)].filter(Boolean);
  const keys = [...new Set(files.flatMap((key) => [key, storageModule.encodeKey(key)]))];
  const matches = await Promise.all(keys.map(usageOf));
  const refs = new Map(matches.flatMap(({ references }) => references.map((ref) => [JSON.stringify([ref.table, ref.column, ref.id]), ref])));
  return { count: refs.size, references: [...refs.values()] };
}

// ----------------------------------------------------------------- delete ---

/** Unlink an unreferenced library row. Never delete storage objects. */
async function remove(id, { actor } = {}) {
  const row = await findById(id);
  if (!row) throw new MediaError(404, 'NOT_FOUND', 'Media asset not found');
  const usage = await usageOfAsset(row);
  if (usage.count) {
    throw new MediaError(409, 'IN_USE', `"${row.fileName}" is used in ${usage.count} place(s); remove those references first`, usage);
  }
  // No purge is implemented. If one is ever authorized, keep it separate from
  // unlink, disabled by default, and name every storage key before deleting it.
  await db.run('DELETE FROM media_assets WHERE id=?', id);
  await audit('delete', { assetId: id, storagePath: row.storagePath, provider: row.provider, actor, detail: { storageRetained: true } });
  return { id, deleted: true, storageRetained: true, objectErrors: [], brokenReferences: [] };
}

// ------------------------------------------------------------------- move ---

/**
 * Re-point an asset at the other provider, once the object is already there.
 *
 * A move between the bucket and this disk has no server-side form: R2 cannot
 * read the local media root, and the local store cannot ask R2 to copy into it.
 * The only way to do it inside this process is to read the object and write it
 * again, which is the one thing the media rule forbids - a 700 MB episode would
 * also be 700 MB of resident memory per move, against a 30 s request timeout.
 *
 * So a move here is a pointer move. The bytes are put in the target out of band
 * (rclone, or any tool that copies between the two stores), this function checks
 * with a HEAD - a request with no body - that the object and every derivative
 * are really there and the same size, and then changes which provider the row
 * points at. Nothing is read into this process, nothing is written by it, and
 * nothing is deleted from the source.
 *
 * If the object is not in the target, the move is refused with the exact
 * command that puts it there, and the row is left exactly as it was.
 */
async function move(id, { toProvider, actor } = {}) {
  const row = await findById(id);
  if (!row) throw new MediaError(404, 'NOT_FOUND', 'Media asset not found');
  const target = String(toProvider || '');
  if (!['r2', 'local'].includes(target)) throw new MediaError(400, 'BAD_PROVIDER', 'toProvider must be r2 or local');
  if (target === row.provider) throw new MediaError(400, 'SAME_PROVIDER', `Asset already lives in ${target}`);

  const existing = await findByKey(target, row.storagePath);
  if (existing) {
    throw new MediaError(409, 'DUPLICATE', `"${row.storagePath}" is already registered in ${target}`,
      { id: existing.id, storagePath: row.storagePath });
  }

  const to = storageFor(target);
  const hint = copyHint(row, target);

  // A HEAD, not a GET: the store answers with the size and no body.
  let head;
  try {
    head = await to.headObject(row.storagePath);
  } catch (e) {
    if (!(e instanceof StorageError) || e.status !== 404) throw e; // an unreachable bucket is not "not there"
    throw new MediaError(
      409,
      'MOVE_NOT_IN_TARGET',
      `"${row.fileName}" is not in ${target} yet, and copying it there from this server would pass the object through Node, which the media rule forbids. `
      + `Put it there out of band (${hint}), then move it again: this call will verify it with a HEAD and re-point the row without reading a byte. `
      + `The asset stays in ${row.provider} and nothing was read.`,
    );
  }

  const known = Number(row.sizeBytes) || 0;
  if (known && Number(head.bytes) !== known) {
    throw new MediaError(
      409,
      'MOVE_SIZE_MISMATCH',
      `The object in ${target} is ${head.bytes} bytes and the row records ${known}; that is a different file, so the row was not re-pointed. `
      + `Nothing was read and nothing was changed.`,
    );
  }

  // A HEAD proves presence and size; a different file of the same size would
  // still be adopted silently. One side of every move here is this disk, and an
  // S3 object written in a single part has its MD5 as the ETag, so the copy can
  // be checked for content without reading the object back over the network:
  // hash the local file as a stream and compare it to the bucket's ETag.
  const content = await verifyContent(row, target, head);

  // Derivatives have no rows of their own: the row advertises their keys, so a
  // missing one would 404 the moment the provider changed. Check them all.
  const variants = safeJson(row.imageVariants) || {};
  const missing = [];
  let checked = 0;
  for (const [name, entry] of Object.entries(variants)) {
    if (!entry || !entry.key) continue;
    checked++;
    try {
      await to.headObject(entry.key);
    } catch (e) {
      if (!(e instanceof StorageError) || e.status !== 404) throw e;
      missing.push(entry.key);
    }
  }
  if (missing.length) {
    throw new MediaError(
      409,
      'MOVE_VARIANTS_MISSING',
      `The original is in ${target} but ${missing.length} derivative(s) are not (${missing.join(', ')}), and the row already advertises them. `
      + `Copy them too (${hint} covers the original; the derivative keys are listed here), then move it again. Nothing was read and nothing was changed.`,
    );
  }

  await db.run('UPDATE media_assets SET provider=?, storagePathHash=?, updatedAt=? WHERE id=?',
    target, hashKey(target, row.storagePath), now(), id);

  await audit('move', {
    assetId: id, storagePath: row.storagePath, provider: target, actor,
    detail: {
      from: row.provider, to: target, bytes: 0, verified: 'head',
      sizeBytes: Number(head.bytes) || null, variantsChecked: checked,
      content: content.checked, contentReason: content.reason || null,
      storageRetained: true,
    },
  });
  return present(await findById(id));
}

/**
 * Check that the object in the target really is this asset's bytes.
 *
 * Only a HEAD was sent, so there is no body to hash; but an S3 object written in
 * a single part carries the MD5 of its bytes as the ETag, and one side of every
 * move here is a file on this disk. Hashing that file as a stream compares the
 * two without reading an object out of the bucket and without holding the file
 * in memory. A multipart ETag (it contains a dash) cannot be compared this way,
 * so the move is allowed on size alone and the audit says exactly that.
 */
async function verifyContent(row, target, head) {
  const localKey = row.storagePath;
  let etag;
  try {
    etag = target === 'r2'
      ? String(head.etag || '')
      : String((await storageFor(row.provider).headObject(localKey)).etag || '');
  } catch (e) {
    if (e instanceof StorageError) return { checked: 'size-only', reason: 'the other side could not be read for an ETag' };
    throw e;
  }
  const clean = etag.replace(/"/g, '').toLowerCase();
  if (!/^[0-9a-f]{32}$/.test(clean)) {
    return { checked: 'size-only', reason: clean.includes('-') ? 'multipart upload: the ETag is not the object MD5' : 'the store returned no single-part MD5 ETag' };
  }
  const localPath = path.join(storageModule.localRoot(), ...localKey.split('/'));
  let actual;
  try {
    actual = await md5File(localPath);
  } catch {
    return { checked: 'size-only', reason: 'the local copy is not on this disk under the same key' };
  }
  if (actual !== clean) {
    throw new MediaError(
      409,
      'MOVE_CONTENT_MISMATCH',
      `The object in ${target} has the right size but not the same bytes (MD5 ${actual.slice(0, 12)}... vs ${clean.slice(0, 12)}...), so it is a different file and the row was not re-pointed. `
      + `Nothing was read from the bucket and nothing was changed.`,
    );
  }
  return { checked: 'md5' };
}

/** MD5 of a file, streamed: the file is never held in memory. */
function md5File(file) {
  return new Promise((resolve, reject) => {
    const h = crypto.createHash('md5');
    const s = require('node:fs').createReadStream(file);
    s.on('data', (d) => h.update(d));
    s.on('end', () => resolve(h.digest('hex')));
    s.on('error', reject);
  });
}

/** The out-of-band command that puts one object in the other store, for a refusal message. */
function copyHint(row, target) {
  const to = storageFor(target).describe();
  const from = storageFor(row.provider).describe();
  const where = (d, key) => (d.provider === 'r2' ? `r2:${d.bucket}/${key}` : `${d.root}/${key}`);
  return `rclone copyto "${where(from, row.storagePath)}" "${where(to, row.storagePath)}"`;
}

// ----------------------------------------------------------------- import ---

/**
 * Register objects that are already in the bucket.
 *
 * Copy-in only: this reads the listing and writes rows. It never downloads,
 * moves or deletes anything, because the objects may be the owner's only copy.
 * Dry run is the default so an import cannot surprise anyone.
 */
async function importFromBucket({ prefix = '', dryRun = true, limit = 200, actor } = {}) {
  await settings.ensureLoaded();
  const provider = settings.get('media_provider');
  const store = storageFor(provider);
  const listed = await store.listObjects({ prefix: String(prefix || ''), maxKeys: Math.min(1000, Math.max(1, Number(limit) || 200)) });
  const out = { provider, prefix: String(prefix || ''), dryRun: Boolean(dryRun), scanned: listed.items.length, added: [], skipped: [], nextToken: listed.nextToken };
  for (const item of listed.items) {
    if (!item.key || item.key.includes('/_variants/') || item.key.startsWith('_variants/') || item.key.startsWith('_health/')) {
      out.skipped.push({ key: item.key, reason: 'derivative or health probe' });
      continue;
    }
    const existing = await findByKey(provider, item.key);
    if (existing) { out.skipped.push({ key: item.key, reason: 'already registered' }); continue; }
    const parts = splitKey(item.key);
    const mime = mimeForName(parts.fileName);
    const candidate = { key: item.key, fileName: parts.fileName, dir: parts.dir, mime, kind: kindFor(mime), sizeBytes: Number(item.size || 0) };
    if (dryRun) { out.added.push(candidate); continue; }
    const id = auth.uid();
    const stamp = now();
    await db.run(`INSERT INTO media_assets(id,provider,storagePath,storagePathHash,fileName,dir,mime,kind,sizeBytes,width,height,
      checksum,imageVariants,blurHash,optimizedAt,optimizeError,uploadedBy,origin,createdAt,updatedAt)
      VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`,
    id, provider, item.key, hashKey(provider, item.key), parts.fileName, parts.dir, mime, kindFor(mime),
    Number(item.size || 0), null, null, null, null, null, null, 'imported: derivatives not generated yet',
    actor || null, 'import', stamp, stamp);
    out.added.push({ ...candidate, id });
  }
  if (!dryRun && out.added.length) {
    await audit('import', { provider, actor, detail: { prefix: out.prefix, added: out.added.length, scanned: out.scanned } });
  }
  return out;
}

// ---------------------------------------------------------------- storage ---

/** What the dashboard needs to show the storage panel, with no secret in it. */
async function storageStatus({ env = process.env } = {}) {
  await settings.ensureLoaded();
  const configured = settings.get('media_provider');
  const r2 = storageModule.readEnvConfig(env);
  const cdnInfo = require('./cdn').describe({
    cdn: settings.get('media_cdn'),
    cdnUrl: settings.get('media_cdn_base_url'),
    publicUrl: String(env.R2_PUBLIC_URL || ''),
    env,
  });
  const local = storageModule.createLocalStorage();
  return {
    provider: configured,
    providers: [
      { id: 'r2', label: 'Cloudflare R2 (or any S3-compatible bucket)', configured: r2.configured, missing: r2.missing,
        bucket: r2.bucket || null, endpointHost: (() => { try { return new URL(r2.endpoint).host; } catch { return null; } })(),
        region: r2.region, publicUrl: r2.publicUrl || null },
      { id: 'local', label: 'This server (local disk)', configured: true, missing: [],
        bucket: null, endpointHost: 'this server', region: null, publicUrl: null, root: local.describe().root },
    ],
    cdn: cdnInfo,
    imageVariants: {
      available: require('./imageVariants').available(),
      reason: require('./imageVariants').unavailableReason() || null,
      sizes: settings.get('media_image_variants'),
      quality: settings.get('media_webp_quality'),
    },
    limits: { maxKilobytes: settings.get('media_max_kilobytes'), bodyCapBytes: 5e6 },
  };
}

/** Counts for the screen header. */
async function stats() {
  const rows = await db.all('SELECT kind, COUNT(*) c, COALESCE(SUM(sizeBytes),0) bytes FROM media_assets GROUP BY kind');
  const total = rows.reduce((a, r) => a + Number(r.c), 0);
  const bytes = rows.reduce((a, r) => a + Number(r.bytes), 0);
  const unoptimized = (await db.get("SELECT COUNT(*) c FROM media_assets WHERE kind='image' AND optimizedAt IS NULL")).c;
  return { total, bytes, byKind: Object.fromEntries(rows.map((r) => [r.kind, { count: Number(r.c), bytes: Number(r.bytes) }])), imagesWithoutDerivatives: Number(unoptimized) };
}

module.exports = {
  MediaError, StorageError, useDb, IMAGE_MIME, VIDEO_MIME,
  now, sha256, hashKey, mimeForName, kindFor, normaliseDir, normaliseFileName, buildKey, splitKey, validateKey,
  storage, storageFor, present, safeJson, audit, findById, findByKey,
  createFromBuffer, presignUpload, completeDirectUpload, derive, storeVariants, regenerate,
  list, getById, usageOf, remove, move, importFromBucket, storageStatus, stats,
};
