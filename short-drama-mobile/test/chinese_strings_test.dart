// The Chinese build: copy that used to be English inside widget and service
// source, so a viewer on a zh phone read an English app with Chinese chrome.
//
// Two kinds of guard live here.
//
// 1. The l10n pair, checked key by key: every English key must have a Chinese
//    entry, and no Chinese value may be left in Latin. A new string added to
//    app_en.arb alone fails the first; a Chinese entry filled with English
//    fails the second.
// 2. The files this change touched, checked for the English literals they used
//    to hold. A copy-paste of the old Text('...') back into one of them fails
//    here rather than in a screenshot.
//
// The pack characters are the third shape: their Chinese sits beside the
// English in pack_characters.dart, and both halves are required constructor
// arguments, so a new character with English only does not compile. The test
// below is the second line of that defence, not the first.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/models/user/coin_transaction.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/festivals.dart';
import 'package:drama_now/services/engagement.dart';
import 'package:drama_now/services/recommend.dart';
import 'package:drama_now/services/character/pack_characters.dart';
import 'package:drama_now/services/missions/mission_catalog.dart';
import 'package:drama_now/services/stamps.dart';

final _cjk = RegExp(r'[\u3400-\u9fff]');

void main() {
  tearDown(() => ZT.code = 'en');

  final en = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
      as Map<String, dynamic>;
  final zh = jsonDecode(File('lib/l10n/app_zh.arb').readAsStringSync())
      as Map<String, dynamic>;

  group('the l10n pair', () {
    test('every English key has a Chinese entry', () {
      final missing = [
        for (final k in en.keys)
          if (!k.startsWith('@') && !zh.containsKey(k)) k,
      ];
      expect(missing, isEmpty, reason: 'keys with no zh entry: $missing');
    });

    test('no Chinese value is left in Latin', () {
      // The one that is deliberately Latin: the brand name. The plan name is
      // VIP, which is Latin in both languages and is asserted by its own test;
      // the old `pro` key is gone with the name it carried.
      const allowed = {'appTitle'};
      final latin = [
        for (final e in zh.entries)
          if (!e.key.startsWith('@') &&
              !_cjk.hasMatch(e.value as String) &&
              !allowed.contains(e.key))
            e.key,
      ];
      expect(latin, isEmpty, reason: 'zh values with no Chinese: $latin');
    });

    test('the two lists are the same size', () {
      int count(Map<String, dynamic> m) =>
          m.keys.where((k) => !k.startsWith('@')).length;
      expect(count(zh), count(en),
          reason: 'a zh-only key is a string no build can show');
    });
  });

  group('the screens', () {
    // Literals that used to render under zh. Each one is now an l10n key.
    const banned = <String, List<String>>{
      'lib/presentation/onboarding/variants/onboarding_variants.dart': [
        'Bite-Sized Drama',
        'Addictive stories told in fast, vertical episodes.',
        'Never Miss an Episode',
        'Follow your favorites and pick up right where you left off.',
        'Earn & Unlock',
        'Collect daily coins and unlock premium episodes.',
      ],
      'lib/presentation/drama/my_list_content.dart': [
        'Remove from history?',
        'Clear watch history?',
        'This cannot be undone.',
        'Clear all',
        'Could not remove',
        'Could not clear',
        'Watch history cleared',
      ],
      'lib/presentation/app_lock/app_lock_screen.dart': [
        'Unlock HERO DRAMA',
        'Sign-in was cancelled or failed',
        'You are browsing as a guest',
        'Link an account with Google',
        'Link an account with Apple',
        'Sign out & reset lock anyway',
      ],
      'lib/presentation/drama/profile_content.dart': [
        'Log out of your guest account?',
        'Log out anyway',
        'Link an account',
        'You are browsing as a guest',
      ],
      'lib/presentation/drama/widgets/player_tutorial_overlay.dart': [
        'Player gestures',
        'A few tips to make watching easier:',
        'Swipe up or down',
        'Go to the previous or next episode',
        'Double-tap the sides',
        'Skip forward or back 10 seconds',
        'Press and hold',
        'Plays at 2x while held',
        'Drag an edge',
        'Left edge: brightness. Right edge: volume.',
        'Got it',
      ],
      'lib/presentation/drama/episode_player_screen.dart': [
        'Subtitle background',
        'Off shows the words over the picture, with a shadow',
        "'宝箱  ",
      ],
      'lib/presentation/drama/widgets/weekly_offer_card.dart': [
        "This week's offer",
        "Couldn't finish the purchase, try again",
        'off the normal price',
        'Not enough coins',
        'Unlocked for ',
        'more coins',
      ],
      'lib/presentation/drama/daily_hub.dart': [
        'Daily fortune',
        "Draw today's fortune",
        "Today's pick",
        'Pick for me',
        'Featured today',
        'Weekly quest',
        'Which world suits you?',
      ],
      'lib/presentation/drama/widgets/daily_reward_chip.dart': [
        'Claimed today',
      ],
      'lib/presentation/drama/widgets/char_recommend.dart': [
        'Picks for you',
        ' recommends',
        'Take a look',
      ],
      'lib/presentation/drama/taste_quiz.dart': [
        'Taste quiz',
        'Tap an answer to continue',
        'Your world',
      ],
      // Batch 3b. The English halves of these were single words ("Trailer",
      // "Close") that also live in identifiers and comments, so the guard names
      // the code shape or the Chinese half instead: neither can appear by
      // accident in prose.
      'lib/presentation/drama/discover_content.dart': [
        "title: 'Because you watched",
      ],
      'lib/presentation/drama/series_detail_screen.dart': [
        "'试看 · 本地试播集：",
        "'Trial set: ",
      ],
      'lib/presentation/drama/trailer_screen.dart': [
        "'预告片暂时无法播放'",
        "'预告片'",
        "'关闭'",
      ],
      // Batch 4b. The arena social screen reads its copy from the tree now.
      // Each entry is a phrase no identifier or comment would carry by
      // accident, so a copy-paste of the old zt() English back into the file
      // fails here rather than in a screenshot.
      'lib/presentation/arena/arena_social_screen.dart': [
        'Arena · Social',
        'Join this round',
        'Settle this round',
        'You lost this round, try the next one',
        'Every episode you watch lights a lantern',
        'Hall of fame · names only, rewards are cosmetic',
        'Resets weekly · names and honours only',
        'Duo quest today: each watch 1 episode with',
        'Season rank: ',
        'Duo quest done, XP +',
      ],
      // Batch 4b, part two. The arena match screen reads its copy from the tree
      // now. Same rule as above: a phrase, not a word, so nothing lands here by
      // accident.
      'lib/presentation/arena/arena_match_screen.dart': [
        'The opponent is simulated, not a live player.',
        'That episode did not count. Play it through to count it.',
        'Power comes from watching: every minute and every finished',
        'Top of the ladder',
        'Round over',
        'Watch to power up',
        'Shared pot: ',
        'Cheer limit reached',
      ],
      // Batch 4c. The snake screen reads its copy from the tree now.
      'lib/presentation/snake/snake_screen.dart': [
        'Game board, swipe to steer',
        'Direction pad, drag to steer',
        'Gold lantern: 10s power-up, double points, smash pillars',
        'Purple: trap, faster and reversed',
        'Ice: slows the dragon',
        'CONTROLS REVERSED!',
        'Swipe to start',
        'How to play',
      ],
      // Batch 4c. The match-3 screen reads its copy from the tree now.
      'lib/presentation/match3/match3_screen.dart': [
        'GOAL REACHED!',
        'Out of moves',
        'Play again',
        'Match-3',
        'Tap two tiles to swap',
      ],
      // mock_api.dart is not listed here: its English stays in the file as the
      // non-zh half of zt(), so the guard for it is behavioural, in 'the
      // episode copy' below.
    };

    banned.forEach((path, literals) {
      test('$path has no English copy left', () {
        final source = File(path).readAsStringSync();
        final found = literals.where(source.contains).toList();
        expect(found, isEmpty, reason: 'English copy is back in $path: $found');
      });
    });

    test('the onboarding slides and the dialogs resolve to Chinese', () {
      for (final key in [
        'onboardingPageBiteSizedTitle',
        'onboardingPageBiteSizedDesc',
        'onboardingPageNeverMissTitle',
        'onboardingPageNeverMissDesc',
        'onboardingPageEarnTitle',
        'onboardingPageEarnDesc',
        'myListRemoveFromHistoryTitle',
        'myListRemoveFromHistoryBody',
        'myListRemoveConfirm',
        'myListRemoveFailed',
        'myListClearHistoryTitle',
        'myListClearHistoryBody',
        'myListClearAll',
        'myListHistoryCleared',
        'myListClearFailed',
        'appLockBiometricReason',
        'appLockSignInCancelled',
        'appLockGuestSignOutWarning',
        'appLockLinkWithGoogle',
        'appLockLinkWithApple',
        'appLockSignOutResetAnyway',
      ]) {
        expect(_cjk.hasMatch(zh[key] as String), isTrue,
            reason: '$key renders in zh and must read Chinese');
      }
    });
  });

  group('the pack characters', () {
    test('every character speaks Chinese under zh', () {
      ZT.code = 'zh';
      for (final c in PackCharacters.all) {
        expect(_cjk.hasMatch(c.name), isTrue,
            reason: '${c.id} name is still Latin');
        expect(_cjk.hasMatch(c.tagline), isTrue,
            reason: '${c.id} tagline is still English');
        expect(_cjk.hasMatch(c.description), isTrue,
            reason: '${c.id} description is still English');
      }
    });

    test('the English build shows exactly the English it showed before', () {
      ZT.code = 'en';
      const taglines = {
        'thunder': 'Thunder monk',
        'viper': 'Commando',
        'frost': 'Ice assassin',
        'blaze': 'Fire brawler',
        'luna': 'Moon princess',
      };
      for (final c in PackCharacters.all) {
        expect(c.tagline, taglines[c.id]);
        expect(c.taglineEn, taglines[c.id]);
        expect(_cjk.hasMatch(c.tagline), isFalse);
      }
    });

    test('a character reads as a name in the language of the screen', () {
      // A Latin Thunder beside 火铃 in the same character list reads as an
      // unfinished build, so the pack characters are named in both languages
      // and the two tables must agree: pack_characters.dart is what the cards
      // draw, zt.dart is what the arena and the companion bubble label.
      const zhNames = {
        'thunder': '雷霆',
        'viper': '蝰蛇',
        'frost': '霜',
        'blaze': '烈焰',
        'luna': '月神',
      };
      const enNames = {
        'thunder': 'Thunder',
        'viper': 'Viper',
        'frost': 'Frost',
        'blaze': 'Blaze',
        'luna': 'Luna',
      };
      ZT.code = 'zh';
      for (final c in PackCharacters.all) {
        expect(c.name, zhNames[c.id]);
        expect(charName(c.id), zhNames[c.id],
            reason: 'zt.dart and pack_characters.dart disagree on ${c.id}');
      }
      ZT.code = 'en';
      for (final c in PackCharacters.all) {
        expect(c.name, enNames[c.id]);
        expect(c.nameEn, enNames[c.id]);
        expect(charName(c.id), enNames[c.id]);
      }
    });
  });

  group('the missions', () {
    test('every mission in the catalogue has both of its zh strings', () {
      for (final def in kMissions) {
        for (final suffix in ['title', 'desc']) {
          final key = 'mission_${def.id}_$suffix';
          expect(zh.containsKey(key), isTrue,
              reason: '$key is missing: a new mission was added without copy');
          expect(_cjk.hasMatch(zh[key] as String), isTrue,
              reason: '$key renders in zh and must read Chinese');
        }
      }
    });
  });

  group('the episode copy', () {
    test('an episode number reads the way a Chinese app writes one', () {
      ZT.code = 'zh';
      expect(mockEpisodeTitle(1), '第1集');
      expect(mockEpisodeTitle(24), '第24集');
      ZT.code = 'en';
      expect(mockEpisodeTitle(1), 'Episode 1');
    });

    test('both episode descriptions are Chinese under zh', () {
      ZT.code = 'zh';
      final trial = mockEpisodeDescription('trial-wolf-king-twins-ep1');
      final sample = mockEpisodeDescription('some-series-ep2');
      expect(_cjk.hasMatch(trial), isTrue, reason: 'trial copy: $trial');
      expect(_cjk.hasMatch(sample), isTrue, reason: 'sample copy: $sample');
      expect(trial, isNot(sample));

      ZT.code = 'en';
      expect(mockEpisodeDescription('trial-wolf-king-twins-ep1'),
          'Trial episode: bundled local file, plays offline.');
      expect(mockEpisodeDescription('some-series-ep2'),
          'Demo video until the real episode file is uploaded.');
    });
  });

  group('the coin ledger', () {
    CoinTransaction tx(String type) => CoinTransaction(
          id: 't1',
          amount: 5,
          type: type,
          balanceAfter: 10,
          createdAt: DateTime.utc(2026, 12, 5),
        );

    // The 22 literals grantCoins() in backend/src/routes.js is called with,
    // plus the model's own 'unknown' default.
    const types = [
      'welcome_bonus',
      'referral',
      'relink_merge',
      'purchase',
      'checkin',
      'wheel',
      'chest',
      'watch_time',
      'mission',
      'ad_reward',
      'reward_task',
      'lantern_coin',
      'arena',
      'thief_win',
      'thief_winback',
      'snake',
      'match3',
      'episode_unlock',
      'accessory',
      'wheel_spin_cost',
      'thief_theft',
      'admin_adjust',
      'unknown',
    ];

    test('no raw ledger literal reaches the zh screen', () {
      ZT.code = 'zh';
      for (final type in types) {
        final label = tx(type).typeLabel();
        expect(_cjk.hasMatch(label), isTrue, reason: '$type reads "$label"');
        expect(RegExp(r'[A-Za-z]').hasMatch(label), isFalse,
            reason: '$type still has Latin in it: "$label"');
      }
    });

    test('every labelled type reads as English, not as a slug', () {
      ZT.code = 'en';
      // 150: the English side used to be the capitalised slug, so these read
      // 'Watch time', 'Episode unlock', 'Admin adjust'. They are words now.
      expect(tx('watch_time').typeLabel(), 'Watch-time reward');
      expect(tx('episode_unlock').typeLabel(), 'Episode unlocked');
      expect(tx('admin_adjust').typeLabel(), 'Adjustment');
      expect(tx('unknown').typeLabel(), 'Other');
      expect(tx('').typeLabel(), 'Coins');
      for (final entry in CoinTransaction.enLabels.entries) {
        expect(entry.value.trim(), isNotEmpty,
            reason: '${entry.key} has an empty English label');
      }
    });

    test('a type nobody has seen keeps the cleaned string', () {
      for (final code in ['en', 'zh']) {
        ZT.code = code;
        expect(tx('mystery_bonus').typeLabel(), 'Mystery bonus');
        expect(tx('MYSTERY-BONUS').typeLabel(), 'Mystery bonus');
      }
    });
  });

  group('the three strings that were still English', () {
    test('each one now has Chinese of its own', () {
      for (final key in ['playerBuffering', 'discoverLoadMoreRetry']) {
        expect(_cjk.hasMatch(zh[key] as String), isTrue,
            reason: '$key renders in zh and must read Chinese');
      }
    });

    test('the English is the copy those widgets showed before', () {
      expect(en['playerBuffering'], 'Buffering\u2026');
      expect(en['discoverLoadMoreRetry'], 'Could not load more \u2014 retry');
    });
  });

  group('the VIP name and the promises', () {
    // One paid tier, one name, in both languages, and only the promises the
    // app keeps: unlimited episodes and no ads.
    test('no string says Pro in either language', () {
      final pro = RegExp(r'\bPro\b|专业版');
      final offenders = [
        for (final e in en.entries)
          if (!e.key.startsWith('@') &&
              (pro.hasMatch(e.value as String) ||
                  pro.hasMatch(zh[e.key] as String? ?? '')))
            e.key,
      ];
      expect(offenders, isEmpty,
          reason: 'the paid tier is VIP everywhere: $offenders');
    });

    test('no string sells video quality as a paid benefit', () {
      // The player's own quality setting names quality; nothing else may.
      // The streaming-quality setting is gone from app_settings, so the only
      // key allowed to name quality is the player's own.
      const settingsLabels = {
        'playerQuality',
      };
      final quality = RegExp(r'\bHD\b|高清|1080|\b4K\b|超清|蓝光');
      final offenders = [
        for (final e in en.entries)
          if (!e.key.startsWith('@') &&
              !settingsLabels.contains(e.key) &&
              (quality.hasMatch(e.value as String) ||
                  quality.hasMatch(zh[e.key] as String? ?? '')))
            e.key,
      ];
      expect(offenders, isEmpty,
          reason: 'the app plays one file for everyone: $offenders');
    });

    test('no string sells exclusive dramas as a paid benefit', () {
      // The catalogue flags no series or episode VIP-only, so "VIP-only" and
      // "exclusive" are claims the app cannot back.
      final exclusive =
          RegExp(r'VIP-only|exclusive drama|VIP\s?专属|独家短剧|独家剧集');
      final offenders = [
        for (final e in en.entries)
          if (!e.key.startsWith('@') &&
              (exclusive.hasMatch(e.value as String) ||
                  exclusive.hasMatch(zh[e.key] as String? ?? '')))
            e.key,
      ];
      expect(offenders, isEmpty, reason: 'unenforced exclusivity: $offenders');
    });

    test('the FAQ is ten questions and every one has an answer', () {
      for (final gone in ['settingsFaqQ5', 'settingsFaqA5']) {
        expect(en.containsKey(gone), isFalse,
            reason: 'the audio-quality row promised HD, it is deleted');
        expect(zh.containsKey(gone), isFalse);
      }
      final questions = [
        for (final k in en.keys)
          if (RegExp(r'^settingsFaqQ\d+$').hasMatch(k)) k,
      ];
      expect(questions.length, 10);
      for (final q in questions) {
        final a = q.replaceFirst('Q', 'A');
        expect(en.containsKey(a) && zh.containsKey(a), isTrue,
            reason: '$q has no answer');
      }
    });
  });
  // The three functions below used to read ZT.code, two of them once at file
  // scope, so the language they captured was the language they kept. Each cell
  // leaves the global at English and asks for Chinese by argument: a function
  // that goes back to reading the global answers English here and fails.
  group('a function handed a locale answers in it', () {
    test('the festival greeting follows the caller, not the global', () {
      ZT.code = 'en';
      expect(kFestivals.first.greeting(), 'Happy New Year');
      expect(kFestivals.first.greeting(localeName: 'zh'), '新春快乐');
      expect(kFestivals[2].greeting(localeName: 'zh'), '端午安康');
      expect(kFestivals[2].greeting(localeName: 'en'),
          'Happy Dragon Boat Festival');
    });

    test('the recap line follows the caller, not the global', () {
      ZT.code = 'en';
      expect(recapLine(const [], 0), contains('No stamps yet'));
      expect(recapLine(const [], 0, localeName: 'zh'), contains('还没有印章'));
      expect(recapLine(const [], 3), 'You have 3 stamps.');
      // The plural the old string never had: one stamp reads as a stamp.
      expect(recapLine(const [], 1), 'You have 1 stamp.');
      expect(recapLine(const [('Fierce', 1)], 1),
          'You have 1 stamp, most often feeling "Fierce".');
      expect(recapLine(const [], 1, localeName: 'zh'), '你已集齐 1 枚印章。');
      expect(recapLine(const [], 3, localeName: 'zh'), '你已集齐 3 枚印章。');
      expect(recapLine(const [('Fierce', 2)], 3, localeName: 'zh'),
          '你已集齐 3 枚印章，最多的心情是「Fierce」。');
    });

    test('a coin row label follows the caller, not the global', () {
      ZT.code = 'en';
      final tx = CoinTransaction(
        id: 't1',
        amount: 5,
        type: 'watch_time',
        balanceAfter: 10,
        createdAt: DateTime.utc(2026, 12, 5),
      );
      expect(tx.typeLabel(), 'Watch-time reward');
      expect(tx.typeLabel(localeName: 'zh'), '观看时长奖励');
      expect(tx.typeLabel(localeName: 'en'), 'Watch-time reward');
    });

    test('the mock episode copy follows the caller, not the global', () {
      ZT.code = 'en';
      expect(mockEpisodeTitle(3), 'Episode 3');
      expect(mockEpisodeTitle(3, localeName: 'zh'), '第3集');
      expect(mockEpisodeDescription('some-series-ep2', localeName: 'zh'),
          '演示视频，正式剧集文件上传后替换。');
      expect(mockEpisodeDescription('trial-wolf-king-twins-ep1',
              localeName: 'zh'),
          '试看集：本地内置视频，可离线播放。');
    });

    test('the dashboard defaults follow the caller, not the global', () {
      ZT.code = 'en';
      expect(HeroConfig.networkOfflineTitle(), 'No internet connection');
      expect(HeroConfig.networkOfflineTitle(localeName: 'zh'), '无网络连接');
      expect(HeroConfig.networkServerBody(localeName: 'zh'), '我们这边出了点问题。请稍后再试。');
      expect(HeroConfig.networkRetryLabel(localeName: 'zh'), '重试');
      expect(HeroConfig.shareText(localeName: 'zh'), '在 HERO Drama 观看');
      expect(HeroConfig.searchSortLabel('newest', localeName: 'zh'), '最新');
      expect(HeroConfig.searchSortLabel('newest'), 'Newest');
      expect(HeroConfig.defaultArenaEmotes(localeName: 'zh'),
          ['加油', '好看', '佩服']);
      expect(HeroConfig.defaultArenaEmotes(), ['Go!', 'Great', 'Respect']);
    });

    test('the stamp book follows the caller, not the global', () {
      ZT.code = 'en';
      const input = StampInput(
          episodes: 12,
          streak: 3,
          level: 5,
          visits: 10,
          accessoryXp: 5,
          seriesFinished: 0);
      expect(computeStamps(input).first.title, 'First episode');
      expect(computeStamps(input).first.how, 'Watch 1 episode');
      expect(computeStamps(input, localeName: 'zh').first.title, '初看一集');
      expect(computeStamps(input, localeName: 'zh').first.how, '看完1集');
      expect(sealTitle(0), 'Newcomer');
      expect(sealTitle(0, localeName: 'zh'), '新客');
      expect(sealTitle(25, localeName: 'zh'), '大侠');
    });

    test('the daily fortune follows the caller, not the global', () {
      ZT.code = 'en';
      final d = DateTime(2026, 12, 19);
      final en = fortuneFor(d, const []);
      final zh = fortuneFor(d, const [], localeName: 'zh');
      expect(_cjk.hasMatch(zh.level), isTrue);
      expect(_cjk.hasMatch(zh.text), isTrue);
      expect(_cjk.hasMatch(en.level), isFalse);
      expect(_cjk.hasMatch(en.text), isFalse);
      expect(en.seriesId, zh.seriesId,
          reason: 'the day still draws the same fortune, only in another '
              'language');
    });
  });
}
