// D37 and the TabBar styles: two ways a translated string stops being
// translated.
//
// 1. PlayerTutorialOverlay.allHints was `static final` and called zt() in its
//    initialiser, so the strings were resolved once, the first time anything
//    touched the class. A viewer who switched to Chinese got a Chinese title
//    and button over four English hints. This asserts the list follows the
//    locale on every read.
// 2. app_theme's two TabBar label styles were the only ones in the file
//    without the fallback chain, which is what paints no-glyph boxes in a zh
//    mount.
import 'package:drama_now/core/zt.dart';
import 'package:drama_now/presentation/drama/widgets/player_tutorial_overlay.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/theme/typography.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => ZT.code = 'en');

  test('the tutorial hints follow the locale, not the first one that read them',
      () {
    ZT.code = 'en';
    final english = [for (final h in PlayerTutorialOverlay.allHints) h.$3];
    ZT.code = 'zh';
    final chinese = [for (final h in PlayerTutorialOverlay.allHints) h.$3];

    expect(english.first, 'Swipe up or down');
    expect(chinese.first, isNot(english.first),
        reason: 'the hints froze at the first locale: a Chinese viewer gets '
            'English hints under a Chinese title');
    expect(chinese.first, contains('滑动'),
        reason: 'the hint did not switch to Chinese: ${chinese.first}');
  });

  test('both TabBar label styles carry the fallback chain', () {
    final tab = AppTheme.darkTheme.tabBarTheme;
    expect(tab.labelStyle?.fontFamilyFallback, AppType.fallback,
        reason: 'the selected tab label lost the fallback chain');
    expect(tab.unselectedLabelStyle?.fontFamilyFallback, AppType.fallback,
        reason: 'the unselected tab label lost the fallback chain');
  });
}
