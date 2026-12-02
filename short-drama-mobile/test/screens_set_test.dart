import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/account/../app_settings/app_settings.dart';
import 'package:drama_now/presentation/arena/arena_lobby_screen.dart';
import 'package:drama_now/presentation/arena/arena_screen.dart';
import 'package:drama_now/presentation/character/progress_screen.dart';
import 'package:drama_now/presentation/drama/discover_content.dart';
import 'package:drama_now/presentation/drama/episode_player_screen.dart';
import 'package:drama_now/presentation/drama/my_list_content.dart';
import 'package:drama_now/presentation/drama/profile_content.dart';
import 'package:drama_now/presentation/drama/rewards_content.dart';
import 'package:drama_now/presentation/drama/series_detail_screen.dart';
import 'package:drama_now/presentation/drama/shorts_content.dart';
import 'package:drama_now/presentation/splash_screen/splash_screen.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/character_expression.dart';
import 'package:drama_now/services/character_service.dart';
import 'package:drama_now/services/drama/drama_service.dart';
import 'package:drama_now/services/weather_service.dart';

/// One clean capture of every screen a viewer can reach, for art review.
/// Storm is forced so the thunder effect is on screen, and the arena key is on
/// so the arena screens render instead of showing the closed message.
final _key = GlobalKey();
const _dir = '/tmp/screens';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 14; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 60));
  }
}

Widget _frame(Widget child) => ColoredBox(
      color: const Color(0xFF111111),
      child: RepaintBoundary(key: _key, child: child),
    );

Future<void> _shot(WidgetTester t, Widget child, String name) async {
  t.view.physicalSize = const Size(360, 780) * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  final cs = CharacterService();
  await cs.ready;
  if (cs.current == null) await cs.choose('huoling');
  await t.pumpWidget(ProviderScope(
    child: MultiProvider(
      providers: [
        ChangeNotifierProvider<CharacterService>.value(value: cs),
        ChangeNotifierProvider<AccessoryService>(
            create: (_) => AccessoryService()),
      ],
      child: Sizer(builder: (context, orientation, deviceType) => MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (c, w) => MediaQuery(
            data: MediaQuery.of(c).copyWith(disableAnimations: false), child: w!),
        home: _frame(child),
      )),
    ),
  ));
  await _settle(t);
  await t.runAsync(() async {
    final b = _key.currentContext?.findRenderObject();
    if (b is! RenderRepaintBoundary) return;
    final img = await b.toImage(pixelRatio: 2);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory(_dir).createSync(recursive: true);
    File('$_dir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    CharacterExpression.instance.resetForTest();
    HeroConfig.apply({
      'weather': {'force': 'storm', 'art': 'pack'},
      'arena': {'enabled': true},
    });
    await MockApi.instance.ensureLoaded();
    WeatherService.instance.trigger(WxKind.storm);
  });

  tearDown(() => HeroConfig.apply(null));

  testWidgets('01 launch', (t) async {
    await _shot(t, const SplashScreen(), '01_launch');
  });

  testWidgets('02 home', (t) async {
    await _shot(t, const DiscoverContent(), '02_home');
  });

  testWidgets('03 detail', (t) async {
    await _shot(t, const SeriesDetailScreen(seriesId: 'trial-wolf-king-twins'),
        '03_detail');
  });

  testWidgets('05 shorts', (t) async {
    await _shot(t, const ShortsContent(), '05_shorts');
  });

  testWidgets('06 my list', (t) async {
    await _shot(t, const MyListContent(), '06_my_list');
  });

  testWidgets('07 rewards', (t) async {
    await _shot(t, const RewardsContent(), '07_rewards');
  });

  testWidgets('08 character', (t) async {
    await _shot(t, const ProgressScreen(), '08_character');
  });

  testWidgets('09 profile', (t) async {
    await _shot(t, const ProfileContent(), '09_profile');
  });

  testWidgets('10 settings', (t) async {
    await _shot(t, const AppSettings(), '10_settings');
  });

  testWidgets('11 arena lobby', (t) async {
    await _shot(t, const ArenaLobbyScreen(), '11_arena_lobby');
  });

  testWidgets('12 arena match', (t) async {
    await _shot(t, const ArenaScreen(), '12_arena');
  });
}
