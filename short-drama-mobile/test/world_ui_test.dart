import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/widgets/world_picker.dart';
import 'package:drama_now/presentation/character/widgets/character_peek.dart';
import 'package:drama_now/widgets/bubble_keepout.dart';
import 'package:drama_now/presentation/character/character_splash.dart';

Widget host(CharacterService svc, Widget child) => ChangeNotifierProvider.value(
    value: svc,
    child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('world choice shows 5 world cards plus a Classic card, one tap', (t) async {
    SharedPreferences.setMockInitialValues({});
    final svc = CharacterService();
    await t.pumpWidget(host(svc, const WorldPicker()));
    await t.pump(const Duration(milliseconds: 100));
    for (final c in CharacterService.all) {
      expect(find.byKey(ValueKey('world-card-${c.id}')), findsOneWidget);
    }
    expect(CharacterService.all.length, 5);
    expect(find.byKey(const ValueKey('world-card-classic')), findsOneWidget);
    expect(find.text('Classic'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('world-card-classic')));
    await t.pump();
    expect(svc.isClassic, isTrue);
    await t.tap(find.byKey(ValueKey('world-card-${CharacterService.all.first.id}')));
    await t.pump();
    expect(svc.isClassic, isFalse);
  });

  testWidgets('companion peek walks in, then walks out; hidden in Classic', (t) async {
    SharedPreferences.setMockInitialValues({'character_choice': CharacterService.all.first.id});
    final svc = CharacterService();
    await svc.choose(CharacterService.all.first.id);
    await t.pumpWidget(host(
        svc,
        const SizedBox(
            height: 300,
            child: PeekBand(child: CharacterPeek(line: 'Hi there', stay: Duration(seconds: 1))))));
    await t.pump(const Duration(milliseconds: 800));
    expect(find.text('Hi there'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Hi there'), findsNothing, reason: 'she exits after a few seconds');
    await svc.choose(CharacterService.classicId);
    await t.pumpWidget(host(
        svc,
        const SizedBox(
            height: 300,
            child: PeekBand(
                key: ValueKey('band-b'),
                child: CharacterPeek(key: ValueKey('b'), line: 'Hi again')))));
    await t.pump(const Duration(milliseconds: 800));
    expect(find.text('Hi again'), findsNothing);
  });

  testWidgets('a peek with no reserved band draws nothing at all', (t) async {
    SharedPreferences.setMockInitialValues({'character_choice': CharacterService.all.first.id});
    final svc = CharacterService();
    await svc.choose(CharacterService.all.first.id);
    await t.pumpWidget(host(
        svc, const SizedBox(height: 300, child: CharacterPeek(line: 'Nowhere', stay: Duration(seconds: 5)))));
    await t.pump(const Duration(milliseconds: 900));
    expect(find.text('Nowhere'), findsNothing, reason: 'no band reserved, so no peek');
    expect(BubbleKeepOut.hasPeekBand, isFalse);
  });

  testWidgets('smart back never traps: pops when it can, goes home when it cannot', (t) async {
    SharedPreferences.setMockInitialValues({});
    final svc = CharacterService();
    await t.pumpWidget(ChangeNotifierProvider.value(
        value: svc,
        child: MaterialApp(routes: {
          '/home': (_) => const Scaffold(body: Text('HOME')),
        }, home: Builder(builder: (c) => Scaffold(
          body: TextButton(onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(leading: const SmartBackButton()), body: const Text('PAGE')))), child: const Text('open')))))));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text('PAGE'), findsOneWidget);
    await t.tap(find.byTooltip('Back'));
    await t.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
    // single-route page: back goes home
    await t.pumpWidget(ChangeNotifierProvider.value(
        value: svc,
        child: MaterialApp(routes: {'/home': (_) => const Scaffold(body: Text('HOME'))},
            home: Scaffold(appBar: AppBar(leading: const SmartBackButton()), body: const Text('LONE')))));
    await t.tap(find.byTooltip('Back'));
    await t.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('character splash shows the world name, closes by itself, once per world', (t) async {
    final id = CharacterService.all.first.id;
    SharedPreferences.setMockInitialValues({});
    final svc = CharacterService();
    await svc.ready;
    await svc.choose(id);
    late BuildContext ctx;
    await t.pumpWidget(ChangeNotifierProvider.value(
        value: svc,
        child: MaterialApp(home: Builder(builder: (c) { ctx = c; return const Scaffold(body: Text('APP')); }))));
    unawaited(CharacterSplash.maybeShow(ctx));
    for (var i = 0; i < 5; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 40)));
      await t.pump();
    }
    await t.pump(const Duration(milliseconds: 1200));
    expect(find.text(CharacterService.all.first.name), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
    expect(find.text('APP'), findsOneWidget);
    // second time: not shown again
    unawaited(CharacterSplash.maybeShow(ctx));
    for (var i = 0; i < 5; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 40)));
      await t.pump();
    }
    await t.pump(const Duration(milliseconds: 1200));
    expect(find.text(CharacterService.all.first.name), findsNothing);
  });
}
