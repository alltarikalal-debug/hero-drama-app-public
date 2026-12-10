// Mini player, part 2: the bar a viewer actually sees.
//
// The session contract is pinned in playback_session_test.dart. This covers the
// bar itself: it is absent until an episode is handed over, it names the series
// and the episode, it does not create or replace the controller when its
// buttons are used, and closing it ends the session.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';

import 'package:drama_now/models/drama/episode_model.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/widgets/mini_player_bar.dart';
import 'package:drama_now/services/player/playback_session.dart';

const series = SeriesModel(id: 'se-1', slug: 'se-1', title: 'The Heir');
const episodes = [
  EpisodeModel(id: 'ep-1', seriesId: 'se-1', episodeNumber: 1),
];

Widget host() => const MaterialApp(
      home: Scaffold(
        body: Column(children: [Expanded(child: SizedBox()), MiniPlayerBar()]),
      ),
    );

void main() {
  final session = PlaybackSession.instance;

  setUp(() => session.resetForTest());
  tearDown(() => session.resetForTest());

  testWidgets('no session, no bar', (tester) async {
    await tester.pumpWidget(host());
    expect(find.byKey(const Key('mini_player_bar')), findsNothing);
  });

  testWidgets('a handed-off episode shows as a bar with its name',
      (tester) async {
    final c = VideoPlayerController.networkUrl(Uri.parse('https://e.test/a.mp4'));
    session.handoff(
      controller: c,
      episodeId: 'ep-1',
      seriesId: series.id,
      seriesTitle: series.title,
      episodeLabel: 'EP 1',
      series: series,
      episodes: episodes,
      index: 0,
    );

    await tester.pumpWidget(host());
    await tester.pump();

    expect(find.byKey(const Key('mini_player_bar')), findsOneWidget);
    expect(find.text('The Heir'), findsOneWidget);
    expect(find.text('EP 1'), findsOneWidget);
    // The bar shows the session's own controller and makes no other one.
    expect(identical(session.controller, c), isTrue);
  });

  testWidgets('play/pause never replaces the controller', (tester) async {
    final c = VideoPlayerController.networkUrl(Uri.parse('https://e.test/a.mp4'));
    session.handoff(
      controller: c,
      episodeId: 'ep-1',
      seriesId: series.id,
      seriesTitle: series.title,
      episodeLabel: 'EP 1',
      series: series,
      episodes: episodes,
      index: 0,
    );

    await tester.pumpWidget(host());
    await tester.pump();

    await tester.tap(find.byKey(const Key('mini_player_play_pause')));
    await tester.pump();
    // Uninitialized in this harness, so the tap is a guarded no-op: the
    // point is that nothing was created, disposed or swapped.
    expect(identical(session.controller, c), isTrue);
    expect(find.byKey(const Key('mini_player_bar')), findsOneWidget);
  });

  testWidgets('closing the bar ends the session and removes it',
      (tester) async {
    session.handoff(
      controller:
          VideoPlayerController.networkUrl(Uri.parse('https://e.test/a.mp4')),
      episodeId: 'ep-1',
      seriesId: series.id,
      seriesTitle: series.title,
      episodeLabel: 'EP 1',
      series: series,
      episodes: episodes,
      index: 0,
    );

    await tester.pumpWidget(host());
    await tester.pump();

    await tester.tap(find.byKey(const Key('mini_player_close')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('mini_player_bar')), findsNothing);
    expect(session.controller, isNull);
    expect(session.isMini, isFalse);
  });
}
