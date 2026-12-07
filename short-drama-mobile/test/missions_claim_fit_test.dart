// Defects 161 and 162 on the Missions screen.
//
// 161: the Claim button was a fixed SizedBox(height: 3.4.h) around a 9.sp
// label, so at 200% text the label was clipped top and bottom.
// 162: the header was one line ending "· today resets in 46m", so at 320 the
// reset label wrapped alone and at 412 the separator dangled.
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

Future<void> _pump(WidgetTester t, Size size, {double scale = 1.0}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<UserProvider>(create: (_) => UserProvider())
    ],
    child: Sizer(
      builder: (_, __, ___) => MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const MissionsScreen(),
      ),
    ),
  ));
  await t.pump(const Duration(milliseconds: 120));
  await t.pump(const Duration(milliseconds: 120));
  t.takeException();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MockApi.instance.ensureLoaded();
    WatchLog.instance.useSource(const _BusyDay());
  });

  testWidgets('the Claim label fits its button at 200% text', (t) async {
    await _pump(t, const Size(320, 568), scale: 2.0);
    // Since the bar titles take the real text scale, the bar is 128 tall at
    // 200% instead of 56, and on 320x568 the mission header then fills the
    // viewport: the rows below it are outside the list's build window until
    // they are scrolled to. Scroll, then measure - the surface is still the
    // one the app ships, and the assertion about the label is unchanged.
    for (var i = 0; i < 6 && find.text('Claim').evaluate().isEmpty; i++) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -200));
      await t.pump();
    }
    final labels = find.text('Claim');
    expect(labels, findsWidgets, reason: 'no claim buttons rendered');
    final button = find.ancestor(
        of: labels.first, matching: find.byType(ElevatedButton));
    expect(button, findsWidgets);
    final b = t.getRect(button.first);
    final label = t.getRect(labels.first);
    final scaler = MediaQuery.textScalerOf(t.element(labels.first));
    final style = t.widget<Text>(labels.first).style!;
    final painter = TextPainter(
      text: TextSpan(text: 'Claim', style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    // The drawn label box is what the button gave it; the natural height is
    // what it needs. A fixed-height button reports a box shorter than the text.
    expect(label.height, greaterThanOrEqualTo(painter.height - 0.5),
        reason: 'the label box is ${label.height} but the text needs '
            '${painter.height}, so it is clipped');
    expect(b.height, greaterThanOrEqualTo(painter.height),
        reason: 'the button is shorter than its own label');
  });

  testWidgets('the header keeps its reset clause on one line', (t) async {
    await _pump(t, const Size(320, 640));
    final texts = t
        .widgetList<Text>(find.byType(Text))
        .map((w) => w.data ?? '')
        .toList();
    final dangling = texts.where((s) => s.trimRight().endsWith('\u00b7')).toList();
    expect(dangling, isEmpty,
        reason: 'a separator is left at the end of a line: $dangling');
    final reset = texts.where((s) => s.contains('resets in') || s.contains('重置'));
    expect(reset, isNotEmpty, reason: 'the reset clause is not on screen at all');
    for (final line in reset) {
      expect(line.contains('\u00b7'), isFalse,
          reason: 'the reset clause carries the separator: $line');
    }
  });
}
