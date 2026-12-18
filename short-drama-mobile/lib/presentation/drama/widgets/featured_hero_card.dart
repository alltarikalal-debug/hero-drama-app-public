import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/drama/series_model.dart';
import '../../../services/media/weather_service.dart';
import '../../../widgets/tile_image.dart';
import 'poster_marks.dart';
import 'series_badge.dart';

/// Fraction of the card height from which the scrim is at least 0.6 black.
const double kHeroScrimSolidFrom = 0.3;

/// Lowest scrim opacity below [kHeroScrimSolidFrom].
const double kHeroScrimFloor = 0.6;

/// Full-bleed spotlight banner for the Discover featured pager.
class FeaturedHeroCard extends StatefulWidget {
  const FeaturedHeroCard({
    super.key,
    required this.series,
    this.onTap,
    this.height,
  });

  final SeriesModel series;
  final VoidCallback? onTap;
  final double? height;

  /// What this card's column needs at the current text scale: the badge, a
  /// two-line title, the tagline, the button and the paddings between them,
  /// all measured from the styles the column itself paints with. The card's
  /// height is set by the caller, so the caller takes max(26.h, this) and the
  /// bottom-anchored column can no longer be handed a height it does not fit
  /// in. At 200% on a 360 screen the column needs 34.1 dp more than 26.h.
  /// The hero title's line height. 1.1 is the shipped look and stays the
  /// shipped look at normal text. Above 1.5 a 45 dp glyph in a 1.1 box paints
  /// 2.2 dp of ink outside it at the top and the bottom, so the box is set
  /// where the ink fits.
  static double _titleLineHeight(TextScaler scaler) =>
      scaler.scale(1.0) > 1.5 ? 1.25 : 1.1;

  /// The hero title's line cap. Two lines is the shipped look and stays the
  /// shipped look at normal text. Above 1.5 the cap rises to four, because a
  /// title that wraps further - which is what a Chinese interface does to a
  /// Latin title through the fallback face - was cut by a cap it could not
  /// reach. Past four it keeps the ellipsis: a hero card that eats the screen
  /// is its own defect.
  static int _titleMaxLines(TextScaler scaler) =>
      scaler.scale(1.0) > 1.5 ? 4 : 2;

  /// The ceiling on the mark's size: `(h * 0.17).clamp(22, 34)`.
  static const double _markMaxSize = 34;

  /// Whether the mark rides the column instead of the card's corner.
  ///
  /// At normal text the card is taller than its column, so the corner has room
  /// over the title. Above 1.5 the column is the card - a title that takes
  /// three lines reaches the card's top edge - and a mark anchored at 1.h lands
  /// on the title's first glyph: 25.1 dp of overlap at 320 and 28.3 at 360 in
  /// the design lane's frames. Above 1.5 the mark stops sharing space and takes
  /// its own row above the title, so the two cannot meet at any width, and the
  /// mark keeps its size.
  static bool _logoInFlow(TextScaler scaler) => scaler.scale(1.0) > 1.5;

  static double requiredHeight(
    BuildContext context, {
    required SeriesModel series,
    required double width,
  }) {
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    final scaler = MediaQuery.textScalerOf(context);
    final textWidth = width - 8.w;
    final titleHeight = _titleLineHeight(scaler);
    final titleLines = _titleMaxLines(scaler);
    // The style the text actually paints with: a Text merges into the ambient
    // DefaultTextStyle, which carries the app's family. Measured with the bare
    // style these came back 11 dp short and the card still cut the title.
    final base = DefaultTextStyle.of(context).style;

    double lines(String text, TextStyle style, int maxLines) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: maxLines,
      )..layout(maxWidth: textWidth);
      final h = painter.height;
      painter.dispose();
      return h;
    }

    var total = 0.0;
    if (_logoInFlow(scaler)) {
      // The mark's own row above the title, at the size it paints: the card is
      // mounted without a height, so its mark is sized from 26.h - 25.1 dp at
      // 320, 28.3 at 360 - however tall the card itself grows.
      total += (26.h * 0.17).clamp(22.0, _markMaxSize) + 1.h;
    }
    if (primaryBadgeFor(series) != null) {
      // Its label paints at 8.sp with height: 1, so one line is that size,
      // and its own vertical padding is 0.35.h a side.
      total += scaler.scale(8.sp) + 0.7.h;
      total += 1.h;
    }
    // The lines the title actually takes at this width, up to the cap: the
    // painter's own height is that count, so the card is never handed a fixed
    // two lines' worth for a title that needs three.
    total += lines(
        series.title,
        TextStyle(
            fontSize: 17.sp, fontWeight: FontWeight.w800, height: titleHeight),
        titleLines);
    if (series.tagline != null) {
      total += 0.6.h;
      total += lines(series.tagline!, TextStyle(fontSize: 10.sp), 1);
    }
    total += 1.4.h;
    final buttonLabel =
        lines(l10n.featuredWatchNow, TextStyle(fontSize: 10.5.sp, fontWeight: FontWeight.w700), 1);
    // The button is its own 1.h padding a side around the taller of the icon
    // and the label.
    total += (buttonLabel > 20.0 ? buttonLabel : 20.0) + 2.h;
    total += 2.h;
    return total;
  }

  @override
  State<FeaturedHeroCard> createState() => _FeaturedHeroCardState();
}

class _FeaturedHeroCardState extends State<FeaturedHeroCard>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// One slow loop drives every layer: the figure's drift and breath, the
  /// light sweep and the motes. Fourteen seconds is long enough that nothing
  /// announces itself as a cycle.
  /// One loop of the card's life. Short enough that two of them are seen
  /// before the card rests, long enough that nothing reads as a pulse.
  static const Duration kCycle = Duration(seconds: 7);

  /// How many cycles the card runs when it arrives, then it settles. A card
  /// that breathes forever is a screensaver: it costs battery on a phone and
  /// it never lets the tree settle, which means nothing can be asserted
  /// against it. This is the one that comes alive when you arrive and rests.
  static const int kCycles = 2;

  late final AnimationController _c =
      AnimationController(vsync: this, duration: kCycle);

  /// The stop for the bounded run. Null when the card is resting.
  Timer? _runTimer;

  /// Backgrounded apps do not animate: the ticker is stopped with the rest.
  bool _resumed = true;

  /// True once the card has had its run and settled, so a rebuild does not
  /// start it again. Cleared when the card leaves the screen and comes back.
  bool _done = false;

  /// False while the card is scrolled out of the viewport: the controller is
  /// stopped, so the card costs nothing when it is not being looked at.
  bool _onScreen = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _runTimer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    if (!_resumed) _rest();
  }

  /// Stop now and leave the card at rest, ready to run again when it next
  /// becomes worth watching.
  void _rest() {
    _runTimer?.cancel();
    _runTimer = null;
    if (_c.isAnimating) _c.stop();
  }

  void _run() {
    _runTimer?.cancel();
    _done = false;
    _c.repeat();
    _runTimer = Timer(kCycle * kCycles, () {
      _runTimer = null;
      // Ease to the end of the cycle rather than freezing wherever the tick
      // happened to land: value 1 is the same pose as value 0, so the card
      // finishes on the framing it has at rest instead of stopping mid-breath.
      _c.animateTo(1.0,
          duration: const Duration(milliseconds: 600), curve: Curves.easeOut);
      _done = true;
    });
  }

  /// Where the card is between its rest pose and mid-cycle: 0 at rest, 1 at
  /// the far end of the breath. Both the dust and any other amplitude that
  /// should vanish at rest hang off this rather than off [_c].
  double get _motion => 0.5 - 0.5 * math.cos(_c.value * 2 * math.pi);

  /// Where the card sits relative to the screen, from its own painted box.
  void _checkOnScreen() {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final screen = MediaQuery.maybeOf(context)?.size.height ?? 800;
    final visible = top < screen && top + box.size.height > 0;
    if (visible != _onScreen) {
      // Coming back is an arrival: it gets to live again.
      if (visible) _done = false;
      setState(() => _onScreen = visible);
    }
  }

  @override
  Widget build(BuildContext context) {
    final series = widget.series;
    final badge = primaryBadgeFor(series);
    final h = widget.height ?? 26.h;
    // The mark is sized from the card, not fixed. At 320 the card is 141dp tall
    // and a 36dp mark left 2.9px of visible air over a two-line English title:
    // the 10.6px in the earlier note was the Text box, and 7.7px of that was
    // leading above the glyph. 0.17 of the height is 24dp at 320 and 31dp at
    // 412, which leaves 19px and 31px of air.
    final scaler = MediaQuery.textScalerOf(context);
    final markSize = (h * 0.17).clamp(22.0, FeaturedHeroCard._markMaxSize);
    // The app's own reduce-motion convention, plus calm weather, exactly as
    // LightLine and the world entry do it: motion stops, the still stands.
    final still = (MediaQuery.maybeOf(context)?.disableAnimations ?? false) ||
        WeatherService.instance.calm;
    if (still || !_onScreen || !_resumed) {
      _rest();
    } else if (!_done && _runTimer == null && !_c.isAnimating) {
      _run();
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (_) {
        _checkOnScreen();
        return false;
      },
      child: GestureDetector(
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: h,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // The art is the figure. It drifts a couple of dp against the
              // frame and breathes by a little over a percent, anchored at the
              // bottom so the feet stay put. Both are transforms on a cached
              // layer: no repaint of the image per frame.
              AnimatedBuilder(
                animation: _c,
                builder: (context, child) {
                  // The figure is the slowest layer and the smallest: 1.2dp
                  // over a whole cycle, so a face never reads as wobbling.
                  final t = _c.value * 2 * math.pi;
                  final dx = math.sin(t) * 1.2;
                  final dy = math.cos(t) * 0.7;
                  // A base 3% overscale covers the drift: at 304x148 the art
                  // keeps 4.5dp of margin at the sides and 2.2dp top and
                  // bottom, more than the 2.5dp the drift asks for, so no
                  // card background can show at an edge mid-cycle.
                  // At rest (t = 0) this is exactly 1.0, so the card settles
                  // to the framing it had before it ever moved; mid-cycle it
                  // grows to 1.04, which is the margin the drift needs.
                  final breath = 1.0 + 0.04 * (0.5 - 0.5 * math.cos(t));
                  return Transform.translate(
                    offset: Offset(dx, dy),
                    child: Transform.scale(
                      scale: breath,
                      alignment: Alignment.center,
                      child: child,
                    ),
                  );
                },
                // The boundary is the cost fix: without it every frame of the
                // drift re-rasterises the whole poster. With it the art is
                // drawn once into its own layer and the frame only changes the
                // matrix.
                child: RepaintBoundary(
                  child: TileImage(
                    imageUrl: series.bannerUrl,
                    style: TileImageStyle.cover,
                    borderRadius: 18,
                    fallbackIcon: Icons.movie_rounded,
                  ),
                ),
              ),
              // Motes behind the figure's light, then the sweep in front of
              // the art: two cheap painters, no saveLayer, no blur.
              IgnorePointer(
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (_, __) => CustomPaint(
                    painter: _HeroMotes(
                      t: (_c.value * 2) % 1.0,
                      // Dust is tied to the motion, not to the controller's
                      // value: the controller rests at 1.0, so a value-based
                      // fade is at full strength on a card that is standing
                      // still. This is 0 whenever the figure is at its rest
                      // pose, so the resting card is the card it was before it
                      // ever moved.
                      fade: math.min(1.0, _motion * 3),
                      back: true),
                  ),
                ),
              ),
              // Scrim for text legibility. It does not depend on the art: from
              // [kHeroScrimSolidFrom] down it is at least [kHeroScrimFloor]
              // black, and white text on art that is itself pure white still
              // clears 4.5:1 at that floor (0.6 black over white is #666,
              // 5.7:1). The old ramp reached 0.6 only near the bottom edge, so
              // a title sitting higher on the card had bright art behind it.
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x00000000),
                      Color(0x99000000),
                      Color(0xE0000000),
                    ],
                    stops: [0.0, kHeroScrimSolidFrom, 1.0],
                  ),
                ),
              ),
              // The light sweep: the same moving gradient LightLine uses,
              // at a card's width and a sixth of its strength.
              IgnorePointer(
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (_, __) => DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        // Two passes a cycle: the light behind the figure
                        // travels further than the figure does.
                        begin: Alignment(-1.8 + 3.6 * ((_c.value * 2) % 1.0), -1),
                        end: Alignment(-0.9 + 3.6 * ((_c.value * 2) % 1.0), 1),
                        colors: const [
                          Color(0x00FFFFFF),
                          Color(0x14FFFFFF),
                          Color(0x00FFFFFF),
                        ],
                        stops: const [0.0, 0.5, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
              IgnorePointer(
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (_, __) => CustomPaint(
                    painter: _HeroMotes(
                      t: (_c.value * 2) % 1.0,
                      // Dust is tied to the motion, not to the controller's
                      // value: the controller rests at 1.0, so a value-based
                      // fade is at full strength on a card that is standing
                      // still. This is 0 whenever the figure is at its rest
                      // pose, so the resting card is the card it was before it
                      // ever moved.
                      fade: math.min(1.0, _motion * 3),
                      back: false),
                  ),
                ),
              ),
              // The owner's rule: every place a poster appears carries the mark.
              // A direct child of the Stack, after the motes, so it sits on the
              // card and not inside the art's Transform - that layer drifts and
              // scales, and a logo riding it would swim and grow. It is the only
              // logo on the card: the catalogue art has none baked in.
              if (!FeaturedHeroCard._logoInFlow(scaler))
                Positioned(
                  left: 4.w,
                  // 1.h, not 2.h: at 320 a logo at 2.h cleared the title by 1px,
                  // which is not clear.
                  top: 1.h,
                  child: PosterLogo(size: markSize),
                ),
              Positioned(
                left: 4.w,
                right: 4.w,
                bottom: 2.h,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Above 1.5 the mark takes its own row here, above the
                    // title, instead of the card's corner. Same left edge as the
                    // corner placement, so at large text it reads where it was.
                    if (FeaturedHeroCard._logoInFlow(scaler)) ...[
                      PosterLogo(size: markSize),
                      SizedBox(height: 1.h),
                    ],
                    if (badge != null) ...[
                      SeriesBadge(kind: badge, compact: false),
                      SizedBox(height: 1.h),
                    ],
                    Text(
                      series.title,
                      maxLines: FeaturedHeroCard._titleMaxLines(
                          MediaQuery.textScalerOf(context)),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        height: FeaturedHeroCard._titleLineHeight(
                            MediaQuery.textScalerOf(context)),
                        shadows: const [
                          Shadow(color: Colors.black87, blurRadius: 6)
                        ],
                      ),
                    ),
                    if (series.tagline != null) ...[
                      SizedBox(height: 0.6.h),
                      Text(
                        series.tagline!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 10.sp,
                          shadows: const [
                            Shadow(color: Colors.black87, blurRadius: 6)
                          ],
                        ),
                      ),
                    ],
                    SizedBox(height: 1.4.h),
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 5.w, vertical: 1.h),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.play_arrow_rounded,
                                  color: Colors.black, size: 20),
                              SizedBox(width: 1.w),
                              Text(
                                (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).featuredWatchNow,
                                style: TextStyle(
                                  color: Colors.black,
                                  fontSize: 10.5.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (series.viewCount > 0) SizedBox(width: 3.w),
                        if (series.viewCount > 0)
                          Text(
                            (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).seriesViewsCount(series.viewCountLabel),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 9.5.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

/// A handful of motes drifting on the card's own clock: a few dots, painted in
/// one pass. [back] puts them behind the figure's light at a lower opacity, so
/// the dust reads as sitting in the depth of the frame rather than on it.
class _HeroMotes extends CustomPainter {
  _HeroMotes({required this.t, required this.fade, required this.back});

  final double t;

  /// 0 at rest, 1 once the card is properly moving: the dust belongs to the
  /// motion, so a resting card is the card it was before it ever moved and
  /// nothing needs re-pinning to account for it.
  final double fade;
  final bool back;

  @override
  void paint(Canvas canvas, Size size) {
    const count = 7;
    final paint = Paint()
      ..color = Colors.white
          .withValues(alpha: (back ? 0.05 : 0.09) * fade);
    for (var i = 0; i < count; i++) {
      final seed = i * 0.37;
      final phase = (t + seed) % 1.0;
      final x = size.width * (0.12 + 0.76 * ((seed * 7.3) % 1.0));
      final y = size.height * (1.05 - phase * 1.1);
      final r = (back ? 1.1 : 1.6) + (i % 3) * 0.5;
      canvas.drawCircle(Offset(x + math.sin((t + seed) * 6.28) * 6, y), r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HeroMotes old) =>
      old.t != t || old.back != back || old.fade != fade;
}
