// The zh/en split for zt() strings follows the app language, not the device's.
//
// zt() reads ZT.code, a single value that the app's MaterialApp builder sets
// from the resolved locale (main.dart:175). The builder sits below
// Localizations, so it sees the app language and runs again on every rebuild:
// in the app the value is right before anything paints. These cases pin that
// ordering - a surface built outside the builder (a harness, a preview) has to
// set ZT.code itself, which is what setUp below does.
import 'package:drama_now/core/zt.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _ZtProbe extends StatelessWidget {
  const _ZtProbe();
  @override
  Widget build(BuildContext context) => Text(zt('每日运势', 'Daily fortune'));
}

Widget _app(Locale locale) => MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) {
        ZT.sync(context);
        return child!;
      },
      home: const Scaffold(body: Center(child: _ZtProbe())),
    );

void main() {
  // A harness is responsible for its own locale, the same way it is for its
  // MediaQuery: this is that setup, not a workaround for the app.
  setUp(() => ZT.code = 'en');

  testWidgets('under zh a zt string paints Chinese', (t) async {
    await t.pumpWidget(_app(const Locale('zh')));
    await t.pump();
    expect(find.text('每日运势'), findsOneWidget);
    expect(find.text('Daily fortune'), findsNothing);
  });

  test('a countdown of one day is singular, every other count is plural', () {
    ZT.code = 'en';
    expect(ztDaysLeft(1), '1 day left');
    for (var d = 2; d <= 7; d++) {
      expect(ztDaysLeft(d), '$d days left');
    }
    ZT.code = 'zh';
    expect(ztDaysLeft(1), '还剩 1 天');
    for (var d = 2; d <= 7; d++) {
      expect(ztDaysLeft(d), '还剩 $d 天');
    }
  });

  test('rounds and episodes are singular at one in English', () {
    ZT.code = 'en';
    expect(ztRoundsLeft(1), '1 round left');
    expect(ztRoundsLeft(3), '3 rounds left');
    expect(ztEpsBehind(1), '1 ep');
    expect(ztEpsBehind(4), '4 eps');
    ZT.code = 'zh';
    expect(ztRoundsLeft(1), '剩 1 回合');
    expect(ztEpsBehind(1), '差 1 集');
  });

  testWidgets('under en it paints the English', (t) async {
    await t.pumpWidget(_app(const Locale('en')));
    await t.pump();
    expect(find.text('Daily fortune'), findsOneWidget);
    expect(find.text('每日运势'), findsNothing);
  });
}
