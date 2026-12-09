import 'package:drama_now/models/drama/sponsor_model.dart';
import 'package:drama_now/presentation/drama/widgets/sponsor_watermark.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:drama_now/services/app_config_service.dart';
import 'package:drama_now/services/episode_ads.dart';
import 'package:drama_now/services/notification_deep_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

void main() {
  test('interstitial frequency: every Nth change, min gap, one at a time', () {
    final t = DateTime(2026, 1, 1, 12);
    bool s(int n,
            {DateTime? last, bool showing = false, bool enabled = true}) =>
        EpisodeAds.shouldShow(
            changeCount: n,
            every: 3,
            now: t,
            lastShown: last,
            minGap: const Duration(seconds: 120),
            showing: showing,
            enabled: enabled);
    expect(s(1), isFalse);
    expect(s(2), isFalse);
    expect(s(3), isTrue);
    expect(s(6), isTrue);
    expect(s(3, last: t.subtract(const Duration(seconds: 30))), isFalse);
    expect(s(3, last: t.subtract(const Duration(seconds: 200))), isTrue);
    expect(s(3, showing: true), isFalse);
    expect(s(3, enabled: false), isFalse);
  });

  test('config defaults are safe when the server sends nothing', () {
    final c = AppConfigService.instance;
    expect(c.interstitialEveryEpisodes, 1,
        reason: 'shipped default is an ad on every episode (owner, 05:36)');
    expect(c.interstitialAndroidUnitId, '');
    expect(c.brandWatermarkEnabled, isTrue);
    expect(c.brandWatermarkOpacity, closeTo(0.35, 1e-9));
    expect(c.brandWatermarkSize, closeTo(0.12, 1e-9));
    expect(c.promoIntervalSeconds, 10);
  });

  test('notification deep link parsing', () {
    expect(NotificationDeepLink.parse('series:series-lib-5'),
        ('series', 'series-lib-5'));
    expect(NotificationDeepLink.parse('url:https://example.com/x'),
        ('url', 'https://example.com/x'));
    expect(NotificationDeepLink.parse('url:javascript:alert(1)'), isNull);
    expect(NotificationDeepLink.parse(''), isNull);
    expect(NotificationDeepLink.parse('series:'), isNull);
  });

  testWidgets('sponsor watermark shows at the set second for exactly 3 seconds',
      (tester) async {
    final pos = ValueNotifier<Duration>(Duration.zero);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sponsorsProvider.overrideWith((ref, key) async => [
              const SponsorModel(
                  id: 'w1',
                  name: 'Acme',
                  area: 'overlay',
                  atSeconds: 5,
                  position: 'top-right'),
            ]),
      ],
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          home: Scaffold(
            body: Stack(children: [
              Positioned.fill(
                child: SponsorWatermark(
                    providerKey: 'o:s:1',
                    listenable: pos,
                    positionOf: () => pos.value),
              ),
            ]),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('watermark-w1')), findsNothing);
    pos.value = const Duration(seconds: 2);
    await tester.pump();
    expect(find.byKey(const ValueKey('watermark-w1')), findsNothing);
    pos.value = const Duration(seconds: 5);
    await tester.pump();
    expect(find.byKey(const ValueKey('watermark-w1')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2900));
    expect(find.byKey(const ValueKey('watermark-w1')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('watermark-w1')), findsNothing);
    // never again in the same episode
    pos.value = const Duration(seconds: 6);
    await tester.pump();
    expect(find.byKey(const ValueKey('watermark-w1')), findsNothing);
  });
}
