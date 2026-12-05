import 'dart:io';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The generated l10n methods take their ARB placeholders as positional
/// arguments, in the order the generator emits them (alphabetical by
/// placeholder name), not in the order the sentence reads. A call site that
/// passes the same values in a different order still compiles and still
/// type-checks when the types match, so it renders wrong numbers in every
/// locale and nothing catches it.
///
/// Four shipped that way: playerInsufficientCoinsBody, playerUnlockInOrderBody,
/// rewardsTodayProgress and rewardsWatchProgress. Two guards here, because
/// each covers half the problem:
///
///  * the rendering tests pin the sentence for numbers that are distinct in
///    every position, so a message or a generated signature that changes
///    order fails;
///  * the call-site tests read the two screens and pin the argument order
///    where the values are actually passed, which a rendering test cannot
///    see.
void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final zh = lookupAppLocalizations(const Locale('zh'));

  group('rendered with distinct numbers', () {
    test('playerInsufficientCoinsBody: balance 250, cost 400, short 150', () {
      expect(
        en.playerInsufficientCoinsBody(250, 400, 150),
        'You need 150 more coins to unlock this episode '
        '(cost: 400 · your balance: 250). Daily check-ins, missions and the '
        'lucky wheel all pay out coins.',
      );
      expect(zh.playerInsufficientCoinsBody(250, 400, 150),
          contains('你还需要 150 金币'));
      expect(zh.playerInsufficientCoinsBody(250, 400, 150),
          contains('费用：400'));
      expect(zh.playerInsufficientCoinsBody(250, 400, 150),
          contains('余额：250'));
    });

    test('playerUnlockInOrderBody: current 3, previous 2, 400 coins', () {
      expect(
        en.playerUnlockInOrderBody(400, 3, 2, 2),
        'Episode 3 opens after episode 2. Unlock episode 2 first '
        '(400 coins). VIP unlocks everything at once.',
      );
    });

    test('rewardsTodayProgress: cap 100, claimed 30', () {
      expect(en.rewardsTodayProgress(100, 30), '30/100 today');
    });

    test('rewardsWatchProgress: block 10, coins 25, into 3', () {
      expect(en.rewardsWatchProgress(10, 25, 3),
          '3/10 min toward the next +25 coins');
    });
  });

  group('call sites pass the generated order', () {
    // Whitespace-insensitive: dart format must not break this test.
    String norm(String s) => s.replaceAll(RegExp(r'\s+'), '');

    String sourceOf(String path) {
      final f = File(path);
      expect(f.existsSync(), isTrue, reason: '$path must exist');
      return norm(f.readAsStringSync());
    }

    test('episode_player_screen passes (balance, cost, shortfall)', () {
      expect(
        sourceOf('lib/presentation/drama/episode_player_screen.dart'),
        contains(norm('playerInsufficientCoinsBody(balance, cost, shortfall)')),
        reason: 'the dialog prints "You need <shortfall> more (cost: <cost> · '
            'your balance: <balance>)"; swapping balance and shortfall tells '
            'the user the wrong two numbers',
      );
    });

    test('episode_player_screen passes (coins, current, previous, previousAgain)',
        () {
      expect(
        sourceOf('lib/presentation/drama/episode_player_screen.dart'),
        contains(norm('playerUnlockInOrderBody(prev.coinCost, '
            '_current.episodeNumber, prev.episodeNumber, prev.episodeNumber)')),
        reason: 'the dialog names the previous episode as the one to unlock, '
            'so previous and previousAgain are the same episode number and '
            'the coin count is that episode\'s cost',
      );
    });

    test('rewards_content passes (cap, claimed) and (block, coins, into)', () {
      final src = sourceOf('lib/presentation/drama/rewards_content.dart');
      expect(
        src,
        contains(norm('rewardsTodayProgress(watchTime.dailyCapCoins, '
            'watchTime.claimedCoinsToday)')),
        reason: 'the sentence is "<claimed>/<cap> today"',
      );
      expect(
        src,
        contains(norm('rewardsWatchProgress(watchTime.blockMinutes, '
            'watchTime.coinsPerBlock, watchTime.minutesIntoCurrentBlock)')),
        reason: 'the sentence is "<into>/<block> min toward the next '
            '+<coins> coins"',
      );
    });
  });
}
