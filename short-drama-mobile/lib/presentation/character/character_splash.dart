import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/media/audio_service.dart';
import '../../services/character/character_service.dart';
import 'widgets/character_companion.dart';
import '../../widgets/hero_logo_safe_zone.dart';

/// Character splash: shown once per world after the world is chosen. The
/// companion walks in, the world name fades up, then it closes by itself
/// (tap to skip). The Hero logo is the fixed asset, top-center, inside its
/// clear zone. Never shown in Classic.
class CharacterSplash extends StatefulWidget {
  const CharacterSplash({super.key, this.duration = const Duration(milliseconds: 2600)});
  final Duration duration;

  static String seenKey(String id) => 'character_splash_seen_$id';

  /// Pushes the splash if a world is chosen and its splash was not seen yet.
  /// Two home shells can ask at once (the old one and its replacement after
  /// the chooser), so only one splash may be in flight.
  static bool _inFlight = false;

  static Future<void> maybeShow(BuildContext context) async {
    if (_inFlight) return;
    _inFlight = true;
    try {
      await _maybeShow(context);
    } finally {
      _inFlight = false;
    }
  }

  static Future<void> _maybeShow(BuildContext context) async {
    final svc = context.read<CharacterService>();
    await svc.ready;
    final ch = svc.current;
    if (ch == null || svc.isClassic || !context.mounted) return;
    final p = await SharedPreferences.getInstance();
    if (p.getBool(seenKey(ch.id)) ?? false) return;
    await p.setBool(seenKey(ch.id), true);
    if (!context.mounted) return;
    AudioService.instance?.sfx('open');
    await Navigator.of(context).push(PageRouteBuilder(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (_, __, ___) => const CharacterSplash(),
        transitionsBuilder: (_, a, __, child) =>
            FadeTransition(opacity: a, child: child)));
  }

  @override
  State<CharacterSplash> createState() => _CharacterSplashState();
}

class _CharacterSplashState extends State<CharacterSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.duration);
  Timer? _t;
  Timer? _backstop;

  @override
  void initState() {
    super.initState();
    _c.forward();
    _t = Timer(widget.duration + const Duration(milliseconds: 500), _close);
    // Backstop: whatever happens, this route must not outlive its cinematic.
    // If the first close missed (a race left the route not-yet-active, or a
    // route above ate the pop), try again three seconds later. A splash that
    // cannot close is a black screen on top of the app.
    _backstop = Timer(widget.duration + const Duration(seconds: 3), _close);
  }

  /// Closes THIS splash route, wherever it sits in the stack. It used to pop
  /// whatever route was on top: when another route (the first-run interest
  /// picker) was above it, the timer popped that one instead and the splash,
  /// whose content has faded to nothing on a black Scaffold, stayed forever as
  /// a pure black screen.
  void _close() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    final nav = Navigator.of(context);
    if (route.isCurrent) {
      if (nav.canPop()) nav.pop();
    } else {
      nav.removeRoute(route);
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    _backstop?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ch = context.watch<CharacterService>().current;
    if (ch == null) return const SizedBox.shrink();
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return GestureDetector(
      onTap: _close,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth, h = box.maxHeight;
          final logoW = w * 0.20;
          final top = h * 0.04;
          final pad = w * kLogoSafePaddingFraction;
          return AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = reduce ? 1.0 : _c.value; // 0..1 over 2.6 s
              double seg(double a, double b, [Curve k = Curves.easeOut]) =>
                  k.transform(((t - a) / (b - a)).clamp(0.0, 1.0));
              final back = seg(0.0, 0.23);
              final enter = seg(0.23, 0.62, Curves.easeOutBack);
              final ring = seg(0.46, 0.7);
              final logo = seg(0.23, 0.45);
              final name = seg(0.54, 0.85);
              final out = 1 - seg(0.85, 1.0);
              final breathe = t < 0.62
                  ? 1.0
                  : 1.0 + 0.015 * (0.5 - 0.5 * math.cos((t - 0.62) * 2 * math.pi * 1.083));
              final charH = h * 0.5;
              return Opacity(
                opacity: reduce ? 1 : out.clamp(0.0, 1.0),
                child: Stack(fit: StackFit.expand, children: [
                  Opacity(
                    opacity: back,
                    child: Image.asset('assets/art/welcome_${ch.id}.webp',
                        key: const ValueKey('welcome-backdrop'),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            ColoredBox(color: Color.lerp(ch.accent, Colors.black, 0.8)!)),
                  ),
                  // Ground mist: slow horizontal drift.
                  Positioned(
                    left: -w * 0.3 + t * w * 0.2,
                    right: -w * 0.3 - t * w * 0.2,
                    bottom: h * 0.18,
                    height: h * 0.22,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white.withValues(alpha: 0),
                              Colors.white.withValues(alpha: 0.2 * back),
                              Colors.white.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Gold hairline ring behind the character.
                  Center(
                    child: Opacity(
                      opacity: ring * 0.8,
                      child: Container(
                        width: charH * 0.95,
                        height: charH * 0.95,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: const Color(0xFFE8C65A), width: 1.2),
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: const Alignment(0, 0.08),
                    child: Opacity(
                      opacity: seg(0.23, 0.4),
                      child: Transform.translate(
                        offset: Offset(0, (1 - enter) * h * 0.08),
                        child: Transform.scale(
                          scale: breathe,
                          child: AnimatedCharacter(
                              key: const ValueKey('welcome-character'),
                              character: ch,
                              pose: 'greeting',
                              height: charH),
                        ),
                      ),
                    ),
                  ),
                  // Fixed Hero logo: 20% of width, 4% from top, clear zone kept.
                  Positioned(
                    top: top,
                    left: 0,
                    right: 0,
                    child: Opacity(
                      opacity: logo,
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.all(pad),
                          child: Image.asset('assets/images/hero_logo.png',
                              key: const ValueKey('welcome-logo'),
                              width: logoW,
                              fit: BoxFit.contain),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: h * 0.09,
                    child: Opacity(
                      opacity: name,
                      child: Transform.translate(
                        offset: Offset(0, (1 - name) * 14),
                        child: Column(children: [
                          Text(ch.name,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  shadows: [
                                    Shadow(blurRadius: 8, color: Colors.black)
                                  ])),
                          const SizedBox(height: 4),
                          Text(ch.tagline,
                              style: TextStyle(
                                  color: ch.accent2,
                                  fontSize: 15,
                                  shadows: const [
                                    Shadow(blurRadius: 8, color: Colors.black)
                                  ])),
                        ]),
                      ),
                    ),
                  ),
                ]),
              );
            },
          );
        }),
      ),
    );
  }
}
