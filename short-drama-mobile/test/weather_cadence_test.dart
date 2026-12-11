// INST-10 Wave 1, batch 3: Weather.
//
// The sky is a scheduler, not decoration: a phenomenon may only start when the
// toggle, the remote switch, the screen and the gap all allow it, and each
// world only ever gets the phenomena that belong to it. These tests pin that
// rule set so a weather change can never start over a paywall or back to back.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/services/media/weather_service.dart';

void main() {
  test('every world gets at least one phenomenon and no unknown world does',
      () {
    expect(WeatherService.byWorld, isNotEmpty);
    for (final entry in WeatherService.byWorld.entries) {
      expect(entry.value, isNotEmpty, reason: '${entry.key} has no weather');
    }
    expect(WeatherService.byWorld.containsKey('no-such-world'), isFalse);
  });

  test('every phenomenon has a label and a sound', () {
    for (final kind in WxKind.values) {
      expect(WeatherService.label[kind], isNotNull, reason: '$kind has no label');
      expect(WeatherService.sound[kind], isNotNull, reason: '$kind has no sound');
    }
    expect(WeatherService.sound[WxKind.sparks], 'wx_fire');
    expect(WeatherService.label[WxKind.storm], 'Thunderstorm');
  });

  group('may an event start now', () {
    bool canFire({
      bool enabled = true,
      bool remoteOn = true,
      bool blocked = false,
      bool eventActive = false,
      Duration sinceLast = const Duration(seconds: 10),
      Duration gap = const Duration(seconds: 10),
    }) =>
        WeatherService.canFire(
          enabled: enabled,
          remoteOn: remoteOn,
          blocked: blocked,
          eventActive: eventActive,
          sinceLast: sinceLast,
          gap: gap,
        );

    test('fires when every condition is met', () {
      expect(canFire(), isTrue);
    });

    test('any single refusal stops it', () {
      expect(canFire(enabled: false), isFalse);
      expect(canFire(remoteOn: false), isFalse);
      expect(canFire(blocked: true), isFalse);
      expect(canFire(eventActive: true), isFalse);
    });

    test('the gap is respected to the second', () {
      expect(canFire(sinceLast: const Duration(seconds: 9)), isFalse);
      expect(canFire(sinceLast: const Duration(seconds: 10)), isTrue);
    });
  });

  group('cadence', () {
    test('the frequency levels scale the gap, never the on-screen time', () {
      expect(WeatherService.gapFor(1, _random()), const Duration(seconds: 25));
      expect(WeatherService.gapFor(2, _random()), WeatherService.cycle);
      expect(WeatherService.gapFor(3, _random()), const Duration(seconds: 7));
      expect(WeatherService.gapFor(0, _random()), WeatherService.cycle);
      expect(WeatherService.gapFor(99, _random()), WeatherService.cycle);
    });

    test('one phenomenon is on screen for the cycle minus the clear gap', () {
      expect(WeatherService.onScreen, const Duration(seconds: 7));
      expect(WeatherService.onScreen, lessThan(WeatherService.cycle));
    });

    test('a period shorter than the clear gap still leaves the gap on screen',
        () {
      expect(WeatherService.eventFor(const Duration(seconds: 4)),
          WeatherService.clearGap);
      expect(WeatherService.eventFor(const Duration(seconds: 5)),
          WeatherService.clearGap);
      expect(WeatherService.eventFor(WeatherService.cycle),
          const Duration(seconds: 7));
    });

    test('the scheduler ticks once a second', () {
      expect(WeatherService.tick, const Duration(seconds: 1));
    });
  });
}

// gapFor takes a Random for a reason it does not currently use; a plain one
// keeps the test honest about the signature.
Random _random() => Random(0);
