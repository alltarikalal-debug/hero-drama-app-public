// Item 84: one flag decides whether the app offers an upgrade at all.
//
// The gate is only half a gate if it is checked one way, so every surface is
// asserted both ways in the same file: with nothing to sell, the control must
// not exist (absent, not greyed); with an offering, it must come back. The
// route is included because a link, a notification or a stale back stack can
// reach /pricing without touching any of the five controls.

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/app_settings/widgets/settings_promo_banner.dart';
import 'package:drama_now/presentation/drama/profile_content.dart';
import 'package:drama_now/presentation/pricing/pricing_page.dart';
import 'package:drama_now/presentation/pricing/pricing_route_guard.dart';
import 'package:drama_now/presentation/trial/trial_screen.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_expression.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/paywall_preload_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/free_upgrade_banner.dart';
import 'package:drama_now/widgets/app_header.dart';
import 'package:drama_now/widgets/header_glass_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

final _l10n = lookupAppLocalizations(const Locale('en'));

void _offering(bool value) {
  PaywallPreloadService.instance.debugHasOfferingOverride = value;
}

Future<CharacterService> _svc() async {
  final s = CharacterService();
  await s.ready;
  await s.choose(CharacterService.classicId);
  return s;
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    CharacterExpression.instance.resetForTest();
  });

  tearDown(() => PaywallPreloadService.instance.debugHasOfferingOverride = null);

  group('settings strip', () {
    Future<void> pump(WidgetTester t) async {
      t.view.physicalSize = const Size(360, 780) * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(MultiProvider(
        providers: [ChangeNotifierProvider<UserProvider>(create: (_) => UserProvider())],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: Sizer(builder: (_, __, ___) => const Scaffold(body: SettingsPromoBanner(isDark: true))),
        ),
      ));
      await _settle(t);
    }

    testWidgets('nothing to sell: no upgrade strip', (t) async {
      _offering(false);
      await pump(t);
      expect(find.byType(FreeUpgradeBanner), findsNothing);
    });

    testWidgets('offering present: the strip returns', (t) async {
      _offering(true);
      await pump(t);
      expect(find.byType(FreeUpgradeBanner), findsOneWidget);
    });
  });

  group('profile tab', () {
    Future<void> pump(WidgetTester t) async {
      t.view.physicalSize = const Size(360, 825);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final svc = await _svc();
      await t.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<CharacterService>.value(value: svc),
          ChangeNotifierProvider<UserProvider>(create: (_) => UserProvider()),
        ],
        child: ProviderScope(
          child: Sizer(
            builder: (_, __, ___) => MaterialApp(
              theme: AppTheme.darkTheme,
              home: const Scaffold(body: ProfileContent()),
            ),
          ),
        ),
      ));
      await _settle(t);
    }

    testWidgets('nothing to sell: no Go VIP card, no Subscription row', (t) async {
      _offering(false);
      await pump(t);
      expect(find.text(_l10n.goVip), findsNothing);
      expect(find.text(_l10n.profileSubscription), findsNothing);
    });

    testWidgets('offering present: the Go VIP card and the row return', (t) async {
      _offering(true);
      await pump(t);
      expect(find.text(_l10n.goVip), findsOneWidget);
      expect(find.text(_l10n.profileSubscription), findsOneWidget);
    });
  });

  group('trial screen', () {
    Future<void> pump(WidgetTester t) async {
      t.view.physicalSize = const Size(360, 780) * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      final svc = await _svc();
      await t.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<CharacterService>.value(value: svc),
          ChangeNotifierProvider<AccessoryService>(create: (_) => AccessoryService()),
        ],
        child: MaterialApp(home: TrialScreen(now: DateTime(2026, 12, 1, 2))),
      ));
      await _settle(t);
    }

    testWidgets('nothing to sell: no see-plans control', (t) async {
      _offering(false);
      await pump(t);
      expect(find.byKey(const ValueKey('trial-see-plans')), findsNothing);
    });

    testWidgets('offering present: see-plans returns', (t) async {
      _offering(true);
      await pump(t);
      expect(find.byKey(const ValueKey('trial-see-plans')), findsOneWidget);
    });
  });

  group('/pricing route', () {
    // Arriving with a screen already underneath: give the viewer back that
    // screen, so the back button still means "go back", not "go home".
    Widget withStack() => MaterialApp(
          theme: AppTheme.darkTheme,
          initialRoute: '/pricing',
          routes: {
            '/': (_) => const Scaffold(body: Text('ROOT')),
            '/home': (_) => const Scaffold(body: Text('HOME')),
            '/pricing': (_) => const PricingRouteGuard(),
          },
        );

    // Arriving cold, with nothing underneath: home is the only honest target.
    Widget coldOpen() => MaterialApp(
          theme: AppTheme.darkTheme,
          routes: {
            '/home': (_) => const Scaffold(body: Text('HOME')),
          },
          home: const PricingRouteGuard(),
        );

    testWidgets('nothing to sell: /pricing pops back to the screen underneath', (t) async {
      _offering(false);
      await t.pumpWidget(withStack());
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(find.byType(PricingPage), findsNothing);
      expect(find.text('ROOT'), findsOneWidget);
    });

    testWidgets('nothing to sell: a cold /pricing lands on home', (t) async {
      _offering(false);
      await t.pumpWidget(coldOpen());
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(find.byType(PricingPage), findsNothing);
      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('offering present: /pricing shows the paywall', (t) async {
      _offering(true);
      await t.pumpWidget(withStack());
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(find.byType(PricingPage), findsOneWidget);
      expect(find.text('ROOT'), findsNothing);
    });
  });

  group('header PRO chip', () {
    // The first control in the header on every tab. It used to draw for every
    // non-subscriber whether or not anything was for sale, and tapping it
    // opened a paywall with no plan and no price.
    Future<void> pump(WidgetTester t) async {
      t.view.physicalSize = const Size(360, 780) * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<UserProvider>(create: (_) => UserProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: Sizer(builder: (_, __, ___) => const Scaffold(body: AppHeader())),
        ),
      ));
      await _settle(t);
    }

    testWidgets('nothing to sell: no PRO chip in the header', (t) async {
      _offering(false);
      await pump(t);
      expect(find.byType(HeaderGlassProChip), findsNothing,
          reason: 'a PRO chip that opens an empty paywall is still drawn');
    });

    testWidgets('offering present: the PRO chip returns', (t) async {
      _offering(true);
      await pump(t);
      expect(find.byType(HeaderGlassProChip), findsOneWidget);
    });
  });
}
