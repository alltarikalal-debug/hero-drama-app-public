import 'package:drama_now/services/level_service.dart';
import 'package:drama_now/widgets/lantern_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('lantern falls, tap gives capped XP', (t) async {
    SharedPreferences.setMockInitialValues({});
    final key = GlobalKey<State<LanternLayer>>();
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [LanternLayer(key: key, checkEvery: const Duration(hours: 1))]))));
    expect(find.byKey(const ValueKey('lantern')), findsNothing);
    (key.currentState as dynamic).spawn(force: true);
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(seconds: 3));
    expect(find.byKey(const ValueKey('lantern')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('lantern')));
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('+8 经验'), findsOneWidget);
    final b = await t.runAsync(() => LevelService().current());
    expect(b!.watching, 8);
    await t.pump(const Duration(seconds: 3));
    await t.pump(const Duration(seconds: 9));
  });
}
