'use strict';
/**
 * The documented mediaUrl path (WS0 owns src/mediaUrl.js in the design; WS2 owns
 * the implementation). This file exists so a consumer outside the media stream
 * imports a stable path and never builds a media URL itself:
 *
 *   const { mediaUrl } = require('./mediaUrl');
 *   coverImageUrl: mediaUrl(asset) || row.coverImageUrl
 *
 * Everything it exports lives in src/features/media/mediaUrl.js.
 */
module.exports = require('./features/media/mediaUrl');
