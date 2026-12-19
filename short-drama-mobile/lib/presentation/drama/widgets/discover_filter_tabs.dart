import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/drama/content_type.dart';
import '../../../theme/typography.dart';

/// The top filter tabs on Discover: Popular · New · Ranking · Categories.
///
/// INST-34. When the four tabs do not fit, the row scrolls sideways, and it
/// comes to rest on a tab boundary: a swipe or a tap on the trailing chevron
/// always settles with the leading tab whole instead of stopping wherever the
/// finger left it. The trailing edge is clipped, not faded: a fade over a
/// half-drawn word reads as a rendering fault, while a clipped edge with a
/// chevron is the affordance a chip row already teaches. The labels and their
/// type size are untouched, so a reader who needs 2.0x keeps 2.0x.
class DiscoverFilterTabs extends StatefulWidget {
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
  State<DiscoverFilterTabs> createState() => _DiscoverFilterTabsState();
}

class _DiscoverFilterTabsState extends State<DiscoverFilterTabs> {
  final ScrollController _controller = ScrollController();
  final Map<DiscoverFilter, GlobalKey> _tabKeys = {
    for (final filter in DiscoverFilter.values) filter: GlobalKey(),
  };
  bool _more = false;
  double _padX = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_syncMore);
    // The first frame lays the row out without any scroll event, so the
    // trailing edge has to be read once after it: otherwise a row that
    // overflows on arrival shows no chevron until something moves it.
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncMore());
  }

  @override
  void dispose() {
    _controller.removeListener(_syncMore);
    _controller.dispose();
    super.dispose();
  }

  void _syncMore() {
    if (!mounted || !_controller.hasClients) return;
    final more = _controller.position.extentAfter > 0.5;
    if (more != _more) setState(() => _more = more);
  }

  /// The scroll offset that puts [filter]'s tab against the leading margin.
  double? _offsetFor(DiscoverFilter filter) {
    if (!_controller.hasClients) return null;
    final box = _tabKeys[filter]!.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final viewport = _controller.position.context.storageContext.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize) return null;
    final left = box.localToGlobal(Offset.zero).dx;
    final viewLeft = viewport.localToGlobal(Offset.zero).dx;
    return _controller.position.pixels + (left - viewLeft) - _padX;
  }

  /// Every offset the row is allowed to rest at: one per tab, plus both ends.
  List<double> _boundaries() {
    if (!_controller.hasClients) return const [];
    final position = _controller.position;
    final out = <double>[position.minScrollExtent, position.maxScrollExtent];
    for (final filter in DiscoverFilter.values) {
      final offset = _offsetFor(filter);
      if (offset != null) {
        out.add(offset.clamp(position.minScrollExtent, position.maxScrollExtent));
      }
    }
    out.sort();
    return out;
  }

  double _nearestBoundary(double target) {
    final bounds = _boundaries();
    if (bounds.isEmpty) return target;
    var best = bounds.first;
    for (final value in bounds) {
      if ((value - target).abs() < (best - target).abs()) best = value;
    }
    return best;
  }

  void _settle({double? toward}) {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    final target = _nearestBoundary(toward ?? position.pixels);
    if ((target - position.pixels).abs() < 0.5) return;
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _showNext() {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    final next = _boundaries()
        .firstWhere((value) => value > position.pixels + 0.5,
            orElse: () => position.maxScrollExtent);
    _settle(toward: next);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    _padX = 4.w;

    return NotificationListener<ScrollEndNotification>(
      onNotification: (_) {
        // Deferred by a frame: an animateTo issued from inside the notification
        // that announces the end of a drag is swallowed by the activity still
        // finishing, and the row stays where the finger left it.
        WidgetsBinding.instance.addPostFrameCallback((_) => _settle());
        return false;
      },
      child: Stack(
        alignment: Alignment.centerRight,
        children: [
          SingleChildScrollView(
            key: const Key('discover_filter_strip'),
            controller: _controller,
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: _padX),
            child: Row(
              children: [
                for (final filter in DiscoverFilter.values)
                  KeyedSubtree(
                    key: _tabKeys[filter],
                    child: _Tab(
                      key: ValueKey('discover_filter_${filter.name}'),
                      label: DiscoverFilterTabs._labels((AppLocalizations.of(
                                  context) ??
                              lookupAppLocalizations(const Locale('en'))))[
                          filter]!,
                      active: filter == widget.selected,
                      textColor: textColor,
                      onTap: () => widget.onSelected(filter),
                    ),
                  ),
              ],
            ),
          ),
          if (_more)
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              child: _MoreTabs(
                isDark: isDark,
                onTap: _showNext,
              ),
            ),
        ],
      ),
    );
  }
}

/// The trailing affordance for a row that has more tabs past its edge. It sits
/// over the clipped tab rather than taking width from the row, so the row's
/// geometry is the same whether or not there is more to see.
class _MoreTabs extends StatelessWidget {
  const _MoreTabs({required this.isDark, required this.onTap});

  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'More filters',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: Container(
            key: const Key('discover_filter_more'),
            width: 3.5.w * 2,
            height: 3.5.w * 2,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark
                  ? Colors.black.withValues(alpha: 0.55)
                  : Colors.white.withValues(alpha: 0.8),
            ),
            child: Icon(
              Icons.chevron_right_rounded,
              // The glyph is drawn inside the circle above, and the circle
              // sits at the screen's right edge, so a glyph larger than the
              // circle hangs off the screen: at 4.w * 2 it was 25.6 px in a
              // 22.4 px circle on a 320 screen and the survey's ink guard
              // caught 3.2 px of it past the edge. 3.w * 2 leaves 1.6 px of
              // air inside the circle at every width and moves nothing else.
              size: 3.w * 2,
              color: isDark
                  ? AppTheme.textPrimaryDark
                  : AppTheme.textPrimaryLight,
            ),
          ),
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
              // Chic: one voice for the filter row - letterspaced caps in
              // the app's sans, active in bone, the rest in ash.
              style: AppType.body(
                color: active ? textColor : textColor.withValues(alpha: 0.5),
                fontSize: active ? 11 : 11,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                letterSpacing: 1.3,
              ),
            ),
            SizedBox(height: 0.5.h),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 3,
              width: active ? 6.w : 0,
              decoration: BoxDecoration(
                // The site's nav underline: one red hairline, no gradient.
                color: AppTheme.signal,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
