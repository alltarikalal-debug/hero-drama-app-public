import 'dart:async';
import 'package:drama_now/services/media/video_controller_factory.dart';
import 'package:drama_now/core/bounded_wait.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';
import 'package:video_player/video_player.dart';

import '../../models/drama/short_item.dart';
import '../../models/drama/home_section_model.dart';
import '../../services/app_config_service.dart';
import '../../core/api_result.dart';
import '../../services/drama/drama_service.dart';
import '../../services/haptics_service.dart';
import '../../services/system/wakelock_service.dart';
import '../../widgets/network_state_view.dart';
import '../../widgets/tile_image.dart';
import '../../widgets/top_toast.dart';
import '../../l10n/app_localizations.dart';
import 'drama_navigation.dart';
import '../../widgets/bubble_keepout.dart';
import '../../theme/app_theme.dart';
import '../../theme/world_theme.dart';
import 'widgets/coin_balance_header.dart';

/// A soft shadow behind overlay text. The Shorts caption sits on a full-bleed
/// poster - a bright fire background made the dim grey episode line unreadable -
/// so the text carries its own contrast instead of relying on the artwork.
const List<Shadow> _overlayShadow = [
  Shadow(color: Color(0xCC000000), blurRadius: 10),
];

/// The scrim that keeps the Shorts overlay legible over any poster.
///
/// The hard case is a mid-grey poster, not a white one: the brightest bundled
/// poster (p0007) has a bottom third at luminance 0.48, and mid-grey is where
/// white text loses contrast fastest. A transparent-to-black54 ramp put the
/// episode line at 0.32 opacity there and it measured 3.0:1 against the 4.5:1
/// AA needs (audit 15b); the first repair reached 4.13:1 at 320, still short.
///
/// This ramp reaches 0.80 black at the episode line and 0.94 at the bottom,
/// and starts climbing earlier, because the band immediately above the line -
/// the series title - measured worse than the line itself. The upper half of
/// the poster stays clear, so the artwork is only dimmed where text sits.
const Widget shortsOverlayScrim = DecoratedBox(
  decoration: BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.center,
      end: Alignment.bottomCenter,
      stops: [0.0, 0.35, 0.62, 1.0],
      colors: [
        Colors.transparent,
        Color(0x59000000),
        Color(0xCC000000),
        Color(0xF0000000),
      ],
    ),
  ),
);

/// Episode id -> resolved playback URL.
///
/// The feed resolves through the entitlement-checked playback endpoint, one
/// authenticated round trip per episode. Before this, every page activation
/// paid it again, so swiping back up a page re-resolved a URL that had not
/// changed. Small and bounded: the feed is a window, not a library.
class ShortsUrlCache {
  ShortsUrlCache({this.capacity = 24});

  final int capacity;
  final Map<String, String> _urls = <String, String>{};

  String? get(String episodeId) => _urls[episodeId];

  void put(String episodeId, String url) {
    _urls.remove(episodeId);
    _urls[episodeId] = url;
    while (_urls.length > capacity) {
      _urls.remove(_urls.keys.first);
    }
  }

  void clear() => _urls.clear();

  @visibleForTesting
  int get size => _urls.length;
}

/// The feed's one cache. Tests clear it between cases.
final ShortsUrlCache shortsUrlCache = ShortsUrlCache();

/// SharedPreferences key for the one-time swipe-up hint. It is a hint, not a
/// setting: shown once per install, gone after the first swipe.
const String kShortsSwipeHintSeen = 'shorts_swipe_hint_seen';

/// True when the short's own title adds nothing to the episode label: empty,
/// the English "Episode N" form, or exactly the localized label for that
/// episode ("第1集" in zh). The caption then shows the label once.
bool _titleIsJustTheEpisodeLabel(ShortItem item, AppLocalizations l10n) {
  final t = item.title.trim();
  if (t.isEmpty) return true;
  if (t.toLowerCase().startsWith('episode')) return true;
  return t == l10n.shortsEpisodeNumber(item.episodeNumber).trim();
}

/// Worlds mode (a character is active): [world]. Classic: the fixed [classic]
/// colour exactly as before. No new colour source: [world] is always an
/// AppTheme accent token.
Color _wc(Color classic, Color world) =>
    WorldTheme.accent == null ? classic : world;


/// Round 4: the Shorts tab is a real vertical feed — full-screen clips
/// (one per episode) from GET /shorts with cursor pagination, replacing
/// the old poster grid fed by /for-you.
///
/// Playback resolves through the same entitlement-checked playback
/// endpoint as the full player (locked episodes show their poster + lock
/// state and never fetch a stream). Only the visible page plays; page
/// changes and tab switches pause. Behind the `shorts` feature flag
/// (GET /config features.shorts, default ON).
class ShortsContent extends ConsumerStatefulWidget {
  const ShortsContent({super.key, this.isTabActive = true, this.activeTab});

  /// MainTabs passes its tab index through so clips pause when the user
  /// switches to another tab (IndexedStack keeps this widget mounted).
  /// Kept for tests and for callers that mount this widget on its own.
  final bool isTabActive;

  /// The shell's live tab index. When given, it wins over [isTabActive] and
  /// this widget listens to it, so the shell can rebuild without rebuilding
  /// the feed.
  final ValueListenable<int>? activeTab;

  /// Index of this tab in MainTabs' IndexedStack order.
  static const int tabIndex = 1;

  /// How long the first page may take before the tab stops waiting and offers
  /// a retry. The work is not cancelled; boundedWait drops its result instead,
  /// so a slow-but-successful load cannot leave the tab waiting forever with a
  /// spinner and no words, which is what it used to do.
  @visibleForTesting
  static Duration firstLoadLimit = const Duration(seconds: 12);

  @override
  ConsumerState<ShortsContent> createState() => _ShortsContentState();
}

class _ShortsContentState extends ConsumerState<ShortsContent> {
  final PageController _pageController = PageController();
  final List<ShortItem> _items = [];
  String? _nextCursor;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;
  int _currentIndex = 0;

  /// The one-time swipe-up hint: shown on the first page until the first swipe,
  /// then never again on this install.
  bool _hintVisible = false;

  bool get _flagOff => !AppConfigService.instance.shortsEnabled;

  bool get _isActive =>
      widget.activeTab == null ? widget.isTabActive : widget.activeTab!.value == ShortsContent.tabIndex;

  void _onTabChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.activeTab?.addListener(_onTabChanged);
    if (!_flagOff) _loadFirst();
    _loadHintFlag();
  }

  Future<void> _loadHintFlag() async {
    final seen = (await SharedPreferences.getInstance()).getBool(kShortsSwipeHintSeen) ?? false;
    if (!mounted) return;
    setState(() => _hintVisible = !seen);
  }

  /// The first swipe retires the hint for good.
  void _retireHint() {
    if (!_hintVisible) return;
    setState(() => _hintVisible = false);
    unawaited(SharedPreferences.getInstance()
        .then((p) => p.setBool(kShortsSwipeHintSeen, true)));
  }

  @override
  void dispose() {
    widget.activeTab?.removeListener(_onTabChanged);
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadFirst() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    ApiResult<ShortsPage>? res;
    final settled = await boundedWait(
      DramaService.instance.fetchShorts(limit: 20).then((r) => res = r),
      ShortsContent.firstLoadLimit,
      onError: (e, _) => res = null,
    );
    if (!mounted) return;
    if (!settled || res == null) {
      setState(() {
        _loading = false;
        _error = TimeoutException('shorts first page');
      });
      return;
    }
    // A failed first page is the network error state, not the trial-mode
    // empty message — that message is only for a feed that loaded empty.
    res!.fold(
      onSuccess: (page) => setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _nextCursor = page.nextCursor;
        _loading = false;
      }),
      onFailure: (e) => setState(() {
        _loading = false;
        if (_items.isEmpty) _error = e;
      }),
    );
  }

  Future<void> _loadMore() async {
    final cursor = _nextCursor;
    if (cursor == null || _loadingMore) return;
    _loadingMore = true;
    final res = await DramaService.instance.fetchShorts(cursor: cursor);
    if (!mounted) return;
    // A failed later page keeps the loaded items and the cursor, so the
    // next page-change retries the same page.
    res.fold(
      onSuccess: (page) => setState(() {
        _items.addAll(page.items);
        _nextCursor = page.nextCursor;
      }),
      onFailure: (_) {},
    );
    _loadingMore = false;
  }

  void _onPageChanged(int index) {
    setState(() => _currentIndex = index);
    if (index > 0) _retireHint();
    if (index >= _items.length - 3) _loadMore();
  }

  @override
  Widget build(BuildContext context) {
    if (_flagOff) {
      return Center(child: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).shortsUnavailable));
    }
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            Text(
              (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).shortsLoading,
              key: const ValueKey('shorts-loading-label'),
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        ),
      );
    }
    if (_items.isEmpty && _error != null) {
      return NetworkStateView(error: _error, onRetry: _loadFirst);
    }
    if (_items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '试看模式：短片流暂未加载',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).shortsTrialBody,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _loadFirst, child: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).retry)),
          ],
        ),
      );
    }
    return PageView.builder(
      controller: _pageController,
      scrollDirection: Axis.vertical,
      onPageChanged: _onPageChanged,
      // Builds and keeps the pages either side of the current one, which is
      // what lets the next page initialise its decoder before the swipe
      // finishes. Without it the next page does not exist until it is current.
      allowImplicitScrolling: true,
      itemCount: _items.length,
      itemBuilder: (context, i) => _ShortPage(
        item: _items[i],
        active: _isActive && i == _currentIndex,
        // Exactly one page ahead, never the one behind: one playing decoder
        // plus one initialising decoder is the budget, and a third is how a
        // mid-range phone starts dropping frames.
        preload: _isActive && i == _currentIndex + 1,
        showHint: _isActive && i == 0 && _hintVisible,
      ),
    );
  }
}

/// A single full-screen clip page. Owns its [VideoPlayerController]:
/// created lazily when the page becomes active, paused when it stops
/// being active, disposed with the page.
class _ShortPage extends StatefulWidget {
  const _ShortPage({
    required this.item,
    required this.active,
    this.preload = false,
    this.showHint = false,
  });

  final ShortItem item;
  final bool active;

  /// The page after the current one: initialise its decoder now, never play it.
  final bool preload;

  /// The one-time swipe-up hint, on the first page only.
  final bool showHint;

  @override
  State<_ShortPage> createState() => _ShortPageState();
}

class _ShortPageState extends State<_ShortPage> {
  VideoPlayerController? _controller;
  bool _resolving = false;
  bool _failed = false;

  /// How long a Short may wait for its first frame before it says so. The wait
  /// is bounded, not the work: the decoder keeps going in the background and
  /// its late answer is dropped.
  ///
  /// Before this there was no bound, and a decoder that never answered left
  /// [_resolving] true and [_failed] false for good — the poster rendered with
  /// no spinner, no error and no retry, so the clip silently never played for
  /// the rest of the session. A spinner at least says something is happening;
  /// that was worse.
  static const Duration _initBound = Duration(seconds: 15);
  bool _muted = false;
  bool _liked = false;
  late int _likeCount = widget.item.likeCount;

  /// Time from this page becoming current to the moment it can play. Logged
  /// once per activation so the preload's effect is a number in logcat, not a
  /// claim: `SHORTS stall: <episode> <ms>ms preloaded=true|false`.
  Stopwatch? _stallWatch;
  bool _stallPreloaded = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) {
      _beginStallWatch();
      _ensureController();
    } else if (widget.preload) {
      _ensureController();
    }
  }

  @override
  void didUpdateWidget(_ShortPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _beginStallWatch();
      _ensureController();
      _controller?.play();
    } else if (!widget.active && oldWidget.active) {
      _controller?.pause();
      // The page behind the current one gives its decoder back: one playing
      // plus one preloading is the budget.
      if (!widget.preload) _releaseController();
    } else if (!widget.active && widget.preload && !oldWidget.preload) {
      // Initialise only. Playback starts when the page becomes current.
      _ensureController();
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onControllerValue);
    if (widget.active) WakelockService.instance.release();
    _controller?.dispose();
    super.dispose();
  }

  void _beginStallWatch() {
    _stallPreloaded = _controller?.value.isInitialized ?? false;
    _stallWatch = Stopwatch()..start();
    if (_stallPreloaded) _logStall();
  }

  void _logStall() {
    final w = _stallWatch;
    if (w == null) return;
    _stallWatch = null;
    debugPrint('SHORTS stall: ${widget.item.episodeId} ${w.elapsedMilliseconds}ms preloaded=$_stallPreloaded');
  }

  /// One listener for both jobs: the wakelock follows playback, and the first
  /// frame stops the stall clock.
  void _onControllerValue() {
    final c = _controller;
    // Round 5 (item 1): the Shorts feed holds the wakelock exactly while the
    // visible clip is playing.
    WakelockService.instance.sync(
      isPlaying: widget.active && (c?.value.isPlaying ?? false),
    );
    if (widget.active && _stallWatch != null && (c?.value.isInitialized ?? false)) {
      _logStall();
    }
  }

  /// Give the decoder back. The page keeps its poster, the like state and the
  /// cached URL, so swiping back up re-initialises without a second API call.
  void _releaseController() {
    final c = _controller;
    if (c == null) return;
    c.removeListener(_onControllerValue);
    _controller = null;
    // Clearing this is what lets the page initialise again when the viewer
    // swipes back up to it; _resolving is a one-shot guard per controller.
    _resolving = false;
    unawaited(c.dispose().catchError((Object _) {}));
    if (mounted) setState(() {});
  }

  Future<void> _ensureController() async {
    if (_controller != null || _resolving || _failed) return;
    // Locked episodes never fetch a stream — the poster + lock state is
    // the honest rendering (playback would 403 anyway).
    if (!widget.item.isUnlocked) return;
    _resolving = true;
    // A page re-entered after a swipe back must not pay a second playback
    // round trip for a URL that has not changed.
    final cached = shortsUrlCache.get(widget.item.episodeId);
    final url = cached ??
        await DramaService.instance.getEpisodeVideoUrl(widget.item.episodeId);
    if (!mounted) return;
    if (url == null || url.isEmpty) {
      setState(() => _failed = true);
      return;
    }
    if (cached == null) shortsUrlCache.put(widget.item.episodeId, url);
    final controller = videoControllerFor(url);
    _controller = controller;
    controller.addListener(_onControllerValue);
    try {
      final ready = await boundedWait(controller.initialize(), _initBound);
      if (!ready) {
        debugPrint(
            'SHORTS init: no first frame in ${_initBound.inSeconds}s - offering a retry');
        if (mounted) {
          setState(() {
            _resolving = false;
            _failed = true;
            _controller = null;
          });
        }
        controller.removeListener(_onControllerValue);
        unawaited(controller.dispose().catchError((Object _) {}));
        return;
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (!mounted) return;
    await controller.setLooping(true);
    await controller.setVolume(_muted ? 0.0 : 1.0);
    if (widget.active) {
      final playing = await boundedWait(controller.play(), _initBound);
      if (!playing) {
        debugPrint(
            'SHORTS init: play() did not return in ${_initBound.inSeconds}s - offering a retry');
        if (mounted) {
          setState(() {
            _failed = true;
            _controller = null;
          });
        }
        return;
      }
    }
    if (mounted) setState(() {});
  }

  /// Ask again for the first frame after the wait was given up on. The old
  /// controller is abandoned, not reused: it is the one whose decoder never
  /// answered.
  void _retryVideo() {
    if (_resolving) return;
    final stale = _controller;
    setState(() {
      _failed = false;
      _controller = null;
    });
    if (stale != null) {
      stale.removeListener(_onControllerValue);
      unawaited(stale.dispose().catchError((Object _) {}));
    }
    _ensureController();
  }

  void _togglePlay() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    setState(() {
      if (c.value.isPlaying) {
        c.pause();
      } else {
        c.play();
      }
    });
  }

  Future<void> _toggleMute() async {
    setState(() => _muted = !_muted);
    await _controller?.setVolume(_muted ? 0.0 : 1.0);
  }

  Future<void> _toggleLike() async {
    HapticsService.instance.selection();
    final next = !_liked;
    setState(() {
      _liked = next;
      _likeCount = (_likeCount + (next ? 1 : -1)).clamp(0, 1 << 31);
    });
    // Null covers both "server answered without a count" and a failed
    // call (ApiFailure) — either way the optimistic update is reverted.
    final count = (await DramaService.instance
            .toggleLike(widget.item.seriesId, next))
        .valueOrNull;
    if (!mounted) return;
    if (count != null) {
      setState(() => _likeCount = count);
    } else {
      // Revert the optimistic update on failure.
      setState(() {
        _liked = !next;
        _likeCount = (_likeCount + (next ? -1 : 1)).clamp(0, 1 << 31);
      });
    }
  }

  Future<void> _openFullEpisode() async {
    final detail = (await DramaService.instance
            .fetchSeriesDetail(widget.item.seriesId))
        .valueOrNull;
    if (!mounted) return;
    if (detail == null) {
      showAppToastError(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailLoadFailed);
      return;
    }
    final idx =
        detail.episodes.indexWhere((e) => e.id == widget.item.episodeId);
    await DramaNav.openPlayer(
      context,
      series: detail.series,
      episodes: detail.episodes,
      startIndex: idx < 0 ? 0 : idx,
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final c = _controller;
    final videoReady = c != null && c.value.isInitialized && !_failed;
    // Full-bleed video: no clean landing area, so bubbles wait here.
    return BubbleKeepOutZone(
        child: Stack(
      fit: StackFit.expand,
      children: [
        if (videoReady)
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: c.value.size.width,
              height: c.value.size.height,
              child: VideoPlayer(c),
            ),
          )
        else
          Stack(
            fit: StackFit.expand,
            children: [
              TileImage(
                imageUrl: item.posterUrl ?? item.thumbnailUrl,
                borderRadius: 0,
                fallbackIcon: Icons.movie_outlined,
              ),
              // A clip that never got its first frame used to render as a
              // silent poster with nothing to press. Say so, and let the
              // viewer ask again.
              if (_failed)
                Center(
                  child: Semantics(
                    button: true,
                    label: (AppLocalizations.of(context) ??
                            lookupAppLocalizations(const Locale('en')))
                        .retry,
                    child: IconButton.filledTonal(
                      onPressed: _retryVideo,
                      icon: const Icon(Icons.refresh_rounded),
                      iconSize: 32,
                    ),
                  ),
                ),
            ],
          ),
        shortsOverlayScrim,
        // Tap anywhere on the clip toggles play/pause; double-tap likes it,
        // the gesture people already have from every other short-video feed.
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: videoReady ? _togglePlay : null,
            onDoubleTap: _liked ? null : _toggleLike,
          ),
        ),
        if (videoReady && !c.value.isPlaying && widget.active)
          const Center(
            child:
                Icon(Icons.play_circle_fill, size: 72, color: Colors.white70),
          ),
        if (!item.isUnlocked)
          LockedShortOverlay(item: item, onOpenFull: _openFullEpisode),
        // How far into the clip this page is. Two pixels at the very bottom,
        // under the caption card's own padding, so it costs no layout.
        if (videoReady)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: VideoProgressIndicator(
              c,
              allowScrubbing: false,
              padding: const EdgeInsets.only(top: 2),
              colors: const VideoProgressColors(
                playedColor: Colors.white,
                bufferedColor: Colors.white38,
                backgroundColor: Colors.white12,
              ),
            ),
          ),
        if (widget.showHint)
          const Positioned(
            left: 0,
            right: 0,
            bottom: 96,
            child: IgnorePointer(
              child: ExcludeSemantics(child: ShortsSwipeHint()),
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ShortFeedCard(
            item: item,
            liked: _liked,
            likeCount: _likeCount,
            muted: _muted,
            onLike: _toggleLike,
            onToggleMute: _toggleMute,
            onWatchFull: _openFullEpisode,
          ),
        ),
      ],
    ));
  }
}

/// The locked-state overlay of a Shorts page (SIM-A F2): poster + lock,
/// the episode's identity ("EP n · series"), its unlock cost when the
/// item carries one, and a tappable CTA that routes to the full episode
/// player — the same destination as "Watch full episode", where the
/// actual unlock/paywall flow lives. No in-feed unlocking is done here.
/// Stateless and callback-driven so it is widget-testable.
class LockedShortOverlay extends StatelessWidget {
  const LockedShortOverlay({
    super.key,
    required this.item,
    required this.onOpenFull,
  });

  final ShortItem item;
  final VoidCallback onOpenFull;

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return Center(
      child: InkWell(
        key: const ValueKey('short-locked-cta'),
        onTap: onOpenFull,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_rounded, size: 44, color: Colors.white),
              const SizedBox(height: 8),
              Text(
                item.isVipOnly ? l10n.shortsVipEpisode : l10n.shortsLockedEpisode,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.shortsEpisodeSeries(item.episodeNumber, item.seriesTitle),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              if (!item.isVipOnly && item.coinCost > 0) ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CoinGlyph(size: 15),
                    const SizedBox(width: 4),
                    Text(
                      l10n.shortsUnlockFor(item.coinCost),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white54),
                  borderRadius: BorderRadius.circular(50),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.play_circle_outline,
                        size: 16, color: Colors.white),
                    const SizedBox(width: 6),
                    Text(
                      l10n.shortsWatchFullEpisode,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The overlay UI of a Shorts page (series/episode captions, like + mute
/// rail, "Watch full episode" affordance). Stateless and callback-driven
/// so it is widget-testable without a video controller or network.
class ShortFeedCard extends StatelessWidget {
  const ShortFeedCard({
    super.key,
    required this.item,
    required this.liked,
    required this.likeCount,
    required this.muted,
    required this.onLike,
    required this.onToggleMute,
    required this.onWatchFull,
  });

  final ShortItem item;
  final bool liked;
  final int likeCount;
  final bool muted;
  final VoidCallback onLike;
  final VoidCallback onToggleMute;
  final VoidCallback onWatchFull;

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en')));
    final cta = OutlinedButton.icon(
      key: const ValueKey('short-watch-full'),
      onPressed: onWatchFull,
      icon: const Icon(Icons.play_circle_outline, size: 18),
      label: Text(
        l10n.shortsWatchFullEpisode,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: const BorderSide(color: Colors.white54),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(50),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // D55: IntrinsicHeight bounds the row's height. The card is a
          // bottom-anchored child of an unbounded Stack, so without a bounded
          // row the reservation below only grew the block's box and the title
          // never moved; with it, the block's text stays pinned to the pill and
          // the rail spans the row, count at the top, heart and mute at the
          // bottom.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // D55: the count now sits at the top of the rail, so the
                      // title has to start below it. The reservation is the
                      // count's own text at the ambient scale, hidden - a real
                      // widget's height, not a number: a TextPainter measured
                      // 23 dp where the rendered count is 55.
                      Visibility(
                        visible: false,
                        maintainSize: true,
                        maintainAnimation: true,
                        maintainState: true,
                        child: Text(
                          l10n.shortsLikeCount(likeCount),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: TextStyle(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                      // A catalogue title can arrive as "中文 / English"; Home shows
                      // one language through this same helper, and Shorts printed the
                      // raw field, so the title stayed English over Chinese art even
                      // when the catalogue carried both (audit 15).
                      HomeSectionModel.singleLanguageTitle(item.seriesTitle),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                      color: Colors.white,
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w700,
                      shadows: _overlayShadow,
                      ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                      // The title is only worth composing when it says something
                      // the episode label does not. A zh title is already "第1集",
                      // so the English-prefix guard alone printed "第1集 · 第1集".
                      _titleIsJustTheEpisodeLabel(item, l10n)
                      ? l10n.shortsEpisodeNumber(item.episodeNumber)
                      : l10n.shortsCaptionEpisode(
                      HomeSectionModel.singleLanguageTitle(
                      item.captionTitle),
                      item.episodeNumber),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                      // Was a dim grey 13px: at 800 the poster is full bleed and
                      // the label stayed at phone size, so it read as a caption
                      // that had lost its hierarchy. It scales with the frame now
                      // and carries its own shadow for contrast.
                      color: Colors.white.withValues(alpha: 0.92),
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w500,
                      shadows: _overlayShadow,
                      ),
                      ),
                    ],
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // D55: the count sits above the heart so it can never share
                    // a line with the title. The heart and the mute stay
                    // together at the rail's bottom.
                    ConstrainedBox(
                    // A floor, not a width. The floor keeps the rail from taking
                    // whatever the word is and squeezing the caption; the ceiling
                    // is gone, so at 200% the count stops splitting "No" over
                    // "likes" (D49: 98.2 needed, 57.6 given in English, 76.2 in
                    // Chinese). The title beside it has the slack.
                    constraints: BoxConstraints(minWidth: 18.w),
                    child: Text(
                    key: const ValueKey('short-like-count'),
                    // A bare "0" under the heart read as a broken counter; the
                    // count now says what it counts.
                    l10n.shortsLikeCount(likeCount),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    softWrap: true,
                    style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600,
                    shadows: _overlayShadow,
                    ),
                    ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // D55 a11y: both rail controls carried an icon and no
                        // tooltip, so a screen reader announced them with no
                        // label at all (measured: 48x48, tap, label EMPTY). The
                        // wrapper is the boundary and the IconButton's own
                        // semantics are excluded, so each control is exactly one
                        // node carrying its label, the value where there is one,
                        // the button role and the tap action.
                        Semantics(
                          container: true,
                          button: true,
                          onTap: onLike,
                          label: l10n.detailLike,
                          value: l10n.shortsLikeCount(likeCount),
                          child: ExcludeSemantics(
                            child:                             IconButton(
                            key: const ValueKey('short-like'),
                            onPressed: onLike,
                            icon: Icon(
                            liked ? Icons.favorite : Icons.favorite_border,
                            color: liked ? _wc(const Color(0xFFFF4D6D), AppTheme.accentBlue) : Colors.white,
                            size: 30,
                            ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Semantics(
                          container: true,
                          button: true,
                          onTap: onToggleMute,
                          label: muted ? l10n.shortsUnmute : l10n.shortsMute,
                          child: ExcludeSemantics(
                            child:                             IconButton(
                            key: const ValueKey('short-mute'),
                            onPressed: onToggleMute,
                            icon: Icon(
                            muted ? Icons.volume_off : Icons.volume_up,
                            color: Colors.white,
                            size: 26,
                            ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          cta,
        ],
      ),
    );
  }
}

/// The one-time swipe-up hint on the first page: a chevron over the clip,
/// saying "there is more below" without a line of copy to translate.
///
/// Deliberately static. A repeating animation would hold a ticker for as long
/// as the feed is mounted, and a hint is not worth a frame budget on the screen
/// that is already decoding video. Decorative, so it stays out of semantics;
/// the pager announces itself.
class ShortsSwipeHint extends StatelessWidget {
  const ShortsSwipeHint({super.key});

  @override
  Widget build(BuildContext context) {
    return const Icon(
      Icons.keyboard_arrow_up_rounded,
      size: 40,
      color: Colors.white70,
      shadows: _overlayShadow,
    );
  }
}
