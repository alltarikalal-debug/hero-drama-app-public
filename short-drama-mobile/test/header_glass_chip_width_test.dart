// The header chips are laid out inside a Row, which hands its non-flex
// children an unbounded width. A chip with no explicit width must size to its
// content there rather than asking its Stack to expand into infinity, which is
// what threw "BoxConstraints forces an infinite width" during performLayout on
// the emulator. The day-streak chip is the reachable case: it appears in the
// header as soon as the viewer has a streak.
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/header_glass_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: Row(children: [const Spacer(), child]),
        ),
      ),
    );

void main() {
  testWidgets('a width-less chip in an unbounded Row lays out at a finite width',
      (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(_host(HeaderGlassChip(
      isDark: true,
      height: 24.5,
      borderRadius: BorderRadius.circular(12),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: const Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.local_fire_department_rounded, size: 12),
        SizedBox(width: 4),
        Text('7'),
      ]),
    )));
    expect(t.takeException(), isNull,
        reason: 'the chip threw while laying out in a Row');
    final size = t.getSize(find.byType(HeaderGlassChip));
    expect(size.width.isFinite, isTrue);
    expect(size.width, greaterThan(0));
    expect(size.height, closeTo(24.5, 0.01));
  });

  testWidgets('an explicit width is still honoured exactly', (t) async {
    await t.pumpWidget(_host(HeaderGlassChip(
      isDark: true,
      height: 24.5,
      width: 96,
      borderRadius: BorderRadius.circular(12),
      child: const Text('x'),
    )));
    expect(t.takeException(), isNull);
    expect(t.getSize(find.byType(HeaderGlassChip)).width, closeTo(96, 0.01));
  });
}
