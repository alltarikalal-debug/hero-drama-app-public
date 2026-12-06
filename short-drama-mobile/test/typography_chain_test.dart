// A1 / W2 / G1: one CJK chain, applied wherever a style is built by hand.
//
// Neither Cinzel nor Inter has CJK glyphs, so every hand-built TextStyle has to
// name the same fallback list or a Chinese string on that surface renders in
// whatever face the platform happens to pick. The ad close chip lost it through
// a ButtonStyle text style, the button label themes lost it by building their
// own GoogleFonts style, and the two game screens named no family at all.
import 'dart:io';

import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void _expectChain(TextStyle? style, String where) {
  expect(style, isNotNull, reason: where);
  // google_fonts names the family with its weight suffix (Inter_500), so the
  // test asks for the family the app names, not the asset's spelling of it.
  expect(style!.fontFamily, startsWith(AppType.bodyFamily), reason: where);
  expect(style.fontFamilyFallback, contains('Noto Sans SC'), reason: where);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the shared UI style names Inter and the whole CJK chain', () {
    _expectChain(AppType.ui(), 'AppType.ui');
    _expectChain(AppType.ui(fontSize: 16, fontWeight: FontWeight.w700),
        'AppType.ui with overrides');
  });

  test('the button label themes keep the chain instead of dropping it', () {
    final themes = <String, ThemeData>{
      'dark': AppTheme.darkTheme,
      'light': AppTheme.lightTheme,
    };
    themes.forEach((name, theme) {
      _expectChain(
          theme.textButtonTheme.style?.textStyle?.resolve(const <WidgetState>{}),
          '$name TextButton label');
      _expectChain(
          theme.outlinedButtonTheme.style?.textStyle
              ?.resolve(const <WidgetState>{}),
          '$name OutlinedButton label');
      _expectChain(
          theme.elevatedButtonTheme.style?.textStyle
              ?.resolve(const <WidgetState>{}),
          '$name ElevatedButton label');
    });
  });

  test('every hand-built text style in the two game screens names the chain',
      () {
    for (final path in const [
      'lib/presentation/snake/snake_screen.dart',
      'lib/presentation/snake/snake_fx.dart',
      'lib/presentation/match3/match3_screen.dart',
      'lib/presentation/match3/match3_fx.dart',
    ]) {
      final source = File(path).readAsStringSync();
      final styles =
          RegExp(r'(?<![A-Za-z_])TextStyle\(').allMatches(source).length;
      final chained = RegExp(
              r'(?<![A-Za-z_])TextStyle\(fontFamily: AppType\.bodyFamily, '
              r'fontFamilyFallback: AppType\.fallback,')
          .allMatches(source)
          .length;
      expect(styles, greaterThan(0), reason: path);
      expect(chained, styles,
          reason: '$path has $styles hand-built text styles and $chained carry '
              'the app chain; the rest fall back to the platform face');
    }
  });
}
