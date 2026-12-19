import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/core/zt.dart';
import 'package:drama_now/presentation/splash_screen/splash_screen.dart';
import 'package:drama_now/services/arena/arena_social.dart';
import 'package:drama_now/services/engagement.dart';

/// Item 132: the splash loading proverb was English on a zh build because the
/// list was a top-level final built with zt() at first access, before the
/// locale was known. Each of these lists had the same shape, so each is read
/// under 'en' first (freezing an old build) and must still answer in Chinese
/// after the locale switches.
bool _cjk(String s) => RegExp(r'[\u3400-\u9fff]').hasMatch(s);

void main() {
  tearDown(() => ZT.code = 'en');

  test('splash proverb follows the live locale', () {
    final d = DateTime(2026, 11, 30);
    ZT.code = 'en';
    final en = loadingProverb(d);
    ZT.code = 'zh';
    final zh = loadingProverb(d);
    expect(_cjk(en), isFalse, reason: 'English read: $en');
    expect(_cjk(zh), isTrue, reason: 'zh read after an en read: $zh');
    expect(zh, isNot(en));
  });

  test('arena friend names follow the locale they are handed', () {
    // The global is left at English: a list that went back to reading it
    // answers English to both halves and fails here.
    ZT.code = 'en';
    final en = friendNames();
    final zh = friendNames(localeName: 'zh');
    expect(en.any(_cjk), isFalse, reason: 'en: ${en.first}');
    expect(zh.any(_cjk), isTrue, reason: 'zh: ${zh.first}');
    expect(zh.first, isNot(en.first));
    expect(zh.length, en.length);
  });

  test("the seeded players are named in the tree's language", () {
    ZT.code = 'en';
    final en = seedSocialPlayers();
    final zh = seedSocialPlayers(localeName: 'zh');
    expect(en.any((p) => _cjk(p.name)), isFalse);
    expect(zh.any((p) => _cjk(p.name)), isTrue);
    expect(zh.map((p) => p.id).toList(), en.map((p) => p.id).toList(),
        reason: 'only the names change: the ids and powers must not');
  });

  test('arena emotes and gift names follow the locale they are handed', () {
    ZT.code = 'en';
    final enEmotes = emotes(), enGifts = gifts();
    final zhEmotes = emotes(localeName: 'zh'), zhGifts = gifts(localeName: 'zh');
    expect(enEmotes.any(_cjk), isFalse);
    expect(zhEmotes.any(_cjk), isTrue);
    expect(enGifts.map((g) => g.$2).any(_cjk), isFalse);
    expect(zhGifts.map((g) => g.$2).any(_cjk), isTrue);
    expect(zhGifts.map((g) => g.$1).toList(), enGifts.map((g) => g.$1).toList());
  });

  test('arena tea houses follow the locale they are handed', () {
    ZT.code = 'en';
    final en = teaHouses();
    final zh = teaHouses(localeName: 'zh');
    expect(en.any((h) => _cjk(h.name)), isFalse);
    expect(zh.any((h) => _cjk(h.name)), isTrue);
    expect(zh.map((h) => h.id).toList(), en.map((h) => h.id).toList());
  });

  test('danmaku presets follow the locale they are handed', () {
    // The global is left at English: a list that goes back to reading it
    // answers English to both halves and fails here.
    ZT.code = 'en';
    final en = danmakuPresets();
    final zh = danmakuPresets(localeName: 'zh');
    expect(en.any(_cjk), isFalse);
    expect(zh.any(_cjk), isTrue);
    expect(zh.length, en.length);
  });
}
