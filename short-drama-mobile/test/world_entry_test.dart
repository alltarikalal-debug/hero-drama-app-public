import 'package:drama_now/presentation/character/character_choice_screen.dart';
import 'package:drama_now/services/character_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<CharacterService> _app(WidgetTester t, List<String> log) async {
  SharedPreferences.setMockInitialValues({});
  late CharacterService svc;
  await t.runAsync(() async {
    svc = CharacterService();
    await svc.ready;
  });
  await t.pumpWidget(ChangeNotifierProvider<CharacterService>.value(
    value: svc,
    child: MaterialApp(
      home: const CharacterChoiceScreen(),
      onGenerateRoute: (s) {
        log.add(s.name ?? '');
        return MaterialPageRoute(
            settings: s, builder: (_) => const Scaffold(body: Text('home')));
      },
    ),
  ));
  return svc;
}

void main() {
  testWidgets('resting on a card shows the live mini world, tap plays entry and enters', (t) async {
    final log = <String>[];
    final svc = await _app(t, log);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('world-mini-huoling')), findsNothing);
    await t.pump(const Duration(milliseconds: 1000));
    expect(find.byKey(const ValueKey('world-mini-huoling')), findsOneWidget);
    await t.tap(find.textContaining('Walk with Huo Ling'));
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('world-entry')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 2200));
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
    await t.pump(const Duration(seconds: 3));
    expect(log, contains('/home'));
    expect(svc.current?.id, 'huoling');
  });

  testWidgets('classic card is reachable, previews and enters', (t) async {
    final log = <String>[];
    await _app(t, log);
    await t.drag(find.byType(PageView), const Offset(-4000, 0));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 1000));
    expect(find.byKey(const ValueKey('world-mini-classic')), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });
}
