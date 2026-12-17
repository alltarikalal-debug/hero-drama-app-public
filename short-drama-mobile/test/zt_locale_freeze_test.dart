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

  test('arena friend names follow the live locale', () {
    ZT.code = 'en';
    final en = kFriendNames;
    ZT.code = 'zh';
    final zh = kFriendNames;
    expect(en.any(_cjk), isFalse);
    expect(zh.any(_cjk), isTrue);
    expect(zh.first, isNot(en.first));
  });

  test('arena emotes and gift names follow the live locale', () {
    ZT.code = 'en';
    final enEmotes = kEmotes, enGifts = kGifts;
    ZT.code = 'zh';
    final zhEmotes = kEmotes, zhGifts = kGifts;
    expect(enEmotes.any(_cjk), isFalse);
    expect(zhEmotes.any(_cjk), isTrue);
    expect(enGifts.map((g) => g.$2).any(_cjk), isFalse);
    expect(zhGifts.map((g) => g.$2).any(_cjk), isTrue);
    expect(zhGifts.map((g) => g.$1).toList(), enGifts.map((g) => g.$1).toList());
  });

  test('arena tea houses follow the live locale', () {
    ZT.code = 'en';
    final en = kTeaHouses;
    ZT.code = 'zh';
    final zh = kTeaHouses;
    expect(en.any((h) => _cjk(h.name)), isFalse);
    expect(zh.any((h) => _cjk(h.name)), isTrue);
    expect(zh.map((h) => h.id).toList(), en.map((h) => h.id).toList());
  });

  test('danmaku presets follow the live locale', () {
    ZT.code = 'en';
    final en = kDanmakuPresets;
    ZT.code = 'zh';
    final zh = kDanmakuPresets;
    expect(en.any(_cjk), isFalse);
    expect(zh.any(_cjk), isTrue);
    expect(zh.length, en.length);
  });
}
