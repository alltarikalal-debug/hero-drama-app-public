// ignore_for_file: invalid_use_of_visible_for_testing_member
// Home's bubble slot against the banner's own text (audit item 8, Home half).
//
// The slot used to be the whole banner, so a bubble centred in it covered the
// character's name and level. This mounts the real Home feed at 320 and asks
// the keep-out registry where the slot is, then measures it against every text
// line inside the banner: the slot must meet the bubble's own size constants
// and overlap none of the text.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart' as pv;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/character/widgets/character_companion.dart';
import 'package:drama_now/presentation/drama/discover_content.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/bubble_keepout.dart';
import 'package:drama_now/widgets/bubble_layer.dart';
import 'package:drama_now/core/zt.dart';

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'Inter': [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Inter-Medium.ttf',
      'assets/fonts/Inter-SemiBold.ttf',
      'assets/fonts/Inter-Bold.ttf',
      'assets/fonts/Inter-ExtraBold.ttf',
    ],
    'MaterialIcons': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ],
    'Roboto': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf'
    ],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final p in e.value) {
      try {
        final bytes = File(p).readAsBytesSync();
        loader.addFont(Future.value(ByteData.view(bytes.buffer)));
      } catch (_) {}
    }
    await loader.load();
  }
}

Widget _wrap(Widget child, CharacterService cs) {
  final base = AppTheme.darkTheme;
  return ProviderScope(
    child: pv.MultiProvider(
      providers: [
        pv.ChangeNotifierProvider(create: (_) => ThemeProvider()),
        pv.ChangeNotifierProvider(create: (_) => UserProvider()),
        pv.ChangeNotifierProvider(create: (_) => LocaleProvider()),
        pv.ChangeNotifierProvider.value(value: cs),
        pv.ChangeNotifierProvider(create: (_) => AccessoryService()),
      ],
      child: Sizer(
        builder: (context, _, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('en'),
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
          ),
          home: Scaffold(backgroundColor: Colors.black, body: child),
        ),
      ),
    ),
  );
}

String _r(Rect r) =>
    'x${r.left.toStringAsFixed(1)}..${r.right.toStringAsFixed(1)} '
    'y${r.top.toStringAsFixed(1)}..${r.bottom.toStringAsFixed(1)} '
    '(${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)})';

Future<void> _run(WidgetTester tester, double w, double h,
    {bool classic = false}) async {
  ZT.code = 'en';
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = Size(w, h);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  // A pack character, because the banner (and so the slot) only exists when
  // one is chosen: with the Classic character Home reserves no home at all.
  final cs = CharacterService();
  if (!classic) await cs.choose('thunder');
  await tester.pumpWidget(_wrap(const DiscoverContent(), cs));
  for (var pass = 0; pass < 5; pass++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    });
    await tester.pump(const Duration(milliseconds: 250));
  }

  final screen = Size(w, h);
  final need = Size(BubbleLayer.sizeFor(screen),
      BubbleLayer.heightFor(screen) + BubbleLayer.kLift);
  print('HOME ${w.toInt()}x${h.toInt()} need=${need.width.toStringAsFixed(1)}x'
      '${need.height.toStringAsFixed(1)}');

  final slots = BubbleKeepOut.slots;
  print('HOME ${w.toInt()}x${h.toInt()} slots=${slots.length}');
  for (final s in slots) {
    final fits = s.width >= need.width && s.height >= need.height;
    // Where the bubble would sit: centred in the slot, at its own size.
    final b = Rect.fromLTWH(
        s.left + s.width / 2 - need.width / 2,
        s.top + s.height / 2 - need.height / 2,
        need.width,
        need.height);
    print('HOME slot ${_r(s)} fitsBubble=$fits bubbleWouldLand=${_r(b)}');
  }

  // Every text line inside the banner, with its painted box.
  final banner = find.byType(CharacterBanner);
  if (banner.evaluate().isNotEmpty) {
    final texts = find.descendant(of: banner, matching: find.byType(Text));
    for (final el in texts.evaluate()) {
      final t = el.widget as Text;
      final b = el.renderObject;
      if (b is! RenderBox || !b.hasSize || !b.attached) continue;
      final r = b.localToGlobal(Offset.zero) & b.size;
      final hits = slots.where((s) => s.overlaps(r)).length;
      print('HOME text "${t.data}" ${_r(r)} slotOverlaps=$hits');
    }
    final bannerBox = banner.evaluate().first.renderObject;
    if (bannerBox is RenderBox && bannerBox.hasSize) {
      final r = bannerBox.localToGlobal(Offset.zero) & bannerBox.size;
      print('HOME banner ${_r(r)}');
    }
  } else {
    print('HOME banner absent');
  }
  print('HOME exception=${tester.takeException()}');
  await expectLater(find.byType(MaterialApp),
      matchesGoldenFile(
          'goldens_audit/home_slot_${classic ? 'classic_' : ''}${w.toInt()}x${h.toInt()}.png'));
  await tester.pumpWidget(const SizedBox.shrink());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
    await MockApi.instance.ensureLoaded();
  });

  testWidgets('home_slot_320x568', (tester) async {
    await _run(tester, 320, 568);
  }, timeout: const Timeout(Duration(seconds: 120)));

  // No character chosen: Classic Home, which used to render no banner at all.
  testWidgets('home_classic_320x568', (tester) async {
    await _run(tester, 320, 568, classic: true);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('home_slot_320x640', (tester) async {
    await _run(tester, 320, 640);
  }, timeout: const Timeout(Duration(seconds: 120)));
}
