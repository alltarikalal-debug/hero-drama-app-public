import 'package:drama_now/presentation/drama/widgets/series_poster_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// fitTitle owns the poster title rule (Main, Dec 9 2026): never break a word;
// fill the lines with whole words; the one word that cannot fit a line of its
// own is cut with a visible ellipsis. The survey's word gate measures the
// result on the real cards, and these tests measure the same thing on the
// function that decides it.
//
// The font here is the test font, one square per glyph, so every expected
// string below is arithmetic on the font size rather than a picture of Inter.

/// The words the layout split across two lines, and how many lines it used.
///
/// The same question the survey asks of every screen: a run of letters that
/// occupies two different lines was broken in the middle.
({int lines, List<String> broken}) measure(
    String shown, TextStyle style, double maxWidth, int maxLines,
    TextScaler scaler) {
  final p = TextPainter(
    text: TextSpan(text: shown, style: style),
    textDirection: TextDirection.ltr,
    maxLines: maxLines,
    textScaler: scaler,
  )..layout(maxWidth: maxWidth);
  final broken = <String>[];
  for (final m in RegExp(r'[A-Za-z0-9]{2,}').allMatches(shown)) {
    final boxes = p.getBoxesForSelection(
        TextSelection(baseOffset: m.start, extentOffset: m.end));
    if (boxes.length < 2) continue;
    final tops = boxes.map((b) => b.top).toList()..sort();
    if (tops.last - tops.first <= 1.0) continue;
    broken.add(m.group(0)!);
  }
  final lines = p.computeLineMetrics().length;
  p.dispose();
  return (lines: lines, broken: broken);
}

void main() {
  const style = TextStyle(fontSize: 16);
  const scaler = TextScaler.linear(2.0);

  test('a word that cannot fit a line of its own is cut, not split', () {
    // 32 px per glyph at 2.0: "Fo..." is 96 px, "Fos..." is 128.
    final shown =
        fitTitle('Forsaken', style: style, maxWidth: 100, maxLines: 3, scaler: scaler);
    expect(shown, 'Fo\u2026');
    expect(measure(shown, style, 100, 3, scaler).broken, isEmpty);
    expect(measure(shown, style, 100, 3, scaler).lines, 1);
  });

  test('the words that fit are kept, and only the word that cannot fit is cut',
      () {
    const title = 'Aa Bb Supercalifragilistic';
    // "Supercalifragilistic" cannot fit a line of this width at any size, so it
    // is the one word that gets cut. Everything before it stays whole.
    // 32 px per glyph at 2.0: "Aa" is 64 and fits 100, "Aa Bb" is 160 and
    // does not, and "Supercalifragilistic" is 640, so it is the one cut.
    final shown =
        fitTitle(title, style: style, maxWidth: 100, maxLines: 3, scaler: scaler);
    final oneLine =
        fitTitle(title, style: style, maxWidth: 100, maxLines: 1, scaler: scaler);
    // The property that matters: three lines say more than one did. The one-line
    // rule this replaced returned [oneLine] for every title.
    expect(shown.length, greaterThan(oneLine.length),
        reason: 'three lines showed no more than one: "$shown" vs "$oneLine"');
    final tokens = shown.replaceAll('\u2026', '').trim().split(' ');
    for (final t in tokens.take(tokens.length - 1)) {
      expect(title.split(' ').contains(t), isTrue,
          reason: '"$t" is not a whole word of the title: "$shown"');
    }
    expect(measure(shown, style, 100, 3, scaler).broken, isEmpty);
  });

  test('a title that fits is returned unchanged', () {
    expect(
        fitTitle('The CEO', style: style, maxWidth: 400, maxLines: 2, scaler: scaler),
        'The CEO');
  });

  test('no word is split across lines at any width', () {
    const titles = [
      'The CEO\'s Revenge Is a Very Long Series Title Indeed',
      'Forsaken',
      'Forsaken Heiress',
      'My Boss Is a Billionaire',
      '重生之狼王的双胞胎',
    ];
    for (final title in titles) {
      for (final width in [60.0, 96.0, 120.0, 200.0]) {
        final shown = fitTitle(title,
            style: style, maxWidth: width, maxLines: 3, scaler: scaler);
        final m = measure(shown, style, width, 3, scaler);
        expect(m.broken, isEmpty, reason: '"$title" at $width dp: "$shown"');
        expect(m.lines, lessThanOrEqualTo(3), reason: '"$title" at $width dp');
      }
    }
  });

  test('a Chinese title has no Latin words to break', () {
    const title = '\u91cd\u751f\u4e4b\u72fc\u738b\u7684\u53cc\u80de\u80ce';
    // Wide enough for the whole title at 2.0, where each glyph is a square.
    final shown =
        fitTitle(title, style: style, maxWidth: 400, maxLines: 2, scaler: scaler);
    expect(shown, title);
  });
}
