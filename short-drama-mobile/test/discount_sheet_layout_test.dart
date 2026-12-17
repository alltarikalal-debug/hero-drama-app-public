// The discount sheet's price block and feature list, measured at 200% text.
//
// Both pieces live in the discount dialog, which cannot be pumped to rest: it
// runs two repeating animations and a countdown, so a widget test that opens it
// is left with pending timers. They are public widgets in discount_offer.dart
// for exactly this reason, so the layout that shipped broken twice is measured
// directly instead of not at all.
//
// What the design lane measured on 642195d, and what these cases pin:
//   - the discounted price ellipsized to "$29..." at 200% in every case, on the
//     number the sheet exists to sell, because it shared a Row with the
//     struck-through yearly price;
//   - the feature list clipped its second line inside a fixed 19px slot with
//     nothing drawn, which no stripe and no error ever reports.
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/discount_offer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sizer/sizer.dart';

Widget _host(Widget child, {double scale = 2.0, double width = 360}) {
  return Sizer(builder: (context, _, __) {
    return MediaQuery(
      data: MediaQueryData(
        size: Size(width, 740),
        textScaler: TextScaler.linear(scale),
      ),
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Center(
            child: SizedBox(width: width - 32, child: child),
          ),
        ),
      ),
    );
  });
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('at 200% the discounted price is on its own line, not ellipsized',
      (t) async {
    const size = Size(360, 740);
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final failures = <Object>[];
    await t.pumpWidget(_host(const DiscountPriceSection(
      isDark: true,
      yearlyPriceString: r'$49.99',
      discountPriceString: r'$29.99',
    )));
    await t.pump();
    for (Object? e = t.takeException(); e != null; e = t.takeException()) {
      failures.add(e);
    }
    expect(failures, isEmpty, reason: 'the price block threw at 200%: $failures');

    // The stacked branch: the arrow points down, so the two prices are on
    // separate lines instead of competing for one.
    expect(find.byIcon(Icons.arrow_downward_rounded), findsOneWidget,
        reason: 'at 200% the prices must stack; the row branch is what '
            'ellipsized the discounted price');

    final price = find.byKey(const Key('discount_price'));
    expect(price, findsOneWidget);
    final rect = t.getRect(price);
    // The line count, not a pixel height: a height threshold is a guess about
    // the font's line box, and the first version of this case failed on 51px of
    // perfectly good single-line text. RenderParagraph has no
    // computeLineMetrics (that is TextPainter's), so the rendered truth is the
    // boxes the paragraph returns for its whole text: one distinct top means
    // one line.
    final paragraph = t.renderObject<RenderParagraph>(price);
    final data = t.widget<Text>(price).data!;
    final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: data.length));
    final lines = boxes.map((b) => b.top.round()).toSet().length;
    // ignore: avoid_print
    print('DISCOUNT PRICE @360 200%: rect $rect lines $lines');
    expect(lines, 1,
        reason: 'the discounted price took $lines lines at 200%: $rect');
    expect(rect.right, lessThanOrEqualTo(size.width),
        reason: 'the discounted price runs off the screen: $rect');
    expect(rect.left, greaterThanOrEqualTo(0.0));
  });

  testWidgets('at 100% the prices stay side by side', (t) async {
    const size = Size(360, 740);
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    await t.pumpWidget(_host(
      const DiscountPriceSection(
        isDark: true,
        yearlyPriceString: r'$49.99',
        discountPriceString: r'$29.99',
      ),
      scale: 1.0,
    ));
    await t.pump();
    expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget,
        reason: 'the 100% layout must not have been moved by the 200% fix');
    // Overlapping vertical ranges, not equal tops: the two prices are different
    // sizes (12.sp struck through, 15.sp bold) in a centred Row, so their tops
    // differ by a couple of px while they sit on the same line.
    final yearly = t.getRect(find.byKey(const Key('discount_yearly_price')));
    final discounted = t.getRect(find.byKey(const Key('discount_price')));
    // ignore: avoid_print
    print('DISCOUNT PRICES @360 100%: yearly $yearly discounted $discounted');
    final overlapTop = yearly.top > discounted.top ? yearly.top : discounted.top;
    final overlapBottom =
        yearly.bottom < discounted.bottom ? yearly.bottom : discounted.bottom;
    expect(overlapBottom, greaterThan(overlapTop),
        reason: 'at 100% the two prices are stacked, not side by side: '
            '$yearly vs $discounted');
    expect(discounted.left, greaterThan(yearly.left),
        reason: 'the discounted price should follow the yearly one in the row');
  });

  testWidgets('at 200% every feature label wraps instead of clipping',
      (t) async {
    const size = Size(360, 740);
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    // The paywall's own wording, which is what VIP actually gates.
    const labels = [
      'Unlimited episodes',
      'Ad-free watching',
      'Bonus coins',
    ];
    final failures = <Object>[];
    await t.pumpWidget(_host(const DiscountFeatures(
      isDark: true,
      labels: labels,
    )));
    await t.pump();
    for (Object? e = t.takeException(); e != null; e = t.takeException()) {
      failures.add(e);
    }
    expect(failures, isEmpty,
        reason: 'the feature list threw at 200%: $failures');

    for (var i = 0; i < labels.length; i++) {
      final key = find.byKey(Key('discount_feature_$i'));
      expect(key, findsOneWidget, reason: 'feature $i is missing');
      final rect = t.getRect(key);
      // ignore: avoid_print
      print('DISCOUNT FEATURE $i @360 200%: $rect');
      expect(rect.right, lessThanOrEqualTo(size.width),
          reason: 'feature $i runs past the sheet: $rect');
      expect(rect.height, greaterThan(0));
    }
    // Every label is inside the widget's own bounds: a fixed-height slot would
    // have reported a height that is not what the text needs.
    final box = t.getRect(find.byType(DiscountFeatures));
    for (var i = 0; i < labels.length; i++) {
      final rect = t.getRect(find.byKey(Key('discount_feature_$i')));
      expect(rect.bottom, lessThanOrEqualTo(box.bottom + 0.5),
          reason: 'feature $i is laid out outside the list: $rect vs $box');
    }
  });
}
