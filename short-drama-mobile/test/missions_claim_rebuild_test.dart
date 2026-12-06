// 160: a claim on the Missions screen has to reach the screen.
//
// `_reload()` used to be `setState(() => _board = MissionService.instance
// .board(...))`. The arrow returns a Future, setState asserts on that, and in a
// debug build the throw swallowed the rebuild: the coins were paid, the toast
// said so, and the row still offered Claim - a paid claim that reads as a dead
// button. This test taps a live claim and requires the row to change.

import 'package:drama_now/presentation/missions/missions_screen.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/missions/watch_log.dart';
import 'package:drama_now/services/missions/watch_snapshot.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_test/flutter_test.dart';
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

  testWidgets('a live claim flips its row to claimed', (t) async {
    t.view.physicalSize = const Size(412, 900);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);

    await t.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider<UserProvider>(create: (_) => UserProvider())],
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          home: const MissionsScreen(),
        ),
      ),
    ));
    // The board is a Future: let it land.
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));

    // The board and the claim must agree on the period key, so the screen runs
    // on the real clock here: claim() takes no date.
    final live = find.byWidgetPredicate((w) =>
        w is ElevatedButton &&
        w.onPressed != null &&
        w.child is Text &&
        (w.child as Text).data == 'Claim');
    expect(find.text('Claim'), findsWidgets,
        reason: 'the board rendered no mission rows at all');
    expect(live, findsWidgets,
        reason: 'no mission is claimable, so this test would prove nothing');
    final claimedBefore = find.byIcon(Icons.check_circle).evaluate().length;

    await t.ensureVisible(live.first);
    await t.pump(const Duration(milliseconds: 100));
    // The claim runs real async work (prefs, then the coin ledger), so the tap
    // runs on the real clock; then the rebuilt board needs the real clock once
    // more to resolve before it can paint.
    await t.runAsync(() async {
      await t.tap(live.first);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await t.pump();
    await t.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));

    final claimedAfter = find.byIcon(Icons.check_circle).evaluate().length;

    // The row the claim belongs to must now read as claimed. Counts of the
    // buttons themselves are not asserted: which rows are laid out depends on
    // where the list is scrolled, so only the tick is a stable fact.
    expect(claimedAfter, claimedBefore + 1,
        reason: 'the claim was paid but the row never showed it as claimed');
  });
}
