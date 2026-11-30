import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/audio_service.dart';
import '../services/character_service.dart';
import 'character_companion.dart';
import 'glow_border.dart';

/// Compact world choice for the login screen: animated preview of the
/// selected companion plus 5 character chips and Classic. Choosing applies
/// the world's palette immediately. Renders nothing when no
/// [CharacterService] is provided (widget tests).
class WorldPicker extends StatelessWidget {
  const WorldPicker({super.key});

  @override
  Widget build(BuildContext context) {
    CharacterService svc;
    try {
      svc = Provider.of<CharacterService>(context);
    } catch (_) {
      return const SizedBox.shrink();
    }
    final cur = svc.current;
    final classic = svc.choice == CharacterService.classicId;
    return Column(
      children: [
        SizedBox(
          height: 190,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: cur == null
                ? Center(
                    key: const ValueKey('none'),
                    child: Text(
                      classic ? 'Classic mode' : 'Choose your world',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 16,
                          fontWeight: FontWeight.w600)),
                  )
                : AnimatedCharacter(
                    key: ValueKey(cur.id),
                    character: cur,
                    pose: 'greeting',
                    height: 190),
          ),
        ),
        if (cur != null) ...[
          Text(cur.name,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800)),
          Text(cur.tagline, style: TextStyle(color: cur.accent2, fontSize: 13)),
        ],
        const SizedBox(height: 12),
        // Six equal cards in a 3 x 2 grid: five worlds and Classic. Always
        // fully visible, one tap to choose.
        LayoutBuilder(builder: (context, box) {
          const gap = 8.0;
          final w = ((box.maxWidth - gap * 2) / 3).floorToDouble();
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            alignment: WrapAlignment.center,
            children: [
              for (final c in CharacterService.all)
                SizedBox(
                  width: w,
                  child: _card(
                      key: ValueKey('world-card-${c.id}'),
                      glowId: c.id,
                      selected: svc.choice == c.id,
                      color: c.accent,
                      label: c.name.split(' ').first,
                      sub: c.tagline,
                      onTap: () {
                        AudioService.instance?.sfx('equip');
                        svc.choose(c.id);
                      },
                      child: ClipOval(
                        child: Image.asset(c.asset('greeting'),
                            fit: BoxFit.cover,
                            alignment: const Alignment(0, -0.85),
                            width: 46,
                            height: 46,
                            cacheWidth: 120),
                      )),
                ),
              SizedBox(
                width: w,
                child: _card(
                    key: const ValueKey('world-card-classic'),
                    glowId: 'classic',
                    selected: classic,
                    color: const Color(0xFFB0B7C3),
                    label: 'Classic',
                    sub: 'Just watch',
                    onTap: () {
                      AudioService.instance?.sfx('tap');
                      svc.choose(CharacterService.classicId);
                    },
                    child: const Icon(Icons.movie_filter_rounded,
                        color: Colors.white, size: 28)),
              ),
            ],
          );
        }),
      ],
    );
  }

  Widget _card({
    Key? key,
    required bool selected,
    required Color color,
    required String label,
    required String sub,
    required VoidCallback onTap,
    required Widget child,
    required String glowId,
  }) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: GlowBorder(
        glow: WorldGlow.of(glowId),
        strong: selected,
        phase: (glowId.hashCode % 100) / 100.0,
        child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: color.withValues(alpha: selected ? 0.38 : 0.16),
          border: Border.all(
              color: selected ? Colors.white : color.withValues(alpha: 0.5),
              width: selected ? 2.2 : 1),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
              width: 46,
              height: 46,
              child: Center(child: child)),
          const SizedBox(height: 4),
          Text(label,
              maxLines: 1,
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600)),
          Text(sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6), fontSize: 9)),
        ]),
      ),
      ),
    );
  }
}
