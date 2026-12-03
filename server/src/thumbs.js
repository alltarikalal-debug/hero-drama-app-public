'use strict';
/**
 * Thumbnail/blob storage for the Workers build.
 *
 * The Node build wrote uploaded images to <data dir>/thumbs/<name> and served
 * them from disk. A Worker has no filesystem, so the same bytes go into a
 * `blobs` table inside the Durable Object's SQLite database and are served by
 * GET /thumbs/<name>. The public contract (a base64 image in, "/thumbs/x.jpg"
 * out) is unchanged, so routes.js and the admin dashboard do not care.
 */
const { run, get } = require('./db');

function putThumb(buf, prefix, kind) {
  const name = String(prefix).replace(/[^A-Za-z0-9_-]/g, '') + '-' + Date.now().toString(36) + '.' + kind;
  const mime = kind === 'png' ? 'image/png' : kind === 'webp' ? 'image/webp' : 'image/jpeg';
  run('INSERT OR REPLACE INTO blobs(name, mime, bytes, createdAt) VALUES(?,?,?,?)', name, mime, buf, new Date().toISOString());
  return { url: '/thumbs/' + name };
}

function readBlob(name) {
  const row = get('SELECT name, mime, bytes FROM blobs WHERE name=?', name);
  if (!row) return null;
  return { name: row.name, mime: row.mime, bytes: row.bytes };
}

module.exports = { putThumb, readBlob };
