// ignore_for_file: avoid_print
// The Snake / Match-3 toggle never breaks its labels.
//
// On the device at 320 dp "Match-3" wrapped inside the pill and the "3" was cut
// off by the bottom edge (run 47950363970, owner report 02:30). SegmentedButton
// gives both segments the same width, the average of what the labels want, so
// the longer label is the one that runs out of room.
//
// The claim tested here is the one a person sees: at 1.0 and at 2.0 text scale
// neither label is ever taller than one line, neither is painted outside the
// control, and the label is painted at the size the scale asks for.
//
// The widths are the real ones: the hub gives the control the screen width
// minus 48, so 272 dp on the narrowest phone this ships to and 320 dp on a
// wider one. A 170 dp control is not a case that exists any more, and at 2.0 it
// is unsatisfiable by construction: "Match-3" needs 197 px at its true size, so
// a 170 px pill could only hold it by shrinking it, which is the defect.
import 'package:drama_now/presentation/games/games_hub.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester t, double width, double scale) async {
  t.view.physicalSize = const Size(320, 640);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: GamesModeToggle(value: 0, onChanged: (_) {}),
          ),
        ),
      ),
    ),
  ));
  await t.pump();
}

/// The height of one line of the same label at this scale, measured with room
/// to spare so it cannot wrap.
Future<double> _oneLineHeight(
    WidgetTester t, String text, double scale) async {
  await t.pumpWidget(MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: Scaffold(
        body: Center(
          child: SizedBox(
            width: 1000,
            child: Align(
              alignment: Alignment.centerLeft,
              child: GamesModeToggle.label(text),
            ),
          ),
        ),
      ),
    ),
  ));
  await t.pump();
  return t.getSize(find.text(text)).height;
}

void main() {
  // The label is never pinned: at 2.0 it is painted at least 1.8 times as tall
  // as at 1.0. A FittedBox passed "one line, inside the pill" at 12.4 px at 1.0
  // and 14.0 px at 2.0, which is a cap with the look of scaling - the user who
  // turned the text up because they cannot read 12 px got 13% more text.
  testWidgets('the label is painted at the size the scale asks for', (t) async {
    final heights = <double, double>{};
    for (final scale in [1.0, 2.0]) {
      await _pump(t, 320, scale);
      heights[scale] = t.getRect(find.text('Match-3')).height;
    }
    print('TOGGLE painted height 1.0x=${heights[1.0]} 2.0x=${heights[2.0]}');
    expect(heights[2.0]!, greaterThanOrEqualTo(heights[1.0]! * 1.8),
        reason: 'the label is ${heights[1.0]} tall at 1.0 and '
            '${heights[2.0]} at 2.0: the scale is being capped, not honoured');
  });

  for (final scale in [1.0, 2.0]) {
    for (final width in [272.0, 320.0]) {
      testWidgets('labels stay on one line at ${scale}x in ${width}dp',
          (t) async {
        final oneLine = <String, double>{
          'Snake': await _oneLineHeight(t, 'Snake', scale),
          'Match-3': await _oneLineHeight(t, 'Match-3', scale),
        };
        await _pump(t, width, scale);
        final toggle = t.getRect(find.byKey(const Key('games_toggle')));
        final failures = <String>[];
        for (final entry in oneLine.entries) {
          final finder = find.text(entry.key);
          expect(finder, findsOneWidget,
              reason: '${entry.key} is not drawn at all');
          final rect = t.getRect(finder);
          print('TOGGLE ${scale}x ${width}dp ${entry.key} '
              'rect=$rect oneLine=${entry.value}');
          if (rect.height > entry.value + 0.5) {
            failures.add('${entry.key} is ${rect.height} tall against one line '
                'of ${entry.value}: it wrapped');
          }
          if (!toggle.contains(rect.topLeft) ||
              !toggle.contains(rect.bottomRight - const Offset(0.5, 0.5))) {
            failures.add('${entry.key} at $rect is painted outside the toggle '
                '$toggle');
          }
        }
        expect(failures, isEmpty, reason: failures.join('; '));
      });
    }
  }
}
