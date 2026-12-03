import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/theme/world_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => WorldTheme.set(null, null));

  test('Classic keeps the app preset accent', () {
    WorldTheme.set(null, null);
    expect(WorldTheme.accent, isNull);
    expect(WorldTheme.glowLine, isNull);
    expect(AppTheme.accentBlue, isNotNull);
  });

  test('a chosen character repaints the accent in its own colour', () {
    WorldTheme.set(null, null);
    final preset = AppTheme.accentBlue;
    WorldTheme.set('blaze', const Color(0xFFC0392B));
    expect(AppTheme.accentBlue, const Color(0xFFC0392B));
    expect(AppTheme.accentBlue, isNot(preset));
    // The glow is the world's own light, not the accent.
    expect(WorldTheme.glowLine, const Color(0xFFFF4A2E));
    // Darker and lighter variants follow the character too.
    expect(AppTheme.accentBlueDark, isNot(const Color(0xFFC0392B)));
    expect(AppTheme.accentBlueLight, isNot(const Color(0xFFC0392B)));
  });
}
