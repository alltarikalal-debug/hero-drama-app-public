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
  expect(style.fontFamilyFallback, contains('Noto Sans CJK SC'), reason: where);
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

  // The first screen a new viewer sees, in the first language most of them
  // read. Neither Inter nor Cinzel has a CJK glyph, and google_fonts answers a
  // bare GoogleFonts.inter() with a fontFamilyFallback of just that family,
  // which replaces the inherited chain on merge. So every style on this screen
  // is built from AppType. It used to be all but one: the × ornament was the
  // only bare style, and the getting-started rework that made the logo the
  // elastic element (394f155) took the ornament out. Zero is the stricter
  // number, not a loosened one: nothing on this screen may be bare.
  test('getting_started builds its localized styles from AppType', () {
    const path = 'lib/presentation/onboarding/getting_started_screen.dart';
    final source = File(path).readAsStringSync();
    final bare = RegExp(r'GoogleFonts\.inter\(').allMatches(source).length;
    expect(bare, 0,
        reason: '$path has $bare bare GoogleFonts.inter styles; every style '
            'on this screen paints a localized string, so all of them go '
            'through AppType, and one drawn bare would paint CJK as empty '
            'boxes');
    expect(RegExp(r'AppType\.body\(').allMatches(source).length,
        greaterThanOrEqualTo(3),
        reason: '$path no longer builds its localized styles from AppType');
  });

  // The zh sign-in sheet. Every style here paints a localized label, so the
  // whole file goes through AppType; a bare google_fonts style would paint
  // those labels as notdef boxes for a Chinese user signing in.
  test('email_auth_bottom_sheet builds every style from AppType', () {
    const path =
        'lib/presentation/app_settings/widgets/email_auth_bottom_sheet.dart';
    final source = File(path).readAsStringSync();
    expect(RegExp(r'GoogleFonts\.inter\(').allMatches(source).length, 0,
        reason: '$path still builds a bare GoogleFonts.inter style');
    expect(RegExp(r'AppType\.body\(').allMatches(source).length,
        greaterThanOrEqualTo(14),
        reason: '$path no longer builds its styles from AppType');
  });

  // The same shape as the sign-in sheet: every style here paints a localized
  // label.
  test('sign_in_options_bottom_sheet builds every style from AppType', () {
    const path =
        'lib/presentation/app_settings/widgets/sign_in_options_bottom_sheet.dart';
    final source = File(path).readAsStringSync();
    expect(RegExp(r'GoogleFonts\.inter\(').allMatches(source).length, 0,
        reason: '$path still builds a bare GoogleFonts.inter style');
    expect(RegExp(r'AppType\.body\(').allMatches(source).length,
        greaterThanOrEqualTo(3),
        reason: '$path no longer builds its styles from AppType');
  });

  // The AppBar titles. An AppBar title that sets no style of its own paints
  // through the theme's appBarTheme.titleTextStyle, so one bare style there
  // boxed every such title in the app: 品味测试, 回顾 · 画廊, 法律信息, 声音
  // and 任务 all painted notdef at zh 100% (design lane). The sweep below is a
  // source count and is only an interim guard - the behavioral check is in
  // appbar_title_zh_test.dart, because a source count cannot see a title that
  // never had a chain to begin with.
  test('no AppBar title in lib builds a bare google_fonts style', () {
    final bare = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (!lines[i].contains('title: Text(')) continue;
        final block = lines.skip(i).take(12).join('\n');
        if (block.contains('GoogleFonts.')) bare.add('${f.path}:${i + 1}');
      }
    }
    expect(bare, isEmpty,
        reason: 'these AppBar titles build their own google_fonts style, which '
            'drops the AppType.fallback chain: $bare');
  });

  test('the theme app bar title style carries the CJK chain', () {
    const source = 'lib/theme/app_theme.dart';
    final text = File(source).readAsStringSync();
    // Scoped to the appBarTheme blocks: dialogTheme and listTileTheme also
    // carry a titleTextStyle, and those are a separate surface.
    final blocks = RegExp(r'appBarTheme: AppBarTheme\(').allMatches(text).length;
    expect(blocks, 2, reason: '$source no longer has two app bar themes');
    // Counted inside the appBarTheme blocks only: listTileTheme also carries a
    // titleTextStyle, and that one is a different surface.
    final bars = RegExp(r'appBarTheme: AppBarTheme\([\s\S]{0,900}?titleTextStyle:\s*(\w+\.\w+)')
        .allMatches(text)
        .map((m) => m.group(1))
        .toList();
    expect(bars, <String>['AppType.body', 'AppType.body'],
        reason: '$source builds its app bar title styles from $bars; a bare '
            'google_fonts one boxes every unstyled AppBar title in zh');
  });

  // The settings rows. profile's menu rows set only colour, size and weight on
  // their title Text, so the family comes from listTileTheme; a bare style
  // there boxed all thirteen labels, legal_hub's rows and edit_profile's 邮箱.
  // The light theme sets no listTileTheme and its rows take the TextTheme,
  // which is chained by .apply() - that is why this guard is scoped to the
  // block that exists.
  test('the list tile row styles carry the CJK chain', () {
    const source = 'lib/theme/app_theme.dart';
    final text = File(source).readAsStringSync();
    final start = text.indexOf('listTileTheme: ListTileThemeData(');
    expect(start, greaterThan(0), reason: '$source has no listTileTheme');
    final block = text.substring(start, start + 1200);
    expect(RegExp(r'GoogleFonts\.').allMatches(block).length, 0,
        reason: '$source builds a list tile style from a bare google_fonts '
            'call, which boxes every settings row label in zh');
    expect(RegExp(r'AppType\.body\(').allMatches(block).length, 3,
        reason: '$source no longer builds all three list tile styles from '
            'AppType');
  });

  // The component themes the dark theme sets, and AppTheme.dataTextStyle. The
  // TextTheme is excluded on purpose: it is chained once by
  // _buildTextTheme().apply(fontFamilyFallback:), which covers every style in
  // it, so a bare GoogleFonts inside that builder is already chained.
  test('no component theme style is left without the chain', () {
    const source = 'lib/theme/app_theme.dart';
    final text = File(source).readAsStringSync();
    // The four the app sets and that were bare. tabBarTheme and chipTheme are
    // already chained at their call site and are covered by
    // test/theme_component_zh_test.dart reading the resolved styles instead of
    // the source.
    for (final slot in <String>[
      'bottomNavigationBarTheme:',
      'sliderTheme:',
      'tooltipTheme:',
      'snackBarTheme:',
    ]) {
      final start = text.indexOf(slot);
      expect(start, greaterThan(0), reason: '$source has no $slot');
      final block = text.substring(start, start + 900);
      final bare = RegExp(r'GoogleFonts\.\w+\(')
          .allMatches(block)
          .where((m) => !block
              .substring(m.end, (m.end + 700).clamp(0, block.length))
              .contains('copyWith(fontFamilyFallback'))
          .length;
      expect(bare, 0,
          reason: '$source builds $bare style(s) in $slot from a bare '
              'google_fonts call, which boxes any zh string painted through '
              'that surface');
    }
    expect(AppTheme.dataTextStyle().fontFamilyFallback, AppType.fallback,
        reason: 'AppTheme.dataTextStyle no longer carries the chain');
  });

  // Every AppBar title goes through appBarTitle(), or it lays out at the 1.34x
  // the framework clamps a bar's title to. The behavioral half is
  // appbar_title_scale_test.dart; this is the sweep that notices a new screen.
  test('every AppBar title in lib is wrapped in appBarTitle', () {
    final unwrapped = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      var i = 0;
      while (true) {
        final k = src.indexOf('AppBar(', i);
        if (k < 0) break;
        var depth = 0;
        var j = k + 'AppBar'.length;
        while (j < src.length) {
          if (src[j] == '(') depth++;
          if (src[j] == ')') {
            depth--;
            if (depth == 0) break;
          }
          j++;
        }
        final body = src.substring(k, j + 1);
        final t = body.indexOf('title:');
        if (t >= 0) {
          final arg = body.substring(t + 'title:'.length).trimLeft();
          if (!arg.startsWith('appBarTitle(')) {
            unwrapped.add('${f.path}:${src.substring(0, k).split('\n').length}');
          }
        }
        i = j;
      }
    }
    expect(unwrapped, isEmpty,
        reason: 'these AppBar titles are not wrapped in appBarTitle(), so they '
            'lay out at the 1.34x the framework clamps a bar title to: '
            '$unwrapped');
  });
}
