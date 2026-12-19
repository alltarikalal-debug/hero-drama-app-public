import 'dart:math' as math;
import 'package:drama_now/services/media/weather_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const gap = Duration(minutes: 5);
  bool f({bool en = true, bool rem = true, bool blk = false, bool act = false, Duration since = const Duration(minutes: 6)}) =>
      WeatherService.canFire(enabled: en, remoteOn: rem, blocked: blk, eventActive: act, sinceLast: since, gap: gap);
  test('fires only when allowed', () {
    expect(f(), isTrue);
    expect(f(en: false), isFalse);
    expect(f(rem: false), isFalse);
    expect(f(blk: true), isFalse);
    expect(f(act: true), isFalse);
    expect(f(since: const Duration(minutes: 1)), isFalse);
  });
  test('gap shrinks with frequency', () {
    final r = math.Random(1);
    expect(WeatherService.gapFor(3, r) < WeatherService.gapFor(1, r), isTrue);
  });
  test('one phenomenon every 10 s, with a 3 s clear gap', () {
    // The owner's cadence: start to start is 10 s, and the last 3 s of each
    // cycle are clear, so a phenomenon runs for 7 s.
    expect(WeatherService.gapFor(2, math.Random(1)), WeatherService.cycle);
    expect(WeatherService.eventFor(WeatherService.cycle).inSeconds, 7);
    expect(WeatherService.cycle - WeatherService.eventFor(WeatherService.cycle),
        WeatherService.clearGap);
  });
  testWidgets('with 1 s ticks, phenomena start the period apart at every level',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    for (final freq in [1, 2, 3]) {
      final t0 = DateTime(2026, 1, 1, 12);
      var clock = t0;
      final w = WeatherService.forTest()
        ..worldId = (() => 'thunder')
        ..now = (() => clock)
        ..frequency = freq;
      w.resetCadenceForTest();
      final starts = <int>[];
      w.addListener(() {
        if (w.current != null) starts.add(clock.difference(t0).inSeconds);
      });
      // 60 one-second ticks, exactly as the periodic timer runs them; the pump
      // also lets each event's own end timer fire.
      for (var i = 0; i < 60; i++) {
        clock = clock.add(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        w.tickForTest();
      }
      // Stops the event's end timer and any thunder timers before the check.
      await w.setEnabled(false);
      w.dispose();
      await tester.pump(const Duration(seconds: 10));
      final period = WeatherService.gapFor(freq, math.Random(1)).inSeconds;
      expect(starts.length, greaterThanOrEqualTo(2),
          reason: 'level $freq fired ${starts.length} times in 60 s');
      for (var i = 1; i < starts.length; i++) {
        expect(starts[i] - starts[i - 1], period,
            reason: 'level $freq starts every $period s, got $starts');
      }
      // Every phenomenon is on screen the same 7 s, whatever the level.
      expect(WeatherService.onScreen, const Duration(seconds: 7));
    }
  });

  test('a running phenomenon lasts the cycle minus the gap', () {
    final w = WeatherService.forTest()..worldId = (() => 'thunder');
    addTearDown(w.dispose);
    expect(w.trigger(WxKind.storm), isTrue);
    expect(w.current!.duration.inSeconds, 7);
  });
  test('classic fires nothing at all', () {
    final w = WeatherService.forTest()..worldId = (() => 'classic');
    addTearDown(w.dispose);
    expect(w.trigger(WxKind.rain), isFalse);
    expect(w.current, isNull);
  });
  test('calm mode persists', () async {
    SharedPreferences.setMockInitialValues({});
    final w = WeatherService.instance;
    await w.setCalm(true);
    expect(w.calm, isTrue);
    expect((await SharedPreferences.getInstance()).getBool('wx_calm'), isTrue);
    await w.setCalm(false);
  });
}
