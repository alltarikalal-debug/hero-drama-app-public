// Item 9: the offer survives a restart and does not move when the clock does.
//
// The rule is pinned in weekly_offer_test.dart. This pins the storage around
// it: the anchor is written once, a later launch inside the same week resolves
// the same series and the same boundary, and only a real week change re-rolls.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/services/coins/weekly_offer.dart';
import 'package:drama_now/services/coins/weekly_offer_service.dart';

const day = 24 * 60 * 60 * 1000;
final t0 = DateTime.utc(2026, 12, 6, 9);

const items = [
  WeeklyOfferItem(id: 'a', label: 'Hairpin', normalPrice: 300),
  WeeklyOfferItem(id: 'b', label: 'Crown', normalPrice: 900),
  WeeklyOfferItem(id: 'c', label: 'Cape', normalPrice: 800),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final service = WeeklyOfferService.instance;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    service.resetForTest();
  });

  test('the first resolve writes the anchor once', () async {
    final state = await service.ensure(items, now: t0);
    final prefs = await SharedPreferences.getInstance();

    expect(prefs.getInt(WeeklyOfferService.kAnchor),
        t0.millisecondsSinceEpoch);
    expect(prefs.getInt(WeeklyOfferService.kWeek), state.week);
    expect(prefs.getString(WeeklyOfferService.kSeries), state.itemId);
  });

  test('a later launch inside the week resolves the same offer', () async {
    final first = await service.ensure(items, now: t0);
    service.resetForTest();

    final later = await service.ensure(items,
        now: t0.add(const Duration(days: 3)));

    expect(later.itemId, first.itemId);
    expect(later.endsAtMs, first.endsAtMs);
    expect(later.offerPrice, first.offerPrice);
  });

  test('a real week change re-rolls the series and moves the boundary',
      () async {
    final first = await service.ensure(items, now: t0);
    final next = await service.ensure(items,
        now: t0.add(const Duration(milliseconds: 8 * day)));

    expect(next.week, first.week + 1);
    expect(next.itemId, isNot(first.itemId));
    expect(next.endsAtMs, first.endsAtMs + WeeklyOffer.rotationMs);
  });

  test('the charge path answers from the resolved state', () async {
    final state = await service.ensure(items, now: t0);
    expect(
        service.chargeFor(
            itemId: state.itemId!, normalPrice: state.normalPrice),
        state.offerPrice);
  });
}
