import 'package:drama_now/presentation/character/character_splash.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// First-run black screen: the splash timer popped whatever route was on top.
// With the interest picker above it, the picker was popped and the faded-out
// splash (black Scaffold) stayed up for good.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a splash under another route closes itself, not the route above',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    final svc = CharacterService();
    await svc.ready;
    await svc.choose(CharacterService.all.first.id);
    await t.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<CharacterService>.value(value: svc),
        ChangeNotifierProvider<AccessoryService>(
            create: (_) => AccessoryService()),
      ],
      child: const MaterialApp(home: Scaffold(body: Text('HOME'))),
    ));
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    nav.push(MaterialPageRoute(
        builder: (_) => const CharacterSplash(
            duration: Duration(milliseconds: 300))));
    await t.pump(const Duration(milliseconds: 100));
    nav.push(MaterialPageRoute(
        builder: (_) => const Scaffold(body: Text('PICKER'))));
    await t.pump(const Duration(milliseconds: 400));
    // Splash timer fires at duration + 500 ms.
    await t.pump(const Duration(milliseconds: 900));
    await t.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('PICKER'), findsOneWidget,
        reason: 'the route above the splash must stay');
    nav.pop();
    await t.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('HOME'), findsOneWidget,
        reason: 'after the picker closes the home shows, not a stuck splash');
    expect(find.byType(CharacterSplash), findsNothing);
  });
}
