import 'package:drama_now/presentation/match3/match3_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The shell keeps every tab mounted in an IndexedStack, which does not stop a
/// Ticker in a hidden child. Match-3 therefore has to mute its own ticker when
/// its tab is not the visible one, the way Snake does; otherwise the board
/// schedules frames at the display rate on every other tab for the whole
/// session.
void main() {
  SharedPreferences.setMockInitialValues({});

  Future<void> pump(WidgetTester t, {required bool active}) async {
    t.view.physicalSize = const Size(360, 825); // Redmi 10C logical size
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        home: Scaffold(body: Match3Screen(isTabActive: active))));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
  }

  testWidgets('a visible Match-3 tab keeps animating', (t) async {
    await pump(t, active: true);
    expect(t.takeException(), isNull);
    expect(t.binding.hasScheduledFrame, isTrue);
  });

  testWidgets('a hidden Match-3 tab stops scheduling frames', (t) async {
    await pump(t, active: false);
    expect(t.takeException(), isNull);
    expect(t.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a backgrounded app stops the ticker; resume restarts it',
      (t) async {
    await pump(t, active: true);
    expect(t.binding.hasScheduledFrame, isTrue);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump(const Duration(milliseconds: 100));
    expect(t.takeException(), isNull);
    expect(t.binding.hasScheduledFrame, isFalse,
        reason: 'the ticker must mute when the app is backgrounded');
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump(const Duration(milliseconds: 100));
    expect(t.takeException(), isNull);
    expect(t.binding.hasScheduledFrame, isTrue);
  });
}
