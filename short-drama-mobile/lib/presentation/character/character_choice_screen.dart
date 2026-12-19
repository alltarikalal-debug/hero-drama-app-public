import '../../l10n/app_localizations.dart';
import '../../core/hero_config.dart';
import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/material.dart';
import '../drama/taste_quiz.dart';
import 'widgets/character_peek.dart';
import 'package:provider/provider.dart';

import '../../services/character/character_service.dart';
import 'widgets/character_companion.dart';
import '../../widgets/world_entry.dart';
import 'widgets/pack_character.dart';
import '../../services/character/pack_characters.dart';
import '../../theme/app_theme.dart';

/// Launch choice: 5 companions + Classic. The real Hero Drama logo is fixed
/// and never restyled. Reachable again from Profile > Companion.
class CharacterChoiceScreen extends StatefulWidget {
  const CharacterChoiceScreen({super.key});

  @override
  State<CharacterChoiceScreen> createState() => _CharacterChoiceScreenState();
}

class _CharacterChoiceScreenState extends State<CharacterChoiceScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fx =
      AnimationController(vsync: this, duration: const Duration(seconds: 4))
        ..repeat();
  late final PageController _page;
  int _index = 0;
  int _previewIndex = -1; // card showing its live miniature
  Timer? _dwell;
  String? _entering;
  bool _enterShort = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _armDwell(_index);
    });
    final cur = context.read<CharacterService>().current;
    if (cur != null) {
      final i = CharacterService.all.indexWhere((c) => c.id == cur.id);
      if (i >= 0) _index = i;
    }
    _page = PageController(viewportFraction: 0.82, initialPage: _index);
  }

  @override
  void dispose() {
    _dwell?.cancel();
    _fx.dispose();
    _page.dispose();
    super.dispose();
  }

  /// Tap enters: cinematic first, then the choice is saved and /home opens.
  /// The screen's own localizations. One getter, because every string below is
  /// in this State - in build or in the two card builders it calls.
  AppLocalizations get _l10n => AppLocalizations.of(context) ??
      lookupAppLocalizations(const Locale('en'));

  Future<void> _pick(String id) async {
    if (_entering != null) return;
    final seen = await worldSeenBefore(id);
    if (!mounted) return;
    setState(() {
      _entering = id;
      _enterShort = seen;
    });
  }

  Future<void> _openQuiz() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const TasteQuizScreen()));
    if (!mounted) return;
    final id = context.read<CharacterService>().current?.id;
    final i = CharacterService.all.indexWhere((c) => c.id == id);
    if (i >= 0 && _page.hasClients) {
      _page.animateToPage(i,
          duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
    }
  }

  Future<void> _entered() async {
    final id = _entering;
    if (id == null) return;
    await context.read<CharacterService>().choose(id);
    if (mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);
    }
  }

  /// Resting on a centred card for a moment (or holding it) opens the peek.
  void _armDwell(int i) {
    _dwell?.cancel();
    setState(() => _previewIndex = -1);
    _dwell = Timer(const Duration(milliseconds: 900), () {
      if (mounted && _index == i) setState(() => _previewIndex = i);
    });
  }

  @override
  Widget build(BuildContext context) {
    final chars = CharacterService.all;
    final classicTop = HeroConfig.classicOnTop;
    final isClassicPage = !classicTop && _index >= chars.length;
    final ch = chars[isClassicPage ? 0 : _index];
    final accent = isClassicPage ? const Color(0xFF8E1B1B) : ch.accent;
    final entering = _entering;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Positioned.fill(
            child: AnimatedContainer(
          duration: const Duration(milliseconds: 450),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(accent, Colors.black, 0.35)!,
                Color.lerp(accent, Colors.black, 0.9)!,
              ],
            ),
          ),
          child: SafeArea(
            child: LayoutBuilder(builder: (context, vp) {
            final cardScale = MediaQuery.textScalerOf(context).scale(1.0);
            // The card needs a real height for its PageView, and it must not
            // be squeezed to a strip when the header is tall: below this floor
            // its own name, tagline and subtitle do not fit and the card's
            // Column overflows (74px at 320x640, 100% text, in the app theme).
            // The floor grows with the text, so the block that grows is the one
            // that gets the room.
            // 150 at 100% (the card's own block needs ~130), plus 80 a step
            // and another 30 for the extra lines large text wraps into: 330 at
            // 200% is where the name, tagline and subtitle all fit without the
            // card's Column overflowing (17px short at 310).
            final cardFloor =
                150 + 80 * cardScale.clamp(1.0, 2.0) + 30 * (cardScale - 1).clamp(0.0, 1.5);
            return Column(
              children: [
                // The header and the card scroll together; the continue
                // control stays pinned below, so it is reachable at every text
                // scale instead of being pushed off the bottom (235px overflow
                // at 320x568, 200% text).
                Expanded(child: CustomScrollView(slivers: [
                SliverToBoxAdapter(child: Column(children: [
                const SizedBox(height: 8),
                // 4dp of row inset puts the glyph at x16, where an app bar
                // puts it; at x0 the visible control sat 4dp off the edge.
                // No HERO logo here: it sat among the six avatars this screen
                // is about, competing with the thing the viewer came to choose.
                // The height stays so the title keeps its distance from the
                // back control.
                Row(children: const [
                  SizedBox(width: 4),
                  SmartBackButton(color: Colors.white),
                  Spacer(),
                  SizedBox(height: 64),
                ]),
                const SizedBox(height: 6),
                // Side padding: at 200% the title wrapped to the full 320
                // width and ran edge to edge with no margin at all.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(_l10n.choiceTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 2),
                // Side padding + centred wrap: unpadded, this line runs
                // edge to edge at 390 dp and its final period is clipped
                // (V2 audit D9).
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                      _l10n.choiceSubtitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 12.5)),
                ),
                TextButton(
                  key: const Key('choice_quiz'),
                  onPressed: _openQuiz,
                  child: Text(
                      _l10n.choiceQuiz,
                      style: TextStyle(color: AppTheme.brandGold)),
                ),
                if (classicTop) _classicBanner(),
                ])),
                // The card fills whatever the header leaves and keeps a floor
                // when the header leaves nothing.
                SliverLayoutBuilder(builder: (context, sc) {
                  final remaining =
                      sc.viewportMainAxisExtent - sc.precedingScrollExtent;
                  return SliverToBoxAdapter(
                    child: SizedBox(
                    height: math.max(cardFloor, remaining),
                    child: PageView.builder(
                    controller: _page,
                    itemCount: chars.length + (classicTop ? 0 : 1),
                    onPageChanged: (i) {
                      setState(() => _index = i);
                      _armDwell(i);
                    },
                    itemBuilder: (_, i) {
                      if (i >= chars.length) return _classicCard(i);
                      final c = chars[i];
                      final peek = _previewIndex == i;
                      final still =
                          MediaQuery.maybeOf(context)?.disableAnimations ??
                              false;
                      return TweenAnimationBuilder<double>(
                          key: ValueKey('turn-$i'),
                          tween: Tween<double>(end: peek ? 1.0 : 0.0),
                          duration: Duration(milliseconds: peek ? 1100 : 250),
                          curve: Curves.easeInOutCubic,
                          builder: (_, v, child) => Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.identity()
                                  ..setEntry(3, 2, 0.0012)
                                  ..scale(1.0 - 0.10 * v)
                                  ..rotateY(still ? 0 : v * 2 * math.pi),
                                child: still
                                    ? child
                                    : Stack(children: [
                                        // Depth shadow under the card.
                                        Positioned.fill(
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 14),
                                            child: DecoratedBox(
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(26),
                                                boxShadow: [
                                                  BoxShadow(
                                                      color: c.accent
                                                          .withValues(
                                                              alpha: 0.35),
                                                      blurRadius: 28,
                                                      offset:
                                                          const Offset(0, 14)),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                        child!,
                                        // Gold shimmer running around the border.
                                        Positioned.fill(
                                          child: IgnorePointer(
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 14),
                                              child: AnimatedBuilder(
                                                animation: Listenable.merge(
                                                    [_fx, _page]),
                                                builder: (_, __) {
                                                  return ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            26),
                                                    child: Stack(
                                                        fit: StackFit.expand,
                                                        children: [
                                                          // Per-world colour grade and vignette.
                                                          DecoratedBox(
                                                            decoration:
                                                                BoxDecoration(
                                                              gradient:
                                                                  RadialGradient(
                                                                radius: 1.05,
                                                                colors: [
                                                                  Colors
                                                                      .transparent,
                                                                  c.accent.withValues(
                                                                      alpha:
                                                                          0.22),
                                                                  Colors.black
                                                                      .withValues(
                                                                          alpha:
                                                                              0.35),
                                                                ],
                                                                stops: const [
                                                                  0.55,
                                                                  0.85,
                                                                  1.0
                                                                ],
                                                              ),
                                                            ),
                                                          ),
                                                          CustomPaint(
                                                              painter: _CloudRim(
                                                                  c.accent2)),
                                                          CustomPaint(
                                                              painter:
                                                                  _ShimmerBorder(
                                                                      _fx.value,
                                                                      i ==
                                                                          _index)),
                                                        ]),
                                                  );
                                                },
                                              ),
                                            ),
                                          ),
                                        ),
                                      ]),
                              ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 14),
                            child: GestureDetector(
                              onLongPress: () =>
                                  setState(() => _previewIndex = i),
                              onTap: () => i == _index
                                  ? _pick(c.id)
                                  : _page.animateToPage(i,
                                      duration:
                                          const Duration(milliseconds: 300),
                                      curve: Curves.easeOut),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(26),
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      c.accent.withValues(alpha: 0.55),
                                      c.accent.withValues(alpha: 0.22),
                                      Colors.black.withValues(alpha: 0.72),
                                    ],
                                    stops: const [0.0, 0.55, 1.0],
                                  ),
                                  border: Border.all(
                                      color: c.accent2.withValues(alpha: 0.6),
                                      width: i == _index ? 2 : 1),
                                ),
                                child: Stack(
                                  children: [
                                    // The figure fills the whole card; the
                                    // text sits over its lower edge on a dark
                                    // fade instead of taking rows away from it.
                                    Positioned.fill(
                                      bottom: 60,
                                      child: Padding(
                                        padding: const EdgeInsets.only(top: 12),
                                        child: peek
                                            ? LayoutBuilder(
                                                builder: (_, mc) => WorldMini(
                                                    character: c,
                                                    // The card prints the name
                                                    // below the art, so the
                                                    // mini must not paint a
                                                    // second one over it.
                                                    showName: false,
                                                    // The figure is drawn at 0.85 of this.
                                                    height: mc.maxHeight *
                                                        1.1 /
                                                        0.85))
                                            : LayoutBuilder(
                                                builder: (_, cs) => Stack(
                                                  fit: StackFit.expand,
                                                  children: [
                                                    // The card's poster area
                                                    // used to be a bare red
                                                    // field under a small,
                                                    // high figure. A stage
                                                    // glow behind the figure
                                                    // fills it, and the figure
                                                    // is centred in the area
                                                    // rather than pinned high.
                                                    DecoratedBox(
                                                      decoration: BoxDecoration(
                                                        gradient:
                                                            RadialGradient(
                                                          center:
                                                              const Alignment(
                                                                  0, -0.1),
                                                          radius: 0.85,
                                                          colors: [
                                                            c.accent.withValues(
                                                                alpha: 0.55),
                                                            c.accent.withValues(
                                                                alpha: 0.18),
                                                            Colors.transparent,
                                                          ],
                                                          stops: const [
                                                            0.0,
                                                            0.55,
                                                            1.0
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                    Center(
                                                      child: AnimatedBuilder(
                                                        animation: _fx,
                                                        builder: (_, child) =>
                                                            Transform.scale(
                                                          scale: 1.1 +
                                                              0.012 *
                                                                  math.sin(_fx
                                                                          .value *
                                                                      2 *
                                                                      math.pi),
                                                          alignment: Alignment
                                                              .bottomCenter,
                                                          child: child,
                                                        ),
                                                        child: PackCharacters
                                                                    .byIdOrNull(c
                                                                        .id) !=
                                                                null
                                                            ? PackCharacterView(
                                                                key:
                                                                    ValueKey(
                                                                        'choose-${c.id}'),
                                                                characterId:
                                                                    c.id,
                                                                moment: PackMoment
                                                                    .greeting,
                                                                priority:
                                                                    i == _index,
                                                                stillFit: BoxFit
                                                                    .cover,
                                                                height: cs
                                                                    .maxHeight)
                                                            : AnimatedCharacter(
                                                                character: c,
                                                                pose:
                                                                    'greeting',
                                                                height: cs
                                                                    .maxHeight),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                      ),
                                    ),
                                    Align(
                                      alignment: Alignment.bottomCenter,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              const BorderRadius.vertical(
                                                  bottom: Radius.circular(24)),
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.transparent,
                                              Colors.black
                                                  .withValues(alpha: 0.78),
                                            ],
                                          ),
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const SizedBox(height: 18),
                                            Text(kCnName[c.id] ?? c.name,
                                                style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 22,
                                                    fontWeight:
                                                        FontWeight.w800)),
                                            const SizedBox(height: 2),
                                            Text(c.tagline,
                                                style: TextStyle(
                                                    color: c.accent2,
                                                    fontSize: 15,
                                                    fontWeight:
                                                        FontWeight.w600)),
                                            Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                      16, 4, 16, 14),
                                              child: Text(c.subtitle,
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                      color: Colors.white
                                                          .withValues(
                                                              alpha: 0.75),
                                                      fontSize: 12.5)),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ));
                    },
                  )));
                }),
                ])),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  // A fixed 50 was fine at 100% and cut the label at 200%:
                  // the continue control has to grow with its own text.
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 50),
                    child: SizedBox(
                    width: double.infinity,
                    child: AnimatedBuilder(
                      animation: _fx,
                      builder: (_, child) => DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: AppTheme.brandGold, width: 1.4),
                          gradient: (MediaQuery.maybeOf(context)
                                      ?.disableAnimations ??
                                  false)
                              ? null
                              : LinearGradient(
                                  begin:
                                      Alignment(-1.6 + 3.2 * _fx.value, -0.3),
                                  end: Alignment(-1.0 + 3.2 * _fx.value, 0.3),
                                  colors: const [
                                    Color(0x00FFFFFF),
                                    Color(0x33FFF1C9),
                                    Color(0x00FFFFFF),
                                  ],
                                ),
                        ),
                        child: child,
                      ),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: () => _pick(
                            isClassicPage ? CharacterService.classicId : ch.id),
                        child: Text(
                            isClassicPage
                                ? _l10n.choiceEnterClassic
                                : _l10n.choiceWalkWith(
                                    // The name goes with the language of the
                                    // sentence around it: the Chinese line
                                    // reads a Chinese name where there is one.
                                    Localizations.localeOf(context)
                                                .languageCode ==
                                            'zh'
                                        ? (kCnName[ch.id] ?? ch.name)
                                        : ch.name),
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                      ),
                    ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (!classicTop)
                  TextButton(
                    onPressed: () => _pick(CharacterService.classicId),
                    child: Text(_l10n.choiceClassicNoCompanion,
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 14)),
                  ),
                const SizedBox(height: 6),
              ],
            );
            }),
          ),
        )),
        if (entering != null)
          Positioned.fill(
            child: WorldEntry(
              character: entering == CharacterService.classicId
                  ? null
                  : chars.firstWhere((c) => c.id == entering),
              short: _enterShort,
              onDone: _entered,
            ),
          ),
      ]),
    );
  }

  /// Classic, the main choice: one large card on its own above the companions.
  Widget _classicBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        GestureDetector(
          key: const Key('choice_classic_top'),
          onTap: () => _pick(CharacterService.classicId),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: Colors.black.withValues(alpha: 0.5),
              border: Border.all(color: Colors.white24, width: 1),
            ),
            child: Row(children: [
              const Icon(Icons.movie_filter_rounded,
                  color: AppTheme.brandGold, size: 40),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_l10n.choiceClassicBanner,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(
                          _l10n.choiceClassicJustWatch,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12.5)),
                    ]),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: Colors.white, size: 28),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Text(_l10n.choiceOrCompanion,
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7), fontSize: 12.5)),
      ]),
    );
  }

  Widget _classicCard(int i) {
    final peek = _previewIndex == i;
    return AnimatedScale(
      scale: peek ? 0.94 : 1.0,
      duration: const Duration(milliseconds: 300),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        child: GestureDetector(
          onLongPress: () => setState(() => _previewIndex = i),
          onTap: () => i == _index
              ? _pick(CharacterService.classicId)
              : _page.animateToPage(i,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              color: Colors.black.withValues(alpha: 0.45),
              border: Border.all(
                  color: const Color(0xFFE8B04A).withValues(alpha: 0.6),
                  width: i == _index ? 2 : 1),
            ),
            child: Column(children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12, left: 10, right: 10),
                  child: peek
                      // Same treatment as the companion card: the mini paints
                      // 经典 in the middle and the card prints 经典模式 below,
                      // so the mini's own bottom label would be the second
                      // 经典 in one card.
                      ? const WorldMini(character: null, showName: false)
                      : Center(
                          child: Text(_l10n.worldClassic,
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 64,
                                  fontWeight: FontWeight.w800))),
                ),
              ),
              Text(_l10n.choiceClassicMode,
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800)),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: Text(
                    _l10n.choiceClassicNote,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 12.5)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A soft gold highlight that travels around the card border.
class _ShimmerBorder extends CustomPainter {
  _ShimmerBorder(this.t, this.active);
  final double t;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    if (!active) return;
    final r =
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(26));
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..shader = SweepGradient(
        transform: GradientRotation(t * 2 * math.pi),
        colors: const [
          Color(0x00FFD36B),
          AppTheme.goldHighlight,
          Color(0x00FFD36B),
          Color(0x00FFD36B),
        ],
        stops: const [0.0, 0.08, 0.2, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(r, p);
  }

  @override
  bool shouldRepaint(covariant _ShimmerBorder o) =>
      o.t != t || o.active != active;
}

/// Traditional cloud-scroll rim: a row of small scallops along the top and
/// bottom inside the card edge.
class _CloudRim extends CustomPainter {
  _CloudRim(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = color.withValues(alpha: 0.38);
    const r = 9.0;
    final n = ((s.width - 52) / (r * 2)).floor();
    final x0 = (s.width - n * r * 2) / 2;
    for (var i = 0; i < n; i++) {
      final x = x0 + i * r * 2;
      canvas.drawArc(
          Rect.fromLTWH(x, 6, r * 2, r * 2), math.pi, math.pi, false, p);
      canvas.drawArc(Rect.fromLTWH(x, s.height - 6 - r * 2, r * 2, r * 2), 0,
          math.pi, false, p);
    }
  }

  @override
  bool shouldRepaint(covariant _CloudRim o) => o.color != color;
}
