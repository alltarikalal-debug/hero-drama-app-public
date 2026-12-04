import 'package:flutter/material.dart';

import '../widgets/glow_border.dart';

/// The app's colour while a world character is chosen.
///
/// Worlds mode: the whole app takes the character's own colour (its accent)
/// and the tab bar glows in that world's light. Classic has no character, so
/// nothing here is set and every colour falls back to the app's fixed preset,
/// which is the neutral look Classic is supposed to keep.
///
/// This is read by [AppTheme]'s accent getters, so the screens that already
/// use the accent token follow the character without touching them one by one.
class WorldTheme {
  WorldTheme._();

  /// The active pack id (thunder, blaze, ...), null in Classic.
  static String? id;

  /// The character's own colour, null in Classic.
  static Color? accent;

  /// Called from the app builder on every build: [worldId] and [accentColor]
  /// are null in Classic.
  static void set(String? worldId, Color? accentColor) {
    id = worldId;
    accent = accentColor;
  }

  /// The light colour for glows and the tab bar: the world's own travelling
  /// light, not the palette accent.
  static Color? get glowLine => id == null ? null : WorldGlow.of(id!).line;

  static Color? get glowBase => id == null ? null : WorldGlow.of(id!).base;
}
