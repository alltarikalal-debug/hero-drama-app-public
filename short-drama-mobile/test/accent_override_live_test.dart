// D4: the dashboard's accent color override (Visual & Theme) reached nothing.
// AppConfigService read it and no code asked, so AppTheme kept painting the
// preset or the character palette.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/services/app_config_service.dart';
import 'package:drama_now/theme/app_theme.dart';

void main() {
  tearDown(() {
    AppTheme.setAccentOverride(null);
    AppConfigService.instance.applyVisualForTest(const {});
  });

  test('parseHexColor takes #RRGGBB and #AARRGGBB and rejects the rest', () {
    expect(AppTheme.parseHexColor('#FF3366'), const Color(0xFFFF3366));
    expect(AppTheme.parseHexColor('ff3366'), const Color(0xFFFF3366));
    expect(AppTheme.parseHexColor('#80FF3366'), const Color(0x80FF3366));
    expect(AppTheme.parseHexColor(''), isNull);
    expect(AppTheme.parseHexColor(null), isNull);
    expect(AppTheme.parseHexColor('crimson'), isNull);
  });

  test('a loaded override repaints the accent tokens, not the backgrounds', () {
    final backgroundsBefore = AppTheme.backgroundDark;
    AppConfigService.instance.applyVisualForTest(const {
      'accentColorOverride': '#FF3366',
      'defaultThemePreset': 6,
    });
    ThemeProvider().applyRemoteTheme();
    expect(AppTheme.accentBlue, const Color(0xFFFF3366));
    expect(AppTheme.accentBlueDark, Color.lerp(const Color(0xFFFF3366), Colors.black, 0.3));
    expect(AppTheme.backgroundDark, backgroundsBefore);
  });

  test('an empty override restores the preset accent', () {
    AppConfigService.instance.applyVisualForTest(const {'accentColorOverride': '#FF3366'});
    ThemeProvider().applyRemoteTheme();
    expect(AppTheme.accentBlue, const Color(0xFFFF3366));
    AppConfigService.instance.applyVisualForTest(const {'accentColorOverride': ''});
    ThemeProvider().applyRemoteTheme();
    expect(AppTheme.accentOverride, isNull);
    expect(AppTheme.accentBlue, isNot(const Color(0xFFFF3366)));
  });
}
