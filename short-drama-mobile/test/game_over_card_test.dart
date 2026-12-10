import 'dart:io';
import 'dart:ui' as ui;
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/match3/match3_screen.dart';
import 'package:drama_now/presentation/snake/snake_screen.dart';
import 'package:drama_now/services/snake/snake_repository.dart';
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

void cardFits(WidgetTester t, Key key, {Key? cardKey}) {
  final r = t.getRect(find.byKey(key));
  expect(r.left >= 0 && r.right <= 360, isTrue, reason: 'button $r is clipped horizontally');
  expect(r.top >= 0 && r.bottom <= 740, isTrue, reason: 'button $r is clipped vertically');
  // It also has to sit inside the card itself, not below the fold. 153 moved
  // the button out of the card's scrollable text and pinned it to the card's
  // bottom, so the card is what it must fit inside, not the scroll view.
  if (cardKey != null) {
    final card = t.getRect(find.byKey(cardKey));
    expect(r.top >= card.top && r.bottom <= card.bottom, isTrue,
        reason: 'button $r is outside the card $card');
  } else {
    final vp = t.getRect(find.byType(SingleChildScrollView));
    expect(r.top >= vp.top && r.bottom <= vp.bottom, isTrue,
        reason: 'button $r is outside the card viewport $vp');
  }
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
    cardFits(t, const Key('snake_play_again'), cardKey: const Key('snake_over_card'));
    // The round pays from the local ledger and reports behind it under a
    // bound, so a real timer is in flight when the card appears. Drain it:
    // a timer pending at teardown fails with "A Timer is still pending even
    // after the widget tree was disposed", which reads like a card defect
    // and is not one.
    await t.pump(kGameSubmitBound + const Duration(seconds: 1));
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
    // After a9 the card is the screen, not a child of the board, so "inside
    // the card's scroll view" is a world that no longer exists: the button
    // is pinned to the screen's bottom edge. The invariant is both halves -
    // the card is the screen and the button is inside the screen - which
    // still fails if the card goes back inside the board.
    final card = t.getRect(find.byKey(const Key('match3_over_card')));
    expect(card, const Rect.fromLTWH(0, 0, 360, 740),
        reason: 'the card must be the screen, not the board: $card');
    final btn = t.getRect(find.byKey(const Key('match3_play_again')));
    expect(
        btn.left >= 0 &&
            btn.right <= 360 &&
            btn.top >= 0 &&
            btn.bottom <= 740,
        isTrue,
        reason: 'Play again $btn is outside the screen');
    await t.pump(kGameSubmitBound + const Duration(seconds: 1));

  });

  // 153: at 320x568 the card's column needed 250 dp in a 221.6 dp band and the
  // scroll view cut the play-again button through. The button is pinned below
  // the text now, and the card covers the screen instead of the board.
  for (final locale in const [Locale('en'), Locale('zh')]) {
    testWidgets('snake play-again is whole on 320x568 (${locale.languageCode})',
        (t) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: SnakeScreen()),
      ));
      await t.pump(const Duration(milliseconds: 100));
      await t.drag(find.byType(SnakeScreen), const Offset(80, 0));
      await t.pump(const Duration(milliseconds: 60));
      var over = false;
      for (var i = 0; i < 500 && !over; i++) {
        await t.pump(const Duration(milliseconds: 60));
        over = find.byKey(const Key('snake_play_again')).evaluate().isNotEmpty;
      }
      expect(over, isTrue, reason: 'snake never reached game over');
      for (var i = 0; i < 70; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      t.takeException();

      final card = t.getRect(find.byKey(const Key('snake_over_card')));
      final button = t.getRect(find.byKey(const Key('snake_play_again')));
      // ignore: avoid_print
      print('SNAKE ${locale.languageCode} card=${card.bottom.toStringAsFixed(1)} '
          'button=${button.top.toStringAsFixed(1)}-${button.bottom.toStringAsFixed(1)} '
          'screen=568');
      expect(button.bottom, lessThanOrEqualTo(568),
          reason: 'the button runs off the 320x568 screen');
      expect(button.bottom, lessThanOrEqualTo(card.bottom),
          reason: 'the button is cut by the card: button bottom '
              '${button.bottom}, card bottom ${card.bottom}');
      expect(button.top, greaterThanOrEqualTo(card.top),
          reason: 'the button starts above the card');
      // Same drain as above: the bounded submit leaves a real timer, and a
      // timer pending at teardown fails the test with a message that reads
      // like a card defect.
      await t.pump(kGameSubmitBound + const Duration(seconds: 1));
    });
  }
}
