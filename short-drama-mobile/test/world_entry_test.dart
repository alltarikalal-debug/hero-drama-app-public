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

  testWidgets('classic is one large card above the worlds, not a page in the carousel', (t) async {
    final log = <String>[];
    await _app(t, log);
    expect(find.byKey(const Key('choice_classic_top')), findsOneWidget);
    final pv = t.getRect(find.byType(PageView));
    final top = t.getRect(find.byKey(const Key('choice_classic_top')));
    expect(top.bottom, lessThanOrEqualTo(pv.top));
    expect(t.widget<PageView>(find.byType(PageView)).childrenDelegate is SliverChildBuilderDelegate, true);
    await t.drag(find.byType(PageView), const Offset(-4000, 0));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('world-mini-classic')), findsNothing);
    await t.pump(const Duration(seconds: 3));
  });
}
