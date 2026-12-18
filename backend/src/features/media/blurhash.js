'use strict';
/**
 * BlurHash encoding, written here instead of adding a package (WS2).
 *
 * A blurhash is a short string the app draws as a blurred placeholder before
 * the real image arrives. It is a small DCT over the image, base83-encoded —
 * about a hundred lines, no dependency, and it runs on the raw RGBA pixels that
 * the image step already has in memory.
 *
 * The implementation follows the reference algorithm (woltapp/blurhash)
 * exactly: linear-light averages, the same quantisation, the same base83
 * alphabet. test/stream-media.mjs pins it against a vector produced by that
 * reference so a drift here cannot pass silently.
 */
const DIGITS = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz#$%*+,-.:;=?@[]^_{|}~';

function encode83(n, length) {
  let result = '';
  for (let i = 1; i <= length; i++) {
    const digit = (Math.floor(n) / Math.pow(83, length - i)) % 83;
    result += DIGITS[Math.floor(digit)];
  }
  return result;
}

function sRGBToLinear(value) {
  const v = value / 255;
  return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
}

function linearToSRGB(value) {
  const v = Math.max(0, Math.min(1, value));
  return v <= 0.0031308
    ? Math.trunc(v * 12.92 * 255 + 0.5)
    : Math.trunc((1.055 * Math.pow(v, 1 / 2.4) - 0.055) * 255 + 0.5);
}

const signPow = (val, exp) => (val < 0 ? -1 : 1) * Math.pow(Math.abs(val), exp);

/**
 * @param {Uint8Array|Buffer} pixels RGBA, 4 bytes per pixel, row-major
 * @param {number} width
 * @param {number} height
 * @param {number} [componentX=4] horizontal components (1..9)
 * @param {number} [componentY=3] vertical components (1..9)
 * @returns {string} the blurhash
 */
function encode(pixels, width, height, componentX = 4, componentY = 3) {
  if (!(componentX >= 1 && componentX <= 9) || !(componentY >= 1 && componentY <= 9)) {
    throw new Error('BlurHash needs 1..9 components on each axis');
  }
  if (!width || !height || pixels.length < width * height * 4) {
    throw new Error('BlurHash: pixel buffer does not match width/height');
  }
  const factors = [];
  for (let y = 0; y < componentY; y++) {
    for (let x = 0; x < componentX; x++) {
      const normalisation = x === 0 && y === 0 ? 1 : 2;
      let r = 0; let g = 0; let b = 0;
      for (let py = 0; py < height; py++) {
        for (let px = 0; px < width; px++) {
          const basis = normalisation * Math.cos((Math.PI * x * px) / width) * Math.cos((Math.PI * y * py) / height);
          const i = 4 * (px + py * width);
          r += basis * sRGBToLinear(pixels[i]);
          g += basis * sRGBToLinear(pixels[i + 1]);
          b += basis * sRGBToLinear(pixels[i + 2]);
        }
      }
      const scale = 1 / (width * height);
      factors.push([r * scale, g * scale, b * scale]);
    }
  }

  const dc = factors[0];
  const ac = factors.slice(1);

  let hash = encode83((componentX - 1) + (componentY - 1) * 9, 1);

  let maximumValue;
  if (ac.length > 0) {
    let actualMaximumValue = 0;
    for (const f of ac) actualMaximumValue = Math.max(actualMaximumValue, f[0], f[1], f[2]);
    const quantisedMaximumValue = Math.floor(Math.max(0, Math.min(82, Math.floor(actualMaximumValue * 166 - 0.5))));
    maximumValue = (quantisedMaximumValue + 1) / 166;
    hash += encode83(quantisedMaximumValue, 1);
  } else {
    maximumValue = 1;
    hash += encode83(0, 1);
  }

  hash += encode83((linearToSRGB(dc[0]) << 16) + (linearToSRGB(dc[1]) << 8) + linearToSRGB(dc[2]), 4);

  for (const f of ac) {
    const quant = (v) => Math.floor(Math.max(0, Math.min(18, Math.floor(signPow(v / maximumValue, 0.5) * 9 + 9.5))));
    hash += encode83(quant(f[0]) * 19 * 19 + quant(f[1]) * 19 + quant(f[2]), 2);
  }
  return hash;
}

module.exports = { encode, encode83, DIGITS };
