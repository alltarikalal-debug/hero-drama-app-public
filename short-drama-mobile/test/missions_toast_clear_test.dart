// The claim receipt and the next-up card.
//
// A claim showed the app's toast, which used to be anchored by its bottom edge a
// fixed 160 from the top of the screen. The next-up card is the first thing
// under the app bar, so the receipt landed on top of the line that says what
// unlocks the next claim: the coins were paid, the card changed, and the
// message covering it was the receipt. The toast is placed at the bottom now,
// once, for every call site, so it is clear of the card at every text scale and
// in every language.

import 'package:drama_now/presentation/missions/missions_screen.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/missions/watch_log.dart';
import 'package:drama_now/services/missions/watch_snapshot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

/// A day that finishes every daily mission, so at least one Claim is live.
class _BusyDay implements WatchProgressSource {
  const _BusyDay();

  static const _snapshot = WatchSnapshot(
    seconds: 60 * 60 * 4,
    episodeIds: ['a-ep1', 'a-ep2', 'a-ep3', 'b-ep1', 'b-ep2', 'b-ep3'],
    seriesIds: ['a', 'b', 'c'],
    worldIds: ['classic', 'wuxia'],
    peakEpisodes: 2,
    finishedSeriesIds: ['a'],
    activeDayKeys: ['2026-12-06'],
  );

  @override
  Future<WatchSnapshot> forDay(DateTime day) async => _snapshot;

  @override
  Future<WatchSnapshot> forWeek(DateTime day) async => _snapshot;

  @override
  Future<WatchSnapshot> lifetime() async => _snapshot;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MockApi.instance.ensureLoaded();
    WatchLog.instance.useSource(const _BusyDay());
  });

  testWidgets('a claim shows its receipt clear of the next-up card',
      (t) async {
    const size = Size(412, 900);
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    await t.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<UserProvider>(create: (_) => UserProvider())
      ],
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          home: const MissionsScreen(),
        ),
      ),
    ));
    // The board is a Future: let it land.
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));

    final live = find.byWidgetPredicate((w) =>
        w is ElevatedButton &&
        w.onPressed != null &&
        w.child is Text &&
        (w.child as Text).data == 'Claim');
    expect(live, findsWidgets,
        reason: 'no mission is claimable, so this test would prove nothing');

    // The next-up card is the first child of the list, so it is on screen
    // before any scroll. That is the state the receipt has to survive.
    final nextLine = find.textContaining('Next:');
    expect(nextLine, findsOneWidget,
        reason: 'the next-up card is not on screen to collide with');
    final card = t.getRect(
        find.ancestor(of: nextLine, matching: find.byType(Container)).first);
    expect(card.bottom, lessThan(size.height),
        reason: 'the card is off screen, so this frame proves nothing: $card');

    // Claim the first row without scrolling: at this size its button is above
    // the fold, so the card is still where the player sees it.
    await t.runAsync(() async {
      await t.tap(live.first);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));

    final toast = find.byType(SnackBar);
    expect(toast, findsOneWidget, reason: 'the claim showed no receipt at all');
    final box = t.getRect(toast);
    // ignore: avoid_print
    print('TOAST CLAIM: receipt $box, next-up card $card');
    expect(box.height, greaterThan(20),
        reason: 'the receipt has no box worth measuring: $box');
    expect(box.overlaps(card), isFalse,
        reason: 'the claim receipt ($box) covers the next-up card ($card)');
    expect(box.top, greaterThanOrEqualTo(0),
        reason: 'the receipt is off the top of the screen: $box');
    expect(box.bottom, lessThanOrEqualTo(size.height),
        reason: 'the receipt is off the bottom of the screen: $box');
  });
}
