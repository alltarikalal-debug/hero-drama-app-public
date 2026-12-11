// Main's rule: the actions on a dialog are the one thing that must always be
// pressable. This measures whether the rectangle a button PAINTS is the
// rectangle that RECEIVES the tap, on the shared DialogBody, at 100% and 200%.
//
// A button whose paint rect and hit rect disagree is a defect on every dialog
// built on this body, not on the one dialog that moved - so it is measured
// here, on the body itself, rather than through any single screen.
import 'package:drama_now/widgets/dialog_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _mount(WidgetTester t, double scale) async {
  t.view.physicalSize = const Size(320, 568);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: Scaffold(
      body: DialogBody(
        title: const Text('A dialog'),
        content: Column(children: [
          for (var i = 0; i < 12; i++)
            const Text('a line of the body that has to scroll'),
        ]),
        actions: [
          TextButton(onPressed: () {}, child: const Text('Cancel')),
          ElevatedButton(onPressed: () {}, child: const Text('Do the thing')),
        ],
      ),
    ),
  ));
  await t.pumpAndSettle();
}

/// Whether the point [p] reaches the widget behind [finder].
bool _hits(WidgetTester t, Finder finder, Offset p) {
  final box = t.renderObject<RenderBox>(finder);
  final result = HitTestResult();
  t.binding.hitTestInView(result, p, t.view.viewId);
  return result.path.any((e) => identical(e.target, box));
}

void main() {
  for (final scale in <double>[1.0, 2.0]) {
    testWidgets('the actions paint where they are hit at ${scale}x', (t) async {
      await _mount(t, scale);
      final finders = <String, Finder>{
        'Cancel': find.widgetWithText(TextButton, 'Cancel'),
        'Do the thing': find.widgetWithText(ElevatedButton, 'Do the thing'),
      };
      for (final label in finders.keys) {
        final finder = finders[label]!;
        expect(finder, findsOneWidget, reason: 'no button for $label');
        final r = t.getRect(finder);
        final points = <String, Offset>{
          'top': Offset(r.center.dx, r.top + 2),
          'upper': Offset(r.center.dx, r.top + r.height * 0.25),
          'center': r.center,
          'lower': Offset(r.center.dx, r.top + r.height * 0.75),
          'bottom': Offset(r.center.dx, r.bottom - 2),
        };
        for (final e in points.entries) {
          expect(_hits(t, finder, e.value), isTrue,
              reason: '"$label" paints at $r but a tap at its ${e.key} '
                  '(${e.value}) does not reach it');
        }
      }
    });
  }
}
