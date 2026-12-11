import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/core/ads_config.dart';
import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/services/app_config_service.dart';

// D2: the App Settings > Ads unit fields were sent by the backend and read by
// nobody. AdsConfig must use them when the Hero form is empty, and the Hero
// form must still win when it is filled.
void main() {
  tearDown(() {
    HeroConfig.apply(null);
    AppConfigService.instance.applyAdsForTest(const {});
  });

  test('App Settings > Ads interstitial unit is used when the Hero form is empty', () {
    HeroConfig.apply(const {'ads': <String, dynamic>{}});
    AppConfigService.instance
        .applyAdsForTest(const {'androidUnitId': 'ca-app-pub-1111111111111111/2222222222'});
    expect(AdsConfig.interstitialUnit, 'ca-app-pub-1111111111111111/2222222222');
  });

  test('the Hero form still wins over the App Settings field', () {
    HeroConfig.apply(const {
      'ads': {'interstitialUnit': 'ca-app-pub-3333333333333333/4444444444'},
    });
    AppConfigService.instance
        .applyAdsForTest(const {'androidUnitId': 'ca-app-pub-1111111111111111/2222222222'});
    expect(AdsConfig.interstitialUnit, 'ca-app-pub-3333333333333333/4444444444');
  });

  test('with neither set the chain falls through to the build define or test id', () {
    HeroConfig.apply(const {'ads': <String, dynamic>{}});
    AppConfigService.instance.applyAdsForTest(const {'androidUnitId': ''});
    expect(AdsConfig.interstitialUnit, AdsConfig.testInterstitial);
  });
}
