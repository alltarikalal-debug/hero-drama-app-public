import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/services/image_ads.dart';
import 'package:drama_now/widgets/image_ad_overlay.dart';

Future<void> _open(WidgetTester t, int secs) async {
  await t.pumpWidget(MaterialApp(
      home: Builder(
          builder: (c) => Scaffold(
              body: Center(
                  child: TextButton(
                      onPressed: () => ImageAdOverlay.show(
                          c, ImageAd(id: 'a', imageUrl: 'asset:assets/posters/p0001.jpg', skipSeconds: secs)),
                      child: const Text('go')))))));
  await t.tap(find.text('go'));
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  repeatTests();
  test('frequency rule: every Nth, daily cap, never overlapping', () {
    expect(ImageAdService.shouldShow(triggerCount: 3, everyN: 3, shownToday: 0, maxPerDay: 3), isTrue);
    expect(ImageAdService.shouldShow(triggerCount: 2, everyN: 3, shownToday: 0, maxPerDay: 3), isFalse);
    expect(ImageAdService.shouldShow(triggerCount: 3, everyN: 3, shownToday: 3, maxPerDay: 3), isFalse);
    expect(ImageAdService.shouldShow(triggerCount: 1, everyN: 1, shownToday: 0, maxPerDay: 3, showing: true), isFalse);
  });

  test('json clamps seconds and resolves values', () {
    // The ceiling is five seconds: a creative cannot hold the screen longer by
    // asking for it, and on one-to-two-minute episodes a longer hold is the
    // fastest way to lose the viewer. It used to be ten.
    final a = ImageAd.fromJson({'id': 'x', 'imageUrl': 'asset:a.jpg', 'skipSeconds': 500, 'everyN': 0});
    expect(a.skipSeconds, 5);
    expect(a.everyN, 1);
    expect(ImageAd.fromJson({'id': 'x', 'imageUrl': 'asset:a.jpg', 'skipSeconds': 0}).skipSeconds, 0);
  });

  testWidgets('0 seconds: close button is visible at once and closes', (t) async {
    await _open(t, 0);
    expect(find.byKey(const Key('image_ad_close')), findsOneWidget);
    expect(find.byKey(const Key('image_ad_countdown')), findsNothing);
    await t.tap(find.byKey(const Key('image_ad_close')));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('image_ad_body')), findsNothing);
  });

  testWidgets('3 seconds: countdown, then close appears', (t) async {
    await _open(t, 3);
    expect(find.text('Skip in 3 s'), findsOneWidget);
    expect(find.byKey(const Key('image_ad_close')), findsNothing);
    await t.pump(const Duration(seconds: 2));
    expect(find.text('Skip in 1 s'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('image_ad_close')), findsOneWidget);
    final box = t.getSize(find.byKey(const Key('image_ad_body')));
    final screen = t.view.physicalSize / t.view.devicePixelRatio;
    expect(box.height / screen.height, closeTo(0.72, 0.02));
    await t.tap(find.byKey(const Key('image_ad_close')));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(seconds: 3));
  });
}

void repeatTests() {
  test('repeat is due only after the interval since last close', () {
    final now = DateTime(2026, 1, 1, 12, 0, 30);
    expect(ImageAdService.repeatDue(repeatSeconds: 0, lastClosed: null, now: now), false);
    expect(ImageAdService.repeatDue(repeatSeconds: 15, lastClosed: null, now: now), true);
    expect(ImageAdService.repeatDue(repeatSeconds: 15, lastClosed: DateTime(2026, 1, 1, 12, 0, 20), now: now), false);
    expect(ImageAdService.repeatDue(repeatSeconds: 15, lastClosed: DateTime(2026, 1, 1, 12, 0, 10), now: now), true);
  });

  test('frequency gate: one image ad per session, ten minutes apart', () {
    final s = ImageAdService.instance;
    s.debugResetFrequency();
    expect(s.mayShowNow, isTrue);
    s.debugCountShown();
    expect(s.mayShowNow, isFalse, reason: 'one per session');
    expect(ImageAdService.maxPerSession, 1);
    expect(ImageAdService.minGap, const Duration(minutes: 10));
    s.debugResetFrequency();
  });

  test('frequency gate reads the dashboard values and falls back to defaults',
      () {
    HeroConfig.apply({
      'ads': {'imageMaxPerSession': 2, 'imageMinGapMinutes': 3}
    });
    expect(HeroConfig.imageAdMaxPerSession, 2);
    // Below the documented 10 minutes the code's own rule wins.
    expect(HeroConfig.imageAdMinGapMinutes, 10);
    // A dashboard typo must land on the default, never on a clamped number.
    HeroConfig.apply({
      'ads': {'imageMaxPerSession': 99, 'imageMinGapMinutes': 0}
    });
    expect(HeroConfig.imageAdMaxPerSession, ImageAdService.maxPerSession);
    expect(HeroConfig.imageAdMinGapMinutes, ImageAdService.minGap.inMinutes);
    HeroConfig.apply(null);
    expect(HeroConfig.imageAdMaxPerSession, 1);
    expect(HeroConfig.imageAdMinGapMinutes, 10);
  });

  testWidgets('taps outside the ad panel are absorbed and never reach the app', (t) async {
    var taps = 0;
    await t.pumpWidget(MaterialApp(
        home: Builder(
            builder: (c) => Scaffold(
                body: Stack(children: [
                  Align(
                      alignment: Alignment.bottomCenter,
                      child: TextButton(
                          key: const Key('nav_probe'),
                          onPressed: () => taps++,
                          child: const Text('nav'))),
                  Align(
                      alignment: Alignment.topLeft,
                      child: TextButton(
                          onPressed: () => ImageAdOverlay.show(
                              c,
                              ImageAd(
                                  id: 'a',
                                  imageUrl: 'asset:assets/posters/p0001.jpg',
                                  skipSeconds: 0)),
                          child: const Text('go'))),
                ])))));
    await t.tap(find.text('go'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('image_ad_close')), findsOneWidget);
    await t.tap(find.byKey(const Key('nav_probe')), warnIfMissed: false);
    expect(taps, 0, reason: 'nothing reaches the app under an ad');
  });

  testWidgets('an ad closes itself and carries a labelled Close', (t) async {
    await _open(t, 0);
    expect(find.text('Close'), findsOneWidget);
    await t.pump(const Duration(seconds: 9));
    expect(find.byKey(const Key('image_ad_close')), findsNothing);
    expect(find.byKey(const Key('image_ad_body')), findsNothing);
  });
}
