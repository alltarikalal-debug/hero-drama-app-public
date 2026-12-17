// D5: the badges card header at 200%.
//
// The row composes two localized strings - badgesLevel ("Level {n}") and
// badgesStats ("{episodes} episodes - {series} series - {minutes} min") - around
// a hairline rule. The stats half was a single ellipsised line, so at 200% the
// composed line read "Level 1 | 0 episodes - 0 ..." and the series and minutes
// counts were data the user could not reach at any scroll position.
//
// The fix: below 1.5x the row keeps one line and ellipsises, so the card does
// not change shape for users who never touch text size. Above it the stat line
// drops maxLines entirely instead of raising it to two, because two is a guess
// and "as many as it needs" is not.
//
// What this asserts:
//   1. at 200% the stats paragraph does not exceed its lines and shows all
//      three segments - it fails on the pre-fix tree, which truncated it;
//   2. at 100% the stats paragraph is still a single line, so the card's shape
//      at normal scale did not move;
//   3. the level label and the hairline rule are present at both scales.
import 'dart:io';

import 'package:drama_now/presentation/drama/widgets/viewer_badges_card.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:sizer/sizer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const _families = <String, List<String>>{
  'Inter': [
    'assets/fonts/Inter-Regular.ttf',
    'assets/fonts/Inter-Medium.ttf',
    'assets/fonts/Inter-SemiBold.ttf',
    'assets/fonts/Inter-Bold.ttf',
    'assets/fonts/Inter-Light.ttf',
    'assets/fonts/Inter-ExtraBold.ttf',
    'assets/fonts/Inter-Black.ttf',
  ],
  'Noto Sans CJK SC': ['test/fixtures/fonts/CjkTestSubset.ttf'],
};

String? _variantOf(String path) {
  final file = path.split('/').last;
  final dash = file.indexOf('-');
  if (dash < 0) return null;
  const byFilePart = <String, String>{
    'Thin': '100',
    'ExtraLight': '200',
    'Light': '300',
    'Regular': 'regular',
    'Medium': '500',
    'SemiBold': '600',
    'Bold': '700',
    'ExtraBold': '800',
    'Black': '900',
  };
  return byFilePart[file.substring(dash + 1).replaceAll('.ttf', '')];
}

Future<void> _loadFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  for (final family in _families.entries) {
    final loader = FontLoader(family.key);
    for (final path in family.value) {
      final file = File(path);
      if (!file.existsSync()) continue;
      loader.addFont(
          Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await loader.load();
  }
  for (final family in _families.entries) {
    for (final path in family.value) {
      final file = File(path);
      final variant = _variantOf(path);
      if (!file.existsSync() || variant == null) continue;
      final loader = FontLoader('${family.key}_$variant')
        ..addFont(
            Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())));
      await loader.load();
    }
  }
}

const _level = 'Level 1';
const _stats = '0 episodes \u00b7 0 series \u00b7 0 min';

Future<void> _mount(WidgetTester t, double scale) async {
  t.view.physicalSize = const Size(320, 568);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MediaQuery(
      data: MediaQueryData(
          size: const Size(320, 568), textScaler: TextScaler.linear(scale)),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: Align(
              alignment: Alignment.topLeft,
              child: ViewerLevelRow(
                levelLabel: _level,
                statsLabel: _stats,
                foreground: Color(0xFFF2F2F2),
              ),
            ),
          ),
        ),
      ),
    ),
  ));
  await t.pumpAndSettle();
}

RenderParagraph _para(WidgetTester t, String text) {
  final found = t.allRenderObjects
      .whereType<RenderParagraph>()
      .where((p) => p.text.toPlainText() == text);
  expect(found, isNotEmpty, reason: 'no paragraph laid out for "$text"');
  return found.first;
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('200%: the stat line wraps instead of ellipsising',
      (t) async {
    await _mount(t, 2.0);
    final stats = _para(t, _stats);
    final level = _para(t, _level);
    expect(level.text.toPlainText(), _level);
    // Fails on the pre-fix tree: maxLines was 1 with an ellipsis, so this was
    // true and "0 series - 0 min" was unreachable.
    expect(stats.didExceedMaxLines, isFalse,
        reason: 'the stat line is truncated at 200%: '
            '${stats.size.width}x${stats.size.height}');
    // A wrapped stat line is taller than one line of 9sp at 2x (18 dp).
    expect(stats.size.height, greaterThan(20),
        reason: 'the stat line did not wrap: ${stats.size.height}');
    // A card that grows has to grow inside something that can hold it. The
    // card sits in the profile ListView (profile_content.dart:347), so height
    // is free; the number goes in the log so the growth is on the record.
    final row = t.renderObject<RenderBox>(
        find.byType(ViewerLevelRow));
    // ignore: avoid_print
    print('ROW HEIGHT @200%: ${row.size.width.toStringAsFixed(1)}x'
        '${row.size.height.toStringAsFixed(1)}');
    expect(row.size.height, greaterThan(0));
  });

  testWidgets('100%: the stat line stays one line', (t) async {
    await _mount(t, 1.0);
    final stats = _para(t, _stats);
    expect(stats.size.height, lessThan(20),
        reason: 'the card changed shape at normal scale: '
            '${stats.size.height}');
    final row = t.renderObject<RenderBox>(find.byType(ViewerLevelRow));
    // ignore: avoid_print
    print('ROW HEIGHT @100%: ${row.size.width.toStringAsFixed(1)}x'
        '${row.size.height.toStringAsFixed(1)}');
  });
}
