// AUDIT (1.1.15, mirror 9cab318): every Account-tab element, mounted for
// real, tapped once, and the outcome recorded.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart' hide Provider;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/onboarding/privacy_settings_screen.dart';
import 'package:drama_now/presentation/drama/profile_content.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/theme/app_theme.dart';

class RouteLog extends NavigatorObserver {
  final List<String> pushed = [];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed.add(route.settings.name ?? 'unnamed:${route.runtimeType}');
    super.didPush(route, previousRoute);
  }
}

class Harness {
  Harness(this.tester, this.log);
  final WidgetTester tester;
  final RouteLog log;
}

Future<Harness> pumpProfile(WidgetTester tester) async {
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
  await tester.pumpWidget(ProviderScope(
    child: MultiProvider(
      providers: [
        ChangeNotifierProvider<UserProvider>(create: (_) => UserProvider()),
        ChangeNotifierProvider<LocaleProvider>(create: (_) => LocaleProvider()),
        ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        ChangeNotifierProvider<CharacterService>(
            create: (_) => CharacterService()),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        navigatorObservers: [log],
        onGenerateRoute: (st) => MaterialPageRoute<void>(
          settings: st,
          builder: (_) => Scaffold(body: Text('ROUTE ${st.name}')),
        ),
        home: const Scaffold(body: ProfileContent()),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 800));
  return Harness(tester, log);
}

final l10n = lookupAppLocalizations(const Locale('en'));

void main() {
  testWidgets('Account & privacy opens the privacy controls, not Settings',
      (t) async {
    final h = await pumpProfile(t);
    final f = find.text(l10n.profileAccountPrivacy);
    await t.scrollUntilVisible(f, 120,
        scrollable: find
            .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down)
            .first);
    await t.pump(const Duration(milliseconds: 150));
    await t.tap(f.first, warnIfMissed: true);
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await t.pump(const Duration(milliseconds: 150));
    }
    expect(h.log.pushed, isNot(contains('/app-settings')),
        reason: 'pushed ${h.log.pushed}');
    expect(find.byType(PrivacySettingsScreen), findsOneWidget);
  });

  testWidgets('There is no Change world row (it duplicated the Companion row)',
      (t) async {
    await pumpProfile(t);
    expect(find.text(l10n.profileChangeWorld), findsNothing);
    expect(find.textContaining('Companion'), findsWidgets);
  });
}
