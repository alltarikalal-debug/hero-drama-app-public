import '../core/zt.dart';
import 'dart:async';
import 'dart:math' as math;

import '../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:provider/provider.dart';

import '../core/app_knobs.dart';
import '../core/app_navigator.dart';
import '../qa/qa_autopilot.dart';
import '../models/drama/series_model.dart';
import '../presentation/drama/drama_navigation.dart';
import '../presentation/drama/widgets/coin_balance_header.dart';
import '../providers/drama/drama_providers.dart'
    show rewardsProvider, coinBalanceProvider;
import '../services/media/audio_service.dart';
import '../services/drama/drama_service.dart';
import '../services/level_service.dart';
import '../providers/app/user_provider.dart';
import '../services/media/weather_service.dart';
import '../services/system/app_lock_service.dart';
import 'app_header.dart';
import 'bubble_keepout.dart';
import '../presentation/character/widgets/character_peek.dart';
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
/// Never over the player, dialogs, the paywall or the app lock, never in calm
/// mode (see [WeatherService.blocked]). A screen can reserve a home for a
/// bubble ([BubbleLandingSlot]); when it reserves none, the layer computes a
/// spot clear of every keep-out zone instead of refusing, so the bubbles reach
/// every browsing tab - including Classic, which reserves no slot anywhere.
class BubbleLayer extends StatefulWidget {
  const BubbleLayer({super.key, this.checkEvery, this.spawnPercent});
  final Duration? checkEvery;
  final int? spawnPercent;

  /// Test hooks.
  static Future<({int coins, int balance})?> Function()? claimOverride;
  static Future<List<SeriesModel>> Function()? catalogueOverride;
  static void Function(SeriesModel)? openOverride;

  /// Bubble width: 27% of the screen at 320 (86), capped at 104. The old 70px
  /// circle left the poster and its line unreadable; a bigger squarer bubble
  /// holds both.
  static double sizeFor(Size screen) =>
      math.min(104.0, math.max(76.0, screen.width * 0.27));

  /// How far a bubble lifts into its landing spot. It is part of the rectangle
  /// spawn clears, so the whole flight stays inside verified empty space.
  static const double kLift = 14;

  /// Seconds the fall from the top of the screen takes.
  static const double kFallSeconds = 1.8;

  /// Title strip under the poster: a fixed two-line box, so the ball sits at
  /// the same height whether the title is one word or two full lines.
  static const double kLabelHeight = 30;

  /// Full bubble height: the poster square plus the title strip.
  static double heightFor(Size screen) => sizeFor(screen) + kLabelHeight;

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
  bool forced = false; // QA frame knob: drawn at a fixed phase, never animated
  Offset at = Offset.zero; // where it was popped (offer chip anchor)
  Offset settledAt = Offset.zero; // the clean spot it lands on
}

class _BubbleLayerState extends State<BubbleLayer>
    with TickerProviderStateMixin {
  Timer? _timer;
  final _rand = math.Random();
  final List<_B> _bubbles = [];
  List<SeriesModel> _cat = const [];
  /// Which band the last landing spot came from: 'preferred' (the upper band
  /// the slots live in) or 'lower' (the fallback below it, above the tab bar).
  String _lastBand = 'preferred';
  DateTime _catAt = DateTime.fromMillisecondsSinceEpoch(0);

  late final AnimationController _fly = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 750));
  bool _flying = false;
  Offset _from = Offset.zero, _to = Offset.zero;

  @override
  void initState() {
    super.initState();
    BubbleKeepOut.adShowing.addListener(_onAdChanged);
    CharacterPeek.visible.addListener(_onAdChanged);
    QaAutopilot.start();
    if (AppKnobs.bubbleQaForceOn) {
      // Visual-lane frame: one bubble on the tab that is up, at a fixed spot.
      Timer(const Duration(milliseconds: 600), () => spawn(force: true));
    }
    _timer = Timer.periodic(
        widget.checkEvery ??
            const Duration(seconds: AppKnobs.bubbleCheckSeconds),
        (_) => spawn());
  }

  void _onAdChanged() {
    // The ad overlay raises and lowers this flag from its own initState and
    // dispose, which run during a build: setState there throws "called during
    // build" and leaves the bubble drawn over the ad. Defer one frame.
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @visibleForTesting
  void debugForgetCatalogue() =>
      _catAt = DateTime.fromMillisecondsSinceEpoch(0);

  Future<List<SeriesModel>> _catalogue() async {
    final fresh = DateTime.now().difference(_catAt).inSeconds <
        AppKnobs.bubbleCatalogueTtlSeconds;
    if (_cat.isNotEmpty && fresh) return _cat;
    // Ambient bubbles: a failed catalogue read deliberately yields no
    // bubbles this round (the TTL retry reads again later).
    final list = await (BubbleLayer.catalogueOverride ??
        () async => (await DramaService.instance.fetchForYou(limit: 30))
            .valueOr(const []))();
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
    // The QA frame knob bypasses the ambient gates (ad, companion, weather) and
    // the keep-out search, but not the route gate: a frame is only ever shot on
    // a browsing tab.
    if (AppKnobs.bubbleQaForceOn && force) {
      if (!_onBrowsingRoute()) {
        _logSpawn('skip_route');
        return false;
      }
      final cat = await _catalogue();
      if (cat.isEmpty || !mounted) {
        _logSpawn('skip_no_catalogue');
        return false;
      }
      final size = MediaQuery.of(context).size;
      // Keep-out aware, like a real spawn: a frame that hides a card or a row
      // is a frame of something the app would not do.
      final spot = _freeSpot(size);
      if (spot == null) {
        _logSpawn('skip_no_free_spot');
        return false;
      }
      final b = _B(cat.first, 0.5, this, 1000)
        ..settledAt = spot
        ..settled = true
        ..forced = true;
      b.c.value = AppKnobs.bubbleQaForcePhase;
      _logSpawn('ok qa_force band=$_lastBand spot=${spot.dx.toStringAsFixed(0)},'
          '${spot.dy.toStringAsFixed(0)} phase=${AppKnobs.bubbleQaForcePhase}');
      setState(() => _bubbles.add(b));
      return true;
    }
    if (BubbleKeepOut.adShowing.value) {
      _logSpawn('skip_ad');
      return false;
    }
    // One bubble at a time: while the companion is on screen saying its line,
    // a poster bubble beside it read as two characters talking at once.
    if (CharacterPeek.visible.value) {
      _logSpawn('skip_peek');
      return false;
    }
    // The lock gate is drawn under this layer, so a bubble spawned while the
    // PIN screen is up would float over it.
    if (AppLockService.instance.isLocked) {
      _logSpawn('skip_locked');
      return false;
    }
    final w = WeatherService.instance;
    if (w.blocked || w.calm || !mounted) {
      _logSpawn(w.calm
          ? 'skip_calm'
          : (w.blocked ? 'skip_blocked' : 'skip_unmounted'));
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
    final spot = _freeSpot(MediaQuery.of(context).size);
    if (spot == null) {
      _logSpawn('skip_no_free_spot');
      return false;
    }
    final s = cat[_rand.nextInt(cat.length)];
    final b = _B(s, _rand.nextDouble(), this, AppKnobs.bubbleRiseSeconds * 1000)
      ..settledAt = spot;
    b.c.addStatusListener((st) {
      if (st != AnimationStatus.completed || b.popped || b.settled) return;
      // Settle: the bubble stops at the top of its drift, becomes fully
      // opaque, and stays that way for the offer window before it leaves.
      setState(() => b.settled = true);
      Timer(const Duration(seconds: AppKnobs.bubbleOfferSeconds), () {
        if (mounted && _bubbles.contains(b) && !b.popped) _remove(b);
      });
    });
    // Log the landing and every rectangle it was cleared against, so a review
    // still can be traced back to the keep-out that was in force. Without the
    // rects a bad landing looks the same as a missing zone.
    final zones = BubbleKeepOut.zones;
    _logSpawn(
        'ok spot=${spot.dx.toStringAsFixed(0)},${spot.dy.toStringAsFixed(0)} '
        'size=${BubbleLayer.sizeFor(MediaQuery.of(context).size).toStringAsFixed(0)} '
        'zones=${zones.length}');
    debugPrint('BUBBLE_ZONES '
        '${zones.map((z) => '[${z.left.toStringAsFixed(0)},'
            '${z.top.toStringAsFixed(0)},${z.right.toStringAsFixed(0)},'
            '${z.bottom.toStringAsFixed(0)}]').join(';')}');
    setState(() => _bubbles.add(b));
    b.c.forward(from: 0);
    return true;
  }

  void _remove(_B b) {
    b.c.dispose();
    if (mounted) setState(() => _bubbles.remove(b));
  }

  double sizeFor0(Size s) => BubbleLayer.heightFor(s);

  Offset _pos(_B b, Size size) {
    final s = BubbleLayer.sizeFor(size);
    if (b.forced) {
      // Held at the phase the knob asked for: same fall maths, no animation.
      final fall = AppKnobs.bubbleQaForcePhase.clamp(0.0, 1.0);
      final top = math.max(0.0, b.settledAt.dy - sizeFor0(size));
      final y = top + (b.settledAt.dy - top) * Curves.bounceOut.transform(fall);
      return Offset(b.settledAt.dx, y);
    }
    if (AppKnobs.bubbleQaPinned) {
      return Offset(size.width / 2 - s / 2, size.height * 0.45);
    }
    final t = b.c.value;
    // The bubble falls in from the top of the screen and eases onto its
    // landing spot (a soft bounce at the end), then sways in place. The spot
    // itself was cleared against the keep-out zones at spawn, so where it
    // comes to rest is verified; the fall is a short pass of about 1.8 s.
    final fall = (t * AppKnobs.bubbleRiseSeconds / BubbleLayer.kFallSeconds)
        .clamp(0.0, 1.0);
    // Enter from just above the landing spot, not from the top of the screen:
    // a bubble that fell across the whole screen crossed the tab row on
    // Discover and covered the RANKING label while it passed (screen pass
    // 1.1.9g). One bubble height of travel is all the drop needs.
    final top = math.max(0.0, b.settledAt.dy - sizeFor0(size));
    final y = top + (b.settledAt.dy - top) * Curves.bounceOut.transform(fall);
    final x = b.settledAt.dx + math.sin(t * 9 + b.x * 7) * (fall < 1 ? 6 : 3);
    return Offset(x, y);
  }

  /// Finds a spot where the whole bubble rests on empty screen: no CTA, no
  /// line of text, no card under it. Returns null when there is no such spot
  /// right now, in which case the bubble waits for the next tick. Covering the
  /// Play button or a line the viewer is reading is worse than one bubble
  /// fewer, so this refuses instead of yielding.
  Offset? _freeSpot(Size screen) {
    final s = BubbleLayer.sizeFor(screen);
    final h = BubbleLayer.heightFor(screen) + BubbleLayer.kLift;
    final loX = BubbleLayer.kEdgeMargin;
    final hiX = screen.width - s - BubbleLayer.kEdgeMargin;
    if (hiX <= loX) return null;
    // The header and the tab bar are never a landing area.
    final loY = 56.0;
    final hiY = math.max(loY, screen.height * 0.62);
    bool freeOfBubbles(Rect r) {
      for (final b in _bubbles) {
        if (r.overlaps(Rect.fromLTWH(
            b.settledAt.dx - 8, b.settledAt.dy - 8, s + 16, h + 16))) {
          return false;
        }
      }
      return true;
    }

    // A screen can reserve a home for the bubble (Profile's header). Take the
    // first reserved slot whose bubble sits clear of every keep-out.
    for (final slot in BubbleKeepOut.slots) {
      final cand = Rect.fromLTWH(
          (slot.left + slot.width / 2 - s / 2).clamp(loX, math.max(loX, hiX)),
          (slot.top + slot.height / 2 - h / 2).clamp(loY, math.max(loY, hiY)),
          s,
          h);
      // A reserved slot is the screen saying "the bubble lives here", so it
      // wins over keep-out; only another bubble can veto it.
      // A slot smaller than the bubble would push it onto the content around
      // it (the chip above, the banner below), so it only counts when the
      // whole bubble fits inside.
      if (slot.height < h || slot.width < s) continue;
      // A slot that has scrolled under the header, or down behind the tab bar,
      // is not a home any more: the bubble would sit on the header or divider.
      if (!_slotOnScreen(slot, screen)) continue;
      if (freeOfBubbles(cand)) return cand.topLeft;
    }
    // No reserved home: compute one instead of refusing. The candidate has to
    // clear every keep-out zone (the same test a slot passes). A spot measured
    // clear can still be covered later by a scroll; [_sweepCovering] removes a
    // bubble when that happens.
    const step = 24.0;
    Offset? scan(double fromY, double toY) {
      final spots = <Offset>[];
      for (var y = fromY; y <= toY; y += step) {
        for (var x = loX; x <= hiX; x += step) {
          final cand = Rect.fromLTWH(x, y, s, h);
          if (!freeOfBubbles(cand) || BubbleKeepOut.hits(cand)) continue;
          spots.add(cand.topLeft);
        }
      }
      if (spots.isEmpty) return null;
      return spots[_rand.nextInt(spots.length)];
    }

    // Preferred band: the one the reserved slots are held to, under the header
    // and above 62% of the height.
    final preferredMaxY = math.max(loY, screen.height * 0.62 - h);
    final upper = scan(loY, preferredMaxY);
    if (upper != null) {
      _lastBand = 'preferred';
      return upper;
    }
    // Nothing clean up there: move the bubble lower rather than cover a card,
    // a chip row or a list row. The lower band stops clear of the tab bar.
    final lowerMinY = math.max(loY, screen.height * 0.62);
    final lowerMaxY = math.max(lowerMinY, screen.height * 0.82 - h);
    final lower = scan(lowerMinY, lowerMaxY);
    if (lower != null) {
      _lastBand = 'lower';
      return lower;
    }
    _lastBand = 'none';
    return null;
  }

  /// A reserved slot counts only while all of it is on screen between the
  /// header band and the tab bar.
  bool _slotOnScreen(Rect slot, Size screen) =>
      slot.top >= 56.0 && slot.bottom <= screen.height * 0.82;

  /// A bubble was verified clear when it landed, but the page can scroll
  /// under it afterwards. One that now sits on a keep-out (and is not resting
  /// in its reserved slot) leaves instead of covering what the viewer reads.
  void _sweepCovering(Size screen) {
    if (AppKnobs.bubbleQaForceOn) return; // a forced frame ignores keep-out
    final s = BubbleLayer.sizeFor(screen);
    final h = BubbleLayer.heightFor(screen);
    final slots = BubbleKeepOut.slots;
    final bad = <_B>[];
    for (final b in _bubbles) {
      if (b.popped || AppKnobs.bubbleQaPinned) continue;
      final fall =
          (b.c.value * AppKnobs.bubbleRiseSeconds / BubbleLayer.kFallSeconds);
      if (fall < 1) continue; // still falling in; the landing was verified
      final r = Rect.fromLTWH(b.settledAt.dx, b.settledAt.dy, s, h);
      final inSlot = slots.any(
          (z) => _slotOnScreen(z, screen) && z.inflate(4).contains(r.center));
      if (!inSlot && BubbleKeepOut.hits(r, pad: 0)) bad.add(b);
      // A bubble that rests below the header band must stay on screen clear
      // of it: one pushed up under the header by a scroll leaves.
      if (r.top < 56.0) bad.add(b);
    }
    if (bad.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final b in bad) {
        if (mounted && _bubbles.contains(b) && !b.popped) _remove(b);
      }
    });
  }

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
    // Null = no coin (daily cap reached, or the claim call failed).
    final coin = await (BubbleLayer.claimOverride ??
        () async =>
            (await DramaService.instance.claimLanternCoin()).valueOrNull)();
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
    BubbleKeepOut.adShowing.removeListener(_onAdChanged);
    CharacterPeek.visible.removeListener(_onAdChanged);
    _timer?.cancel();
    for (final b in _bubbles) {
      b.c.dispose();
    }
    _fly.dispose();
    super.dispose();
  }

  Widget _bubble(_B b, Size screen) {
    final s = BubbleLayer.sizeFor(screen);
    final h = BubbleLayer.heightFor(screen);
    final label = s >= 88 ? 12.0 : 11.0;
    return Opacity(
      opacity: b.settled ? 1.0 : 0.95,
      child: SizedBox(
        width: s,
        height: h,
        child: Column(
          children: [
            // The bubble: a round ball holding the series poster.
            Container(
              width: s,
              height: s,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF160F1D),
                border: Border.all(
                    color: Colors.white.withValues(alpha: 0.85), width: 2),
                boxShadow: [
                  BoxShadow(
                      color: const Color(0xFF8FD8FF).withValues(alpha: 0.5),
                      blurRadius: 14,
                      spreadRadius: 1),
                ],
              ),
              child: ClipOval(
                child: Stack(fit: StackFit.expand, children: [
                  TileImage(
                    imageUrl: b.series.posterUrl,
                    style: TileImageStyle.cover,
                    borderRadius: 0,
                    fallbackIcon: Icons.movie_rounded,
                    isDark: true,
                  ),
                  // a soft glass highlight so it reads as a bubble
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(-0.4, -0.5),
                        radius: 0.9,
                        colors: [Color(0x55FFFFFF), Color(0x00FFFFFF)],
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            // one legible line of the title under it
            SizedBox(
              height: BubbleLayer.kLabelHeight,
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                      color: const Color(0xE6160F1D),
                      borderRadius: BorderRadius.circular(10)),
                  // Two lines instead of one: about 20 visible characters
                  // instead of 10, which is what makes a title recognisable.
                  // The box is a fixed two lines high, not a box that grows, so
                  // a short title does not lift the ball. The "Watch <title>"
                  // chip that follows still carries the full title.
                  child: SizedBox(
                    height: label * 1.1 * 2,
                    // The bubble lives in an overlay with no Material above it, so a
                    // bare Text falls back to the monospace, underlined debug
                    // style. A transparent Material gives it the app font.
                    child: Material(
                      type: MaterialType.transparency,
                      child: Text(
                        b.series.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: label,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                            decoration: TextDecoration.none),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_bubbles.isEmpty || AppLockService.instance.isLocked) {
      return const SizedBox.shrink();
    }
    // The QA frame knob draws through an ad or a companion on purpose; a real
    // session still hides the layer for both.
    if (!AppKnobs.bubbleQaForceOn &&
        (WeatherService.instance.blocked ||
            BubbleKeepOut.adShowing.value ||
            CharacterPeek.visible.value)) {
      return const SizedBox.shrink();
    }
    // Route changes are honoured on the frame they happen, not on the next
    // spawn tick: a bubble already rising when the chooser pushes or an ad
    // opens must not sit over it.
    if (!_onBrowsingRoute()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _clearBubbles();
      });
      return const SizedBox.shrink();
    }
    final size = MediaQuery.of(context).size;
    return Positioned.fill(
      child: AnimatedBuilder(
        animation: Listenable.merge([..._bubbles.map((b) => b.c), _fly]),
        builder: (_, __) {
          final kids = <Widget>[];
          _sweepCovering(size);
          for (final b in _bubbles) {
            final p = b.popped ? b.at : _pos(b, size);
            if (!b.popped) {
              kids.add(Positioned(
                left: p.dx,
                top: p.dy,
                child: Semantics(
                  button: true,
                  label: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).bubbleSemanticsLabel(b.series.title),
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
              final top = (p.dy + BubbleLayer.heightFor(size) + 4)
                  .clamp(80.0, size.height - 120.0);
              kids.add(Positioned(
                left: left,
                top: top,
                child: GestureDetector(
                  key: ValueKey('bubble-offer-${b.series.id}'),
                  onTap: () => _open(b),
                  child: Container(
                    width: 180,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                            (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).bubbleWatchTitle(b.series.title),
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
            final y =
                _from.dy + (_to.dy - _from.dy) * t - math.sin(t * math.pi) * 60;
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
