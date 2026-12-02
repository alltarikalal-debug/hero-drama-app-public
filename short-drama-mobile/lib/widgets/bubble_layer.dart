import '../core/zt.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:provider/provider.dart';

import '../core/app_knobs.dart';
import '../core/app_navigator.dart';
import '../core/qa_autopilot.dart';
import '../models/drama/series_model.dart';
import '../presentation/drama/drama_navigation.dart';
import '../presentation/drama/widgets/coin_balance_header.dart';
import '../providers/drama/drama_providers.dart'
    show rewardsProvider, coinBalanceProvider;
import '../services/audio_service.dart';
import '../services/drama/drama_service.dart';
import '../services/level_service.dart';
import '../services/user_provider.dart';
import '../services/weather_service.dart';
import 'app_header.dart';
import 'bubble_keepout.dart';
import 'tile_image.dart';

/// Floating poster bubbles (replaces the lantern).
///
/// Every bubble shows the poster of a REAL series, read live from the
/// catalogue ([DramaService.fetchForYou] -> [SeriesModel.posterUrl]). Nothing
/// is copied: change a series cover in the catalogue and the bubbles change
/// on their next spawn (the list is re-read every [AppKnobs.bubbleCatalogueTtlSeconds]).
///
/// Two jobs per bubble:
///  * coin source: tapping pops it and pays 1 coin (daily cap
///    [AppKnobs.lanternCoinsPerDay], same ledger as every other earn path);
///  * ad for the series: after the pop a "Watch <title>" chip stays for a few
///    seconds; tapping it opens that series' page. When the daily coin cap is
///    reached the bubble still pops and still offers the series.
/// Never over the player, dialogs or the paywall, never in calm mode (see
/// [WeatherService.blocked]).
class BubbleLayer extends StatefulWidget {
  const BubbleLayer({super.key, this.checkEvery, this.spawnPercent});
  final Duration? checkEvery;
  final int? spawnPercent;

  /// Test hooks.
  static Future<({int coins, int balance})?> Function()? claimOverride;
  static Future<List<SeriesModel>> Function()? catalogueOverride;
  static void Function(SeriesModel)? openOverride;

  /// Poster bubbles never get bigger than this, whatever the screen: 22% of
  /// the width at 320, so a bubble can never swallow a card or a button.
  static double sizeFor(Size screen) =>
      math.min(80.0, math.max(56.0, screen.width * 0.22));

  /// Edge margin, so a bubble floats instead of hugging the screen border.
  static const double kEdgeMargin = 10;

  /// Room kept for the sideways sway when a lane is checked against the
  /// keep-out zones, so a bubble that passed the check stays clear while it
  /// drifts.
  static const double kSway = 8;

  @override
  State<BubbleLayer> createState() => _BubbleLayerState();
}

class _B {
  _B(this.series, this.x, TickerProvider v, int ms)
      : c = AnimationController(vsync: v, duration: Duration(milliseconds: ms));
  final SeriesModel series;
  final double x;
  final AnimationController c;
  bool popped = false;
  bool coin = false;
  bool offer = false; // show the "Watch" chip
  bool settled = false; // stopped drifting: drawn fully opaque
  Offset at = Offset.zero;
}

class _BubbleLayerState extends State<BubbleLayer>
    with TickerProviderStateMixin {
  Timer? _timer;
  final _rand = math.Random();
  final List<_B> _bubbles = [];
  List<SeriesModel> _cat = const [];
  DateTime _catAt = DateTime.fromMillisecondsSinceEpoch(0);

  late final AnimationController _fly = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 750));
  bool _flying = false;
  Offset _from = Offset.zero, _to = Offset.zero;

  @override
  void initState() {
    super.initState();
    QaAutopilot.start();
    _timer = Timer.periodic(
        widget.checkEvery ??
            const Duration(seconds: AppKnobs.bubbleCheckSeconds),
        (_) => spawn());
  }

  @visibleForTesting
  void debugForgetCatalogue() => _catAt = DateTime.fromMillisecondsSinceEpoch(0);

  Future<List<SeriesModel>> _catalogue() async {
    final fresh = DateTime.now().difference(_catAt).inSeconds <
        AppKnobs.bubbleCatalogueTtlSeconds;
    if (_cat.isNotEmpty && fresh) return _cat;
    final list = await (BubbleLayer.catalogueOverride ??
        () => DramaService.instance.fetchForYou(limit: 30))();
    _cat = [
      for (final s in list)
        if ((s.posterUrl ?? '').isNotEmpty) s
    ];
    _catAt = DateTime.now();
    return _cat;
  }

  /// Routes where the floating reward bubbles belong: the browsing tabs.
  /// Everywhere else (onboarding, login, companion choice, player, paywall,
  /// legal pages) a 72px poster circle landing on top of a card covered text
  /// and looked like a stray avatar.
  static const browsingRoutes = <String>{'/', '/home', '/main-tabs'};

  bool _onBrowsingRoute() {
    final route = currentRouteName;
    if (route == null) return true; // unknown yet: behave as before
    return browsingRoutes.contains(route);
  }

  /// Drops any bubble still rising when the viewer leaves a browsing screen.
  void _clearBubbles() {
    if (_bubbles.isEmpty) return;
    for (final b in List<_B>.from(_bubbles)) {
      b.c.dispose();
    }
    if (mounted) setState(() => _bubbles.clear());
  }

  /// Starts a bubble if allowed. Returns whether one started.
  /// Every spawn attempt logs one line, so a QA run can answer "why is there
  /// no bubble" from the log instead of from pixels.
  void _logSpawn(String reason) {
    debugPrint('BUBBLE_SPAWN $reason active=${_bubbles.length}');
  }

  Future<bool> spawn({bool force = false}) async {
    final w = WeatherService.instance;
    if (w.blocked || w.calm || !mounted) {
      _logSpawn(w.calm ? 'skip_calm' : (w.blocked ? 'skip_blocked' : 'skip_unmounted'));
      return false;
    }
    if (!_onBrowsingRoute()) {
      _clearBubbles();
      _logSpawn('skip_route');
      return false;
    }
    if (_bubbles.length >= AppKnobs.bubbleMaxAtOnce) {
      _logSpawn('skip_max_at_once');
      return false;
    }
    final pct = widget.spawnPercent ?? AppKnobs.bubbleSpawnPercent;
    if (!force && _rand.nextInt(100) >= pct) {
      _logSpawn('skip_roll_$pct');
      return false;
    }
    final cat = await _catalogue();
    if (cat.isEmpty || !mounted || w.blocked) {
      _logSpawn(cat.isEmpty ? 'skip_no_catalogue' : 'skip_after_await');
      return false;
    }
    // Re-check after the await: two rolls can overlap while the catalogue loads.
    if (_bubbles.length >= AppKnobs.bubbleMaxAtOnce) {
      _logSpawn('skip_max_at_once_after_await');
      return false;
    }
    final lane = _freeLane(MediaQuery.of(context).size);
    if (lane == null) {
      _logSpawn('skip_no_free_lane');
      return false;
    }
    final s = cat[_rand.nextInt(cat.length)];
    final b = _B(s, lane, this, AppKnobs.bubbleRiseSeconds * 1000);
    b.c.addStatusListener((st) {
      if (st != AnimationStatus.completed || b.popped || b.settled) return;
      // Settle: the bubble stops at the top of its drift, becomes fully
      // opaque, and stays that way for the offer window before it leaves.
      setState(() => b.settled = true);
      Timer(const Duration(seconds: AppKnobs.bubbleOfferSeconds), () {
        if (mounted && _bubbles.contains(b) && !b.popped) _remove(b);
      });
    });
    _logSpawn(_yieldedLane
        ? 'ok_yielded lane=${lane.toStringAsFixed(3)}'
        : 'ok lane=${lane.toStringAsFixed(3)}');
    _yieldedLane = false;
    setState(() => _bubbles.add(b));
    b.c.forward(from: 0);
    return true;
  }

  void _remove(_B b) {
    b.c.dispose();
    if (mounted) setState(() => _bubbles.remove(b));
  }

  Offset _pos(_B b, Size size) {
    final s = BubbleLayer.sizeFor(size);
    if (AppKnobs.bubbleQaPinned) {
      return Offset(size.width / 2 - s / 2, size.height * 0.45);
    }
    final t = b.c.value;
    final y = size.height + 20 - t * (size.height * 0.95);
    final x = _laneX(b, size) + math.sin(t * 11 + b.x * 7) * 6;
    return Offset(x, y);
  }

  /// Resting x for a bubble. [b.x] is 0..1 inside the band the safe margins
  /// leave free, so a bubble never touches an edge.
  double _laneX(_B b, Size size) {
    final s = BubbleLayer.sizeFor(size);
    final lo = BubbleLayer.kEdgeMargin;
    final hi = size.width - s - BubbleLayer.kEdgeMargin;
    if (hi <= lo) return lo;
    return lo + b.x * (hi - lo);
  }

  /// Picks a horizontal lane whose whole vertical path is clear of every
  /// keep-out zone. Returns null when the screen has no free lane right now,
  /// in which case no bubble spawns: covering the Play button is worse than
  /// showing one bubble fewer.
  double? _freeLane(Size screen) {
    final s = BubbleLayer.sizeFor(screen);
    final span = screen.width - s - BubbleLayer.kEdgeMargin * 2;
    if (span <= 0) return null;
    Rect corridorFor(double cand) {
      final x = BubbleLayer.kEdgeMargin + cand * span;
      return Rect.fromLTRB(
          x - BubbleLayer.kSway, 0, x + s + BubbleLayer.kSway, screen.height);
    }

    for (var i = 0; i < 24; i++) {
      final cand = _rand.nextDouble();
      if (!BubbleKeepOut.hits(corridorFor(cand))) return cand;
    }
    // A random sweep can miss a narrow gap, so walk the band deterministically
    // before giving up on the screen.
    for (var i = 0; i <= 48; i++) {
      final cand = i / 48;
      if (!BubbleKeepOut.hits(corridorFor(cand))) return cand;
    }
    // Nothing is clear: some zone spans the full width (a wide banner, a
    // shelf's text row, a weather overlay). Refusing forever means the feature
    // never fires at all, which is worse than a bubble grazing one control, so
    // take the lane that covers the least. Logged as yielded so QA can see it.
    var best = 0.5;
    var bestArea = double.infinity;
    for (var i = 0; i <= 48; i++) {
      final cand = i / 48;
      var area = 0.0;
      for (final z in BubbleKeepOut.zones) {
        final overlap = corridorFor(cand).intersect(z.inflate(8));
        if (!overlap.isEmpty) area += overlap.width * overlap.height;
      }
      if (area < bestArea) {
        bestArea = area;
        best = cand;
      }
    }
    _yieldedLane = true;
    return best;
  }

  /// Set when [_freeLane] had to take the least-covered lane because every
  /// lane was blocked. The next spawn log reports it.
  bool _yieldedLane = false;

  Future<void> _pop(_B b) async {
    if (b.popped) return;
    final size = MediaQuery.of(context).size;
    final p = _pos(b, size);
    b.c.stop();
    UserProvider? up;
    try {
      up = context.read<UserProvider>();
    } catch (_) {}
    setState(() {
      b.popped = true;
      b.offer = true;
      b.at = p;
    });
    final coin =
        await (BubbleLayer.claimOverride ?? DramaService.instance.claimLanternCoin)();
    await LevelService().recordBonusXp(8);
    AudioService.instance?.sfx('success');
    if (!mounted) return;
    setState(() => b.coin = coin != null);
    if (coin != null) {
      final bs = BubbleLayer.sizeFor(size);
      _from = Offset(p.dx + bs / 2, p.dy + bs / 2);
      _to = CoinTarget.rect()?.center ?? Offset(size.width - 60, 50);
      setState(() => _flying = true);
      await _fly.forward(from: 0);
      up?.applyCoinBalance(coin.balance);
      try {
        final c = ProviderScope.containerOf(context, listen: false);
        c.invalidate(rewardsProvider);
        c.invalidate(coinBalanceProvider);
      } catch (_) {}
      if (mounted) setState(() => _flying = false);
    }
    Timer(const Duration(seconds: AppKnobs.bubbleOfferSeconds), () {
      if (mounted && _bubbles.contains(b)) _remove(b);
    });
  }

  void _open(_B b) {
    final s = b.series;
    _remove(b);
    final open = BubbleLayer.openOverride;
    if (open != null) return open(s);
    final ctx = appNavigatorKey.currentContext;
    if (ctx != null) DramaNav.openSeries(ctx, s);
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final b in _bubbles) {
      b.c.dispose();
    }
    _fly.dispose();
    super.dispose();
  }

  Widget _bubble(_B b, Size screen) {
    final s = BubbleLayer.sizeFor(screen);
    return Opacity(
      opacity: b.settled ? 1.0 : 0.82,
      child: SizedBox(
      width: s,
      height: s,
      child: Stack(alignment: Alignment.center, children: [
        // soft glow
        Container(
          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
            BoxShadow(
                color: const Color(0xFF8FD8FF).withValues(alpha: 0.45),
                blurRadius: 16,
                spreadRadius: 1),
          ]),
        ),
        // the poster, from the live catalogue
        ClipOval(
          child: SizedBox(
            width: s - 6,
            height: s - 6,
            child: TileImage(
              imageUrl: b.series.posterUrl,
              style: TileImageStyle.cover,
              borderRadius: 0,
              fallbackIcon: Icons.movie_rounded,
              isDark: true,
            ),
          ),
        ),
        // glass film + rim + highlight
        IgnorePointer(
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: const Alignment(-0.35, -0.4),
                radius: 1.0,
                colors: [
                  Colors.white.withValues(alpha: 0.38),
                  Colors.white.withValues(alpha: 0.04),
                  const Color(0xFF9AD8FF).withValues(alpha: 0.28),
                ],
                stops: const [0.0, 0.55, 1.0],
              ),
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.75), width: 1.6),
            ),
          ),
        ),
      ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_bubbles.isEmpty || WeatherService.instance.blocked) {
      return const SizedBox.shrink();
    }
    final size = MediaQuery.of(context).size;
    return Positioned.fill(
      child: AnimatedBuilder(
        animation: Listenable.merge([..._bubbles.map((b) => b.c), _fly]),
        builder: (_, __) {
          final kids = <Widget>[];
          for (final b in _bubbles) {
            final p = b.popped ? b.at : _pos(b, size);
            if (!b.popped) {
              kids.add(Positioned(
                left: p.dx,
                top: p.dy,
                child: Semantics(
                  button: true,
                  label: 'Bubble ${b.series.title}',
                  child: GestureDetector(
                    key: ValueKey('bubble-${b.series.id}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _pop(b),
                    child: _bubble(b, size),
                  ),
                ),
              ));
            } else if (b.offer) {
              final left = (p.dx - 40).clamp(8.0, size.width - 188.0);
              kids.add(Positioned(
                left: left,
                top: p.dy.clamp(80.0, size.height - 120.0),
                child: GestureDetector(
                  key: ValueKey('bubble-offer-${b.series.id}'),
                  onTap: () => _open(b),
                  child: Container(
                    width: 180,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xEE1B1020),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFFFD36B)),
                    ),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.coin
                                ? zt('+1 金币', '+1 coin')
                                : zt('今日金币已满', 'Daily bubble coins used'),
                            style: const TextStyle(
                                color: Color(0xFFFFD36B),
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                decoration: TextDecoration.none),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Watch ${b.series.title} \u203A',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                decoration: TextDecoration.none),
                          ),
                        ]),
                  ),
                ),
              ));
            }
          }
          if (_flying) {
            final t = Curves.easeInCubic.transform(_fly.value);
            final x = _from.dx + (_to.dx - _from.dx) * t;
            final y = _from.dy +
                (_to.dy - _from.dy) * t -
                math.sin(t * math.pi) * 60;
            kids.add(Positioned(
              left: x - 14,
              top: y - 14,
              child: IgnorePointer(
                  child: Transform.scale(
                      scale: 1.3 - 0.5 * t, child: const CoinGlyph(size: 28))),
            ));
          }
          return Stack(children: kids);
        },
      ),
    );
  }
}
