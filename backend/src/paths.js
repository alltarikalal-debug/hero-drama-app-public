'use strict';
/**
 * Filesystem paths that are not the database (WS0).
 *
 * The database moved to MySQL, so DB_PATH is gone. Generated files that used
 * to sit next to the SQLite file (episode thumbnails) now live in their own
 * directory, configurable because the deploy target is the owner's server:
 *
 *   THUMBS_DIR   default <backend>/data/thumbs
 *
 * Uploaded images are served from here by GET /thumbs/:file. Media itself
 * lives on Cloudflare R2, not on this disk.
 */
const path = require('node:path');

const THUMBS_DIR = process.env.THUMBS_DIR
  ? path.resolve(process.cwd(), process.env.THUMBS_DIR)
  : path.join(__dirname, '..', 'data', 'thumbs');

// Posters are the catalogue's own cover images: shipped with the app, copied
// into the image by the Dockerfile, never uploaded. The deploy can point
// POSTER_DIR somewhere else (the image puts them at /app/posters).
const POSTER_DIR = process.env.POSTER_DIR
  ? path.resolve(process.cwd(), process.env.POSTER_DIR)
  : path.join(__dirname, '..', '..', 'short-drama-mobile', 'assets', 'posters');

/**
 * Resolve one poster name to a path inside POSTER_DIR.
 *
 * Only a bare filename is accepted: basename() strips any directory part, so
 * '../../etc/passwd' resolves inside POSTER_DIR rather than outside it, and a
 * hidden or empty name resolves to null so the caller answers 404.
 */
function posterFile(name) {
  const safe = path.basename(String(name || ''));
  if (!safe || safe.startsWith('.')) return null;
  return path.join(POSTER_DIR, safe);
}

module.exports = { THUMBS_DIR, POSTER_DIR, posterFile };
