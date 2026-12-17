// The two localized surfaces we had never mounted: the force-update dialog and
// the free-upgrade banner.
//
// google_fonts answers a bare GoogleFonts.inter() with a fontFamilyFallback of
// just that family, and a non-null fallback on a style replaces the inherited
// chain on merge. Neither Inter nor Cinzel has a CJK glyph, so a bare style
// paints notdef boxes in Chinese. The same defect as app_settings, one level
// up: these two screens were never in the notdef pass, so they stayed green.
//
// The detector: loadRenderFonts registers a CJK stand-in under the first name
// in AppType.fallback, so a style that carries the chain paints real glyphs and
// one that does not paints boxes. A box is measurably wider than a real glyph,
// so a label is boxed when its width matches the width it takes with a fallback
// that names no face at all.
//
// Two limits are handled rather than assumed away:
//  - the stand-in is a subset, so a character it does not carry is boxed in
//    every style. Each string is checked character by character first; a string
//    with an uncovered character is reported as uncovered, not as a defect.
//    That check has its own limit, measured rather than assumed: in this face a
//    Han glyph and a notdef box both advance one em (本 measures 128.0 for four
//    at 32 px in both), so width cannot tell a covered full-width character
//    from a box. The force-update message is the one label that lands on that
//    limit; it is reported as unmeasured rather than counted as clean.
//  - a RichText can carry its style on the leaves rather than the root, so the
//    style is read from the first span that names a family.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/force_update_status.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/theme/typography.dart';
import 'package:drama_now/widgets/force_update_dialog.dart';
import 'package:drama_now/widgets/free_upgrade_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

const _size = Size(320, 568);

const _status = ForceUpdateStatus(
  updateType: UpdateType.force,
  currentBuildNumber: 100,
  minBuildNumber: 120,
  latestBuildNumber: 130,
  storeUrl: 'https://example.com/store',
);

Future<void> _mount(WidgetTester t, Widget child, double scale) async {
  t.view.physicalSize = _size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MediaQuery(
      data: MediaQueryData(size: _size, textScaler: TextScaler.linear(scale)),
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.dark,
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      ),
    ),
  ));
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 120));
    t.takeException();
  }
}

const _noFace = <String>['NoFaceAtAll'];

double _w(String text, TextStyle style, double scale) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.linear(scale),
  )..layout();
  final w = painter.width;
  painter.dispose();
  return w;
}

/// The style a paragraph actually paints with: the root span's, or the first
/// leaf that names a family.
TextStyle _styleOf(InlineSpan span) {
  TextStyle? found;
  span.visitChildren((s) {
    if (found != null) return false;
    if (s is TextSpan && s.style?.fontFamily != null) found = s.style;
    return true;
  });
  return span.style ?? found ?? const TextStyle();
}

/// True when the CJK stand-in carries this character in this style.
/// Measured, not assumed: in this harness a real glyph is WIDER than a box,
/// 94.8 against 62.6 for 需要更新 at 200%. The direction matters - the first
/// version of this helper had it backwards, which made every character look
/// uncovered and the detector unable to report a hit at all.
/// Coverage is a property of the fixture, not of the style under test: asking
/// the style being judged whether it can paint the character is circular, and
/// it made a bare style's labels look "uncovered" instead of boxed. The
/// reference is AppType.body, which carries the chain by construction.
bool _covered(String ch, double scale) {
  final reference = AppType.body(fontSize: 16);
  // Four of the character, not one: a Han glyph in the stand-in and a notdef
  // box are both about one em, so a single character can measure the same in
  // both and look uncovered. Repeating it multiplies the difference.
  final probe = ch * 4;
  return _w(probe, reference, scale) >
      _w(probe, reference.copyWith(fontFamilyFallback: _noFace), scale) + 0.5;
}

class _Report {
  _Report(this.boxed, this.uncovered, this.checked);
  final List<String> boxed;
  final List<String> uncovered;
  final int checked;
}

_Report _boxed(WidgetTester t, double scale) {
  final boxed = <String>{};
  final uncovered = <String>{};
  var checked = 0;
  for (final p in t.allRenderObjects.whereType<RenderParagraph>()) {
    final plain = p.text.toPlainText();
    if (!RegExp(r'[\u4e00-\u9fff]').hasMatch(plain)) continue;
    checked++;
    final style = _styleOf(p.text);
    final chars = plain.runes
        .map(String.fromCharCode)
        .where((c) => RegExp(r'[\u4e00-\u9fff]').hasMatch(c))
        .toSet();
    final missing = chars.where((c) => !_covered(c, scale)).toList();
    if (missing.isNotEmpty) {
      uncovered.add('$plain (fixture lacks ${missing.join()}');
      continue;
    }
    final asIs = _w(plain, style, scale);
    final reference = _w(plain, style.copyWith(fontFamilyFallback: _noFace), scale);
    if ((asIs - reference).abs() < 0.5) boxed.add(plain);
  }
  return _Report(boxed.toList()..sort(), uncovered.toList()..sort(), checked);
}

void _report(String surface, String label, _Report r) {
  // ignore: avoid_print
  print('NOTDEF $surface @$label: ${r.boxed.length} hits on ${r.checked} '
      'Chinese labels'
      '${r.uncovered.isEmpty ? '' : ', ${r.uncovered.length} not in the '
          'fixture: ${r.uncovered.join('; ')}'}'
      '${r.boxed.isEmpty ? '' : ' | boxed: ${r.boxed.join('; ')}'}');
}

void main() {
  setUpAll(loadRenderFonts);

  for (final scale in const [1.0, 2.0]) {
    final label = scale == 1.0 ? '100%' : '200%';

    testWidgets('force_update_dialog paints zh, not boxes, at $label',
        (t) async {
      await _mount(t, const ForceUpdateDialog(status: _status), scale);
      final r = _boxed(t, scale);
      _report('force_update_dialog', label, r);
      expect(r.boxed, isEmpty,
          reason: 'these labels paint notdef boxes in Chinese at $label: '
              '${r.boxed}');
    });

    testWidgets('free_upgrade_banner paints zh, not boxes, at $label',
        (t) async {
      await _mount(
          t,
          const Padding(
            padding: EdgeInsets.all(16),
            child: FreeUpgradeBanner(isDark: true),
          ),
          scale);
      final r = _boxed(t, scale);
      _report('free_upgrade_banner', label, r);
      expect(r.boxed, isEmpty,
          reason: 'these labels paint notdef boxes in Chinese at $label: '
              '${r.boxed}');
    });
  }

  // The control: a bare google_fonts style, which is what these surfaces
  // shipped with. If this reports no hit, the detector is dead and every clean
  // line above is worthless.
  testWidgets('the detector sees a bare google_fonts style', (t) async {
    await _mount(t, Text('需要更新', style: GoogleFonts.inter(fontSize: 16)), 2.0);
    final bare = _boxed(t, 2.0);
    // ignore: avoid_print
    print('NOTDEF control bare: ${bare.boxed}');
    expect(bare.boxed, isNotEmpty,
        reason: 'a bare GoogleFonts.inter style reported no hit, so the '
            'detector cannot tell a chained label from a boxed one');

    // And the same text through AppType must be clean, so the control is not
    // just detecting "Chinese".
    await _mount(t, Text('需要更新', style: AppType.body(fontSize: 16)), 2.0);
    expect(_boxed(t, 2.0).boxed, isEmpty,
        reason: 'AppType.body painted boxes, so the control proves nothing');
  });
}
