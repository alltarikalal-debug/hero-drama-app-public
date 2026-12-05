import 'dart:async';
import 'dart:math' as math;

import '../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:provider/provider.dart';

import '../core/app_navigator.dart';
import '../core/coin_bubble_config.dart';
import '../presentation/drama/drama_navigation.dart';
import '../providers/drama/drama_providers.dart'
    show rewardsProvider, coinBalanceProvider;
import '../services/coin_bubble.dart';
import '../services/drama/drama_service.dart';
import '../providers/app/user_provider.dart';
import '../services/media/weather_service.dart';
import '../theme/world_theme.dart';
import 'bubble_keepout.dart';
import '../presentation/character/widgets/character_peek.dart';
import 'top_toast.dart';

/// The coin bubble: one drifting bubble every few hours, paid when the viewer
/// finishes the episode inside it. Mounted app-wide (Classic and Worlds); in a
/// world the rim takes the world's accent, in Classic it stays gold.
///
/// Gates are the poster bubbles' own: never over an ad, the companion, calm
/// weather, or off the browsing tabs.
class CoinBubbleLayer extends StatefulWidget {
  const CoinBubbleLayer({super.key, this.service, this.checkEvery});
  final CoinBubbleService? service;
  final Duration? checkEvery;

  @override
  State<CoinBubbleLayer> createState() => _CoinBubbleLayerState();
}

class _CoinBubbleLayerState extends State<CoinBubbleLayer>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final CoinBubbleService _svc =
      widget.service ?? CoinBubbleService.instance;
  Timer? _timer;
  bool _opening = false;

  /// One-shot fall from above the screen to the resting spot.
  late final AnimationController _fall = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2600));

  /// Slow sway while resting. Runs only while a bubble exists.
  late final AnimationController _bob = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 5200));

  String? _shownId;

  /// The bubble whose rest window is over: it has left and must not come back
  /// on the next tick. Reset when a new drop arrives.
  String? _dismissedId;

  /// Runs the leave animation; [_dismissedId] is set when it finishes.
  String? _leavingId;
  Timer? _rest;
  late final AnimationController _out = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: CoinBubbleConfig.leaveMillis));

  static const double _size = 108;
  static const _browsing = <String>{'/', '/home', '/main-tabs'};

  /// The band the coin bubble hangs in: fixed, near the top of the scroll
  /// area, so the poster bubbles (lower half and edges) never spawn in it.
  /// Width of the sway and the pill are inside the band.
  Rect? _band() {
    final b = _svc.current.value;
    if (b == null || !_gateOpen() || !mounted) return null;
    // A bubble that has left keeps no band: the space goes back to the series
    // bubbles the moment the coin bubble is gone.
    if (b.id == _dismissedId || b.id == _leavingId) return null;
    final scr = MediaQuery.of(context).size;
    final top = MediaQuery.of(context).padding.top + 104;
    // The box is the ball's width now (the caption pill is clamped to it), plus
    // the sway allowance on both sides.
    return Rect.fromLTWH(scr.width - _size - 14 - 14 - 8, top - 8,
        _size + 28 + 16, _size + 6 + 26 + 16);
  }


  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _svc.current.addListener(_onBubble);
    BubbleKeepOut.register(this, _band);
    _svc.result.addListener(_onResult);
    () async {
      await _svc.init();
      await _svc.tick();
    }();
    _timer = Timer.periodic(
        widget.checkEvery ?? const Duration(minutes: 1), (_) => _svc.tick());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _svc.tick();
  }

  void _onBubble() {
    final b = _svc.current.value;
    if (b == null) {
      _bob.stop();
      _rest?.cancel();
      _out.reset();
      _shownId = null;
      _dismissedId = null;
      _leavingId = null;
    } else if (b.id != _shownId) {
      _shownId = b.id;
      _dismissedId = null;
      _leavingId = null;
      _rest?.cancel();
      _out.reset();
      _bob.repeat();
      // The rest window starts when the fall lands, so the viewer always gets
      // the full rest time with the bubble at rest, not mid-flight.
      _fall.forward(from: 0).orCancel.then((_) => _startRest(b.id)).catchError((_) {});
    }
    if (mounted) setState(() {});
  }

  /// Starts (or restarts) the on-screen life of [id].
  void _startRest(String id) {
    _rest?.cancel();
    if (!mounted) return;
    _rest = Timer(const Duration(seconds: CoinBubbleConfig.restSeconds), () {
      _leave(id);
    });
  }

  /// The rest window is over: the bubble leaves the way it came.
  Future<void> _leave(String id) async {
    if (!mounted) return;
    if (_svc.current.value?.id != id) return;
    if (_dismissedId == id || _leavingId == id) return;
    setState(() => _leavingId = id);
    try {
      await _out.forward(from: 0).orCancel;
    } catch (_) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _dismissedId = id;
      _leavingId = null;
    });
    _bob.stop();
  }

  void _onResult() {
    final r = _svc.result.value;
    if (r == null) return;
    _svc.result.value = null;
    final bal = r.grant.balance;
    if (bal != null && mounted) {
      try {
        context.read<UserProvider>().applyCoinBalance(bal);
      } catch (_) {}
      try {
        final c = ProviderScope.containerOf(context, listen: false);
        c.invalidate(rewardsProvider);
        c.invalidate(coinBalanceProvider);
      } catch (_) {}
    }
    final msg = r.message;
    final ctx = appNavigatorKey.currentContext;
    if (msg != null && ctx != null) {
      showTopToastInfo(ctx, msg, useOverlay: true);
    }
  }

  bool _gateOpen() {
    if (BubbleKeepOut.adShowing.value || CharacterPeek.visible.value) {
      return false;
    }
    final w = WeatherService.instance;
    if (w.blocked || w.calm) return false;
    final route = currentRouteName;
    return route == null || _browsing.contains(route);
  }

  Future<void> _open(CoinBubble b) async {
    if (_opening) return;
    _opening = true;
    // While the player is up the bubble is not on screen: do not spend its
    // rest window there.
    _rest?.cancel();
    final ctx = appNavigatorKey.currentContext;
    try {
      if (ctx == null) return;
      final series = _svc.seriesFor(b.seriesId) ??
          (await DramaService.instance.fetchSeriesDetail(b.seriesId))
              .requireValue
              ?.series;
      final eps = (await DramaService.instance.fetchEpisodes(b.seriesId))
          .requireValue;
      if (series == null || eps.isEmpty || !ctx.mounted) {
        if (ctx.mounted) {
          showTopToastInfo(ctx, (AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).coinBubbleUnavailable,
              useOverlay: true);
        }
        return; // bubble is not consumed
      }
      var i = eps.indexWhere((e) => e.episodeNumber == b.episodeNumber);
      if (i < 0) {
        i = 0;
        b.episodeNumber = eps.first.episodeNumber;
      }
      _svc.beginWatch(b);
      await DramaNav.openPlayer(ctx, series: series, episodes: eps, startIndex: i);
      // Back from the player: if the bubble is still open the viewer left
      // early. Say why nothing landed; the bubble stays.
      final again = appNavigatorKey.currentContext;
      if (_svc.current.value?.id == b.id && again != null && again.mounted) {
        showTopToastInfo(
            again, (AppLocalizations.of(again) ?? lookupAppLocalizations(const Locale('en'))).coinBubbleFinishToCollect(CoinBubbleConfig.reward),
            useOverlay: true);
      }
    } finally {
      _opening = false;
      // Back on the tab with the bubble still open: give it its rest window
      // again rather than leaving it with no timer at all.
      final cur = _svc.current.value;
      if (mounted && cur != null && cur.id == b.id && _dismissedId != b.id) {
        _startRest(b.id);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    BubbleKeepOut.unregister(this);
    _svc.current.removeListener(_onBubble);
    _svc.result.removeListener(_onResult);
    _timer?.cancel();
    _rest?.cancel();
    _fall.dispose();
    _bob.dispose();
    _out.dispose();
    return super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = _svc.current.value;
    if (b == null) return const SizedBox.shrink();
    // Rest window over: the bubble has left. The drop stays collectable in the
    // service, but the screen does not keep drawing it.
    if (b.id == _dismissedId) return const SizedBox.shrink();
    final scr = MediaQuery.of(context).size;
    // Gold in both modes: the coin bubble must never read as a poster
    // bubble. A world only tints the glow, not the body.
    final rim = const Color(0xFFE8B84A);
    final glow = WorldTheme.accent ?? rim;
    final rest = MediaQuery.of(context).padding.top + 104;
    // The sway is +/-14, so the base sits 14 further in: the box never crosses
    // the 14dp right margin at either extreme of the bob.
    final left = scr.width - _size - 14 - 14;
    final child = _BubbleBody(rim: rim, glow: glow, size: _size, reward: CoinBubbleConfig.reward);
    return AnimatedBuilder(
      animation: Listenable.merge([_fall, _bob, _out]),
      child: child,
      builder: (context, child) {
        if (!_gateOpen()) return const SizedBox.shrink();
        final f = Curves.easeOutCubic.transform(_fall.value);
        final top = -_size * 1.6 + (rest + _size * 1.6) * f;
        final t = _bob.value * 2 * math.pi;
        final dx = math.sin(t) * 14;
        final dy = math.cos(t) * 5;
        // Leaving: it rises back out of the band and fades, the reverse of the
        // fall in, so the exit reads as the bubble going away rather than
        // being switched off.
        final o = b.id == _leavingId ? _out.value : 0.0;
        return Positioned(
          left: left + dx,
          top: top + dy - o * _size * 1.2,
          child: Semantics(
            button: true,
            excludeSemantics: true,
            label:
                (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).coinBubbleSemantics(CoinBubbleConfig.reward),
            child: Opacity(
              opacity: (1 - o).clamp(0.0, 1.0),
              child: GestureDetector(
              key: const ValueKey('coin-bubble'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _open(b),
              child: RepaintBoundary(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    child!,
                    const SizedBox(height: 6),
                    // The caption is clamped to the ball's width: a pill wider
                    // than the ball was what pushed the whole box 36dp past the
                    // right edge, because the Column right-aligns its children.
                    SizedBox(
                      width: _size,
                      child: _Pill(
                          text:
                              (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).coinBubblePill(CoinBubbleConfig.reward)),
                    ),
                  ],
                ),
              ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BubbleBody extends StatelessWidget {
  const _BubbleBody(
      {required this.rim,
      required this.glow,
      required this.size,
      required this.reward});
  final Color rim;
  final Color glow;
  final double size;
  final int reward;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.4),
          radius: 0.95,
          colors: [
            Colors.white.withOpacity(0.6),
            rim.withOpacity(0.35),
            rim.withOpacity(0.7),
          ],
          stops: const [0.0, 0.55, 1.0],
        ),
        border: Border.all(color: rim.withOpacity(0.9), width: 1.6),
        boxShadow: [
          BoxShadow(color: glow.withOpacity(0.5), blurRadius: 16),
        ],
      ),
      child: Stack(alignment: Alignment.center, children: [
        Positioned(
          top: size * 0.12,
          left: size * 0.2,
          child: Container(
            width: size * 0.26,
            height: size * 0.14,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size),
              color: Colors.white.withOpacity(0.7),
            ),
          ),
        ),
        Column(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('assets/images/coin.png',
              width: size * 0.42,
              height: size * 0.42,
              errorBuilder: (_, __, ___) => Icon(Icons.monetization_on_rounded,
                  size: size * 0.42, color: const Color(0xFFE8B84A))),
          Text('$reward',
              style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: Colors.white,
                  shadows: [Shadow(blurRadius: 4, color: Colors.black54)])),
        ]),
      ]),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.62),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white)),
    );
  }
}
