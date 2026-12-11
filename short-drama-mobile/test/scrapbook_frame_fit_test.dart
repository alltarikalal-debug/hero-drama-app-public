// The empty-frame placeholder on the scrapbook page must fit the ink frame it
// sits in.
//
// The frames are art: their boxes are fixed fractions of the page, so they
// cannot grow with the text. At 200% on a 320x568 phone the icon plus a
// two-line "Tap to add" came to 73.2 dp inside a 60.1 dp frame and a
// RenderFlex cut 13 and 14 px off two of the three frames
// (scrapbook_screen.dart:207). Both halves are asserted: no overflow at any
// size or scale, the placeholder wholly inside its frame, and the shipped
// 100% geometry pinned so the fix cannot move it.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/scrapbook/scrapbook_screen.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/render_fonts.dart';

Future<List<String>> _mount(
    WidgetTester t, Size size, double scale, Locale locale) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  late CharacterService chars;
  await t.runAsync(() async {
    chars = CharacterService();
    await chars.ready;
  });
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) => errors.add(details.toString());
  await t.pumpWidget(ChangeNotifierProvider<CharacterService>.value(
    value: chars,
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
        child: const ScrapbookScreen(),
      ),
    ),
  ));
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  // Put the handler back before anything asserts: a test that fails while its
  // own handler is installed reports a harness assertion instead of the reason.
  FlutterError.onError = previous;
  return errors;
}

/// Placeholder rect relative to its frame, for frame [i].
({Rect frame, Rect text}) _placeholder(WidgetTester t, int i) {
  final frame = find.byKey(ValueKey('scrapbook-frame-$i'));
  final text = find.descendant(of: frame, matching: find.byType(Text));
  return (frame: t.getRect(frame), text: t.getRect(text.first));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Loaded once, before any test: a face that resolves mid-test re-lays the
  // header, the page shrinks and the frame sizes measured here are not the
  // app's.
  setUpAll(loadRenderFonts);

  for (final size in const [Size(320, 568), Size(320, 640)]) {
    for (final scale in const [1.0, 2.0]) {
      for (final locale in const [Locale('en'), Locale('zh')]) {
        final where = '${size.width.toInt()}x${size.height.toInt()} '
            '${scale == 1.0 ? '100%' : '200%'} ${locale.languageCode}';
        testWidgets('scrapbook frames hold their placeholder at $where',
            (t) async {
          final errors = await _mount(t, size, scale, locale);
          final overflows = errors
              .where((e) => e.contains('overflowed'))
              .toList(growable: false);
          expect(overflows, isEmpty,
              reason: 'the empty-frame placeholder overflowed at $where: '
                  '${overflows.map((e) => e.split('\n').first).join('; ')}');
          for (var i = 0; i < 3; i++) {
            final p = _placeholder(t, i);
            expect(p.text.top, greaterThanOrEqualTo(p.frame.top - 0.01),
                reason: 'frame $i placeholder paints above its frame at $where');
            expect(p.text.bottom, lessThanOrEqualTo(p.frame.bottom + 0.01),
                reason: 'frame $i placeholder paints below its frame at $where: '
                    '${(p.text.bottom - p.frame.top).toStringAsFixed(1)} vs '
                    '${p.frame.height.toStringAsFixed(1)}');
            expect(p.text.left, greaterThanOrEqualTo(p.frame.left - 0.01),
                reason: 'frame $i placeholder paints left of its frame at $where');
            expect(p.text.right, lessThanOrEqualTo(p.frame.right + 0.01),
                reason: 'frame $i placeholder paints right of its frame at $where');
          }
        });
      }
    }
  }

  // The shipped scale is what every user is on by default. These are the rects
  // measured on 6ee69194, before the placeholder could shrink at all.
  const shipped = <int, List<List<double>>>{
    568: <List<double>>[
      <double>[51.7, 14.0, 49.5, 48.8],
      <double>[51.7, 14.0, 40.6, 47.0],
      <double>[51.7, 14.0, 46.9, 46.3],
    ],
    640: <List<double>>[
      <double>[51.7, 14.0, 62.7, 58.3],
      <double>[51.7, 14.0, 52.1, 56.3],
      <double>[51.7, 14.0, 59.5, 55.4],
    ],
  };
  for (final height in const [568, 640]) {
    testWidgets('320x$height placeholder geometry is unchanged at 100%',
        (t) async {
      await _mount(t, Size(320, height.toDouble()), 1.0, const Locale('en'));
      final want = shipped[height]!;
      for (var i = 0; i < 3; i++) {
        final p = _placeholder(t, i);
        final rel = <double>[
          p.text.width,
          p.text.height,
          p.text.left - p.frame.left,
          p.text.top - p.frame.top,
        ];
        for (var k = 0; k < rel.length; k++) {
          expect(rel[k], closeTo(want[i][k], 0.5),
              reason: 'frame $i placeholder moved at 320x$height 100%: '
                  '${rel.map((v) => v.toStringAsFixed(1)).join(", ")} vs '
                  '${want[i].map((v) => v.toStringAsFixed(1)).join(", ")}');
        }
      }
    });
  }
}
