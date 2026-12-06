// AUDIT (1.1.15, mirror 9cab318): what each settings row actually opens.
//
// Evidence for the settings/account audit: mount the real AppSettings screen,
// tap a row, and record the route the app pushed. No screenshots needed for
// the question "does this row open the document it names".
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/presentation/app_settings/app_settings.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/theme/app_theme.dart';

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

void main() {
  testWidgets('Privacy Policy row opens the privacy document', (tester) async {
    final log = await pumpSettings(tester);
    await tapRow(tester, 'Privacy Policy');
    debugPrint('AUDIT privacy row pushed: ${log.pushed}');
    expect(log.pushed, contains('/legal/privacy'),
        reason: 'pushed ${log.pushed}');
  });

  testWidgets('Terms of Use row opens the terms document', (tester) async {
    final log = await pumpSettings(tester);
    await tapRow(tester, 'Terms of Use');
    debugPrint('AUDIT terms row pushed: ${log.pushed}');
    expect(log.pushed, contains('/legal/terms'),
        reason: 'pushed ${log.pushed}');
  });
}
