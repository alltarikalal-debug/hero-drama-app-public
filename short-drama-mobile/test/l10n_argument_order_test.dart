// The generated l10n methods take their ARB placeholders as positional
// arguments. The generator orders them alphabetically by placeholder name
// unless the ARB declares an order, and a call site that passes the values in
// a different order still compiles when the types match. That shipped real
// defects: the About dialog printed the version and the build swapped (121),
// the thief log rotated coins, refund and balance (131), the thief banner could
// print "3/1" for 1 of 3, and the rewards banner swapped the event name and its
// multiplier.
//
// The durable fix is in the ARB: every multi-placeholder string declares its
// placeholders in reading order, so the generated signature reads like the
// sentence. Three guards hold it:
//
//  * every multi-placeholder message's generated parameter order equals the
//    order the placeholders appear in the template string (checked for both
//    locales' generated files);
//  * every string that was wrong, or is at risk because its values are
//    interchangeable, is rendered with sentinel values that are distinct in
//    every position, in en and zh, and the whole sentence is pinned;
//  * the call sites that pass interchangeable numbers are pinned to reading
//    order, which a rendering test cannot see.
import 'dart:io';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final zh = lookupAppLocalizations(const Locale('zh'));
  // Called through dynamic in the sentinel group on purpose: the point of the
  // group is to fail on a wrong slot, and a compile error against an older
  // signature would hide which values landed where.
  final dynamic enD = en;
  final dynamic zhD = zh;

  group('the generated order is the reading order', () {
    // A plural (or select) control is a placeholder too: `{seals, plural, ...}`
    // names the value the branches are chosen by, and it reads before anything
    // inside the branches. Without this the audit saw only the {top} inside the
    // branches and demanded the signature read top-first, which is not the
    // order the sentence reads in. A name that appears again inside a branch
    // keeps its first slot: one value, one argument.
    List<String> placeholdersOf(String body) {
      final names = RegExp(r'\{(\w+)(?=[,}])')
          .allMatches(body)
          .map((m) => m.group(1)!)
          .toList();
      return [
        for (var i = 0; i < names.length; i++)
          if (!names.sublist(0, i).contains(names[i])) names[i]
      ];
    }

    Map<String, List<String>> signaturesIn(String path) {
      final src = File(path).readAsStringSync();
      return {
        for (final m in RegExp(r'String (\w+)\(([^)]*)\)').allMatches(src))
          m.group(1)!: [
            for (final p in m.group(2)!.split(','))
              if (p.trim().isNotEmpty) p.trim().split(' ').last
          ]
      };
    }

    for (final path in const [
      'lib/l10n/app_localizations_en.dart',
      'lib/l10n/app_localizations_zh.dart',
    ]) {
      test('${path.split('/').last}: parameter order matches the ARB', () {
        final arb = File('lib/l10n/app_en.arb').readAsStringSync();
        final sigs = signaturesIn(path);
        final wrong = <String>[];
        for (final m in RegExp(r'"(\w+)": "((?:[^"\\]|\\.)*)"').allMatches(arb)) {
          final name = m.group(1)!;
          final body = m.group(2)!.replaceAll(r'\n', '\n');
          final ph = placeholdersOf(body);
          if (ph.length < 2) continue;
          final sig = sigs[name];
          if (sig == null) continue;
          if (sig.join(',') != ph.join(',')) {
            wrong.add('$name: reading $ph, generated $sig');
          }
        }
        expect(wrong, isEmpty,
            reason: 'declare the placeholders in reading order in '
                'app_en.arb:\n${wrong.join('\n')}');
      });
    }
  });

  group('sentinel values land in the slot their name says', () {
    // 1111/2222/3333/4444: distinct in every position, so a rotation cannot
    // pass by coincidence.
    test('thief log: took 1111, balance 2222', () {
      expect(enD.thiefLogRobbed(1111, 2222),
          'The thief took 1111 coins. Balance 2222.');
      expect(zhD.thiefLogRobbed(1111, 2222), '大盗拿走了 1111 枚金币。余额 2222。');
    });

    test('thief log: protected 1111, balance 2222', () {
      expect(enD.thiefLogWon(1111, 2222),
          '1111 coins protected. Balance 2222.');
      expect(zhD.thiefLogWon(1111, 2222), '守住了 1111 枚金币。余额 2222。');
    });

    test('thief log: protected 1111, won back 2222, balance 3333', () {
      expect(enD.thiefLogWonRefund(1111, 2222, 3333),
          '1111 coins protected, 2222 won back. Balance 3333.');
      expect(zhD.thiefLogWonRefund(1111, 2222, 3333),
          '守住了 1111 枚金币，追回 2222 枚。余额 3333。');
    });

    test('thief banner: 1111 of 2222', () {
      expect(en.thiefBannerActiveLead(1111, 2222),
          'Coin Thief: 1111 of 2222 today.');
      expect(zh.thiefBannerActiveLead(1111, 2222), '金币大盗：今日已完成 1111/2222。');
    });

    test('rewards banner: name then multiplier', () {
      expect(enD.rewardsEventBanner('Sentinel', 2222),
          'Sentinel — rewards ×2222!');
      expect(zhD.rewardsEventBanner('Sentinel', 2222), 'Sentinel — 奖励 ×2222！');
    });

    test('rewards today: claimed 1111 of cap 2222', () {
      expect(enD.rewardsTodayProgress(1111, 2222), '1111/2222 today');
      expect(zhD.rewardsTodayProgress(1111, 2222), '今日 1111/2222');
    });

    test('rewards watch: into 1111, block 2222, coins 3333', () {
      expect(enD.rewardsWatchProgress(1111, 2222, 3333),
          '1111/2222 min toward the next +3333 coins');
      expect(zhD.rewardsWatchProgress(1111, 2222, 3333),
          '1111/2222 分钟，再看即可获得下一次 +3333 金币');
    });

    test('about: version 1.1.12, build 38', () {
      expect(enD.settingsAboutVersion('1.1.12', '38'),
          contains('Version 1.1.12 (build 38)'));
      expect(zhD.settingsAboutVersion('1.1.12', '38'), contains('版本 1.1.12（构建 38）'));
    });

    test('insufficient coins: short 1111, cost 2222, balance 3333', () {
      expect(
          enD.playerInsufficientCoinsBody(1111, 2222, 3333),
          'You need 1111 more coins to unlock this episode '
          '(cost: 2222 · your balance: 3333). Daily check-ins, missions and '
          'the lucky wheel all pay out coins.');
      expect(zhD.playerInsufficientCoinsBody(1111, 2222, 3333),
          contains('你还需要 1111 金币才能解锁本集（费用：2222 · 你的余额：3333）'));
    });

    test('unlock in order: current 1111, previous 2222, 3333, cost 4444', () {
      expect(
          enD.playerUnlockInOrderBody(1111, 2222, 3333, 4444),
          'Episode 1111 opens after episode 2222. Unlock episode 3333 first '
          '(4444 coins). VIP unlocks everything at once.');
      expect(zhD.playerUnlockInOrderBody(1111, 2222, 3333, 4444),
          '第 1111 集需在第 2222 集之后解锁。请先解锁第 3333 集（4444 金币）。VIP 可一次解锁全部。');
    });
  });

  group('call sites pass the reading order', () {
    String norm(String s) => s.replaceAll(RegExp(r'\s+'), '');

    String sourceOf(String path) {
      final f = File(path);
      expect(f.existsSync(), isTrue, reason: '$path must exist');
      return norm(f.readAsStringSync());
    }

    test('episode_player_screen passes (shortfall, cost, balance)', () {
      expect(
        sourceOf('lib/presentation/drama/episode_player_screen.dart'),
        contains(norm('playerInsufficientCoinsBody(shortfall, cost, balance)')),
        reason: 'the dialog prints "You need <shortfall> more (cost: <cost> · '
            'your balance: <balance>)"',
      );
    });

    test('episode_player_screen passes (current, previous, previousAgain, '
        'coins)', () {
      expect(
        sourceOf('lib/presentation/drama/episode_player_screen.dart'),
        contains(norm('playerUnlockInOrderBody(_current.episodeNumber, '
            'prev.episodeNumber, prev.episodeNumber, prev.coinCost)')),
        reason: 'the dialog names the previous episode as the one to unlock, '
            'so previous and previousAgain are the same episode number and '
            'the coin count is that episode\'s cost',
      );
    });

    test('rewards_content passes (claimed, cap) and (into, block, coins)', () {
      final src = sourceOf('lib/presentation/drama/rewards_content.dart');
      expect(
        src,
        contains(norm('rewardsTodayProgress(watchTime.claimedCoinsToday, '
            'watchTime.dailyCapCoins)')),
        reason: 'the sentence is "<claimed>/<cap> today"',
      );
      expect(
        src,
        contains(norm('rewardsWatchProgress(watchTime.minutesIntoCurrentBlock, '
            'watchTime.blockMinutes, watchTime.coinsPerBlock)')),
        reason: 'the sentence is "<into>/<block> min toward the next '
            '+<coins> coins"',
      );
    });

    test('thief_card passes (progress, needed) and (coins, balance)', () {
      final src = sourceOf('lib/presentation/thief/thief_card.dart');
      expect(src, contains(norm('thiefBannerActiveLead(s.progress, s.needed)')));
      expect(src, contains(norm('thiefLogRobbed(e.coins, e.balanceAfter)')));
      expect(src,
          contains(norm('thiefLogWonRefund(e.coins, e.refund, e.balanceAfter)')));
    });

    test('rewards_content passes the event name before its multiplier', () {
      expect(
        sourceOf('lib/presentation/drama/rewards_content.dart'),
        contains(norm('rewardsEventBanner(event.name, multiplierLabel)')),
      );
    });

    test('app_settings passes the version before the build', () {
      expect(
        sourceOf('lib/presentation/app_settings/app_settings.dart'),
        contains(norm('settingsAboutVersion(info.version, info.buildNumber)')),
      );
    });
  });
}
