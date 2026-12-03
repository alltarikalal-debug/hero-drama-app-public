import 'package:drama_now/presentation/arena/arena_screen.dart';
import 'package:drama_now/services/character_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// D6: the sticky My Rank card must never be able to cover list content the
/// viewer cannot scroll clear. The list's bottom padding is keyed to the
/// card's MEASURED height, so on a short viewport every row (and the podium)
/// scrolls fully above the card. Fails on the hardcoded 200 padding.
void main() {
  testWidgets('every leaderboard row scrolls clear of the sticky My Rank card',
      (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final cs = CharacterService();
    await cs.ready;
    if (cs.current == null) await cs.choose('thunder');
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider<CharacterService>.value(value: cs)],
      child: const MaterialApp(home: ArenaScreen()),
    ));
    await t.pumpAndSettle(const Duration(seconds: 5));

    final cardFinder = find.byWidgetPredicate((w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.endsWith('-me'));
    expect(cardFinder, findsOneWidget);
    final cardTop = t.getRect(cardFinder).top;
    final cardHeight = t.getRect(cardFinder).height;

    // The padding is the measured card height plus clearance, not a guess.
    final list = t.widget<ListView>(find.byWidgetPredicate(
        (w) => w is ListView && '${w.key}'.contains('arena-list')));
    expect((list.padding! as EdgeInsets).bottom, cardHeight + 44);

    // Scrolled to the end, the last row sits fully above the card.
    final listFinder = find.byWidgetPredicate(
        (w) => w is ListView && '${w.key}'.contains('arena-list'));
    // The Scrollable is a descendant of ListView, not an ancestor.
    final scrollable = find.descendant(
        of: listFinder, matching: find.byType(Scrollable));
    final pos = t.state<ScrollableState>(scrollable).position;
    pos.jumpTo(pos.maxScrollExtent);
    await t.pumpAndSettle(const Duration(seconds: 5));
    final rows = find.byWidgetPredicate((w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.contains('-row-'));
    expect(rows, findsWidgets);
    var lowest = 0.0;
    for (final r in rows.evaluate()) {
      final rect = t.getRect(find.byWidget(r.widget));
      if (rect.bottom > lowest) lowest = rect.bottom;
    }
    expect(lowest, lessThanOrEqualTo(cardTop),
        reason: 'last row still slides under the My Rank card');
  });
}
