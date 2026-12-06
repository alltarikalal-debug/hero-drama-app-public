// The genre results sort strip: the tallest chip's ink has to be inside the
// strip's box, at 100% and 200%, in both languages.
//
// D18, as measured: the strip was 4.6.h (26 dp on a 320 phone), the chips were
// squeezed to it, and the labels ink to 29 dp, so "Catalogue" ran 12 dp past
// the strip's bottom in English and the fourth Chinese chip sat at x=301, past
// the right edge.
//
// This is the acceptance Main defined for the whole strip class: the tallest
// label's ink box inside the strip's box at 100% and 200%, both languages, and
// the 100% row height unchanged from what ships today.
//
// It is mounted directly, which is why the widget is public now: it was a
// private class inside discover_content.dart and no test could reach it, so
// nothing could verify it. The rename is a move - same builder, same copy,
// same call site.
//
// Fails on the pre-fix tree at 200%: the label rects end below the strip.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/presentation/drama/discover_content.dart';
import 'package:drama_now/presentation/drama/search_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

const _size = Size(320, 568);

Future<void> _mount(WidgetTester t, String code, double scale,
    {bool search = false}) async {
  t.view.physicalSize = _size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    child: Sizer(
      builder: (_, __, ___) => MediaQuery(
        data: MediaQueryData(size: _size, textScaler: TextScaler.linear(scale)),
        child: MaterialApp(
          locale: Locale(code),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
              body: search
                  ? const SearchSortChips()
                  : const DiscoverSortChips(genreId: 'drama')),
        ),
      ),
    ),
  ));
  await t.pump();
}

Future<void> _measureStrip(
  WidgetTester t,
  String tag,
  Finder stripFinder,
  List<String> labels,
) async {
  // The chips live in a horizontal ListView, so only the ones on screen are
  // built: a finder that walks the widget tree sees one or two of four and
  // reports a pass on a strip it never measured. Each label is scrolled into
  // view first, then measured on its own.
  final scrollable =
      find.descendant(of: stripFinder, matching: find.byType(Scrollable));
  expect(scrollable, findsOneWidget,
      reason: 'the strip has no scrollable of its own at $tag, so the chips '
          'past the right edge cannot be reached or measured');

  for (final text in labels) {
    await t.dragUntilVisible(find.text(text), scrollable, const Offset(-80, 0));
    await t.pump();

    final finder = find.text(text);
    expect(finder, findsOneWidget,
        reason: '"$text" is in the strip\'s own list and never rendered at $tag');

    final strip = t.getRect(stripFinder);
    final e = finder.evaluate().single;
    final rp = e.renderObject;
    if (rp is RenderParagraph && rp.constraints.maxWidth.isFinite) {
      // The paragraph's own answer to "did my text fit the box I was given",
      // which is what clipping inside a chip looks like.
      final style = rp.text.style ?? const TextStyle();
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.of(e).textScaler,
      )..layout(maxWidth: rp.constraints.maxWidth);
      final needed = painter.height;
      painter.dispose();
      expect(rp.size.height + 0.6, greaterThanOrEqualTo(needed),
          reason: '"$text" paints $needed px in a ${rp.size.height} px box at '
              '$tag');
    }

    final rect = t.getRect(finder);
    expect(rect.top, greaterThanOrEqualTo(strip.top - 0.5),
        reason: '"$text" starts above the strip at $tag: $rect against $strip');
    expect(rect.bottom, lessThanOrEqualTo(strip.bottom + 0.5),
        reason: '"$text" runs past the bottom of the strip at $tag: '
            '$rect against $strip');
    expect(rect.right, lessThanOrEqualTo(strip.right + 0.5),
        reason: '"$text" runs past the right edge of the strip at $tag: '
            '$rect against $strip');
  }
}

void main() {
  setUp(() => HeroConfig.apply(null));

  for (final code in ['en', 'zh']) {
    for (final scale in [1.0, 2.0]) {
      final tag = '320x568 $code at ${(scale * 100).round()}%';

      testWidgets('$tag: every sort chip label is inside the strip',
          (t) async {
        await _mount(t, code, scale);
        final l10n = lookupAppLocalizations(Locale(code));
        await _measureStrip(t, tag, find.byType(DiscoverSortChips), [
          l10n.sortCatalogue,
          l10n.sortMostWatched,
          l10n.sortNewest,
          l10n.sortShortest,
        ]);
      });

      testWidgets('$tag: every search sort chip label is inside the strip',
          (t) async {
        await _mount(t, code, scale, search: true);
        await _measureStrip(
          t,
          tag,
          find.byType(SearchSortChips),
          HeroConfig.searchSorts.map(HeroConfig.searchSortLabel).toList(),
        );
      });
    }
  }
}
