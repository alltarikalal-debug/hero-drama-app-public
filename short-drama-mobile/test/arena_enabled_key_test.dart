import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/presentation/arena/arena_lobby_screen.dart';
import 'package:drama_now/presentation/arena/arena_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Owner decision (2026-12-03): the arena is open by default, and one config
/// key - `arena.enabled` - switches every arena surface. These tests pin both
/// halves: the default, and that the screens refuse to open when it is off.
void main() {
  tearDown(() => HeroConfig.apply(null));

  test('the arena is on by default', () {
    HeroConfig.apply(null);
    expect(HeroConfig.arenaEnabled, true);
  });

  test('the dashboard key turns it off', () {
    HeroConfig.apply({
      'arena': {'enabled': false}
    });
    expect(HeroConfig.arenaEnabled, false);
  });

  testWidgets('the arena screen refuses to open when the key is off',
      (t) async {
    HeroConfig.apply({
      'arena': {'enabled': false}
    });
    await t.pumpWidget(const MaterialApp(home: ArenaScreen()));
    await t.pump();
    expect(find.text('The arena is not open yet'), findsOneWidget);
    expect(find.text('The arena is not open right now.'), findsOneWidget);
  });

  testWidgets('the lobby refuses too', (t) async {
    HeroConfig.apply({
      'arena': {'enabled': false}
    });
    await t.pumpWidget(const MaterialApp(home: ArenaLobbyScreen()));
    await t.pump();
    expect(find.text('Arena closed'), findsOneWidget);
  });
}
