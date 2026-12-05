// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/routes/app_routes.dart';
import 'package:drama_now/widgets/coin_face.dart';
import '../../test/support/audit_shot.dart';

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'Inter': [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Inter-Medium.ttf',
      'assets/fonts/Inter-SemiBold.ttf',
      'assets/fonts/Inter-Bold.ttf',
      'assets/fonts/Inter-ExtraBold.ttf',
      'assets/fonts/Inter-Black.ttf',
      'assets/fonts/Inter-Light.ttf',
    ],
    'PlayfairDisplay': ['assets/fonts/PlayfairDisplay-Bold.ttf'],
    'Cinzel': ['assets/fonts/Cinzel-Regular.ttf', 'assets/fonts/Cinzel-Bold.ttf'],
    'Poppins': ['assets/fonts/Poppins-ExtraBold.ttf'],
    'JetBrainsMono': [
      'assets/fonts/JetBrainsMono-Regular.ttf',
      'assets/fonts/JetBrainsMono-SemiBold.ttf'
    ],
    'MaterialIcons': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ],
    'Roboto': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf'
    ],
    'NotoSansSC': ['/tmp/fonts/nsc.otf'],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    var added = 0;
    for (final p in e.value) {
      try {
        final bytes = File(p).readAsBytesSync();
        loader.addFont(Future.value(ByteData.view(bytes.buffer)));
        added++;
      } catch (err) {
        print('font load failed $p: $err');
      }
    }
    if (added > 0) {
      try {
        await loader.load();
      } catch (err) {
        print('font family ${e.key} register failed: $err');
      }
    }
  }
}

Widget _wrap(Widget child, Locale locale, double scale) {
  final base = AppTheme.darkTheme;
  return ProviderScope(
    child: MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => UserProvider()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(create: (_) => CharacterService()),
        ChangeNotifierProvider(create: (_) => AccessoryService()),
      ],
      child: Sizer(
        builder: (context, _, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: locale,
          supportedLocales: const [Locale('en'), Locale('zh')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: base.copyWith(
            textTheme: base.textTheme
                .apply(fontFamily: 'Inter', fontFamilyFallback: ['NotoSansSC']),
            primaryTextTheme: base.primaryTextTheme.apply(
                fontFamily: 'Inter', fontFamilyFallback: ['NotoSansSC']),
          ),
          builder: (ctx, nav) => MediaQuery(
            data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(scale)),
            child: nav ?? const SizedBox.shrink(),
          ),
          home: child,
          routes: Map<String, WidgetBuilder>.fromEntries(
              AppRoutes.routes.entries.where((e) => e.key != '/')),
        ),
      ),
    ),
  );
}




Future<void> _shot(WidgetTester tester, Size size, Widget child, String tag) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    child: Sizer(
      builder: (context, _, __) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: Scaffold(backgroundColor: const Color(0xFF120A0C), body: Center(child: child)),
      ),
    ),
  ));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  print('COIN $tag exception=${tester.takeException()}');
  await writeAuditFrame(tester, '/tmp/audit/coin_$tag.png');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('coin_sizes', (tester) async {
    await _shot(
        tester,
        const Size(320, 568),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: const [
          CoinFace(size: 108, count: 100),
          SizedBox(width: 12),
          CoinFace(size: 108, count: 1250),
          SizedBox(width: 12),
          CoinFace(size: 16, showMark: false),
        ]),
        'sizes');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('coin_zoom', (tester) async {
    await _shot(tester, const Size(320, 568), const CoinFace(size: 300, count: 100), 'zoom');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
