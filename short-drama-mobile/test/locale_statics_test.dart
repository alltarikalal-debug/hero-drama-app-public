// D37 and the TabBar styles: two ways a translated string stops being
// translated.
//
// 1. PlayerTutorialOverlay.allHints was `static final` and called zt() in its
//    initialiser, so the strings were resolved once, the first time anything
//    touched the class. A viewer who switched to Chinese got a Chinese title
//    and button over four English hints. The hints now take the screen's own
//    AppLocalizations, so the words follow the tree the widget is drawn in and
//    there is no shared state left to freeze; this asserts the words come from
//    the locale they are given, in either order.
// 2. app_theme's two TabBar label styles were the only ones in the file
//    without the fallback chain, which is what paints no-glyph boxes in a zh
//    mount.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/drama/widgets/player_tutorial_overlay.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/theme/typography.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the tutorial hints follow the locale, not the first one that read them',
      () {
    final en = lookupAppLocalizations(const Locale('en'));
    final zh = lookupAppLocalizations(const Locale('zh'));
    final english = [for (final h in PlayerTutorialOverlay.allHints(en)) h.$3];
    final chinese = [for (final h in PlayerTutorialOverlay.allHints(zh)) h.$3];

    expect(english.first, 'Swipe up or down');
    expect(chinese.first, isNot(english.first),
        reason: 'the hints froze at the first locale: a Chinese viewer gets '
            'English hints under a Chinese title');
    expect(chinese.first, contains('滑动'),
        reason: 'the hint did not switch to Chinese: ${chinese.first}');
    // Reading English again after Chinese still gives English: nothing was
    // frozen by the first read, which is the D37 failure this covers.
    expect([for (final h in PlayerTutorialOverlay.allHints(en)) h.$3], english);
  });

  test('both TabBar label styles carry the fallback chain', () {
    final tab = AppTheme.darkTheme.tabBarTheme;
    expect(tab.labelStyle?.fontFamilyFallback, AppType.fallback,
        reason: 'the selected tab label lost the fallback chain');
    expect(tab.unselectedLabelStyle?.fontFamilyFallback, AppType.fallback,
        reason: 'the unselected tab label lost the fallback chain');
  });
}
