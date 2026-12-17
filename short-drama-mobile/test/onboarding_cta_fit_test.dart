// Items 133/134/135/C7: every call-to-action in the first-launch chain.
//
// Each of these buttons took its height from a fraction of screen height
// (6.2.h, 7.h, 6.h, 6.5.h) while its content is fixed pixels. On a 320x568
// screen the fraction is 35 to 40 px, which is less than the label plus the
// button's own vertical padding, so the label and the chevron were sliced by
// the button's edge on the first screen a new viewer sees.
//
// These tests mount each screen at the three smallest real sizes in both
// languages and require: the label's box sits inside the button's box, and the
// button sits inside the viewport without scrolling.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/onboarding/getting_started_screen.dart';
import 'package:drama_now/presentation/onboarding/interest_picker_screen.dart';
import 'package:drama_now/presentation/onboarding/privacy_consent_screen.dart';
import 'package:drama_now/presentation/onboarding/privacy_settings_screen.dart';
import 'package:drama_now/models/drama/catalogue_facets.dart';
import 'package:drama_now/models/drama/genre_model.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

const _sizes = <Size>[
  Size(320, 568),
  Size(320, 640),
  Size(412, 733),
];
const _locales = <Locale>[Locale('en'), Locale('zh')];

const _facets = CatalogueFacets(
  countries: ['en'],
  years: ['2025'],
  genres: [GenreModel(id: 'genre-romance', slug: 'romance', name: 'Romance')],
);

Future<void> _pump(WidgetTester t, Widget screen, Size size, Locale locale) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MaterialApp(
      // The app's own theme: the button padding and label style that clip the
      // labels on a device live in here, so a test without it measures a
      // different button.
      theme: AppTheme.lightTheme,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: screen,
    ),
  ));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 120));
    t.takeException();
  }
}

/// The label is inside the button's box, and the button is inside the screen.
void _expectFits(WidgetTester t, String keyName, Size size, Locale locale) {
  final where = '$keyName at ${size.width.toInt()}x${size.height.toInt()} ${locale.languageCode}';
  final button = find.byKey(ValueKey(keyName));
  expect(button, findsOneWidget, reason: 'missing $where');
  final b = t.getRect(button);
  // The clip happens inside the button: the label is centred in the button's
  // *content box*, which is the button's height minus its own vertical
  // padding. Comparing against the button's outer box hides it, so the box
  // the label actually has to live in is computed here from the button's
  // resolved padding.
  // The real padding, read off the widget tree: the button's own style may be
  // silent about it and the theme supplies it, so resolving the style alone
  // measures a different box than the one the label is laid out in.
  final inner = t
      .widgetList<Padding>(find.descendant(of: button, matching: find.byType(Padding)))
      .map((p) => p.padding)
      .whereType<EdgeInsets>()
      .where((e) => e.vertical > 0);
  final pad = inner.isEmpty ? EdgeInsets.zero : inner.first;
  final content = Rect.fromLTRB(
      b.left + pad.left, b.top + pad.top, b.right - pad.right, b.bottom - pad.bottom);
  expect(content.height, greaterThan(0), reason: 'no content box, $where');
  final labels = find.descendant(of: button, matching: find.byType(Text));
  expect(labels, findsAtLeastNWidgets(1), reason: 'no label in $where');
  // The label's *drawn* size cannot be used here: a Text inside a box too
  // short for it is laid out at the box's height and the extra line is simply
  // painted outside, so its reported size equals the box and the clip is
  // invisible. The label's natural height, measured from its own style and the
  // ambient text scaler, is what has to fit.
  final ctx = t.element(button);
  final scaler = MediaQuery.textScalerOf(ctx);
  final textDirection = Directionality.of(ctx);
  for (final l in labels.evaluate()) {
    final widget = l.widget as Text;
    final style = widget.style ??
        DefaultTextStyle.of(l).style;
    final painter = TextPainter(
      text: TextSpan(text: widget.data ?? '', style: style),
      textDirection: textDirection,
      textScaler: scaler,
      maxLines: widget.maxLines,
    )..layout(maxWidth: content.width);
    expect(content.height, greaterThanOrEqualTo(painter.height - 0.05),
        reason: 'label needs ${painter.height.toStringAsFixed(1)} but the '
            'content box is ${content.height.toStringAsFixed(1)} '
            '(button ${b.height.toStringAsFixed(1)}, padding '
            '${pad.vertical.toStringAsFixed(1)}), $where');
  }
  expect(b.bottom, lessThanOrEqualTo(size.height + 0.5),
      reason: 'button below the fold, $where');
  expect(b.top, greaterThanOrEqualTo(-0.5), reason: 'button above the screen, $where');
}

void main() {
  for (final size in _sizes) {
    for (final locale in _locales) {
      testWidgets('Get Started fits and keeps a gap from the headline '
          '(${size.width.toInt()}x${size.height.toInt()} ${locale.languageCode})',
          (t) async {
        await _pump(t, const GettingStartedScreen(), size, locale);
        _expectFits(t, 'get_started', size, locale);
        final headline = t.getRect(find.byType(Text).first);
        final button = t.getRect(find.byKey(const ValueKey('get_started')));
        expect(button.top - headline.bottom, greaterThanOrEqualTo(8),
            reason: 'headline abuts the button at '
                '${size.width.toInt()}x${size.height.toInt()} ${locale.languageCode}');
      });

      testWidgets('all three consent choices fit and are on screen '
          '(${size.width.toInt()}x${size.height.toInt()} ${locale.languageCode})',
          (t) async {
        await _pump(t, const PrivacyConsentScreen(), size, locale);
        for (final k in ['consent_accept', 'consent_refuse', 'consent_customize']) {
          _expectFits(t, k, size, locale);
        }
      });

      testWidgets('both privacy settings choices fit and are on screen '
          '(${size.width.toInt()}x${size.height.toInt()} ${locale.languageCode})',
          (t) async {
        await _pump(t, const PrivacySettingsScreen(), size, locale);
        for (final k in ['privacy_settings_deny', 'privacy_settings_accept']) {
          _expectFits(t, k, size, locale);
        }
      });

      testWidgets('interest picker Continue fits and is on screen '
          '(${size.width.toInt()}x${size.height.toInt()} ${locale.languageCode})',
          (t) async {
        await _pump(t, const InterestPickerScreen(facetsOverride: _facets), size, locale);
        _expectFits(t, 'interests_continue', size, locale);
      });
    }
  }
}
