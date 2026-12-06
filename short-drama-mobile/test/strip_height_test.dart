// The strip height helper, at the two values the app uses today.
//
// This is the helper's own test, not the sites': it pins that the design
// height is a floor (so 100% cannot move) and that the height follows the text
// scale (so a label cannot clip). The site-level acceptance - the tallest
// chip's ink inside the strip at 320x568, 100% and 200%, both languages - is a
// separate test on the search and genre strips and is not written yet.
//
// It cannot fail on the old tree, because the helper did not exist there. It
// pins the seam; the site tests are what catch the defect.
import 'package:drama_now/widgets/strip_height.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<double> _heightAt(WidgetTester t, double scale, double design) async {
  late double out;
  await t.pumpWidget(MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: Builder(builder: (context) {
        out = stripHeightFor(
          context: context,
          design: design,
          labelStyle: const TextStyle(fontSize: 14),
        );
        return const SizedBox.shrink();
      }),
    ),
  ));
  return out;
}

void main() {
  for (final design in [23.9, 26.1]) {
    testWidgets('design ${design}dp is a floor at 100%', (t) async {
      final h = await _heightAt(t, 1.0, design);
      expect(h, closeTo(design, 0.01),
          reason: 'the strip is $h high at 100% where it shipped at $design: '
              'the base layout moved');
    });

    testWidgets('design ${design}dp grows with the scale', (t) async {
      final h = await _heightAt(t, 2.0, design);
      // 14 px scaled to 28, in a 1.35 line box, plus 16 of chip padding.
      expect(h, closeTo(28 * 1.35 + 16, 0.01),
          reason: 'at 200% the strip is $h high; the label needs '
              '${28 * 1.35 + 16}');
      expect(h, greaterThan(design));
    });
  }
}
