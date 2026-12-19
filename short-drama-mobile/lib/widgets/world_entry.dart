import '../core/zt.dart';
import '../l10n/app_localizations.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/media/audio_service.dart';
import '../services/character/character_service.dart';
import '../services/media/weather_service.dart';
import '../presentation/character/widgets/character_companion.dart';
import '../presentation/weather/widgets/weather_layer.dart';

/// Simplified Chinese display names for the five companions.
const ZhNames kCnName = ZhNames();

/// Weather used for the miniature world of each id.
WxKind miniWeather(String id) =>
    (WeatherService.byWorld[id] ?? WeatherService.byWorld['classic']!).first;

/// A light live miniature of a world: backdrop, looping weather painter and
/// the character. No video, one controller, no particles on the character.
class WorldMini extends StatefulWidget {
  const WorldMini({
    super.key,
    required this.character,
    this.height = 200,
    this.showName = true,
  });
  final HeroCharacter? character;
  final double height;

  /// Whether the mini paints the character's name over the art. It does by
  /// default, because on its own it is a poster. A caller that already prints
  /// the name underneath - the chooser card does, in its text column - turns
  /// this off, so one card never carries two names in two sizes.
  final bool showName;

  @override
  State<WorldMini> createState() => _WorldMiniState();
}

class _WorldMiniState extends State<WorldMini>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 7))
        ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
    final ch = widget.character;
    final id = ch?.id ?? 'classic';
    final a = ch?.accent ?? const Color(0xFF8E1B1B);
    final b = ch?.accent2 ?? const Color(0xFFE8B04A);
    final still = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (still) _c.stop();
    return ClipRRect(
      key: ValueKey('world-mini-$id'),
      borderRadius: BorderRadius.circular(22),
      child: Stack(fit: StackFit.expand, children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color.lerp(a, Colors.black, 0.15)!, Color.lerp(b, Colors.black, 0.75)!],
            ),
          ),
        ),
        AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(
              painter: WeatherPainter(miniWeather(id), _c.value, 1, 7)),
        ),
        if (ch != null)
          Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedCharacter(
                character: ch,
                pose: 'watching',
                height: widget.height * 0.85,
                particles: false,
                priority: true,
                glow: false),
          )
        else
          Center(
              child: Text(l10n.worldClassic,
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 44,
                      fontWeight: FontWeight.w800))),
        // The mini's own label, over the art. A caller that already prints the
        // name underneath (the chooser card does, in its text column) turns it
        // off with showName: false, so one card never carries two names in two
        // sizes, one glowing and one not.
        if (widget.showName)
          Positioned(
            left: 0,
            right: 0,
            bottom: 8,
            child: Text(kCnName[id] ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    shadows: [Shadow(blurRadius: 6, color: Colors.black)])),
          ),
      ]),
    );
  }
}

/// Which wipe a world uses.
enum EntryStyle { ink, fire, snow, petals, gold, classic }

EntryStyle entryStyleFor(String id) => switch (id) {
      'shenyue' || 'luna' => EntryStyle.ink,
      'huoling' || 'blaze' => EntryStyle.fire,
      'xuelian' || 'frost' => EntryStyle.snow,
      'fengyu' || 'viper' => EntryStyle.petals,
      'jinlei' || 'thunder' => EntryStyle.gold,
      _ => EntryStyle.classic,
    };

/// First entry to a world gets the long cut, repeat entries the short one.
Future<bool> worldSeenBefore(String id) async {
  try {
    final p = await SharedPreferences.getInstance();
    final k = 'world_entry_seen_$id';
    final seen = p.getBool(k) ?? false;
    await p.setBool(k, true);
    return seen;
  } catch (_) {
    return false;
  }
}

/// Full-screen cinematic: the card zooms through, a world-specific wipe
/// sweeps in, the character appears with the Chinese name, then [onDone].
/// Tap skips on repeat entries.
class WorldEntry extends StatefulWidget {
  const WorldEntry(
      {super.key, required this.character, required this.short, required this.onDone});
  final HeroCharacter? character;
  final bool short;
  final VoidCallback onDone;

  @override
  State<WorldEntry> createState() => _WorldEntryState();
}

class _WorldEntryState extends State<WorldEntry>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.short ? 650 : 1900));
  bool _done = false;

  @override
  void initState() {
    super.initState();
    AudioService.instance?.sfx('success');
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) _finish();
    });
    _c.forward();
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ch = widget.character;
    final id = ch?.id ?? 'classic';
    final a = ch?.accent ?? const Color(0xFF8E1B1B);
    final b = ch?.accent2 ?? const Color(0xFFE8B04A);
    final style = entryStyleFor(id);
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return GestureDetector(
      key: const ValueKey('world-entry'),
      behavior: HitTestBehavior.opaque,
      onTap: widget.short ? _finish : null,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = reduce ? 1.0 : _c.value;
          final wipe = Curves.easeInOutCubic.transform((t / 0.55).clamp(0.0, 1.0));
          final reveal = Curves.easeOut.transform(((t - 0.45) / 0.4).clamp(0.0, 1.0));
          final out = ((t - 0.88) / 0.12).clamp(0.0, 1.0);
          return Opacity(
            opacity: 1 - out * 0.0,
            child: Stack(fit: StackFit.expand, children: [
              Container(color: Colors.black.withValues(alpha: (t / 0.15).clamp(0.0, 1.0))),
              CustomPaint(painter: _WipePainter(style, wipe, t, a, b)),
              Center(
                child: Opacity(
                  opacity: reveal * (1 - out),
                  child: Transform.scale(
                    scale: 0.7 + 0.5 * reveal + 0.25 * t,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      if (ch != null)
                        AnimatedCharacter(
                            character: ch,
                            pose: 'greeting',
                            height: 260,
                            particles: false,
                            glow: false),
                      const SizedBox(height: 8),
                      Text(kCnName[id] ?? '',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              shadows: [Shadow(blurRadius: 12, color: Colors.black)])),
                    ]),
                  ),
                ),
              ),
              // Calligraphy emblem fading in behind the name.
              Center(
                child: Opacity(
                  opacity: 0.16 * reveal * (1 - out),
                  child: Transform.scale(
                    scale: 1.0 + 0.35 * t,
                    child: Text(_entryEmblem[id] ?? '',
                        style: TextStyle(
                            fontSize: 300,
                            height: 1,
                            fontWeight: FontWeight.w900,
                            color: b)),
                  ),
                ),
              ),
              // Cinema letterbox bars slide in and out.
              if (!reduce) ...[
                Align(
                  alignment: Alignment.topCenter,
                  child: Container(height: 64 * math.sin(math.pi * t), color: Colors.black),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(height: 64 * math.sin(math.pi * t), color: Colors.black),
                ),
              ],
              if (out > 0)
                Container(color: Colors.black.withValues(alpha: out)),
            ]),
          );
        },
      ),
    );
  }
}

class _WipePainter extends CustomPainter {
  _WipePainter(this.style, this.wipe, this.t, this.a, this.b);
  final EntryStyle style;
  final double wipe, t;
  final Color a, b;

  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height / 2);
    final maxR = math.sqrt(s.width * s.width + s.height * s.height) / 2 * 1.1;
    final r = maxR * wipe;
    final base = switch (style) {
      EntryStyle.ink => const Color(0xFF111418),
      EntryStyle.snow => const Color(0xFFDCEBFA),
      EntryStyle.petals => const Color(0xFFF7C5D3),
      _ => a,
    };
    if (style == EntryStyle.ink) {
      // Ink bleeding out from several blots.
      final p = Paint()
        ..color = base.withValues(alpha: 0.96)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
      for (var i = 0; i < 6; i++) {
        final ang = i * math.pi / 3 + 0.4;
        canvas.drawCircle(
            c + Offset(math.cos(ang), math.sin(ang)) * r * 0.45, r * 0.62, p);
      }
      canvas.drawCircle(c, r * 0.8, p);
    } else {
      canvas.drawCircle(
          c,
          r,
          Paint()
            ..shader = RadialGradient(
              colors: [Color.lerp(base, b, 0.35)!, base],
            ).createShader(Rect.fromCircle(center: c, radius: math.max(r, 1))));
    }
    // Ring of light on the wipe edge.
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = b.withValues(alpha: (1 - wipe) * 0.9));
    // Style accents.
    final rnd = math.Random(3);
    for (var i = 0; i < 28; i++) {
      final x = rnd.nextDouble() * s.width;
      final sp = 0.4 + rnd.nextDouble();
      switch (style) {
        case EntryStyle.fire:
          final y = s.height - ((t * sp * 1.4) % 1.0) * s.height;
          canvas.drawCircle(Offset(x, y), 2 + rnd.nextDouble() * 3,
              Paint()..color = b.withValues(alpha: 0.85));
          break;
        case EntryStyle.snow:
          final y = ((t * sp * 1.2) % 1.0) * s.height;
          canvas.drawCircle(Offset(x, y), 2 + rnd.nextDouble() * 2,
              Paint()..color = Colors.white);
          break;
        case EntryStyle.petals:
          final y = ((t * sp * 1.2) % 1.0) * s.height;
          canvas.drawOval(
              Rect.fromCenter(center: Offset(x, y), width: 10, height: 5),
              Paint()..color = const Color(0xFFE88AA4));
          break;
        case EntryStyle.gold:
          if (t > 0.3 && t < 0.5) {
            canvas.drawRect(Offset.zero & s,
                Paint()..color = b.withValues(alpha: 0.25 * (1 - (t - 0.3) / 0.2)));
          }
          break;
        default:
          break;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WipePainter o) => o.t != t;
}

const Map<String, String> _entryEmblem = {
  'huoling': '火',
  'blaze': '火',
  'shenyue': '月',
  'luna': '月',
  'fengyu': '风',
  'viper': '风',
  'xuelian': '雪',
  'frost': '雪',
  'jinlei': '金',
  'thunder': '金',
};
