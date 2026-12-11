// The strip height, pinned to frames rather than to the helper's own return.
//
// Numbers measured by the design lane on 0665affd at 320x568, dark theme, with
// Inter registered (Dec 7): 34.9 dp at 100%, 53.8 dp at 200%. The 23.9 and 26.1
// the sites asked for were the clipped strip, not the design: 34.9 is the fix.
//
// A value may only be re-pinned when it was verified against a frame at a named
// size and scale. A test pinned to whatever the code returns is a recording, and
// it stays green while the screen gets worse - which is how tonight's defects
// hid behind a green survey.
//
// The site-level acceptance - the tallest chip's ink inside the strip at
// 320x568, 100% and 200%, both languages - lives on the search and genre strips.
// This file pins the height those sites get.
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
  // The design values the sites ask for at 320x568: 4.2.h and 4.6.h, which are
  // 23.9 and 26.1 there. They are floors, not the answer.
  for (final design in [23.9, 26.1]) {
    testWidgets('320x568 100%: the strip is 34.9 dp (design ${design}dp)',
        (t) async {
      final h = await _heightAt(t, 1.0, design);
      expect(h, closeTo(34.9, 0.05),
          reason: 'the strip is $h high at 320x568 100% where the frame '
              'measured 34.9: either the label no longer fits one line or the '
              'design floor moved');
    });

    testWidgets('320x568 200%: the strip is 53.8 dp (design ${design}dp)',
        (t) async {
      final h = await _heightAt(t, 2.0, design);
      expect(h, closeTo(53.8, 0.05),
          reason: 'the strip is $h high at 320x568 200% where the frame '
              'measured 53.8: the label needs 14 sp scaled to 28 in a 1.35 '
              'line box plus 16 of chip padding');
    });
  }
}
