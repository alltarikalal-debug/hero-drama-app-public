import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/presentation/arena/arena_lobby_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => MaterialApp(home: child);

void main() {
  setUp(() => HeroConfig.apply(null));

  // Tall surface so the whole lobby (modes, opponents, start button) is laid
  // out in one pass instead of scrolling inside the ListView.
  Future<void> tall(WidgetTester t) async {
    t.view.physicalSize = const Size(320, 2600);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
  }

  testWidgets('lobby shows the dashboard round allowance and ceiling',
      (t) async {
    HeroConfig.apply({
      'arena': {'roundsPerDay': 5, 'roundMinutes': 45, 'powerCeiling': 180}
    });
    await tall(t);
    await t.pumpWidget(_app(const ArenaLobbyScreen()));
    await t.pumpAndSettle();
    expect(find.text('5'), findsOneWidget);
    expect(find.textContaining('45 min'), findsOneWidget);
    expect(find.textContaining('power ceiling 180'), findsOneWidget);
  });

  testWidgets('the Start round CTA spans the full content width (D7)',
      (t) async {
    await tall(t);
    await t.pumpWidget(_app(const ArenaLobbyScreen()));
    await t.pumpAndSettle();
    final w = t.getSize(find.byKey(const ValueKey('arena-start-round'))).width;
    // Pinned CTA padding: pad + 12 each side, pad = width * 0.025.
    const expected = 320 - 2 * (320 * 0.025 + 12);
    expect(w, expected,
        reason: 'the CTA must run edge to edge like the cards above it');
  });

  testWidgets('a disabled mode disappears from the list', (t) async {
    HeroConfig.apply({
      'arena': {'modes': {'challenge': true, 'ladder': false, 'groups': true}}
    });
    await tall(t);
    await t.pumpWidget(_app(const ArenaLobbyScreen()));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('arena-mode-challenge')), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-mode-ladder')), findsNothing);
    expect(find.byKey(const ValueKey('arena-mode-groups')), findsOneWidget);
  });

  testWidgets('the peak card is hidden when the multiplier is 1', (t) async {
    HeroConfig.apply({'arena': {'peakMultiplier': 1}});
    await tall(t);
    await t.pumpWidget(_app(const ArenaLobbyScreen()));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('arena-peak-card')), findsNothing);
  });

  testWidgets('opponents never exceed the power ceiling', (t) async {
    HeroConfig.apply({'arena': {'powerCeiling': 170}});
    await tall(t);
    await t.pumpWidget(_app(const ArenaLobbyScreen()));
    await t.pumpAndSettle();
    final powers = t
        .widgetList<Text>(find.byWidgetPredicate(
            (w) => w is Text && (w.data ?? '').startsWith('power ')))
        .map((w) => int.parse(w.data!.split('power ').last))
        .toList();
    expect(powers, isNotEmpty);
    expect(powers.every((p) => p <= 170), isTrue);
  });

  testWidgets('a round is ready to start on arrival, and the pick is changeable',
      (t) async {
    await tall(t);
    await t.pumpWidget(_app(const ArenaLobbyScreen()));
    await t.pumpAndSettle();
    FilledButton btn() => t.widget<FilledButton>(
        find.byKey(const ValueKey('arena-start-round')));
    // Nothing used to be pre-selected, so the round button sat dead with no
    // hint what was missing. Today's first opponent and the first open mode
    // are the default now.
    expect(btn().onPressed, isNotNull);
    expect(find.textContaining('Start round · vs'), findsOneWidget);
    final second = t.widgetList(find.byType(InkWell)).where(
        (w) => w.key.toString().contains('arena-opponent')).toList()[1];
    await t.tap(find.byKey(second.key!));
    await t.pumpAndSettle();
    expect(btn().onPressed, isNotNull);
    expect(find.textContaining('Start round · vs'), findsOneWidget);
  });

  testWidgets('opponents are portraits with a labelled record', (t) async {
    await tall(t);
    await t.pumpWidget(_app(const ArenaLobbyScreen()));
    await t.pumpAndSettle();
    final rows = t.widgetList(find.byType(InkWell)).where(
        (w) => w.key.toString().contains('arena-opponent'));
    expect(rows, isNotEmpty);
    expect(find.textContaining('W ·'), findsWidgets,
        reason: 'a bare 20-4 said nothing');
    expect(find.byType(Image), findsWidgets);
  });

  testWidgets('start opens the real match screen', (t) async {
    await tall(t);
    await t.pumpWidget(_app(const ArenaLobbyScreen()));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('arena-mode-challenge')));
    await t.pumpAndSettle();
    final first = t.widgetList(find.byType(InkWell)).firstWhere(
        (w) => w.key.toString().contains('arena-opponent'));
    await t.tap(find.byKey(first.key!));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('arena-start-round')), warnIfMissed: false);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('arena-match')), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-versus-banner')), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-seal')), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-power-bars')), findsOneWidget);
    expect(find.textContaining('phase 3'), findsNothing);
  });
}
