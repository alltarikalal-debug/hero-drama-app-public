import 'dart:math' as math;
import 'package:drama_now/services/weather_service.dart';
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
