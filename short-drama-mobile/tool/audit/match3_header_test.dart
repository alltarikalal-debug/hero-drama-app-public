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
import 'package:drama_now/presentation/match3/match3_screen.dart';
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




void _dump(WidgetTester tester, String tag, double screenH) {
  void line(String name, String data) {
    for (final e in find.textContaining(data).evaluate()) {
      final b = e.renderObject;
      if (b is! RenderBox || !b.hasSize) continue;
      final o = b.localToGlobal(Offset.zero);
      final p = b is RenderParagraph ? b : null;
      print('M3 $tag $name box=${b.size.width.toStringAsFixed(1)}x'
          '${b.size.height.toStringAsFixed(1)} at=(${o.dx.toStringAsFixed(1)},'
          '${o.dy.toStringAsFixed(1)}) bottom=${(o.dy + b.size.height).toStringAsFixed(1)}'
          ' screen=$screenH cut=${(o.dy + b.size.height - screenH).toStringAsFixed(1)}'
          ' exceeded=${p?.didExceedMaxLines} lines=${p?.getMaxIntrinsicHeight(double.infinity)}');
      return;
    }
    print('M3 $tag $name not found');
  }

  line('score_label', 'SCORE');
  line('moves_label', 'MOVES');
  line('level_label', 'LEVEL');
  line('coins_label', 'COINS');
  line('goal_label', 'Goal');
  line('best', 'Best');
  line('today', 'Today');
  line('rules', 'firecracker');
  for (final e in find.byType(AspectRatio).evaluate()) {
    final b = e.renderObject as RenderBox?;
    if (b == null || !b.hasSize) continue;
    print('M3 $tag board ${b.size.width.toStringAsFixed(1)}x'
        '${b.size.height.toStringAsFixed(1)} at=${b.localToGlobal(Offset.zero)}');
  }
}

Future<void> _shot(WidgetTester tester, Size size, double scale, String tag) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_wrap(
      DefaultTextStyle(
          style: AppTheme.darkTheme.textTheme.bodyMedium!
              .copyWith(fontFamily: 'Inter', fontFamilyFallback: const ['NotoSansSC']),
          child: const Match3Screen()),
      const Locale('en'),
      scale));
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  final err = tester.takeException();
  print('M3 $tag exception=$err');
  _dump(tester, tag, size.height);
  await writeAuditFrame(tester, '/tmp/audit/m3_header_$tag.png');
  // Tear the screen down so its pending timers and mock requests stop with
  // the test, instead of holding the isolate open past the report.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('m3_320_1', (tester) async {
    await _shot(tester, const Size(320, 568), 1.0, '320_1.0');
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('m3_320_2', (tester) async {
    await _shot(tester, const Size(320, 568), 2.0, '320_2.0');
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('m3_412_2', (tester) async {
    await _shot(tester, const Size(412, 732), 2.0, '412_2.0');
  }, timeout: const Timeout(Duration(seconds: 120)));
}
