import '../../l10n/app_localizations.dart';

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/media/audio_service.dart';
import '../../services/character/character_expression.dart';
import 'widgets/pack_character.dart';
import '../../services/character/character_service.dart';
import '../../services/character/pack_characters.dart';
import '../../widgets/bond_constellation.dart';
import '../../services/level_service.dart';
import '../../services/stamps.dart';
import '../../widgets/share_card.dart';
import 'recap_gallery_screen.dart';
import 'widgets/character_peek.dart';
import '../../widgets/hero_logo_safe_zone.dart';

/// Progress: level ring, XP, and honest "how it is earned" rows. Level comes
/// from watching, store support and accessories, never from fake events.
/// Works in Classic too (no companion art there).
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});
  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  final _svc = LevelService();
  LevelBreakdown? _b;
  int _streak = 0;
  List<Stamp> _stamps = const [];
  int _eps = 0, _series = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _svc.loadConfig();
    await _svc.recordVisit();
    final b = await _svc.current();
    final streak = await _svc.streak();
    final c = await _svc.counters();
    // Read after the awaits, not in initState: a State may not depend on an
    // inherited widget before initState returns, and this screen can be gone by
    // the time the last counter arrives.
    final lang = mounted ? Localizations.localeOf(context).languageCode : null;
    final stamps = await loadStamps(_svc, streak, b, c.series, c.episodes,
        c.visits, localeName: lang);
    final p = await SharedPreferences.getInstance();
    final seen = p.getInt('lvl_seen') ?? b.level;
    await p.setInt('lvl_seen', b.level);
    // Bond milestone: a new star on the constellation. The companion is
    // touched by it, once, and only when this is not also a level-up.
    final stars = starsFor(stamps);
    final seenStars = p.getInt('bond_stars_seen') ?? stars;
    await p.setInt('bond_stars_seen', stars);
    if (stars > seenStars && b.level <= seen) {
      CharacterExpression.instance.trigger(CharacterMood.touched);
    }
    if (!mounted) return;
    setState(() {
      _b = b;
      _streak = streak;
      _stamps = stamps;
      _eps = c.episodes;
      _series = c.series;
    });
    if (b.level > seen) {
      AudioService.instance?.sfx('levelup');
      CharacterExpression.instance.trigger(CharacterMood.surprised);
      if (mounted) {
        showDialog(
            context: context,
            builder: (_) => LevelUpDialog(level: b.level));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final cs = context.watch<CharacterService>();
    final ch = cs.current;
    final accent = ch?.accent ?? const Color(0xFF7C8CF8);
    final b = _b;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(accent, Colors.black, 0.35)!,
              Color.lerp(accent, Colors.black, 0.92)!,
            ],
          ),
        ),
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.only(bottom: 28), children: [
            Row(children: [
              const HeroLogoSafeZone(height: 44),
              const Spacer(),
              const SmartBackButton(color: Colors.white),
            ]),
            if (b == null)
              const Padding(
                  padding: EdgeInsets.all(60),
                  child: Center(child: CircularProgressIndicator()))
            else ...[
              const SizedBox(height: 4),
              Center(child: _Ring(b: b, accent: accent, ch: ch)),
              const SizedBox(height: 14),
              Center(
                child: Text(
                    b.xpForNext == 0
                        ? l10n.progressMaxLevel
                        : l10n.progressXpToLevel(b.xpIntoLevel, b.xpForNext, b.level + 1),
                    style: const TextStyle(color: Colors.white70, fontSize: 13)),
              ),
              const SizedBox(height: 18),
              _row(Icons.local_fire_department_rounded, l10n.progressStreak,
                  _streak == 1 ? l10n.progressOneDay : l10n.progressDays(_streak),
                  l10n.progressStreakHow),
              if (ch != null && !cs.isClassic)
                _row(Icons.favorite_rounded, l10n.progressBondWith(ch.name.split(' ').first),
                    cs.openDays == 1 ? l10n.progressOneDay : l10n.progressDays(cs.openDays),
                    l10n.progressBondHow),
              _row(Icons.play_circle_rounded, l10n.progressWatching, l10n.progressXpAmount(b.watching),
                  l10n.progressWatchingHow),
              _row(Icons.checkroom_rounded, l10n.progressAccessories, l10n.progressXpAmount(b.accessories),
                  l10n.progressAccessoriesHow),
              _row(Icons.workspace_premium_rounded, l10n.support, l10n.progressXpAmount(b.purchases),
                  l10n.progressSupportHow),
              const SizedBox(height: 6),
              if (ch != null && !cs.isClassic)
                BondConstellationCard(
                    charId: ch.id,
                    charName: ch.name,
                    stars: starsFor(_stamps),
                    total: _stamps.length,
                    title: sealTitle(starsFor(_stamps),
                        localeName:
                            Localizations.localeOf(context).languageCode)),
              _stampGrid(),
              TextButton(
                key: const Key('recap_open'),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RecapGalleryScreen())),
                child: Text(l10n.progressRecapOpen),
              ),
              TextButton(
                key: const Key('year_card'),
                onPressed: () => showShareCardDialog(context,
                    title: l10n.progressYearTitle,
                    line: l10n.progressYearLine(
                        _eps, _series, _streak, starsFor(_stamps))),
                child: Text(l10n.progressYearButton),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(l10n.progressTotalXp(b.total),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: accent.withValues(alpha: 0.95),
                        fontWeight: FontWeight.w700)),
              ),
            ],
          ]),
        ),
      ),
    );
  }

  /// The localizations for this State, for the parts that are not build: the
  /// stamp grid is its own method, and a local declared in build is not in
  /// scope there.
  AppLocalizations get _l10n => AppLocalizations.of(context) ??
      lookupAppLocalizations(const Locale('en'));

  Widget _stampGrid() => Container(
        margin: const EdgeInsets.fromLTRB(18, 4, 18, 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.star_rounded, color: Colors.amberAccent),
            const SizedBox(width: 6),
            Text(
                _l10n.progressStarsLine(
                    starsFor(_stamps),
                    _stamps.length,
                    sealTitle(starsFor(_stamps),
                        localeName:
                            Localizations.localeOf(context).languageCode)),
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var si = 0; si < _stamps.length; si++)
              Builder(builder: (context) {
                final st = _stamps[si];
                return Tooltip(
                message: st.how,
                child: GestureDetector(
                  onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('${st.title}: ${st.how}'))),
                  child: Container(
                    key: ValueKey('stamp-${st.id}'),
                    width: 92,
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: st.earned
                          ? const Color(0xFFB3261E).withValues(alpha: 0.85)
                          : Colors.white10,
                      border: Border.all(
                          color: st.earned ? Colors.amberAccent : Colors.white24),
                    ),
                    child: Column(children: [
                      st.earned
                          ? Image.asset('assets/art/star_${si % 12}.webp',
                              height: 26,
                              errorBuilder: (_, __, ___) => const Icon(
                                  Icons.verified_rounded,
                                  color: Colors.amberAccent))
                          : const Icon(Icons.lock_outline_rounded,
                              color: Colors.white38),
                      const SizedBox(height: 4),
                      Text(st.title,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: TextStyle(
                              color: st.earned ? Colors.white : Colors.white54,
                              fontSize: 10.5)),
                    ]),
                  ),
                ),
              );
              }),
          ]),
        ]),
      );

  Widget _row(IconData i, String t, String v, String how) => Container(
        margin: const EdgeInsets.fromLTRB(18, 0, 18, 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white12)),
        child: Row(children: [
          Icon(i, color: Colors.amberAccent, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Text(t,
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700))),
                Text(v,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 3),
              Text(how,
                  style: const TextStyle(color: Colors.white60, fontSize: 11.5)),
            ]),
          ),
        ]),
      );
}

class _Ring extends StatelessWidget {
  const _Ring({required this.b, required this.accent, this.ch});
  final LevelBreakdown b;
  final Color accent;
  final HeroCharacter? ch;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    final frac = b.xpForNext == 0 ? 1.0 : (b.xpIntoLevel / b.xpForNext).clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: frac),
      duration: const Duration(milliseconds: 1400),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox(
        width: 230,
        height: 230,
        child: Stack(alignment: Alignment.center, children: [
          CustomPaint(size: const Size(230, 230), painter: _RingPainter(v, accent)),
          if (ch != null)
            ClipOval(
              child: SizedBox(
                width: 170,
                height: 170,
                // 170 dp is 340 px on the owner's phone. The pack portrait is
                // 240 wide and would upscale, so this surface draws the pack
                // clip itself (360 px of height to give) and stays sharp.
                child: PackCharacters.enabled
                    ? PackCharacterView(
                        moment: PackCharacters.momentForPose('greeting'),
                        height: 170,
                        showCaption: false,
                      )
                    : Image.asset(ch!.avatarAsset,
                        fit: BoxFit.cover,
                        errorBuilder: (c, e, s) => const SizedBox()),
              ),
            ),
          Positioned(
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: accent)),
              child: Text(l10n.progressLevel(b.level),
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5)),
            ),
          ),
        ]),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.c);
  final double v;
  final Color c;
  @override
  void paint(Canvas canvas, Size s) {
    final r = Rect.fromLTWH(10, 10, s.width - 20, s.height - 20);
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..color = Colors.white12;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
              startAngle: -math.pi / 2,
              endAngle: 3 * math.pi / 2,
              colors: [c, Colors.amberAccent, c])
          .createShader(r);
    canvas.drawArc(r, 0, 2 * math.pi, false, bg);
    canvas.drawArc(r, -math.pi / 2, 2 * math.pi * v, false, fg);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v || o.c != c;
}

/// Animated level-up: badge springs in, rays spin, number counts up.
class LevelUpDialog extends StatefulWidget {
  const LevelUpDialog({super.key, required this.level});
  final int level;
  @override
  State<LevelUpDialog> createState() => _LevelUpDialogState();
}

class _LevelUpDialogState extends State<LevelUpDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800))
    ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Colors.transparent,
        child: GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final pop = Curves.elasticOut.transform((_c.value * 1.6).clamp(0, 1));
              final n = (widget.level * Curves.easeOut.transform(_c.value)).ceil();
              return Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                  width: 220,
                  height: 220,
                  child: Stack(alignment: Alignment.center, children: [
                    Transform.rotate(
                      angle: _c.value * math.pi,
                      child: CustomPaint(
                          size: const Size(220, 220), painter: _RaysPainter(_c.value)),
                    ),
                    Transform.scale(
                      scale: pop,
                      child: Container(
                        width: 120,
                        height: 120,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                                colors: [Color(0xFFFFE08A), Color(0xFFE59A1F)])),
                        child: Text('$n',
                            style: const TextStyle(
                                fontSize: 48,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF3A2400))),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 8),
                Opacity(
                  opacity: Curves.easeIn.transform(((_c.value - 0.4) * 2).clamp(0, 1)),
                  child: Text((AppLocalizations.of(context) ??
                          lookupAppLocalizations(const Locale('en')))
                      .progressLevelUp,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 3)),
                ),
              ]);
            },
          ),
        ),
      );
}

class _RaysPainter extends CustomPainter {
  _RaysPainter(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final p = Paint()..color = const Color(0xFFFFD66B).withValues(alpha: 0.55 * t.clamp(0, 1));
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + math.cos(a - 0.08) * 105, c.dy + math.sin(a - 0.08) * 105)
        ..lineTo(c.dx + math.cos(a + 0.08) * 105, c.dy + math.sin(a + 0.08) * 105)
        ..close();
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(_RaysPainter o) => o.t != t;
}
