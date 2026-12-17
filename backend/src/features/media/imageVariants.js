'use strict';
/**
 * WebP derivatives and the blurhash, generated at upload (WS2).
 *
 * Three WebP sizes per image (thumb / card / hero) plus a blurhash, produced
 * from one decode of the original. `sharp` is the one dependency this stream
 * needs (the design calls for it: Node ships no WebP codec). It is loaded
 * lazily so that:
 *
 *   - a server without it still uploads and serves originals, and
 *   - the dashboard can say *why* derivatives are missing instead of showing
 *     an empty column that looks like a bug.
 *
 * A request for the package to be added to backend/package.json is filed as
 * patches/package.json.patch; until it is merged, `available()` reports false
 * and every image is stored with `optimizedAt = null` and an honest reason.
 */
let sharpModule;
let sharpError;

function loadSharp() {
  if (sharpModule !== undefined) return sharpModule;
  try {
    // eslint-disable-next-line global-require
    sharpModule = require('sharp');
    sharpModule.cache({ memory: 64, files: 0, items: 32 });
  } catch (e) {
    sharpModule = null;
    sharpError = e.message;
  }
  return sharpModule;
}

function available() {
  return Boolean(loadSharp());
}

function unavailableReason() {
  loadSharp();
  return sharpError ? `sharp is not installed: ${sharpError}` : '';
}

const SIZE_ORDER = ['thumb', 'card', 'hero'];
const DEFAULT_SIZES = { thumb: 320, card: 720, hero: 1600 };

/** Validate + normalise the `media_image_variants` setting. */
function normaliseSizes(value) {
  const out = { ...DEFAULT_SIZES };
  if (value && typeof value === 'object' && !Array.isArray(value)) {
    for (const name of SIZE_ORDER) {
      const n = Number(value[name]);
      if (Number.isInteger(n) && n >= 32 && n <= 4096) out[name] = n;
    }
  }
  return out;
}

/** A key for one derivative, next to the original: "a/b.png" -> "a/_variants/b.png.thumb.webp". */
function variantKeyFor(key, size) {
  const clean = String(key).replace(/^\/+/, '');
  const slash = clean.lastIndexOf('/');
  const dir = slash < 0 ? '' : clean.slice(0, slash + 1);
  const name = slash < 0 ? clean : clean.slice(slash + 1);
  return `${dir}_variants/${name}.${size}.webp`;
}

/**
 * Produce the derivatives for one image.
 *
 * @param {Buffer} buffer the original bytes
 * @param {object} [opts]
 * @param {object} [opts.sizes]   {thumb, card, hero} target widths
 * @param {number} [opts.quality] WebP quality 1..100
 * @returns {Promise<{width:number,height:number,blurHash:string,variants:object,skipped?:string}>}
 */
async function generate(buffer, { sizes = DEFAULT_SIZES, quality = 78 } = {}) {
  const sharp = loadSharp();
  if (!sharp) throw new Error(unavailableReason() || 'sharp is not installed');
  const target = normaliseSizes(sizes);
  const q = Math.max(1, Math.min(100, Number(quality) || 78));

  const meta = await sharp(buffer, { failOn: 'none' }).metadata();
  const width = meta.width || 0;
  const height = meta.height || 0;
  if (!width || !height) throw new Error('image has no readable dimensions');

  const variants = {};
  for (const name of SIZE_ORDER) {
    const targetWidth = Math.min(target[name], width);
    const info = await sharp(buffer, { failOn: 'none' })
      .rotate() // honour EXIF orientation before resizing
      .resize({ width: targetWidth, withoutEnlargement: true })
      .webp({ quality: q, effort: 4 })
      .toBuffer({ resolveWithObject: true });
    variants[name] = {
      width: info.info.width,
      height: info.info.height,
      bytes: info.data.length,
      contentType: 'image/webp',
      buffer: info.data,
    };
  }

  // Blurhash from a small RGBA decode: 32px wide keeps the DCT cheap and the
  // result is a placeholder, so more pixels would not be visible.
  const blurWidth = 32;
  const blurHeight = Math.max(1, Math.round((height / width) * blurWidth));
  const { data } = await sharp(buffer, { failOn: 'none' })
    .rotate()
    .resize({ width: blurWidth, height: blurHeight, fit: 'fill' })
    .ensureAlpha()
    .raw()
    .toBuffer({ resolveWithObject: true });
  // eslint-disable-next-line global-require
  const blurHash = require('./blurhash').encode(new Uint8Array(data), blurWidth, blurHeight, 4, 3);

  return { width, height, blurHash, variants };
}

module.exports = { available, unavailableReason, generate, normaliseSizes, variantKeyFor, SIZE_ORDER, DEFAULT_SIZES };
