// ignore_for_file: avoid_print
// The board is read where the player actually gets it: inside the Games tab.
//
// The grid used to be counted from the screen height, which knows nothing about
// the shell's tab bar or the toggle band the hub takes out of the board's slot.
// At 320x640 in the hub the cells came out at 13.89 dp - under the 14 dp floor
// snake_grid_test asserts when the screen is pumped on its own, which is why
// that test never caught it. The floor is the floor inside the hub too.
import 'package:drama_now/presentation/games/games_hub.dart';
import 'package:drama_now/presentation/snake/snake_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
    for (final sz in [const Size(320, 640), const Size(320, 568)]) {
      testWidgets(
          'board cells in the hub ${sz.width.toInt()}x${sz.height.toInt()} at '
          '${(scale * 100).toInt()}%', (t) async {
        SnakeScreen.animate = false;
        t.view.physicalSize = sz;
        t.view.devicePixelRatio = 1.0;
        addTearDown(t.view.reset);
        await t.pumpWidget(ProviderScope(
            child: Sizer(
                builder: (_, __, ___) => MaterialApp(
                    builder: (c, w) => MediaQuery(
                        data: MediaQuery.of(c)
                            .copyWith(textScaler: TextScaler.linear(scale)),
                        child: w!),
                    home: const Scaffold(body: GamesHub())))));
        await t.pump(const Duration(milliseconds: 300));
        final board = t.getRect(
            find.bySemanticsLabel('Game board, swipe to steer').first);
        // The frame hugs a 17-wide grid, so the cell is the width over 17 and
        // the row count falls out of the aspect. No other number is needed to
        // say what a player can read.
        final cell = board.width / 17;
        final rows = 17 * board.height / board.width;
        print('HUBGRID ${scale}x ${sz.width.toInt()}x${sz.height.toInt()} '
            'board=${board.width.toStringAsFixed(1)}x'
            '${board.height.toStringAsFixed(1)} '
            'cell=${cell.toStringAsFixed(2)} rows=${rows.toStringAsFixed(2)}');
        expect(cell, greaterThanOrEqualTo(14.0),
            reason: 'the board draws ${cell.toStringAsFixed(2)} dp cells in the '
                'hub at ${sz.width.toInt()}x${sz.height.toInt()}: under the '
                '14 dp floor, so the row count has to come down');
        // The frame is a whole number of rows: no dead border on two sides.
        expect((rows - rows.round()).abs(), lessThan(0.2),
            reason: 'the frame is ${rows.toStringAsFixed(2)} rows tall, so it '
                'does not hug the grid');
        expect(rows.round(), greaterThanOrEqualTo(6));
        expect(t.takeException(), isNull);
      });
    }
  }
}
