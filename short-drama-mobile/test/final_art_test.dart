import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/presentation/character/character_splash.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/time_of_day_scene.dart';
import 'package:drama_now/widgets/bond_constellation.dart';
import 'package:drama_now/presentation/character/widgets/character_companion.dart';
import 'package:drama_now/widgets/share_card.dart';

final _key = GlobalKey();

Future<void> shot(WidgetTester t, Widget child, String name,
    {CharacterService? svc, Size size = const Size(360, 780)}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  final cs = svc ?? CharacterService();
  await t.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<CharacterService>.value(value: cs),
      ChangeNotifierProvider<AccessoryService>(create: (_) => AccessoryService()),
    ],
    child: MaterialApp(
      builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(disableAnimations: true), child: w!),
      home: Scaffold(
          backgroundColor: const Color(0xFF222222),
          body: RepaintBoundary(key: _key, child: child)),
    ),
  ));
  await t.runAsync(() async {
    for (var i = 0; i < 24; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await t.pump(const Duration(milliseconds: 50));
    }
  });
  await t.runAsync(() async {
    final b = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('/tmp/shots').createSync(recursive: true);
    File('/tmp/shots/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final c in CharacterService.all) {
    testWidgets('welcome ceremony ${c.id}: backdrop, logo, character', (t) async {
      SharedPreferences.setMockInitialValues({});
      final svc = CharacterService();
      await svc.ready;
      await svc.choose(c.id);
      await shot(t, const CharacterSplash(), 'welcome_${c.id}', svc: svc);
      expect(find.byKey(const ValueKey('welcome-backdrop')), findsOneWidget);
      expect(find.byKey(const ValueKey('welcome-logo')), findsOneWidget);
      expect(find.byKey(const ValueKey('welcome-character')), findsOneWidget);
      final logo = t.getRect(find.byKey(const ValueKey('welcome-logo')));
      expect(logo.width, closeTo(360 * 0.20, 0.5));
      expect(logo.center.dx, closeTo(180, 1));
      expect(logo.top, greaterThanOrEqualTo(780 * 0.04));
      // Dismiss the auto-close timer.
      await t.pump(const Duration(seconds: 4));
    });
  }

  for (final lv in [1, 5, 10]) {
    testWidgets('level $lv look for the current character', (t) async {
      SharedPreferences.setMockInitialValues({});
      final svc = CharacterService();
      await svc.ready;
      await svc.choose('huoling');
      svc.setLevel(lv);
      // The companions are the pack characters, which have no lv5/lv10 art:
      // they keep their normal pose art (no pointer to a file that is not there).
      expect(svc.levelLook(CharacterService.all.first), isNull);
      await shot(
          t,
          ColoredBox(
              color: const Color(0xFF3A2A2A),
              child: Center(
                  child: AnimatedCharacter(
                      character: CharacterService.all.first,
                      pose: 'greeting',
                      height: 520))),
          'level_$lv',
          svc: svc);
    });
  }

  for (final n in [0, 3, 8]) {
    testWidgets('bond constellation with $n of 8 stars', (t) async {
      await shot(
          t,
          Center(
              child: BondConstellationCard(
                  charId: 'shenyue', charName: 'Shen Yue', stars: n, total: 8, title: '初印')),
          'bond_$n');
      expect(find.byKey(const ValueKey('bond-stars')), findsOneWidget);
      expect(find.byKey(const ValueKey('bond-lit')), n == 0 ? findsNothing : findsOneWidget);
    });
  }

  testWidgets('share card frame', (t) async {
    await shot(
        t,
        const Center(
            child: ShareCard(title: '我的观影之年', line: '看完 12 集 · 追完 3 部', posterAsset: 'assets/posters/p0001.jpg')),
        'share_card');
    expect(find.byKey(const ValueKey('share-frame')), findsOneWidget);
  });

  testWidgets('night and dusk backdrops on a banner-sized card', (t) async {
    Widget card(DateTime d) => Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
            height: 150,
            child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(fit: StackFit.expand, children: [
                  const ColoredBox(color: Color(0xFFC0392B)),
                  SceneBackdrop(charId: 'thunder', now: d),
                  const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('Jin Lei', style: TextStyle(color: Colors.white, fontSize: 20))),
                ]))));
    await shot(
        t,
        Column(children: [
          card(DateTime(2026, 1, 1, 22)),
          card(DateTime(2026, 1, 1, 18)),
          card(DateTime(2026, 1, 1, 7)),
          card(DateTime(2026, 1, 1, 12)),
        ]),
        'scene_times');
    expect(find.byKey(const ValueKey('scene-night')), findsOneWidget);
    expect(find.byKey(const ValueKey('scene-dusk')), findsOneWidget);
    expect(find.byKey(const ValueKey('scene-dawn')), findsOneWidget);
  });

  test('time of day rule', () {
    expect(sceneTimeFor(DateTime(2026, 1, 1, 22)), SceneTime.night);
    expect(sceneTimeFor(DateTime(2026, 1, 1, 3)), SceneTime.night);
    expect(sceneTimeFor(DateTime(2026, 1, 1, 7)), SceneTime.dawn);
    expect(sceneTimeFor(DateTime(2026, 1, 1, 12)), SceneTime.day);
    expect(sceneTimeFor(DateTime(2026, 1, 1, 18)), SceneTime.dusk);
  });
}
