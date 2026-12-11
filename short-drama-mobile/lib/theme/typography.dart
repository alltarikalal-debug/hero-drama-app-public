import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Every font decision in the app lives here.
///
/// Two families, both SIL Open Font License, both bundled in `assets/fonts`
/// (google_fonts is configured with `allowRuntimeFetching = false`, so nothing
/// is ever downloaded at runtime):
///
///  * Cinzel 400/700 — the HERO DRAMA logo and large headings only.
///  * Inter 400/500/600/700 — everything else: buttons, labels, episode meta,
///    body text, numbers and dates.
///
/// Chinese is deliberately NOT set to Cinzel or Inter: neither has CJK glyphs,
/// so a Chinese title would render as empty boxes. Those characters fall back
/// to the system CJK font (Noto Sans CJK on Android, PingFang on iOS). The
/// fallback list is spelled out so a device with an unusual font setup still
/// lands on a real CJK face. Chinese series and character names are untouched
/// by the Latin fonts for exactly this reason.
class AppType {
  AppType._();

  /// Logo and large headings.
  static const String displayFamily = 'Cinzel';

  /// Buttons, labels, meta, body text, numbers, dates.
  static const String bodyFamily = 'Inter';

  /// CJK first (Chinese names and titles), then Arabic, then anything else the
  /// platform has.
  ///
  /// Every family named here is one the platform ships or one the app bundles:
  /// Noto Sans CJK on Android, PingFang or Heiti on iOS, NotoNaskhArabic from
  /// assets/fonts. The app bundles no CJK face, so Chinese comes from the
  /// platform - this list can only state the intent, it cannot supply a glyph.
  /// The two names dropped from it, 'Noto Sans SC' and 'NotoSansSC', match
  /// nothing on either platform: they read as though the app controlled CJK
  /// when it does not.
  static const List<String> fallback = <String>[
    'Noto Sans CJK SC',
    'Noto Sans CJK JP',
    'Source Han Sans SC',
    'PingFang SC',
    'Heiti SC',
    'NotoNaskhArabic',
  ];

  /// A large heading (Cinzel). Use for the logo wordmark, screen titles and
  /// section headlines; never for body copy, buttons, prices or dates.
  /// Only 400 and 700 exist for Cinzel in the bundle, so any other weight is
  /// snapped to the nearest one instead of asking google_fonts for a file that
  /// is not there (that would log a load error and fall back to a default face).
  static FontWeight _displayWeight(FontWeight w) =>
      w.index <= FontWeight.w500.index ? FontWeight.w400 : FontWeight.w700;

  static TextStyle display({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
    double? height,
    double? letterSpacing,
  }) =>
      GoogleFonts.cinzel(
        fontSize: fontSize,
        fontWeight: _displayWeight(fontWeight),
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      ).copyWith(fontFamilyFallback: fallback);

  /// Any other text (Inter): buttons, labels, episode meta, numbers, dates.
  static TextStyle body({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? height,
    double? letterSpacing,
    TextDecoration? decoration,
    Color? decorationColor,
    FontStyle? fontStyle,
    List<Shadow>? shadows,
    List<FontFeature>? fontFeatures,
  }) =>
      GoogleFonts.inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
        decoration: decoration,
        decorationColor: decorationColor,
        fontStyle: fontStyle,
        shadows: shadows,
        fontFeatures: fontFeatures,
      ).copyWith(fontFamilyFallback: fallback);

  /// A plain UI style that always names the app's own font chain.
  ///
  /// The chain has to sit on the style itself. A ButtonStyle text style, or
  /// any style that replaces the inherited one, drops fontFamily and
  /// fontFamilyFallback, and the label then renders in whatever the platform
  /// picks: on a Chinese screen that mixed a face the app chose with one the
  /// platform chose, at a weight nobody picked (the ad close chip against the
  /// CTA eight lines below it). Every user-facing Text on an ad or paywall
  /// surface goes through this, so a third surface cannot forget it.
  static TextStyle ui({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w500,
    Color? color,
    double? height,
  }) =>
      TextStyle(
        fontFamily: bodyFamily,
        fontFamilyFallback: fallback,
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
      );

  /// Monospace (subtitle timing, code-like values). Already bundled.
  static TextStyle mono({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
  }) =>
      GoogleFonts.jetBrainsMono(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
      ).copyWith(fontFamilyFallback: fallback);
}
