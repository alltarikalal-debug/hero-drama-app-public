import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/theme/typography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('two families only: Cinzel for the brand, Inter for everything else', () {
    expect(AppType.displayFamily, 'Cinzel');
    expect(AppType.bodyFamily, 'Inter');
    expect(AppType.display().fontFamily, startsWith('Cinzel'));
    expect(AppType.body().fontFamily, startsWith('Inter'));
    expect(AppType.mono().fontFamily, startsWith('JetBrainsMono'));
  });

  test('Chinese and Arabic fall back instead of rendering empty boxes', () {
    // Neither Cinzel nor Inter has CJK or Arabic glyphs, so the fallback list
    // is what keeps a Chinese series title or an Arabic caption readable.
    expect(AppType.fallback, contains('Noto Sans CJK SC'));
    expect(AppType.fallback, contains('NotoNaskhArabic'));
    expect(AppType.display().fontFamilyFallback, contains('Noto Sans CJK SC'));
    expect(AppType.body().fontFamilyFallback, contains('NotoNaskhArabic'));
  });

  test('the fonts are bundled assets, never fetched at runtime', () async {
    AppTheme.darkTheme; // touches the static that disables CDN fetching
    expect(GoogleFonts.config.allowRuntimeFetching, isFalse);
    for (final asset in const [
      'assets/fonts/Cinzel-Regular.ttf',
      'assets/fonts/Cinzel-Bold.ttf',
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Inter-SemiBold.ttf',
      'assets/fonts/Inter-Bold.ttf',
    ]) {
      final data = await rootBundle.load(asset);
      expect(data.lengthInBytes, greaterThan(10000), reason: asset);
    }
  });

  test('large headings use the display face, body text stays Inter', () {
    final t = AppTheme.darkTheme.textTheme;
    expect(t.displayLarge!.fontFamily, startsWith('Cinzel'));
    expect(t.headlineLarge!.fontFamily, startsWith('Cinzel'));
    expect(t.headlineSmall!.fontFamily, startsWith('Inter'));
    expect(t.bodyMedium!.fontFamily, startsWith('Inter'));
    expect(t.labelLarge!.fontFamily, startsWith('Inter'));
  });
}
