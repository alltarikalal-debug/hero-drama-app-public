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
  test('calm mode persists', () async {
    SharedPreferences.setMockInitialValues({});
    final w = WeatherService.instance;
    await w.setCalm(true);
    expect(w.calm, isTrue);
    expect((await SharedPreferences.getInstance()).getBool('wx_calm'), isTrue);
    await w.setCalm(false);
  });
}
