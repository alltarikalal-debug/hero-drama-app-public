// The genre results sort strip: the tallest chip's ink has to be inside the
// strip's box, at 100% and 200%, in both languages.
//
// D18, as measured: the strip was 4.6.h (26 dp on a 320 phone), the chips were
// squeezed to it, and the labels ink to 29 dp, so "Catalogue" ran 12 dp past
// the strip's bottom in English.
//
// The acceptance, after Main's ruling of Dec 7: a strip scrolls horizontally,
// so the screen-edge bound does not apply on the scroll axis - ink past the
// right edge is the strip continuing, not a label running off a screen. What is
// asserted instead: the first chip starts inside the strip's left bound, every
// label's ink is inside its own chip on the cross axis, no word is wider than
// the chip that holds it, and every chip sits inside the strip's own vertical
// bounds. At 100% and 200%, both languages.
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

  // Main's ruling, Dec 7: for a horizontally scrollable strip the screen-edge
  // bound does not apply on the scroll axis. Ink past the right edge is the
  // strip continuing, not a label running off a screen. What is asserted is
  // where a label can actually be cut: against its own chip on the cross axis,
  // inside a word, and the strip's own vertical bounds.
  final strip = t.getRect(stripFinder);

  // 1. The first chip starts inside the strip's left bound. Scrolled to the
  //    start, nothing is half-hidden under the left edge.
  final first = find.text(labels.first);
  expect(first, findsOneWidget,
      reason: '"${labels.first}" is not built at $tag, so the strip does not '
          'start where it says it does');
  final firstRect = t.getRect(first);
  expect(firstRect.left, greaterThanOrEqualTo(strip.left - 0.5),
      reason: 'the first chip "${labels.first}" starts outside the strip at '
          '$tag: $firstRect against $strip');

  for (final text in labels) {
    await t.dragUntilVisible(find.text(text), scrollable, const Offset(-80, 0));
    await t.pump();

    final finder = find.text(text);
    expect(finder, findsOneWidget,
        reason: '"$text" is in the strip\'s own list and never rendered at $tag');

    final e = finder.evaluate().single;
    final rp = e.renderObject;
    expect(rp, isA<RenderParagraph>(),
        reason: '"$text" is not a paragraph at $tag, so its ink cannot be read');
    final para = rp as RenderParagraph;
    final style = para.text.style ?? const TextStyle();
    final scaler = MediaQuery.of(e).textScaler;

    // 2. Ink against its own box, on the cross axis. A paragraph's box is
    //    clamped to its parent, so a box comparison reports "inside" for ink
    //    painting outside it; the glyph boxes are where the ink really is.
    final plain = para.text.toPlainText();
    final boxes = para.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: plain.length));
    expect(boxes, isNotEmpty, reason: '"$text" paints no glyphs at $tag');
    var ink = boxes.first.toRect();
    for (final b in boxes.skip(1)) {
      ink = ink.expandToInclude(b.toRect());
    }
    expect(ink.top, greaterThanOrEqualTo(-0.5),
        reason: '"$text" paints ${ink.top} above its own chip at $tag');
    expect(ink.bottom, lessThanOrEqualTo(para.size.height + 0.5),
        reason: '"$text" paints to ${ink.bottom} in a ${para.size.height} px '
            'chip at $tag: the label is cut');
    // ... and the chip itself is inside the strip vertically.
    final rect = t.getRect(finder);
    expect(rect.top, greaterThanOrEqualTo(strip.top - 0.5),
        reason: '"$text" starts above the strip at $tag: $rect against $strip');
    expect(rect.bottom, lessThanOrEqualTo(strip.bottom + 0.5),
        reason: '"$text" runs past the bottom of the strip at $tag: '
            '$rect against $strip');

    // 3. Nothing cut inside a word. A word wider than the chip's content box
    //    has nowhere to go and is painted in pieces; wrapping cannot save it.
    final maxWidth = para.constraints.maxWidth;
    if (maxWidth.isFinite) {
      for (final word in plain.split(' ')) {
        if (word.trim().isEmpty) continue;
        final painter = TextPainter(
          text: TextSpan(text: word, style: style),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        final w = painter.width;
        painter.dispose();
        expect(w, lessThanOrEqualTo(maxWidth + 0.5),
            reason: '"$word" of "$text" is $w px wide in a $maxWidth px chip '
                'at $tag: it is broken in half');
      }
    }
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
          // The chip labels come from the tree now, not from the global, so
          // the anchor text is asked for in the language this cell mounts.
          HeroConfig.searchSorts
              .map((k) => HeroConfig.searchSortLabel(k, localeName: code))
              .toList(),
        );
      });
    }
  }
}
