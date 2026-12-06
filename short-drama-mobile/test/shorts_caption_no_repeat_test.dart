// Defect 130: in zh the shorts caption read "第1集 · 第1集". The guard only
// skipped composing the caption when the title was empty or started with the
// English word "episode", and a zh title is already the label.
//
// The guard now also compares the title against the localized episode label.
// This drives the real feed in both languages and fails if any caption repeats
// its episode label.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/drama/shorts_content.dart';
import 'package:drama_now/services/api/mock_api.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await MockApi.instance.ensureLoaded();
  });

  for (final lang in const ['zh', 'en']) {
    testWidgets('no caption repeats its episode label in $lang', (t) async {
      ZT.code = lang;
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(ProviderScope(
          child: Sizer(
              builder: (_, __, ___) => MaterialApp(
                    locale: Locale(lang),
                    localizationsDelegates: AppLocalizations.localizationsDelegates,
                    supportedLocales: AppLocalizations.supportedLocales,
                    home: const Scaffold(body: ShortsContent()),
                  ))));
      for (var i = 0; i < 20; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await t.pump(const Duration(milliseconds: 40));
        t.takeException();
      }

      final texts = find
          .byType(Text)
          .evaluate()
          .map((e) => (e.widget as Text).data ?? '')
          .toList();
      String num(String x) =>
          x.replaceAll('Episode ', '').replaceAll(RegExp(r'[第集\s]'), '');
      final repeated = texts.where((s) {
        final m = RegExp(r'(第\d+集|Episode \d+)\s*·\s*(第\d+集|Episode \d+)')
            .firstMatch(s);
        return m != null && num(m.group(1)!) == num(m.group(2)!);
      }).toList();
      expect(repeated, isEmpty, reason: 'captions that repeat: $repeated');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 30));
    });
  }
}
