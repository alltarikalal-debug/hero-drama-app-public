import 'package:flutter/material.dart';

import '../theme/world_theme.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';

import '../core/app_export.dart';
import '../providers/app/locale_provider.dart';
import '../l10n/app_localizations.dart';
import 'main_tab_bar_icons.dart';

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
          l10n.tabHome,
          l10n.tabShorts,
          l10n.tabRewards,
          l10n.tabMyList,
          l10n.tabProfile,
          l10n.tabGames
        ];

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

        // Three deliberate steps, not a clamp at both ends: 11 at 320, 12 at
        // 412, 13 from 600 up. Six labels at 320 leave 53.33 dp each; at 12 the
        // widest pair (Rewards in English, 我的列表 in Chinese) came within
        // 2 dp of the slot edge, which reads as flush. At 11 they clear it.
        final screenWidth = MediaQuery.sizeOf(context).width;
        final labelSize =
            screenWidth >= 600 ? 13.0 : (screenWidth >= 412 ? 12.0 : 11.0);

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
                        Text(
                          labels[index],
                          // Six tabs on a 360 dp phone leave each label about
                          // 60 px; DISCOVER, REWARDS, MY LIST and PROFILE are
                          // wider than that and used to wrap to two lines,
                          // which is what pushed the bar past 7.h. One line,
                          // ellipsised, keeps the bar at its designed height.
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected ? activeColor : inactiveColor,
                            // Six tabs at 320 leave each label about 53 dp.
                            // 7.sp is 7.5 px there, unreadable at arm's
                            // length; the floor keeps the label legible and
                            // the ellipsis above keeps it to one line.
                            // 12 at 320, not 10: six tabs leave about 53 dp
                            // each and "Discover" fits that at 12 with room
                            // to spare. Mixed case, not uppercase - uppercase
                            // costs width and reads worse at this size, which
                            // is what the audit measured as unreadable.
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
        );
      },
    );
  }
}
