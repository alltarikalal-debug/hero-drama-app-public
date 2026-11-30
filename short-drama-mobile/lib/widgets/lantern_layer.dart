import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/audio_service.dart';
import '../services/level_service.dart';
import '../services/weather_service.dart';

/// A red lantern now and then floats down. Tap it for a little XP (capped per
/// day, see [LevelService.recordBonusXp]). Never over the player, dialogs or
/// the paywall, never in calm mode. Only the lantern takes touches.
class LanternLayer extends StatefulWidget {
  const LanternLayer({super.key, this.xp = 8, this.checkEvery = const Duration(seconds: 25)});
  final int xp;
  final Duration checkEvery;

  @override
  State<LanternLayer> createState() => _LanternLayerState();
}

class _LanternLayerState extends State<LanternLayer>
    with SingleTickerProviderStateMixin {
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

  Future<void> _tap() async {
    if (_popped) return;
    final g = await LevelService().recordBonusXp(widget.xp);
    AudioService.instance?.sfx('success');
    if (!mounted) return;
    setState(() {
      _popped = true;
      _granted = g;
    });
    Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _active = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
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
        animation: _c,
        builder: (_, __) {
          final t = _c.value;
          final y = -60 + t * (size.height * 0.75);
          final x = _x * size.width + math.sin(t * 9) * 16;
          return Stack(children: [
            Positioned(
              left: x - 28,
              top: y,
              child: GestureDetector(
                key: const ValueKey('lantern'),
                behavior: HitTestBehavior.opaque,
                onTap: _tap,
                child: _popped
                    ? Text(
                        _granted > 0 ? '+$_granted 经验' : '今日灯笼已满',
                        style: const TextStyle(
                            color: Color(0xFFFFD36B),
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            decoration: TextDecoration.none,
                            shadows: [Shadow(blurRadius: 8, color: Colors.black)]),
                      )
                    : const SizedBox(
                        width: 56,
                        height: 76,
                        child: CustomPaint(painter: LanternPainter()),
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
  const LanternPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final cx = s.width / 2;
    final gold = Paint()..color = const Color(0xFFE8B04A);
    canvas.drawRect(Rect.fromLTWH(cx - 3, 0, 6, 8), gold);
    final body = RRect.fromRectAndRadius(
        Rect.fromLTWH(4, 8, s.width - 8, s.height - 28), const Radius.circular(18));
    canvas.drawShadow(Path()..addRRect(body), const Color(0xFFFFB347), 10, true);
    canvas.drawRRect(
        body,
        Paint()
          ..shader = const RadialGradient(
                  colors: [Color(0xFFFF6A4D), Color(0xFFC0211B)])
              .createShader(body.outerRect));
    final rib = Paint()
      ..color = const Color(0xFFFFD36B).withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawOval(Rect.fromLTWH(cx - 8, 8, 16, s.height - 28), rib);
    canvas.drawRect(Rect.fromLTWH(cx - 12, 6, 24, 5), gold);
    canvas.drawRect(Rect.fromLTWH(cx - 12, s.height - 22, 24, 5), gold);
    final tassel = Paint()
      ..color = const Color(0xFFE8B04A)
      ..strokeWidth = 2;
    for (final dx in [-6.0, 0.0, 6.0]) {
      canvas.drawLine(Offset(cx + dx, s.height - 17), Offset(cx + dx, s.height), tassel);
    }
  }

  @override
  bool shouldRepaint(covariant LanternPainter old) => false;
}
