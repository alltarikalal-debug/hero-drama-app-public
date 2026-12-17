// Owner decision, 05:36: an ad on every episode. The shipped value lives in the
// bundled offline payload and in the app's fallback for when no config has
// loaded; both must be 1, or a future change to the default silently cuts his
// ad load by two thirds.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/services/app_config_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the bundled offline payload ships every-episode ads', () async {
    final raw = await rootBundle.loadString('assets/mock/config.json');
    final ads = (jsonDecode(raw) as Map)['ads'] as Map;
    expect(ads['interstitialEnabled'], isTrue);
    expect(ads['everyEpisodes'], 1,
        reason: 'an ad on every episode (owner, 05:36)');
    expect(ads['minGapSeconds'], 0);
  });

  test('with no config loaded the app still defaults to every episode', () {
    final c = AppConfigService.instance;
    expect(c.interstitialEveryEpisodes, 1);
    expect(c.interstitialMinGapSeconds, 0);
  });
}
