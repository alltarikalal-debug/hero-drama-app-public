import 'package:flutter/material.dart';
import 'package:drama_now/presentation/character/widgets/pack_character.dart';
import 'package:drama_now/services/character/pack_characters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/presentation/scrapbook/scrapbook_screen.dart';
import 'package:drama_now/presentation/trial/trial_screen.dart';
import 'package:drama_now/presentation/watchparty/watchparty_lobby_screen.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_expression.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/scrapbook_store.dart';
import 'package:drama_now/presentation/character/widgets/character_companion.dart';

Future<CharacterService> _svc() async {
  final s = CharacterService();
  await s.ready;
  await s.choose('huoling');
  return s;
}

Widget _wrap(Widget child, CharacterService svc) => MultiProvider(
      providers: [
        ChangeNotifierProvider<CharacterService>.value(value: svc),
        ChangeNotifierProvider<AccessoryService>(create: (_) => AccessoryService()),
      ],
      child: MaterialApp(home: child),
    );

/// Lets the async image decodes finish under the fake clock.
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 60));
  }
}

/// Phone-sized surface, so the whole screen lays out like it does on device.
void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(360, 780) * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CharacterExpression.instance.resetForTest();
    clearCharacterImageCache();
  });

  testWidgets('the trial screen starts a local window', (t) async {
    _phone(t);
    final svc = await _svc();
    final now = DateTime(2026, 12, 1, 2);
    await t.pumpWidget(_wrap(TrialScreen(now: now), svc));
    await _settle(t);

    expect(find.text('Free trial'), findsOneWidget);
    expect(find.byKey(const ValueKey('trial-start')), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('trial-start')));
    await _settle(t);

    expect(find.byKey(const ValueKey('trial-status-active')), findsOneWidget);
    expect(find.text('Trial active — 7 days left'), findsOneWidget);
    // Let the snack bar retire so no timer outlives the test.
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('the watch party lobby stages a clean video area and four seats',
      (t) async {
    _phone(t);
    final svc = await _svc();
    await t.pumpWidget(
        _wrap(const WatchPartyLobbyScreen(dramaTitle: 'Test drama'), svc));
    await _settle(t);

    expect(find.byKey(const ValueKey('party-video-slot')), findsOneWidget);
    expect(find.byKey(const ValueKey('party-stage')), findsOneWidget);
    expect(find.byKey(const ValueKey('party-room-code')), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('party-seat-1')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byKey(const ValueKey('invite-luna')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Luna'), findsWidgets);

    await t.tap(find.byKey(const ValueKey('party-start')));
    await _settle(t);
    expect(find.text('Party started'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('the scrapbook fills a frame, places a sticker and saves both',
      (t) async {
    _phone(t);
    final svc = await _svc();
    await t.pumpWidget(_wrap(const ScrapbookScreen(), svc));
    await _settle(t);

    expect(find.byKey(const ValueKey('scrapbook-page')), findsOneWidget);
    expect(find.byKey(const ValueKey('sticker-tray-0')), findsOneWidget);


    await t.tap(find.byKey(const ValueKey('scrapbook-frame-0')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byKey(const ValueKey('memory-char-joyful')));
    await t.pump();
    await _settle(t);
    expect(find.byKey(const ValueKey('frame-memory-joyful')), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('sticker-tray-0')));
    await t.pump();
    final page = find.byKey(const ValueKey('scrapbook-page'));
    final rect = t.getRect(page);
    await t.tapAt(Offset(rect.left + rect.width * 0.5, rect.top + rect.height * 0.5));
    await _settle(t);

    expect(find.byKey(const ValueKey('placed-sticker-0')), findsOneWidget);

    final saved = await ScrapbookStore().load();
    expect(saved.frames.first, 'char:joyful');
    expect(saved.stickers.length, 1);
  });

  testWidgets('a pack companion is drawn by the animated pack clip, with the pose mapped to a moment',
      (t) async {
    _phone(t);
    final svc = await _svc();
    await t.pumpWidget(_wrap(
        Scaffold(
            backgroundColor: Colors.black,
            body: Column(children: [
              AnimatedCharacter(
                  key: const ValueKey('a'),
                  character: svc.current!,
                  pose: 'greeting',
                  height: 200),
              AnimatedCharacter(
                  key: const ValueKey('b'),
                  character: svc.current!,
                  pose: 'crying',
                  height: 100,
                  talking: true),
            ])),
        svc));
    await _settle(t);
    final views =
        t.widgetList<PackCharacterView>(find.byType(PackCharacterView)).toList();
    expect(views.length, 2);
    expect(views[0].moment, PackMoment.greeting);
    expect(views[1].moment, PackMoment.talk);
    expect(AnimatedCharacter.momentFor('crying'), PackMoment.sad);
    expect(AnimatedCharacter.momentFor('watching'), PackMoment.idle);
  });
}
