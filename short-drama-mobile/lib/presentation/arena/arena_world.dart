import 'package:flutter/material.dart';

import '../../core/hero_config.dart';
import 'arena_fx.dart' show ArenaElement, arenaElementOf;

/// The Arena as a place rather than a form.
///
/// Everything here is art the app already ships (assets/arena/hall.webp,
/// vs_splash.webp and the five element sigils), so the slice adds no bytes it
/// was not already carrying. Each piece has its own kill switch under
/// `arena.visuals.*` so it can be turned off from the dashboard on a weak phone
/// without a rebuild.
class ArenaWorld {
  const ArenaWorld._();

  /// Rank hall backdrop, 720x1280, drawn behind a room.
  static const String hall = 'assets/arena/hall.webp';

  /// The colosseum approach, 1080x1920 (Muse): five element pillars over the
  /// stands and the empty arena beyond. The lobby's floor.
  static const String lobbyBackdrop = 'assets/arena/arena_lobby.png';

  /// The duel floor from low and close, 1080x1920 (Muse): cracked stone circle,
  /// elemental ring, crowd behind. The match's floor.
  static const String duelBackdrop = 'assets/arena/arena_duel.png';

  /// The victory scene, 1080x1920 (Muse): a raised stone dais under golden
  /// light, the crowd up on the tiers, a sunken pit of coloured light below.
  /// The dais is clear in the centre, so the result card sits on it.
  static const String resultBackdrop = 'assets/arena/arena_result.png';

  /// The arena from high up, 1080x600 (Muse): five fire bowls in a row across
  /// the middle, red, cyan, purple, white and green, crowd tiers and light
  /// shafts above. The hub's header band, drawn at the full screen width.
  static const String headerBand = 'assets/arena/arena_header.png';

  /// The VS plate used by the entrance beat.
  static const String vsSplash = 'assets/arena/vs_splash.webp';

  /// One lookup off the existing element table: no second element map.
  static String sigilOf(String? characterId) =>
      switch (arenaElementOf(characterId)) {
        ArenaElement.fire => 'assets/arena/sigil_fire.webp',
        ArenaElement.ice => 'assets/arena/sigil_ice.webp',
        ArenaElement.lightning => 'assets/arena/sigil_lightning.webp',
        ArenaElement.poison => 'assets/arena/sigil_poison.webp',
        ArenaElement.moon => 'assets/arena/sigil_moon.webp',
      };
}

/// The court behind a room: the hall art, held still and scrimmed so text over
/// it stays readable. It is a still image on purpose - the lobby already runs
/// one animating character clip and the Redmi 10C has no frame budget to spare.
class ArenaCourtBackdrop extends StatelessWidget {
  const ArenaCourtBackdrop({super.key, this.opacity = 0.55, this.scrim});

  /// How much of the art shows through the room's own colour.
  final double opacity;

  /// Colour laid over the art; defaults to the room's own near-black.
  final Color? scrim;

  @override
  Widget build(BuildContext context) {
    if (!HeroConfig.arenaBackdropEnabled) return const SizedBox.shrink();
    return IgnorePointer(
      child: Stack(fit: StackFit.expand, children: [
        Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: Image.asset(
            ArenaWorld.lobbyBackdrop,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                (scrim ?? const Color(0xFF0A0509)).withValues(alpha: 0.72),
                (scrim ?? const Color(0xFF0A0509)).withValues(alpha: 0.55),
                (scrim ?? const Color(0xFF0A0509)).withValues(alpha: 0.88),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

/// A fighter's element sigil. Gold line art on alpha, so it sits on any panel
/// and can be tinted per world.
class ArenaSigil extends StatelessWidget {
  const ArenaSigil({super.key, this.characterId, this.size = 44, this.tint});

  final String? characterId;
  final double size;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final img = Image.asset(
      ArenaWorld.sigilOf(characterId),
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => SizedBox(width: size, height: size),
    );
    return tint == null
        ? img
        : ColorFiltered(
            colorFilter: ColorFilter.mode(tint!, BlendMode.modulate), child: img);
  }
}
