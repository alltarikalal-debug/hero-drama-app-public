import 'package:drama_now/presentation/games/games_hub.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/media/audio_service.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/presentation/character/widgets/character_peek.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

Future<void> pumpHub(WidgetTester t, bool active) async {
  final cs = CharacterService();
  await cs.ready;
  if (cs.current == null) await cs.choose('thunder');
  await t.pumpWidget(MultiProvider(providers: [
    ChangeNotifierProvider(create: (_) => ThemeProvider()),
    ChangeNotifierProvider(create: (_) => UserProvider()),
    ChangeNotifierProvider(create: (_) => LocaleProvider()),
    ChangeNotifierProvider<CharacterService>.value(value: cs),
    ChangeNotifierProvider(create: (_) => AccessoryService()),
    ChangeNotifierProvider(
        create: (ctx) => AudioService(ctx.read<CharacterService>())),
  ], child: Sizer(builder: (c, o, ty) => MaterialApp(
        home: GamesHub(isTabActive: active, onClose: () {}),
      ))));
  await t.pump();
  await t.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('the companion is held off only while Games is the visible tab',
      (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    // The shell keeps every tab mounted, so this hub is built at app start with
    // isTabActive false: the companion must stay free for the other tabs.
    await pumpHub(t, false);
    expect(CharacterPeek.held.value, 0,
        reason: 'a background Games tab held the companion off everywhere');
    // Opening the Games tab holds it.
    await pumpHub(t, true);
    expect(CharacterPeek.held.value, 1);
    // Leaving the tab releases it, so Discover and the rest get it back.
    await pumpHub(t, false);
    expect(CharacterPeek.held.value, 0);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
