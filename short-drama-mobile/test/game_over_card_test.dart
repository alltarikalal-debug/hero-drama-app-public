import 'dart:io';
import 'dart:ui' as ui;
import 'package:drama_now/presentation/match3/match3_screen.dart';
import 'package:drama_now/presentation/snake/snake_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The reward card is the last thing a player sees, on the smallest phone we
/// support, so it has to fit a 360 px wide screen: score, coins line and the
/// play-again button all inside the viewport, no clipping, no overflow error.
Future<void> shot(WidgetTester t, GlobalKey k, String path) async {
  await t.runAsync(() async {
    final b = k.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(d!.buffer.asUint8List());
  });
}

void phone(WidgetTester t) {
  t.view.physicalSize = const Size(360, 740);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

void cardFits(WidgetTester t, Key key) {
  final r = t.getRect(find.byKey(key));
  expect(r.left >= 0 && r.right <= 360, isTrue, reason: 'button $r is clipped horizontally');
  expect(r.top >= 0 && r.bottom <= 740, isTrue, reason: 'button $r is clipped vertically');
  // It also has to sit inside the card's own viewport, not below the fold.
  final vp = t.getRect(find.byType(SingleChildScrollView));
  expect(r.top >= vp.top && r.bottom <= vp.bottom, isTrue, reason: 'button $r is outside the card viewport $vp');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('snake reward card renders on a 360 px screen', (t) async {
    phone(t);
    final k = GlobalKey();
    await t.pumpWidget(MaterialApp(home: Scaffold(body: RepaintBoundary(key: k, child: const SnakeScreen()))));
    await t.pump(const Duration(milliseconds: 100));
    // A tap no longer starts a run (it waits for the first steer): swipe right
    // on the board, then the snake runs into the wall.
    await t.drag(find.byType(SnakeScreen), const Offset(80, 0));
    await t.pump(const Duration(milliseconds: 60));
    expect(find.textContaining('Swipe or use'), findsNothing, reason: 'the swipe did not start the game');
    var over = false;
    for (var i = 0; i < 500 && !over; i++) {
      await t.pump(const Duration(milliseconds: 60));
      over = find.byKey(const Key('snake_play_again')).evaluate().isNotEmpty;
    }
    expect(over, isTrue, reason: 'snake never reached game over');
    // The card fades in over 750 ms of frames; the snake ticker clamps each
    // frame to 60 ms, so pump frames rather than one long jump.
    for (var i = 0; i < 70; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    await shot(t, k, '/tmp/shot_snake_over_360.png');
    expect(t.takeException(), isNull);
    expect(find.byKey(const Key('snake_play_again')), findsOneWidget);
    cardFits(t, const Key('snake_play_again'));
  });

  testWidgets('match3 reward card renders on a 360 px screen', (t) async {
    phone(t);
    final k = GlobalKey();
    // One move in the budget: the first legal swap ends the game.
    await t.pumpWidget(MaterialApp(home: Scaffold(body: RepaintBoundary(key: k, child: const Match3Screen(startMoves: 1)))));
    await t.pump(const Duration(milliseconds: 300));
    final board = t.getRect(find.byType(AspectRatio));
    expect(board.width > 0 && board.height > 0, isTrue);
    const cols = 8, rows = 9;
    Offset cell(int r, int c) => Offset(board.left + (c + 0.5) * board.width / cols, board.top + (r + 0.5) * board.height / rows);
    var over = false;
    for (var r = 0; r < rows && !over; r++) {
      for (var c = 0; c < cols && !over; c++) {
        await t.tapAt(cell(r, c));
        await t.pump(const Duration(milliseconds: 60));
        if (c + 1 < cols) {
          await t.tapAt(cell(r, c + 1));
        } else if (r + 1 < rows) {
          await t.tapAt(cell(r + 1, c));
        } else {
          continue;
        }
        for (var i = 0; i < 15 && !over; i++) {
          await t.pump(const Duration(milliseconds: 120));
          over = find.byKey(const Key('match3_play_again')).evaluate().isNotEmpty;
        }
      }
    }
    expect(over, isTrue, reason: 'match3 never reached game over');
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    await shot(t, k, '/tmp/shot_match3_over_360.png');
    expect(t.takeException(), isNull);
    expect(find.byKey(const Key('match3_play_again')), findsOneWidget);
    cardFits(t, const Key('match3_play_again'));

  });
}
