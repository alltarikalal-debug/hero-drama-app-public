import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/audio_service.dart';
import '../../services/character_service.dart';
import '../../widgets/character_companion.dart';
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
  static Future<void> maybeShow(BuildContext context) async {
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

  @override
  void initState() {
    super.initState();
    _c.forward();
    _t = Timer(widget.duration + const Duration(milliseconds: 500), _close);
  }

  void _close() {
    if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ch = context.watch<CharacterService>().current;
    if (ch == null) return const SizedBox.shrink();
    final enter = CurvedAnimation(
        parent: _c, curve: const Interval(0.0, 0.55, curve: Curves.easeOutBack));
    final text = CurvedAnimation(
        parent: _c, curve: const Interval(0.45, 0.85, curve: Curves.easeOut));
    return GestureDetector(
      onTap: _close,
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(ch.accent, Colors.black, 0.3)!,
                Color.lerp(ch.accent, Colors.black, 0.9)!,
              ],
            ),
          ),
          child: SafeArea(
            child: Column(children: [
              const HeroLogoSafeZone(height: 56),
              Expanded(
                child: Center(
                  child: SlideTransition(
                    position: Tween<Offset>(
                            begin: const Offset(0, 0.35), end: Offset.zero)
                        .animate(enter),
                    child: FadeTransition(
                      opacity: CurvedAnimation(
                          parent: _c, curve: const Interval(0, 0.35)),
                      child: AnimatedCharacter(
                          character: ch, pose: 'greeting', height: 340),
                    ),
                  ),
                ),
              ),
              FadeTransition(
                opacity: text,
                child: Column(children: [
                  Text(ch.name,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(ch.tagline,
                      style: TextStyle(color: ch.accent2, fontSize: 14)),
                ]),
              ),
              const SizedBox(height: 36),
            ]),
          ),
        ),
      ),
    );
  }
}
