import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_config_service.dart';
import '../services/character_lines.dart';
import '../services/character_service.dart';
import '../services/weather_service.dart';
import 'character_companion.dart';

/// App-wide weather layer. Draws the effect and lets the companion react:
/// umbrella in rain, startle at thunder, look up at clouds, catch snow,
/// petals and sparks. Ignores all touches. Hidden while the video player
/// (or a dialog) is up, see [WeatherService.blocked].
class WeatherLayer extends StatefulWidget {
  const WeatherLayer({super.key});

  @override
  State<WeatherLayer> createState() => _WeatherLayerState();
}

class _WeatherLayerState extends State<WeatherLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 6));
  final WeatherService _w = WeatherService.instance;
  int _shownId = -1;

  @override
  void initState() {
    super.initState();
    _w.remoteOn = AppConfigService.instance.feature('weather_events') && AppConfigService.instance.expWeather;
    _w.start();
    _w.addListener(_onChange);
  }

  void _onChange() {
    final e = _w.current;
    if (e != null && e.id != _shownId) {
      _shownId = e.id;
      _c.duration = e.duration;
      _c.forward(from: 0);
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _w.removeListener(_onChange);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = _w.current;
    if (e == null || _w.calm) return const SizedBox.shrink();
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      return const SizedBox.shrink();
    }
    CharacterService? chars;
    try {
      chars = Provider.of<CharacterService>(context, listen: false);
    } catch (_) {}
    final ch = (chars == null || chars.isClassic) ? null : chars.current;
    final cs = chars;
    _w.worldId = () => (cs == null || cs.isClassic) ? 'classic' : (cs.current?.id ?? 'classic');
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            final env = math.min(1.0, math.min(t / 0.12, (1 - t) / 0.2))
                .clamp(0.0, 1.0);
            return Stack(children: [
              Positioned.fill(
                child: CustomPaint(
                  key: ValueKey('weather-${e.kind.name}'),
                  painter: WeatherPainter(e.kind, t, env, e.id),
                ),
              ),
              if (ch != null)
                _Reactor(kind: e.kind, t: t, env: env, ch: ch, salt: e.id),
            ]);
          },
        ),
      ),
    );
  }
}

class WeatherPainter extends CustomPainter {
  WeatherPainter(this.kind, this.t, this.env, this.seed);
  final WxKind kind;
  final double t, env;
  final int seed;

  double _r(int i, int k) {
    final v = math.sin((i * 12.9898 + k * 78.233 + seed * 3.17)) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    switch (kind) {
      case WxKind.rain:
      case WxKind.storm:
        final storm = kind == WxKind.storm;
        canvas.drawRect(Offset.zero & size,
            Paint()..color = Colors.black.withValues(alpha: (storm ? 0.28 : 0.16) * env));
        final p = Paint()
          ..color = const Color(0xFFBFD6FF).withValues(alpha: 0.5 * env)
          ..strokeWidth = 1.4;
        final n = storm ? 110 : 75;
        for (var i = 0; i < n; i++) {
          final sp = 1.6 + _r(i, 1) * 1.2;
          final y = (((t * sp * 2.2) + _r(i, 2)) % 1.0) * (h + 80) - 40;
          final x = _r(i, 3) * (w + 40) - 20 + y * 0.12;
          canvas.drawLine(Offset(x, y), Offset(x - 5, y + 22), p);
        }
        if (storm) {
          double flash = 0;
          for (final f in const [0.30, 0.38, 0.62]) {
            final d = t - f;
            if (d >= 0 && d < 0.06) flash = math.max(flash, 1 - d / 0.06);
          }
          if (flash > 0) {
            canvas.drawRect(Offset.zero & size,
                Paint()..color = Colors.white.withValues(alpha: 0.5 * flash));
          }
        }
        break;
      case WxKind.clouds:
        final p = Paint()
          ..color = Colors.white.withValues(alpha: 0.30 * env)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
        for (var i = 0; i < 5; i++) {
          final cx = ((_r(i, 4) + t * (0.10 + _r(i, 5) * 0.12)) % 1.3 - 0.15) * w;
          final cy = h * (0.08 + _r(i, 6) * 0.35);
          final s = 50 + _r(i, 7) * 50;
          canvas.drawCircle(Offset(cx, cy), s, p);
          canvas.drawCircle(Offset(cx + s * 0.9, cy + s * 0.15), s * 0.8, p);
          canvas.drawCircle(Offset(cx - s * 0.9, cy + s * 0.2), s * 0.7, p);
        }
        break;
      case WxKind.snow:
        final p = Paint()..color = Colors.white.withValues(alpha: 0.85 * env);
        for (var i = 0; i < 55; i++) {
          final sp = 0.5 + _r(i, 1) * 0.6;
          final y = (((t * sp * 1.6) + _r(i, 2)) % 1.0) * (h + 20) - 10;
          final x = _r(i, 3) * w + math.sin(t * 6 + i) * 14;
          canvas.drawCircle(Offset(x, y), 1.6 + _r(i, 4) * 2.4, p);
        }
        break;
      case WxKind.petals:
        final p = Paint()..color = const Color(0xFFFFB7C9).withValues(alpha: 0.9 * env);
        for (var i = 0; i < 26; i++) {
          final sp = 0.5 + _r(i, 1) * 0.5;
          final y = (((t * sp * 1.4) + _r(i, 2)) % 1.0) * (h + 30) - 15;
          final x = (_r(i, 3) * w + t * 80 * sp + math.sin(t * 5 + i) * 20) % w;
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(t * 4 + i);
          canvas.drawOval(
              Rect.fromCenter(center: Offset.zero, width: 9, height: 5), p);
          canvas.restore();
        }
        break;
      case WxKind.sparks:
        for (var i = 0; i < 40; i++) {
          final sp = 0.6 + _r(i, 1) * 0.8;
          final y = h - (((t * sp * 1.2) + _r(i, 2)) % 1.0) * (h * 0.8);
          final x = _r(i, 3) * w + math.sin(t * 7 + i) * 10;
          final tw = 0.5 + 0.5 * math.sin(t * 20 + i * 2);
          canvas.drawCircle(
              Offset(x, y),
              1.2 + _r(i, 4) * 2.2,
              Paint()
                ..color = Color.lerp(const Color(0xFFFFD36B),
                        const Color(0xFFFF7A2F), _r(i, 5))!
                    .withValues(alpha: 0.9 * env * tw));
        }
        break;
    }
  }

  @override
  bool shouldRepaint(covariant WeatherPainter o) => o.t != t || o.kind != kind;
}

/// The companion steps in at the bottom-left and reacts to the weather.
class _Reactor extends StatelessWidget {
  const _Reactor(
      {required this.kind,
      required this.t,
      required this.env,
      required this.ch,
      required this.salt});
  final WxKind kind;
  final double t, env;
  final HeroCharacter ch;
  final int salt;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.of(context).padding.bottom;
    // Reaction transform.
    double dx = 0, dy = 0, rot = 0, scale = 1;
    var pose = 'greeting';
    var lineKey = kind.name;
    switch (kind) {
      case WxKind.rain:
        dx = math.sin(t * 5) * 2;
        break;
      case WxKind.storm:
        pose = 'watching';
        final d = t - 0.30;
        if (d >= 0 && d < 0.2) {
          final k = 1 - d / 0.2;
          dx = math.sin(d * 140) * 7 * k; // startle shake
          scale = 1 + 0.07 * k;
          lineKey = 'storm';
        }
        break;
      case WxKind.clouds:
        pose = 'watching';
        rot = -0.07;
        dy = -4 + math.sin(t * 4) * 1.5;
        break;
      default:
        dy = math.sin(t * 9) * 3;
    }
    final slide = (1 - env) * 90;
    return Positioned(
      left: 6,
      bottom: pad + 62,
      child: Opacity(
        opacity: env,
        child: Transform.translate(
          offset: Offset(-slide, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.translate(
                offset: Offset(dx, dy),
                child: Transform.rotate(
                  angle: rot,
                  child: Transform.scale(
                    scale: scale,
                    child: SizedBox(
                      key: const ValueKey('weather-reactor'),
                      height: 150,
                      child: Stack(clipBehavior: Clip.none, children: [
                        Positioned.fill(
                          top: kind == WxKind.rain ? 28 : 0,
                          child: AnimatedCharacter(
                              character: ch,
                              pose: pose,
                              height: 130,
                              particles: false,
                              glow: false),
                        ),
                        if (kind == WxKind.rain)
                          Positioned(
                            left: 0,
                            right: 0,
                            top: 0,
                            child: CustomPaint(
                              key: const ValueKey('umbrella'),
                              size: const Size(110, 52),
                              painter: UmbrellaPainter(ch.accent, ch.accent2),
                            ),
                          ),
                      ]),
                    ),
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.only(bottom: 30),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                constraints: const BoxConstraints(maxWidth: 170),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: ch.accent2.withValues(alpha: 0.6)),
                ),
                child: Text(CharacterLines.of(lineKey, salt: salt),
                    style: const TextStyle(
                        color: Colors.white, fontSize: 12.5, height: 1.25)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class UmbrellaPainter extends CustomPainter {
  UmbrellaPainter(this.a, this.b);
  final Color a, b;

  @override
  void paint(Canvas canvas, Size s) {
    final cx = s.width / 2;
    final rect = Rect.fromLTWH(4, 4, s.width - 8, s.height * 1.5);
    final canopy = Path()..addArc(rect, math.pi, math.pi);
    canvas.drawPath(canopy, Paint()..color = a);
    final rib = Paint()
      ..color = b.withValues(alpha: 0.9)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    for (final f in const [0.3, 0.5, 0.7]) {
      canvas.drawLine(Offset(cx, 4), Offset(4 + (s.width - 8) * f, s.height * 0.78), rib);
    }
    canvas.drawPath(canopy, rib);
    canvas.drawLine(Offset(cx, s.height * 0.78), Offset(cx, s.height), rib..strokeWidth = 2.2);
  }

  @override
  bool shouldRepaint(covariant UmbrellaPainter o) => false;
}
