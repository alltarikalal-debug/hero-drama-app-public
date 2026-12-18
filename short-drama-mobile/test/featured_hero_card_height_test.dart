// The hero card's height must cover its own column at every text scale.
//
// The card's height is set by its caller (discover_content.dart), so the card
// cannot grow from inside: at 200% the bottom-anchored column needed 207.3 dp
// against the 166.4 dp the strip gave it, and its title was cut at the card's
// top edge by 34.1 dp. FeaturedHeroCard.requiredHeight is that need, measured
// from the styles the column paints with, and the strip takes max(26.h, it).
//
// This test pins the number against the column the card actually lays out, not
// against a table: the column's own rect is the witness.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/widgets/featured_hero_card.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

const _size = Size(360, 640);
const _title = "I Returned with the Wolf King's Twins";

SeriesModel _series() => const SeriesModel(
      id: 's1',
      slug: 'wolf-king-twins',
      title: _title,
      tagline: 'Revenge, twice over',
      viewCount: 0,
      isNew: true,
    );

Future<void> _mount(WidgetTester t, double scale,
    {Size size = _size, String locale = 'en'}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
      child: MaterialApp(
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.darkTheme,
        // The card gets the height the strip would give it, and plenty of room
        // below: if the column needs more than that, its rect shows it.
        home: Builder(
          builder: (ctx) => Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: size.width,
              // The strip's own rule: 26.h unless the card needs more.
              height: _stripHeight(ctx),
              child: FeaturedHeroCard(series: _series(), onTap: () {}),
            ),
          ),
        ),
      ),
    ),
  ));
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// discover_content.dart's rule, so the test mounts the card the way the app
/// hands it a height.
double _stripHeight(BuildContext ctx) {
  final need = FeaturedHeroCard.requiredHeight(ctx,
      series: _series(), width: MediaQuery.sizeOf(ctx).width - 3.w);
  return need > 26.h ? need : 26.h;
}

double _columnHeight(WidgetTester t) => t
    .getRect(find
        .descendant(
            of: find.byType(FeaturedHeroCard), matching: find.byType(Column))
        .first)
    .height;

double _required(WidgetTester t) {
  final ctx = t.element(find.byType(FeaturedHeroCard));
  return FeaturedHeroCard.requiredHeight(ctx,
      series: _series(), width: MediaQuery.sizeOf(ctx).width - 3.w);
}

void main() {
  setUpAll(loadRenderFonts);

  testWidgets('200%: the card is handed the height its column needs', (t) async {
    await _mount(t, 2.0);
    final column = _columnHeight(t);
    final card = t.getRect(find.byType(FeaturedHeroCard));
    // The column sits 2.h above the card's bottom edge.
    expect(column + 2.h, lessThanOrEqualTo(card.height + 0.5),
        reason: 'the column is ${column + 2.h} high and the card is '
            '${card.height}: the column is cut at the card edge');
    expect(card.height, greaterThan(26.h),
        reason: 'the card did not grow past 26.h at 200%');
  });

  // The zh cell the design lane found: a Latin title through the Chinese
  // interface wraps further than two lines, and the two-line cap cut it.
  //
  // This harness is not the witness for whether the title is whole in zh. Its
  // face is the CJK stand-in, and in it the title needs six lines where the
  // design lane's frames need three at a comparable width - a fallback face,
  // not the app's. So what is pinned here is the code path: the cap rises to
  // four above 1.5, the card grows to hold those four lines, and the column
  // still fits. Whether four is enough is the design lane's frame to answer.
  for (final size in const [Size(320, 568), Size(360, 640)]) {
    testWidgets('zh at ${size.width.toInt()}x${size.height.toInt()} 200%: the '
        'cap rises to four and the card holds them', (t) async {
      await _mount(t, 2.0, size: size, locale: 'zh');
      final f = find.text(_title);
      expect(f, findsOneWidget);
      final para = f.evaluate().first.renderObject as RenderParagraph;
      final lines = (para.size.height / para.preferredLineHeight).round();
      expect(lines, 4,
          reason: 'the cap above 1.5 is not four lines at '
              '${size.width.toInt()} zh 200%: the title used $lines');
      final column = _columnHeight(t);
      final card = t.getRect(find.byType(FeaturedHeroCard));
      expect(column + 2.h, lessThanOrEqualTo(card.height + 0.5),
          reason: 'the card no longer fits its column once the title takes '
              'the lines it needs');
      expect(card.height, greaterThan(26.h),
          reason: 'the strip did not grow for the extra lines');
    });
  }

  testWidgets('100%: the strip height is still exactly 26.h', (t) async {
    await _mount(t, 1.0);
    final required = _required(t);
    expect(required, lessThanOrEqualTo(26.h),
        reason: 'the computed need at 100% is $required, above 26.h, so the '
            'shipped strip height would move');
    final card = t.getRect(find.byType(FeaturedHeroCard));
    expect(card.height, closeTo(26.h, 0.01),
        reason: 'the card is ${card.height} high at 100%, not 26.h');
  });

  // The mark and the title must not share the card's top band at large text.
  //
  // Above 1.5 the column is as tall as the card, so its title reaches the card's
  // top edge and a mark anchored at 1.h lands on the first glyph: the design
  // lane measured 25.1 dp of overlap at 320 and 28.3 at 360 in the app's own
  // faces. The mark now takes its own row above the title, so the two cannot
  // meet, and it keeps its size.
  for (final size in const [Size(320, 568), Size(360, 640)]) {
    for (final locale in const ['en', 'zh']) {
      testWidgets('the mark clears the title at ${size.width.toInt()} '
          '$locale 200%', (t) async {
        await _mount(t, 2.0, size: size, locale: locale);
        final logo = t.getRect(find.byKey(const ValueKey('poster-logo')));
        final title = t.getRect(find.text(_title));
        expect(logo.bottom, lessThanOrEqualTo(title.top + 0.01),
            reason: 'the mark overlaps the title by '
                '${(logo.bottom - title.top).toStringAsFixed(1)} dp at '
                '${size.width.toInt()} $locale 200%');
        // The mark is sized from 26.h, not from the card's grown height, so
        // this is the size it ships at - the same at 100% and 200%.
        final want = (size.height * 0.26 * 0.17).clamp(22.0, 34.0);
        expect(logo.height, closeTo(want, 0.01),
            reason: 'the mark is ${logo.height} at ${size.width.toInt()} '
                '200%, not the ${want.toStringAsFixed(1)} it ships at');
        final card = t.getRect(find.byType(FeaturedHeroCard));
        expect(logo.top, greaterThanOrEqualTo(card.top - 0.01),
            reason: 'the mark was pushed above the card');
      });
    }
  }

  // At the shipped scale nothing moves: the mark stays in the card's corner.
  testWidgets('100%: the mark stays in the card corner', (t) async {
    await _mount(t, 1.0);
    final logo = t.getRect(find.byKey(const ValueKey('poster-logo')));
    final card = t.getRect(find.byType(FeaturedHeroCard));
    expect(logo.top - card.top, closeTo(1.h, 0.01),
        reason: 'the mark is ${(logo.top - card.top).toStringAsFixed(2)} from '
            'the card top at 100%, not 1.h');
    expect(logo.left - card.left, closeTo(4.w, 0.01),
        reason: 'the mark is ${(logo.left - card.left).toStringAsFixed(2)} from '
            'the card left at 100%, not 4.w');
  });
}
