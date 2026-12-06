// The chip theme's label styles dropped the app's font chain.
//
// GoogleFonts.inter() names the family after the weight - Inter_500,
// Inter_regular - and sets fontFamilyFallback to the base family alone, which
// replaces AppType.fallback instead of extending it. The dialog theme carried
// this defect and was fixed first; the chip theme is the second instance. The
// same mistake seen from the measuring side is a harness that does not register
// the weight-family names: it lays the text out in a fallback face at about
// 1.0 em advance, which is what inflated the paywall's English column by 772 px
// and made a screen that is fine on a device look blank.
//
// The theme is what regressed, so the theme is what is asserted. A rendered
// case follows it, because a fallback list on the theme is only useful if a
// chip actually inherits it.
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the chip theme carries the app fallback chain', () {
    final chip = AppTheme.darkTheme.chipTheme;
    expect(chip.labelStyle, isNotNull,
        reason: 'the theme sets a chip label style; it must also name the '
            'fallback chain');
    expect(chip.secondaryLabelStyle, isNotNull);
    expect(chip.labelStyle!.fontFamilyFallback, AppType.fallback,
        reason: 'a Chinese chip label would fall back to whatever face the '
            'platform picked, not the app chain');
    expect(chip.secondaryLabelStyle!.fontFamilyFallback, AppType.fallback,
        reason: 'a selected Chinese chip label would fall back to whatever '
            'face the platform picked');
  });

  testWidgets('a ChoiceChip in Chinese inherits that chain', (t) async {
    const label = '奖励';
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Center(
          child: ChoiceChip(
            label: const Text(label),
            selected: false,
            onSelected: (_) {},
          ),
        ),
      ),
    ));
    await t.pump();
    final paragraph = t.renderObject<RenderParagraph>(find.text(label));
    expect(paragraph.text.style?.fontFamilyFallback, AppType.fallback,
        reason: 'the chip label resolved without the app CJK chain, so on a '
            'device the three caption size chips paint in the platform face');
  });
}
