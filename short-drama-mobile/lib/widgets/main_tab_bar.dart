import 'package:flutter/material.dart';

import '../theme/world_theme.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';

import '../core/app_export.dart';
import '../providers/app/locale_provider.dart';
import '../l10n/app_localizations.dart';
import 'main_tab_bar_icons.dart';

/// Lines the tallest of [labels] needs at [size] under [scaler], in one of
/// [labels].length equal columns of this screen's width.
///
/// The bar is six Expanded cells across the full width, so a label's column is
/// width / 6 - the same number the RenderParagraph gets. Capped at three: a
/// label that needs a fourth line is a product question (a shorter label set,
/// or icons only), not something this widget should silently answer.
int _labelLinesNeeded(
    BuildContext context, List<String> labels, double size, TextScaler scaler) {
  final column = MediaQuery.sizeOf(context).width / labels.length;
  var worst = 1;
  for (final label in labels) {
    final span = TextSpan(
      text: label.toUpperCase(),
      style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
          height: 1.2),
    );
    var need = 3;
    for (var n = 1; n <= 3; n++) {
      final tp = TextPainter(
        text: span,
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: n,
      )..layout(maxWidth: column);
      final fits = !tp.didExceedMaxLines;
      tp.dispose();
      if (fits) {
        need = n;
        break;
      }
    }
    if (need > worst) worst = need;
  }
  return worst;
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
        final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
        final labels = [
          l10n.tabDiscover,
          l10n.tabShorts,
          l10n.tabRewards,
          l10n.tabMyList,
          l10n.tabProfile,
          l10n.tabGames
        ];

        // Large text: the label keeps its word.
        //
        // One ellipsised line was the whole label's budget, and at 200% the
        // label paints at 20 px in a 53 dp column on a 320 phone: DISCOVER,
        // SHORTS, REWARDS, MY LIST, PROFILE and GAMES all read as two or three
        // characters with an ellipsis, and the navigation stopped being words.
        // Above 1.4 the label takes a second line and the bar - a minHeight,
        // not a height - grows by it. Below 1.4 nothing changes: one line, no
        // wrap, no fixed slot, so the frames at the base size do not move.
        final labelSize = (7.sp).clamp(10.0, 12.0);
        final scaler = MediaQuery.textScalerOf(context);
        final twoLines = scaler.scale(1.0) > 1.4;
        // How many lines the tallest label actually needs at this scale,
        // instead of a guessed two. Two was wrong: at 320x568 and 200% five of
        // the six labels take two lines and REWARDS needs three, so a two-line
        // slot still cut it to an ellipsis - the defect this replaces, one line
        // further down. The count is measured with the same style the bar
        // paints, so the slot and the paragraph cannot disagree.
        final labelLines =
            twoLines ? _labelLinesNeeded(context, labels, labelSize, scaler) : 1;
        // Every label sits in a slot of the same height, so a tab whose label
        // needs one line keeps its icon on the same row as one that needs
        // three. 1.2 is the line box the style sets below; the half pixel
        // keeps a rounded paragraph from clipping its own last line.
        final labelSlot = twoLines
            ? scaler.scale(labelSize) * 1.2 * labelLines + 0.5
            : null;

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

        return Container(
          decoration: BoxDecoration(
            color: barColor,
            border: glow == null
                ? null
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
                        // Six tabs at 320 leave each label about 53 dp and
                        // 7.sp is 7.5 px there, so the floor keeps the label
                        // legible. Below 1.4 the label is one ellipsised line
                        // and the bar keeps its designed height; above it the
                        // slot holds as many lines as the tallest label needs
                        // and the word survives.
                        SizedBox(
                          height: labelSlot,
                          child: Text(
                            labels[index].toUpperCase(),
                            maxLines: twoLines ? labelLines : 1,
                            softWrap: twoLines,
                            overflow: TextOverflow.ellipsis,
                            textAlign: twoLines ? TextAlign.center : null,
                            style: TextStyle(
                              color: selected ? activeColor : inactiveColor,
                              fontSize: labelSize,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                              letterSpacing: 0.1,
                              // Only in the two-line case, so the slot above
                              // and the paragraph agree on the line box.
                              height: twoLines ? 1.2 : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        );
      },
    );
  }
}
