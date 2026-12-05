import 'package:flutter/material.dart';

enum SceneTime { day, dawn, dusk, night }

/// Simple hour rule on the device clock: night 19:00 to 06:00, dawn 06:00 to
/// 08:00, dusk 17:00 to 19:00, otherwise day.
SceneTime sceneTimeFor(DateTime now) {
  final h = now.hour;
  if (h >= 19 || h < 6) return SceneTime.night;
  if (h < 8) return SceneTime.dawn;
  if (h >= 17) return SceneTime.dusk;
  return SceneTime.day;
}

/// Backdrop layer for the companion banner: the night scene after sunset,
/// a soft gradient tint at dawn and dusk, nothing by day.
class SceneBackdrop extends StatelessWidget {
  const SceneBackdrop({super.key, required this.charId, this.now});
  final String charId;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final t = sceneTimeFor(now ?? DateTime.now());
    switch (t) {
      case SceneTime.day:
        return const SizedBox.shrink();
      case SceneTime.night:
        return Stack(fit: StackFit.expand, children: [
          Image.asset('assets/art/night_$charId.webp',
              key: const ValueKey('scene-night'),
              fit: BoxFit.cover,
              alignment: const Alignment(0, 0.2),
              errorBuilder: (_, __, ___) => const SizedBox()),
          // Keep the banner text readable over the busy scene.
          Container(color: Colors.black.withValues(alpha: 0.45)),
        ]);
      case SceneTime.dawn:
      case SceneTime.dusk:
        final dawn = t == SceneTime.dawn;
        return DecoratedBox(
          key: ValueKey(dawn ? 'scene-dawn' : 'scene-dusk'),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: dawn
                  ? [const Color(0x66FFD9A0), const Color(0x33FF9E7A)]
                  : [const Color(0x66FF8A5C), const Color(0x558A3FA0)],
            ),
          ),
        );
    }
  }
}
