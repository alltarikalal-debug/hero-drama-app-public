import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sizer/sizer.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import 'min_tap_target.dart';
import 'package:drama_now/theme/typography.dart';

/// Smoked frosted glass — blur + translucent tint + inner light (no shadows/borders).
class HeaderGlassChip extends StatelessWidget {
  const HeaderGlassChip({
    super.key,
    required this.isDark,
    required this.height,
    required this.borderRadius,
    required this.child,
    this.width,
    this.padding,
    this.onTap,
    this.onLongPress,
    this.onLongPressStart,
  });

  final bool isDark;
  final double height;
  final double? width;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final void Function(LongPressStartDetails)? onLongPressStart;

  @override
  Widget build(BuildContext context) {
    final stack = Stack(
      fit: StackFit.expand,
      children: [
        HeaderGlassSurface(
          isDark: isDark,
          borderRadius: borderRadius,
        ),
        Padding(
          padding: padding ?? EdgeInsets.zero,
          child: Center(child: child),
        ),
      ],
    );
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      onLongPressStart: onLongPressStart,
      behavior: HitTestBehavior.opaque,
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: SizedBox(
            height: height,
            width: width,
            // With no explicit width the chip sizes to its own content. A
            // StackFit.expand Stack inside an unbounded parent asks for an
            // infinite width and throws during performLayout: the day-streak
            // chip sits directly in the header Row, so a viewer with a streak
            // hit exactly that. IntrinsicWidth gives the Stack a finite width
            // from its content first, and the glass surface then fills it.
            child: width == null ? IntrinsicWidth(child: stack) : stack,
          ),
        ),
      ),
    );
  }
}

/// Identical glass fill used by header settings + credits chips.
class HeaderGlassSurface extends StatelessWidget {
  const HeaderGlassSurface({
    super.key,
    required this.isDark,
    required this.borderRadius,
  });

  final bool isDark;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final baseColor = isDark
        ? AppTheme.accentBlue.withValues(alpha: 0.11)
        : Colors.white.withValues(alpha: 0.34);
    final edgeSheen = isDark ? 0.16 : 0.28;
    final topSheen = isDark ? 0.14 : 0.24;
    final depthTint = isDark
        ? AppTheme.accentBlue.withValues(alpha: 0.05)
        : AppTheme.accentBlue.withValues(alpha: 0.04);

    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            color: baseColor,
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: topSheen),
                Colors.transparent,
              ],
              stops: const [0.0, 0.55],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Colors.white.withValues(alpha: edgeSheen),
                Colors.transparent,
              ],
              stops: const [0.0, 0.52],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: LinearGradient(
              begin: Alignment.centerRight,
              end: Alignment.centerLeft,
              colors: [
                Colors.white.withValues(alpha: edgeSheen),
                Colors.transparent,
              ],
              stops: const [0.0, 0.52],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                depthTint,
                Colors.transparent,
              ],
              stops: const [0.0, 0.48],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: RadialGradient(
              center: const Alignment(-0.65, -0.75),
              radius: 1.05,
              colors: [
                Colors.white.withValues(alpha: isDark ? 0.10 : 0.18),
                Colors.transparent,
              ],
              stops: const [0.0, 0.72],
            ),
          ),
        ),
      ],
    );
  }
}

/// Circular glass icon button — matches [AppHeader] settings chip.
class HeaderGlassIconButton extends StatelessWidget {
  const HeaderGlassIconButton({
    super.key,
    required this.isDark,
    required this.icon,
    required this.onTap,
    this.badgeHeight,
    this.semanticLabel,
    this.semanticValue,
  });

  final bool isDark;
  final IconData icon;
  final VoidCallback onTap;
  final double? badgeHeight;

  /// What a screen reader announces for this button. Without it the header's
  /// bell and gear were tappable, unlabelled controls on every tab.
  ///
  /// It is optional because the component answers for itself: [defaultLabel]
  /// names the icons that carry one obvious meaning, so a new call site is
  /// never a silent button. A screen whose icon means something specific
  /// ("Mark all read", "Unlock controls") still passes its own label, which
  /// wins.
  final String? semanticLabel;

  /// Extra state announced after the label, e.g. the unread count on the bell.
  final String? semanticValue;

  static double defaultSize(BuildContext context) => 14.sp + 3.w;

  /// The smallest tap area this button ever offers, in dp.
  ///
  /// The glass stays [defaultSize] wide; the box around it is this big, so the
  /// touch target meets the 48 dp minimum at 320 dp and at every text scale.
  /// D47: the chips measured 24.5 x 24.5 at 320 and 27.6 x 27.6 at 360.
  static const double minTapTarget = kMinInteractiveDimension;

  /// A label for an icon whose meaning is not screen-specific, so a call site
  /// that passes nothing still announces something true.
  static String defaultLabel(BuildContext context, IconData icon) {
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    if (icon == Icons.close || icon == Icons.close_rounded) {
      return l10n.a11yClose;
    }
    if (icon == Icons.arrow_back ||
        icon == Icons.arrow_back_rounded ||
        icon == Icons.arrow_back_ios_new_rounded ||
        icon == Icons.arrow_back_ios) {
      return l10n.backLabel;
    }
    if (icon == Icons.settings || icon == Icons.settings_rounded) {
      return l10n.settings;
    }
    if (icon == Icons.notifications || icon == Icons.notifications_outlined) {
      return l10n.notifications;
    }
    return l10n.a11yIconButton;
  }

  @override
  Widget build(BuildContext context) {
    final size = badgeHeight ?? defaultSize(context);
    final iconColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;

    return Semantics(
      container: true,
      button: true,
      label: semanticLabel ?? defaultLabel(context, icon),
      value: semanticValue,
      // The handler sits outside [MinTapTarget] on purpose: a hit test never
      // leaves the box that owns it, so the tap area is only 48 dp if the
      // gesture wrapper is 48 dp. The glass inside stays at [size].
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: MinTapTarget(
          minSize: minTapTarget,
          child: HeaderGlassChip(
            isDark: isDark,
            height: size,
            width: size,
            borderRadius: BorderRadius.circular(size / 2),
            child: Icon(icon, color: iconColor, size: 14.sp),
          ),
        ),
      ),
    );
  }
}

/// Glass PRO pill — shares the frosted [HeaderGlassChip] surface with the
/// header notify/settings buttons, keeping the gold "PRO" identity via gradient
/// text so all header chips match.
class HeaderGlassProChip extends StatelessWidget {
  const HeaderGlassProChip({
    super.key,
    required this.isDark,
    required this.onTap,
    this.height,
  });

  final bool isDark;
  final VoidCallback onTap;
  final double? height;

  static const _goldGradient = AppTheme.proBadgeGradient;

  @override
  Widget build(BuildContext context) {
    final badgeHeight = height ?? HeaderGlassIconButton.defaultSize(context);
    final borderRadius = BorderRadius.circular(badgeHeight / 2);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: SizedBox(
            height: badgeHeight,
            // No StackFit.expand: the Row sizes the chip to its content so the
            // pill hugs "PRO" instead of demanding an infinite width.
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: HeaderGlassSurface(
                    isDark: isDark,
                    borderRadius: borderRadius,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 2.6.w),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ShaderMask(
                        shaderCallback: (bounds) =>
                            _goldGradient.createShader(bounds),
                        child: Icon(
                          Icons.workspace_premium_rounded,
                          size: 11.sp,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(width: 1.2.w),
                      ShaderMask(
                        shaderCallback: (bounds) =>
                            _goldGradient.createShader(bounds),
                        child: Text(
                          'PRO',
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 8.5.sp,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
                            height: 1,
                          ).copyWith(fontFamilyFallback: AppType.fallback),
                        ),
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

/// Hexagonal music-note glyph used in header + create CTA credit badges.
class HeaderMusicNoteGlyph extends StatelessWidget {
  const HeaderMusicNoteGlyph({
    super.key,
    required this.isDark,
    required this.size,
  });

  final bool isDark;
  final double size;

  @override
  Widget build(BuildContext context) {
    final frameWidth = math.max(1.6, size * 0.11);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ClipPath(
            clipper: HeaderHexagonClipper(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    const Color(0xFFB8DCE8).withValues(alpha: 0.95),
                    AppTheme.accentBlueLight.withValues(alpha: 0.85),
                    AppTheme.accentBlue.withValues(alpha: 0.90),
                    AppTheme.accentSecondary.withValues(alpha: 0.80),
                  ],
                  stops: const [0.0, 0.35, 0.68, 1.0],
                ),
              ),
              child: SizedBox(width: size, height: size),
            ),
          ),
          ClipPath(
            clipper: HeaderHexagonClipper(inset: frameWidth),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppTheme.accentBlueLight.withValues(alpha: 0.55),
                    AppTheme.accentBlue.withValues(alpha: 0.88),
                    AppTheme.accentBlueDark.withValues(alpha: 0.95),
                  ],
                ),
              ),
              child: SizedBox(width: size, height: size),
            ),
          ),
          Icon(
            Icons.music_note_rounded,
            color: Colors.white.withValues(alpha: 0.96),
            size: size * 0.46,
          ),
        ],
      ),
    );
  }
}

class HeaderHexagonClipper extends CustomClipper<Path> {
  HeaderHexagonClipper({this.inset = 0});

  final double inset;

  @override
  Path getClip(Size size) {
    return headerHexagonPath(size, inset: inset);
  }

  @override
  bool shouldReclip(covariant HeaderHexagonClipper oldClipper) =>
      oldClipper.inset != inset;
}

Path headerHexagonPath(Size size, {double inset = 0}) {
  final path = Path();
  final cx = size.width / 2;
  final cy = size.height / 2;
  final radius = math.min(size.width, size.height) / 2 - inset;

  for (var i = 0; i < 6; i++) {
    final angle = (math.pi / 3) * i - math.pi / 2;
    final x = cx + radius * math.cos(angle);
    final y = cy + radius * math.sin(angle);
    if (i == 0) {
      path.moveTo(x, y);
    } else {
      path.lineTo(x, y);
    }
  }
  path.close();
  return path;
}

