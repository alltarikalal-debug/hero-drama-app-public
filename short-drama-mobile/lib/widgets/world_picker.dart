import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/character_service.dart';
import 'character_companion.dart';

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
        SizedBox(
          height: 74,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            children: [
              for (final c in CharacterService.all)
                _chip(
                    selected: svc.choice == c.id,
                    color: c.accent,
                    label: c.name.split(' ').first,
                    onTap: () => svc.choose(c.id),
                    child: ClipOval(
                      child: Image.asset(c.asset('greeting'),
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, -0.85),
                          width: 52,
                          height: 52,
                          cacheWidth: 120),
                    )),
              _chip(
                  selected: classic,
                  color: Colors.grey,
                  label: 'Classic',
                  onTap: () => svc.choose(CharacterService.classicId),
                  child: const Icon(Icons.movie_filter_rounded,
                      color: Colors.white70, size: 26)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _chip({
    required bool selected,
    required Color color,
    required String label,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 64,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          children: [
            Container(
              width: 54,
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.25),
                border: Border.all(
                    color: selected ? Colors.white : color.withValues(alpha: 0.6),
                    width: selected ? 2.5 : 1),
              ),
              child: child,
            ),
            const SizedBox(height: 3),
            Text(label,
                maxLines: 1,
                style: TextStyle(
                    color: Colors.white.withValues(alpha: selected ? 1 : 0.65),
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}
