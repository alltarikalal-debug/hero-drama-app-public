import 'package:drama_now/models/drama/content_type.dart';
import 'package:drama_now/presentation/drama/widgets/discover_filter_tabs.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

/// Defect 172: POPULAR is the feed's default sort, so tapping it changes
/// nothing and it read as a chip that looks live and is inert. It must say it
/// is the selected one, and the other tabs must still switch the feed.
void main() {
  Widget host(DiscoverFilter selected, ValueChanged<DiscoverFilter> onSelected) =>
      Sizer(
        builder: (context, orientation, deviceType) => MaterialApp(
          home: Scaffold(
            body: DiscoverFilterTabs(selected: selected, onSelected: onSelected),
          ),
        ),
      );

  testWidgets('the active sort is announced as selected', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(DiscoverFilter.popular, (_) {}));
    await tester.pump();

    final popular = tester.getSemantics(
        find.byKey(const ValueKey('discover_filter_popular')));
    expect(popular.hasFlag(SemanticsFlag.isSelected), isTrue,
        reason: 'POPULAR is the active sort, so it must read as selected');
    expect(popular.hasFlag(SemanticsFlag.isButton), isTrue);

    final latest = tester.getSemantics(
        find.byKey(const ValueKey('discover_filter_latest')));
    expect(latest.hasFlag(SemanticsFlag.isSelected), isFalse);
    handle.dispose();
  });

  testWidgets('tapping another tab still switches the feed', (tester) async {
    DiscoverFilter? picked;
    await tester.pumpWidget(host(DiscoverFilter.popular, (f) => picked = f));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('discover_filter_latest')));
    await tester.pump();
    expect(picked, DiscoverFilter.latest);
  });

  testWidgets('the selection follows the state', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(DiscoverFilter.ranking, (_) {}));
    await tester.pump();
    expect(
        tester
            .getSemantics(find.byKey(const ValueKey('discover_filter_ranking')))
            .hasFlag(SemanticsFlag.isSelected),
        isTrue);
    expect(
        tester
            .getSemantics(find.byKey(const ValueKey('discover_filter_popular')))
            .hasFlag(SemanticsFlag.isSelected),
        isFalse);
    handle.dispose();
  });
}
