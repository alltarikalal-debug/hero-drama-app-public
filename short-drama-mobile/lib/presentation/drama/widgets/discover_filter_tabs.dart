import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/drama/content_type.dart';
import '../../../widgets/scroll_edge_fade.dart';

/// The top filter tabs on Discover: Popular · New · Ranking · Categories.
class DiscoverFilterTabs extends StatelessWidget {
  const DiscoverFilterTabs({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final DiscoverFilter selected;
  final ValueChanged<DiscoverFilter> onSelected;

  static Map<DiscoverFilter, String> _labels(AppLocalizations l10n) => {
        DiscoverFilter.popular: l10n.discoverFilterPopular,
        DiscoverFilter.latest: l10n.discoverFilterNew,
        DiscoverFilter.ranking: l10n.discoverFilterRanking,
        DiscoverFilter.categories: l10n.discoverFilterCategories,
      };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;

    return ScrollEdgeFade(
      key: const Key('discover_filter_edge_fade'),
      child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: 4.w),
      child: Row(
        children: [
          for (final filter in DiscoverFilter.values)
            _Tab(
              key: ValueKey('discover_filter_${filter.name}'),
              label: _labels((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))))[filter]!,
              active: filter == selected,
              textColor: textColor,
              onTap: () => onSelected(filter),
            ),
        ],
      ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    super.key,
    required this.label,
    required this.active,
    required this.textColor,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Defect 172: POPULAR is the feed's default sort, so tapping it changes
    // nothing on screen and it read as an inert chip. The tab now announces
    // itself as a button and, when it is the active sort, as selected, so the
    // control says what it is even when pressing it has nothing left to do.
    return Semantics(
      button: true,
      selected: active,
      label: label.toUpperCase(),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
        // Directional end, not physical right (V2 audit D14): with a
        // physical right padding, an RTL row gives the FIRST tab a stray
        // outer gap and leaves the LAST tab (Categories) flush against —
        // and visually clipped by — the screen's left edge. End padding
        // puts the gap after every tab in reading direction instead; in
        // LTR the geometry is identical to before.
        padding: EdgeInsetsDirectional.only(end: 5.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label.toUpperCase(),
              style: TextStyle(
                color: active ? textColor : textColor.withValues(alpha: 0.5),
                fontSize: active ? 13.sp : 12.sp,
                fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                letterSpacing: 0.3,
              ),
            ),
            SizedBox(height: 0.5.h),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 3,
              width: active ? 6.w : 0,
              decoration: BoxDecoration(
                gradient: AppTheme.proBadgeGradient,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
