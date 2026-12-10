// A row that scrolls sideways has to say it continues.
//
// At 200% the fourth discover tab runs off the right edge and the row looks
// finished there: the cut word is the only evidence that anything is past the
// edge. Ruled 10 Dec: a right-edge fade while there is more, and none when the
// row already fits.
//
// Fails on the tree before the fix: there is no fade at all, at either scale.
import 'package:drama_now/models/drama/content_type.dart';
import 'package:drama_now/presentation/drama/widgets/discover_filter_tabs.dart';
import 'package:drama_now/widgets/scroll_edge_fade.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

Future<void> _mount(WidgetTester t, Size size, double scale) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  await t.pumpWidget(MaterialApp(
    home: Sizer(
      builder: (_, __, ___) => MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
        child: Material(
          child: Align(
            alignment: Alignment.topLeft,
            child: DiscoverFilterTabs(
              selected: DiscoverFilter.popular,
              onSelected: (_) {},
            ),
          ),
        ),
      ),
    ),
  ));
  // Two frames: the row's metrics are read from the layout, so the first frame
  // only establishes them.
  await t.pump();
  await t.pump();
}

void main() {
  testWidgets('the tab row fades its right edge only when it runs past it',
      (t) async {
    addTearDown(t.view.reset);

    await _mount(t, const Size(320, 160), 2.0);
    final fadeFinder = find.byKey(const Key('discover_filter_edge_fade'));
    expect(t.state<ScrollEdgeFadeState>(fadeFinder).fading, isTrue,
        reason: 'at 320 wide and 200% the fourth tab is past the edge and the '
            'row said nothing about it');

    // A row that fits is left alone: a fade over it would dim a word to say
    // "more" when there is nothing more.
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
    await _mount(t, const Size(900, 160), 1.0);
    expect(t.state<ScrollEdgeFadeState>(fadeFinder).fading, isFalse,
        reason: 'the four tabs fit at 900 wide, so there is nothing to fade');
    expect(t.takeException(), isNull);
  });
}
