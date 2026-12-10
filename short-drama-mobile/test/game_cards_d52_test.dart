import 'dart:async';
// The two game-over cards and the snake ready hint.
//
// What this pins, and why it is a test rather than a frame in the register:
// the match-3 card used to be a child of the board's Stack, so it was
// board-sized. At 200% its text clipped and Play again measured
// 74.4,634.6..245.6,682.6 on a 568 dp screen - 114 dp below the bottom edge,
// with the only action on the card gone. A frame proves that once; these
// assertions prove it on every run.
//
// The level-and-score line is pinned the same way. It used to be one Text
// joined by "·", and at 200% it wrapped and left the interpunct hanging at the
// end of "Level 1" with nothing after it. It is two nodes now, and the line
// count is asserted rather than the string: a future edit that joins them
// fails here instead of shipping.

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/match3/match3_screen.dart';
import 'package:drama_now/presentation/snake/snake_screen.dart';
import 'package:drama_now/services/snake/snake_repository.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

Widget _app(Widget child,
    {required Size size, required double scale, required String code}) {
  return ProviderScope(
    child: Sizer(
      builder: (_, __, ___) => MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          locale: Locale(code),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, c) {
            ZT.sync(context);
            return c!;
          },
          home: Scaffold(body: child),
        ),
      ),
    ),
  );
}

Future<void> _settle(WidgetTester t, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 40));
  }
}

/// How many lines this Text actually paints. The width is the width the text
/// really got, so a wrapped node reports 2 instead of hiding behind an
/// ellipsis, and a node that shrink-wrapped to one line cannot fake a wrap.
int _lines(WidgetTester t, Finder f, double scale) {
  final rect = t.getRect(f);
  final w = t.widget<Text>(f);
  final tp = TextPainter(
    text: TextSpan(text: w.data, style: w.style),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.linear(scale),
    textAlign: w.textAlign ?? TextAlign.start,
  )..layout(maxWidth: rect.width);
  return tp.computeLineMetrics().length;
}

void _expectNoSeparator(Finder card) {
  for (final e
      in find.descendant(of: card, matching: find.byType(Text)).evaluate()) {
    final d = (e.widget as Text).data ?? '';
    expect(d.contains('·'), isFalse,
        reason: 'a separator is in the card, and it dangles when the line '
            'wraps: "$d"');
  }
}


/// Every semantics label currently in the tree.
List<String> _labels(WidgetTester t) {
  final out = <String>[];
  void walk(SemanticsNode n) {
    final d = n.getSemanticsData();
    if (d.label.isNotEmpty) out.add(d.label);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(t.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadRenderFonts();
  });

  for (final h in [568.0, 544.0]) {
    for (final scale in [1.0, 2.0]) {
      for (final code in ['en', 'zh']) {
        testWidgets(
            'match3 result card, $code $scale x ${h.toInt()}', (t) async {
          SharedPreferences.setMockInitialValues(<String, Object>{});
          final sem = t.ensureSemantics();
          final size = Size(320, h);
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1.0;
          await t.pumpWidget(_app(const Match3Screen(seed: 7, startMoves: 1),
              size: size, scale: scale, code: code));
          await _settle(t);

          final board = t.getRect(find.byType(AspectRatio).first);
          const cols = 8, rows = 9;
          Offset cell(int r, int c) => Offset(
              board.left + (c + 0.5) * board.width / cols,
              board.top + (r + 0.5) * board.height / rows);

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
                over = find
                    .byKey(const Key('match3_play_again'))
                    .evaluate()
                    .isNotEmpty;
              }
            }
          }
          expect(over, isTrue, reason: 'the run never reached game over');
          await _settle(t, 20);

          final card = find.byKey(const Key('match3_over_card'));
          expect(card, findsOneWidget);
          expect(t.getRect(card), Rect.fromLTWH(0, 0, size.width, size.height),
              reason: 'the card must be the screen, not the board');

          final act = t.getRect(find.byKey(const Key('match3_play_again')));
          expect(
              act.left >= 0 &&
                  act.right <= size.width &&
                  act.top >= 0 &&
                  act.bottom <= size.height,
              isTrue,
              reason: 'Play again is off the screen at $scale x ${h.toInt()}: '
                  '$act');

          _expectNoSeparator(card);

          for (final k in ['match3_over_level', 'match3_over_score']) {
            final f = find.byKey(Key(k));
            expect(f, findsOneWidget, reason: '$k is not its own node');
            expect(_lines(t, f, scale), 1,
                reason: '$k wraps at $scale in $code');
          }

          // G3: the covered tree leaves the semantics tree with the card.
          final labels = _labels(t);
          expect(
              labels.any((l) =>
                  l.contains('Out of moves') || l.contains('步数用完')),
              isTrue,
              reason: 'the card itself must still be reachable: $labels');
          for (final covered in ['SCORE', 'MOVES', 'Today', 'Goal', 'Best']) {
            expect(labels.any((l) => l.contains(covered)), isFalse,
                reason: 'the card covers $covered but a screen reader can still '
                    'reach it: $labels');
          }
          sem.dispose();
        });
      }
    }
  }

  for (final code in ['en', 'zh']) {
    testWidgets('snake ready hint is one line at 200%, $code', (t) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      const size = Size(320, 568);
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1.0;
      await t.pumpWidget(_app(const SnakeScreen(seed: 7),
          size: size, scale: 2.0, code: code));
      await _settle(t);

      expect(find.byKey(const Key('snake_ready_pill')), findsOneWidget);
      // "or use the joystick" is gone: the pad is the only control.
      expect(
          find.textContaining(code == 'zh' ? '摇杆' : 'joystick'), findsNothing);

      final label = find.text(code == 'zh' ? '滑动开始' : 'Swipe to start');
      expect(label, findsOneWidget);
      expect(_lines(t, label, 2.0), 1,
          reason: 'the hint wraps at 200% in $code');
    });
  }

  // The snake card joins nothing with a separator either, and its score line
  // has to stay one node: this is the latent half of the match-3 defect.
  testWidgets('snake result card carries no separator at 200%', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final sem = t.ensureSemantics();
    const size = Size(320, 568);
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    await t.pumpWidget(_app(const SnakeScreen(seed: 7),
        size: size, scale: 2.0, code: 'en'));
    await _settle(t);

    await t.drag(find.byType(SnakeScreen), const Offset(80, 0));
    await _settle(t, 6);
    var over = false;
    for (var i = 0; i < 600 && !over; i++) {
      await t.pump(const Duration(milliseconds: 60));
      over = find.byKey(const Key('snake_play_again')).evaluate().isNotEmpty;
    }
    expect(over, isTrue, reason: 'the snake run never reached game over');
    await _settle(t, 30);
    // The round now pays from the local ledger and reports the score behind it
    // under a bound, so there is a real timer in flight when the card appears.
    // Drain it here: a timer still pending at teardown fails the test with
    // "A Timer is still pending even after the widget tree was disposed", which
    // reads like a card defect and is not one.
    await t.pump(const Duration(seconds: 30));

    final card = find.byKey(const Key('snake_over_card'));
    expect(card, findsOneWidget);
    _expectNoSeparator(card);
    final score =
        find.descendant(of: card, matching: find.textContaining('Score'));
    expect(score, findsOneWidget);
    expect(_lines(t, score, 2.0), 1);

    final labels = _labels(t);
    expect(labels.any((l) => l.contains('Game over')), isTrue,
        reason: 'the card itself must still be reachable: $labels');
    for (final covered in ['SCORE', 'Today', 'Game board', 'Pause', 'Close game']) {
      expect(labels.any((l) => l.contains(covered)), isFalse,
          reason: 'the card covers $covered but a screen reader can still reach '
              'it: $labels');
    }
    sem.dispose();
  });

  // Main, 15:25: when the row runs out of width the ambient fact goes and the
  // live one stays, so above 1.5x the subtitle is the level alone. At 1x both
  // facts stay, as two nodes, never one string joined with a dot.
  for (final scale in [1.0, 2.0]) {
    for (final code in ['en', 'zh']) {
      testWidgets('snake chrome subtitle, $code x$scale', (t) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        const size = Size(320, 568);
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1.0;
        await t.pumpWidget(_app(const SnakeScreen(seed: 7),
            size: size, scale: scale, code: code));
        await _settle(t);

        final level = find.text(code == 'zh' ? '第1关' : 'Lv 1');
        expect(level, findsOneWidget, reason: 'the row must still say the level');
        expect(_lines(t, level, scale), 1);

        final event = find.text(code == 'zh' ? '节日' : 'FESTIVE');
        if (scale >= 1.5) {
          expect(event, findsNothing,
              reason: 'the ambient fact must leave the row above 1.5x');
        } else {
          expect(event, findsOneWidget);
          expect(_lines(t, event, scale), 1);
        }

        for (final e in find.byType(Text).evaluate()) {
          final d = (e.widget as Text).data ?? '';
          expect(d.contains('·'), isFalse,
              reason: 'a separator in the chrome: "$d"');
        }
      });
    }
  }

  // The reward must never be the reason a player cannot start the next game.
  //
  // Before this, _gameOver awaited the score route with no bound and Play again
  // was built with onPressed: null while it waited, so a request that never
  // answered left the card on "Counting your reward..." with a dead button -
  // forever, on a bad connection, which this app ships into.
  group('snake over card resolves without the score route', () {
    testWidgets('Play again is live as soon as the card appears', (t) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      const size = Size(320, 568);
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1.0;
      await t.pumpWidget(
          _app(const SnakeScreen(seed: 7), size: size, scale: 1.0, code: 'en'));
      await _settle(t);
      expect(await _driveSnakeToOver(t), isTrue,
          reason: 'the run never reached game over');

      final again = find.byKey(const Key('snake_play_again'));
      expect(again, findsOneWidget);
      expect(t.widget<FilledButton>(again).onPressed, isNotNull,
          reason: 'Play again is dead in the over state');
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.gameCountingReward), findsNothing,
          reason: 'the card is still waiting on the route');
      expect(find.byKey(const Key('snake_over_card')), findsOneWidget);
      // The report is bounded, so its timer is real: run it out or the test
      // ends with a pending timer. That it fires at all is the bound.
      await t.pump(kGameSubmitBound + const Duration(seconds: 1));
    });

    testWidgets('the card resolves when the repository never answers',
        (t) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final previous = SnakeRepository.instance;
      addTearDown(() => SnakeRepository.instance = previous);
      SnakeRepository.instance = _HangingSnakeRepository();

      const size = Size(320, 568);
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1.0;
      await t.pumpWidget(
          _app(const SnakeScreen(seed: 7), size: size, scale: 1.0, code: 'en'));
      await _settle(t);
      expect(await _driveSnakeToOver(t), isTrue,
          reason: 'the run never reached game over');

      final again = find.byKey(const Key('snake_play_again'));
      expect(t.widget<FilledButton>(again).onPressed, isNotNull,
          reason: 'a route that never answers disabled Play again');
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.gameCountingReward), findsNothing,
          reason: 'the card waited on a route that never answers');
      // The route never answers, so only the bound can end the report. Pump
      // past it: the card must already have resolved, and this must not throw.
      await t.pump(kGameSubmitBound + const Duration(seconds: 1));
      expect(t.widget<FilledButton>(again).onPressed, isNotNull,
          reason: 'the bound ending the report disabled Play again');
    });
  });
}

/// A repository whose score route never answers, and which never pays locally:
/// the ledger read is the only thing that can resolve the card.
class _HangingSnakeRepository extends SnakeRepository {
  _HangingSnakeRepository() : super.forTest();

  @override
  Future<SnakeReward> submit(int score, int durationMs,
          {String game = 'snake', bool payLocallyOnFailure = true}) =>
      Completer<SnakeReward>().future;
}

/// Starts a round and holds the dragon against the top wall until it dies.
Future<bool> _driveSnakeToOver(WidgetTester t) async {
  final pad = find.byKey(const Key('snake_joystick'));
  await t.drag(pad, const Offset(0, -60));
  await t.pump(const Duration(milliseconds: 60));
  for (var i = 0; i < 900; i++) {
    await t.pump(const Duration(milliseconds: 16));
    if (find.byKey(const Key('snake_over_card')).evaluate().isNotEmpty) {
      return true;
    }
    if (i % 12 == 0) await t.drag(pad, const Offset(0, -60));
  }
  return false;
}
