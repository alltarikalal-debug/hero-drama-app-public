'use strict';
// The accessory catalogue's prices, server-side.
//
// The app ships the same ids, slots and costs in
// short-drama-mobile/assets/config/accessories.json, and POST
// /accessories/purchase used to charge parseInt(body.cost): whatever the caller
// asked for, bounded only by 1..100000. That made it the one place in the whole
// coin system where a client could create value out of nothing. A 250-coin item
// could be bought for 1 coin, and nothing recorded that it had been bought, so
// it could be bought again and again and did not survive a reinstall.
//
// The price now comes from here. The request's cost is ignored, the item id has
// to be one of these rows, and ownership is the ledger row itself (type
// 'accessory', refId = itemId), which grantCoins already writes and which lives
// on the server, so a second purchase is refused and a reinstall keeps the item.
//
// This table is a copy of the app's catalogue, so the two can drift. They must
// not: backend/test/accessory-prices.mjs reads the app's JSON and fails when the
// two disagree on an id, a slot or a price, in either direction. Run it whenever
// either side changes; CI runs it in flutter-verify.
//
// The Phoenix Crown is in the catalogue at its real price, and the app keeps it
// off the shelf (AccessoryService.withheldFromSale) until Muse's redraw lands.
// The server does not second-guess that: an item that is priced can be bought,
// at its price. Withholding is a shop-window decision, not a money rule.
const CATALOGUE = Object.freeze({
  hairpin: Object.freeze({ coins: 300, slot: 'head' }),
  crown: Object.freeze({ coins: 900, slot: 'head' }),
  earrings: Object.freeze({ coins: 250, slot: 'ear' }),
  necklace: Object.freeze({ coins: 400, slot: 'neck' }),
  weapon: Object.freeze({ coins: 700, slot: 'hand' }),
  cape: Object.freeze({ coins: 800, slot: 'back' }),
});

/** The server's price for an item, or null when the id is not in the catalogue. */
function priceOf(itemId) {
  const id = String(itemId == null ? '' : itemId);
  return Object.prototype.hasOwnProperty.call(CATALOGUE, id) ? CATALOGUE[id].coins : null;
}

module.exports = { CATALOGUE, priceOf };
