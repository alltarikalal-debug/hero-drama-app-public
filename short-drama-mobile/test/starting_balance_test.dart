import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/core/app_knobs.dart';
import 'package:drama_now/services/api/mock_api.dart';

/// A new user must be able to buy the cheapest accessory on their first shop
/// visit. The check reads the real price list, so a future price change that
/// outruns the starting balance fails here instead of shipping a broke screen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('starting balance covers the cheapest accessory', () async {
    final raw = await rootBundle.loadString('assets/config/accessories.json');
    final catalog = (jsonDecode(raw) as Map)['catalog'] as List;
    final prices = [
      for (final c in catalog) (c['coins'] as num?)?.toInt() ?? 0
    ]..removeWhere((p) => p <= 0);
    expect(prices, isNotEmpty);
    final cheapest = prices.reduce((a, b) => a < b ? a : b);
    expect(AppKnobs.startingCoins, greaterThanOrEqualTo(cheapest),
        reason: 'starting coins ${AppKnobs.startingCoins} < cheapest $cheapest');
  });

  test('a new balance actually starts at the knob and survives a purchase',
      () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    final start = m.respond('GET', '/me/coins', {})!['data']['balance'] as int;
    expect(start, AppKnobs.startingCoins);

    final raw = await rootBundle.loadString('assets/config/accessories.json');
    final catalog = (jsonDecode(raw) as Map)['catalog'] as List;
    final cheapest = catalog
        .map((c) => Map<String, dynamic>.from(c as Map))
        .reduce((a, b) => ((a['coins'] as num) <= (b['coins'] as num)) ? a : b);

    final buy = m.respond('POST', '/accessories/purchase', {},
        {'cost': (cheapest['coins'] as num).toInt()});
    expect(buy, isNotNull);
    final after = m.respond('GET', '/me/coins', {})!['data']['balance'] as int;
    expect(after, start - (cheapest['coins'] as num).toInt());
  });
}
