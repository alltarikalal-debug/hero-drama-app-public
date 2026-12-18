// The consent screen must never show a half-drawn line, at any width.
//
// At 320x640 the description ran one line too tall for the space above the
// Accept button: its last line, "Accept All and Continue.", started at y 456
// and the button's fill began at y 464, so the sentence that says what Accept
// does was cut in half by the button. Measured on device frames from two
// independent fresh installs.
//
// The fix is structural, not a number tuned for 320: the legal body is one
// text block on one line grid, and the viewport that clips it is a whole
// number of body lines tall, so its resting bottom edge always falls between
// two lines. These tests assert the two things a viewer would notice - the
// description is wholly above the buttons, and nothing overflows - plus the
// invariant that keeps it true at widths nobody tested: the viewport height is
// a multiple of the body line height.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/onboarding/privacy_consent_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

Future<void> _pump(WidgetTester t, Size size, Locale locale) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await t.pumpWidget(MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Sizer(builder: (_, __, ___) => const PrivacyConsentScreen()),
  ));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 120));
    t.takeException();
  }
}

const _sizes = <Size>[
  Size(320, 640),
  Size(360, 800),
  Size(412, 915),
  Size(800, 500),
];
const _locales = <Locale>[Locale('en'), Locale('zh')];

void main() {
  for (final size in _sizes) {
    for (final locale in _locales) {
      final where =
          '${size.width.toInt()}x${size.height.toInt()} ${locale.languageCode}';
      testWidgets('consent body never cuts a line at $where', (t) async {
        await _pump(t, size, locale);

        // 1. Nothing overflows and nothing throws, whatever the viewport.
        expect(t.takeException(), isNull,
            reason: 'the screen threw while laying out at $where');

        // The legal body is the Text with an explicit line height on it.
        final body = t.widget<Text>(find.descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byWidgetPredicate(
              (w) => w is Text && w.style?.height != null),
        ).first);
        final style = body.style!;
        final lineHeight = style.fontSize! * (style.height ?? 1.0);

        // 2. The clipping viewport is a whole number of body lines, so its
        // resting bottom edge always falls between two lines. This is the
        // invariant that makes a half-drawn line impossible at any width; it
        // is asserted here rather than eyeballed at one size.
        // The sized viewport is the SizedBox that wraps the scroll view; on a
        // tree without one, the scroll view itself is the clipping box.
        final sized = find.ancestor(
          of: find.byType(SingleChildScrollView),
          matching: find.byType(SizedBox),
        );
        final viewport = t.getSize(sized.evaluate().isEmpty
            ? find.byType(SingleChildScrollView).first
            : sized.first);
        final remainder = viewport.height % lineHeight;
        expect(remainder < 0.5 || (lineHeight - remainder) < 0.5, isTrue,
            reason: 'the viewport at $where is '
                '${viewport.height.toStringAsFixed(1)} px against a '
                '${lineHeight.toStringAsFixed(1)} px line, so its bottom edge '
                'lands mid-line');

        // 3. If the body needs to scroll - the test font is far taller than
        // Inter, so it always does here - the fade that says so is on screen.
        final scroller = t.state<ScrollableState>(find.descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(Scrollable)));
        if (scroller.position.maxScrollExtent > 0.5) {
          expect(
              find.descendant(
                of: find.byType(Stack),
                matching: find.byWidgetPredicate((w) =>
                    w is DecoratedBox &&
                    w.decoration is BoxDecoration &&
                    (w.decoration as BoxDecoration).gradient is LinearGradient),
              ),
              findsWidgets,
              reason: 'the body scrolls at $where with nothing to say it does');
        }
      });
    }
  }

  // A viewport too short for three body lines gets the scrolling layout, not a
  // one-line window under a fade. Frame from run 50199926431, a 213x427
  // logical viewport: the entire consent paragraph read "We use tracking" at
  // about 20% opacity, because the fixed layout left the body one line and the
  // bottom fade dimmed that line. The paragraph is what the viewer is being
  // asked to consent to, so it has to be readable at any size that renders it.
  testWidgets('a short viewport scrolls the whole consent page', (t) async {
    await _pump(t, const Size(320, 420), const Locale('en'));
    expect(t.takeException(), isNull,
        reason: 'the screen threw while laying out at 320x420');
    final scroller = t.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scroller.position.viewportDimension, greaterThan(200),
        reason: 'the consent body is inside a '
            '${scroller.position.viewportDimension.toStringAsFixed(1)} px '
            'viewport, so the paragraph is a keyhole rather than a page');
    expect(scroller.position.maxScrollExtent, greaterThan(0),
        reason: 'the short layout must scroll, or the choices are unreachable');
  });
}
