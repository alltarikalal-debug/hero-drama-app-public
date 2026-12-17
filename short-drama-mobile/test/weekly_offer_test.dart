// Item 9: the week's coin offer, as a rule.
//
// Main's limits for this: a real seven-day boundary anchored to the install,
// no server, no money, no free coins, and a buy button that knows from the
// balance whether it can be paid. The featured item is an outfit from the
// bundled accessory catalogue, because the shipped series are all trial runs
// with no locked episode to discount.
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/services/coins/weekly_offer.dart';

const day = 24 * 60 * 60 * 1000;
const week = 7 * day;

const items = [
  WeeklyOfferItem(id: 'a', label: 'Hairpin', normalPrice: 300),
  WeeklyOfferItem(id: 'b', label: 'Crown', normalPrice: 900),
  WeeklyOfferItem(id: 'c', label: 'Cape', normalPrice: 800),
];

void main() {
  const t0 = 1765000000000; // an arbitrary install moment

  test('the first resolve anchors the week to now and offers a real discount',
      () {
    final offer = WeeklyOffer.resolve(items: items, nowMs: t0);

    expect(offer.hasOffer, isTrue);
    expect(offer.anchorMs, t0);
    expect(offer.endsAtMs, t0 + week);
    expect(offer.normalPrice, greaterThan(0));
    expect(offer.offerPrice, lessThan(offer.normalPrice));
    expect(offer.offerPrice, greaterThan(0), reason: 'never free');
  });

  test('it re-rolls exactly at the seven-day boundary, not before', () {
    final first = WeeklyOffer.resolve(items: items, nowMs: t0);

    final justBefore = WeeklyOffer.resolve(
        items: items,
        nowMs: t0 + week - 1,
        anchorMs: t0,
        storedWeek: first.week,
        storedItemId: first.itemId);
    expect(justBefore.itemId, first.itemId);
    expect(justBefore.endsAtMs, t0 + week);

    final atBoundary = WeeklyOffer.resolve(
        items: items,
        nowMs: t0 + week,
        anchorMs: t0,
        storedWeek: first.week,
        storedItemId: first.itemId);
    expect(atBoundary.week, 1);
    expect(atBoundary.endsAtMs, t0 + 2 * week);
    expect(atBoundary.itemId, isNot(first.itemId),
        reason: 'a new week must feature a different item');
  });

  test('a restart inside the week keeps the same item', () {
    final first = WeeklyOffer.resolve(items: items, nowMs: t0);
    final afterRestart = WeeklyOffer.resolve(
        items: items,
        nowMs: t0 + 3 * day,
        anchorMs: first.anchorMs,
        storedWeek: first.week,
        storedItemId: first.itemId);

    expect(afterRestart.itemId, first.itemId);
    expect(afterRestart.endsAtMs, first.endsAtMs,
        reason: 'the countdown must come from the stored boundary');
  });

  test('a backwards clock does not re-roll the offer', () {
    final first = WeeklyOffer.resolve(items: items, nowMs: t0 + 3 * day);
    final backwards = WeeklyOffer.resolve(
        items: items,
        nowMs: t0 - 5 * day, // clock moved before the install anchor
        anchorMs: t0,
        storedWeek: first.week,
        storedItemId: first.itemId);

    expect(backwards.week, 0);
    expect(backwards.itemId, first.itemId);
    expect(backwards.remaining(t0 - 5 * day), isNot(Duration.zero));
  });

  test('the countdown is derived from the boundary and never negative', () {
    final offer = WeeklyOffer.resolve(items: items, nowMs: t0);
    expect(offer.remaining(t0).inMilliseconds, week);
    expect(offer.remaining(t0 + week + 10 * day), Duration.zero);
    expect(offer.daysLeft(t0), 7);
    expect(offer.daysLeft(t0 + 6 * day), 1);
  });

  test('a short balance cannot pay for it, a full one can', () {
    final offer = WeeklyOffer.resolve(items: items, nowMs: t0);
    expect(offer.affordable(offer.offerPrice), isTrue);
    expect(offer.affordable(offer.offerPrice - 1), isFalse);
    expect(offer.affordable(0), isFalse);
  });

  test('the price the card shows is the price the charge path takes', () {
    final offer = WeeklyOffer.resolve(items: items, nowMs: t0);
    expect(
        WeeklyOffer.chargeFor(
            state: offer,
            itemId: offer.itemId!,
            normalPrice: offer.normalPrice),
        offer.offerPrice);
    // Any other item is charged its own normal price, this week or not.
    for (final it in items) {
      if (it.id == offer.itemId) continue;
      expect(
          WeeklyOffer.chargeFor(
              state: offer, itemId: it.id, normalPrice: it.normalPrice),
          it.normalPrice);
    }
  });

  test('with no offer active every purchase costs the normal price', () {
    const none = WeeklyOfferState.empty();
    for (final it in items) {
      expect(
          WeeklyOffer.chargeFor(
              state: none, itemId: it.id, normalPrice: it.normalPrice),
          it.normalPrice);
    }
  });

  test('no items, or an item that cannot be discounted, means no offer', () {
    expect(WeeklyOffer.resolve(items: const [], nowMs: t0).hasOffer, isFalse);
    final flat = WeeklyOffer.resolve(
        items: const [WeeklyOfferItem(id: 'x', label: 'X', normalPrice: 1)],
        nowMs: t0);
    expect(flat.hasOffer, isFalse);
  });
}
