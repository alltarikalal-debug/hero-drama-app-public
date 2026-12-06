import 'package:drama_now/services/coins/weekly_offer.dart';
import 'package:flutter_test/flutter_test.dart';

/// The weekly offer's discount is a dashboard setting now. It must stay a real
/// discount: never 100 percent, never a free item, never above the normal price
/// - the rule the code already enforced at the old fixed 30.
void main() {
  tearDown(() =>
      WeeklyOffer.setDiscountPercent(WeeklyOffer.defaultDiscountPercent));

  test('the dashboard value is clamped below 100', () {
    WeeklyOffer.setDiscountPercent(100);
    expect(WeeklyOffer.discountPercent, WeeklyOffer.maxDiscountPercent);
    expect(WeeklyOffer.discountPercent, lessThan(100));

    WeeklyOffer.setDiscountPercent(0);
    expect(WeeklyOffer.discountPercent, 1, reason: 'at least one percent');
    WeeklyOffer.setDiscountPercent(-40);
    expect(WeeklyOffer.discountPercent, 1);
  });

  test('no setting can make the featured item free', () {
    WeeklyOffer.setDiscountPercent(100);
    for (final normal in [2, 3, 50, 999]) {
      final price = WeeklyOffer.discountedPrice(normal);
      expect(price, greaterThanOrEqualTo(1), reason: 'never free at $normal');
      expect(price, lessThan(normal), reason: 'always a discount at $normal');
    }
  });

  test('the resolved offer uses the configured percent', () {
    const items = [WeeklyOfferItem(id: 'a', label: 'Outfit', normalPrice: 100)];
    WeeklyOffer.setDiscountPercent(50);
    final state = WeeklyOffer.resolve(items: items, nowMs: 0);
    expect(state.offerPrice, 50);
    WeeklyOffer.setDiscountPercent(10);
    final again = WeeklyOffer.resolve(items: items, nowMs: 0);
    expect(again.offerPrice, 90);
  });

  test('an item with nothing to discount still yields no offer', () {
    const items = [WeeklyOfferItem(id: 'a', label: 'Outfit', normalPrice: 1)];
    WeeklyOffer.setDiscountPercent(90);
    final state = WeeklyOffer.resolve(items: items, nowMs: 0);
    expect(state.hasOffer, isFalse);
  });
}
