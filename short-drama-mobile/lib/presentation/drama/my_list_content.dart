import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../../core/tab_router.dart';
import '../../l10n/app_localizations.dart';
import '../../models/drama/content_type.dart';
import '../../models/drama/watch_history_model.dart';
import '../../providers/drama/drama_providers.dart';
import '../../services/drama/drama_service.dart';
import '../../widgets/async_refresh_builder.dart';
import '../../widgets/top_toast.dart';
import 'drama_navigation.dart';
import 'widgets/continue_watching_card.dart';
import 'widgets/series_poster_card.dart';
import '../../widgets/bubble_keepout.dart';

class MyListContent extends ConsumerStatefulWidget {
  const MyListContent({super.key});

  @override
  ConsumerState<MyListContent> createState() => _MyListContentState();
}

class _MyListContentState extends ConsumerState<MyListContent> {
  MyListTab _tab = MyListTab.recentlyWatched;
  bool _userPicked = false;

  /// Series ids removed from history locally while the DELETE is in flight
  /// (or kept hidden until the provider refresh lands). An id leaves the set
  /// again if the delete fails, so the card comes back with an error toast.
  final Set<String> _removedHistoryIds = {};

  @override
  void initState() {
    super.initState();
    _pickStartTab();
  }

  /// Open on the tab that holds something: a series just added from detail
  /// lives in the collection, so an empty "Recently watched" must not hide it.
  Future<void> _pickStartTab() async {
    try {
      final history = await ref.read(watchHistoryProvider.future);
      final saved = await ref.read(myListProvider.future);
      if (!mounted || _userPicked) return;
      if (history.isEmpty && saved.isNotEmpty) {
        setState(() => _tab = MyListTab.collection);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // React when either list arrives or changes later (an item added from
    // series detail after this page was built).
    ref.listen(myListProvider, (_, __) => _pickStartTab());
    ref.listen(watchHistoryProvider, (_, __) => _pickStartTab());
    // The whole page is a keep-out: a bubble cannot land on the tabs or float
    // in the empty space under the grid, where it read as debris.
    return BubbleKeepOutZone(
        child: Column(
      children: [
        SizedBox(height: 1.h),
        _tabs(isDark),
        SizedBox(height: 1.h),
        Expanded(
          child: _tab == MyListTab.recentlyWatched
              ? _recentlyWatched()
              : _collection(),
        ),
      ],
    ));
  }

  Widget _tabs(bool isDark) {
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    Widget tab(String label, MyListTab value) {
      final active = _tab == value;
      // At large text the label paints at full size and wraps to two lines
      // instead of shrinking: "MY COLLECTION" is the name of the list, and a
      // fitted label is a label the user cannot read at their own text size.
      final bigText = MediaQuery.textScalerOf(context).scale(1.0) > 1.5;
      return GestureDetector(
        onTap: () => setState(() {
          _userPicked = true;
          _tab = value;
        }),
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The label scales down before it can ever push the tab row
            // past the screen edge (V2 audit D7: the row overflowed by
            // 136 px at 390 dp). The FittedBox only shrinks; at widths
            // where the label fits, the layout is unchanged.
            // One line, whole words: two lines at large text broke RECENTLY
            // and COLLECTION in the middle (survey word check, run
            // 48281539418). A label that does not fit ends in an ellipsis.
            if (bigText)
              Text(label.toUpperCase(),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: active
                          ? textColor
                          : textColor.withValues(alpha: 0.5),
                      fontSize: active ? 12.5.sp : 12.sp,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                      letterSpacing: 0.3))
            else
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label.toUpperCase(),
                    style: TextStyle(
                        color: active
                            ? textColor
                            : textColor.withValues(alpha: 0.5),
                        fontSize: active ? 12.5.sp : 12.sp,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                        letterSpacing: 0.3)),
              ),
            SizedBox(height: 0.5.h),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 3,
              width: active ? 8.w : 0,
              decoration: BoxDecoration(
                gradient: AppTheme.proBadgeGradient,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.w),
      child: Row(
        children: [
          // Flex caps sized to the labels (16 vs 13 chars): each tab may
          // use up to its share of the row and no more, so the pair can
          // never overflow the row (D7); with loose fit, narrower content
          // keeps its natural size and the old left-aligned layout.
          Flexible(
            flex: MediaQuery.textScalerOf(context).scale(1.0) > 1.5 ? 1 : 16,
            fit: FlexFit.loose,
            child: tab((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).myListRecentlyWatched, MyListTab.recentlyWatched),
          ),
          SizedBox(width: 6.w),
          Flexible(
            flex: MediaQuery.textScalerOf(context).scale(1.0) > 1.5 ? 1 : 13,
            fit: FlexFit.loose,
            child: tab((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).myListCollection, MyListTab.collection),
          ),
        ],
      ),
    );
  }

  /// Resume in the player, exactly like Discover's continue-watching card:
  /// fetch the episodes and open the player at the saved episode.
  Future<void> _resumeEntry(WatchHistoryEntry e) async {
    try {
      final eps =
          (await DramaService.instance.fetchEpisodes(e.series.id))
              .requireValue;
      if (eps.isEmpty || !mounted) return;
      final idx = (e.episodeNumber - 1).clamp(0, eps.length - 1);
      await DramaNav.openPlayer(context,
          series: e.series, episodes: eps, startIndex: idx);
    } catch (_) {}
  }

  Future<void> _removeHistoryEntry(WatchHistoryEntry e) async {
    final l10n =
        AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.myListRemoveFromHistoryTitle),
        content: Text(l10n.myListRemoveFromHistoryBody(e.series.title)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.cancel)),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.myListRemoveConfirm)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _removedHistoryIds.add(e.series.id));
    final ok = await DramaService.instance.removeWatchHistoryEntry(e.series.id);
    if (!mounted) return;
    if (ok) {
      ref.invalidate(watchHistoryProvider);
      ref.invalidate(continueWatchingProvider);
    } else {
      setState(() => _removedHistoryIds.remove(e.series.id));
      showAppToastError(context, l10n.myListRemoveFailed);
    }
  }

  Future<void> _clearHistory() async {
    final l10n =
        AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.myListClearHistoryTitle),
        content: Text(l10n.myListClearHistoryBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.cancel)),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.myListClearAll)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await DramaService.instance.clearWatchHistory();
    if (!mounted) return;
    if (ok) {
      ref.invalidate(watchHistoryProvider);
      ref.invalidate(continueWatchingProvider);
      showAppToastSuccess(context, l10n.myListHistoryCleared);
    } else {
      showAppToastError(context, l10n.myListClearFailed);
    }
  }

  Widget _recentlyWatched() {
    final async = ref.watch(watchHistoryProvider);
    return AsyncRefreshBuilder(
      asyncValue: async,
      onRefresh: () => ref.refresh(watchHistoryProvider.future),
      builder: (context, entries) {
        final l10n = AppLocalizations.of(context) ??
            lookupAppLocalizations(const Locale('en'));
        final visible = entries
            .where((e) => !_removedHistoryIds.contains(e.series.id))
            .toList();
        if (visible.isEmpty) {
          return _empty(l10n.myListNothingWatched, l10n.myListStartDramaHint);
        }
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final textColor =
            isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(4.w, 1.h, 4.w, 3.h),
          child: BubbleKeepOutZone(
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _clearHistory,
                      icon: Icon(Icons.delete_sweep_rounded,
                          size: 18,
                          color: textColor.withValues(alpha: 0.7)),
                      label: Text(l10n.myListClearAll,
                          style: TextStyle(
                              color: textColor.withValues(alpha: 0.7),
                              fontSize: 10.sp,
                              fontWeight: FontWeight.w600)),
                    ),
                  ),
                  Wrap(
                    alignment: WrapAlignment.start,
                    spacing: 3.w,
                    runSpacing: 2.h,
                    children: [
                      for (final e in visible)
                        ContinueWatchingCard(
                          entry: e,
                          width: 44.w,
                          onTap: () => _resumeEntry(e),
                          onRemove: () => _removeHistoryEntry(e),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _collection() {
    final async = ref.watch(myListProvider);
    return AsyncRefreshBuilder(
      asyncValue: async,
      onRefresh: () => ref.refresh(myListProvider.future),
      builder: (context, series) {
        if (series.isEmpty) {
          return _empty((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).myListCollectionEmpty,
              (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).myListSaveHint);
        }
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(4.w, 1.h, 4.w, 3.h),
          child: BubbleKeepOutZone(
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.start,
                spacing: 2.w,
                runSpacing: 2.h,
                children: [
                  for (final s in series)
                    SeriesPosterCard(
                      series: s,
                      width: 28.5.w,
                      onTap: () => DramaNav.openSeries(context, s),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _empty(String title, String subtitle) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    return ListView(
      children: [
        SizedBox(height: 20.h),
        // The empty shelf is a keep-out zone: a poster bubble must never sit
        // on the words that tell the viewer the shelf is empty.
        BubbleKeepOutZone(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bookmark_border_rounded,
                  size: 56, color: textColor.withValues(alpha: 0.3)),
              SizedBox(height: 2.h),
              Text(title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: textColor,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700)),
              SizedBox(height: 1.h),
              Text(subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: textColor.withValues(alpha: 0.5),
                      fontSize: 10.sp)),
              SizedBox(height: 3.h),
              // The line above is an instruction; this is the way to do it.
              // It opens Discover, the tab that lists dramas to start.
              ElevatedButton(
                key: const Key('mylist_browse_button'),
                onPressed: () => TabRouter.goTo(TabRouter.discover),
                child: Text((AppLocalizations.of(context) ??
                        lookupAppLocalizations(const Locale('en')))
                    .myListBrowseDramas),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
