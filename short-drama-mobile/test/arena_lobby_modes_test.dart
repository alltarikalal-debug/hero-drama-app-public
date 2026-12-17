import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/presentation/arena/arena_lobby_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget child) => MaterialApp(home: child);

void main() {
  setUp(() {
    HeroConfig.apply(null);
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> tall(WidgetTester t) async {
    t.view.physicalSize = const Size(360, 2600);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
  }

  Iterable<Widget> opponentRows(WidgetTester t) => t
      .widgetList(find.byType(InkWell))
      .where((w) => w.key.toString().contains('arena-opponent'));

  testWidgets('the three modes are one row of tiles, one panel at a time',
      (t) async {
    await tall(t);
    await t.pumpWidget(_app(const ArenaLobbyScreen()));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('arena-mode-challenge')), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-mode-ladder')), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-mode-groups')), findsOneWidget);
    // Challenge is the default, so its panel is the one on screen.
    expect(opponentRows(t), isNotEmpty);
    expect(find.byKey(const ValueKey('arena-ladder-card')), findsNothing);
    expect(find.byKey(const ValueKey('arena-group-card')), findsNothing);
  });

  testWidgets('picking the ladder shows the climb and hides the opponents',
      (t) async {
    await tall(t);
    await t.pumpWidget(_app(const ArenaLobbyScreen()));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('arena-mode-ladder')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('arena-ladder-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-ladder-bar')), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-ladder-days')), findsOneWidget);
    expect(find.textContaining('episodes to rung'), findsOneWidget);
    expect(opponentRows(t), isEmpty);
    // The round can still start: the opponent stays picked behind the panel.
    final btn = t.widget<FilledButton>(
        find.byKey(const ValueKey('arena-start-round')));
    expect(btn.onPressed, isNotNull);
  });

  testWidgets('picking groups shows the house and says who the house is',
      (t) async {
    await tall(t);
    await t.pumpWidget(_app(const ArenaLobbyScreen()));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('arena-mode-groups')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('arena-group-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-group-bar')), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-group-count')), findsOneWidget);
    expect(find.textContaining('House members are the app cast'), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-ladder-card')), findsNothing);
  });

  testWidgets('the ladder tile carries the next rung, not the points total',
      (t) async {
    await tall(t);
    await t.pumpWidget(_app(const ArenaLobbyScreen()));
    await t.pumpAndSettle();
    final tile = find.byKey(const ValueKey('arena-mode-ladder'));
    expect(
        find.descendant(of: tile, matching: find.textContaining('Rung 1')),
        findsOneWidget);
    expect(
        find.descendant(of: tile, matching: find.textContaining('eps')),
        findsOneWidget);
  });
}
