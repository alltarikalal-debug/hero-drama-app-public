// INST-34: the discover filter row has to come to rest on a tab boundary, and
// the trailing edge has to be a clipped edge with a chevron, not a fade sitting
// over a half-drawn word.
//
// Before the fix the row was a plain horizontal scroll view under an edge fade:
// it stopped wherever the finger left it, so it could rest with the leading tab
// half off screen, and the only affordance at the trailing edge was the fade.
//
// Fails on the old row: there is no strip key and no chevron to find, and a
// partial drag leaves the row at the drag offset instead of settling.
import 'package:drama_now/models/drama/content_type.dart';
import 'package:drama_now/presentation/drama/widgets/discover_filter_tabs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

const _names = ['popular', 'latest', 'ranking', 'categories'];
const _strip = Key('discover_filter_strip');
const _more = Key('discover_filter_more');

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
  await t.pump();
  await t.pump();
}

Map<String, Rect> _rects(WidgetTester t) => {
      for (final n in _names)
        n: t.getRect(find.byKey(ValueKey('discover_filter_$n'))),
    };

/// The leftmost tab that is wholly on screen, and its left edge.
MapEntry<String, double> _leadingTab(WidgetTester t) {
  final r = _rects(t);
  MapEntry<String, double>? best;
  for (final n in _names) {
    final rect = r[n]!;
    if (rect.right <= 0 || rect.left < 0) continue;
    if (best == null || rect.left < best.value) best = MapEntry(n, rect.left);
  }
  return best!;
}

void main() {
  testWidgets('at 320 at 2.0x the row overflows and offers the chevron',
      (t) async {
    addTearDown(t.view.reset);
    await _mount(t, const Size(320, 640), 2.0);

    expect(find.byKey(_more), findsOneWidget,
        reason: 'four labels at 320 at 2.0x do not fit, so the row has to say '
            'there is more past its edge');

    // A partial drag must not leave the row half scrolled.
    await t.drag(find.byKey(_strip), const Offset(-100, 0));
    await t.pumpAndSettle();
    final lead = _leadingTab(t);
    expect(lead.value, closeTo(4 * 320 / 100, 1.0),
        reason: 'the row came to rest with ${lead.key} at x=${lead.value} '
            'instead of settling on a tab boundary at the 4.w margin');
    expect(t.takeException(), isNull);
  });

  testWidgets('the chevron advances the row by whole tabs', (t) async {
    addTearDown(t.view.reset);
    await _mount(t, const Size(320, 640), 2.0);
    final before = _leadingTab(t);

    await t.tap(find.byKey(_more));
    await t.pumpAndSettle();

    final after = _leadingTab(t);
    expect(after.key, isNot(before.key),
        reason: 'the chevron did not move the row on to the next tab');
    expect(after.value, closeTo(4 * 320 / 100, 1.0),
        reason: 'the row stopped between tabs: ${after.key} at x=${after.value}');
    expect(t.takeException(), isNull);
  });

  testWidgets('at 900 wide every tab fits, so there is no chevron', (t) async {
    addTearDown(t.view.reset);
    await _mount(t, const Size(900, 640), 1.0);

    expect(find.byKey(_more), findsNothing,
        reason: 'a chevron over a row that already shows everything would send '
            'the reader after content that is not there');
    expect(t.takeException(), isNull);
  });
}
