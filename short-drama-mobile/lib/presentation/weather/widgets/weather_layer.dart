import 'dart:math' as math;


import 'package:flutter/material.dart';
import '../../../widgets/bubble_keepout.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import '../../../core/hero_config.dart';
import '../../../services/app_config_service.dart';
import '../../../services/character/character_lines.dart';
import '../../../services/character/character_service.dart';
import '../../../services/media/weather_service.dart';
import '../../character/widgets/character_companion.dart';
import 'weather_overlay.dart';
import 'pack_clouds.dart';
import 'pack_weather_layer.dart';

/// The one gate the weather layer answers to: `features.weatherEvents`.
///
/// It used to be two gates, and neither worked: the features key it read
/// (`weather_events`) was never sent by the API, and the `experience` half
/// defaulted to true, so the dashboard switch gated nothing at all. A missing
/// key still means ON - the layer was on before the switch existed, and a
/// config that has not loaded must not change that.
bool weatherLayerEnabled() =>
    AppConfigService.instance.feature('weatherEvents');

/// App-wide weather layer. Draws the effect and lets the companion react:
/// umbrella in rain, startle at thunder, look up at clouds, catch snow,
/// petals and sparks. Ignores all touches. Hidden while the video player
/// (or a dialog) is up, see [WeatherService.blocked].
class WeatherLayer extends StatefulWidget {
  const WeatherLayer({super.key});

  /// Screens that need a clean surface (the Arena rooms) hold the weather off
  /// while they are up. A count, not a flag, so nested Arena screens stack.
  static final ValueNotifier<int> held = ValueNotifier<int>(0);
  static void hold() => held.value = held.value + 1;
  static void release() => held.value = held.value > 0 ? held.value - 1 : 0;

  @override
  State<WeatherLayer> createState() => _WeatherLayerState();
}

class _WeatherLayerState extends State<WeatherLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 6));
  final WeatherService _w = WeatherService.instance;
  int _shownId = -1;

  /// 1.0 normally; drops to 0.55 when frames run slow (low-end phones) so the
  /// overlay never costs the app its smoothness. Sticky within a session.
  double _quality = 1.0;
  int _slow = 0, _seen = 0;

  /// Set when a bundled pack loop cannot be decoded, so this screen goes back
  /// to the drawn weather for the rest of its life.
  bool _packFailed = false;

  /// Set when the owner's cloud loop cannot be decoded; the drawn clouds come
  /// back for the rest of this screen's life.
  bool _cloudFailed = false;

  void _timings(List<FrameTiming> ts) {
    if (_w.current == null || _quality < 1.0) return;
    for (final t in ts) {
      _seen++;
      if (t.totalSpan.inMilliseconds > 22) _slow++;
    }
    if (_seen >= 45) {
      if (_slow / _seen > 0.25 && mounted) setState(() => _quality = 0.55);
      _seen = 0;
      _slow = 0;
    }
  }

  @override
  void initState() {
    super.initState();
    _w.remoteOn = weatherLayerEnabled();
    _w.start();
    _w.addListener(_onChange);
    WeatherLayer.held.addListener(_onHeld);
    SchedulerBinding.instance.addTimingsCallback(_timings);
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
    WeatherLayer.held.removeListener(_onHeld);
    SchedulerBinding.instance.removeTimingsCallback(_timings);
    _c.dispose();
    super.dispose();
  }

  void _onHeld() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // An Arena room asked for a clean surface: rain and lightning over a
    // leaderboard, the lobby buttons and the rank rows made them unreadable.
    if (WeatherLayer.held.value > 0) return const SizedBox.shrink();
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
            // A bundled pack loop is live for this kind when the dashboard
            // switch is on, the loop has not failed to decode, and the kind
            // has one.
            final packLoop = PackWeather.enabled &&
                !_packFailed &&
                PackWeather.assetFor(e.kind) != null;
            // Storm is the exception by design: its loop is ONLY the
            // lightning (a bolt and its glow), so the drawn storm keeps
            // painting the rain and sky underneath while the loop is live,
            // with its wash and drawn bolt off — exactly one lightning
            // shows and the stripped grey never comes back.
            final packLightning = packLoop && e.kind == WxKind.storm;
            // Every other loop is a complete particle field (rain streaks,
            // snow, petals, embers): while it is live it REPLACES the drawn
            // weather for its kind — painter and sprite drift both stand
            // down, so the effect is never painted twice. If the loop fails
            // to decode, onFailed flips _packFailed and the drawn weather
            // comes back on its own.
            final packReplaces = packLoop && e.kind != WxKind.storm;
            return Stack(children: [
              // The drawn painter is the weather whenever no pack loop
              // replaces it (and, for storm, underneath the lightning loop).
              if (!packReplaces &&
                  !(e.kind == WxKind.clouds &&
                      PackClouds.enabled &&
                      !_cloudFailed))
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    key: ValueKey('weather-${e.kind.name}'),
                    painter: overlayHandles(e.kind)
                        ? WeatherOverlayPainter(
                            kind: e.kind,
                            secs: t * e.duration.inMilliseconds / 1000.0,
                            env: env,
                            seed: e.id,
                            tint: weatherTintFor(_w.worldId()),
                            quality: _quality,
                            // Muse's lightning loop is the light version with
                            // the grey stripped out. While it is on screen the
                            // drawn storm paints no wash and no bolt, so the
                            // grey cannot come back and only one lightning
                            // shows.
                            wash: !packLightning,
                            drawnBolt: !packLightning)
                        : WeatherPainter(e.kind, t, env, e.id),
                  ),
                ),
              ),
              if (!packReplaces &&
                  !(e.kind == WxKind.clouds && PackClouds.enabled))
              Positioned.fill(
                child: SpriteDrift(kind: e.kind, t: t, env: env, seed: e.id),
              ),
              if (e.kind == WxKind.clouds &&
                  PackClouds.enabled &&
                  !_cloudFailed)
                Positioned.fill(
                  // Clouds drift over the top band of the screen; on Rewards that
                  // is the coin number, so they fade to a faint haze there.
                  child: Opacity(
                    opacity: BubbleKeepOut.currentTab == 2 ? 0.15 : 1.0,
                    child: RepaintBoundary(
                    child: PackCloudDrift(
                      env: env,
                      seed: e.id,
                      onFailed: () {
                        if (mounted) setState(() => _cloudFailed = true);
                      },
                    ),
                  ),
                  ),
                ),
              if (HeroConfig.fogEnabled &&
                  (e.kind == WxKind.clouds || e.kind == WxKind.rain))
                Positioned.fill(
                  child: RepaintBoundary(child: PackFog(env: env)),
                ),
              if (packLoop)
                Positioned.fill(
                  child: RepaintBoundary(
                    child: PackWeatherOverlay(
                      kind: e.kind,
                      env: env,
                      onFailed: () {
                        if (mounted) setState(() => _packFailed = true);
                      },
                    ),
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

  /// Soft vertical grade used by rain and storm: darker, cooler sky and a
  /// pale mist near the ground.
  void _sky(Canvas canvas, Size size, double dark, Color tint) {
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(Colors.black, tint, 0.35)!.withValues(alpha: dark * env),
              Colors.black.withValues(alpha: dark * 0.35 * env),
              const Color(0xFF9FB4D6).withValues(alpha: 0.20 * env),
            ],
            stops: const [0, 0.6, 1],
          ).createShader(Offset.zero & size));
  }

  /// One depth layer of rain streaks: [n] drops, speed, length, width, alpha.
  void _rainLayer(Canvas canvas, Size size, int layer, int n, double speed,
      double len, double width, double alpha, double wind, double blur) {
    final w = size.width, h = size.height;
    final p = Paint()
      ..color = const Color(0xFFD6E4FF).withValues(alpha: alpha * env)
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    if (blur > 0) p.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
    for (var i = 0; i < n; i++) {
      final k = i + layer * 1000;
      final sp = speed * (0.85 + _r(k, 1) * 0.3);
      final y = (((t * sp * 2.4) + _r(k, 2)) % 1.0) * (h + len * 2) - len;
      final x = _r(k, 3) * (w + 80) - 40 + y * wind;
      canvas.drawLine(Offset(x, y), Offset(x - len * wind * 1.6, y + len), p);
    }
  }

  /// Ground ripples: small expanding ellipses along the bottom edge.
  void _ripples(Canvas canvas, Size size, int n) {
    final w = size.width, h = size.height;
    for (var i = 0; i < n; i++) {
      final ph = (t * 3.2 + _r(i, 11)) % 1.0;
      final x = _r(i, 12) * w;
      final y = h - 6 - _r(i, 13) * 70;
      final r = 3 + ph * 16;
      canvas.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: r * 2, height: r * 0.7),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = const Color(0xFFD6E4FF).withValues(alpha: (1 - ph) * 0.35 * env));
    }
  }

  /// Ground shimmer for the dry weather kinds: slow rings that bloom where
  /// flakes, petals and embers settle, instead of a rain splash.
  void _glimmer(Canvas canvas, Size size, int n, Color color) {
    final w = size.width, h = size.height;
    for (var i = 0; i < n; i++) {
      final ph = (t * 1.1 + _r(i, 31)) % 1.0;
      final x = _r(i, 32) * w;
      final y = h - 4 - _r(i, 33) * 46;
      final r = 2 + ph * 9;
      canvas.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: r * 2, height: r * 0.55),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.9
            ..color = color.withValues(alpha: (1 - ph) * 0.22 * env));
    }
  }

  /// Bolt: a jagged line from the top, with a wide glow.
  void _bolt(Canvas canvas, Size size, double x0, double flash) {
    final path = Path()..moveTo(x0, 0);
    var x = x0, y = 0.0;
    for (var i = 0; i < 9; i++) {
      x += (_r(i, 21) - 0.5) * 60;
      y += size.height * 0.07 + _r(i, 22) * 30;
      path.lineTo(x, y);
    }
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..color = const Color(0xFFBFD0FF).withValues(alpha: 0.35 * flash)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white.withValues(alpha: 0.95 * flash));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    switch (kind) {
      case WxKind.rain:
      case WxKind.storm:
        final storm = kind == WxKind.storm;
        _sky(canvas, size, storm ? 0.46 : 0.30, const Color(0xFF0B1A3A));
        final wind = storm ? 0.22 : 0.10;
        // Far, mid and near layers (parallax): thin and soft to thick and fast.
        _rainLayer(canvas, size, 0, storm ? 130 : 110, 0.8, 14, 0.8, 0.25, wind, 0);
        _rainLayer(canvas, size, 1, storm ? 90 : 80, 1.2, 24, 1.3, 0.42, wind, 0);
        _rainLayer(canvas, size, 2, storm ? 40 : 30, 1.9, 44, 2.2, 0.55, wind * 1.2, 1.2);
        _ripples(canvas, size, storm ? 16 : 10);
        if (storm) {
          double flash = 0;
          double bx = w * 0.3;
          var k = 0;
          for (final f in const [0.30, 0.38, 0.62]) {
            final d = t - f;
            if (d >= 0 && d < 0.07) {
              final v = 1 - d / 0.07;
              if (v > flash) {
                flash = v;
                bx = w * (0.2 + 0.25 * k);
              }
            }
            k++;
          }
          if (flash > 0) {
            // Sky glow from the top plus the bolt itself.
            canvas.drawRect(
                Offset.zero & size,
                Paint()
                  ..shader = LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFFDCE6FF).withValues(alpha: 0.55 * flash),
                      const Color(0xFFDCE6FF).withValues(alpha: 0.08 * flash),
                    ],
                  ).createShader(Offset.zero & size));
            _bolt(canvas, size, bx, flash);
          }
        }
        // Vignette to focus the eye.
        canvas.drawRect(
            Offset.zero & size,
            Paint()
              ..shader = RadialGradient(
                radius: 1.0,
                colors: [Colors.transparent, Colors.black.withValues(alpha: 0.35 * env)],
                stops: const [0.55, 1],
              ).createShader(Offset.zero & size));
        break;
      case WxKind.clouds:
        // Three drifting banks at different heights and speeds, soft edges.
        for (var layer = 0; layer < 3; layer++) {
          final p = Paint()
            ..color = Color.lerp(const Color(0xFFFFFFFF), const Color(0xFF8FA0BF), layer / 2)!
                .withValues(alpha: (0.22 - layer * 0.04) * env)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 18 + layer * 6.0);
          for (var i = 0; i < 4; i++) {
            final k = i + layer * 10;
            final cx = ((_r(k, 4) + t * (0.06 + layer * 0.05 + _r(k, 5) * 0.08)) % 1.4 - 0.2) * w;
            final cy = h * (0.05 + layer * 0.12 + _r(k, 6) * 0.18);
            final sz = 60 + _r(k, 7) * 60 + layer * 20;
            canvas.drawCircle(Offset(cx, cy), sz, p);
            canvas.drawCircle(Offset(cx + sz * 0.9, cy + sz * 0.15), sz * 0.8, p);
            canvas.drawCircle(Offset(cx - sz * 0.9, cy + sz * 0.2), sz * 0.7, p);
            canvas.drawCircle(Offset(cx + sz * 0.2, cy - sz * 0.3), sz * 0.7, p);
          }
        }
        // Light shafts through the clouds.
        for (var i = 0; i < 3; i++) {
          final x = w * (0.2 + i * 0.3) + math.sin(t * 2 + i) * 20;
          final path = Path()
            ..moveTo(x, 0)
            ..lineTo(x + 70, h * 0.7)
            ..lineTo(x - 30, h * 0.7)
            ..close();
          canvas.drawPath(path, Paint()..color = const Color(0xFFFFF1C9).withValues(alpha: 0.07 * env));
        }
        break;
      case WxKind.snow:
        canvas.drawRect(
            Offset.zero & size,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF9CB8E6).withValues(alpha: 0.12 * env),
                  const Color(0xFFEAF2FF).withValues(alpha: 0.18 * env),
                ],
              ).createShader(Offset.zero & size));
        // Three sizes: far specks, mid flakes, near blurred flakes.
        for (var layer = 0; layer < 3; layer++) {
          final n = [60, 34, 14][layer];
          final base = [1.1, 2.4, 5.0][layer];
          final p = Paint()
            ..color = Colors.white.withValues(alpha: [0.55, 0.8, 0.55][layer] * env);
          if (layer == 2) p.maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
          for (var i = 0; i < n; i++) {
            final k = i + layer * 100;
            final sp = (0.35 + layer * 0.25) * (0.8 + _r(k, 1) * 0.4);
            final y = (((t * sp * 1.7) + _r(k, 2)) % 1.0) * (h + 30) - 15;
            final x = _r(k, 3) * w + math.sin(t * 6 + k) * (8 + layer * 10);
            canvas.drawCircle(Offset(x, y), base * (0.7 + _r(k, 4) * 0.6), p);
          }
        }
        _glimmer(canvas, size, 7, Colors.white);
        break;
      case WxKind.petals:
        final cols = [const Color(0xFFFFB7C9), const Color(0xFFFF8FAB), const Color(0xFFFFD6E0)];
        for (var layer = 0; layer < 2; layer++) {
          final n = layer == 0 ? 22 : 12;
          for (var i = 0; i < n; i++) {
            final k = i + layer * 50;
            final sp = (0.4 + layer * 0.4) * (0.7 + _r(k, 1) * 0.6);
            final y = (((t * sp * 1.4) + _r(k, 2)) % 1.0) * (h + 30) - 15;
            final x = (_r(k, 3) * w + t * 90 * sp + math.sin(t * 5 + k) * 22) % w;
            final sc = layer == 0 ? 1.0 : 1.7;
            canvas.save();
            canvas.translate(x, y);
            canvas.rotate(t * 4 + k);
            final pp = Paint()..color = cols[k % 3].withValues(alpha: (layer == 0 ? 0.75 : 0.95) * env);
            if (layer == 1) pp.maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);
            canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 9 * sc, height: 5 * sc), pp);
            canvas.restore();
          }
        }
        _glimmer(canvas, size, 6, const Color(0xFFFFB7C9));
        break;
      case WxKind.sparks:
        // Warm glow from below plus embers with soft halos.
        canvas.drawRect(
            Offset.zero & size,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.center,
                colors: [
                  const Color(0xFFFF6A2B).withValues(alpha: 0.30 * env),
                  Colors.transparent,
                ],
              ).createShader(Offset.zero & size));
        for (var i = 0; i < 46; i++) {
          final sp = 0.6 + _r(i, 1) * 0.8;
          final y = h - (((t * sp * 1.2) + _r(i, 2)) % 1.0) * (h * 0.85);
          final x = _r(i, 3) * w + math.sin(t * 7 + i) * 12;
          final tw = 0.5 + 0.5 * math.sin(t * 20 + i * 2);
          final c = Color.lerp(const Color(0xFFFFD36B), const Color(0xFFFF7A2F), _r(i, 5))!;
          final r = 1.2 + _r(i, 4) * 2.4;
          canvas.drawCircle(Offset(x, y), r * 3,
              Paint()..color = c.withValues(alpha: 0.18 * env * tw)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
          canvas.drawCircle(Offset(x, y), r, Paint()..color = c.withValues(alpha: 0.95 * env * tw));
        }
        _glimmer(canvas, size, 9, const Color(0xFFFFD36B));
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
                      // Explicit width: every child of the Stack below is
                      // Positioned, so the Stack has no intrinsic width and
                      // would otherwise collapse to zero and paint a sliver.
                      width: 110,
                      height: 150,
                      child: Stack(clipBehavior: Clip.none, children: [
                        Positioned.fill(
                          top: kind == WxKind.rain ? 28 : 0,
                          child: AnimatedCharacter(
                              character: ch,
                              pose: pose,
                              height: 130,
                              particles: false,
                              // Mounted app-wide: it animates beside whatever
                              // holds the pack slot rather than taking it, so a
                              // weather event can never freeze a companion on
                              // the tab the viewer is looking at.
                              parallelAnimation: true,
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

/// A few painted weather sprites drifting over the procedural effect. Light:
/// at most 7 small images. Never shown over the video (the layer is blocked
/// there) and ignores touches.
class SpriteDrift extends StatelessWidget {
  const SpriteDrift(
      {super.key,
      required this.kind,
      required this.t,
      required this.env,
      required this.seed});
  final WxKind kind;
  final double t, env;
  final int seed;

  static int spriteIndex(WxKind k) {
    switch (k) {
      case WxKind.rain:
      case WxKind.storm:
        return 0;
      case WxKind.clouds:
        return 7;
      case WxKind.snow:
        return 1;
      case WxKind.petals:
        return 6;
      case WxKind.sparks:
        return 3;
    }
  }

  double _r(int i, int k) {
    final v = math.sin((i * 12.9898 + k * 78.233 + seed * 3.17)) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  Widget build(BuildContext context) {
    // The painted rain sprites read as fat comets on a phone; rain and storm
    // are drawn entirely by the code painter (layered streaks, splashes).
    if (kind == WxKind.rain || kind == WxKind.storm || kind == WxKind.clouds) {
      return const SizedBox.shrink();
    }
    final size = MediaQuery.sizeOf(context);
    final idx = spriteIndex(kind);
    final rising = kind == WxKind.sparks;
    final fast = kind == WxKind.rain || kind == WxKind.storm;
    final n = fast ? 6 : 7;
    return IgnorePointer(
      child: Stack(clipBehavior: Clip.hardEdge, children: [
        for (var i = 0; i < n; i++)
          Builder(builder: (_) {
            final sp = (fast ? 2.2 : 0.9) * (0.8 + _r(i, 1) * 0.4);
            var p = ((t * sp) + _r(i, 2)) % 1.0;
            if (rising) p = 1 - p;
            final sz = (fast ? 46.0 : 30.0 + _r(i, 3) * 36);
            final x = _r(i, 4) * (size.width - sz) +
                (kind == WxKind.clouds || kind == WxKind.petals
                    ? math.sin(t * 6.28 + i) * 18
                    : 0);
            final y = p * (size.height + sz) - sz;
            final fade = math.min(1.0, math.min(p / 0.1, (1 - p) / 0.15));
            return Positioned(
              left: x,
              top: y,
              child: Opacity(
                opacity: (0.75 * env * fade).clamp(0.0, 1.0),
                child: Image.asset('assets/art/weather_$idx.webp',
                    width: sz,
                    cacheWidth: 96,
                    errorBuilder: (_, __, ___) => const SizedBox()),
              ),
            );
          }),
      ]),
    );
  }
}
