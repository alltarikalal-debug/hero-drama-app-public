// Item 9, end to end: the number the card shows is the number the purchase
// route takes. One price computation, in the charge path; the card reads it and
// the accessory service sends it.
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/coins/weekly_offer.dart';
import 'package:drama_now/services/coins/weekly_offer_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const items = [
  WeeklyOfferItem(id: 'a', label: 'Hairpin', normalPrice: 300),
  WeeklyOfferItem(id: 'b', label: 'Crown', normalPrice: 900),
  WeeklyOfferItem(id: 'c', label: 'Cape', normalPrice: 800),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockApi m;
  int bal() =>
      (m.respond('GET', '/me/coins', {})!['data']['balance'] as num).toInt();
  Map post(String p, [Map<String, dynamic> d = const {}]) =>
      m.respond('POST', p, {}, d)!['data'] as Map;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    WeeklyOfferService.instance.resetForTest();
    m = MockApi.instance;
    await m.ensureLoaded();
  });

  test('the featured item costs exactly the price the card shows', () async {
    final state = await WeeklyOfferService.instance.ensure(items);
    expect(state.hasOffer, isTrue);

    final price = WeeklyOfferService.instance
        .chargeFor(itemId: state.itemId!, normalPrice: state.normalPrice);
    expect(price, state.offerPrice);

    final before = bal();
    final res = post('/accessories/purchase', {'itemId': state.itemId, 'cost': price});
    expect(res['success'], isTrue, reason: 'the balance must cover the offer');
    expect(res['coins'], price);
    expect(bal(), before - price,
        reason: 'the balance must lose exactly the price shown');
  });

  test('with no offer active the same item costs its normal price', () async {
    final state = await WeeklyOfferService.instance.ensure(items);
    WeeklyOfferService.instance.resetForTest();

    final price = WeeklyOfferService.instance
        .chargeFor(itemId: state.itemId!, normalPrice: state.normalPrice);
    expect(price, state.normalPrice);
    expect(price, greaterThan(state.offerPrice));

    final before = bal();
    final res = post('/accessories/purchase', {'itemId': state.itemId, 'cost': price});
    if (res['success'] == true) {
      expect(bal(), before - price);
    } else {
      expect(res['cost'], price);
      expect(bal(), before);
    }
  });

  test('a balance below the offer price is refused, not partly charged',
      () async {
    final state = await WeeklyOfferService.instance.ensure(items);
    final price = state.offerPrice;
    // Ask for more than the balance holds: the route refuses and moves nothing.
    final before = bal();
    final res = post('/accessories/purchase',
        {'itemId': state.itemId, 'cost': before + price});
    expect(res['success'], isFalse);
    expect(res['code'], 'INSUFFICIENT_COINS');
    expect(bal(), before);
  });
}
