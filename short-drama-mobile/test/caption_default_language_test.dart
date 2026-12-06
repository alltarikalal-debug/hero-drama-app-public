// The caption language an episode opens with. The rule, from the owner's
// correction: prefer the viewer's own language only when that track exists,
// fall back to English when it does not, and let a saved preference win over
// both.
import 'package:drama_now/core/zt.dart';
import 'package:drama_now/presentation/drama/episode_player_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => ZT.code = 'en');

  test('a zh viewer opens a zh-track episode on zh', () {
    ZT.code = 'zh';
    expect(EpisodePlayerScreen.defaultCaptionLang(const ['zh', 'en'], null), 'zh');
  });

  test('the same viewer opens an episode without a zh track on English', () {
    ZT.code = 'zh';
    expect(EpisodePlayerScreen.defaultCaptionLang(const ['en'], null), 'en');
    expect(EpisodePlayerScreen.defaultCaptionLang(const <String>[], null), 'en');
  });

  test('an en viewer opens a zh-track episode on English, not on zh', () {
    ZT.code = 'en';
    expect(EpisodePlayerScreen.defaultCaptionLang(const ['zh', 'en'], null), 'en');
  });

  test('a saved preference wins over the viewer language and over English', () {
    ZT.code = 'zh';
    expect(EpisodePlayerScreen.defaultCaptionLang(const ['zh', 'en', 'es'], 'es'), 'es');
    expect(EpisodePlayerScreen.defaultCaptionLang(const ['en', 'es'], 'es'), 'es');
    // An explicit "off" is a preference too: it must not be replaced by zh.
    expect(EpisodePlayerScreen.defaultCaptionLang(const ['zh', 'en'], 'off'), 'off');
  });
}
