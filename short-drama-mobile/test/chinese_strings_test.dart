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
import 'package:drama_now/models/user/coin_transaction.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/character/pack_characters.dart';
import 'package:drama_now/services/missions/mission_catalog.dart';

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
        'guestLogoutTitle',
        'guestLogoutBody',
        'guestLogoutHint',
        'guestLogoutAnyway',
        'guestLogoutLink',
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
        'thunder': 'Thunder-god monk',
        'viper': 'Special-ops fighter',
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
        final label = tx(type).typeLabel;
        expect(_cjk.hasMatch(label), isTrue, reason: '$type reads "$label"');
        expect(RegExp(r'[A-Za-z]').hasMatch(label), isFalse,
            reason: '$type still has Latin in it: "$label"');
      }
    });

    test('the English ledger is unchanged', () {
      ZT.code = 'en';
      expect(tx('watch_time').typeLabel, 'Watch time');
      expect(tx('episode_unlock').typeLabel, 'Episode unlock');
      expect(tx('admin_adjust').typeLabel, 'Admin adjust');
      expect(tx('unknown').typeLabel, 'Unknown');
      expect(tx('').typeLabel, 'Coins');
    });

    test('a type nobody has seen keeps the cleaned string', () {
      for (final code in ['en', 'zh']) {
        ZT.code = code;
        expect(tx('mystery_bonus').typeLabel, 'Mystery bonus');
        expect(tx('MYSTERY-BONUS').typeLabel, 'Mystery bonus');
      }
    });
  });

  group('the guest log out dialog', () {
    // This dialog used to be five const Text widgets, so a zh phone read an
    // English warning at the one moment the copy has to be understood, on a
    // path that cannot be undone.
    const keys = [
      'guestLogoutTitle',
      'guestLogoutBody',
      'guestLogoutHint',
      'guestLogoutAnyway',
      'guestLogoutLink',
    ];

    test('the Chinese warning says what is lost and that it is forever', () {
      for (final key in keys) {
        expect(_cjk.hasMatch(zh[key] as String), isTrue,
            reason: '$key renders in zh and must read Chinese');
      }
      // The body has to name the four things a guest loses, not say "data".
      final body = zh['guestLogoutBody'] as String;
      for (final lost in ['我的列表', '观看记录', '进度', '金币']) {
        expect(body.contains(lost), isTrue,
            reason: 'the warning must name $lost');
      }
      expect(body.contains('永远'), isTrue,
          reason: 'the loss has to read as permanent');
    });

    test('the English is the copy the dialog showed before', () {
      const body = 'You are browsing as a guest. Your My List, watch history, '
          'progress and coins are stored on this guest account only — if you '
          'log out now they are lost for good, because a guest account cannot '
          'be signed back into.';
      const hint = 'Link an account first to keep everything.';
      expect(en['guestLogoutTitle'], 'Log out of your guest account?');
      expect(en['guestLogoutBody'], body);
      expect(en['guestLogoutHint'], hint);
      expect(en['guestLogoutAnyway'], 'Log out anyway');
      expect(en['guestLogoutLink'], 'Link an account');
      // The dialog draws the two keys joined, which is the single string it
      // used to show: the split must not change the English on screen.
      expect('${en['guestLogoutBody']}\n\n${en['guestLogoutHint']}',
          '$body\n\n$hint');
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
}
