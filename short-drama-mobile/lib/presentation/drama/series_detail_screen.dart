import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/typography.dart';
import '../../core/zt.dart';
import '../../core/synopsis_copy.dart';
import '../../services/hero/share_service.dart';
import '../character/widgets/character_companion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../../core/genre_names.dart';
import '../../l10n/app_localizations.dart';
import '../../models/drama/cast_member.dart';
import '../../models/drama/episode_model.dart';
import '../../models/drama/season_model.dart';
import '../../models/drama/series_model.dart';
import '../../providers/drama/drama_providers.dart';
import '../../services/drama/drama_service.dart';
import '../../services/haptics_service.dart';
import '../../services/media/poster_palette_service.dart';
import '../../widgets/header_glass_chip.dart';
import '../../widgets/network_state_view.dart';
import '../../widgets/tile_image.dart';
import '../../widgets/tile_image_shimmer.dart';
import '../../widgets/top_toast.dart';
import 'drama_navigation.dart';
import 'trailer_screen.dart';
import 'widgets/drama_section.dart';
import 'widgets/episode_tiles.dart';
import 'widgets/series_badge.dart';
import 'widgets/series_feedback.dart';
import 'widgets/series_poster_card.dart';
import 'widgets/poster_marks.dart';
import 'widgets/promo_banner.dart';
import 'widgets/sponsor_strip.dart';
import '../../theme/world_theme.dart';

/// Worlds mode (a character is active): [world]. Classic: the fixed [classic]
/// colour exactly as before. No new colour source: [world] is always an
/// AppTheme accent token.
Color _wc(Color classic, Color world) =>
    WorldTheme.accent == null ? classic : world;


class SeriesDetailScreen extends ConsumerStatefulWidget {
  const SeriesDetailScreen({super.key, required this.seriesId, this.initial});

  final String seriesId;
  final SeriesModel? initial;

  @override
  ConsumerState<SeriesDetailScreen> createState() => _SeriesDetailScreenState();
}

class _SeriesDetailScreenState extends ConsumerState<SeriesDetailScreen> {
  bool? _favOverride;
  bool? _followOverride;
  bool? _likeOverride;
  int? _likeCountOverride;
  bool _expandedSynopsis = false;
  int _selectedSeason = 1;

  /// Round 5 (item 10): dominant poster color tinting the hero
  /// gradient; null = plain theme background (also the fallback when
  /// extraction fails).
  Color? _posterTint;
  String? _paletteRequestedFor;
  final ScrollController _scroll = ScrollController();

  void _loadPalette(SeriesModel s) {
    final url = s.posterUrl ?? s.bannerUrl;
    PosterPaletteService.instance
        .colorFor(seriesId: s.id, posterUrl: url)
        .then((color) {
      if (mounted && color != null && _paletteRequestedFor == s.id) {
        setState(() => _posterTint = color);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    DramaService.instance.incrementView('series', widget.seriesId);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(seriesDetailProvider(widget.seriesId));
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: AppTheme.pageBackground(isDark),
      bottomNavigationBar: PromoBanner(seriesId: widget.seriesId),
      body: detailAsync.when(
        // riverpod 3 retries a failed provider automatically, and through
        // every retry the state is AsyncLoading with the previous error
        // attached. Without these two flags .when maps that to loading, so the
        // error view is never built and the viewer sits on a spinner. Home has
        // always passed them (async_refresh_builder:32-35); this is the same
        // rule everywhere else.
        skipLoadingOnReload: true,
        skipLoadingOnRefresh: true,
        loading: () => _scaffoldWithInitial(isDark),
        error: (e, _) => _errorView(isDark, e),
        data: (detail) {
          if (detail == null) {
            return _errorView(
                isDark, StateError('the server answered without a series'));
          }
          return _content(
            detail.series,
            detail.seasons,
            detail.episodes,
            detail.related,
            detail.cast,
            _favOverride ?? detail.isFavorite,
            _likeOverride ?? detail.isLiked,
            _followOverride ?? detail.isFollowing,
            isDark,
            detail.resumeEpisodeNumber,
            detail.resumeEpisodeId,
          );
        },
      ),
    );
  }

  Widget _scaffoldWithInitial(bool isDark) {
    final s = widget.initial;
    if (s == null) {
      // Deep link or share link: no model to draw yet, but a bare spinner
      // with no back arrow left the viewer nothing to tap while the request
      // ran, and nothing at all when it failed.
      return Stack(children: [
        const Center(child: CircularProgressIndicator()),
        SafeArea(child: _topBar()),
      ]);
    }
    return _content(
        s,
        const [],
        const [],
        const [],
        const [],
        _favOverride ?? false,
        _likeOverride ?? false,
        _followOverride ?? false,
        isDark,
        null,
        null,
        true);
  }

  /// The failure state. This screen is where a viewer is most committed - they
  /// have already picked a show - so it gets the same network view Home uses,
  /// with a retry, instead of a centred line that leaves them nowhere to go.
  Widget _errorView(bool isDark, Object error) => SafeArea(
        child: Column(
          children: [
            _topBar(),
            Expanded(
              child: NetworkStateView(
                error: error,
                onRetry: () =>
                    ref.refresh(seriesDetailProvider(widget.seriesId).future),
              ),
            ),
          ],
        ),
      );

  Widget _content(
    SeriesModel s,
    List<SeasonModel> seasons,
    List<EpisodeModel> episodes,
    List<SeriesModel> related,
    List<CastMember> cast,
    bool isFav,
    bool isLiked,
    bool isFollowing,
    bool isDark,
    int? resumeEp,
    String? resumeId, [
    bool loading = false,
  ]) {
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;

    // Kick off poster-palette extraction once per series (item 10).
    if (_paletteRequestedFor != s.id) {
      _paletteRequestedFor = s.id;
      _loadPalette(s);
    }

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: () =>
              ref.refresh(seriesDetailProvider(widget.seriesId).future),
          child: ListView(
            controller: _scroll,
            padding: EdgeInsets.zero,
            children: [
              _hero(s, episodes, isDark, resumeEp, resumeId,
                  loading: loading),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 4.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 2.h),
                    _actionRow(s, isFav, isLiked, isFollowing),
                    CharacterBanner(
                        pose: 'watching',
                        height: 130,
                        margin: const EdgeInsets.fromLTRB(0, 40, 0, 4),
                        message: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailCompanionMessage),
                    SizedBox(height: 2.h),
                    if (s.synopsis != null && s.synopsis!.isNotEmpty)
                      _synopsis(s, textColor),
                    if (s.tags.isNotEmpty) ...[
                      SizedBox(height: 1.5.h),
                      _tagWrap(s, textColor),
                    ],
                    SizedBox(height: 1.5.h),
                    SeriesFeedback(
                        seriesId: widget.seriesId, textColor: textColor),
                  ],
                ),
              ),
              SizedBox(height: 1.h),
              if (loading && episodes.isEmpty)
                _episodesSkeleton(isDark)
              else
                _episodesSection(s, seasons, episodes, resumeEp, textColor),
              if (cast.isNotEmpty) _castSection(cast, textColor),
              if (related.isNotEmpty)
                _relatedSection(related)
              else if (loading)
                _relatedSkeleton(isDark),
              SizedBox(height: 4.h),
            ],
          ),
        ),
        // Content scrolls under the status bar: once it has moved, an opaque
        // strip behind the clock and battery keeps the text from riding
        // through them. Fades in over the first 60 px of scroll.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: MediaQuery.of(context).padding.top,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _scroll,
              builder: (_, __) {
                final off = _scroll.hasClients ? _scroll.offset : 0.0;
                return Opacity(
                  opacity: (off / 60).clamp(0.0, 1.0),
                  child: ColoredBox(color: AppTheme.pageBackground(isDark)),
                );
              },
            ),
          ),
        ),
        SafeArea(child: _topBar()),
      ],
    );
  }

  Widget _topBar() => Padding(
        padding: EdgeInsets.fromLTRB(4.w, 1.h, 4.w, 0),
        child: Row(
          children: [
            HeaderGlassIconButton(
              isDark: true,
              icon: Icons.arrow_back_ios_new_rounded,
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ],
        ),
      );

  Widget _hero(SeriesModel s, List<EpisodeModel> episodes, bool isDark,
      int? resumeEp, String? resumeId,
      {bool loading = false}) {
    // Item 10: blend the poster's dominant color into the page
    // background for the hero's fade-out base (plain background when
    // no palette is available).
    final pageBg = AppTheme.pageBackground(isDark);
    final heroBase = _posterTint == null
        ? pageBg
        : Color.alphaBlend(_posterTint!.withValues(alpha: 0.45), pageBg);
    // D45 shape study: the art band grows with the text so the name keeps two
    // lines instead of being cut to one. Everything below it moves down by the
    // same amount, and the screen scrolls.
    final bigText = MediaQuery.textScalerOf(context).scale(1.0) >= 1.5;
    final trialLabel = (AppLocalizations.of(context) ??
            lookupAppLocalizations(const Locale('en')))
        .seriesTrialSet(s.totalEpisodes);
    return Stack(
      children: [
        // Item 11: Hero pair with the player's poster backdrop — the
        // tag is unique to this series and only used on this one
        // detail → player path.
        Hero(
          tag: 'series-poster-${s.id}',
          child: SizedBox(
            height: bigText ? 53.h : 44.h,
            width: double.infinity,
            child: TileImage(
              imageUrl: s.bannerUrl,
              fallbackIcon: Icons.movie_rounded,
              borderRadius: 0,
              isDark: isDark,
            ),
          ),
        ),
        // D45 shape study: the mark takes the free top-right corner, clear of
        // the back button (top-left) and out of the title's line band. The
        // title column below is bounded under it, so the two cannot meet at
        // any text scale.
        Positioned(
          right: 4.w,
          top: MediaQuery.of(context).padding.top + 8,
          child: const PosterLogo(size: 34),
        ),
        // D45 shape study: the count chip and the flag are meta, not art.
        // They sit on the meta row below, so they cannot reach the title's
        // line band at any text scale.
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  heroBase.withValues(alpha: 0.4),
                  heroBase,
                ],
                stops: const [0.4, 0.8, 1.0],
              ),
            ),
          ),
        ),
        Positioned(
          left: 4.w,
          right: 4.w,
          top: MediaQuery.of(context).padding.top + 8 + 34 + 0.8.h,
          bottom: 1.h,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Guarded: a series with no badge of its own would otherwise
              // leave the gap under an empty Wrap (the trial badge used to fill
              // it; it is gone).
              if (_allBadges(s).isNotEmpty) ...[
                Wrap(
                  spacing: 1.5.w,
                  children: [
                    for (final b in _allBadges(s)) SeriesBadge(kind: b),
                  ],
                ),
                SizedBox(height: 1.h),
              ],
              Text(
                s.title,
                // R10-F1 (F11): the hero is fixed-height and this column is
                // bottom-anchored — an uncapped title grows up over the art
                // and the floating top bar. Cap + ellipsis, the same
                // pattern FeaturedHeroCard already uses.
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 19.sp,
                  fontWeight: FontWeight.w900,
                  height: 1.1,
                  shadows: const [Shadow(color: Colors.black87, blurRadius: 8)],
                ),
              ),
              SizedBox(height: 0.8.h),
              // D45 shape study: the meta row carries the flag and the count
              // chip. The chip is meta information and the meta text already
              // named the count, so the chip replaces the label instead of
              // repeating it, and nothing opaque shares a line band with the
              // series name.
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      [
                        // The catalogue's Chinese name for the genre when it
                        // has one, in the language this screen is drawing - not
                        // the process-wide code, which can lag the widget tree.
                        if (s.genreName != null)
                          genreLabelFrom(
                              name: s.genreName,
                              nameZh: s.genreNameZh,
                              zh: Localizations.maybeLocaleOf(context)?.languageCode ==
                                  'zh'),
                        if (s.releaseYear != null) '${s.releaseYear}',
                        // A star needs people behind it: with no ratings
                        // there is no average to show, whatever the field
                        // happens to carry.
                        if (s.ratingAvg > 0 && s.ratingCount > 0)
                          '★ ${s.ratingAvg.toStringAsFixed(1)}',
                      ].join('  ·  '),
                      // R10-F1 (F11): same cap for the meta line.
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 9.5.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  SizedBox(width: 1.5.w),
                  CountryFlagChip(code: s.country, fontSize: 12),
                  SizedBox(width: 1.5.w),
                  EpisodeCountChip(count: s.totalEpisodes, fontSize: 12),
                ],
              ),
              if (s.trialSet) ...[
                SizedBox(height: 0.8.h),
                // The trial line sits over poster art that can be white, so the
                // contrast has to come from the surface, not from the art. The
                // pill is opaque (#14101A) and the text is #F5F0FF: 16.8:1 by
                // construction, on a bright poster and on a dark one alike.
                // A translucent scrim was rejected: it only darkens what is
                // already there, so a white poster still wins.
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF14101A),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.white24, width: 0.6),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                        horizontal: 1.5.w, vertical: 0.3.h),
                    child: Text(
                      trialLabel,
                      // D45 shape study: the notice never clips mid-sentence.
                      // One line at 100%, two at large text; the full sentence
                      // is also in the synopsis below the hero.
                      maxLines: bigText ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      // Own-content direction, like the synopsis (D5): the
                      // pill is LTR catalogue copy even in an RTL locale.
                      textDirection: textDirectionFor(trialLabel),
                      style: TextStyle(
                        color: const Color(0xFFF5F0FF),
                        fontSize: 9.sp,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
              ],
              SizedBox(height: 1.5.h),
              _playButton(s, episodes, resumeEp, resumeId, loading: loading),
              if ((s.trailerUrl ?? '').trim().isNotEmpty) ...[
                SizedBox(height: 0.8.h),
                _trailerButton(s),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _playButton(SeriesModel s, List<EpisodeModel> episodes, int? resumeEp,
      String? resumeId,
      {bool loading = false}) {
    // While the episode list is still loading, the hero must not show a
    // live-looking CTA: the disabled FilledButton paints near-black text
    // on a dark translucent pill (unreadable over the poster) and its
    // "Play · 0 EP" label is false until the list lands (V2 audit D6).
    // Render a skeleton pill with the button's footprint instead.
    if (loading && episodes.isEmpty) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return SizedBox(
        width: double.infinity,
        child: _skeletonBox(isDark, height: 5.6.h, radius: 30),
      );
    }
    // S3 (round 2): the hero button used to always start at episode 1 even
    // though the resume episode was fetched and highlighted in the grid.
    // Resolve the resume target exactly (id) or by unique number; the
    // backend now sends resumeEpisodeId, so multi-season ambiguity is gone.
    final startIndex = resolvePlayerStartIndex(
      episodes,
      resumeEpisodeId: resumeId,
      resumeEpisodeNumber: resumeEp,
    );
    final target = episodes.isEmpty ? null : episodes[startIndex];
    final resuming = target != null &&
        ((resumeId != null && target.id == resumeId) ||
            (resumeId == null &&
                resumeEp != null &&
                target.episodeNumber == resumeEp));
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: episodes.isEmpty
            ? null
            : () => DramaNav.openPlayer(context,
                series: s, episodes: episodes, startIndex: startIndex),
        icon: const Icon(Icons.play_arrow_rounded, color: Colors.black),
        label: Text(
          resuming
              ? (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailContinueEpisode(target.episodeNumber)
              : (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailPlayEpisodes(episodes.length),
          style:
              const TextStyle(color: Colors.black, fontWeight: FontWeight.w800),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          padding: EdgeInsets.symmetric(vertical: 1.4.h),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        ),
      ),
    );
  }

  /// The trailer the catalogue carries. `trailerUrl` has been on the model since
  /// it was written and no screen ever played it, so an uploaded trailer reached
  /// nothing. It sits under the play button rather than beside it: the hero row
  /// already overflows at 200% on the action row, and a second control in the
  /// same row would make that worse rather than better.
  Widget _trailerButton(SeriesModel s) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        key: const Key('series_trailer_button'),
        onPressed: () => TrailerScreen.open(context,
            title: s.title, trailerUrl: s.trailerUrl!.trim()),
        icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
        label: Text((AppLocalizations.of(context) ??
                lookupAppLocalizations(const Locale('en')))
            .seriesTrailer),
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: const BorderSide(color: Colors.white38),
          padding: EdgeInsets.symmetric(vertical: 1.0.h),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        ),
      ),
    );
  }

  Widget _actionRow(SeriesModel s, bool isFav, bool isLiked, bool isFollowing) {
    final likeCount = _likeCountOverride ?? s.likeCount;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _action(
          icon: isFav ? Icons.check_rounded : Icons.add_rounded,
          label: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).tabMyList,
          active: isFav,
          onTap: () async {
            HapticsService.instance.selection();
            final add = !isFav;
            setState(() => _favOverride = add);
            final result = (await DramaService.instance
                    .toggleFavorite(s.id, add))
                .valueOrNull;
            if (!mounted) return;
            // toggleFavorite returns the resulting state on success and
            // null on failure, so BOTH paths can now tell the truth: a
            // failed REMOVE used to fall through to the "Removed from My
            // List" success toast while the series stayed on the server
            // and resurrected on the next fetch. Roll back either way.
            if (result == null) {
              setState(() => _favOverride = isFav);
              showAppToastError(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailMyListUpdateFailed);
              return;
            }
            ref.invalidate(myListProvider);
            showAppToastSuccess(
                context,
                add ? (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailAddedToMyList : (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailRemovedFromMyList);
          },
        ),
        _action(
          icon:
              isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          label: likeCount > 0 ? _fmtK(likeCount) : (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailLike,
          active: isLiked,
          activeColor: _wc(const Color(0xFFFF4D6D), AppTheme.accentBlue),
          onTap: () => _toggleLike(s, isLiked, likeCount),
        ),
        _action(
          icon: isFollowing
              ? Icons.notifications_active_rounded
              : Icons.notifications_none_rounded,
          label: isFollowing ? (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailFollowing : (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailFollow,
          active: isFollowing,
          onTap: () async {
            // Wiring v2: toggleFollow + POST /series/:id/follow + the
            // server's isFollowing flag all existed, but no control ever
            // called them (v1 row 42's claimed UI entry did not exist).
            // Mirrors the My List handler: toggleFollow returns the
            // requested state on success, so only the follow (add) path
            // can distinguish failure — roll that path back on failure.
            final follow = !isFollowing;
            setState(() => _followOverride = follow);
            final ok =
                (await DramaService.instance.toggleFollow(s.id, follow))
                    .valueOr(false);
            if (!mounted) return;
            if (follow && !ok) {
              setState(() => _followOverride = isFollowing);
              showAppToastError(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailFollowUpdateFailed);
              return;
            }
            showAppToastSuccess(
                context,
                follow ? (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailFollowingSeries : (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailUnfollowed);
          },
        ),
        _action(
          icon: Icons.share_outlined,
          label: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).rewardShare,
          onTap: () => _shareSeries(s),
        ),
        // Round 4 (user decision): the Download action is REMOVED, not
        // built — the user explicitly does not want offline downloads, and
        // the old control was a toast-only dead end ("Downloads are a VIP
        // feature" with no pipeline behind it). No download/offline code
        // exists anywhere in the app; do not re-add a placeholder control.
      ],
    );
  }

  Future<void> _toggleLike(SeriesModel s, bool isLiked, int likeCount) async {
    HapticsService.instance.selection();
    final like = !isLiked;
    // Optimistic update.
    setState(() {
      _likeOverride = like;
      _likeCountOverride = (likeCount + (like ? 1 : -1)).clamp(0, 1 << 31);
    });
    // Null = the like was not confirmed (server refusal or a failed
    // call); either way the optimistic update is reverted below.
    final newCount =
        (await DramaService.instance.toggleLike(s.id, like)).valueOrNull;
    if (!mounted) return;
    if (newCount != null) {
      setState(() => _likeCountOverride = newCount);
    } else {
      // Revert on failure.
      setState(() {
        _likeOverride = isLiked;
        _likeCountOverride = likeCount;
      });
      showAppToastError(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailLikeUpdateFailed);
    }
  }

  Future<void> _shareSeries(SeriesModel s) async {
    // Credit share missions on the server (fire-and-forget).
    DramaService.instance.shareSeries(s.id);
    final parts = <String>[
      (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailShareText(s.title),
      if (s.tagline != null && s.tagline!.isNotEmpty) s.tagline!,
    ];
    try {
      if (mounted) {
        await HeroShare.showSheet(context, title: s.title, seriesId: s.id.toString());
        return;
      }
      await SharePlus.instance.share(ShareParams(text: parts.join('\n')));
    } catch (_) {
      if (mounted) showAppToastError(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailShareFailed);
    }
  }

  Widget _action({
    required IconData icon,
    required String label,
    bool active = false,
    Color? activeColor,
    VoidCallback? onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = active
        ? (activeColor ?? AppTheme.accentBlue)
        : (isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          SizedBox(height: 0.5.h),
          Text(label,
              style: TextStyle(
                  color: color.withValues(alpha: 0.85), fontSize: 8.5.sp)),
        ],
      ),
    );
  }

  Widget _synopsis(SeriesModel s, Color textColor) {
    // The catalogue sends the synopsis with its Chinese segment still
    // in it ("Modern family / 现代家庭. Trial set: ...").
    //
    // The trial sentence is the page's own line and it already prints in the
    // meta row above, so a synopsis that repeats it made the page say the same
    // thing twice, one line apart. The meta row keeps it; the synopsis loses
    // its duplicate and keeps its own words.
    final text = stripTrialSetLine(ztOneLanguage(s.synopsis!));
    return GestureDetector(
      onTap: () => setState(() => _expandedSynopsis = !_expandedSynopsis),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            // The synopsis is catalogue copy in its own language; under an
            // RTL locale the ambient directionality reorders its trailing
            // punctuation to the wrong end of the line (V2 audit D5).
            textDirection: textDirectionFor(text),
            maxLines: _expandedSynopsis ? null : 3,
            overflow: _expandedSynopsis ? null : TextOverflow.ellipsis,
            style: TextStyle(
              color: textColor.withValues(alpha: 0.75),
              fontSize: 10.sp,
              height: 1.4,
            ),
          ),
          SizedBox(height: 0.5.h),
          Text(
            _expandedSynopsis ? (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailShowLess : (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailShowMore,
            style: TextStyle(
                color: AppTheme.accentBlue,
                fontSize: 9.sp,
                fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _tagWrap(SeriesModel s, Color textColor) {
    return Wrap(
      spacing: 2.w,
      runSpacing: 1.h,
      children: [
        for (final tag in s.tags)
          Container(
            padding: EdgeInsets.symmetric(horizontal: 3.w, vertical: 0.5.h),
            decoration: BoxDecoration(
              color: textColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(tag,
                style: TextStyle(
                    color: textColor.withValues(alpha: 0.75), fontSize: 9.sp)),
          ),
      ],
    );
  }

  Widget _episodesSection(SeriesModel s, List<SeasonModel> seasons,
      List<EpisodeModel> episodes, int? resumeEp, Color textColor) {
    if (episodes.isEmpty) return const SizedBox.shrink();

    final multiSeason = seasons.length > 1;
    // Clamp the selected season to a valid value.
    final available = seasons.map((e) => e.seasonNumber).toSet();
    final selected = available.contains(_selectedSeason)
        ? _selectedSeason
        : (seasons.isNotEmpty ? seasons.first.seasonNumber : 1);

    final shown = multiSeason
        ? episodes.where((e) => e.seasonNumber == selected).toList()
        : episodes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SponsorStrip(seriesId: s.id),
        DramaSectionHeader(
          title: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailEpisodes,
          subtitle: multiSeason
              ? (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailSeasonsEpisodes(seasons.length, episodes.length)
              : (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailEpisodesCount(episodes.length),
        ),
        if (multiSeason) _seasonSelector(seasons, selected, textColor),
        Padding(
          padding: EdgeInsets.fromLTRB(4.w, multiSeason ? 1.5.h : 0, 4.w, 0),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 5,
              childAspectRatio: 1,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: shown.length,
            itemBuilder: (_, i) => EpisodeGridTile(
              episode: shown[i],
              selected: resumeEp != null &&
                  shown[i].episodeNumber == resumeEp &&
                  (!multiSeason || shown[i].seasonNumber == selected),
              // S4 (round 2): open with the FULL episode list (global index),
              // not the season-filtered sublist — otherwise swipe/auto-next
              // were trapped inside one season and the player's sheet
              // counted only that season. Single-season series (the norm)
              // are unaffected: shown == episodes there.
              onTap: () => DramaNav.openPlayer(context,
                  series: s,
                  episodes: episodes,
                  startIndex: episodes.indexWhere((e) => e.id == shown[i].id)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _seasonSelector(
      List<SeasonModel> seasons, int selected, Color textColor) {
    return SizedBox(
      height: 4.5.h,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 4.w),
        itemCount: seasons.length,
        separatorBuilder: (_, __) => SizedBox(width: 2.5.w),
        itemBuilder: (_, i) {
          final season = seasons[i];
          final active = season.seasonNumber == selected;
          return GestureDetector(
            onTap: () => setState(() => _selectedSeason = season.seasonNumber),
            child: Container(
              alignment: Alignment.center,
              padding: EdgeInsets.symmetric(horizontal: 4.w),
              decoration: BoxDecoration(
                gradient: active ? AppTheme.proBadgeGradient : null,
                color: active ? null : textColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                season.displayTitle,
                style: TextStyle(
                  color: active ? Colors.black87 : textColor,
                  fontSize: 10.5.sp,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _skeletonBox(bool isDark,
      {double? width, double? height, double radius = 8}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: TileImageShimmer(isDark: isDark),
      ),
    );
  }

  Widget _episodesSkeleton(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DramaSectionHeader(title: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailEpisodes),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 4.w),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 5,
              childAspectRatio: 1,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: 15,
            itemBuilder: (_, __) => _skeletonBox(isDark, radius: 10),
          ),
        ),
      ],
    );
  }

  Widget _relatedSkeleton(bool isDark) {
    final w = posterCardWidth(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 2.h),
        DramaSectionHeader(title: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailMoreLikeThis),
        SizedBox(
          height: posterCarouselHeight(context),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 4.w),
            itemCount: 4,
            separatorBuilder: (_, __) => SizedBox(width: 3.w),
            itemBuilder: (_, __) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _skeletonBox(isDark, width: w, height: w * 4 / 3, radius: 12),
                SizedBox(height: 0.8.h),
                _skeletonBox(isDark, width: w * 0.85, height: 1.4.h, radius: 4),
                SizedBox(height: 0.5.h),
                _skeletonBox(isDark, width: w * 0.5, height: 1.2.h, radius: 4),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _castSection(List<CastMember> cast, Color textColor) {
    // A name may take two lines (D50, second pass). One line at 200% cut
    // "Jonathan Whitfield" mid-glyph, and a cut name is worse than a taller
    // strip: a person's name is readable at the size they chose.
    const nameLines = 2;
    final maxChipWidth = MediaQuery.sizeOf(context).width - 8.w;
    // Named faces, not the ambient default: the cast names painted in the
    // fallback face while the rest of the screen was in Inter (seen in a 200%
    // frame at 320, where every name was a row of boxes). GoogleFonts.inter is
    // what the rank column and the section headers use, so the strip and the
    // screen cannot end up in different faces.
    final nameStyle = GoogleFonts.inter(
            fontSize: 11, fontWeight: FontWeight.w600, color: textColor)
        .copyWith(fontFamilyFallback: AppType.fallback);
    final roleStyle = GoogleFonts.inter(
            fontSize: 10, color: textColor.withValues(alpha: 0.6))
        .copyWith(fontFamilyFallback: AppType.fallback);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 2.h),
        DramaSectionHeader(title: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailCast),
        SingleChildScrollView(
          // A Row, not a fixed-height horizontal ListView: the strip takes the
          // height of its tallest chip instead of a number that has to guess
          // how many lines a name takes. 14.h held at 100% and overflowed at
          // 320/200%; a measured height still came up 14 px short because a
          // TextPainter and the painted face do not agree on line height. The
          // Row has no opinion to get wrong.
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: 4.w),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < cast.length; i++) ...[
                if (i > 0) SizedBox(width: 3.w),
                Builder(builder: (context) {
                  final m = cast[i];
                  return ConstrainedBox(
                    // A floor, not a width (D50). At 57.6 dp and one line, a cast
                    // name had nowhere to go: "Jonathan Whitfield" needs 200.2 at
                    // 200% and painted 56.9, "李梦琪" painted two of three
                    // characters. A cast name has no screen behind it, so the cut
                    // half is unreachable text; the column takes the width the
                    // name needs instead.
                    constraints:
                        BoxConstraints(minWidth: 18.w, maxWidth: maxChipWidth),
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 7.w,
                          backgroundColor: textColor.withValues(alpha: 0.12),
                          backgroundImage: m.personImageUrl != null &&
                                  m.personImageUrl!.isNotEmpty
                              ? NetworkImage(m.personImageUrl!)
                              : null,
                          child:
                              m.personImageUrl == null || m.personImageUrl!.isEmpty
                                  ? Icon(Icons.person,
                                      color: textColor.withValues(alpha: 0.5))
                                  : null,
                        ),
                        SizedBox(height: 0.8.h),
                        Text(
                          m.personName,
                          maxLines: nameLines,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: nameStyle,
                        ),
                        if (m.characterName != null && m.characterName!.isNotEmpty)
                          Text(
                            m.characterName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: roleStyle,
                          ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _relatedSection(List<SeriesModel> related) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 2.h),
        DramaSectionHeader(title: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailMoreLikeThis),
        SizedBox(
          height: posterCarouselHeight(context),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 4.w),
            itemCount: related.length,
            separatorBuilder: (_, __) => SizedBox(width: 3.w),
            itemBuilder: (_, i) => SeriesPosterCard(
              series: related[i],
              onTap: () => DramaNav.openSeries(context, related[i]),
            ),
          ),
        ),
      ],
    );
  }

  List<SeriesBadgeKind> _allBadges(SeriesModel s) {
    final list = <SeriesBadgeKind>[];
    if (s.isVipOnly) list.add(SeriesBadgeKind.vip);
    if (s.isExclusive) list.add(SeriesBadgeKind.exclusive);
    if (s.isHot) list.add(SeriesBadgeKind.hot);
    if (s.isNew) list.add(SeriesBadgeKind.newRelease);
    if (s.isDubbed) list.add(SeriesBadgeKind.dubbed);
    return list;
  }

  String _fmtK(int v) =>
      v >= 1000 ? '${(v / 1000).toStringAsFixed(v >= 10000 ? 0 : 1)}K' : '$v';
}
