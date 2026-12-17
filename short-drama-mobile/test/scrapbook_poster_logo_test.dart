import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/presentation/scrapbook/scrapbook_screen.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_service.dart';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 14; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  testWidgets('a poster on the scrapbook page carries the HERO DRAMA mark',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(320, 720) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final svc = CharacterService();
    await svc.ready;
    if (svc.current == null) await svc.choose('huoling');
    await t.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<CharacterService>.value(value: svc),
        ChangeNotifierProvider<AccessoryService>(create: (_) => AccessoryService()),
      ],
      child: const MaterialApp(home: ScrapbookScreen()),
    ));
    await _settle(t);

    await t.tap(find.byKey(const ValueKey('scrapbook-frame-0')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    // the picker's own thumbnails already carry the mark, so count before
    // placing to prove the frame adds one of its own
    final inPicker = find.byKey(const ValueKey('poster-logo')).evaluate().length;
    await t.tap(find.byKey(const ValueKey('memory-poster-p0001.jpg')));
    await t.pump();
    await _settle(t);

    final inFrame = find.descendant(
      of: find.byKey(const ValueKey('scrapbook-frame-0')),
      matching: find.byKey(const ValueKey('poster-logo')),
    );
    expect(inFrame, findsOneWidget);
    expect(inPicker, greaterThan(0));
  });
}
