'use strict';
/**
 * Where the API finds the files it serves that it does not own.
 *
 * Posters are the app's assets, not a second copy of them: the API serves the
 * same bytes the app ships (short-drama-mobile/assets/posters), so a poster
 * cannot drift between what the server sends and what the app draws. In the
 * container the assets are copied to a fixed path at build time and POSTER_DIR
 * points at it (backend/Dockerfile, render.yaml).
 */
const fs = require('node:fs');
const path = require('node:path');

const REPO_POSTER_DIR = path.join(__dirname, '..', '..', 'short-drama-mobile', 'assets', 'posters');
const POSTER_DIR = process.env.POSTER_DIR ? path.resolve(process.env.POSTER_DIR) : REPO_POSTER_DIR;

/** Resolves a /posters/<name> request to a file on disk, or null. */
function posterFile(name) {
  const file = path.join(POSTER_DIR, path.basename(decodeURIComponent(name)));
  if (!/\.(jpe?g|png|webp)$/i.test(file)) return null;
  return file;
}

/** True when the poster root exists and holds at least one file. */
function posterDirReady() {
  try { return fs.readdirSync(POSTER_DIR).length > 0; } catch { return false; }
}

module.exports = { POSTER_DIR, posterFile, posterDirReady };
