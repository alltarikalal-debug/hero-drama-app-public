// 146: the coin balance printed raw - "1250", "100000" - with no thousands
// separator. It now groups digits the way the reader's locale does.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/drama/widgets/coin_balance_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

Widget _harness(Locale locale, int balance) => Sizer(builder: (context, o, l) => MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: CoinBalanceHeader(balance: balance)),
    ));

void main() {
  for (final locale in const [Locale('en'), Locale('zh')]) {
    testWidgets('the balance is grouped in ${locale.languageCode}',
        (t) async {
      await t.pumpWidget(_harness(locale, 1250));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('1,250'), findsOneWidget,
          reason: '1250 still prints without a separator');

      await t.pumpWidget(_harness(locale, 100000));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('100,000'), findsOneWidget,
          reason: '100000 still prints without a separator');
    });
  }

  testWidgets('a small balance is left alone', (t) async {
    await t.pumpWidget(_harness(const Locale('en'), 42));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('42'), findsOneWidget);
  });
}
