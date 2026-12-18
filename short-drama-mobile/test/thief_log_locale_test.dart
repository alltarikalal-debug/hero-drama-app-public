// Defect 131: the Coin Thief log was English on a Chinese build. ThiefLogEntry
// carried an English `line` getter and the sheet printed it as-is.
//
// The entry is data now and the sheet composes the line from AppLocalizations,
// with the day formatted for the locale. This seeds the ledger the way the
// service stores it, opens the real sheet, and reads what a viewer sees: no
// Latin letters at all in zh, and the English sentence in en.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/thief/thief_card.dart';
import 'package:drama_now/services/thief/thief_runtime.dart';

void main() {
  tearDown(() => ThiefRuntime.instance.state.value = null);

  Future<void> seed() async {
    // Every number in the ledger is different, so a line that binds the
    // coins, refund and balance to the wrong slots cannot pass by coincidence
    // (the first version of this test used c == b and hid exactly that).
    final log = [
      {'d': '2026-12-01', 'o': 'robbed', 'c': 120, 'r': 0, 'b': 430},
      {'d': '2026-12-02', 'o': 'won', 'c': 50, 'r': 20, 'b': 480},
      {'d': '2026-12-03', 'o': 'spared', 'c': 0, 'r': 0, 'b': 50},
    ];
    SharedPreferences.setMockInitialValues(
        {'flutter.ledger_thief_log': jsonEncode(log)});
    await ThiefRuntime.instance.open();
  }

  for (final lang in const ['zh', 'en']) {
    testWidgets('the thief log is in the viewer\'s language: $lang', (t) async {
      ZT.code = lang;
      await seed();
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);

      final ctx = GlobalKey<NavigatorState>();
      await t.pumpWidget(Sizer(
        builder: (_, __, ___) => MaterialApp(
          navigatorKey: ctx,
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: SizedBox()),
        ),
      ));
      await t.pump();
      showThiefHistory(ctx.currentContext!);
      await t.pumpAndSettle();

      final lines = find
          .byType(Text)
          .evaluate()
          .map((e) => (e.widget as Text).data ?? '')
          .where((s) => s.contains('  '))
          .toList();
      expect(lines, isNotEmpty, reason: 'the sheet drew no log lines');

      if (lang == 'zh') {
        final withLatin = lines.where((s) => RegExp(r'[A-Za-z]').hasMatch(s)).toList();
        expect(withLatin, isEmpty, reason: 'English in the zh log: $withLatin');
        // Numbers per slot, not just the language: 120 taken, 430 left;
        // 50 protected with 20 won back and 480 left; 50 left.
        expect(lines.any((s) => s.contains('大盗拿走了 120 枚金币。余额 430')), isTrue,
            reason: 'zh robbed line binds the wrong numbers: $lines');
        expect(lines.any((s) => s.contains('守住了 50 枚金币，追回 20 枚。余额 480')), isTrue,
            reason: 'zh refund line binds the wrong numbers: $lines');
        expect(lines.any((s) => s.contains('余额 50')), isTrue,
            reason: 'zh spared line: $lines');
      } else {
        expect(lines.any((s) => s.contains('The thief took 120 coins. Balance 430')), isTrue,
            reason: 'en robbed line binds the wrong numbers: $lines');
        expect(
            lines.any((s) =>
                s.contains('50 coins protected, 20 won back. Balance 480')),
            isTrue,
            reason: 'en refund line binds the wrong numbers: $lines');
        expect(lines.any((s) => s.contains('Balance 50')), isTrue,
            reason: 'en spared line: $lines');
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }
}
