// The last onboarding page has to fit, and Next has to be on the screen.
//
// At 320x568 and 200% the bottom block - page indicators, the primary button
// and the legal line that appears on the last page - was taller than the space
// left under the pages. The column overflowed at the bottom, Next sat half off
// the screen and its label was cut to "Nex". The pages themselves overflowed
// too: their copy was in a Column with no scroll.
//
// The fix is not a shrink: the pages scroll, the bottom block is capped and
// scrolls inside the cap, and the button takes a minimum height instead of a
// fixed one. What this asserts at 320x568, en and zh, 100% and 200%:
//   1. nothing overflows (no "overflowed by" from the framework);
//   2. the primary button is fully on the screen, on the first page and on the
//      last;
//   3. the button's label is not clipped by its own box;
//   4. at 100% neither the pages nor the bottom block scroll, so the base
//      layout did not move.
//
// It fails on the pre-fix tree at (1) and (2) on the last page.
//
// Fonts: this harness registers the weight families google_fonts asks for, as
// every harness here that reports a size does. A single 'Inter' family lays the
// text out in a fallback face and has produced three false alarms in this work.
import 'dart:io';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/onboarding/shared/onboarding_common_widgets.dart';
import 'package:drama_now/presentation/onboarding/variants/onboarding_variants.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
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

const _size = Size(320, 568);

Future<void> _mount(WidgetTester t, String code, double scale) async {
  t.view.physicalSize = _size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MaterialApp(
      locale: Locale(code),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: const Onboarding1Scaffold(),
    ),
  ));
  await t.pump();
}

/// The button's label, and whether its own box clipped it.
String? _labelClipped(WidgetTester t) {
  final text = find.descendant(
      of: find.byType(OnboardingActionButton), matching: find.byType(Text));
  for (final e in text.evaluate()) {
    final w = e.widget as Text;
    final rp = e.renderObject;
    if (rp is! RenderParagraph) continue;
    if (!rp.constraints.maxWidth.isFinite) continue;
    final style = rp.text.style ?? const TextStyle();
    final painter = TextPainter(
      text: TextSpan(text: w.data ?? '', style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.of(e).textScaler,
    )..layout(maxWidth: rp.constraints.maxWidth);
    final needed = painter.height;
    painter.dispose();
    if (rp.size.height + 0.6 < needed) {
      return '"${w.data}" paints $needed px in a ${rp.size.height} px box';
    }
  }
  return null;
}

void main() {
  setUpAll(_loadFonts);

  for (final code in ['en', 'zh']) {
    for (final scale in [1.0, 2.0]) {
      final tag = '320x568 $code at ${(scale * 100).round()}%';

      testWidgets('$tag: Next is on the screen and its label is whole',
          (t) async {
        final errors = <String>[];
        final old = FlutterError.onError;
        FlutterError.onError = (d) => errors.add(d.toString());
        addTearDown(() => FlutterError.onError = old);

        await _mount(t, code, scale);

        void checkPage(String where) {
          final button = t.getRect(find.byType(OnboardingActionButton));
          expect(button.top, greaterThanOrEqualTo(0.0),
              reason: 'Next starts above the screen on $where: $button');
          expect(button.bottom, lessThanOrEqualTo(_size.height + 0.5),
              reason: 'Next runs off the bottom of the screen on $where: '
                  '$button');
          expect(_labelClipped(t), isNull,
              reason: 'the Next label is cut on $where: ${_labelClipped(t)}');
        }

        checkPage('the first page');

        // Walk to the last page: it is the one that also carries the legal
        // line, so it is the tallest bottom block in the flow.
        final button = find.byType(OnboardingActionButton);
        var taps = 0;
        while (taps < 8) {
          final before = t.getRect(button).top;
          await t.tap(button, warnIfMissed: false);
          await t.pump();
          await t.pump(const Duration(milliseconds: 400));
          if (t.getRect(button).top == before) break;
          taps++;
        }
        checkPage('the last page');

        // 4. At 100% neither the pages nor the bottom block scroll.
        if (scale <= 1.4) {
          // Only the vertical block. The onboarding carousel is a Scrollable
          // too, and its extent is the page count: the assertion that used to
          // sit here was measuring the carousel, not the block, which is why it
          // reported a margin of -960 on a 320 dp screen.
          for (final state in t
              .stateList<ScrollableState>(find.byType(Scrollable))
              .where((s) => s.position.axis == Axis.vertical)) {
            // The margin, not just the verdict: a block that clears its
            // viewport by 0.1 dp passes and then fails on the next 1 dp change,
            // so the number goes on the record.
            final viewport = state.position.viewportDimension;
            final content = viewport + state.position.maxScrollExtent;
            // ignore: avoid_print
            print('ONBOARD FIT $tag: content ${content.toStringAsFixed(2)} '
                'viewport ${viewport.toStringAsFixed(2)} '
                'margin ${(viewport - content).toStringAsFixed(2)}');
            expect(state.position.maxScrollExtent, lessThan(0.5),
                reason: 'a scrollable appeared at 100%: the base layout moved');
          }
        }

        final overflow = errors
            .where((e) => e.contains('overflowed by'))
            .map((e) => e.split('\n').first)
            .toList();
        expect(overflow, isEmpty,
            reason: 'the screen overflows at $tag: ${overflow.join(' | ')}');
      });
    }
  }
}
