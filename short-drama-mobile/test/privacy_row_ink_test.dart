// The consent row's two buttons must hold their own labels' ink.
//
// privacy_settings_screen.dart sized each button with a fixed height computed
// from the labels (rowH). At 200% in English that measurement came out 96 while
// the Deny Non-Essential label needed 136, so the last lines painted outside the
// button and past the bottom of the screen, with nothing to scroll to them.
//
// The comparison is glyph ink against the button's own box, not paragraph box
// against box: a paragraph's box is clamped to its parent, so a box comparison
// reports "inside" for ink that is painting outside. The ink here is the
// paragraph laid out unclamped at the label's own width, anchored at the label's
// real top - which is what a clipped box hides.
//
// This harness registers the weight-family names google_fonts asks for
// (Inter_regular, Inter_500 ... Inter_900) as well as the single Inter family.
// A harness that registers only Inter measures a fallback face at about 1.0 em
// advance, which is how a blank paywall and a phantom 472 px scroll extent were
// reported in one night.
import 'dart:io';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/onboarding/privacy_settings_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

const _families = <String, List<String>>{
  'Inter': [
    'assets/fonts/Inter-Regular.ttf',
    'assets/fonts/Inter-Medium.ttf',
    'assets/fonts/Inter-SemiBold.ttf',
    'assets/fonts/Inter-Bold.ttf',
    'assets/fonts/Inter-Light.ttf',
    'assets/fonts/Inter-ExtraBold.ttf',
    'assets/fonts/Inter-Black.ttf',
  ],
  'Noto Sans CJK SC': ['test/fixtures/fonts/CjkTestSubset.ttf'],
};

String? _variantOf(String path) {
  final file = path.split('/').last;
  final dash = file.indexOf('-');
  if (dash < 0) return null;
  const byFilePart = <String, String>{
    'Thin': '100',
    'ExtraLight': '200',
    'Light': '300',
    'Regular': 'regular',
    'Medium': '500',
    'SemiBold': '600',
    'Bold': '700',
    'ExtraBold': '800',
    'Black': '900',
  };
  return byFilePart[file.substring(dash + 1).replaceAll('.ttf', '')];
}

Future<void> _loadFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  for (final family in _families.entries) {
    final loader = FontLoader(family.key);
    for (final path in family.value) {
      final file = File(path);
      if (!file.existsSync()) continue;
      loader.addFont(
          Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await loader.load();
  }
  for (final family in _families.entries) {
    for (final path in family.value) {
      final file = File(path);
      final variant = _variantOf(path);
      if (!file.existsSync() || variant == null) continue;
      final loader = FontLoader('${family.key}_$variant')
        ..addFont(
            Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())));
      await loader.load();
    }
  }
}

Future<void> _mount(
    WidgetTester t, Size size, Locale locale, double scale) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MaterialApp(
      theme: AppTheme.darkTheme,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: const PrivacySettingsScreen(),
    ),
  ));
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 120));
    t.takeException();
  }
}

/// The ink bottom of the label inside [button], in screen coordinates.
double _inkBottom(WidgetTester t, Finder button) {
  final label = find.descendant(of: button, matching: find.byType(Text)).first;
  final widget = t.widget<Text>(label);
  final paragraph = t.renderObject<RenderParagraph>(label);
  final style = paragraph.text.style ?? const TextStyle();
  final scaler = MediaQuery.textScalerOf(t.element(button));
  final painter = TextPainter(
    text: TextSpan(text: widget.data, style: style),
    textAlign: widget.textAlign ?? TextAlign.start,
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout(maxWidth: paragraph.constraints.maxWidth);
  return t.getRect(label).top + painter.height;
}

void main() {
  setUpAll(_loadFonts);

  const sizes = <Size>[Size(320, 568), Size(360, 640)];

  for (final size in sizes) {
    final at = '${size.width.toInt()}x${size.height.toInt()}';
    for (final code in ['en', 'zh']) {
      testWidgets('$at $code at 200%: each label is inside its own button',
          (t) async {
        await _mount(t, size, Locale(code), 2.0);
        final deny = find.byKey(const ValueKey('privacy_settings_deny'));
        final accept = find.byKey(const ValueKey('privacy_settings_accept'));
        expect(deny, findsOneWidget);
        expect(accept, findsOneWidget);

        final denyRect = t.getRect(deny);
        final acceptRect = t.getRect(accept);
        final denyInk = _inkBottom(t, deny);
        final acceptInk = _inkBottom(t, accept);
        // ignore: avoid_print
        print('PRIVROW $at $code 200% deny box '
            '${denyRect.left.toStringAsFixed(1)},${denyRect.top.toStringAsFixed(1)} '
            '${denyRect.width.toStringAsFixed(1)}x${denyRect.height.toStringAsFixed(1)} '
            'inkBottom=${denyInk.toStringAsFixed(1)} | accept box '
            '${acceptRect.width.toStringAsFixed(1)}x${acceptRect.height.toStringAsFixed(1)} '
            'inkBottom=${acceptInk.toStringAsFixed(1)} | screen ${size.height}');

        expect(denyInk, lessThanOrEqualTo(denyRect.bottom + 0.5),
            reason: 'the Deny label paints ${(denyInk - denyRect.bottom).toStringAsFixed(1)} px '
                'below its own button at $at $code');
        expect(acceptInk, lessThanOrEqualTo(acceptRect.bottom + 0.5),
            reason: 'the Accept label paints outside its own button at $at $code');
        expect(denyInk, lessThanOrEqualTo(size.height + 0.5),
            reason: 'the Deny label runs past the bottom of the screen at $at $code');
        expect(acceptInk, lessThanOrEqualTo(size.height + 0.5));
        expect(denyRect.height, closeTo(acceptRect.height, 0.5),
            reason: 'the two buttons in one row must share a height: '
                '${denyRect.height} vs ${acceptRect.height}');
        expect(denyRect.bottom, lessThanOrEqualTo(size.height + 0.5));
      });

      testWidgets('$at $code at 100%: the row is unchanged', (t) async {
        await _mount(t, size, Locale(code), 1.0);
        final deny = find.byKey(const ValueKey('privacy_settings_deny'));
        final accept = find.byKey(const ValueKey('privacy_settings_accept'));
        final denyRect = t.getRect(deny);
        final acceptRect = t.getRect(accept);
        // ignore: avoid_print
        print('PRIVROW $at $code 100% deny '
            '${denyRect.left.toStringAsFixed(1)},${denyRect.top.toStringAsFixed(1)} '
            '${denyRect.width.toStringAsFixed(1)}x${denyRect.height.toStringAsFixed(1)} '
            '| accept ${acceptRect.width.toStringAsFixed(1)}x'
            '${acceptRect.height.toStringAsFixed(1)}');
        expect(denyRect.height, closeTo(acceptRect.height, 0.5));
        expect(_inkBottom(t, deny), lessThanOrEqualTo(denyRect.bottom + 0.5));
        expect(_inkBottom(t, accept), lessThanOrEqualTo(acceptRect.bottom + 0.5));
      });
    }
  }
}
