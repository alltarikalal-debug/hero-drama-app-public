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
    // The ceiling is zero since Dec 10 2026: the close control is live from the
    // first frame, so a creative cannot hold the screen by asking for it. It was
    // five before that, and ten before that.
    final a = ImageAd.fromJson({'id': 'x', 'imageUrl': 'asset:a.jpg', 'skipSeconds': 500, 'everyN': 0});
    expect(a.skipSeconds, 0);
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

  testWidgets('3 seconds asked for: still closes at once, panel keeps its size',
      (t) async {
    // The creative asks for three seconds and does not get them. The panel size
    // is asserted here because it is the one thing that must not move when the
    // hold goes: the ad still covers 72% of the screen height.
    await _open(t, 3);
    expect(find.byKey(const Key('image_ad_close')), findsOneWidget);
    expect(find.byKey(const Key('image_ad_countdown')), findsNothing);
    final box = t.getSize(find.byKey(const Key('image_ad_body')));
    final screen = t.view.physicalSize / t.view.devicePixelRatio;
    expect(box.height / screen.height, closeTo(0.72, 0.02));
    await t.tap(find.byKey(const Key('image_ad_close')));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('image_ad_body')), findsNothing);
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

  test('the repeat ad keeps its own cadence, not the session rule', () {
    // His number: the picture ad comes back every 40 s while Home is open.
    // Before Dec 10 2026 the repeat path asked mayShowNow first, so the second
    // ad of a session never came: one per session and ten minutes apart ate the
    // 40-second interval entirely, and the dashboard setting did nothing.
    final s = ImageAdService.instance;
    s.debugResetFrequency();
    s.debugCountShown();
    expect(s.mayShowNow, isFalse, reason: 'the app-open ad already showed');
    final closed = DateTime(2026, 1, 1, 12, 0, 0);
    expect(
        ImageAdService.repeatAllowed(
            repeatSeconds: 40,
            lastClosed: closed,
            now: closed.add(const Duration(seconds: 39)),
            shownToday: 1,
            maxPerDay: 3),
        isFalse,
        reason: 'thirty-nine seconds is not forty');
    expect(
        ImageAdService.repeatAllowed(
            repeatSeconds: 40,
            lastClosed: closed,
            now: closed.add(const Duration(seconds: 40)),
            shownToday: 1,
            maxPerDay: 3),
        isTrue,
        reason: 'the 40-second cadence has to survive the session rule');
    expect(
        ImageAdService.repeatAllowed(
            repeatSeconds: 40,
            lastClosed: closed,
            now: closed.add(const Duration(seconds: 400)),
            shownToday: 3,
            maxPerDay: 3),
        isFalse,
        reason: 'the per-day count still caps it');
    s.debugResetFrequency();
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
