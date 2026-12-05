import 'package:drama_now/presentation/snake/snake_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

/// The snake grid is variable by design: 17 columns, rows follow the height.
/// If Snake ever gets a leaderboard or an arena match, make the grid fixed and
/// letterbox the board instead.
void main() {
  const sizes = [Size(320, 568), Size(320, 544), Size(360, 640), Size(412, 892)];
  for (final sz in sizes) {
    testWidgets('snake grid fits the box ${sz.width.toInt()}x${sz.height.toInt()}',
        (t) async {
      SnakeScreen.animate = false;
      t.view.physicalSize = sz;
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(ProviderScope(
          child: Sizer(
              builder: (_, __, ___) => const MaterialApp(
                  home: Scaffold(body: SnakeScreen(seed: 7))))));
      await t.pump(const Duration(milliseconds: 300));
      final fr = t.getRect(find.byType(AspectRatio).first);
      final cell = fr.width / 17;
      final rows = snakeRowsFor(sz.width, sz.height, 0);
      // ignore: avoid_print
      print('SNAKEGRID ${sz.width.toInt()}x${sz.height.toInt()} rows=$rows '
          'frame=${fr.width.toStringAsFixed(0)}x${fr.height.toStringAsFixed(0)} '
          'cell=${cell.toStringAsFixed(1)}');
      // Square cells, the frame hugs the grid, and nothing is under 14 dp.
      expect(fr.height / rows, closeTo(cell, 0.01));
      expect(cell, greaterThanOrEqualTo(14));
      expect(rows, inInclusiveRange(kSnakeMinRows, kSnakeMaxRows));
      expect(t.takeException(), isNull);
    });
  }
}
