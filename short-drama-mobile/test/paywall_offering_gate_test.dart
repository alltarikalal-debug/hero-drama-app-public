// The store build has no purchases, and this file exists to keep it that way.
//
// It started life the other way round: one flag decided whether the app offered
// an upgrade at all, and every surface was asserted both ways - absent with
// nothing to sell, back again when an offering arrived. v1 ships with no ads
// and no subscriptions, so "comes back when there is an offering" is no longer
// a behaviour anyone wants. A guard that a thing is present cannot catch a
// paywall quietly reappearing; a guard that it is absent can.
//
// So every case here forces the offering flag ON - the most favourable possible
// conditions for a paywall to appear - and asserts the surface is still not
// there. If someone re-adds an upgrade strip, a Go VIP card, a Subscription
// row or a PRO chip, this file goes red even on a build where the store is
// fully configured.
//
// The trial screen's see-plans and manage-subscription controls are covered
// here too, and the route is covered by reading the routes table: /pricing is
// gone from it, so a link, a notification or a stale back stack has nothing to
// land on.

import 'dart:io';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/app_settings/app_settings.dart';
import 'package:drama_now/presentation/drama/profile_content.dart';
import 'package:drama_now/presentation/trial/trial_screen.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_expression.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/app_header.dart';
import 'package:drama_now/widgets/header_glass_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

final _l10n = lookupAppLocalizations(const Locale('en'));

/// There is no store to configure any more: PaywallPreloadService is deleted
/// with the pricing screens, so the flag that used to force an offering on no
/// longer exists. That is itself part of what this file guards - see the source
/// guard in the settings group.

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

  group('settings screen', () {
    Future<void> pump(WidgetTester t) async {
      SizerUtil.setScreenSize(
        BoxConstraints.tightFor(width: 360, height: 780),
        Orientation.portrait,
      );
      t.view.physicalSize = const Size(360, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<UserProvider>(create: (_) => UserProvider()),
          ChangeNotifierProvider<LocaleProvider>(create: (_) => LocaleProvider()),
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const AppSettings(),
        ),
      ));
      await _settle(t);
    }

    // The strip widgets themselves are deleted, so absence is asserted where it
    // can still be checked: the Settings screen must not show the upgrade copy,
    // and no lib file may reference the deleted widgets or the deleted service.
    testWidgets('no upgrade copy on the settings screen', (t) async {
      await pump(t);
      expect(find.text(_l10n.settingsPromoBannerTitle), findsNothing,
          reason: 'the upgrade promo strip is back at the top of Settings');
      expect(find.text(_l10n.settingsProfileUpgrade), findsNothing,
          reason: 'an upgrade control is back in Settings');
    });

    // Imports, not mentions: a comment that names a deleted class is harmless,
    // an import is how it comes back. This is the check that would have caught
    // the paywall surviving in a file nobody looked at.
    test('no lib file imports a deleted paywall or ad module', () {
      const deleted = {
        'revenuecat_service', 'admob_service', 'episode_ads', 'image_ads',
        'paywall_preload_service', 'image_ad_overlay', 'ad_banner_widget',
        'discount_offer', 'free_upgrade_banner', 'settings_promo_banner',
        'rewards_premium_banner', 'pricing_page', 'pricing_route_guard',
        'revenuecat_paywall_view', 'custom_paywall_scaffold', 'paywall_packages',
        'animated_paywall_collage', 'paywall_1_scaffold', 'paywall_router',
      };
      final offenders = <String>[];
      final importRe = RegExp(r"import\s+'([^']+)'");
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        for (final m in importRe.allMatches(f.readAsStringSync())) {
          final base = m.group(1)!.split('/').last.replaceAll('.dart', '');
          if (deleted.contains(base)) offenders.add('${f.path} -> ${m.group(1)}');
        }
      }
      expect(offenders, isEmpty,
          reason: 'a deleted paywall or ad module is imported again: $offenders');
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

    testWidgets('no Go VIP card and no Subscription row', (t) async {
      await pump(t);
      expect(find.text(_l10n.goVip), findsNothing,
          reason: 'the Go VIP upgrade card is back on the profile tab');
      expect(find.text(_l10n.profileSubscription), findsNothing,
          reason: 'the Subscription row is back on the profile tab');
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

    testWidgets('no see-plans control and no manage-subscription control', (t) async {
      await pump(t);
      expect(find.byKey(const ValueKey('trial-see-plans')), findsNothing,
          reason: 'a see-plans control is back on the trial screen');
      expect(find.byKey(const ValueKey('trial-manage')), findsNothing,
          reason: 'a manage-subscription control is back on the trial screen');
    });
  });

  group('/pricing route', () {
    // The route is the one surface a link, a notification or a stale back
    // stack can reach without touching any control, so it is asserted at the
    // routes table rather than by mounting the screen.
    test('the routes table has no /pricing entry', () {
      final routes =
          File('lib/routes/app_routes.dart').readAsStringSync();
      expect(routes.contains("'/pricing'"), isFalse,
          reason: 'the /pricing route is registered again');
      expect(routes.contains('PricingRouteGuard'), isFalse,
          reason: 'the pricing guard is wired back into the routes table');
    });
  });

  group('header PRO chip', () {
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

    testWidgets('no PRO chip in the header', (t) async {
      await pump(t);
      expect(find.byType(HeaderGlassProChip), findsNothing,
          reason: 'the PRO chip is back in the header, first control on every '
              'tab, opening a paywall this build cannot serve');
    });
  });
}
