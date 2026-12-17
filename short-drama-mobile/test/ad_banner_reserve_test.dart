// A7: the banner reserves its height whether or not an ad loads.
//
// The load is async, so a banner that arrived after the first frame used to
// grow the column at that moment and push the content down under the viewer's
// thumb. The box is there from the first frame now, and a no-fill is nothing
// inside that box.
import 'package:drama_now/widgets/ad_banner_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => AdBannerWidget.reserveForTest = null);

  Iterable<SizedBox> reservedBoxes(WidgetTester t) => t
      .widgetList<SizedBox>(find.byType(SizedBox))
      .where((s) => s.height == AdBannerWidget.kBannerHeight);

  testWidgets('the box is reserved before any ad has loaded', (t) async {
    AdBannerWidget.reserveForTest = true;

    await t
        .pumpWidget(const MaterialApp(home: Scaffold(body: AdBannerWidget())));
    await t.pump();

    expect(reservedBoxes(t), hasLength(1),
        reason: 'the layout below must not move when the ad arrives');
  });

  testWidgets('where no ad can ever load, nothing is reserved', (t) async {
    AdBannerWidget.reserveForTest = false;

    await t
        .pumpWidget(const MaterialApp(home: Scaffold(body: AdBannerWidget())));
    await t.pump();

    expect(reservedBoxes(t), isEmpty,
        reason: 'an empty box on a build with no ads is just a gap');
  });
}
