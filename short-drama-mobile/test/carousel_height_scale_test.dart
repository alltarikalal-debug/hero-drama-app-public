// The poster carousel's height has to follow the user's text scale.
//
// D13: posterCarouselHeight computed the two text parts from plain .sp, which
// follows the screen size and not the text scale. At 200% the cards kept their
// 100% text height, so the title and the meta line were cut by the carousel:
// the strip was the right height for a scale the user was not using.
//
// This is a unit test of the function, not a mount of the carousel, because the
// card that draws the text is a private widget inside discover_content.dart.
// It is the smallest honest gate available: the height must grow by exactly the
// text growth, and it must not grow at 100%.
//
// Fails on the pre-fix tree: the height is identical at both scales.
import 'package:drama_now/presentation/drama/widgets/drama_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

const _size = Size(320, 568);

Future<double> _heightAt(WidgetTester t, double scale) async {
  late double out;
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MediaQuery(
      data: MediaQueryData(size: _size, textScaler: TextScaler.linear(scale)),
      child: Builder(builder: (context) {
        out = posterCarouselHeight(context);
        return const SizedBox.shrink();
      }),
    ),
  ));
  return out;
}

void main() {
  testWidgets('the carousel height grows with the text scale', (t) async {
    final at100 = await _heightAt(t, 1.0);
    final at200 = await _heightAt(t, 2.0);

    // The two text parts are 11.sp in a 1.3 line box over two lines, plus
    // 9.sp in a 1.4 line box. Everything else is the image and the gaps, which
    // do not scale with text.
    final expected = (11.sp * 1.3 * 2) + (9.sp * 1.4);
    expect(at200 - at100, closeTo(expected, 0.5),
        reason: 'the carousel grew ${(at200 - at100).toStringAsFixed(1)} px '
            'between 100% and 200% where the text in it grows $expected: the '
            'cards keep their 100% text height and the title is cut');
  });

  testWidgets('the carousel height does not move at 100%', (t) async {
    final a = await _heightAt(t, 1.0);
    final b = await _heightAt(t, 1.0);
    expect(a, b);
    expect(a, greaterThan(0));
  });
}
