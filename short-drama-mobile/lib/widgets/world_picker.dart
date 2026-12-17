import '../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/zt.dart';
import '../core/hero_config.dart';
import '../services/media/audio_service.dart';
import '../services/character/character_service.dart';
import '../presentation/character/widgets/character_companion.dart';
import 'glow_border.dart';

/// Compact world choice for the login screen: animated preview of the
/// selected companion plus 5 character chips and Classic. Choosing applies
/// the world's palette immediately. Renders nothing when no
/// [CharacterService] is provided (widget tests).
class WorldPicker extends StatefulWidget {
  const WorldPicker({super.key});

  @override
  State<WorldPicker> createState() => _WorldPickerState();
}

class _WorldPickerState extends State<WorldPicker> {
  final _stripController = ScrollController();
  bool _stripMore = true;

  @override
  void initState() {
    super.initState();
    _stripController.addListener(_syncStrip);
  }

  void _syncStrip() {
    if (!_stripController.hasClients) return;
    final p = _stripController.position;
    final more = p.pixels < p.maxScrollExtent - 1;
    if (more != _stripMore && mounted) setState(() => _stripMore = more);
  }

  @override
  void dispose() {
    _stripController.removeListener(_syncStrip);
    _stripController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    CharacterService svc;
    try {
      svc = Provider.of<CharacterService>(context);
    } catch (_) {
      return const SizedBox.shrink();
    }
    final cur = svc.current;
    final classic = svc.isClassic;
    final classicTop = HeroConfig.classicOnTop;
    // Short screens (320x640 class): the same choices, laid out to cost about
    // half the height, so the sign-in form under it stays reachable without a
    // long scroll.
    final compact = MediaQuery.sizeOf(context).height < 720;
    // The compact strip's height is not a fixed 92: it is 68 px of furniture
    // (16 vertical padding, 2 border, 46 icon box, 4 gap) plus one 24 px label
    // line box. 92 is what that comes to at 1.0 text, and 92 was hard-coded,
    // so at 200% the label line doubled inside a slot that had never asked the
    // scaler and the card overflowed by 10.0 px at every width under 720.
    // Scaling only the label part keeps 1.0 pixel-identical and lets 2.0 grow.
    final stripH = 68 + MediaQuery.textScalerOf(context).scale(24);
    return Column(
      children: [
        // The greeting preview only exists when a companion is chosen. In
        // Classic it used to hold a 190px empty block with a stray
        // "Classic mode" label, which pushed the Classic card down and left a
        // big hole on small screens.
        if (cur != null)
          SizedBox(
            height: compact ? 120 : 190,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: AnimatedCharacter(
                  key: ValueKey(cur.id),
                  character: cur,
                  pose: 'greeting',
                  height: compact ? 120 : 190),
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
        if (classicTop) ...[
          // Classic is the primary choice: one large card on its own, above
          // the character worlds (dashboard: hero.worlds.classicOnTop).
          _classicCard(context, svc, classic, true, compact: compact),
          const SizedBox(height: 14),
          Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).worldPickerOrPick,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 12, letterSpacing: 0.4)),
          const SizedBox(height: 8),
        ],
        if (compact)
          LayoutBuilder(builder: (context, strip) {
            const cardW = 74.0, gapW = 8.0;
            final contentW = CharacterService.all.length * cardW +
                (CharacterService.all.length - 1) * gapW;
            final overflows = contentW > strip.maxWidth;
            return Stack(
              alignment: Alignment.centerRight,
              children: [
                SizedBox(
                  height: stripH,
                  child: ListView.separated(
                    controller: _stripController,
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.zero,
                    itemCount: CharacterService.all.length,
                    separatorBuilder: (_, __) => const SizedBox(width: gapW),
                    itemBuilder: (context, i) {
                      final c = CharacterService.all[i];
                      return SizedBox(
                        width: cardW,
                        child: _card(
                            key: ValueKey('world-card-${c.id}'),
                            glowId: c.id,
                            selected: svc.choice == c.id,
                            color: c.accent,
                            label: c.name.split(' ').first,
                            sub: c.tagline,
                            showSub: false,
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
                      );
                    },
                  ),
                ),
                // 142: at 320 wide the strip scrolls 130 px, so the row says
                // it continues with an edge fade and a chevron. Both go away
                // once the strip reaches its end: there is nothing past it.
                if (overflows && _stripMore)
                  IgnorePointer(
                    child: Container(
                      key: const Key('world_picker_more'),
                      width: 44,
                      height: stripH,
                      alignment: Alignment.centerRight,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Colors.black.withValues(alpha: 0.0),
                            Colors.black.withValues(alpha: 0.75),
                          ],
                        ),
                      ),
                      child: const Icon(Icons.chevron_right,
                          color: Colors.white70, size: 20),
                    ),
                  ),
              ],
            );
          })
        else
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
              if (!classicTop) SizedBox(width: w, child: _classicCard(context, svc, classic, false)),
            ],
          );
        }),
      ],
    );
  }

  Widget _classicCard(BuildContext context, CharacterService svc, bool selected, bool big,
      {bool compact = false}) {
    const color = Color(0xFFB0B7C3);
    void tap() {
      AudioService.instance?.sfx('tap');
      svc.choose(CharacterService.classicId);
    }
    if (!big) {
      return _card(
          key: const ValueKey('world-card-classic'),
          glowId: 'classic',
          selected: selected,
          color: color,
          label: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).worldClassic,
          sub: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).worldJustWatch,
          onTap: tap,
          child: const Icon(Icons.movie_filter_rounded, color: Colors.white, size: 28));
    }
    return GestureDetector(
      key: const ValueKey('world-card-classic'),
      onTap: tap,
      child: GlowBorder(
        glow: WorldGlow.of('classic'),
        strong: selected,
        phase: 0.3,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: double.infinity,
          padding: EdgeInsets.symmetric(vertical: compact ? 10 : 16, horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: color.withValues(alpha: selected ? 0.42 : 0.2),
            border: Border.all(color: selected ? Colors.white : color.withValues(alpha: 0.6), width: selected ? 2.4 : 1.2),
          ),
          child: Row(children: [
            Icon(Icons.movie_filter_rounded, color: Colors.white, size: compact ? 30 : 40),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(zt('经典', 'Classic'), style: TextStyle(color: Colors.white, fontSize: compact ? 16 : 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(compact ? (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).worldJustWatchShort : (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).worldPureWatching,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12)),
              ]),
            ),
            if (selected) const Icon(Icons.check_circle_rounded, color: Colors.white, size: 24),
          ]),
        ),
      ),
    );
  }

  Widget _card({
    Key? key,
    required bool selected,
    required Color color,
    required String label,
    required String sub,
    bool showSub = true,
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
          if (showSub)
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
