// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:io';

import 'package:flutter/material.dart';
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
import 'package:drama_now/presentation/drama/widgets/genre_filter_chips.dart';
import 'package:drama_now/models/drama/genre_model.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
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

Widget _chips(List<GenreModel> gs, Locale locale, double scale) {
  final base = AppTheme.darkTheme;
  return ProviderScope(
    overrides: [
      dramaGenresProvider.overrideWith((ref) async => gs),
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
        home: Scaffold(
          backgroundColor: const Color(0xFF120A0C),
          body: const Center(child: GenreFilterChips()),
        ),
      ),
    ),
  );
}

List<GenreModel> _genres() => const [
      GenreModel(id: 'r', slug: 'revenge', name: 'Revenge'),
      GenreModel(id: 's', slug: 'suspense', name: 'Suspense'),
      GenreModel(id: 'c', slug: 'ceo', name: 'CEO'),
      GenreModel(id: 'k', slug: 'kids', name: 'Kids / Family'),
      GenreModel(id: 'w', slug: 'werewolf', name: 'Werewolf'),
    ];

Future<void> _shot(WidgetTester tester, Size size, double scale, Locale locale, String tag) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_chips(_genres(), locale, scale));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  print('CHIPS $tag exception=${tester.takeException()}');
  for (final e in find.byType(Text).evaluate()) {
    final w = e.widget as Text;
    final b = e.renderObject as RenderBox?;
    if (b == null || !b.hasSize) continue;
    final o = b.localToGlobal(Offset.zero);
    print('CHIPS $tag "${w.data}" box=${b.size.width.toStringAsFixed(1)}x'
        '${b.size.height.toStringAsFixed(1)} x=${o.dx.toStringAsFixed(1)}..'
        '${(o.dx + b.size.width).toStringAsFixed(1)} y=${o.dy.toStringAsFixed(1)}'
        ' font=${w.style?.fontFamily}');
  }
  await writeAuditFrame(tester, '/tmp/audit/chips_$tag.png');
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('chips_320_en', (tester) async {
    await _shot(tester, const Size(320, 568), 1.0, const Locale('en'), '320_en');
  }, timeout: const Timeout(Duration(seconds: 100)));
}
