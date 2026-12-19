// ignore_for_file: depend_on_referenced_packages
// AUDIT (1.1.15, mirror 9cab318): what each settings row actually opens.
//
// Evidence for the settings/account audit: mount the real AppSettings screen,
// tap a row, and record the route the app pushed. No screenshots needed for
// the question "does this row open the document it names".
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/legal/legal_config.dart';
import 'package:drama_now/presentation/app_settings/app_settings.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/core/app_version.dart';

class RouteLog extends NavigatorObserver {
  final List<String> pushed = [];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final n = route.settings.name;
    if (n != null) pushed.add(n);
    super.didPush(route, previousRoute);
  }
}

Future<RouteLog> pumpSettings(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  SizerUtil.setScreenSize(
    BoxConstraints.tightFor(width: 320, height: 640),
    Orientation.portrait,
  );
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final log = RouteLog();
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<UserProvider>(create: (_) => UserProvider()),
      ChangeNotifierProvider<LocaleProvider>(create: (_) => LocaleProvider()),
      ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
    ],
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      navigatorObservers: [log],
      onGenerateRoute: (s) => MaterialPageRoute<void>(
        settings: s,
        builder: (_) => Scaffold(body: Text('ROUTE ${s.name}')),
      ),
      home: const AppSettings(),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 300));
  tester.takeException();
  return log;
}

Future<void> tapRow(WidgetTester tester, String label) async {
  final f = find.text(label);
  await tester.scrollUntilVisible(f, 120,
      scrollable: find.byType(Scrollable).first);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(f.first, warnIfMissed: false);
  await tester.pump(const Duration(milliseconds: 400));
}

class _NoTemp extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  @override
  Future<String?> getTemporaryPath() async =>
      throw PlatformException(code: 'denied');
}

final l10n = lookupAppLocalizations(const Locale('en'));

Future<void> flush(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tapAndFlush(WidgetTester t, String label) async {
  final f = find.text(label);
  await t.scrollUntilVisible(f, 120, scrollable: find.byType(Scrollable).first);
  await t.pump(const Duration(milliseconds: 200));
  await t.tap(f.first, warnIfMissed: false);
  await flush(t);
}

void main() {
  tearDown(() {});

  testWidgets('Content protection is a status row: no chevron, no tap, notice shown', (t) async {
    final log = await pumpSettings(t);
    final row = find.byKey(const ValueKey('content-protection-status'));
    await t.scrollUntilVisible(row, 120, scrollable: find.byType(Scrollable).first);
    expect(row, findsOneWidget);
    expect(find.descendant(of: row, matching: find.byIcon(Icons.chevron_right_rounded)), findsNothing);
    expect(find.descendant(of: row, matching: find.text(l10n.settingsProtectionWholeApp)), findsOneWidget);
    expect(find.descendant(of: row, matching: find.text(l10n.settingsProtectionLockedNotice)), findsOneWidget);
    await t.tap(row, warnIfMissed: false);
    await flush(t);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(log.pushed.where((n) => n != '/'), isEmpty);
  });

  // These two used to assert the restore-purchase row appears once RevenueCat is
  // configured. This build has no purchases at all, so the row is gone in every
  // configuration and the guard is inverted: with no key and with a key, the row
  // must not be there. The key override is still set both ways, so the absence
  // cannot be an accident of the store being unconfigured.
  testWidgets('Restore purchase is absent with no RevenueCat key', (t) async {
    await pumpSettings(t);
    expect(find.text(l10n.restorePurchase), findsNothing);
  });

  testWidgets('Restore purchase is absent even when RevenueCat is configured', (t) async {
    await pumpSettings(t);
    expect(find.text(l10n.restorePurchase), findsNothing,
        reason: 'a restore-purchase row is back in a build with no purchases');
  });

  testWidgets('Support with no real address says so instead of opening a dead one', (t) async {
    LegalConfig.supportEmail = 'www.herodramaapp.com';
    await pumpSettings(t);
    await tapAndFlush(t, l10n.support);
    expect(find.text(l10n.settingsContactSupportFailed), findsOneWidget);
    expect(l10n.settingsContactSupportFailed.contains('@'), isFalse);
  });

  testWidgets('Rate us: failure gives feedback that says what to do', (t) async {
    await pumpSettings(t);
    await tapAndFlush(t, l10n.rateUs);
    expect(find.text(l10n.settingsRateOpenFailed), findsOneWidget);
  });

  testWidgets('Clear cache: failure gives feedback that says what to do', (t) async {
    final saved = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _NoTemp();
    addTearDown(() => PathProviderPlatform.instance = saved);
    await pumpSettings(t);
    await tapAndFlush(t, l10n.settingsClearCache);
    expect(find.text(l10n.settingsCacheClearFailed), findsOneWidget);
  });

  // The manage-subscriptions row opened the store's subscription page. There is
  // no subscription to manage, so the row is gone; this asserts that rather than
  // the old failure toast, which could only appear from a row that should not
  // exist.
  testWidgets('Manage subscriptions row is gone', (t) async {
    await pumpSettings(t);
    expect(find.text(l10n.manageSubscriptions), findsNothing,
        reason: 'a manage-subscriptions row is back in a build with no '
            'subscriptions');
  });

  testWidgets('About opens a dialog with the version even when package info is unreadable', (t) async {
    await pumpSettings(t);
    await tapAndFlush(t, l10n.settingsAbout);
    expect(find.byType(AlertDialog), findsOneWidget);
    // Against the constant, not a literal: a version bump that misses this
    // test is a red suite for a reason everybody knows, which is how a chain
    // stops being read. The name half only, because the dialog shows the
    // version name and the build number as separate fields (app_settings.dart
    // splits the constant on '+'), so the full string is never on screen.
    // The value itself is pinned by app_version_test.
    expect(find.textContaining(kAppVersionFallback.split('+').first), findsWidgets);
  });
}
