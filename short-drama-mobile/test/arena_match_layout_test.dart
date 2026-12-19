import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/presentation/arena/arena_duel_stage.dart';
import 'package:drama_now/presentation/arena/arena_match_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester t, Size size) async {
  ArenaDuelStage.animate = false;
  addTearDown(() => ArenaDuelStage.animate = true);
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await t.pumpWidget(const MaterialApp(
      home: ArenaMatchScreen(opponentName: 'Frost', opponentPower: 5)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets('the stage fills the room the fixed rows leave', (t) async {
    await _pump(t, const Size(1080, 2600));
    final stage = t.getSize(find.byType(ArenaDuelStage));
    expect(stage.height, greaterThan(270),
        reason: 'the stage kept its hard 270 and left a dead band below');
    expect(stage.height, lessThanOrEqualTo(400));
  });

  testWidgets('the cheer limit dims the buttons and says so', (t) async {
    await _pump(t, const Size(1080, 2600));
    expect(find.byKey(const ValueKey('arena-cheer-limit')), findsNothing);
    final cheer = HeroConfig.arenaEmotes().first;
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byKey(ValueKey('arena-cheer-$cheer')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
    }
    final btn = t.widget<OutlinedButton>(
        find.byKey(ValueKey('arena-cheer-$cheer')));
    expect(btn.onPressed, isNull, reason: 'a fourth cheer is still live');
    expect(find.byKey(const ValueKey('arena-cheer-limit')), findsOneWidget,
        reason: 'the limit was silent');
    await t.pump(const Duration(seconds: 2));
  });
}
