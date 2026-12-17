// D3: the dashboard's interstitial frequency controls have to reach the live
// player path. EpisodeAds.onPosition only checked "enabled", so everyEpisodes
// and minGapSeconds changed nothing; the rule that implements them
// (EpisodeAds.shouldShow) was called from tests alone.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/services/app_config_service.dart';
import 'package:drama_now/services/episode_ads.dart';

void main() {
  final ads = EpisodeAds.instance;

  setUp(() {
    ads.resetForTest();
    EpisodeAds.mobileOverrideForTest = true;
    EpisodeAds.showOverrideForTest =
        ({required VoidCallback pause, required VoidCallback resume}) async {
      pause();
      resume();
    };
    HeroConfig.apply(const {'ads': <String, dynamic>{}});
  });
  tearDown(() {
    EpisodeAds.mobileOverrideForTest = null;
    EpisodeAds.showOverrideForTest = null;
    AppConfigService.instance.applyAdsForTest(const {});
    HeroConfig.apply(null);
  });

  Future<bool> tick(String episodeId, int episodeNumber) async {
    await ads.onPosition(
      episodeId: episodeId,
      positionSec: 100,
      durationSec: 100,
      pause: () {},
      resume: () {},
      episodeNumber: episodeNumber,
    );
    return ads.markedEpisodesForTest.contains(episodeId);
  }

  test('everyEpisodes decides which episode gets the ad', () async {
    AppConfigService.instance.applyAdsForTest(const {
      'interstitialEnabled': true,
      'everyEpisodes': 3,
      'minGapSeconds': 0,
    });
    expect(await tick('freq-ep-5', 5), isFalse,
        reason: 'episode 5 is not a multiple of everyEpisodes=3');
    expect(await tick('freq-ep-6', 6), isTrue,
        reason: 'episode 6 is; the gate must not block every ad');
  });

  test('minGapSeconds keeps two ads apart', () async {
    AppConfigService.instance.applyAdsForTest(const {
      'interstitialEnabled': true,
      'everyEpisodes': 1,
      'minGapSeconds': 120,
    });
    expect(await tick('gap-ep-7', 7), isTrue);
    expect(await tick('gap-ep-8', 8), isFalse,
        reason: 'episode 8 follows immediately, inside the 120s minimum gap');
  });

  test('interstitialEnabled=false still stops it', () async {
    AppConfigService.instance.applyAdsForTest(const {
      'interstitialEnabled': false,
      'everyEpisodes': 1,
      'minGapSeconds': 0,
    });
    expect(await tick('off-ep-9', 9), isFalse);
  });
}
