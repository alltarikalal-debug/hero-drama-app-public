// The result card's three must-see facts - the outcome, the coins and the way
// out - are above the fold in every cell of the layout matrix: 320x568 and
// 360x640, at 100% and 200% text, in both languages. Eight cells, one test.
//
// Why this could not ship until now: the card only shows the coins after the
// round settles, so the test has to run a settle, and the settle's coin door
// and per-round marker live in whatever SharedPreferences instance the screen
// opens for itself. Cell two in the same process then arrives with the round
// already paid and renders "+0 coins", which is a different card. The credit
// callback is the widget's own seam (arena_match_screen's `credit`), so the
// coins are the widget's inputs here rather than the ledger's state, and the
// store is reset per cell.
import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/core/zt.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/arena/arena_duel_stage.dart';
import 'package:drama_now/presentation/arena/arena_match_screen.dart';
import 'package:drama_now/services/arena/arena_watch_clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kCoins = 128;
const _kCeiling = 2400;
const _kSpent = 500;

void main() {
  setUp(() {
    ArenaDuelStage.animate = false;
    HeroConfig.apply({'arena': {'episodesPerRound': 3}});
  });
  tearDown(() {
    ArenaDuelStage.animate = true;
    ZT.code = 'en';
    HeroConfig.apply(null);
  });

  for (final size in const [Size(320, 568), Size(360, 640)]) {
    for (final scale in const [1.0, 2.0]) {
      for (final lang in const ['en', 'zh']) {
        final tag = '${size.width.toInt()}x${size.height.toInt()} '
            '${scale.toStringAsFixed(0)}x $lang';
        testWidgets('result card above the fold: $tag', (t) async {
          // A fresh store per cell: the round marker and the ladder base are
          // per-device state, and a cell that inherits them is not a cell.
          SharedPreferences.setMockInitialValues(<String, Object>{});
          // The watch clock is a process singleton with in-memory round
          // counters. Without this, cell one settles the round and cell two
          // opens with the round's views already counted: its card paid "+0
          // coins" and every cell after the first failed on a number that had
          // nothing to do with layout. Its own test seam clears both.
          await ArenaWatchClock.instance.resetForTest();
          ZT.code = lang;
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1.0;
          addTearDown(t.view.reset);

          await ArenaWatchClock.instance.ensureLoaded();
          final now = DateTime(2026, 12, 9, 20);
          ArenaWatchClock.clock = () => now;
          for (var i = 0; i < 3; i++) {
            ArenaWatchClock.instance.onEpisodeComplete(
                episodeId: 'ep$i',
                seriesId: 's1',
                runtimeSeconds: 75,
                playedSeconds: 75);
          }

          await t.pumpWidget(MediaQuery(
            data: MediaQueryData(
                size: size, textScaler: TextScaler.linear(scale)),
            // The zh cells need a zh tree, not just ZT.code: the screen reads
            // its copy from AppLocalizations now, and a tree without the app's
            // delegates resolves to English and would have measured an English
            // card under a Chinese heading.
            child: MaterialApp(
                locale: Locale(lang),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: ArenaMatchScreen(
                    opponentName: 'Frost',
                    opponentPower: 168,
                    round: 1,
                    modeTitle: 'Challenge',
                    modeId: 'challenge',
                    credit: _fixedCredit)),
          ));
          // The round runs on its own clock; the result overlay is what ends
          // it. No tap: at 320x568 the pinned CTA sits below the fold, so a
          // tap aimed at it misses and the test would be measuring a screen
          // that never finished.
          final result = find.byKey(const ValueKey('arena-result'));
          for (var i = 0; i < 80 && result.evaluate().isEmpty; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          // The overlay arms its Back button after two seconds; the label and
          // the box are laid out from the first frame, so this only makes the
          // capture match what a viewer sees.
          await t.pump(const Duration(seconds: 3));

          final err = t.takeException();
          expect(err, isNull, reason: '$tag threw during the round: $err');

          final card = find.byKey(const ValueKey('arena-result'));
          expect(card, findsOneWidget, reason: '$tag: no result card');

          // The card must show the coins, not an unsettled card that happens
          // to be short. This is the assertion that makes the layout one
          // meaningful: without it a card with no payout passes by being
          // smaller.
          final coins = find.byKey(const ValueKey('arena-result-coins'));
          expect(coins, findsOneWidget,
              reason: '$tag: the card never settled, so the coins are missing '
                  'and the layout measured is not the shipping one');
          expect(
              find.text(lang == 'zh' ? '+$_kCoins 金币' : '+$_kCoins coins'),
              findsOneWidget,
              reason: '$tag: the payout is not the widget credit input');

          final back = find.byKey(const ValueKey('arena-result-back'));
          expect(back, findsOneWidget, reason: '$tag: no way out on the card');

          final outcome = lang == 'zh'
              ? ['胜利', '失败', '平局']
              : ['VICTORY', 'DEFEAT', 'DRAW'];
          final word = outcome
              .map((w) => find.text(w))
              .firstWhere((f) => f.evaluate().isNotEmpty,
                  orElse: () => find.text('<none>'));
          expect(word, isNot(find.text('<none>')),
              reason: '$tag: no outcome word on the card');

          final heights = <String, Rect>{
            'outcome': t.getRect(word),
            'coins': t.getRect(coins),
            'back': t.getRect(back),
          };
          final report = heights.entries
              .map((e) => '${e.key} y${e.value.top.toStringAsFixed(1)}..'
                  '${e.value.bottom.toStringAsFixed(1)}')
              .join(', ');
          // Two ways a must-see fact stops being seen, and the first one is
          // the one a screen-bounds check misses: content inside the card's
          // scroll area can sit BEHIND the pinned Back button while still
          // being inside the viewport. Measured on 2026-12-09 at 320x568 200%
          // zh with the coins moved below the pot line: the coins laid out at
          // y448.5..550.5 over a Back button at y502.5..548.5, and a
          // bottom<=568 assertion passed it. The rule is no overlap with the
          // way out, plus inside the screen.
          final ctaTop = heights['back']!.top;
          for (final e in heights.entries) {
            expect(e.value.top, greaterThanOrEqualTo(-0.5),
                reason: '$tag: ${e.key} starts above the screen ($report)');
            expect(e.value.bottom, lessThanOrEqualTo(size.height + 0.5),
                reason: '$tag: ${e.key} is below the fold - the viewer has to '
                    'scroll to see it ($report, viewport '
                    '${size.height.toInt()})');
            if (e.key == 'back') continue;
            expect(e.value.bottom, lessThanOrEqualTo(ctaTop + 0.5),
                reason: '$tag: ${e.key} runs under the pinned Back button - it '
                    'is inside the viewport but hidden behind the way out '
                    '($report)');
          }
        });
      }
    }
  }
}

({int granted, int ceiling, int totalToday}) _fixedCredit({
  required String source,
  required String sourceId,
  required int points,
  required String type,
}) =>
    // The settle asks twice: once for the episodes finished, once for the
    // minutes watched. The card shows their sum, so the two parts are split
    // here to make the total a number this test owns.
    (
      granted: source == 'arena_episode' ? 96 : 32,
      ceiling: _kCeiling,
      totalToday: _kSpent
    );
