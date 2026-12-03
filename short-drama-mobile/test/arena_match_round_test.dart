import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/presentation/arena/arena_match_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/presentation/arena/arena_duel_stage.dart';

void main() {
  setUp(() => ArenaDuelStage.animate = false);
  tearDown(() => ArenaDuelStage.animate = true);

  testWidgets('the round has a clock, cheers are capped, and it ends in a result',
      (t) async {
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await t.pumpWidget(const MaterialApp(
        home: ArenaMatchScreen(
            opponentName: 'Frost',
            opponentPower: 0,
            modeTitle: 'Groups')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));

    // The header names the mode that started, and the round has a clock.
    expect(find.textContaining('Groups · Round 1 of'), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-round-clock')), findsOneWidget);

    // Three cheers, then no more.
    final cheer = HeroConfig.arenaEmotes.first;
    for (var i = 0; i < 4; i++) {
      final b = find.byKey(ValueKey('arena-cheer-$cheer'));
      if (b.evaluate().isNotEmpty) await t.tap(b);
      await t.pump();
    }
    expect(find.textContaining('cheers 3/3'), findsOneWidget);

    // The clock runs out: a result, not a dead screen.
    await t.pump(const Duration(minutes: 31));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('arena-result')), findsOneWidget);
    // Cheers pay no power any more and no playback runs in a widget test, so a
    // 0-power opponent is a draw. The bar and the result still work.
    expect(find.text('Draw'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
  });
}
