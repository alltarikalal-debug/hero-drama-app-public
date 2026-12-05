// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/core/zt.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/character/widgets/alive_still.dart';
import 'package:drama_now/presentation/character/widgets/character_companion.dart';
import 'package:drama_now/presentation/character/widgets/pack_character.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/character/pack_characters.dart';
import 'package:drama_now/theme/app_theme.dart';
import '../../test/fixtures/fonts/cjk_coverage.dart';

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'NotoSansSC': ['test/fixtures/fonts/CjkTestSubset.ttf'],
    'MaterialIcons': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ],
    'Inter': [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Inter-Medium.ttf',
      'assets/fonts/Inter-SemiBold.ttf',
      'assets/fonts/Inter-Bold.ttf',
      'assets/fonts/Inter-ExtraBold.ttf',
      'assets/fonts/Inter-Black.ttf',
    ],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final f in e.value) {
      final bytes = File(f).readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
}

void _requireGlyphs(String text) {
  final missing = <int>[];
  for (final r in text.runes) {
    if (r < 0x3000) continue;
    if (!cjkCoverage.contains(r)) missing.add(r);
  }
  if (missing.isNotEmpty) {
    throw StateError('CJK face is missing '
        '${missing.map((c) => 'U+${c.toRadixString(16).toUpperCase()}').join(', ')}');
  }
}

final GlobalKey kBoundary = GlobalKey();

Widget _app(Widget Function() child, Locale locale) {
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
            textTheme: base.textTheme.apply(
                fontFamily: 'Inter',
                fontFamilyFallback: ['NotoSansSC', 'NotoColorEmoji']),
            primaryTextTheme: base.primaryTextTheme.apply(
                fontFamily: 'Inter',
                fontFamilyFallback: ['NotoSansSC', 'NotoColorEmoji']),
          ),
          home: Scaffold(
              backgroundColor: const Color(0xFF0E1016),
              body: RepaintBoundary(key: kBoundary, child: child())),
        ),
      ),
    ),
  );
}

/// The Home card with the row under it, so the frame is a screen and not a
/// card floating on black.
Widget _page() {
  return ListView(
    children: [
      const SizedBox(height: 8),
      const CharacterBanner(pose: 'greeting', bubbleSlot: true, height: 140),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            color: const Color(0xFF2F6BD8),
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: const Text('立即播放',
              style: TextStyle(
                  color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
        ),
      ),
    ],
  );
}

Future<Uint8List> _raw(WidgetTester tester) async {
  final boundary =
      kBoundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final out = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  });
  return out!;
}

bool _eq(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The path a character with no clip takes: the greeting moment is switched
  // off for the pack, so the banner has a character and no clip to play, and
  // the still bust is what the card has to make alive.
  testWidgets('banner_still_320', (tester) async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{'character_choice_v1': 'blaze'});
    await _loadFonts();
    _requireGlyphs('立即播放');
    ZT.code = 'zh';
    PackCharacters.qaOverride = 'blaze';
    HeroConfig.apply({
      'characters': {
        'pack': {
          'enabled': true,
          'moments': {'greeting': false}
        }
      }
    });
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(_page, const Locale('zh')));
    // Let the bust decode before the first capture: a frame taken too early
    // shows an empty card and proves nothing about the motion.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await _raw(tester);
    print('BANNER dbg enabled=${PackCharacters.enabled} '
        'active=${PackCharacters.activeId} override=${PackCharacters.qaOverride} '
        'banner=${find.byType(CharacterBanner).evaluate().length} '
        'figure=${find.byType(PackCharacterView).evaluate().length}');
    final card = tester.getRect(find.byType(CharacterBanner));
    if (find.byType(PackCharacterView).evaluate().isEmpty) return;
    final figure = tester.getRect(find.byType(PackCharacterView));
    print('BANNER card ${card.width.toStringAsFixed(1)}x'
        '${card.height.toStringAsFixed(1)} figure ${figure.width.toStringAsFixed(1)}x'
        '${figure.height.toStringAsFixed(1)} at ${figure.left.toStringAsFixed(1)},'
        '${figure.top.toStringAsFixed(1)} alive=${find.byType(AliveStill).evaluate().length}');

    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final one = await _raw(tester);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final five = await _raw(tester);
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final rested = await _raw(tester);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final later = await _raw(tester);
    if (Platform.environment['AUDIT_FRAMES'] == '1') {
      File('/tmp/audit/banner_alive_1s_320.png').writeAsBytesSync(one);
      File('/tmp/audit/banner_alive_5s_320.png').writeAsBytesSync(five);
      File('/tmp/audit/banner_alive_rested_320.png').writeAsBytesSync(rested);
    }
    print('BANNER one_five=${!_eq(one, five)} five_rested=${!_eq(five, rested)} '
        'rested_later=${_eq(rested, later)} '
        'scheduled=${tester.binding.hasScheduledFrame}');
  }, timeout: const Timeout(Duration(seconds: 60)));

  // The clip for a human to watch. It mounts ONCE and advances the clock in
  // fixed steps, capturing from that one tree: re-mounting between captures
  // would restart the controller and give eighty copies of frame one.
  testWidgets('banner_alive_clip_320', (tester) async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{'character_choice_v1': 'blaze'});
    await _loadFonts();
    _requireGlyphs('立即播放');
    ZT.code = 'zh';
    PackCharacters.qaOverride = 'blaze';
    HeroConfig.apply({
      'characters': {
        'pack': {
          'enabled': true,
          'moments': {'greeting': false}
        }
      }
    });
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(_page, const Locale('zh')));
    // Warm up properly: the first frames of a fresh mount are not the card at
    // rest yet (the bust and the backdrop decode a frame or two late), and a
    // clip whose first frame is a half-drawn card is a broken baseline.
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await _raw(tester);
    final dir = Directory('/tmp/audit/banner_alive_frames');
    dir.createSync(recursive: true);
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 125));
      final bytes = await _raw(tester);
      File('/tmp/audit/banner_alive_frames/f_${i.toString().padLeft(3, '0')}.png')
          .writeAsBytesSync(bytes);
    }
    print('BANNER clip frames written');
  }, timeout: const Timeout(Duration(seconds: 90)));

  // The case that already works: a clip is present, so the clip plays and the
  // still path stays out of the way.
  testWidgets('banner_clip_320', (tester) async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{'character_choice_v1': 'blaze'});
    await _loadFonts();
    _requireGlyphs('立即播放');
    ZT.code = 'zh';
    PackCharacters.qaOverride = 'blaze';
    HeroConfig.apply({
      'characters': {
        'pack': {'enabled': true}
      }
    });
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(_page, const Locale('zh')));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final figure = tester.getRect(find.byType(PackCharacterView));
    print('BANNER clip figure ${figure.width.toStringAsFixed(1)}x'
        '${figure.height.toStringAsFixed(1)} '
        'alive=${find.byType(AliveStill).evaluate().length}');
  }, timeout: const Timeout(Duration(seconds: 60)));
}
