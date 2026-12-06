import 'package:drama_now/presentation/drama/profile_content.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

/// The Profile tab on the phone the owner actually uses: 360 x 825 logical
/// (Redmi 10C). Two things used to break here and both are silent in release:
/// the viewer-level row and the badge pills overflowed their card once the
/// numbers got long, and the menu card wrapped ListTiles in a decorated
/// Container, so every row's ink splash was painted underneath it and no tap
/// on the menu gave any feedback.
void main() {
  SharedPreferences.setMockInitialValues({});

  testWidgets('Profile lays out clean at 360x825', (t) async {
    t.view.physicalSize = const Size(360, 825);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    final svc = CharacterService();
    await svc.ready;
    await svc.choose(CharacterService.classicId);

    await t.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<CharacterService>.value(value: svc),
        ChangeNotifierProvider<UserProvider>(create: (_) => UserProvider()),
      ],
      child: ProviderScope(
        child: Sizer(
          builder: (_, __, ___) => MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(body: ProfileContent()),
          ),
        ),
      ),
    ));

    // Let the watch-history and My List futures answer.
    for (var i = 0; i < 10; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 60));
    }

    // An overflow is reported as an exception, and so is the ListTile-inside-
    // DecoratedBox assertion, so "no exception" is the assertion here.
    expect(t.takeException(), isNull);
  });
}
