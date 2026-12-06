// The Arena hub's period tabs must not defeat the user's text scale.
//
// Each label sat in a FittedBox(scaleDown) with _clamp capping the scaler at
// 1.3 on top of it. At 320x568 and 200% the three tabs painted at three
// different sizes - WEEKLY large, OVERALL smaller, BY CHARACTER about 14 px
// where the user asked for 30 - with the letter spacing distorted with them,
// because each label shrank by however much it happened to need.
//
// The instrument is the ratio between what the paragraph was laid out at and
// what it painted at: natural width from a TextPainter at the ambient scaler,
// painted width from the RenderParagraph. A label that took the scale as it is
// has a ratio of 1.0. A label squeezed by a transform has a ratio below it,
// and three different ratios are the defect stated as a number.
//
// Fails on the pre-fix tree at 200%: the ratios differ and are below 1.
import 'dart:io';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/arena/arena_screen.dart';
import 'package:drama_now/services/arena/arena_repository.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

const _size = Size(320, 568);

Future<void> _mount(WidgetTester t, String code, double scale) async {
  SharedPreferences.setMockInitialValues({});
  late CharacterService svc;
  await t.runAsync(() async {
    svc = CharacterService();
    await svc.ready;
  });
  t.view.physicalSize = _size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox.shrink());
  await t.pumpWidget(ChangeNotifierProvider<CharacterService>.value(
    value: svc,
    child: Sizer(
      builder: (_, __, ___) => MediaQuery(
        data: MediaQueryData(
            size: _size, textScaler: TextScaler.linear(scale)),
        child: MaterialApp(
          locale: Locale(code),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.darkTheme,
          home: ArenaScreen(repository: LocalArenaRepository()),
        ),
      ),
    ),
  ));
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 150));
  }
}

/// painted width / natural width for one label. 1.0 means the label painted at
/// the size it was laid out at.
double? _ratio(WidgetTester t, String label) {
  final finder = find.text(label);
  if (finder.evaluate().isEmpty) return null;
  final e = finder.evaluate().first;
  final rp = e.renderObject;
  if (rp is! RenderParagraph) return null;
  final style = rp.text.style ?? const TextStyle();
  final painter = TextPainter(
    text: TextSpan(text: label, style: style),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.of(e).textScaler,
  )..layout();
  final natural = painter.width;
  painter.dispose();
  if (natural <= 0) return null;
  return rp.size.width / natural;
}

void main() {
  setUpAll(() async => loadRenderFonts());

  for (final code in ['en', 'zh']) {
    for (final scale in [1.0, 2.0]) {
      final tag = '320x568 $code at ${(scale * 100).round()}%';
      testWidgets('$tag: the three period tabs paint at one size', (t) async {
        await _mount(t, code, scale);
        final l10n = lookupAppLocalizations(Locale(code));
        final labels = [
          l10n.paywallPlanWeekly,
          l10n.arenaTabOverall,
          l10n.arenaTabByCharacter,
        ];

        final ratios = <String, double>{};
        for (final label in labels) {
          final r = _ratio(t, label);
          if (r != null) ratios[label] = r;
        }
        expect(ratios.length, 3,
            reason: 'not all three tab labels were found: $ratios');

        if (scale > 1.4) {
          for (final entry in ratios.entries) {
            expect(entry.value, greaterThanOrEqualTo(0.99),
                reason: '"${entry.key}" painted at ${entry.value.toStringAsFixed(3)} '
                    'of the size the user asked for: the tab is scaling text '
                    'down to fit');
          }
          final values = ratios.values.toList();
          final spread =
              values.reduce((a, b) => a > b ? a : b) - values.reduce((a, b) => a < b ? a : b);
          expect(spread, lessThan(0.01),
              reason: 'the three tabs paint at different sizes: $ratios');
        } else {
          // The base layout: one line each, same size, row still 44 high.
          final tops = <double>[];
          for (final label in labels) {
            final r = t.getRect(find.text(label));
            tops.add(r.top);
            expect(r.height, lessThanOrEqualTo(44.5),
                reason: '"$label" is ${r.height} high at 100%: the base row '
                    'moved');
          }
          final spread = tops.reduce((a, b) => a > b ? a : b) -
              tops.reduce((a, b) => a < b ? a : b);
          expect(spread, lessThan(0.5),
              reason: 'the tabs are not on one line at 100%: $tops');
        }
      });
    }
  }
}
