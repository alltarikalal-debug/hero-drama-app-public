import 'package:drama_now/models/drama/sponsor_model.dart';
import 'package:drama_now/presentation/drama/widgets/sponsor_strip.dart';
import 'package:drama_now/presentation/drama/widgets/promo_banner.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class _FakeLauncher extends UrlLauncherPlatform
    with MockPlatformInterfaceMixin {
  final launched = <String>[];
  LaunchOptions? options;
  @override
  LinkDelegate? get linkDelegate => null;
  @override
  Future<bool> canLaunch(String url) async => true;
  @override
  Future<bool> launchUrl(String url, LaunchOptions o) async {
    launched.add(url);
    options = o;
    return true;
  }
}

void main() {
  test('SponsorModel parses and normalises the link', () {
    final s = SponsorModel.fromJson({
      'id': 'a',
      'name': 'Acme',
      'linkUrl': 'acme.com/shop',
      'area': 'both'
    });
    expect(s.launchUri.toString(), 'https://acme.com/shop');
    expect(
        SponsorModel.fromJson(
                {'id': 'b', 'name': 'x', 'linkUrl': 'javascript:alert(1)'})
            .launchUri,
        isNull);
    expect(SponsorModel.fromJson({'id': 'c', 'name': 'x'}).launchUri, isNull);
  });

  testWidgets('tapping a sponsor logo opens its dashboard link externally',
      (tester) async {
    final fake = _FakeLauncher();
    UrlLauncherPlatform.instance = fake;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sponsorsProvider.overrideWith((ref, key) async => [
              // A logo is required to render since the invented-brand gate:
              // a tile with no logo is a wordmark standing in for a brand, so
              // this sponsor arrives the way a real one does.
              const SponsorModel(
                  id: 's1',
                  name: 'Acme',
                  logoUrl: 'https://cdn.example.com/acme.png',
                  linkUrl: 'https://example.com/promo'),
            ]),
      ],
      child: Sizer(
          builder: (_, __, ___) =>
              const MaterialApp(home: Scaffold(body: SponsorStrip()))),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Sponsored by'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('sponsor-s1')));
    await tester.pump();
    expect(fake.launched, ['https://example.com/promo']);
    expect(fake.options!.mode, PreferredLaunchMode.externalApplication);
  });

  testWidgets('no sponsors renders nothing', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sponsorsProvider.overrideWith((ref, key) async => <SponsorModel>[])
      ],
      child: Sizer(
          builder: (_, __, ___) =>
              const MaterialApp(home: Scaffold(body: SponsorStrip()))),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Sponsored by'), findsNothing);
  });

  testWidgets('promo banner appears on the interval, opens link, can be closed',
      (tester) async {
    final fake = _FakeLauncher();
    UrlLauncherPlatform.instance = fake;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sponsorsProvider
            .overrideWith((ref, key) async => key.startsWith('promo:')
                ? [
                    const SponsorModel(
                        id: 'p1',
                        name: 'Watch Now',
                        body: 'New series',
                        linkUrl: 'https://example.com/s')
                  ]
                : <SponsorModel>[]),
      ],
      child: Sizer(
          builder: (_, __, ___) => const MaterialApp(
                  home: Scaffold(
                      body: Column(children: [
                Spacer(),
                PromoBanner(intervalOverride: Duration(seconds: 10))
              ])))),
    ));
    await tester.pump();
    expect(find.text('Watch Now'), findsNothing);
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Watch Now'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('promo-p1')));
    await tester.pump();
    expect(fake.launched, ['https://example.com/s']);
    await tester.tap(find.byKey(const ValueKey('promo-close')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Watch Now'), findsNothing);
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Watch Now'), findsOneWidget); // comes back next interval
    await tester.pump(const Duration(seconds: 8));
  });
}
