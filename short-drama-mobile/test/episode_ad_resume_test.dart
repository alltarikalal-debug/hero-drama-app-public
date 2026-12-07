// A5: a failed interstitial must not leave the player paused with nothing on
// screen. Every way out of the ad - it throws, it never reports back, or it
// ends normally - resumes the player exactly once, and only the two failures
// that actually interrupted playback say anything to the viewer.
import 'dart:async';

import 'package:drama_now/services/episode_ads.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues(<String, Object>{});

  final ads = EpisodeAds.instance;
  var pauses = 0;
  var resumes = 0;
  var told = 0;

  setUp(() {
    ads.resetForTest();
    pauses = 0;
    resumes = 0;
    told = 0;
    EpisodeAds.mobileOverrideForTest = true;
    EpisodeAds.showOverrideForTest = null;
    EpisodeAds.showBound = const Duration(minutes: 2);
  });

  tearDown(() {
    EpisodeAds.mobileOverrideForTest = null;
    EpisodeAds.adRunForTest = null;
    EpisodeAds.showBound = const Duration(minutes: 2);
    ads.resetForTest();
  });

  Future<void> tick() => ads.onPosition(
        episodeId: 'ep-a5',
        positionSec: 600,
        durationSec: 600,
        episodeNumber: 99,
        pause: () => pauses++,
        resume: () => resumes++,
        onUnavailable: () => told++,
      );

  test('an ad that throws resumes the player and says so once', () async {
    EpisodeAds.adRunForTest = ({required onShown, required onDone}) async {
      onShown();
      throw StateError('no fill');
    };

    await tick();

    expect(pauses, 1);
    expect(resumes, 1, reason: 'the player must never be left paused');
    expect(told, 1, reason: 'the viewer is told once, not twice');
  });

  test('an ad that never reports back is bounded, resumed and explained',
      () async {
    EpisodeAds.showBound = const Duration(milliseconds: 30);
    EpisodeAds.adRunForTest = ({required onShown, required onDone}) {
      onShown();
      return Completer<void>().future; // an ad that never says it is over
    };

    await tick();

    expect(resumes, 1);
    expect(told, 1);
  });

  test('an ad that ends normally resumes once and says nothing', () async {
    EpisodeAds.adRunForTest = ({required onShown, required onDone}) async {
      onShown();
      onDone();
    };

    await tick();

    expect(resumes, 1);
    expect(told, 0, reason: 'a normal ad needs no apology');
  });

  test('an ad that never appeared never pauses and says nothing', () async {
    EpisodeAds.adRunForTest = ({required onShown, required onDone}) async {};

    await tick();

    expect(pauses, 0);
    expect(resumes, 0);
    expect(told, 0,
        reason: 'nothing was interrupted, so there is nothing to tell the '
            'viewer');
  });
}
