import 'dart:async';
import 'package:drama_now/services/api/video_controller_factory.dart';
import 'package:drama_now/core/bounded_wait.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../models/drama/short_item.dart';
import '../../services/app_config_service.dart';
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
    final res = await DramaService.instance.fetchShorts(limit: 20);
    if (!mounted) return;
    // A failed first page is the network error state, not the trial-mode
    // empty message — that message is only for a feed that loaded empty.
    res.fold(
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
    if (index >= _items.length - 3) _loadMore();
  }

  @override
  Widget build(BuildContext context) {
    if (_flagOff) {
      return Center(child: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).shortsUnavailable));
    }
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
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
      itemCount: _items.length,
      itemBuilder: (context, i) => _ShortPage(
        item: _items[i],
        active: _isActive && i == _currentIndex,
      ),
    );
  }
}

/// A single full-screen clip page. Owns its [VideoPlayerController]:
/// created lazily when the page becomes active, paused when it stops
/// being active, disposed with the page.
class _ShortPage extends StatefulWidget {
  const _ShortPage({required this.item, required this.active});

  final ShortItem item;
  final bool active;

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

  @override
  void initState() {
    super.initState();
    if (widget.active) _ensureController();
  }

  @override
  void didUpdateWidget(_ShortPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _ensureController();
      _controller?.play();
    } else if (!widget.active && oldWidget.active) {
      _controller?.pause();
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_syncWakelock);
    if (widget.active) WakelockService.instance.release();
    _controller?.dispose();
    super.dispose();
  }

  /// Round 5 (item 1): the Shorts feed holds the wakelock exactly
  /// while the visible clip is playing.
  void _syncWakelock() {
    final c = _controller;
    WakelockService.instance.sync(
      isPlaying: widget.active && (c?.value.isPlaying ?? false),
    );
  }

  Future<void> _ensureController() async {
    if (_controller != null || _resolving || _failed) return;
    // Locked episodes never fetch a stream — the poster + lock state is
    // the honest rendering (playback would 403 anyway).
    if (!widget.item.isUnlocked) return;
    _resolving = true;
    final url =
        await DramaService.instance.getEpisodeVideoUrl(widget.item.episodeId);
    if (!mounted) return;
    if (url == null || url.isEmpty) {
      setState(() => _failed = true);
      return;
    }
    final controller = videoControllerFor(url);
    _controller = controller;
    controller.addListener(_syncWakelock);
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
    if (stale != null) unawaited(stale.dispose().catchError((Object _) {}));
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
      showTopToastError(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailLoadFailed);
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
        // Legibility gradient for the overlay.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.center,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.black54],
            ),
          ),
        ),
        // Tap anywhere on the clip toggles play/pause.
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: videoReady ? _togglePlay : null,
          ),
        ),
        if (videoReady && !c.value.isPlaying && widget.active)
          const Center(
            child:
                Icon(Icons.play_circle_fill, size: 72, color: Colors.white70),
          ),
        if (!item.isUnlocked)
          LockedShortOverlay(item: item, onOpenFull: _openFullEpisode),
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
                    const Icon(Icons.monetization_on_outlined,
                        size: 15, color: Color(0xFFFFC107)),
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.seriesTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  (item.title.isEmpty || item.title.toLowerCase().startsWith('episode'))
                      ? (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).shortsEpisodeNumber(item.episodeNumber)
                      : (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).shortsCaptionEpisode(
                          item.captionTitle, item.episodeNumber),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const ValueKey('short-watch-full'),
                  onPressed: onWatchFull,
                  icon: const Icon(Icons.play_circle_outline, size: 18),
                  label: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).shortsWatchFullEpisode),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(50),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: const ValueKey('short-like'),
                onPressed: onLike,
                icon: Icon(
                  liked ? Icons.favorite : Icons.favorite_border,
                  color: liked ? _wc(const Color(0xFFFF4D6D), AppTheme.accentBlue) : Colors.white,
                  size: 30,
                ),
              ),
              Text(
                '$likeCount',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
              const SizedBox(height: 8),
              IconButton(
                key: const ValueKey('short-mute'),
                onPressed: onToggleMute,
                icon: Icon(
                  muted ? Icons.volume_off : Icons.volume_up,
                  color: Colors.white,
                  size: 26,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
