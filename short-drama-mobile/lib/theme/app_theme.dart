import 'dart:ui';
import 'package:flutter/material.dart';

import 'world_theme.dart';
import 'package:google_fonts/google_fonts.dart';

import 'typography.dart';

/// All theme colors, presets, and ThemeData for the app.
/// Change [kColorPreset] (1–7) to switch the active palette. Hot restart required.
class AppTheme {
  AppTheme._();

  /// ── ACTIVE COLOR PRESET (1–7). Hot restart required after a change. ──
  /// 1 = Ember Aurora    2 = Emerald Pulse   3 = Sunset Vinyl
  /// 4 = Midnight Gold   5 = Neon Coral      6 = Drama Crimson
  /// 7 = Bronze Luxury
  /// Mutable (was `const`) so remote config can pick the preset at startup:
  /// ThemeProvider assigns `AppConfigService.defaultThemePreset` here before
  /// the first theme is built. The default stays 6 (Drama Crimson).
  static int kColorPreset = 6;

  /// Companion-world palette (character mode). When set it replaces the
  /// preset palette; null restores the normal preset (Classic).
  static _PresetColors? _characterPalette;

  static void setCharacterPalette(Color? accent, Color? accent2) {
    _characterPalette = (accent == null || accent2 == null)
        ? null
        : _PresetColors.fromAccent(accent, accent2);
  }

  /// Dashboard "accent color override" (Visual & Theme). When set it replaces
  /// the accent tokens everywhere and leaves backgrounds, surfaces and text to
  /// the active preset. Null clears it.
  static Color? _accentOverride;

  static void setAccentOverride(Color? accent) => _accentOverride = accent;

  static Color? get accentOverride => _accentOverride;

  /// '#RRGGBB' or '#AARRGGBB', leading '#' optional. Anything else is null.
  static Color? parseHexColor(String? value) {
    final raw = (value ?? '').trim().replaceFirst('#', '');
    if (raw.length != 6 && raw.length != 8) return null;
    final v = int.tryParse(raw, radix: 16);
    if (v == null) return null;
    return Color(raw.length == 6 ? 0xFF000000 | v : v);
  }

  static _PresetColors get _c => _characterPalette ?? _presetColors;

  static _PresetColors get _presetColors => switch (kColorPreset) {
        1 => _PresetColors.emberAurora,
        2 => _PresetColors.emeraldPulse,
        3 => _PresetColors.sunsetVinyl,
        4 => _PresetColors.midnightGold,
        5 => _PresetColors.neonCoral,
        6 => _PresetColors.dramaCrimson,
        7 => _PresetColors.bronzeLuxury,
        _ => _PresetColors.emberAurora,
      };

  /// Bundled fonts in [assets/fonts] — disable CDN fetches so typography works offline.
  static final bool _googleFontsConfigured = () {
    GoogleFonts.config.allowRuntimeFetching = false;
    return true;
  }();

  // ── Accent palette (preset-driven; legacy names kept for call sites) ──
  // In Worlds mode the accent is the chosen character's own colour, so every
  // screen that already uses the accent token follows the character. Classic
  // sets nothing and keeps the fixed preset.
  static Color get _accent =>
      _accentOverride ?? WorldTheme.accent ?? _c.accentStart;
  static bool get _accentIsOverridden =>
      _accentOverride != null || WorldTheme.accent != null;
  static Color get accentBlue => _accent;
  static Color get accentBlueDark => _accentIsOverridden
      ? Color.lerp(_accent, Colors.black, 0.3)!
      : _c.accentDark;
  static Color get accentBlueLight => _accentIsOverridden
      ? Color.lerp(_accent, Colors.white, 0.35)!
      : _c.accentEnd;
  static Color get accentBlueMuted =>
      _accentIsOverridden ? _accent.withValues(alpha: 0.55) : _c.accentMuted;
  static Color get createBlueStart => accentBlue;
  static Color get createBlueEnd => accentBlueLight;

  // ── Backgrounds & surfaces ──
  static Color get backgroundDarkBlue => _c.backgroundDark;
  static Color get backgroundDarkBlueSecondary => _c.backgroundDarkSecondary;
  static Color get backgroundDarkSecondary => _c.backgroundDarkSecondary;
  static Color get surfaceDarkBlue => _c.surfaceDark;
  static Color get cardDarkBlue => _c.cardDark;

  static Color get backgroundDark => _c.backgroundDark;
  static Color get surfaceDark => _c.surfaceDark;
  static Color get textPrimaryDark => _c.textPrimaryDark;
  static Color get textSecondaryDark => _c.textSecondaryDark;
  static Color get dividerDark => _c.dividerDark;

  static Color get backgroundLight => _c.backgroundLight;
  static Color get surfaceLight => _c.surfaceLight;
  static Color get cardLight => _c.cardLight;
  static Color get textPrimaryLight => _c.textPrimaryLight;
  static Color get textSecondaryLight => _c.textSecondaryLight;
  static Color get dividerLight => _c.dividerLight;

  /// Live, record and danger. Stays fixed in every world: red means the same
  /// thing whoever the companion is.
  static Color get primaryRed => _c.accentStart;
  static Color get primaryRedDark => _c.accentDark;
  static Color get primaryRedLight => _c.accentEnd;
  /// The decorative pink. It follows the character in Worlds mode, the way
  /// every other decorative colour does; Classic keeps the preset pink.
  static Color get accentPink =>
      WorldTheme.accent == null
          ? _c.accentSecondary
          : Color.lerp(_accent, Colors.white, 0.30)!;
  static Color get accentSecondary => _c.accentSecondary;
  static Color get paywallShell => _c.paywallShell;

  // ── Gradients ──
  static LinearGradient get createTitleGradient => _c.ctaGradient;
  static LinearGradient get proGradient => _c.ctaGradient;

  /// Gold "PRO" identity gradient — the single source of truth for the PRO
  /// badges and the active tab underline, so they always match.
  // CHIC PASS — "premium" is brass, not highlighter yellow.
  static const LinearGradient proBadgeGradient = LinearGradient(
    colors: [Color(0xFFE3C78F), Color(0xFFB08E55)],
  );

  static LinearGradient get socialProofGradient => LinearGradient(
        colors: [_c.socialProofStart, _c.socialProofEnd],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      );

  static Color pageBackground(bool isDark) =>
      isDark ? backgroundDark : backgroundLight;

  /// Bottom fade over paywall hero image only.
  static LinearGradient paywallHeroFadeGradient() {
    final shell = _c.paywallShell;
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Colors.transparent,
        Colors.transparent,
        shell.withValues(alpha: 0.06),
        shell.withValues(alpha: 0.45),
        shell,
      ],
      stops: const [0.0, 0.68, 0.84, 0.94, 1.0],
    );
  }

  @Deprecated(
      'Use pageBackground(isDark) — solid preset background, no gradient overlay')
  static RadialGradient get darkBlueBackgroundGradient => RadialGradient(
        center: const Alignment(0.0, -0.8),
        radius: 1.5,
        colors: [
          _c.accentDark.withValues(alpha: 0.12),
          _c.backgroundDark,
          _c.backgroundDarkSecondary,
        ],
        stops: const [0.0, 0.5, 1.0],
      );

  static ImageFilter get backgroundBlurFilter =>
      ImageFilter.blur(sigmaX: 20.0, sigmaY: 20.0);

  static List<BoxShadow> blueGlow({double opacity = 0.18}) =>
      accentGlow(opacity: opacity);

  static List<BoxShadow> accentGlow({double opacity = 0.18}) => [
        BoxShadow(
          color: _c.accentStart.withValues(alpha: opacity),
          blurRadius: 22,
          spreadRadius: 1,
          offset: const Offset(0, 10),
        ),
      ];
  // Create Mode button style
  static ButtonStyle createOutlinedButtonStyle(BuildContext context) {
    return OutlinedButton.styleFrom(
      foregroundColor: onPrimary,
      side: BorderSide(color: accentBlue.withValues(alpha: 0.85), width: 1.8),
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ).copyWith(
      backgroundColor: WidgetStateProperty.all(
        accentBlue.withValues(alpha: 0.08),
      ),
      shadowColor: WidgetStateProperty.all(
        accentBlue.withValues(alpha: 0.25),
      ),
    );
  }

  // Semantic colors (mode-independent)
  static const Color success = Color(0xFF4CAF50);
  static const Color warning = Color(0xFFFF9800);
  static const Color error = Color(0xFFF44336);

  // ── Brand palette tokens (U4) ──
  // The recurring palette the presentation layer used to re-invent per
  // screen (501 Color(0x…) literals / 221 distinct hexes before this
  // pass). Screens reference these tokens; raw Color(0x…) literals belong
  // only in this file and in per-feature art code (game painters, pack
  // FX) where a colour is artwork, not brand.
  // Gold family (coins, rewards, VIP, premium highlights)
  // CHIC PASS — the metal in the interface is the site's brass (--brass), not
  // the old saturated gold/amber, which read as a different brand.
  static const Color brandGold = Color(0xFFD2B176);
  static const Color goldBright = Color(0xFFE3C78F);
  static const Color goldSoft = Color(0xFFD8BA85);
  static const Color goldPale = Color(0xFFE6D3AE);
  static const Color goldHighlight = Color(0xFFF3E7CE);
  static const Color goldPure = Color(0xFFD2B176);
  static const Color amberStrong = Color(0xFFC79A55);
  static const Color amber = Color(0xFFD2B176);
  static const Color orangeDeep = Color(0xFFC0703A);

  static const Color crimson = Color(0xFFC1121F);
  static const Color rose = Color(0xFFFF4D6D);
  static const Color red = Color(0xFFE53935);
  static const Color redBright = Color(0xFFFF5252);
  static const Color dangerDeep = Color(0xFFB3261E);
  // Neutrals and paper
  static const Color ink = Color(0xFF1A1A1A);
  static const Color inkSoft = Color(0xFF333333);
  static const Color inkMute = Color(0xFF3A3A3A);
  static const Color black = Color(0xFF0A0A0A);
  static const Color greyText = Color(0xFF909090);
  static const Color silverText = Color(0xFFB0B0B0);
  static const Color cream = Color(0xFFF6EEE2);
  static const Color bronzeDim = Color(0xFFC4AC94);
  static const Color bronze = Color(0xFF785428);
  // Dark wine surfaces (cards and scrims over drama art)
  static const Color wineBlack = Color(0xFF0B0205);
  static const Color wineDeep = Color(0xFF2A060B);
  static const Color winePanel = Color(0xFF1E0A0F);
  static const Color inkViolet = Color(0xFF0F0D13);
  // Accents shared across games and social surfaces
  static const Color sky = Color(0xFF7FD6F0);
  static const Color emerald = Color(0xFF10B981);
  static const Color white20 = Color(0x33FFFFFF);

  // Legacy aliases for backward compatibility
  static Color get primary => primaryRed;
  static Color get secondary => accentPink;
  static Color get background => backgroundDark;
  static Color get surface => surfaceDark;
  static Color get textPrimary => textPrimaryDark;
  static Color get textSecondary => textSecondaryDark;
  static Color get divider => dividerDark;

  /// Settings profile card and settings modals: blend page background toward surface.
  static Color elevatedPanelBackground(bool isDark) => Color.lerp(
        isDark ? backgroundDark : backgroundLight,
        isDark ? surfaceDark : surfaceLight,
        0.32,
      )!;

  /// Rounded top for settings sign-in / rewards / email sheets (match modal route shape).
  static const RoundedRectangleBorder settingsSheetShape =
      RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
  );

  /// Same fill and hairline border as settings menu cards.
  static BoxDecoration settingsSheetDecoration({
    required bool isDark,
    required Color secondaryTextColor,
  }) {
    return BoxDecoration(
      color: elevatedPanelBackground(isDark),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      border: Border.all(
        color: secondaryTextColor.withValues(alpha: isDark ? 0.09 : 0.11),
      ),
    );
  }

  // On-color variants
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static Color get onBackground => textPrimaryDark;
  static Color get onSurface => textPrimaryDark;
  static const Color onError = Color(0xFFFFFFFF);
  static const Color onSuccess = Color(0xFFFFFFFF);
  static const Color onWarning = Color(0xFF000000);

  // Shadow and overlay colors
  static const Color shadow = Color(0x33000000);

  // ── CHIC TOKENS (site-aligned) ──────────────────────────────────────────
  /// Hairline border over the void: the site's --line (bone at 11%).
  static const Color hairline = Color(0x1CEFE9E1);
  /// Stronger hairline for controls that must read as edges: --line-2 (22%).
  static const Color hairlineStrong = Color(0x38EFE9E1);
  /// Panel fill used by chips, cards and sheets: --panel.
  static const Color panel = Color(0xFF140D0F);
  /// Warm near-black page ground: --void.
  static const Color voidBg = Color(0xFF070506);
  /// Warm off-white type: --bone.
  static const Color bone = Color(0xFFEFE9E1);
  /// Secondary type: --ash.
  static const Color ash = Color(0xFFAAA39A);
  /// Tertiary type: --dim.
  static const Color dimText = Color(0xFF857F78);
  /// Brass metal accent: --brass.
  static const Color brass = Color(0xFFD2B176);

  /// Brass for text on a light page.
  ///
  /// The dark-mode brass is a metal highlight: on a cream ground it goes muddy
  /// and small brass labels stop reading. Light pages use this bronze for the
  /// same role instead of a second palette - one token, one rule.
  static const Color brassInk = Color(0xFF8A6A33);

  /// Hairline over a cream page.
  ///
  /// 12% dark disappears at one pixel on cream, and an edge that carries no
  /// information is worse than no edge. The light hairline is 20%: still a
  /// hairline, but one that reads.
  static const Color hairlineLight = Color(0x3312100F);

  /// The hairline for the current page: bone@22% in dark, ink@20% in light.
  static Color hairlineOn(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? hairlineStrong
          : hairlineLight;

  /// The brass for the current page: [brass] in dark, [brassInk] in light.
  static Color brassOn(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? brass : brassInk;
  /// The one red: --signal.
  static const Color signal = Color(0xFFE5262D);

  /// Card corner radius — the site's 12–16 px, not the old 20–24 px pillows.
  static const double radiusCard = 14;
  static const double radiusPoster = 12;
  static const double radiusPill = 999;

  /// The red CTA glow from the site (btn-red): a soft red bloom, no hard edge.
  static const List<BoxShadow> ctaGlow = [
    BoxShadow(
      color: Color(0x59E5262D),
      blurRadius: 40,
      spreadRadius: -10,
      offset: Offset(0, 10),
    ),
  ];
  static const Color scrim = Color(0x80000000);
  static const Color overlay = Color(0x14FFFFFF);

  /// Professional dark theme optimized for audio recording applications
  static ThemeData get darkTheme => _buildDarkTheme();

  static ThemeData _buildDarkTheme() {
    assert(_googleFontsConfigured);
    return ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      colorScheme: ColorScheme(
        brightness: Brightness.dark,
        primary: primary,
        onPrimary: onPrimary,
        primaryContainer: primary.withValues(alpha: 0.2),
        onPrimaryContainer: primary,
        secondary: secondary,
        onSecondary: onSecondary,
        secondaryContainer: secondary.withValues(alpha: 0.2),
        onSecondaryContainer: secondary,
        tertiary: success,
        onTertiary: onSuccess,
        tertiaryContainer: success.withValues(alpha: 0.2),
        onTertiaryContainer: success,
        error: error,
        onError: onError,
        errorContainer: error.withValues(alpha: 0.2),
        onErrorContainer: error,
        surface: surface,
        onSurface: onSurface,
        onSurfaceVariant: textSecondary,
        outline: divider,
        outlineVariant: divider.withValues(alpha: 0.5),
        shadow: shadow,
        scrim: scrim,
        inverseSurface: textPrimary,
        onInverseSurface: background,
        inversePrimary: primary,
        surfaceTint: primary,
      ),
      scaffoldBackgroundColor: background,
      cardColor: surface,
      dividerColor: divider,

      // AppBar theme for professional audio interface
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
        elevation: 0,
        shadowColor: shadow,
        surfaceTintColor: Colors.transparent,
        // Every AppBar title that sets no style of its own paints through this
        // one, so a bare google_fonts style here boxed every such title in zh:
        // 品味测试, 回顾 · 画廊, 法律信息, 声音 and 任务 among them.
        titleTextStyle: AppType.body(
          fontSize: 20,
          fontWeight: FontWeight.w600,

          color: textPrimary,
          height: 1.1,
        ),
        iconTheme: IconThemeData(
          color: textPrimary,
          size: 24,
        ),
        actionsIconTheme: IconThemeData(
          color: textPrimary,
          size: 24,
        ),
      ),

      // Card theme for audio file cards and information panels
      cardTheme: CardThemeData(
        color: _c.cardDark,
        // The site has no drop shadows: depth comes from a hairline and a
        // one-step-lighter panel, so every card is flat by default.
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: const BorderSide(color: hairline, width: 1),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),

      // Bottom navigation for main app navigation
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: voidBg,
        selectedItemColor: bone,
        unselectedItemColor: dimText,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
        selectedLabelStyle: AppType.body(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.4,
        ),
        unselectedLabelStyle: AppType.body(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          letterSpacing: 0.4,

        ),
      ),

      // Floating Action Button for primary recording action
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: onPrimary,
        elevation: 6,
        focusElevation: 8,
        hoverElevation: 8,
        highlightElevation: 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),

      // Button themes for consistent interaction design
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          foregroundColor: onPrimary,
          backgroundColor: primary,
          disabledForegroundColor: textSecondary,
          disabledBackgroundColor: divider,
          elevation: 2,
          shadowColor: shadow,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8.0),
            side: const BorderSide(color: Color(0x99E8B04A), width: 1),
          ),
          textStyle: AppType.body(

            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          disabledForegroundColor: textSecondary,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          side: BorderSide(color: primary, width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8.0),
          ),
          textStyle: AppType.body(

            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: bone,
          disabledForegroundColor: dimText,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8.0),
          ),
          textStyle: AppType.body(

            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ),

      // Typography system using Inter font family
      // google_fonts builds each style with its own family and a fallback list
      // of just that family, which drops the CJK names the app declares. A
      // device's system fallback hides it; a render shows it as notdef bars.
      textTheme: _buildTextTheme().apply(fontFamilyFallback: AppType.fallback),
      fontFamily: AppType.bodyFamily,
      fontFamilyFallback: AppType.fallback,

      // Input decoration for forms and search
      inputDecorationTheme: InputDecorationTheme(
        fillColor: panel,
        filled: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusPoster),
          borderSide: const BorderSide(color: hairline, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusPoster),
          borderSide: const BorderSide(color: hairline, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusPoster),
          borderSide: const BorderSide(color: hairlineStrong, width: 1),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8.0),
          borderSide: const BorderSide(color: error, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8.0),
          borderSide: const BorderSide(color: error, width: 2),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8.0),
          borderSide:
              BorderSide(color: divider.withValues(alpha: 0.5), width: 1),
        ),
        labelStyle: AppType.body(
          color: textSecondary,
          fontSize: 16,
          fontWeight: FontWeight.w400,
        ),
        hintStyle: AppType.body(
          color: textSecondary.withValues(alpha: 0.7),
          fontSize: 16,
          fontWeight: FontWeight.w400,
        ),
        helperStyle: AppType.body(
          color: textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w400,
        ),
        errorStyle: AppType.body(
          color: error,
          fontSize: 12,
          fontWeight: FontWeight.w400,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),

      // Switch theme for settings toggles
      switchTheme: SwitchThemeData(
        // Chic: bone thumb on a solid signal track; off is a hairline-ringed
        // panel, so the toggle reads as a switch, not a red light.
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return bone;
          }
          if (states.contains(WidgetState.disabled)) {
            return dimText;
          }
          return ash;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return signal;
          }
          if (states.contains(WidgetState.disabled)) {
            return divider;
          }
          return panel;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return hairlineStrong;
        }),
        overlayColor: WidgetStateProperty.all(primary.withValues(alpha: 0.2)),
      ),

      // Checkbox theme
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return primary;
          }
          if (states.contains(WidgetState.disabled)) {
            return divider;
          }
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(onPrimary),
        overlayColor: WidgetStateProperty.all(primary.withValues(alpha: 0.2)),
        side: BorderSide(color: divider, width: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
        ),
      ),

      // Radio theme
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return primary;
          }
          if (states.contains(WidgetState.disabled)) {
            return divider;
          }
          return divider;
        }),
        overlayColor: WidgetStateProperty.all(primary.withValues(alpha: 0.2)),
      ),

      // Progress indicators for loading states
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accentBlue,
        linearTrackColor: divider,
        circularTrackColor: divider,
      ),

      // Slider theme for audio controls
      sliderTheme: SliderThemeData(
        activeTrackColor: primary,
        inactiveTrackColor: divider,
        thumbColor: primary,
        overlayColor: primary.withValues(alpha: 0.2),
        valueIndicatorColor: primary,
        valueIndicatorTextStyle: AppType.body(
          color: onPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
      ),

      // Tab bar theme for category navigation
      tabBarTheme: TabBarThemeData(
        labelColor: primary,
        unselectedLabelColor: textSecondary,
        indicatorColor: primary,
        indicatorSize: TabBarIndicatorSize.label,
        // The chain the other nine styles in this file carry. Without it the
        // zh mount painted no-glyph boxes, one character per line: the engine's
        // system fallback may cover it on one device and not on the next, and a
        // style that lost the chain is a style that will look different there.
        labelStyle: AppType.body(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ).copyWith(fontFamilyFallback: AppType.fallback),
        unselectedLabelStyle: AppType.body(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          letterSpacing: 0.1,
        ).copyWith(fontFamilyFallback: AppType.fallback),
        overlayColor: WidgetStateProperty.all(primary.withValues(alpha: 0.1)),
      ),

      // Tooltip theme for help and information
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: surface.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: shadow,
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        textStyle: AppType.body(
          color: textPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w400,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        margin: const EdgeInsets.all(8),
      ),

      // Snackbar theme for notifications
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surface,
        contentTextStyle: AppType.body(
          color: textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        actionTextColor: primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8.0),
        ),
        elevation: 6,
      ),

      // Dialog theme for modals and confirmations
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        // fontFamilyFallback, not a bare GoogleFonts.inter: every other surface
        // in the app goes through AppType, which appends the CJK chain. These
        // two were the only styles in the theme without it, so a Chinese dialog
        // title and body fell back to whatever face the platform picked while
        // the screen behind them used the app's. Same failure typography.dart
        // documents for the ad close chip.
        titleTextStyle: AppType.body(
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.15,
        ).copyWith(fontFamilyFallback: AppType.fallback),
        contentTextStyle: AppType.body(
          color: textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w400,
          letterSpacing: 0.5,
        ).copyWith(fontFamilyFallback: AppType.fallback),
      ),

      // Bottom sheet theme (use elevated panel — not raw surface — so sheets match settings card)
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: elevatedPanelBackground(true),
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: shadow,
        shape: settingsSheetShape,
        modalBackgroundColor: elevatedPanelBackground(true),
        modalElevation: 8,
      ),

      // List tile theme for audio file lists
      listTileTheme: ListTileThemeData(
        tileColor: Colors.transparent,
        selectedTileColor: primary.withValues(alpha: 0.1),
        iconColor: textSecondary,
        selectedColor: primary,
        textColor: textPrimary,
        // The row labels. A ListTile whose title Text sets only colour, size
        // and weight takes its family from here, and every one of these was a
        // bare google_fonts style: profile's thirteen settings rows (伙伴：经典,
        // 观影派对, 剪贴簿, 免费试用, 声音, 我的金币（250）, 购买记录, 关联账号,
        // 奖励与金币, 我的列表, 设置, 账号与隐私, 法律信息), legal_hub's rows and
        // edit_profile's 邮箱 all painted notdef at zh 100%.
        titleTextStyle: AppType.body(
          color: textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.15,
        ),
        subtitleTextStyle: AppType.body(
          color: textSecondary,
          fontSize: 14,
          fontWeight: FontWeight.w400,
          letterSpacing: 0.25,
        ),
        leadingAndTrailingTextStyle: AppType.body(
          color: textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w400,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),

      // Chip theme for tags and categories — CHIC PASS: hairline outline on a
      // flat panel instead of a filled grey pill, so chips read as labels and
      // not as buttons.
      chipTheme: ChipThemeData(
        backgroundColor: divider,
        selectedColor: primary.withValues(alpha: 0.2),
        disabledColor: divider.withValues(alpha: 0.5),
        deleteIconColor: textSecondary,
        // D7: a chip's label is the one text style in the app that named a
        // family without the app's fallback chain. On a device where Inter is
        // not the system face and the glyph is not in whatever it fell back
        // to, the label renders in a face with no glyphs for it. Same chain as
        // AppType.body, spelled out here because GoogleFonts returns a fresh
        // TextStyle rather than one the app's helper built.
        labelStyle: AppType.body(
          color: textPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ).copyWith(fontFamilyFallback: AppType.fallback),

        secondaryLabelStyle: AppType.body(
          color: bone,
          fontSize: 12,
          fontWeight: FontWeight.w400,
        ).copyWith(fontFamilyFallback: AppType.fallback),
        // M3 chips paint from `color`, not backgroundColor: transparent for a
        // resting chip (hairline only), a whisper of bone when selected.
        color: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return bone.withValues(alpha: 0.10);
          }
          return Colors.transparent;
        }),
        side: const BorderSide(color: hairline, width: 1),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: const StadiumBorder(),
        showCheckmark: false,
        elevation: 0,
        pressElevation: 0,
      ),

      // Icon theme
      iconTheme: IconThemeData(
        color: textSecondary,
        size: 24,
      ),
      primaryIconTheme: IconThemeData(
        color: primary,
        size: 24,
      ),

      dividerTheme: DividerThemeData(
        color: divider,
        thickness: 1,
        space: 1,
      ),
    );
  }

  /// Professional light theme for daytime use
  static ThemeData get lightTheme => _buildLightTheme();

  static ThemeData _buildLightTheme() {
    return ThemeData(
      brightness: Brightness.light,
      useMaterial3: true,
      colorScheme: ColorScheme(
        brightness: Brightness.light,
        primary: primaryRed,
        onPrimary: onPrimary,
        primaryContainer: primaryRedLight,
        onPrimaryContainer: textPrimaryLight,
        secondary: accentPink,
        onSecondary: onSecondary,
        secondaryContainer: accentPink.withValues(alpha: 0.2),
        onSecondaryContainer: textPrimaryLight,
        tertiary: success,
        onTertiary: onSuccess,
        tertiaryContainer: success.withValues(alpha: 0.2),
        onTertiaryContainer: textPrimaryLight,
        error: error,
        onError: onError,
        errorContainer: error.withValues(alpha: 0.1),
        onErrorContainer: error,
        surface: surfaceLight,
        onSurface: textPrimaryLight,
        onSurfaceVariant: textSecondaryLight,
        outline: dividerLight,
        outlineVariant: dividerLight.withValues(alpha: 0.5),
        shadow: shadow,
        scrim: scrim,
        inverseSurface: textPrimaryLight,
        onInverseSurface: backgroundLight,
        inversePrimary: primaryRed,
        surfaceTint: primaryRed,
      ),
      scaffoldBackgroundColor: backgroundLight,
      cardColor: surfaceLight,
      dividerColor: dividerLight,

      // AppBar theme
      appBarTheme: AppBarTheme(
        backgroundColor: backgroundLight,
        foregroundColor: textPrimaryLight,
        elevation: 0,
        shadowColor: shadow,
        surfaceTintColor: Colors.transparent,
        // Every AppBar title that sets no style of its own paints through this
        // one, so a bare google_fonts style here boxed every such title in zh:
        // 品味测试, 回顾 · 画廊, 法律信息, 声音 and 任务 among them.
        titleTextStyle: AppType.body(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: textPrimaryLight,
          letterSpacing: 0.15,
        ),
        iconTheme: IconThemeData(
          color: textPrimaryLight,
          size: 24,
        ),
        actionsIconTheme: IconThemeData(
          color: textPrimaryLight,
          size: 24,
        ),
      ),

      // Card theme
      cardTheme: CardThemeData(
        color: surfaceLight,
        elevation: 1,
        shadowColor: shadow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.0),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),

      // Button themes
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          foregroundColor: onPrimary,
          backgroundColor: primaryRed,
          disabledForegroundColor: textSecondaryLight,
          disabledBackgroundColor: dividerLight,
          elevation: 1,
          shadowColor: shadow,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8.0),
            side: const BorderSide(color: Color(0x99E8B04A), width: 1),
          ),
          textStyle: AppType.body(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 1.25,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryRed,
          disabledForegroundColor: textSecondaryLight,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          side: BorderSide(color: primaryRed, width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8.0),
          ),
          textStyle: AppType.body(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 1.25,
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryRed,
          disabledForegroundColor: textSecondaryLight,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8.0),
          ),
          textStyle: AppType.body(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 1.25,
          ),
        ),
      ),

      // Typography
      textTheme:
          _buildTextTheme(isLight: true).apply(fontFamilyFallback: AppType.fallback),
      fontFamily: AppType.bodyFamily,
      fontFamilyFallback: AppType.fallback,

      // Input decoration
      inputDecorationTheme: InputDecorationTheme(
        fillColor: surfaceLight,
        filled: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8.0),
          borderSide: BorderSide(color: dividerLight, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8.0),
          borderSide: BorderSide(color: dividerLight, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8.0),
          borderSide: BorderSide(color: primaryRed, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8.0),
          borderSide: const BorderSide(color: error, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8.0),
          borderSide: const BorderSide(color: error, width: 2),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8.0),
          borderSide:
              BorderSide(color: dividerLight.withValues(alpha: 0.5), width: 1),
        ),
        labelStyle: AppType.body(
          color: textSecondaryLight,
          fontSize: 16,
          fontWeight: FontWeight.w400,
        ),
        hintStyle: AppType.body(
          color: textSecondaryLight.withValues(alpha: 0.7),
          fontSize: 16,
          fontWeight: FontWeight.w400,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),

      // Switch theme
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return primaryRed;
          }
          if (states.contains(WidgetState.disabled)) {
            return textSecondaryLight;
          }
          return Colors.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return primaryRed.withValues(alpha: 0.5);
          }
          if (states.contains(WidgetState.disabled)) {
            return dividerLight;
          }
          return dividerLight.withValues(alpha: 0.7);
        }),
        overlayColor:
            WidgetStateProperty.all(primaryRed.withValues(alpha: 0.2)),
      ),

      // Progress indicators
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accentBlue,
        linearTrackColor: dividerLight,
        circularTrackColor: dividerLight,
      ),

      // Icon theme
      iconTheme: IconThemeData(
        color: textSecondaryLight,
        size: 24,
      ),
      primaryIconTheme: IconThemeData(
        color: primaryRed,
        size: 24,
      ),

      dividerTheme: DividerThemeData(
        color: dividerLight,
        thickness: 1,
        space: 1,
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: elevatedPanelBackground(false),
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: shadow,
        shape: settingsSheetShape,
        modalBackgroundColor: elevatedPanelBackground(false),
        modalElevation: 8,
      ),
    );
  }

  /// Build typography system using Inter font family
  /// Implements professional hierarchy for photo editing interface
  static TextTheme _buildTextTheme({bool isLight = false}) {
    final Color textColor = isLight ? textPrimaryLight : textPrimaryDark;
    final Color secondaryTextColor =
        isLight ? textSecondaryLight : textSecondaryDark;

    return TextTheme(
      // Display styles for large headings
      displayLarge: AppType.display(
        fontSize: 57,
        fontWeight: FontWeight.w400,
        color: textColor,
        letterSpacing: -0.25,
        height: 1.12,
      ),
      displayMedium: AppType.display(
        fontSize: 45,
        fontWeight: FontWeight.w400,
        color: textColor,
        letterSpacing: 0,
        height: 1.16,
      ),
      displaySmall: AppType.display(
        fontSize: 36,
        fontWeight: FontWeight.w400,
        color: textColor,
        letterSpacing: 0,
        height: 1.22,
      ),

      // Headline styles for section headers
      headlineLarge: AppType.display(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        color: textColor,
        letterSpacing: 0,
        height: 1.25,
      ),
      headlineMedium: AppType.body(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        color: textColor,
        letterSpacing: 0,
        height: 1.29,
      ).copyWith(fontFamilyFallback: AppType.fallback),
      headlineSmall: AppType.body(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        color: textColor,
        letterSpacing: 0,
        height: 1.33,
      ).copyWith(fontFamilyFallback: AppType.fallback),

      // Title styles for cards and dialogs
      titleLarge: AppType.body(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: textColor,
        letterSpacing: 0,
        height: 1.27,
      ).copyWith(fontFamilyFallback: AppType.fallback),
      titleMedium: AppType.body(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        color: textColor,
        letterSpacing: 0.15,
        height: 1.50,
      ).copyWith(fontFamilyFallback: AppType.fallback),
      titleSmall: AppType.body(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: textColor,
        letterSpacing: 0.1,
        height: 1.43,
      ).copyWith(fontFamilyFallback: AppType.fallback),

      // Body text for main content
      bodyLarge: AppType.body(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: textColor,
        letterSpacing: 0.5,
        height: 1.50,
      ).copyWith(fontFamilyFallback: AppType.fallback),
      bodyMedium: AppType.body(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: textColor,
        letterSpacing: 0.25,
        height: 1.43,
      ).copyWith(fontFamilyFallback: AppType.fallback),
      bodySmall: AppType.body(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: secondaryTextColor,
        letterSpacing: 0.4,
        height: 1.33,
      ).copyWith(fontFamilyFallback: AppType.fallback),

      // Label styles for buttons and form elements
      labelLarge: AppType.body(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: textColor,
        letterSpacing: 1.25,
        height: 1.43,
      ).copyWith(fontFamilyFallback: AppType.fallback),
      labelMedium: AppType.body(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: textColor,
        letterSpacing: 0.5,
        height: 1.33,
      ).copyWith(fontFamilyFallback: AppType.fallback),
      labelSmall: AppType.body(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: secondaryTextColor,
        letterSpacing: 0.5,
        height: 1.45,
      ).copyWith(fontFamilyFallback: AppType.fallback),
    );
  }

  /// Data text style using JetBrains Mono for technical information
  static TextStyle dataTextStyle({
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? textSecondary,
      letterSpacing: 0,
      height: 1.4,
    ).copyWith(fontFamilyFallback: AppType.fallback);
  }

  /// Get shadow for elevation levels (2dp and 4dp)
  static List<BoxShadow> getElevationShadow(int elevation) {
    switch (elevation) {
      case 2:
        return [
          BoxShadow(
            color: shadow,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ];
      case 4:
        return [
          BoxShadow(
            color: shadow,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ];
      default:
        return [];
    }
  }
}

// ── Preset palettes (edit kColorPreset above to switch) ──

class _PresetColors {
  const _PresetColors({
    required this.accentStart,
    required this.accentDark,
    required this.accentEnd,
    required this.accentMuted,
    required this.accentSecondary,
    required this.backgroundDark,
    required this.backgroundDarkSecondary,
    required this.surfaceDark,
    required this.cardDark,
    required this.dividerDark,
    required this.textPrimaryDark,
    required this.textSecondaryDark,
    required this.backgroundLight,
    required this.surfaceLight,
    required this.cardLight,
    required this.dividerLight,
    required this.textPrimaryLight,
    required this.textSecondaryLight,
    required this.paywallShell,
    required this.socialProofStart,
    required this.socialProofEnd,
    required this.ctaGradient,
  });

  final Color accentStart;
  final Color accentDark;
  final Color accentEnd;
  final Color accentMuted;
  final Color accentSecondary;
  final Color backgroundDark;
  final Color backgroundDarkSecondary;
  final Color surfaceDark;
  final Color cardDark;
  final Color dividerDark;
  final Color textPrimaryDark;
  final Color textSecondaryDark;
  final Color backgroundLight;
  final Color surfaceLight;
  final Color cardLight;
  final Color dividerLight;
  final Color textPrimaryLight;
  final Color textSecondaryLight;
  final Color paywallShell;
  final Color socialProofStart;
  final Color socialProofEnd;
  final LinearGradient ctaGradient;

  /// Derives a full dark-first palette from a character accent pair.
  factory _PresetColors.fromAccent(Color a, Color a2) {
    Color d(double t) => Color.lerp(a, Colors.black, t)!;
    const base = _PresetColors.dramaCrimson;
    return _PresetColors(
      accentStart: a,
      accentDark: d(0.25),
      accentEnd: a2,
      accentMuted: Color.lerp(a, Colors.white, 0.3)!,
      accentSecondary: a2,
      backgroundDark: d(0.92),
      backgroundDarkSecondary: d(0.88),
      surfaceDark: d(0.84),
      cardDark: d(0.76),
      dividerDark: d(0.66),
      textPrimaryDark: base.textPrimaryDark,
      textSecondaryDark: Color.lerp(base.textSecondaryDark, a, 0.18)!,
      backgroundLight: base.backgroundLight,
      surfaceLight: base.surfaceLight,
      cardLight: base.cardLight,
      dividerLight: base.dividerLight,
      textPrimaryLight: base.textPrimaryLight,
      textSecondaryLight: base.textSecondaryLight,
      paywallShell: d(0.92),
      socialProofStart: a,
      socialProofEnd: a2,
      ctaGradient: LinearGradient(
        colors: [a, a2],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ),
    );
  }

  static const emberAurora = _PresetColors(
    accentStart: Color(0xFFFF6B4A),
    accentDark: Color(0xFFE04E2F),
    accentEnd: Color(0xFFFFB347),
    accentMuted: Color(0xFFFF8A65),
    accentSecondary: Color(0xFFF5A623),
    backgroundDark: Color(0xFF121010),
    backgroundDarkSecondary: Color(0xFF1A1412),
    surfaceDark: Color(0xFF1E1816),
    cardDark: Color(0xFF2A2220),
    dividerDark: Color(0xFF3A302E),
    textPrimaryDark: Color(0xFFF5F0EE),
    textSecondaryDark: Color(0xFFA89890),
    backgroundLight: Color(0xFFFFF8F5),
    surfaceLight: Color(0xFFFFF0EB),
    cardLight: Color(0xFFFFE8E0),
    dividerLight: Color(0xFFE8D8D0),
    textPrimaryLight: Color(0xFF1A1210),
    textSecondaryLight: Color(0xFF6B5A52),
    paywallShell: Color(0xFF121010),
    socialProofStart: Color(0xFFFF6B4A),
    socialProofEnd: Color(0xFFFFB347),
    ctaGradient: LinearGradient(
      colors: [Color(0xFFFF6B4A), Color(0xFFFFB347)],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    ),
  );

  /// Emerald pulse — deep green shell, emerald CTA, gold accents (no blue).
  static const emeraldPulse = _PresetColors(
    accentStart: Color(0xFF10B981),
    accentDark: Color(0xFF047857),
    accentEnd: Color(0xFF34D399),
    accentMuted: Color(0xFF6EE7B7),
    accentSecondary: Color(0xFFF5A623),
    backgroundDark: Color(0xFF07130E),
    backgroundDarkSecondary: Color(0xFF0B1B14),
    surfaceDark: Color(0xFF10241B),
    cardDark: Color(0xFF163024),
    dividerDark: Color(0xFF1F4030),
    textPrimaryDark: Color(0xFFE8F8F0),
    textSecondaryDark: Color(0xFF8AB8A4),
    backgroundLight: Color(0xFFF0FAF5),
    surfaceLight: Color(0xFFE0F5EC),
    cardLight: Color(0xFFD0EDDF),
    dividerLight: Color(0xFFB8DDCB),
    textPrimaryLight: Color(0xFF08180F),
    textSecondaryLight: Color(0xFF4A6858),
    paywallShell: Color(0xFF07130E),
    socialProofStart: Color(0xFF10B981),
    socialProofEnd: Color(0xFF34D399),
    ctaGradient: LinearGradient(
      colors: [Color(0xFF10B981), Color(0xFF34D399)],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    ),
  );

  static const sunsetVinyl = _PresetColors(
    accentStart: Color(0xFFF59E0B),
    accentDark: Color(0xFFD97706),
    accentEnd: Color(0xFFFBBF24),
    accentMuted: Color(0xFFFCD34D),
    accentSecondary: Color(0xFFE879A9),
    backgroundDark: Color(0xFF14100E),
    backgroundDarkSecondary: Color(0xFF1A1512),
    surfaceDark: Color(0xFF221C18),
    cardDark: Color(0xFF2E2620),
    dividerDark: Color(0xFF3E342C),
    textPrimaryDark: Color(0xFFF5F0E8),
    textSecondaryDark: Color(0xFFA89880),
    backgroundLight: Color(0xFFFBF6F0),
    surfaceLight: Color(0xFFF5EDE0),
    cardLight: Color(0xFFEDE0D0),
    dividerLight: Color(0xFFD8C8B0),
    textPrimaryLight: Color(0xFF1A1408),
    textSecondaryLight: Color(0xFF6B5A40),
    paywallShell: Color(0xFF14100E),
    socialProofStart: Color(0xFFF59E0B),
    socialProofEnd: Color(0xFFE879A9),
    ctaGradient: LinearGradient(
      colors: [Color(0xFFF59E0B), Color(0xFFE879A9)],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    ),
  );

  static const midnightGold = _PresetColors(
    accentStart: Color(0xFFD4AF37),
    accentDark: Color(0xFFB8960C),
    accentEnd: Color(0xFFF5DEB3),
    accentMuted: Color(0xFFE8C860),
    accentSecondary: Color(0xFF8B7355),
    backgroundDark: Color(0xFF0C0C0C),
    backgroundDarkSecondary: Color(0xFF121212),
    surfaceDark: Color(0xFF161616),
    cardDark: Color(0xFF222222),
    dividerDark: Color(0xFF333333),
    textPrimaryDark: Color(0xFFF0ECE0),
    textSecondaryDark: Color(0xFF989080),
    backgroundLight: Color(0xFFFAF8F4),
    surfaceLight: Color(0xFFF0ECE0),
    cardLight: Color(0xFFE8E0D0),
    dividerLight: Color(0xFFD0C8B0),
    textPrimaryLight: Color(0xFF1A1408),
    textSecondaryLight: Color(0xFF6B6050),
    paywallShell: Color(0xFF0C0C0C),
    socialProofStart: Color(0xFFD4AF37),
    socialProofEnd: Color(0xFFF5DEB3),
    ctaGradient: LinearGradient(
      colors: [Color(0xFFD4AF37), Color(0xFFF5DEB3)],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    ),
  );

  static const neonCoral = _PresetColors(
    accentStart: Color(0xFFFF6B6B),
    accentDark: Color(0xFFE04545),
    accentEnd: Color(0xFFFF8E8E),
    accentMuted: Color(0xFFFFAAAA),
    accentSecondary: Color(0xFFF5A623),
    backgroundDark: Color(0xFF160F0F),
    backgroundDarkSecondary: Color(0xFF1E1414),
    surfaceDark: Color(0xFF261A1A),
    cardDark: Color(0xFF322323),
    dividerDark: Color(0xFF422E2E),
    textPrimaryDark: Color(0xFFF8F0F0),
    textSecondaryDark: Color(0xFFA88E8E),
    backgroundLight: Color(0xFFFFF5F2),
    surfaceLight: Color(0xFFFFEBE8),
    cardLight: Color(0xFFFFE0DC),
    dividerLight: Color(0xFFE8D0CC),
    textPrimaryLight: Color(0xFF29191A),
    textSecondaryLight: Color(0xFF806665),
    paywallShell: Color(0xFF160F0F),
    socialProofStart: Color(0xFFFF6B6B),
    socialProofEnd: Color(0xFFFF8E8E),
    ctaGradient: LinearGradient(
      colors: [Color(0xFFFF6B6B), Color(0xFFFF8E8E)],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    ),
  );

  /// Drama crimson — deep red→black shell, vivid red→orange CTA, gold accents.
  /// Matches the ReelShort / DramaBox / ShortMax short-drama aesthetic.
  /// CHIC PASS — the website's own palette (www.herodramaapp.com site.css):
  /// warm near-black ground, bone type, ash secondaries, one signal red and a
  /// muted brass for metal. Replaces the burgundy/neon-crimson preset so the
  /// app and the site read as one product.
  static const dramaCrimson = _PresetColors(
    accentStart: Color(0xFFE5262D), // --signal
    accentDark: Color(0xFFB31A20),
    accentEnd: Color(0xFFFF5A60), // --signal-hi
    accentMuted: Color(0xFFD05257),
    accentSecondary: Color(0xFFD2B176), // --brass
    backgroundDark: Color(0xFF070506), // --void
    backgroundDarkSecondary: Color(0xFF0D0909), // --coal
    surfaceDark: Color(0xFF0D0909),
    cardDark: Color(0xFF140D0F), // --panel
    dividerDark: Color(0xFF2A2426), // --line over void
    textPrimaryDark: Color(0xFFEFE9E1), // --bone
    textSecondaryDark: Color(0xFFAAA39A), // --ash
    backgroundLight: Color(0xFFF7F3EC),
    surfaceLight: Color(0xFFFFFFFF),
    cardLight: Color(0xFFFDFBF7),
    dividerLight: Color(0xFFE4DCD2),
    textPrimaryLight: Color(0xFF12100F),
    textSecondaryLight: Color(0xFF6F6862),
    paywallShell: Color(0xFF070506),
    socialProofStart: Color(0xFFD2B176),
    socialProofEnd: Color(0xFFB08E55),
    ctaGradient: LinearGradient(
      colors: [Color(0xFFE5262D), Color(0xFFFF5A60)],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    ),
  );

  /// Luxury dark — true black shell, chocolate surfaces, champagne→bronze metal.
  static const bronzeLuxury = _PresetColors(
    accentStart: Color(0xFFE6C49A),
    accentDark: Color(0xFFA67C52),
    accentEnd: Color(0xFFC5A070),
    accentMuted: Color(0xFFB89468),
    accentSecondary: Color(0xFF8B6340),
    backgroundDark: Color(0xFF000000),
    backgroundDarkSecondary: Color(0xFF1A120B),
    surfaceDark: Color(0xFF14100C),
    cardDark: Color(0xFF221A14),
    dividerDark: Color(0xFF3D3228),
    textPrimaryDark: Color(0xFFF2E8DC),
    textSecondaryDark: Color(0xFFBDBDBD),
    backgroundLight: Color(0xFFFAF6F0),
    surfaceLight: Color(0xFFF5EDE0),
    cardLight: Color(0xFFEDE4D4),
    dividerLight: Color(0xFFD8C8B0),
    textPrimaryLight: Color(0xFF1A120B),
    textSecondaryLight: Color(0xFF6B5A48),
    paywallShell: Color(0xFF000000),
    socialProofStart: Color(0xFFE6C49A),
    socialProofEnd: Color(0xFFC5A070),
    ctaGradient: LinearGradient(
      colors: [Color(0xFFE6C49A), Color(0xFFC5A070), Color(0xFFA67C52)],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      stops: [0.0, 0.48, 1.0],
    ),
  );
}
