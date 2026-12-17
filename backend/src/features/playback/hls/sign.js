'use strict';
/**
 * Signed URLs for the HLS manifest AND every segment.
 *
 * The MP4 path already signs `${episodeId}.${userId}.${exp}`. HLS adds the
 * object path to the same idea, and a distinct prefix (`hls.`) so a token
 * minted for one surface can never be replayed on the other:
 *
 *   sig = HMAC-SHA256(secret, `hls.${episodeId}.${userId}.${exp}.${relPath}`)
 *
 * Every URL the player receives is therefore bound to one viewer, one episode,
 * one object and one expiry. The manifest is rewritten per request, so the
 * segments a player loads carry signatures minted for that viewer only.
 */
const crypto = require('node:crypto');

function createSigner({ secret, ttlSeconds = 1800, publicBase = '', mountPath = '/api/v1/playback/hls' }) {
  const enabled = typeof secret === 'string' && secret.length > 0;
  const b64 = (buf) => Buffer.from(buf).toString('base64url');

  function sig(episodeId, userId, exp, relPath) {
    return crypto.createHmac('sha256', secret).update(`hls.${episodeId}.${userId}.${exp}.${relPath}`).digest('base64url');
  }

  function token(episodeId, userId, nowMs = Date.now()) {
    const exp = Math.floor(nowMs / 1000) + ttlSeconds;
    return { exp, sig: sig(episodeId, userId, exp, '') };
  }

  function urlFor(relPath, { episodeId, userId, exp }) {
    const s = sig(episodeId, userId, exp, relPath);
    // The viewer id travels in the URL because the signature is bound to it;
    // it is the caller's own id, and it is what makes a copied URL useless to
    // a different account.
    const q = `u=${encodeURIComponent(userId)}&exp=${exp}&sig=${encodeURIComponent(s)}`;
    const path = `${mountPath}/${encodeURIComponent(episodeId)}/${relPath.split('/').map(encodeURIComponent).join('/')}?${q}`;
    return publicBase ? publicBase.replace(/\/+$/, '') + path : path;
  }

  function verify(episodeId, userId, exp, relPath, given) {
    if (!enabled) return false;
    if (!Number.isInteger(exp) || exp <= Math.floor(Date.now() / 1000)) return false;
    if (typeof given !== 'string' || !given) return false;
    const expect = Buffer.from(sig(episodeId, userId, exp, relPath));
    const actual = Buffer.from(given);
    if (expect.length !== actual.length) return false;
    return crypto.timingSafeEqual(expect, actual);
  }

  return { enabled, ttlSeconds, token, urlFor, verify, sig };
}

/**
 * Rewrite a stored playlist so every URI it hands out is signed.
 * `#EXT-X-MAP:URI="init.mp4"` is rewritten too — the init segment is a real
 * object and gets the same treatment as the media segments.
 */
function rewritePlaylist(text, signUri) {
  return text
    .split('\n')
    .map((line) => {
      const t = line.trim();
      if (!t) return line;
      if (t.startsWith('#')) {
        if (t.startsWith('#EXT-X-MAP:')) {
          return line.replace(/URI="([^"]+)"/, (_, uri) => `URI="${signUri(uri)}"`);
        }
        return line;
      }
      return signUri(t);
    })
    .join('\n');
}

module.exports = { createSigner, rewritePlaylist };
