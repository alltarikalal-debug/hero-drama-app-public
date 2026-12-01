import '../core/zt.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import '../providers/drama/drama_providers.dart' show rewardsProvider, coinBalanceProvider;

import '../presentation/drama/widgets/coin_balance_header.dart';
import '../services/audio_service.dart';
import '../services/drama/drama_service.dart';
import '../services/user_provider.dart';
import 'app_header.dart';
import '../services/level_service.dart';
import '../services/weather_service.dart';

/// A red lantern now and then floats down. Tap it for a little XP (capped per
/// day, see [LevelService.recordBonusXp]). Never over the player, dialogs or
/// the paywall, never in calm mode. Only the lantern takes touches.
class LanternLayer extends StatefulWidget {
  const LanternLayer({super.key, this.xp = 8, this.checkEvery = const Duration(seconds: 25)});
  final int xp;
  final Duration checkEvery;

  /// Test hook: replaces the rewards call.
  static Future<({int coins, int balance})?> Function()? claimOverride;

  @override
  State<LanternLayer> createState() => _LanternLayerState();
}

class _LanternLayerState extends State<LanternLayer>
    with TickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 8));
  Timer? _timer;
  final _rand = math.Random();
  bool _active = false;
  double _x = 0.5;
  int _granted = 0; // >0 shows the +XP text; 0 with _popped = cap reached
  bool _popped = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.checkEvery, (_) => spawn());
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        setState(() => _active = false);
      }
    });
  }

  /// Starts a lantern if allowed. Returns whether one started.
  bool spawn({bool force = false}) {
    final w = WeatherService.instance;
    if (_active || w.blocked || w.calm) return false;
    if (!force && _rand.nextInt(100) >= 35) return false;
    if (!mounted) return false;
    setState(() {
      _active = true;
      _popped = false;
      _granted = 0;
      _x = 0.12 + _rand.nextDouble() * 0.76;
    });
    _c.forward(from: 0);
    return true;
  }

  /// Where the lantern was when tapped (screen coordinates), for the coin.
  Offset _tapAt = Offset.zero;
  Offset? _coinTo;
  late final AnimationController _fly =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 750));
  bool _flying = false;

  Future<void> _tap() async {
    if (_popped) return;
    final size = MediaQuery.of(context).size;
    final t = _c.value;
    _tapAt = Offset(_x * size.width + math.sin(t * 9) * 16, -60 + t * (size.height * 0.75) + 45);
    UserProvider? up;
    try {
      up = context.read<UserProvider>();
    } catch (_) {}
    // A real coin from the rewards service (daily cap applies).
    final coin = await (LanternLayer.claimOverride ?? DramaService.instance.claimLanternCoin)();
    final g = await LevelService().recordBonusXp(widget.xp);
    AudioService.instance?.sfx('success');
    if (!mounted) return;
    setState(() {
      _popped = true;
      _granted = g;
      _coinGot = coin != null;
    });
    if (coin != null) {
      _coinTo = CoinTarget.rect()?.center ?? Offset(size.width - 60, 50);
      setState(() => _flying = true);
      await _fly.forward(from: 0);
      // The counter increments only when the coin lands.
      up?.applyCoinBalance(coin.balance);
      // The rewards screen and wallet history read the same ledger: refresh them.
      try {
        final c = ProviderScope.containerOf(context, listen: false);
        c.invalidate(rewardsProvider);
        c.invalidate(coinBalanceProvider);
      } catch (_) {}
      if (mounted) setState(() => _flying = false);
    }
    Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _active = false);
    });
  }

  bool _coinGot = false;

  Widget _flyingCoin() {
    final p = Curves.easeInCubic.transform(_fly.value);
    final from = _tapAt, to = _coinTo!;
    // Arc: lift the midpoint up a little.
    final x = from.dx + (to.dx - from.dx) * p;
    final y = from.dy + (to.dy - from.dy) * p - math.sin(p * math.pi) * 60;
    final sc = 1.3 - 0.5 * p;
    return Positioned(
      left: x - 14,
      top: y - 14,
      child: IgnorePointer(
        child: Transform.scale(scale: sc, child: const CoinGlyph(size: 28)),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    _fly.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_active || WeatherService.instance.blocked) {
      return const SizedBox.shrink();
    }
    final size = MediaQuery.of(context).size;
    return Positioned.fill(
      child: AnimatedBuilder(
        animation: Listenable.merge([_c, _fly]),
        builder: (_, __) {
          final t = _c.value;
          final y = -60 + t * (size.height * 0.75);
          final x = _x * size.width + math.sin(t * 9) * 16;
          return Stack(children: [
            if (_flying && _coinTo != null) _flyingCoin(),
            Positioned(
              left: x - 23,
              top: y,
              child: GestureDetector(
                key: const ValueKey('lantern'),
                behavior: HitTestBehavior.opaque,
                onTap: _tap,
                child: _popped
                    ? Text(
                        _coinGot ? zt('+1 金币', '+1 coin') : (_granted > 0 ? zt('+$_granted 经验', '+$_granted XP') : zt('今日灯笼已满', 'Lantern limit reached today')),
                        style: const TextStyle(
                            color: Color(0xFFFFD36B),
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            decoration: TextDecoration.none,
                            shadows: [Shadow(blurRadius: 8, color: Colors.black)]),
                      )
                    : SizedBox(
                        width: 46,
                        height: 86,
                        child: CustomPaint(
                            painter: LanternPainter(
                                phase: t,
                                ring: !(MediaQuery.maybeOf(context)?.disableAnimations ?? false))),
                      ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class LanternPainter extends CustomPainter {
  const LanternPainter({this.phase = 0, this.ring = false});
  final double phase;

  /// A thin light ring with glowing beads orbiting the lantern while it falls.
  final bool ring;

  @override
  void paint(Canvas canvas, Size real) {
    // Designed on a 72 x 135 canvas, drawn smaller: a round lantern.
    canvas.save();
    canvas.scale(real.width / 72, real.height / 135);
    const s = Size(72, 135);
    final cx = s.width / 2;
    const goldA = Color(0xFFFFE9A8), goldB = Color(0xFFE8B04A), goldC = Color(0xFF9C6B1E);
    Paint gold(Rect r) => Paint()
      ..shader = const LinearGradient(colors: [goldC, goldA, goldB, goldC]).createShader(r);
    final glow = 0.75 + 0.25 * math.sin(phase * 40);
    // Halo
    canvas.drawCircle(
        Offset(cx, s.height * 0.42),
        s.width * 0.95,
        Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFFFFB347).withValues(alpha: 0.38 * glow),
            const Color(0x00FFB347),
          ]).createShader(Rect.fromCircle(center: Offset(cx, s.height * 0.42), radius: s.width * 0.95)));
    if (ring) {
      final c = Offset(cx, s.height * 0.46);
      final rect = Rect.fromCenter(center: c, width: 100, height: 92);
      canvas.drawOval(
          rect,
          Paint()
            ..color = const Color(0xFFFFE9A8).withValues(alpha: 0.28)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6);
      for (var i = 0; i < 5; i++) {
        final a = phase * 55 + i * 2 * math.pi / 5;
        final p = c + Offset(math.cos(a) * 50, math.sin(a) * 46);
        canvas.drawCircle(p, 7, Paint()..color = const Color(0x44FFD36B));
        canvas.drawCircle(p, 3, Paint()..color = const Color(0xFFFFF1C2));
      }
    }
    // Hanging cord and top ring
    final cord = Paint()
      ..color = goldB
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(cx, 0), Offset(cx, 14), cord);
    canvas.drawCircle(Offset(cx, 8), 5, cord);
    // Top cap: tiered gold
    final capTop = Rect.fromLTWH(cx - 15, 14, 30, 8);
    canvas.drawRRect(RRect.fromRectAndRadius(capTop, const Radius.circular(3)), gold(capTop));
    final capMid = Rect.fromLTWH(cx - 22, 22, 44, 7);
    canvas.drawRRect(RRect.fromRectAndRadius(capMid, const Radius.circular(3)), gold(capMid));
    // Tall body (palace lantern): wide oval, narrower at the ends
    final top = 29.0, bot = s.height - 40;
    final body = Path()
      ..moveTo(cx - 18, top)
      ..cubicTo(cx - 46, top + 6, cx - 46, bot - 6, cx - 18, bot)
      ..lineTo(cx + 18, bot)
      ..cubicTo(cx + 46, bot - 6, cx + 46, top + 6, cx + 18, top)
      ..close();
    canvas.drawShadow(body, const Color(0xFFFFB347), 14, true);
    final bodyRect = Rect.fromLTRB(cx - 36, top, cx + 36, bot);
    canvas.drawPath(
        body,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -0.1),
            radius: 0.95,
            colors: [
              const Color(0xFFFF9A5C).withValues(alpha: 1),
              const Color(0xFFE03A25),
              const Color(0xFF9E1410),
            ],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(bodyRect));
    // Vertical gold ribs, clipped to the body
    canvas.save();
    canvas.clipPath(body);
    final rib = Paint()
      ..color = goldB.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (final k in [-0.55, -0.28, 0.0, 0.28, 0.55]) {
      final p = Path()
        ..moveTo(cx + k * 22, top)
        ..quadraticBezierTo(cx + k * 62, (top + bot) / 2, cx + k * 22, bot);
      canvas.drawPath(p, rib);
    }
    // Soft inner light
    canvas.drawOval(
        Rect.fromCenter(center: Offset(cx - 8, (top + bot) / 2 - 12), width: 16, height: (bot - top) * 0.6),
        Paint()..color = Colors.white.withValues(alpha: 0.10));
    canvas.restore();
    // Fu emblem in a gold medallion
    final mc = Offset(cx, (top + bot) / 2);
    canvas.drawCircle(mc, 14, Paint()..color = const Color(0xFF7A0F0C).withValues(alpha: 0.55));
    canvas.drawCircle(mc, 14, Paint()..color = goldB..style = PaintingStyle.stroke..strokeWidth = 1.4);
    final tp = TextPainter(
      text: const TextSpan(text: '福', style: TextStyle(color: Color(0xFFFFE9A8), fontSize: 18, fontWeight: FontWeight.w900)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, mc - Offset(tp.width / 2, tp.height / 2));
    // Bottom cap
    final capB1 = Rect.fromLTWH(cx - 22, bot - 1, 44, 7);
    canvas.drawRRect(RRect.fromRectAndRadius(capB1, const Radius.circular(3)), gold(capB1));
    final capB2 = Rect.fromLTWH(cx - 12, bot + 6, 24, 6);
    canvas.drawRRect(RRect.fromRectAndRadius(capB2, const Radius.circular(3)), gold(capB2));
    // Tassel: bead, knot and three silk strands that sway
    final sway = math.sin(phase * 25) * 3;
    canvas.drawCircle(Offset(cx, bot + 18), 4, Paint()..color = const Color(0xFFC0211B));
    canvas.drawCircle(Offset(cx, bot + 18), 4, Paint()..color = goldB..style = PaintingStyle.stroke..strokeWidth = 1);
    final silk = Paint()
      ..color = const Color(0xFFD42A22)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final dx in [-5.0, 0.0, 5.0]) {
      canvas.drawPath(
          Path()
            ..moveTo(cx + dx * 0.3, bot + 22)
            ..quadraticBezierTo(cx + dx + sway, bot + 30, cx + dx * 1.4 + sway * 1.5, s.height - 2),
          silk);
    }
    canvas.drawRect(Rect.fromLTWH(cx - 4, bot + 22, 8, 3), Paint()..color = goldB);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant LanternPainter o) => o.phase != phase || o.ring != ring;
}
