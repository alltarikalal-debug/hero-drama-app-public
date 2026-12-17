import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/presentation/scrapbook/scrapbook_screen.dart';
import 'package:drama_now/presentation/trial/trial_screen.dart';
import 'package:drama_now/presentation/watchparty/watchparty_lobby_screen.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_expression.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/presentation/character/widgets/character_companion.dart';

final _key = GlobalKey();

/// Renders [child] at phone size and writes `/tmp/shots/<name>.png`.
Future<void> shot(
  WidgetTester t,
  Widget child,
  String name, {
  CharacterService? svc,
  Future<void> Function(WidgetTester t)? after,
  Size size = const Size(360, 780),
}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  final cs = svc ?? CharacterService();
  await cs.ready;
  if (cs.current == null) await cs.choose('huoling');
  await t.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<CharacterService>.value(value: cs),
      ChangeNotifierProvider<AccessoryService>(create: (_) => AccessoryService()),
    ],
    child: MaterialApp(
      builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(disableAnimations: false), child: w!),
      home: child,
    ),
  ));
  await settle(t);
  if (after != null) {
    await after(t);
    await settle(t);
  }
  await t.runAsync(() async {
    final b = _key.currentContext?.findRenderObject();
    if (b is! RenderRepaintBoundary) return;
    final img = await b.toImage(pixelRatio: 1);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('/tmp/shots').createSync(recursive: true);
    File('/tmp/shots/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

/// Wraps the screen in the capture boundary.
Widget frame(Widget child) => ColoredBox(
      color: const Color(0xFF111111),
      child: RepaintBoundary(key: _key, child: child),
    );

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CharacterExpression.instance.resetForTest();
    clearCharacterImageCache();
  });

  testWidgets('shot: trial screen', (t) async {
    await shot(t, frame(TrialScreen(now: DateTime(2026, 12, 1, 2))),
        'trial_screen');
  });

  testWidgets('shot: trial active', (t) async {
    SharedPreferences.setMockInitialValues({
      'trial_start_v1':
          DateTime(2026, 11, 29, 2).millisecondsSinceEpoch,
      'trial_days_v1': 7,
    });
    await shot(t, frame(TrialScreen(now: DateTime(2026, 12, 1, 2))),
        'trial_active');
  });

  testWidgets('shot: watch party lobby with seats filled', (t) async {
    await shot(t, frame(const WatchPartyLobbyScreen(dramaTitle: 'The Moon Blade')),
        'watchparty_lobby', after: (t) async {
      for (final entry in {
        1: 'luna',
        2: 'viper',
        3: 'frost',
      }.entries) {
        await t.tap(find.byKey(ValueKey('party-seat-${entry.key}')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        await t.tap(find.byKey(ValueKey('invite-${entry.value}')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
      }
    });
  });

  testWidgets('shot: scrapbook with frames and stickers', (t) async {
    await shot(t, frame(const ScrapbookScreen()), 'scrapbook_filled',
        after: (t) async {
      const memories = {0: 'joyful', 1: 'touched', 2: 'celebrate'};
      for (final e in memories.entries) {
        await t.tap(find.byKey(ValueKey('scrapbook-frame-${e.key}')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        await t.tap(find.byKey(ValueKey('memory-char-${e.value}')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
      }
      final page = t.getRect(find.byKey(const ValueKey('scrapbook-page')));
      // Only the first five tray slots are built on a 360pt-wide phone.
      final places = <int, Offset>{
        3: Offset(0.30, 0.60),
        4: Offset(0.72, 0.36),
        1: Offset(0.52, 0.90),
      };
      for (final e in places.entries) {
        await t.tap(find.byKey(ValueKey('sticker-tray-${e.key}')));
        await t.pump();
        await t.tapAt(Offset(page.left + page.width * e.value.dx,
            page.top + page.height * e.value.dy));
        await t.pump();
        await t.pump(const Duration(milliseconds: 200));
      }
    });
  });

  for (final mood in CharacterMood.values) {
    testWidgets('shot: companion ${mood.name}', (t) async {
      final svc = CharacterService();
      await svc.ready;
      await svc.choose('huoling');
      await shot(
          t,
          frame(Center(
              child: AnimatedCharacter(
                  character: svc.current!, pose: 'greeting', height: 420))),
          'companion_${mood.name}',
          svc: svc, after: (t) async {
        CharacterExpression.instance.trigger(mood);
        await t.pump(const Duration(milliseconds: 200));
        await t.pump(const Duration(milliseconds: 200));
      });
    });
  }

  testWidgets('shot: companion banner talking', (t) async {
    await shot(
        t,
        frame(Center(
            child: CharacterBanner(
                pose: 'greeting',
                title: 'Huo Ling',
                message: '今晚一起追三集？火灵已经等不及了。'))),
        'companion_banner');
  });
}
