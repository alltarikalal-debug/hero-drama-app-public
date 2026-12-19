import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Every font decision in the app lives here.
///
/// Two families, both SIL Open Font License, both bundled in `assets/fonts`
/// (google_fonts is configured with `allowRuntimeFetching = false`, so nothing
/// is ever downloaded at runtime):
///
///  * Instrument Serif 400 — headings and the wordmark. This is the site's
///    own display face (www.herodramaapp.com), so app and site share a voice.
///    (Cinzel, the old display face, stays bundled but unused.)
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

  /// Logo and large headings — the site's editorial serif.
  static const String displayFamily = 'InstrumentSerif';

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
    // Last resort for body text: the bundled serif subset. A device with no
    // CJK face at all still draws Chinese characters instead of boxes; a
    // device with its own sans CJK keeps using that, because it is earlier in
    // the list. Costs nothing - the font is already in the bundle.
    'NotoSerifSC',
    'NotoNaskhArabic',
  ];

  /// Serif-first CJK chain for display text.
  ///
  /// Instrument Serif carries no CJK glyphs, so a Chinese title falls to
  /// whatever this list names. The site does the same thing in its own CSS:
  /// `--serif` lists 'Songti SC', 'Noto Serif SC', 'Source Han Serif SC' and
  /// bundles no CJK file, so its Chinese pages take the device's serif. These
  /// names come from that stack, in the same order, with the sans chain above
  /// kept as the last resort so a device with no CJK serif still gets real
  /// glyphs instead of boxes.
  static const List<String> displayFallback = <String>[
    // Bundled subset first: 3,770 characters, regular and semibold. This is
    // the face that makes a Chinese title sit in the same voice as the Latin
    // serif on every device, including the ones that ship no serif CJK.
    'NotoSerifSC',
    // Then the site's own device chain, for any glyph outside the subset.
    'Songti SC',
    'Noto Serif CJK SC',
    'Noto Serif SC',
    'Source Han Serif SC',
    'Songti TC',
    'Noto Serif CJK JP',
    'Noto Serif KR',
    'Noto Sans CJK SC',
    'Noto Sans CJK JP',
    'Source Han Sans SC',
    'PingFang SC',
    'Heiti SC',
    'NotoNaskhArabic',
  ];

  /// A large heading (Cinzel). Use for the logo wordmark, screen titles and
  /// section headlines; never for body copy, buttons, prices or dates.
  static TextStyle display({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? height,
    double? letterSpacing,
  }) =>
      // GoogleFonts, like the body face: it registers the bundled file at
      // runtime (allowRuntimeFetching is off), so the family resolves the
      // same way in the app and in the render harness.
      GoogleFonts.instrumentSerif(
        // Instrument Serif ships one weight. Anything heavier would be
        // synthesised as a smear, so every weight snaps to the real face and
        // emphasis comes from size and colour instead (the site's rule).
        fontWeight: FontWeight.w400,
        fontSize: fontSize,
        color: color,
        height: height ?? 1.05,
        letterSpacing: letterSpacing ?? -0.012 * (fontSize ?? 16),
      ).copyWith(fontFamilyFallback: displayFallback);

  /// Small caps-style label used above sections and inside chips: uppercase,
  /// wide tracking, ash. The site's eyebrow pattern.
  static TextStyle eyebrow({
    double fontSize = 10,
    Color color = const Color(0xFFAAA39A),
    FontWeight fontWeight = FontWeight.w600,
    double letterSpacing = 1.6,
  }) =>
      GoogleFonts.inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        letterSpacing: letterSpacing,
        height: 1.2,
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
