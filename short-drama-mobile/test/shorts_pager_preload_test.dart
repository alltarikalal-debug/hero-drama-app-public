// The Shorts tab is a vertical pager: one episode per page, swipe up for the
// next, the page you are looking at plays and the others do not. Nothing tested
// any of that. The three Shorts tests that existed cover the caption, the action
// rail at 2.0x and the loading state, so a regression in the pager itself - the
// thing the whole screen is - could only ever be found on a device.
//
// This test pins the pager and the three lifecycle rules that came with the
// preload work:
//   - the page after the current one initialises its decoder without playing
//   - the page behind the current one gives its decoder back, so there is one
//     playing decoder and one preloading, never two playing plus a third coming
//   - leaving the tab pauses the clip that was playing
//
// The controllers are faked through debugVideoControllerFactory: a real one
// would need a platform decoder, and what is under test here is when the feed
// creates, plays, pauses and disposes them - not the decoder.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';
import 'package:video_player/video_player.dart';

import 'package:drama_now/presentation/drama/shorts_content.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/media/video_controller_factory.dart';

/// Records what the feed asks of a controller. initialize() deliberately leaves
/// the value uninitialised: a real initialised controller would make the page
/// render a platform video view, and this test is about play/pause/dispose.
class _FakeVideoController extends VideoPlayerController {
  _FakeVideoController(String url) : super.networkUrl(Uri.parse(url));

  int inits = 0;
  int plays = 0;
  int pauses = 0;
  int disposes = 0;

  @override
  Future<void> initialize() async {
    inits++;
  }

  @override
  Future<void> play() async {
    plays++;
    value = value.copyWith(isPlaying: true);
  }

  @override
  Future<void> pause() async {
    pauses++;
    value = value.copyWith(isPlaying: false);
  }

  @override
  Future<void> setLooping(bool looping) async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> dispose() async {
    disposes++;
    // Safe: this fake never creates a platform texture, so the base dispose has
    // nothing to release. Calling it keeps must_call_super satisfied.
    await super.dispose();
  }
}

void main() {
  late List<_FakeVideoController> fakes;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MockApi.instance.ensureLoaded();
    shortsUrlCache.clear();
    fakes = <_FakeVideoController>[];
    debugVideoControllerFactory = (String url) {
      final c = _FakeVideoController(url);
      fakes.add(c);
      return c;
    };
  });

  tearDown(() {
    debugVideoControllerFactory = null;
  });

  /// The mock resolves through a real event loop, so the feed needs both: the
  /// real loop to finish the API call, the pump to render what came back.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 10; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Future<ValueNotifier<int>> mountFeed(WidgetTester t) async {
    final tab = ValueNotifier<int>(ShortsContent.tabIndex);
    await t.pumpWidget(ProviderScope(
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          home: Scaffold(body: ShortsContent(activeTab: tab)),
        ),
      ),
    ));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    // A first page that has not landed offers a retry; tapping it is what makes
    // the feed arrive under fake-async (same sequence as the rail test).
    final retry = find.byKey(const ValueKey('network_retry_button'));
    if (retry.evaluate().isNotEmpty) await t.tap(retry);
    await settle(t);
    return tab;
  }

  /// boundedWait arms a timer inside the controller path; the test has to let
  /// the tree go and let that timer fire, or the binding fails the case for a
  /// pending timer that has nothing to do with what it asserted.
  Future<void> unmount(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 20));
  }

  testWidgets('the feed is a vertical pager, one episode per page', (t) async {
    await mountFeed(t);
    final pager = t.widget<PageView>(find.byType(PageView));
    expect(pager.scrollDirection, Axis.vertical,
        reason: 'Shorts is a vertical feed, not a grid or a horizontal carousel');
    await unmount(t);
  });

  testWidgets('the current page plays, the next one only prepares', (t) async {
    await mountFeed(t);
    expect(fakes.length, greaterThanOrEqualTo(2),
        reason: 'the page after the current one must exist before the swipe, '
            'or every swipe starts from a poster and a cold decoder');
    expect(fakes[0].plays, greaterThanOrEqualTo(1),
        reason: 'the page on screen autoplays');
    expect(fakes[1].inits, 1, reason: 'the next page initialises its decoder early');
    expect(fakes[1].plays, 0,
        reason: 'a page that is not on screen must never play');
    await unmount(t);
  });

  testWidgets('swiping up moves playback and frees the page behind', (t) async {
    await mountFeed(t);
    await t.fling(find.byType(PageView), const Offset(0, -400), 1200);
    await settle(t);
    expect(fakes.length, greaterThanOrEqualTo(2));
    expect(fakes[1].plays, greaterThanOrEqualTo(1),
        reason: 'the page the swipe landed on plays');
    expect(fakes[0].pauses, greaterThanOrEqualTo(1),
        reason: 'the page that left the screen pauses');
    expect(fakes[0].disposes, 1,
        reason: 'and gives its decoder back: one playing plus one preloading '
            'is the budget, a third live decoder is dropped frames');
    await unmount(t);
  });

  testWidgets('leaving the tab pauses the clip', (t) async {
    final tab = await mountFeed(t);
    final playing = fakes.first;
    expect(playing.plays, greaterThanOrEqualTo(1));
    tab.value = 0;
    await t.pump(const Duration(milliseconds: 50));
    expect(playing.pauses, greaterThanOrEqualTo(1),
        reason: 'IndexedStack keeps every tab mounted, so the feed has to stop '
            'itself when its tab is not the visible one');
    await unmount(t);
  });
}
