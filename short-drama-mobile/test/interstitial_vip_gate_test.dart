// VIP means ad-free, banners and interstitials alike.
//
// The interstitial was gated on isVip && HeroConfig.subNoAds, so a paying
// viewer could still be interrupted by an ad whenever the dashboard flag was
// off. Banners were already gated on isPro alone; the interstitial now follows
// the same rule, and the test asserts a VIP session never reaches the point of
// scheduling one rather than merely closing it early.
import 'package:drama_now/services/episode_ads.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a VIP session may not be shown an interstitial', () {
    expect(EpisodeAds.allowsInterstitial(isVip: true), isFalse);
    expect(EpisodeAds.allowsInterstitial(isVip: false), isTrue);
  });

  test('a VIP position tick never marks an episode for an ad', () async {
    final ads = EpisodeAds.instance;
    var paused = false, resumed = false;
    await ads.onPosition(
      episodeId: 'vip-ep-1',
      positionSec: 50,
      durationSec: 100,
      pause: () => paused = true,
      resume: () => resumed = true,
      episodeNumber: 9,
      isVip: true,
    );
    expect(ads.hasMarkedAnyEpisodeForTest(), isFalse,
        reason: 'the guard must stop the interstitial before it is scheduled, '
            'not dismiss it after it appears');
    expect(paused, isFalse);
    expect(resumed, isFalse);
  });
}
