// Mini player, part 1: the session contract.
//
// The whole point of the session is that the controller survives the player
// screen. That is only safe if exactly one controller can ever be live, if the
// player gets back the very same object (not a fresh one at position zero), and
// if a session for another episode is closed instead of left running. These
// tests pin those three rules directly, with a controller object that is never
// initialized, so nothing here touches a decoder.
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';

import 'package:drama_now/models/drama/episode_model.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/player/playback_session.dart';

const series = SeriesModel(id: 'se-1', slug: 'se-1', title: 'The Heir');
final episodes = [
  const EpisodeModel(id: 'ep-1', seriesId: 'se-1', episodeNumber: 1),
  const EpisodeModel(id: 'ep-2', seriesId: 'se-1', episodeNumber: 2),
];

VideoPlayerController controller() =>
    VideoPlayerController.networkUrl(Uri.parse('https://example.test/ep.mp4'));

void handoff(PlaybackSession s, VideoPlayerController c, {String ep = 'ep-1'}) {
  s.handoff(
    controller: c,
    episodeId: ep,
    seriesId: series.id,
    seriesTitle: series.title,
    episodeLabel: 'EP 1',
    series: series,
    episodes: episodes,
    index: 0,
  );
}

void main() {
  final session = PlaybackSession.instance;

  setUp(() => session.resetForTest());
  tearDown(() => session.resetForTest());

  test('a handed-off controller is the mini session, not a second one', () {
    final c = controller();
    expect(session.isMini, isFalse);

    handoff(session, c);

    expect(session.isMini, isTrue);
    expect(identical(session.controller, c), isTrue);
    expect(session.seriesTitle, 'The Heir');
    expect(session.episodeLabel, 'EP 1');
    expect(session.episodeId, 'ep-1');
  });

  test('the player takes back the same controller for the same episode', () async {
    final c = controller();
    handoff(session, c);

    final back = await session.takeForPlayer('ep-1');

    expect(identical(back, c), isTrue, reason: 'a new controller would restart playback');
    expect(session.isMini, isFalse);
    expect(session.controller, isNull);
  });

  test('a session for another episode is closed, never left playing', () async {
    final c = controller();
    handoff(session, c, ep: 'ep-1');

    final back = await session.takeForPlayer('ep-2');

    expect(back, isNull);
    expect(session.controller, isNull);
    expect(session.isMini, isFalse);
  });

  test('closing the bar ends the session and keeps no metadata', () async {
    handoff(session, controller());

    await session.close();

    expect(session.controller, isNull);
    expect(session.isMini, isFalse);
    expect(session.episodeId, isNull);
    expect(session.seriesTitle, isNull);
    expect(session.episodes, isEmpty);
  });

  test('an empty session answers the player with nothing to adopt', () async {
    expect(await session.takeForPlayer('ep-1'), isNull);
    expect(session.isMini, isFalse);
  });

  test('pausing for an ad is a no-op when no mini session is playing', () {
    // Must not throw with no controller, and must not invent a session.
    session.pauseForAd();
    expect(session.isMini, isFalse);
  });
}
