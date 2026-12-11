// Large-text reachability for the privacy consent screen.
//
// At 200% the three choices no longer fit under the body. Before this test the
// screen had no scrollable around them: the column overflowed and Refuse and
// Customize sat below the fold with nothing able to bring them into reach.
// Above 1.5 the whole screen scrolls as one block, so every choice can be
// scrolled to and hit. At 100% the layout is the one that was there before.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/onboarding/privacy_consent_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

const _accept = ValueKey('consent_accept');
const _refuse = ValueKey('consent_refuse');
const _customize = ValueKey('consent_customize');

void main() {
  setUpAll(loadRenderFonts);

  Future<void> mount(WidgetTester t, Size size, double scale, String loc) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    await t.pumpWidget(Sizer(
      builder: (_, __, ___) => MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          locale: Locale(loc),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const PrivacyConsentScreen(),
        ),
      ),
    ));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  /// The choice's centre resolves to the choice itself: nothing covers it and
  /// it is inside the screen, so a finger lands on it.
  void expectTappable(WidgetTester t, Key key, Size size) {
    final finder = find.byKey(key);
    expect(finder, findsOneWidget, reason: '$key is not on screen');
    final rect = t.getRect(finder);
    expect(rect.top, greaterThanOrEqualTo(-0.5), reason: '$key starts off screen');
    expect(rect.bottom, lessThanOrEqualTo(size.height + 0.5),
        reason: '$key runs off the bottom');
    final target = finder.evaluate().first.renderObject!;
    final hit = t.hitTestOnBinding(rect.center);
    expect(hit.path.any((e) => e.target == target), isTrue,
        reason: '$key is on screen but not hit at its centre');
  }

  for (final size in const [Size(320, 568), Size(320, 640)]) {
    for (final loc in const ['en', 'zh']) {
      testWidgets('choices reachable at ${size.width.toInt()}x${size.height.toInt()} '
          '@200% $loc', (t) async {
        await mount(t, size, 2.0, loc);
        // One scroll region for the whole screen at large text: the choices
        // sit inside it, not under it.
        expect(find.byType(Scrollable), findsOneWidget,
            reason: 'the screen does not scroll as one block');
        for (final key in const [_accept, _refuse, _customize]) {
          expect(
              find.descendant(
                  of: find.byType(Scrollable), matching: find.byKey(key)),
              findsOneWidget,
              reason: '$key is outside the screen scroll region');
        }
        final scrollable = find.byType(Scrollable).first;
        for (final key in const [_accept, _refuse, _customize]) {
          await t.scrollUntilVisible(find.byKey(key), 120, scrollable: scrollable);
          await t.pump();
          expectTappable(t, key, size);
        }
      });

      testWidgets('100% unchanged at ${size.width.toInt()}x${size.height.toInt()} $loc',
          (t) async {
        await mount(t, size, 1.0, loc);
        // The body still has its own viewport and the choices are on screen
        // without scrolling: the column layout, not the scrolling page.
        expect(find.byType(SingleChildScrollView), findsOneWidget);
        for (final key in const [_accept, _refuse, _customize]) {
          expect(
              find.descendant(
                  of: find.byType(Scrollable), matching: find.byKey(key)),
              findsNothing,
              reason: '$key moved into a scroll region at 100%');
        }
        expectTappable(t, _accept, size);
        expectTappable(t, _refuse, size);
        expectTappable(t, _customize, size);
      });
    }
  }
}
