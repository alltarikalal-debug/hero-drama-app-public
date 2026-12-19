import 'package:flutter/material.dart';

import '../theme/world_theme.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';

import '../core/app_export.dart';
import '../providers/app/locale_provider.dart';
import '../l10n/app_localizations.dart';
import 'main_tab_bar_icons.dart';

/// The most the navigation bar follows the phone's text size. Labels in a
/// navigation bar are the one place Material itself stops scaling: the bar
/// keeps its height and its words stay whole and on one line. Every other
/// surface in the app follows the phone all the way up.
const double kTabBarMaxTextScale = 1.3;

/// The largest label size, up to [base], at which every whole label fits one
/// line in its cell under [scaler].
///
/// The labels are measured as one string each, not word by word, because the
/// cell paints them on one line: "MY LIST" has to fit as "MY LIST". They are
/// measured in the bold weight the selected tab paints, which is the widest,
/// and in the font the Text will resolve to - [ambient] is the DefaultTextStyle
/// at the bar - because a TextPainter given no family measures a different
/// face than the one that paints. Nothing is shortened: the size comes down
/// until the words fit, and at 100% this returns [base] without measuring.
///
/// The height budget matters as much as the width. A Chinese label's line box
/// is taller than a Latin one at the same size - the CJK fallback face carries
/// larger ascent and descent - so on a 320 phone at 200% the zh labels sized
/// themselves to 9.75 and the column came to 42.3 px against the bar's 39.8,
/// and the bar grew by 2.5 px (run 48285393616). The bar keeps its height, so
/// the size comes down until the label's own line box fits [maxLabelHeight]
/// too.
double _labelSizeToFit(BuildContext context, List<String> labels, double base,
    TextScaler scaler, TextStyle ambient, double maxLabelHeight) {
  if (scaler.scale(1.0) <= 1.0) return base;
  final cell = MediaQuery.sizeOf(context).width / labels.length - 2;
  var size = base;
  while (size > 6) {
    var widest = 0.0;
    var tallest = 0.0;
    for (final label in labels) {
      final tp = TextPainter(
        text: TextSpan(
          text: label.toUpperCase(),
          style: ambient.merge(TextStyle(
              fontSize: size, fontWeight: FontWeight.w700, letterSpacing: 0.1)),
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      if (tp.width > widest) widest = tp.width;
      if (tp.height > tallest) tallest = tp.height;
      tp.dispose();
    }
    if (widest <= cell && tallest <= maxLabelHeight) return size;
    size -= 0.25;
  }
  return 6;
}

class MainTabBar extends StatelessWidget {
  const MainTabBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.isDark,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool isDark;

  static const List<MainTabBarIconKind> _iconKinds = [
    MainTabBarIconKind.discover,
    MainTabBarIconKind.shorts,
    MainTabBarIconKind.rewards,
    MainTabBarIconKind.myList,
    MainTabBarIconKind.profile,
    MainTabBarIconKind.snake,
  ];

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Consumer<LocaleProvider>(
      builder: (context, _, __) {
        final l10n = (AppLocalizations.of(context) ??
            lookupAppLocalizations(const Locale('en')));
        final labels = [
          l10n.tabDiscover,
          l10n.tabShorts,
          l10n.tabRewards,
          l10n.tabMyList,
          l10n.tabProfile,
          l10n.tabGames
        ];

        // Large text: the bar follows the phone up to 1.3 and no further, and
        // the label is sized so every whole word fits its cell on one line.
        // At 200% on a 320 phone the labels painted at 20 px in a 53 dp cell
        // and broke mid-word (DISC/OVER, SHOR/TS, REWA/RDS, PROFI/LE, GAME/S;
        // emulator run 48276505594). The bar keeps its designed height.
        final phoneScaler = MediaQuery.textScalerOf(context);
        final scaler = phoneScaler.clamp(maxScaleFactor: kTabBarMaxTextScale);
        final baseSize = (7.sp).clamp(10.0, 12.0);
        // What is left of the bar's designed height for the label, once the
        // 22 px icon and the 0.4.h gap above it are paid for.
        final labelBudget = 7.h - 22 - 0.4.h;
        final labelSize = _labelSizeToFit(context, labels, baseSize, scaler,
            DefaultTextStyle.of(context).style, labelBudget);

        // Worlds mode: the bar takes the character's colour and glows in the
        // world's light. Classic has neither and keeps the neutral bar.
        final world = WorldTheme.accent;
        final glow = WorldTheme.glowLine;
        final barColor = world == null
            ? (isDark ? const Color(0xFF000000) : AppTheme.surfaceLight)
            : Color.lerp(
                isDark ? const Color(0xFF000000) : AppTheme.surfaceLight,
                world,
                isDark ? 0.18 : 0.10)!;
        final activeColor = world == null
            ? (isDark ? Colors.white : AppTheme.textPrimaryLight)
            : (isDark
                ? Color.lerp(world, Colors.white, 0.45)!
                : Color.lerp(world, Colors.black, 0.15)!);
        // Contrast floor: the token secondary colour, no extra alpha. The old
        // white@0.38 measured 2.69:1 on the dark bar (WCAG wants 4.5:1 for
        // text, 3:1 at the floor); the token is 9.26:1.
        final inactiveColor =
            isDark ? AppTheme.textSecondaryDark : AppTheme.textSecondaryLight;

        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: Container(
            decoration: BoxDecoration(
              color: barColor,
              border: glow == null
                  ? const Border(
                      top: BorderSide(color: AppTheme.hairline, width: 1))
                  : Border(
                      top: BorderSide(
                          color: glow.withValues(alpha: 0.55), width: 1.4)),
              boxShadow: glow == null
                  ? null
                  : [
                      BoxShadow(
                          color: glow.withValues(alpha: 0.30),
                          blurRadius: 20,
                          spreadRadius: -2,
                          offset: const Offset(0, -4)),
                    ],
            ),
            padding: EdgeInsets.only(bottom: bottomPadding),
            // minHeight, not a fixed height: on a 640-high phone (and at the
            // larger .sp of a 360-wide screen) icon + gap + label come out a
            // pixel or two taller than 7.h and the bar overflowed by 1.8-3.8 px.
            // The bar keeps 7.h and grows only by the couple of pixels it needs.
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: 7.h),
              child: Row(
                children: List.generate(_iconKinds.length, (index) {
                  final selected = currentIndex == index;
                  return Expanded(
                    child: InkWell(
                      onTap: () => onTap(index),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          MainTabBarIcon(
                            kind: _iconKinds[index],
                            color: selected ? activeColor : inactiveColor,
                            isSelected: selected,
                            size: 22,
                          ),
                          SizedBox(height: 0.4.h),
                          // One line, whole word: labelSize is the largest at
                          // which every label fits its cell (see above).
                          Text(
                            labels[index].toUpperCase(),
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: selected ? activeColor : inactiveColor,
                              fontSize: labelSize,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        );
      },
    );
  }
}
