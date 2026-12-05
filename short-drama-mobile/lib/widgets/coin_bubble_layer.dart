import 'dart:async';
import 'dart:math' as math;

import '../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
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

  static const double _size = 108;
  static const _browsing = <String>{'/', '/home', '/main-tabs'};

  /// The bubble hangs [_edge] off the right edge and the bob sways it by up to
  /// [_sway] either way, so its right edge lives between 14 and 42 from the
  /// edge. The position is that right edge, which is the widget's own measured
  /// width - the caption is wider than the 108dp ball, and positioning from
  /// the ball alone put 53dp of the bubble past a 320 screen (audit 6).
  static const double _edge = 28;
  static const double _sway = 14;

  /// Width the column actually painted, as of the last layout. The band is
  /// built from this and not from [_size], because the caption is the widest
  /// part of the bubble.
  double _painted = _size;

  /// Widest the column may be drawn: it still has to clear 14dp on the left.
  static double _maxCol(double w) => math.max(_size, w - 28);

  /// The band the coin bubble hangs in: fixed, near the top of the scroll
  /// area, so the poster bubbles (lower half and edges) never spawn in it.
  /// The sway and the caption's real width are inside the band.
  Rect? _band() {
    final b = _svc.current.value;
    if (b == null || !_gateOpen() || !mounted) return null;
    final scr = MediaQuery.of(context).size;
    final top = MediaQuery.of(context).padding.top + 104;
    final col = math.min(_painted, _maxCol(scr.width));
    return Rect.fromLTRB(scr.width - col - _edge - _sway, top - 8, scr.width,
        top - 8 + _size + 6 + 26 + 16);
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
      _shownId = null;
    } else if (b.id != _shownId) {
      _shownId = b.id;
      _fall.forward(from: 0);
      _bob.repeat();
    }
    if (mounted) setState(() {});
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
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    BubbleKeepOut.unregister(this);
    _svc.current.removeListener(_onBubble);
    _svc.result.removeListener(_onResult);
    _timer?.cancel();
    _fall.dispose();
    _bob.dispose();
    return super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = _svc.current.value;
    if (b == null) return const SizedBox.shrink();
    final scr = MediaQuery.of(context).size;
    // Gold in both modes: the coin bubble must never read as a poster
    // bubble. A world only tints the glow, not the body.
    final rim = const Color(0xFFE8B84A);
    final glow = WorldTheme.accent ?? rim;
    final rest = MediaQuery.of(context).padding.top + 104;
    final maxCol = _maxCol(scr.width);
    final child = _BubbleBody(
        key: const ValueKey('coin-bubble-ball'),
        rim: rim,
        glow: glow,
        size: _size,
        reward: CoinBubbleConfig.reward);
    return AnimatedBuilder(
      animation: Listenable.merge([_fall, _bob]),
      child: child,
      builder: (context, child) {
        if (!_gateOpen()) return const SizedBox.shrink();
        final f = Curves.easeOutCubic.transform(_fall.value);
        final top = -_size * 1.6 + (rest + _size * 1.6) * f;
        final t = _bob.value * 2 * math.pi;
        final dx = math.sin(t) * 14;
        final dy = math.cos(t) * 5;
        return Positioned(
          right: _edge - dx,
          top: top + dy,
          child: Semantics(
            button: true,
            excludeSemantics: true,
            label:
                (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).coinBubbleSemantics(CoinBubbleConfig.reward),
            child: GestureDetector(
              key: const ValueKey('coin-bubble'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _open(b),
              child: RepaintBoundary(
                child: _Measured(
                  onSize: (s) {
                    if (s.width != _painted) _painted = s.width;
                  },
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxCol),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        child!,
                        const SizedBox(height: 6),
                        _Pill(
                            key: const ValueKey('coin-bubble-pill'),
                            text:
                                (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).coinBubblePill(CoinBubbleConfig.reward)),
                      ],
                    ),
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

/// Reports the size its child laid out at, after the frame, so the keep-out
/// band can be built from the width the bubble really painted.
class _Measured extends SingleChildRenderObjectWidget {
  const _Measured({required this.onSize, super.child});
  final ValueChanged<Size> onSize;

  @override
  _MeasuredBox createRenderObject(BuildContext context) =>
      _MeasuredBox(onSize);

  @override
  void updateRenderObject(BuildContext context, _MeasuredBox box) =>
      box.onSize = onSize;
}

class _MeasuredBox extends RenderProxyBox {
  _MeasuredBox(this.onSize);
  ValueChanged<Size> onSize;
  Size? _reported;

  @override
  void performLayout() {
    super.performLayout();
    final s = size;
    if (s == _reported) return;
    _reported = s;
    final report = onSize;
    WidgetsBinding.instance.addPostFrameCallback((_) => report(s));
  }
}

class _BubbleBody extends StatelessWidget {
  const _BubbleBody(
      {super.key,
      required this.rim,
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
        // The gloss reads as light, not as a white shape: a radial gradient
        // that fades to nothing at its own edge, so there is no outline to
        // mistake for a stray rectangle on the ball. A gradient costs one
        // paint pass; a blur would cost a saveLayer.
        Positioned(
          top: size * 0.10,
          left: size * 0.18,
          child: Container(
            width: size * 0.32,
            height: size * 0.20,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size),
              gradient: RadialGradient(
                center: const Alignment(-0.25, -0.35),
                radius: 0.9,
                colors: [
                  Colors.white.withOpacity(0.62),
                  Colors.white.withOpacity(0.20),
                  Colors.white.withOpacity(0.0),
                ],
                stops: const [0.0, 0.55, 1.0],
              ),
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
  const _Pill({super.key, required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.62),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(text,
          style: const TextStyle(
              fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white)),
    );
  }
}
