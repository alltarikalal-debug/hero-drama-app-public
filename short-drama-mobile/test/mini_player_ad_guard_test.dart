// Mini player, part 3: the ads must not land on the bar.
//
// Two rules from the owner of this block: an interstitial must not fire into a
// mini player, and a rewarded ad must not be able to run behind one. The
// rewarded half is [PlaybackSession.pauseForAd] (pinned in
// playback_session_test.dart); this pins the interstitial half through the real
// decision path - EpisodeAds.onPosition, the only place an in-player
// interstitial is scheduled from.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

import 'package:drama_now/models/drama/episode_model.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/episode_ads.dart';
import 'package:drama_now/services/player/playback_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues(<String, Object>{});

  final ads = EpisodeAds.instance;
  final session = PlaybackSession.instance;
  var shown = 0;

  setUp(() {
    ads.resetForTest();
    session.resetForTest();
    shown = 0;
    EpisodeAds.mobileOverrideForTest = true;
    EpisodeAds.showOverrideForTest =
        ({required pause, required resume}) async => shown++;
  });

  tearDown(() {
    EpisodeAds.mobileOverrideForTest = null;
    EpisodeAds.showOverrideForTest = null;
    ads.resetForTest();
    session.resetForTest();
  });

  Future<void> tick({int position = 600}) => ads.onPosition(
        episodeId: 'ep-1',
        positionSec: position,
        durationSec: 600,
        episodeNumber: 99,
        pause: () {},
        resume: () {},
      );

  test('an interstitial does not fire while the episode plays in the bar',
      () async {
    session.handoff(
      controller:
          VideoPlayerController.networkUrl(Uri.parse('https://e.test/a.mp4')),
      episodeId: 'ep-1',
      seriesId: 'se-1',
      seriesTitle: 'The Heir',
      episodeLabel: 'EP 1',
      series: const SeriesModel(id: 'se-1', slug: 'se-1', title: 'The Heir'),
      episodes: const [EpisodeModel(id: 'ep-1', seriesId: 'se-1', episodeNumber: 1)],
      index: 0,
    );
    expect(session.isMini, isTrue);

    await tick();
    await tick(position: 601);

    expect(shown, 0);
    expect(ads.hasMarkedAnyEpisodeForTest(), isFalse,
        reason: 'nothing may be scheduled for an episode in the bar');
  });

  test('the same tick does fire in the full player', () async {
    expect(session.isMini, isFalse);

    await tick();

    expect(shown, 1);
    expect(ads.hasMarkedAnyEpisodeForTest(), isTrue);
  });
}
