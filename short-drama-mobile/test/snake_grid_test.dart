import 'package:drama_now/presentation/snake/snake_engine.dart';
import 'package:drama_now/presentation/snake/snake_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

/// The snake grid is variable by design: 17 columns, rows follow the height.
/// If Snake ever gets a leaderboard or an arena match, make the grid fixed and
/// letterbox the board instead.
void main() {
  const sizes = [
    Size(320, 568),
    Size(320, 544),
    Size(360, 640),
    Size(412, 892)
  ];
  for (final scale in [1.0, 2.0]) {
    for (final sz in sizes) {
      testWidgets(
          'snake grid fits the box ${sz.width.toInt()}x${sz.height.toInt()} at ${(scale * 100).toInt()}%',
          (t) async {
        SnakeScreen.animate = false;
        t.view.physicalSize = sz;
        t.view.devicePixelRatio = 1.0;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        await t.pumpWidget(ProviderScope(
            child: Sizer(
                builder: (_, __, ___) => MaterialApp(
                    builder: (c, w) => MediaQuery(
                        data: MediaQuery.of(c)
                            .copyWith(textScaler: TextScaler.linear(scale)),
                        child: w!),
                    home: const Scaffold(body: SnakeScreen(seed: 7))))));
        await t.pump(const Duration(milliseconds: 300));
        final fr = t.getRect(find.byType(AspectRatio).first);
        final cell = fr.width / 17;
        // The grid the board laid itself out at, not one predicted from the
        // screen: the board's box is what the chrome above and below leaves,
        // and inside the Games tab that is much less than the screen height.
        final rows = SnakeScreen.lastGrid.$1;
        // ignore: avoid_print
        print(
            'SNAKEGRID ${scale}x ${sz.width.toInt()}x${sz.height.toInt()} rows=$rows '
            'frame=${fr.width.toStringAsFixed(0)}x${fr.height.toStringAsFixed(0)} '
            'cell=${cell.toStringAsFixed(1)}');
        // Square cells, the frame hugs the grid, and nothing is under 14 dp.
        expect(fr.height / rows, closeTo(cell, 0.01));
        expect(cell, greaterThanOrEqualTo(14));
        expect(rows, inInclusiveRange(1, kSnakeMaxRows));
        // The board uses the width it has: a grid that shrank to fit a row
        // count read off the screen left a dead margin on both sides.
        final avail = sz.width - 26;
        expect(fr.width, greaterThanOrEqualTo(avail - 1),
            reason: 'the board is ${fr.width} wide in $avail of room');
        expect(t.takeException(), isNull);
      });
    }
  }
  test('swipe and joystick share one mapping, 45 degree boundary in pixels',
      () {
    expect(snakeDirFor(const Offset(20, 19)), SnakeDir.right);
    expect(snakeDirFor(const Offset(19, 20)), SnakeDir.down);
    expect(snakeDirFor(const Offset(-20, -19)), SnakeDir.left);
    expect(snakeDirFor(const Offset(-19, -20)), SnakeDir.up);
    expect(snakeDirFor(const Offset(15, 15)), SnakeDir.down);
  });
}
