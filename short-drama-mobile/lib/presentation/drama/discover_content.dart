import 'dart:math' as math;
import '../../widgets/glyph_loader.dart';
import 'package:flutter/material.dart';
import '../../core/hero_config.dart';
import '../../l10n/app_localizations.dart';
import '../arena/arena_screen.dart';
import '../../services/home_prefs.dart';
import '../../services/interest_prefs.dart';
import '../../services/media/audio_service.dart';
import '../character/widgets/character_companion.dart';
import '../character/widgets/pack_character.dart';
import '../../services/character/pack_characters.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../../widgets/strip_height.dart';
import '../../widgets/scroll_edge_fade.dart';
import '../../widgets/network_state_view.dart';
import '../../widgets/top_toast.dart';
import '../../models/drama/content_type.dart';
import '../../models/drama/home_section_model.dart';
import '../../models/drama/series_model.dart';
import '../../models/drama/watch_history_model.dart';
import '../../providers/drama/drama_providers.dart';
import '../../widgets/async_refresh_builder.dart';
import '../../widgets/tile_image.dart';
import '../../services/discovery/face_order.dart';
import '../../services/discovery/mood_rows.dart';
import '../../services/discovery/recommendations.dart';
import '../../services/missions/watch_log.dart';
import '../../services/drama/drama_service.dart';
import 'drama_navigation.dart';
import 'widgets/discover_filter_tabs.dart';
import 'widgets/drama_section.dart';
import 'widgets/featured_hero_card.dart';
import 'widgets/genre_filter_chips.dart';
import 'widgets/daily_reward_chip.dart';
import 'widgets/genre_grid.dart';
import 'widgets/ranking_list_tile.dart';
import 'widgets/series_poster_card.dart';
import 'widgets/promo_banner.dart';
import 'widgets/sponsor_strip.dart';
import '../../widgets/bubble_keepout.dart';
import '../../widgets/bubble_layer.dart';
import '../missions/missions_entry_card.dart';
import 'package:provider/provider.dart' as prov;
import '../../services/character/character_service.dart';

class DiscoverContent extends ConsumerWidget {
  const DiscoverContent({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final filter = ref.watch(discoverFilterProvider);

    return Column(
      children: [
        // The search bar and the feed tabs are the two controls a bubble must
        // never land on: the bar opens search, the tabs switch the feed. They
        // sit outside the scrolling list, so they need their own keep-out.
        BubbleKeepOutZone(child: _searchBar(context, isDark)),
        SizedBox(height: 1.h),
        BubbleKeepOutZone(
          child: DiscoverFilterTabs(
            selected: filter,
            onSelected: (f) =>
                ref.read(discoverFilterProvider.notifier).state = f,
          ),
        ),
        SizedBox(height: 1.h),
        Expanded(child: _body(context, ref, filter)),
        const PromoBanner(),
      ],
    );
  }

  Widget _searchBar(BuildContext context, bool isDark) {
    // Contrast floor: token secondary, not primary at 50% alpha (3.1:1).
    final textColor =
        isDark ? AppTheme.textSecondaryDark : AppTheme.textSecondaryLight;
    return Padding(
      padding: EdgeInsets.fromLTRB(4.w, 1.h, 4.w, 0),
      child: GestureDetector(
        onTap: () => DramaNav.openSearch(context),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 3.5.w, vertical: 1.3.h),
          decoration: BoxDecoration(
            color: isDark ? Colors.transparent : AppTheme.cardLight,
            borderRadius: BorderRadius.circular(AppTheme.radiusPoster),
            border: Border.all(
              color: isDark ? AppTheme.hairline : const Color(0x1412100F),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.search_rounded, color: textColor, size: 20),
              SizedBox(width: 2.w),
              // It is a button that opens the search screen, so it is styled as
              // one: action wording, no placeholder ellipsis. The chevron that
              // used to sit here read as a submit arrow inside a text field
              // (audit 11), and it was redundant beside the search glyph.
              Expanded(
                child: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).discoverSearchHint,
                    style: TextStyle(color: textColor, fontSize: 11.sp)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, DiscoverFilter filter) {
    switch (filter) {
      case DiscoverFilter.popular:
        return _homeFeed(context, ref);
      case DiscoverFilter.categories:
        return _categories(context, ref);
      case DiscoverFilter.latest:
      case DiscoverFilter.ranking:
        return _list(context, ref, filter);
    }
  }

  Widget _homeFeed(BuildContext context, WidgetRef ref) {
    final async = ref.watch(homeFeedProvider);
    return AsyncRefreshBuilder(
      asyncValue: async,
      onRefresh: () => ref.refresh(homeFeedProvider.future),
      builder: (context, sections) {
        return ListView(
          padding: EdgeInsets.only(bottom: 3.h + 32),
          children: [
            // Every CTA, text block and card on this screen is a keep-out
            // zone. Only the decorative character banner stays free, so a
            // bubble has somewhere clean to land instead of sitting on words.
            const BubbleKeepOutZone(child: ContinueWatchingShelf()),
            const BubbleKeepOutZone(child: _PickedForYou()),
            // The one place on Home a poster bubble may land: decorative art
            // with no words and nothing to tap.
            // Tall enough for a whole bubble, derived from the bubble's own
            // constants: a slot even 1 dp short is refused silently and the
            // bubble never appears (at 412 the bubble needs 144, not 140).
            BubbleLandingSlot(
                child: CharacterBanner(
                    pose: 'greeting',
                    height: math.max(
                        140.0,
                        BubbleLayer.heightFor(MediaQuery.sizeOf(context)) +
                            BubbleLayer.kLift))),
            const BubbleKeepOutZone(child: _PlayNow()),
            const BubbleKeepOutZone(child: _ArenaEntry()),
            const BubbleKeepOutZone(child: MissionsEntryCard()),
            // Item 8: the streak, visible without opening Rewards.
            const BubbleKeepOutZone(child: DailyRewardChip()),
            const BubbleKeepOutZone(child: GenreFilterChips()),
            const BubbleKeepOutZone(child: SponsorStrip()),
            if (ref.watch(discoverGenreChipProvider) != null)
              BubbleKeepOutZone(
                  child: _GenreResults(
                      genreId: ref.watch(discoverGenreChipProvider)!))
            // Every child above is fixed chrome. With zero sections the list
            // simply ended there, so an empty feed was the play button, the
            // task card, the chips and then a few hundred pixels of nothing
            // with no word to the viewer. This is the only empty-feed branch on
            // Home: the one at :463 belongs to _GenreResults.
            else if (sections.isEmpty)
              const BubbleKeepOutZone(child: _EmptyFeed())
            else ...[
              for (var i = 0; i < sections.length; i++) ...[
                BubbleKeepOutZone(child: _section(context, ref, sections[i])),
                if (i == 0) ...[
                  const BubbleKeepOutZone(child: _BecauseYouWatched()),
                  BubbleKeepOutZone(child: _MoodShelf(pool: _poolFrom(sections))),
                ],
              ],
            ],
          ],
        );
      },
    );
  }

  /// Item 6: the catalogue the feed already loaded, deduped by id, so the
  /// intent rows cost no request and work on the bundled data.
  List<SeriesModel> _poolFrom(List<HomeSectionModel> sections) {
    final seen = <String>{};
    final out = <SeriesModel>[];
    for (final section in sections) {
      for (final item in section.items) {
        if (seen.add(item.id)) out.add(item);
      }
    }
    return out;
  }

  Widget _section(
      BuildContext context, WidgetRef ref, HomeSectionModel section) {
    switch (section.sectionType) {
      case SectionType.featuredHero:
        return _FeaturedPager(items: section.items);
      case SectionType.rankingList:
        return _rankingSection(context, section);
      case SectionType.genreGrid:
        return _inlineCategories(context, ref, section.title);
      case SectionType.verticalGrid:
        return _verticalGrid(context, section);
      case SectionType.hotGrid:
        return _hotGrid(context, section);
      case SectionType.newReleases:
      case SectionType.seriesCarousel:
      case SectionType.continueWatching:
      case SectionType.forYou:
      case SectionType.unknown:
        // for_you (round 4): the personalized section computed by the
        // backend in GET /home renders with the standard carousel shelf.
        return _carousel(context, section);
    }
  }

  /// 2-column vertical poster grid ("You'll Love").
  Widget _verticalGrid(BuildContext context, HomeSectionModel section) {
    if (section.items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DramaSectionHeader(title: section.title, subtitle: section.subtitle),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 4.w),
          child: Wrap(
            spacing: 3.w,
            runSpacing: 2.h,
            children: [
              for (final s in section.items)
                SeriesPosterCard(
                  series: s,
                  width: 43.w,
                  onTap: () => DramaNav.openSeries(context, s),
                ),
            ],
          ),
        ),
        SizedBox(height: dramaSectionSpacing(context)),
      ],
    );
  }

  /// 3-row horizontally-scrolling grid ("What's Hot").
  Widget _hotGrid(BuildContext context, HomeSectionModel section) {
    if (section.items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DramaSectionHeader(title: section.title, subtitle: section.subtitle),
        SizedBox(
          height: 30.h,
          child: GridView.builder(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 4.w),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3, // 3 rows (cross axis is vertical here)
              mainAxisExtent: 64.w, // width of each tile
              mainAxisSpacing: 3.w,
              crossAxisSpacing: 1.2.h,
            ),
            itemCount: section.items.length,
            itemBuilder: (_, i) => _HotTile(
              rank: i + 1,
              series: section.items[i],
              onTap: () => DramaNav.openSeries(context, section.items[i]),
            ),
          ),
        ),
        SizedBox(height: dramaSectionSpacing(context)),
      ],
    );
  }

  Widget _carousel(BuildContext context, HomeSectionModel section) {
    if (section.items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DramaSectionHeader(title: section.title, subtitle: section.subtitle),
        SizedBox(
          height: posterCarouselHeight(context),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 4.w),
            itemCount: section.items.length,
            separatorBuilder: (_, __) => SizedBox(width: 3.w),
            itemBuilder: (_, i) => SeriesPosterCard(
              series: section.items[i],
              onTap: () => DramaNav.openSeries(context, section.items[i]),
            ),
          ),
        ),
        SizedBox(height: dramaSectionSpacing(context)),
      ],
    );
  }

  Widget _rankingSection(BuildContext context, HomeSectionModel section) {
    if (section.items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DramaSectionHeader(title: section.title, subtitle: section.subtitle),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 4.w),
          child: Column(
            children: [
              for (int i = 0; i < section.items.length; i++)
                RankingListTile(
                  rank: i + 1,
                  series: section.items[i],
                  onTap: () => DramaNav.openSeries(context, section.items[i]),
                ),
            ],
          ),
        ),
        SizedBox(height: dramaSectionSpacing(context)),
      ],
    );
  }

  Widget _inlineCategories(BuildContext context, WidgetRef ref, String title) {
    final genresAsync = ref.watch(dramaGenresProvider);
    return genresAsync.maybeWhen(
      data: (genres) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DramaSectionHeader(title: title),
          GenreGrid(
            genres: genres,
            onSelected: (g) => DramaNav.openCategory(context, g),
          ),
          SizedBox(height: dramaSectionSpacing(context)),
        ],
      ),
      orElse: () => const SizedBox.shrink(),
    );
  }

  Widget _categories(BuildContext context, WidgetRef ref) {
    final async = ref.watch(dramaGenresProvider);
    return AsyncRefreshBuilder(
      asyncValue: async,
      onRefresh: () => ref.refresh(dramaGenresProvider.future),
      builder: (context, genres) => ListView(
        padding: EdgeInsets.fromLTRB(0, 1.h, 0, 3.h),
        children: [
          GenreCardGrid(
            genres: genres,
            onSelected: (g) => DramaNav.openCategory(context, g),
          ),
        ],
      ),
    );
  }

  Widget _list(BuildContext context, WidgetRef ref, DiscoverFilter filter) {
    // Paged: the catalogue is far bigger than one response, and the newest
    // imports sort to the top of Latest, so this list must keep loading.
    return _PagedSeriesList(
      key: ValueKey('discover-${filter.name}'),
      filter: filter,
      ranking: filter == DiscoverFilter.ranking,
    );
  }
}

/// Paged Popular/Latest/Ranking list: 60 series per request, appending as the
/// user scrolls, with pull-to-refresh resetting to the first page.
class _PagedSeriesList extends StatefulWidget {
  const _PagedSeriesList(
      {super.key, required this.filter, required this.ranking});

  final DiscoverFilter filter;
  final bool ranking;

  @override
  State<_PagedSeriesList> createState() => _PagedSeriesListState();
}

class _PagedSeriesListState extends State<_PagedSeriesList> {
  static const int _pageSize = 60;
  final List<SeriesModel> _items = [];
  int _offset = 0;
  bool _hasMore = true;
  bool _loading = false;
  bool _firstLoadDone = false;

  /// The last page load's failure, if any. A failed page is NOT an empty
  /// catalogue: with no items yet it replaces the empty state with
  /// NetworkStateView + retry; with items loaded it becomes a retry footer
  /// and the loaded pages stay on screen.
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() => _loading = true);
    final res = await DramaService.instance
        .fetchDiscoverPage(widget.filter, limit: _pageSize, offset: _offset);
    if (!mounted) return;
    // A failed first page is an error state with a retry — not the
    // "Nothing here yet" empty shelf, which is only for a real empty page.
    // A failed later page just stops the spinner; the loaded items stay.
    res.fold(
      onSuccess: (page) => setState(() {
        _items.addAll(page.items);
        _offset += page.items.length;
        _hasMore = page.hasMore && page.items.isNotEmpty;
        _loading = false;
        _firstLoadDone = true;
        _error = null;
      }),
      onFailure: (e) => setState(() {
        _loading = false;
        _firstLoadDone = true;
        if (_items.isEmpty) _error = e;
      }),
    );
  }

  Future<void> _refresh() async {
    setState(() {
      _items.clear();
      _offset = 0;
      _hasMore = true;
      _firstLoadDone = false;
      _error = null;
    });
    await _loadMore();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis == Axis.vertical &&
        n.metrics.pixels >= n.metrics.maxScrollExtent - 600) {
      _loadMore();
    }
    return false;
  }

  Widget _footer(BuildContext context) => _loading
      ? Padding(
          padding: EdgeInsets.symmetric(vertical: 2.h),
          child: const Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        )
      : _error != null
          ? Padding(
              padding: EdgeInsets.symmetric(vertical: 1.h),
              child: Center(
                child: TextButton(
                  onPressed: _loadMore,
                  child: Text(
                      (AppLocalizations.of(context) ??
                              lookupAppLocalizations(const Locale('en')))
                          .discoverLoadMoreRetry),
                ),
              ),
            )
          : SizedBox(height: 1.h);

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty && _error != null) {
      return NetworkStateView(error: _error, onRetry: _refresh);
    }
    if (_items.isEmpty) {
      if (_error != null) {
        return NetworkStateView(error: _error, onRetry: _refresh);
      }
      return Center(
        child: !_firstLoadDone
            ? const GlyphLoader()
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // An empty shelf is a moment, not a blank: the companion
                  // takes it badly, which reads better than a bare label.
                  if (PackCharacters.momentEnabled(PackMoment.sad))
                    const PackCharacterView(
                      moment: PackMoment.sad,
                      height: 200,
                    ),
                  const SizedBox(height: 8),
                  Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).discoverEmpty),
                ],
              ),
      );
    }
    if (widget.ranking) {
      return RefreshIndicator(
        onRefresh: _refresh,
        child: NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: ListView.builder(
            padding: EdgeInsets.fromLTRB(4.w, 1.h, 4.w, 3.h),
            itemCount: _items.length + 1,
            itemBuilder: (_, i) {
              if (i == _items.length) return _footer(context);
              return RankingListTile(
                rank: i + 1,
                series: _items[i],
                onTap: () => DramaNav.openSeries(context, _items[i]),
              );
            },
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(4.w, 1.h, 4.w, 3.h),
          child: Column(
            children: [
              Wrap(
                spacing: 2.w,
                runSpacing: 2.h,
                children: [
                  for (final s in _items)
                    SeriesPosterCard(
                      series: s,
                      width: 28.5.w,
                      onTap: () => DramaNav.openSeries(context, s),
                    ),
                ],
              ),
              _footer(context),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact horizontal tile used inside the "What's Hot" 3-row grid.
class _HotTile extends StatelessWidget {
  const _HotTile({required this.rank, required this.series, this.onTap});

  final int rank;
  final SeriesModel series;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        children: [
          SizedBox(
            width: 6.w,
            child: Text(
              '$rank',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17.sp,
                fontWeight: FontWeight.w900,
                height: 1,
                color: rank <= 3
                    ? AppTheme.accentBlue
                    : textColor.withValues(alpha: 0.35),
              ),
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child: TileImage(
                imageUrl: series.posterUrl,
                fallbackIcon: Icons.movie_rounded,
                isDark: isDark,
              ),
            ),
          ),
          SizedBox(width: 2.5.w),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BubbleKeepOutZone(
                  child: Text(
                    series.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturedPager extends StatefulWidget {
  const _FeaturedPager({required this.items});
  final List<SeriesModel> items;

  @override
  State<_FeaturedPager> createState() => _FeaturedPagerState();
}

class _FeaturedPagerState extends State<_FeaturedPager> {
  final _controller = PageController(viewportFraction: 0.9);
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The hero strip's height: 26.h at the shipped scale, more when the card's
  /// column needs it. Computed by the card from its own styles, so the number
  /// cannot drift away from what the card paints.
  double _heroHeight(BuildContext context) {
    final cardWidth = 100.w - 3.w;
    var need = 26.h;
    for (final series in widget.items) {
      final h =
          FeaturedHeroCard.requiredHeight(context, series: series, width: cardWidth);
      if (h > need) need = h;
    }
    return need;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        SizedBox(height: 1.h),
        SizedBox(
          // 26.h unless the card's own column needs more at this text scale.
          // The tallest card in the set decides, because the PageView gives
          // every page the same height.
          height: _heroHeight(context),
          child: PageView.builder(
            controller: _controller,
            onPageChanged: (p) => setState(() => _page = p),
            itemCount: widget.items.length,
            itemBuilder: (_, i) => Padding(
              padding: EdgeInsets.symmetric(horizontal: 1.5.w),
              child: FeaturedHeroCard(
                series: widget.items[i],
                onTap: () => DramaNav.openSeries(context, widget.items[i]),
              ),
            ),
          ),
        ),
        SizedBox(height: 1.h),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (int i = 0; i < widget.items.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _page ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == _page
                      ? AppTheme.accentBlue
                      : AppTheme.accentBlue.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
        SizedBox(height: 2.h),
      ],
    );
  }
}

/// Home with no sections: one line of copy where the shelves would be, so a
/// viewer who has nothing to watch is told that instead of being shown chrome
/// and then blank space. Deliberately no companion figure: a second figure on
/// this tab would compete for the one animation slot with the banner above it.
class _EmptyFeed extends StatelessWidget {
  const _EmptyFeed();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    return Padding(
      padding: EdgeInsets.fromLTRB(6.w, 5.h, 6.w, 5.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.movie_filter_outlined,
              size: 26,
              color: isDark
                  ? AppTheme.textSecondaryDark
                  : AppTheme.textSecondaryLight),
          const SizedBox(height: 10),
          Text(
            l10n.discoverEmpty,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: isDark
                  ? AppTheme.textSecondaryDark
                  : AppTheme.textSecondaryLight,
            ),
          ),
        ],
      ),
    );
  }
}

class _GenreResults extends ConsumerWidget {
  const _GenreResults({required this.genreId});
  final String genreId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(discoverSortProvider);
    final async = ref.watch(categorySeriesSortedProvider((genreId, sort)));
    // This widget is a direct child of the home ListView, so its height is
    // unbounded: a flex child (Expanded) here throws "RenderFlex children
    // have non-zero flex but incoming height constraints are unbounded"
    // the moment a genre chip is tapped. The results size to their content
    // and the outer ListView does the scrolling.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DiscoverSortChips(genreId: genreId),
        _results(context, ref, async),
      ],
    );
  }

  Widget _results(BuildContext context, WidgetRef ref,
      AsyncValue<List<SeriesModel>> async) {
    return async.when(
        // riverpod 3 retries a failed provider automatically, and through
        // every retry the state is AsyncLoading with the previous error
        // attached. Without these two flags .when maps that to loading, so the
        // error view is never built and the viewer sits on a spinner. Home has
        // always passed them (async_refresh_builder:32-35); this is the same
        // rule everywhere else.
        skipLoadingOnReload: true,
        skipLoadingOnRefresh: true,
      loading: () => Padding(
        padding: EdgeInsets.all(8.w),
        child: const Center(child: GlyphLoader()),
      ),
      error: (e, __) => NetworkStateView(
        error: e,
        compact: true,
        onRetry: () => ref.invalidate(categorySeriesSortedProvider),
      ),
      // Item 7: the filter bar sits with the results it filters, not on Home.
      data: (items) => items.isEmpty
          ? Padding(
              padding: EdgeInsets.all(8.w),
              child: Center(child: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).discoverGenreEmpty)),
            )
          : _FilterBar(
              items: items,
              builder: (context, filtered) => filtered.isEmpty
                  ? Padding(
                      padding: EdgeInsets.all(8.w),
                      child: Center(
                          child: Text((AppLocalizations.of(context) ??
                              lookupAppLocalizations(const Locale('en')))
                          .genreFilterNoMatch)),
                    )
                  : Padding(
                      padding: EdgeInsets.fromLTRB(4.w, 1.h, 4.w, 0),
                      child: Wrap(
                        key: const Key('genre_results'),
                        spacing: 3.w,
                        runSpacing: 2.h,
                        children: [
                          for (final s in filtered)
                            SeriesPosterCard(
                              series: s,
                              width: 43.w,
                              onTap: () => DramaNav.openSeries(context, s),
                            ),
                        ],
                      ),
                    ),
            ),
    );
  }
}

/// Item 7: duration, language and status filters over the results being
/// browsed. Local state on purpose - a filter is a view of the list in front of
/// the viewer, not a preference to carry to another screen.
class _FilterBar extends StatefulWidget {
  const _FilterBar({required this.items, required this.builder});

  final List<SeriesModel> items;
  final Widget Function(BuildContext, List<SeriesModel>) builder;

  @override
  State<_FilterBar> createState() => _FilterBarState();
}

class _FilterBarState extends State<_FilterBar> {
  int? _maxMinutes;
  String? _language;
  bool? _completed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    final filtered = MoodRows.filter(
      widget.items,
      maxMinutes: _maxMinutes,
      language: _language,
      completed: _completed,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 4.2.h,
          child: ScrollEdgeFade(
            key: const Key('filter_chips_fade'),
            child: ListView(
            key: const Key('filter_chips'),
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 4.w),
            children: [
              _chip(l10n.genreFilterLengthAny, _maxMinutes == null,
                  () => setState(() => _maxMinutes = null)),
              _chip(l10n.genreFilterLength1h, _maxMinutes == 60,
                  () => setState(() => _maxMinutes = 60)),
              _chip(l10n.genreFilterLength2h, _maxMinutes == 120,
                  () => setState(() => _maxMinutes = 120)),
              _chip(l10n.genreFilterLanguageAny, _language == null,
                  () => setState(() => _language = null)),
              for (final lang in const ['en', 'zh', 'ar'])
                _chip(lang.toUpperCase(), _language == lang,
                    () => setState(() => _language = lang)),
              _chip(l10n.genreFilterStatusAny, _completed == null,
                  () => setState(() => _completed = null)),
              _chip(l10n.genreFilterComplete, _completed == true,
                  () => setState(() => _completed = true)),
              _chip(l10n.genreFilterReleasing, _completed == false,
                  () => setState(() => _completed = false)),
            ],
          ),
          ),
        ),
        widget.builder(context, filtered),
      ],
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
        padding: EdgeInsets.only(right: 2.w),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          onSelected: (_) => onTap(),
        ),
      );
}

/// Sort selector for genre results. Only the three orders the catalogue can
/// actually answer are offered; there is no fake "recommended" option.
class DiscoverSortChips extends ConsumerWidget {
  const DiscoverSortChips({super.key, required this.genreId});
  final String genreId;

  static List<(String?, String)> _optionsFor(AppLocalizations l10n) => [
        (null, l10n.sortCatalogue),
        ('views', l10n.sortMostWatched),
        ('newest', l10n.sortNewest),
        ('episodes', l10n.sortShortest),
      ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sel = ref.watch(discoverSortProvider);
    // Same defect as the search sort strip: 4.6.h is 26 dp and the labels
    // ink to 29 dp at 200%, so the fourth Chinese chip ran past the strip and
    // "Catalogue" 12 dp past its bottom. Height follows the scale, floored at
    // the design height.
    return SizedBox(
      height: stripHeightFor(
        context: context,
        design: 4.6.h,
        labelStyle: const TextStyle(fontSize: 14),
      ),
      child: ScrollEdgeFade(
        key: const Key('sort_chips_fade'),
        child: ListView(
        key: const Key('sort_chips'),
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 4.w),
        children: [
          for (final o in _optionsFor((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')))))
            Padding(
              padding: EdgeInsets.only(right: 2.w),
              child: ChoiceChip(
                label: Text(o.$2),
                selected: sel == o.$1,
                onSelected: (_) =>
                    ref.read(discoverSortProvider.notifier).state = o.$1,
              ),
            ),
        ],
      ),
      ),
    );
  }
}

/// "Because you watched X" shelf: same-genre series based on the latest
/// watch-history entry. Hidden until the viewer has watched something.
/// Item 6: the three intent rows (finish in an hour, start here, top ten),
/// built from the catalogue the feed already loaded. A row with nothing behind
/// it is dropped by MoodRows.build(), so a heading never stands over nothing.
class _MoodShelf extends StatelessWidget {
  const _MoodShelf({required this.pool});

  final List<SeriesModel> pool;

  /// The shelf name, from the app's localisations rather than the global
  /// translator. ZT.code is a process-wide variable that can disagree with the
  /// language the widget tree is actually drawing - on a Chinese screen this
  /// shelf read "Finish in an hour" - and a title that contradicts the screen
  /// around it is the same defect as an English string baked into code.
  String _title(BuildContext context, String id) {
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    return switch (id) {
      'finish_in_an_hour' => l10n.moodShelfFinishInAnHour,
      'start_here' => l10n.moodShelfStartHere,
      'top_ten' => l10n.moodShelfTopTen,
      _ => id,
    };
  }

  @override
  Widget build(BuildContext context) {
    final rows = MoodRows.build(pool);
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const Key('mood_shelf'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final row in rows) ...[
          DramaSectionHeader(title: _title(context, row.id)),
          SizedBox(
            height: posterCarouselHeight(context),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: 4.w),
              itemCount: row.series.length,
              separatorBuilder: (_, __) => SizedBox(width: 3.w),
              itemBuilder: (_, i) => SeriesPosterCard(
                series: row.series[i],
                onTap: () => DramaNav.openSeries(context, row.series[i]),
              ),
            ),
          ),
          SizedBox(height: dramaSectionSpacing(context)),
        ],
      ],
    );
  }
}

class _BecauseYouWatched extends StatefulWidget {
  const _BecauseYouWatched();

  @override
  State<_BecauseYouWatched> createState() => _BecauseYouWatchedState();
}

class _BecauseYouWatchedState extends State<_BecauseYouWatched> {
  /// Fetched once per mount. Calling _load() from build() fired two catalogue
  /// requests on every rebuild of Discover and blanked the shelf in between.
  late final Future<HomeSectionModel?> _future = _load();

  Future<HomeSectionModel?> _load() async {
    // Item 5: the shelf is driven by what the viewer FINISHED, not by the last
    // thing they opened. A failed load hides the shelf, exactly like having
    // finished nothing — chosen here, not hidden in the service.
    final hist = (await DramaService.instance.fetchWatchHistory(limit: 20))
        .valueOr(const []);
    if (hist.isEmpty) return null;
    final finished = (await WatchLog.instance.lifetime()).finishedSeriesIds.toSet();
    if (finished.isEmpty) return null;
    final pool = (await DramaService.instance.fetchForYou(limit: 40))
        .valueOr(const []);
    final shelf = shelfFromHistory(
      history: [for (final h in hist) h.series],
      finishedIds: finished,
      pool: pool,
    );
    if (shelf == null) return null;
    return HomeSectionModel(
      id: 'because-you-watched',
      slug: 'because-you-watched',
      // The name of the series they finished, not a sentence around it: the
      // sentence is built where it is drawn, from the screen's own
      // localisations, because "Because you watched X" puts X in a different
      // place in Chinese and a title assembled here would freeze English word
      // order into the model.
      title: shelf.anchor.title,
      sectionType: SectionType.seriesCarousel,
      items: shelf.picks,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<HomeSectionModel?>(
      future: _future,
      builder: (context, snap) {
        final section = snap.data;
        if (section == null) return const SizedBox.shrink();
        return Column(
          key: const Key('because_you_watched'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DramaSectionHeader(
                title: (AppLocalizations.of(context) ??
                        lookupAppLocalizations(const Locale('en')))
                    .discoverBecauseYouWatched(section.title)),
            SizedBox(
              height: posterCarouselHeight(context),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: 4.w),
                itemCount: section.items.length,
                separatorBuilder: (_, __) => SizedBox(width: 3.w),
                itemBuilder: (_, i) => SeriesPosterCard(
                  series: section.items[i],
                  onTap: () => DramaNav.openSeries(context, section.items[i]),
                ),
              ),
            ),
            SizedBox(height: dramaSectionSpacing(context)),
          ],
        );
      },
    );
  }
}

/// True when the app is in Classic. A screen pumped without the character
/// service (tests, previews) counts as a world screen.
bool _classicMode(BuildContext context) {
  try {
    return prov.Provider.of<CharacterService>(context, listen: true).isClassic;
  } catch (_) {
    return false;
  }
}

/// Arena entry on Home. Adds one card; removes nothing. Hidden in Classic.
class _ArenaEntry extends StatelessWidget {
  const _ArenaEntry();
  @override
  Widget build(BuildContext context) {
    // Classic is a plain series app; the Arena belongs to the Worlds layer.
    if (_classicMode(context)) {
      return const SizedBox.shrink();
    }
    return ValueListenableBuilder<bool>(
        valueListenable: HomePrefs.instance.showArena,
        // Two switches, one meaning: the viewer's own preference and the
        // dashboard's `arena.enabled`. Either one off removes the entry.
        builder: (context, on, _) => !on || !HeroConfig.arenaEnabled
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Material(
                  color: const Color(0xFF2B2118),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => DramaNav.pushOnce(context,
                        key: 'arena', builder: (_) => const ArenaScreen()),
                    child: Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Row(children: [
                        Icon(Icons.emoji_events_rounded,
                            color: Color(0xFFE8C77B)),
                        SizedBox(width: 10),
                        Expanded(
                            child: Text(
                                (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).discoverArenaRank,
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5))),
                        Icon(Icons.chevron_right_rounded,
                            color: Colors.white70),
                      ]),
                    ),
                  ),
                ),
              ));
  }
}

/// One-tap "Play now" / "Continue" on Home. Resumes the latest unfinished
/// episode, otherwise starts the first episode of the first featured series.
class _PlayNow extends StatefulWidget {
  const _PlayNow();
  @override
  State<_PlayNow> createState() => _PlayNowState();
}

class _PlayNowState extends State<_PlayNow> {
  bool _busy = false;
  String? _continueTitle;
  int? _continueEpisode;

  @override
  void initState() {
    super.initState();
    _peek();
  }

  Future<void> _peek() async {
    try {
      final h = (await DramaService.instance.fetchWatchHistory(limit: 5))
          .requireValue;
      for (final e in h) {
        if (!e.completed) {
          if (mounted) {
            setState(() {
              _continueTitle = e.series.title;
              _continueEpisode = e.episodeNumber;
            });
          }
          return;
        }
      }
    } catch (_) {}
  }

  Future<void> _go() async {
    if (_busy) return;
    AudioService.instance?.sfx('tap');
    setState(() => _busy = true);
    try {
      final svc = DramaService.instance;
      SeriesModel? series;
      var idx = 0;
      try {
        final h = (await svc.fetchWatchHistory(limit: 5)).requireValue;
        for (final e in h) {
          if (!e.completed) {
            series = e.series;
            idx = (e.episodeNumber - 1).clamp(0, 100000);
            break;
          }
        }
      } catch (_) {}
      if (series == null) {
        final secs = (await svc.fetchHomeSections()).valueOr(const []);
        for (final s in secs) {
          if (s.items.isNotEmpty) {
            series = s.items.first;
            break;
          }
        }
      }
      if (!mounted) return;
      if (series == null) {
        showAppToastInfo(
            context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).discoverNothingToPlay);
        return;
      }
      final eps = (await svc.fetchEpisodes(series.id)).valueOrNull;
      if (!mounted) return;
      if (eps == null || eps.isEmpty) {
        showAppToastInfo(
            context,
            (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).discoverEpisodesLoadFailed);
        return;
      }
      await DramaNav.openPlayer(context,
          series: series,
          episodes: eps,
          startIndex: idx.clamp(0, eps.length - 1));
    } catch (_) {
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Material(
          color: AppTheme.signal,
          elevation: 0,
          shape: const StadiumBorder(),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            onTap: _go,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(children: [
                _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.play_arrow_rounded,
                        color: Colors.white, size: 26),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(
                        _continueTitle == null
                            ? (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).discoverPlayNow
                            : (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')))
                                .discoverContinueLabel(
                                    _continueTitle!, _continueEpisode!),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 15))),
              ]),
            ),
          ),
        ),
      );
}

/// "Continue watching" shelf, first thing on Discover.
///
/// Driven by [continueWatchingProvider] — the server's /me/library/continue
/// endpoint, which returns only in-progress series (limit 12). The previous
/// hand-rolled version scanned the 8 newest watch-history rows for the
/// first unfinished one, so a viewer whose recent rows were all completed
/// lost the shelf even with an unfinished series at row 9, and a network
/// failure was indistinguishable from "nothing to resume".
///
/// One in-progress series renders as the original full-width card; several
/// render as a horizontal shelf of the same cards. Each card shows the
/// poster, the episode and how much is left, and one tap reopens the
/// player on that episode. The player itself seeks to the saved position
/// from the watch-history record, so the card never has to carry it.
/// Renders nothing when there is no unfinished episode, so it is never a
/// decorative empty box.
class ContinueWatchingShelf extends ConsumerWidget {
  const ContinueWatchingShelf({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(continueWatchingProvider);
    return async.when(
        // riverpod 3 retries a failed provider automatically, and through
        // every retry the state is AsyncLoading with the previous error
        // attached. Without these two flags .when maps that to loading, so the
        // error view is never built and the viewer sits on a spinner. Home has
        // always passed them (async_refresh_builder:32-35); this is the same
        // rule everywhere else.
        skipLoadingOnReload: true,
        skipLoadingOnRefresh: true,
      // An auxiliary shelf: while loading (or if it alone fails) it stays
      // invisible — the home feed itself surfaces a real outage.
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (entries) {
        if (entries.isEmpty) return const SizedBox.shrink();
        if (entries.length == 1) return _ResumeCard(entry: entries.first);
        return Padding(
          padding: EdgeInsets.only(top: 1.h),
          child: SizedBox(
            height: 24.w,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: 4.w),
              itemCount: entries.length,
              separatorBuilder: (_, __) => SizedBox(width: 3.w),
              itemBuilder: (_, i) =>
                  _ResumeCard(entry: entries[i], width: 78.w),
            ),
          ),
        );
      },
    );
  }
}

/// One resume card: poster, progress and time left for a single
/// in-progress series, with the tap-to-resume behaviour.
class _ResumeCard extends ConsumerStatefulWidget {
  const _ResumeCard({required this.entry, this.width});

  final WatchHistoryEntry entry;

  /// Fixed width inside the shelf; null = full width (single entry).
  final double? width;

  @override
  ConsumerState<_ResumeCard> createState() => _ResumeCardState();
}

class _ResumeCardState extends ConsumerState<_ResumeCard> {
  bool _busy = false;

  Future<void> _resume() async {
    final e = widget.entry;
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final eps =
          (await DramaService.instance.fetchEpisodes(e.series.id))
              .requireValue;
      if (eps.isEmpty || !mounted) return;
      final idx = (e.episodeNumber - 1).clamp(0, eps.length - 1);
      await DramaNav.openPlayer(context,
          series: e.series, episodes: eps, startIndex: idx);
      if (mounted) setState(() => _busy = false);
      // The finished episode may have completed the series: refresh the
      // shelf from the provider instead of re-scanning history by hand.
      ref.invalidate(continueWatchingProvider);
    } catch (_) {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final e = widget.entry;
    final left = e.durationSeconds > 0
        ? Duration(
            seconds: (e.durationSeconds - e.positionSeconds).clamp(0, 1 << 30))
        : null;
    final leftLabel = left == null
        ? ''
        : left.inMinutes >= 1
            ? l10n.continueWatchingMinLeft(left.inMinutes)
            : l10n.continueWatchingSecLeft(left.inSeconds);
    final card = Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _resume,
        child: Container(
          padding: EdgeInsets.all(2.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: Colors.black.withValues(alpha: 0.35),
            border: Border.all(
                color: AppTheme.brandGold.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 18.w,
                  height: 18.w,
                  child: TileImage(
                        imageUrl: e.series.coverImageUrl,
                        fallbackIcon: Icons.movie_rounded,
                      ),
                ),
              ),
              SizedBox(width: 3.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l10n.continueWatchingTitle,
                        style: TextStyle(
                            color: AppTheme.brandGold,
                            fontSize: 10.5.sp,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4)),
                    SizedBox(height: 0.3.h),
                    Text(e.series.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w700)),
                    SizedBox(height: 0.3.h),
                    Text(
                        [e.progressLabel, leftLabel]
                            .where((s) => s.isNotEmpty)
                            .join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.white70, fontSize: 10.sp)),
                    SizedBox(height: 0.5.h),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: e.episodeProgress,
                        minHeight: 3,
                        backgroundColor: Colors.white24,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                            AppTheme.brandGold),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 2.w),
              Container(
                width: 10.w,
                height: 10.w,
                decoration: const BoxDecoration(
                    shape: BoxShape.circle, color: AppTheme.brandGold),
                child: _busy
                    ? const Padding(
                        padding: EdgeInsets.all(6),
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.black))
                    : const Icon(Icons.play_arrow_rounded,
                        color: Colors.black, size: 22),
              ),
              SizedBox(width: 1.w),
            ],
          ),
        ),
      ),
    );
    final w = widget.width;
    if (w == null) {
      return Padding(
        padding: EdgeInsets.fromLTRB(4.w, 1.h, 4.w, 0),
        child: card,
      );
    }
    return SizedBox(width: w, child: card);
  }
}

/// "Picked for you": the shelf driven by the first-run interest picker.
/// Reads the saved genres and shows that genre's real catalogue shelf. Renders
/// nothing when no interests were chosen (skipped), so a skip leaves Discover
/// exactly as it was.
class _PickedForYou extends ConsumerStatefulWidget {
  const _PickedForYou();

  @override
  ConsumerState<_PickedForYou> createState() => _PickedForYouState();
}

class _PickedForYouState extends ConsumerState<_PickedForYou> {
  List<String> _genres = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    InterestPrefs.genres().then((g) {
      if (mounted) {
        setState(() {
          _genres = g;
          _loaded = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _genres.isEmpty) return const SizedBox.shrink();
    final async = ref.watch(categorySeriesProvider(_genres.first));
    return async.when(
        // riverpod 3 retries a failed provider automatically, and through
        // every retry the state is AsyncLoading with the previous error
        // attached. Without these two flags .when maps that to loading, so the
        // error view is never built and the viewer sits on a spinner. Home has
        // always passed them (async_refresh_builder:32-35); this is the same
        // rule everywhere else.
        skipLoadingOnReload: true,
        skipLoadingOnRefresh: true,
      loading: () => const SizedBox.shrink(),
      // A failed load must say so. An empty box here looked like "the app has
      // nothing for you" when the real cause was no connection.
      error: (e, __) => NetworkStateView(
        error: e,
        compact: true,
        onRetry: () => ref.invalidate(categorySeriesProvider(_genres.first)),
      ),
      data: (items) {
        if (items.isEmpty) return const SizedBox.shrink();
        // This shelf sits on the face, so it obeys the face rule too: the
        // fullest first, nothing with three episodes or fewer. The genre screen
        // it draws from keeps the whole list (face_order.dart).
        final shown = orderFace(items).items.take(12).toList();
        if (shown.isEmpty) return const SizedBox.shrink();
        return Column(
          key: const Key('picked_for_you'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(4.w, 1.5.h, 4.w, 1.h),
              child: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).discoverPickedForYou,
                  style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? AppTheme.textPrimaryDark
                          : AppTheme.textPrimaryLight)),
            ),
            SizedBox(
              height: 32.h,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: 4.w),
                itemCount: shown.length,
                separatorBuilder: (_, __) => SizedBox(width: 3.w),
                itemBuilder: (_, i) => SeriesPosterCard(
                  series: shown[i],
                  width: 28.w,
                  onTap: () => DramaNav.openSeries(context, shown[i]),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
